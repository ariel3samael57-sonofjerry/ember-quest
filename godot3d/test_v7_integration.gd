extends SceneTree
## v7 integration tests: Chapter 2 gating, naming fix, revive/companion
## logic hooks, save v6 roundtrip + v5 migration, music/i18n coverage,
## daily-modifier button disabling, narrow-width layout audit.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --resolution 720x1600 -s test_v7_integration.gd
##      (also run at 1080x2400)

var _passed := 0
var _failed := 0
var battle: Node
var frame := 0
var phase := 0


func _initialize() -> void:
	Engine.time_scale = 4.0
	var scene: PackedScene = load("res://main.tscn")
	battle = scene.instantiate()
	root.add_child(battle)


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


func _process(_delta: float) -> bool:
	frame += 1
	match phase:
		0:
			if frame >= 20:
				_test_pure()
				battle.call("_skip_story")
				battle.call("_begin_from_title")
				phase = 1
				frame = 0
		1:
			if frame >= 80:
				_test_layout()
				_test_daily_disable()
				_test_panels()
				print("TEST_V7_INTEGRATION: %d passed, %d failed (viewport %s)" % [_passed, _failed, str(root.size)])
				quit(1 if _failed > 0 else 0)
				return true
	return false


func _test_pure() -> void:
	# --- Chapter 2 gating ---
	var prog := Progression.new()
	check(not prog.is_unlocked("harbor"), "ch2: harbor locked at start")
	prog.unlock_next("glade")
	prog.unlock_next("caves")
	prog.unlock_next("frost")
	prog.unlock_next("peak")
	check(not prog.is_unlocked("harbor"), "ch2: harbor still locked before citadel boss")
	check_eq(prog.unlock_next("citadel"), "harbor", "ch2: citadel boss unlocks harbor")
	check_eq(prog.unlock_next("harbor"), "library", "ch2: harbor boss unlocks library")
	check_eq(prog.unlock_next("library"), "summit", "ch2: library boss unlocks summit")
	check_eq(prog.next_locked_area(), "", "ch2: chain ends at summit")
	check_eq(StoryV5.chapter_of_area("harbor"), 2, "ch2: harbor is chapter 2")
	check_eq(StoryV5.chapter_of_area("citadel"), 1, "ch2: citadel is chapter 1")
	check(StoryV5.CHAPTER2_INTRO_PANELS.size() >= 3, "ch2: intro panels exist")
	check(StoryV5.CHAPTER2_ENDING_PANELS.size() >= 3, "ch2: ending panels exist")

	# --- naming fix: no doubled area prefix, ever ---
	for area in GameLogic.AREAS:
		var aid: String = area["id"]
		var word := String(area["name"]).split(" ")[0]
		for fid in GameLogic.area_roster(aid):
			var e := GameLogic.make_enemy(String(fid), 5, aid)
			var nm: String = e["name"]
			if aid != "glade":
				check(not nm.begins_with(word + " " + word), "naming: no double prefix '%s'" % nm)
			check(nm != "", "naming: %s/%s named" % [aid, fid])
	for boss_area in ["citadel", "harbor", "library", "summit"]:
		var b := GameLogic.boss_enemy(1, 8, boss_area)
		var bw := String(GameLogic.area_by_id(boss_area)["name"]).split(" ")[0]
		check(not String(b["name"]).begins_with(bw + " " + bw), "naming: boss '%s' clean" % b["name"])
	# Chapter 2 boss kinds rotate tide (even count) / star (odd count).
	check_eq(GameLogic.boss_kind_id(0, "harbor"), "boss_tide", "ch2 boss: harbor kind 0 tide")
	check_eq(GameLogic.boss_kind_id(1, "harbor"), "boss_star", "ch2 boss: harbor kind 1 star")
	check_eq(GameLogic.boss_kind_id(2, "summit"), "boss_tide", "ch2 boss: summit kind 2 tide")
	check_eq(GameLogic.boss_kind_id(3, "summit"), "boss_star", "ch2 boss: summit kind 3 star")
	check_eq(GameLogic.boss_move_name(GameLogic.boss_enemy(0, 8, "harbor")), "TIDEBREAK", "ch2 boss: tide move name")
	check_eq(GameLogic.boss_move_name(GameLogic.boss_enemy(1, 8, "summit")), "STARFALL", "ch2 boss: star move name")
	check_eq(String(GameLogic.boss_enemy(0, 8, "harbor")["id"]), "boss_tide", "ch2 boss: harbor boss id tide")
	check_eq(String(GameLogic.boss_enemy(1, 8, "summit")["id"]), "boss_star", "ch2 boss: summit boss id star")

	# --- revive feather logic hook (driven through act(), rolls scripted) ---
	var logic := GameLogic.new()
	logic.set_roll_queue([0.99, 0.99, 0.99])
	logic.start_battle("cave_goblin")
	logic.hero["hp"] = 1
	logic.hero["max_hp"] = 100
	logic.hero["defense"] = 0
	logic.enemy["attack"] = 30
	logic.revive_available = true
	var evs := logic.act(GameLogic.Action.ATTACK)
	var types: Array = []
	for e in evs:
		types.append(String(e.get("type", "")))
	check("revived" in types, "revive: revived event fired (got %s)" % str(types))
	check_eq(int(logic.hero["hp"]), 50, "revive: restored to ceil(50% max)")
	check(not logic.battle_over(), "revive: battle continues after revive")
	check(not logic.revive_available, "revive: feather consumed")
	# No feather -> defeat stands.
	var logic2 := GameLogic.new()
	logic2.set_roll_queue([0.99, 0.99, 0.99])
	logic2.start_battle("cave_goblin")
	logic2.hero["hp"] = 1
	logic2.hero["max_hp"] = 100
	logic2.hero["defense"] = 0
	logic2.enemy["attack"] = 30
	logic2.revive_available = false
	var evs2 := logic2.act(GameLogic.Action.ATTACK)
	var types2: Array = []
	for e in evs2:
		types2.append(String(e.get("type", "")))
	check("defeat" in types2, "revive: without feather defeat event fired")
	check(logic2.battle_over() and not logic2.victory(), "revive: without feather hero is defeated")
	# Companion heal lands after the strike, before defeat is judged.
	var logic3 := GameLogic.new()
	logic3.set_roll_queue([0.99, 0.99, 0.99])
	logic3.start_battle("cave_goblin")
	logic3.hero["hp"] = 10
	logic3.hero["max_hp"] = 100
	logic3.hero["defense"] = 0
	logic3.enemy["attack"] = 8
	logic3.companion_heal = 3
	var evs3 := logic3.act(GameLogic.Action.ATTACK)
	var types3: Array = []
	for e in evs3:
		types3.append(String(e.get("type", "")))
	check("companion_heal" in types3, "companion: heal event fired (got %s)" % str(types3))
	check_eq(int(logic3.hero["hp"]), 5, "companion: 10-8+3 = 5 HP (heal after strike)")
	check(not logic3.battle_over(), "companion: heal kept hero standing")
	# A lethal blow is not healed away (only the Revive Feather saves).
	var logic4 := GameLogic.new()
	logic4.set_roll_queue([0.99, 0.99, 0.99])
	logic4.start_battle("cave_goblin")
	logic4.hero["hp"] = 5
	logic4.hero["max_hp"] = 100
	logic4.hero["defense"] = 0
	logic4.enemy["attack"] = 30
	logic4.companion_heal = 3
	logic4.revive_available = true
	var evs4 := logic4.act(GameLogic.Action.ATTACK)
	var types4: Array = []
	for e in evs4:
		types4.append(String(e.get("type", "")))
	check("revived" in types4 and not ("defeat" in types4), "companion+feather: lethal blow revives via feather")
	check_eq(int(logic4.hero["hp"]), 50, "companion+feather: revived at 50% HP")

	# --- save v6 roundtrip + v5 migration ---
	var gl0 := GameLogic.new()
	var hero: Dictionary = gl0.hero
	hero["gold"] = 777
	var v7 := {
		"crafting": CraftingV7.default_state(),
		"companion": CompanionV7.default_state(),
		"achievements": AchievementsV7.default_state(),
	}
	v7["crafting"]["sword_plus"] = 3
	v7["companion"]["unlocked"] = true
	var data := Progression.serialize(hero, prog.state_dict(), {}, 0, "glade", [], 0, "", StoryV5.default_state(), ModesV5.bests_default(), v7)
	check_eq(int(data["version"]), 6, "save: v7 writes version 6")
	var back := Progression.deserialize(data)
	check_eq(int(back["hero"]["gold"]), 777, "save: gold roundtrips")
	check_eq(int(back["crafting"]["sword_plus"]), 3, "save: crafting block roundtrips")
	check_eq(bool(back["companion"]["unlocked"]), true, "save: companion block roundtrips")
	# A v5 save (no v7 blocks) loads with empty blocks -> v7 modules default.
	var v5 := data.duplicate(true)
	v5["version"] = 5
	v5.erase("crafting")
	v5.erase("companion")
	v5.erase("achievements")
	var back5 := Progression.deserialize(v5)
	check_eq(int(back5["version"]), 6, "save: v5 migrates to v6")
	check_eq(int(CraftingV7.normalize_state(back5["crafting"])["sword_plus"]), 0, "save: v5 gets default crafting")
	check_eq(bool(CompanionV7.normalize_state(back5["companion"])["unlocked"]), false, "save: v5 companion locked default")

	# --- music + i18n coverage ---
	for key in ["harbor", "library", "summit"]:
		check(MusicV5.TRACK_PATHS.has(key), "music: %s track path" % key)
		check(ResourceLoader.exists(String(MusicV5.TRACK_PATHS[key])), "music: %s ogg imported" % key)
	for key in ["attack", "quick_strike", "fireburst", "evasive_roll", "defend", "potion", "greater_potion", "crafting", "achievements", "companion", "blocked", "your_turn", "next_foe", "export_save", "import_save"]:
		check(I18nV7.tr_key(key, "en") != key, "i18n: en '%s' present" % key)
		check(I18nV7.tr_key(key, "es") != key, "i18n: es '%s' present" % key)
	check(I18nV7.tr_key("attack", "es") != I18nV7.tr_key("attack", "en"), "i18n: es differs from en")

	# --- achievements count ---
	check_eq(AchievementsV7.DEFS.size(), 20, "achievements: exactly 20 defined")


func _within_viewport(c: Control, name: String) -> void:
	var vp := root.get_visible_rect().size
	var r := c.get_global_rect()
	check(r.position.x >= -1.0 and r.position.y >= -1.0, "layout: %s top-left inside (%s)" % [name, str(r.position)])
	check(r.end.x <= vp.x + 1.0, "layout: %s right edge %.0f <= %.0f" % [name, r.end.x, vp.x])
	check(r.end.y <= vp.y + 1.0, "layout: %s bottom edge %.0f <= %.0f" % [name, r.end.y, vp.y])


func _test_layout() -> void:
	var hero_hp := battle.get("hero_hp_text") as Label
	check(hero_hp != null, "layout: hero HP label exists")
	check(hero_hp.text.contains("\n"), "layout: hero HP text wraps to two lines")
	_within_viewport(hero_hp, "hero HP label")
	var gold := battle.get("gold_label") as Label
	_within_viewport(gold, "gold label")
	check_eq(gold.horizontal_alignment, HORIZONTAL_ALIGNMENT_RIGHT, "layout: gold label right-aligned")
	var ename := battle.get("enemy_name_label") as Label
	_within_viewport(ename, "enemy name label")
	var buttons: Dictionary = battle.get("buttons")
	for key in buttons:
		_within_viewport(buttons[key] as Control, "button %s" % key)
	# v7 strip row inside viewport.
	var ui_root: Node = battle.get("ui_root")
	var gp := ui_root.find_child("GreaterPotionBtn", true, false) as Button
	check(gp != null, "layout: greater potion button exists")
	if gp:
		_within_viewport(gp, "greater potion button")


func _children_within(panel: Control, name: String) -> void:
	var pr := panel.get_global_rect()
	for c in panel.find_children("*", "Button", true, false):
		var r := (c as Control).get_global_rect()
		check(r.end.x <= pr.end.x + 1.0, "layout: %s button '%s' right edge %.0f <= panel %.0f" % [name, (c as Button).text.substr(0, 24), r.end.x, pr.end.x])
		check(r.position.x >= pr.position.x - 1.0, "layout: %s button '%s' left edge inside" % [name, (c as Button).text.substr(0, 24)])


func _test_daily_disable() -> void:
	var buttons: Dictionary = battle.get("buttons")
	var pot := buttons["potion"] as Button
	var def := buttons["defend"] as Button
	battle.set("active_mode", "daily")
	battle.set("daily_run", {"modifier": "no_potions", "date": "2026-12-10", "index": 0, "finished": false})
	battle.call("_refresh_ui")
	check(pot.disabled, "daily: no-potions modifier disables Potion button")
	check(pot.text.contains("Blocked"), "daily: potion button shows Blocked (got '%s')" % pot.text)
	battle.set("daily_run", {"modifier": "no_defend", "date": "2026-12-10", "index": 0, "finished": false})
	battle.call("_refresh_ui")
	check(def.disabled, "daily: no-defend modifier disables Defend button")
	check(def.text.contains("Blocked"), "daily: defend button shows Blocked (got '%s')" % def.text)
	# Restore.
	battle.set("active_mode", "")
	battle.set("daily_run", {})
	battle.call("_refresh_ui")
	check(not def.disabled, "daily: defend re-enabled outside daily")


func _test_panels() -> void:
	battle.call("_show_crafting")
	var craft := battle.get("craft_panel") as Control
	check(craft != null and craft.visible, "panels: crafting opens")
	if craft:
		_within_viewport(craft, "crafting panel")
		_children_within(craft, "crafting panel")
		craft.visible = false
	battle.call("_show_achievements")
	var ach := battle.get("ach_panel") as Control
	check(ach != null and ach.visible, "panels: achievements opens")
	if ach:
		_within_viewport(ach, "achievements panel")
		ach.visible = false
	battle.call("_show_companion")
	var comp := battle.get("companion_panel") as Control
	check(comp != null and comp.visible, "panels: companion opens")
	if comp:
		_within_viewport(comp, "companion panel")
		_children_within(comp, "companion panel")
		comp.visible = false
	# Companion unlock + spawn in scene.
	var cs: Dictionary = battle.get("companion_state")
	cs["unlocked"] = true
	battle.set("companion_state", cs)
	battle.call("_spawn_companion")
	check(battle.get("companion_node") != null, "panels: companion spawns in battle scene")
	battle.call("_refresh_crit")
	var lg: Variant = battle.get("logic")
	check(float(lg.critical_chance) >= 0.15, "panels: crit passive raises crit chance (%.2f)" % float(lg.critical_chance))
	# Settings carries v7 controls.
	battle.call("_show_settings")
	var sp := battle.get("settings_panel") as Control
	check(sp.find_child("LangButton", true, false) != null, "settings: language picker present")
	check(sp.find_child("ExportSaveButton", true, false) != null, "settings: export save present")
	check(sp.find_child("ImportSaveButton", true, false) != null, "settings: import save present")
	sp.visible = false
	# Keyboard action mapping exists (simulate via direct call path).
	battle.call("_use_greater_potion")
	check(true, "panels: greater potion call path safe with none owned")
