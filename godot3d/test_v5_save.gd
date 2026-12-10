extends SceneTree

const GL := preload("game_logic.gd")
const Prog := preload("progression.gd")
const StoryV5 := preload("story_v5.gd")
const ModesV5 := preload("modes_v5.gd")
const CustomizationV5 := preload("customization_v5.gd")

var _passed := 0
var _failed := 0

func _init() -> void:
	_test_save_v5_roundtrip()
	_test_migration_v4_to_v5()
	_test_mode_hooks()
	_test_customization_persistence()
	print("TEST_V5_SAVE: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)

func check(condition: bool, name: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", name)

func check_eq(actual: Variant, expected: Variant, name: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s — expected %s, got %s" % [name, str(expected), str(actual)])

func _hero() -> Dictionary:
	return GL.make_hero()

func _test_save_v5_roundtrip() -> void:
	var hero := _hero()
	hero["level"] = 7
	hero["gold"] = 432
	var prog := Prog.new()
	prog.on_boss_victory("glade")
	var story := StoryV5.default_state()
	story = StoryV5.mark_intro_seen(story, false)
	var res := StoryV5.on_victory(story, "moss_slime", "glade", 1, false)
	story = res["state"]
	var bests := ModesV5.bests_default()
	var rep := ModesV5.update_bests_report(bests, {"mode": "endless", "wave": 12, "score": 12})
	bests = rep["bests"]
	var data := Prog.serialize(hero, prog.state_dict(), {}, 1, "caves", [], 0, "", story, bests)
	check_eq(int(data["version"]), 6, "v7: serialize version 6")
	check(data.has("story"), "v5: serialize has story block")
	check(data.has("modes_bests"), "v5: serialize has modes_bests block")
	var out := Prog.deserialize(data)
	check_eq(int(out["version"]), 6, "v7: deserialize version 6")
	check_eq(int(out["hero"]["level"]), 7, "v5: hero level preserved")
	check_eq(int(out["hero"]["gold"]), 432, "v5: hero gold preserved")
	check(out.has("story"), "v5: deserialize returns story")
	check(out.has("modes_bests"), "v5: deserialize returns modes_bests")
	check(bool(out["story"].get("intro_seen", false)), "v5: story intro_seen preserved")
	check_eq(int(out["modes_bests"]["endless_best_wave"]), 12, "v5: endless best wave preserved")
	check_eq(String(out["current_area"]), "caves", "v5: current area preserved")

func _test_migration_v4_to_v5() -> void:
	var hero := _hero()
	hero["level"] = 4
	hero["name"] = "Ash"
	var prog := Prog.new()
	var v4 := Prog.serialize(hero, prog.state_dict(), {}, 0, "glade")
	v4["version"] = 4
	v4.erase("story")
	v4.erase("modes_bests")
	var out := Prog.deserialize(v4)
	check_eq(int(out["version"]), 6, "migration: v4 dict upgrades to version 6 (v7)")
	check_eq(int(out["hero"]["level"]), 4, "migration: v4 hero intact")
	check(out.has("story"), "migration: story default added")
	check(out.has("modes_bests"), "migration: modes_bests default added")
	var story_norm := StoryV5.normalize_state(out["story"])
	check(not bool(story_norm.get("intro_seen", true)), "migration: story default is fresh (intro unseen)")
	var bests_norm := ModesV5.normalize_bests(out["modes_bests"])
	check_eq(int(bests_norm["endless_best_wave"]), 0, "migration: modes bests default zero")

func _test_mode_hooks() -> void:
	var logic = GL.new()
	logic.hero = _hero()
	logic.hero["hp"] = 50
	logic.hero["max_hp"] = 100
	logic.hero["potions"] = 2
	logic.hero["attack"] = 20
	logic.critical_chance = 0.75
	logic.enemy = GL.make_enemy("moss_slime", 1, "glade")
	logic.enemy["defense"] = 0
	logic.enemy["hp"] = 100000
	logic.enemy["max_hp"] = 100000
	logic._reset_battle_fields()
	logic.set("_battle_prepared", true)
	# Crit mult: forced crit via critical_chance 1.0 clamp 0.75 + seeded roll loop
	logic.mode_crit_mult = 2.0
	var saw_crit := false
	var crit_damage := 0
	var base_damage := 0
	for i in 40:
		logic.enemy["hp"] = 100000
		var ev := logic._strike(1.0, "test")
		if bool(ev.get("critical", false)):
			saw_crit = true
			crit_damage = int(ev["damage"])
			base_damage = int(ev["base_damage"])
			break
	check(saw_crit, "modes: crit occurs within 40 rolls")
	if saw_crit:
		var expected := maxi(int(base_damage * GL.CRIT_MULTIPLIER * 2.0), base_damage + 1)
		check_eq(crit_damage, expected, "modes: crit damage uses mode_crit_mult 2.0 (3x total)")
	# Potion block
	logic.mode_block_potion = true
	var pot_events: Array = logic.act(GL.Action.POTION)
	var rejected := false
	for e in pot_events:
		if String(e.get("type", "")) == "rejected" and String(e.get("reason", "")) == "mode_no_potion":
			rejected = true
	check(rejected, "modes: potion rejected with mode_no_potion")
	check_eq(int(logic.hero["potions"]), 2, "modes: blocked potion not consumed")
	# Defend block
	logic.mode_block_defend = true
	var def_events: Array = logic.act(GL.Action.DEFEND)
	var def_rejected := false
	for e in def_events:
		if String(e.get("type", "")) == "rejected" and String(e.get("reason", "")) == "mode_no_defend":
			def_rejected = true
	check(def_rejected, "modes: defend rejected with mode_no_defend")
	# Quick CD override
	logic.clear_mode_modifiers()
	logic.mode_quick_cd_override = 5
	logic.enemy["hp"] = 100000
	logic._reset_battle_fields()
	logic.set("_battle_prepared", true)
	var qs_events: Array = logic.act(GL.Action.QUICK_STRIKE)
	check(not qs_events.is_empty(), "modes: quick strike acts")
	check_eq(int(logic.get("_next_quick_cd")), 5, "modes: quick cd override applied")
	# mode_heal
	logic.hero["hp"] = 40
	var healed := logic.mode_heal(25)
	check_eq(healed, 25, "modes: mode_heal returns healed amount")
	check_eq(int(logic.hero["hp"]), 65, "modes: mode_heal adds HP")
	var healed2 := logic.mode_heal(999)
	check_eq(int(logic.hero["hp"]), int(logic.hero["max_hp"]), "modes: mode_heal caps at max")
	check(healed2 <= int(logic.hero["max_hp"]) - 65, "modes: mode_heal capped return")
	# clear resets
	logic.clear_mode_modifiers()
	check_eq(logic.mode_crit_mult, 1.0, "modes: clear resets crit mult")
	check(not logic.mode_block_potion and not logic.mode_block_defend, "modes: clear resets blocks")
	check_eq(logic.mode_quick_cd_override, -1, "modes: clear resets quick override")

func _test_customization_persistence() -> void:
	var hero := _hero()
	var custom := CustomizationV5.customization_default()
	custom["hero_name"] = "Emberlyn"
	custom["cape"] = 3
	custom["plume"] = 4
	CustomizationV5.apply_to_hero(hero, custom)
	check_eq(String(hero["name"]), "Emberlyn", "custom: name mirrored to hero")
	var prog := Prog.new()
	var data := Prog.serialize(hero, prog.state_dict(), {}, 0, "glade", [], 0, "", StoryV5.default_state(), ModesV5.bests_default())
	var out := Prog.deserialize(data)
	var loaded := CustomizationV5.customization_from_hero(out["hero"])
	check_eq(String(loaded["hero_name"]), "Emberlyn", "custom: name survives save round-trip")
	check_eq(int(loaded["cape"]), 3, "custom: cape survives save round-trip")
	check_eq(int(loaded["plume"]), 4, "custom: plume survives save round-trip")
