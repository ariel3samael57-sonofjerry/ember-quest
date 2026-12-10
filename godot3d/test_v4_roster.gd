extends SceneTree

# Preload (not the global class names) so the test runs even before the
# project has generated its global script class cache.
const GL := preload("game_logic.gd")
const AV4 := preload("areas_v4.gd")

## Headless tests for the v4 roster/boss/areas work (Worker A):
## Frost Hollow area + per-area rosters, boss enrage phases, per-area boss
## mapping, model map integrity, and the areas_v4.gd stage builders.
## Run:  ../godot-toolchain/Godot_v4.7-stable_linux.x86_64 --headless -s test_v4_roster.gd
## Exits 0 when all checks pass, 1 otherwise. No scene/UI required.
##
## Expected values are hand-derived from the Kotlin scaling formulas in
## game_logic.gd (make_enemy: hp = base_hp + scale*8, atk = 6 + scale*2,
## def = 1 + scale/2 int-div, scale = level + area.enemy_scale) and the
## v4 enrage rule (attack = round(base * 1.25) once HP < 30% of max).
## Roll queues use 0.99 = "no crit / no dodge / no bonus drop".

var _passed := 0
var _failed := 0


func _init() -> void:
	_test_area_table()
	_test_roster_rotation()
	_test_new_family_scaling()
	_test_travel_unlocks()
	_test_boss_mapping()
	_test_boss_enrage()
	_test_boss_nova_and_embers_enraged()
	_test_last_boss_defeated_area()
	_test_warden_elite_rules()
	_test_model_maps()
	_test_stage_builders()
	print("TEST_V4_ROSTER: %d passed, %d failed" % [_passed, _failed])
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


func fresh() -> GameLogic:
	var logic := GL.new()
	logic.set_roll_queue([])
	return logic


func find_event(events: Array, event_type: String) -> Dictionary:
	for event in events:
		if event.get("type", "") == event_type:
			return event
	return {}


func count_events(events: Array, event_type: String) -> int:
	var n := 0
	for event in events:
		if event.get("type", "") == event_type:
			n += 1
	return n


func boss_logic(bosses_defeated_count: int, area_id: String = "glade") -> GameLogic:
	var logic := fresh()
	logic.hero["total_victories"] = 13
	logic.bosses_defeated = bosses_defeated_count
	logic.stage_area_battle(area_id)
	logic.set_battle_over(true)
	logic.challenge_boss()
	return logic


# ---------------------------------------------------------------------------
func _test_area_table() -> void:
	check_eq(GL.AREAS.size(), 8, "eight areas in v7 (5 + Chapter 2)")
	var ids: Array = []
	for area in GL.AREAS:
		ids.append(area["id"])
	check_eq(ids, ["glade", "caves", "frost", "ridge", "citadel", "harbor", "library", "summit"], "area order glade->...->citadel->harbor->library->summit (v7)")
	var frost := GL.area_by_id("frost")
	check_eq(frost["name"], "Frost Hollow", "frost display name")
	check_eq(frost["unlock_victories"], 5, "frost unlocks at 5 victories")
	check_eq(frost["enemy_scale"], 3, "frost enemy scale 3")
	var ridge := GL.area_by_id("ridge")
	check_eq(ridge["name"], "Ember Peak", "ridge display name is Ember Peak (id unchanged)")
	check_eq(ridge["unlock_victories"], 7, "ridge unlock unchanged from Kotlin")
	check_eq(ridge["enemy_scale"], 4, "ridge scale unchanged from Kotlin")
	check_eq(GL.area_by_id("citadel")["unlock_victories"], 13, "citadel unlock unchanged")
	check_eq(GL.area_index("glade"), 0, "area_index glade")
	check_eq(GL.area_index("frost"), 2, "area_index frost")
	check_eq(GL.area_index("citadel"), 4, "area_index citadel")
	check_eq(GL.area_index("nowhere"), -1, "area_index unknown = -1")
	check(not GL.area_unlocked("frost", 4), "frost locked at 4 victories")
	check(GL.area_unlocked("frost", 5), "frost unlocked at 5 victories")
	check(not GL.area_unlocked("ridge", 6), "ridge locked at 6")
	check(GL.area_unlocked("ridge", 7), "ridge unlocked at 7")
	check(GL.area_unlocked("glade", 0), "glade always unlocked")
	check(not GL.area_unlocked("nowhere", 99), "unknown area never unlocked")


func _test_roster_rotation() -> void:
	# Frost rotation by (level - 1) % 4
	check_eq(GL.next_enemy(1, "frost")["id"], "frost_slime", "frost L1 = frost slime")
	check_eq(GL.next_enemy(2, "frost")["id"], "frost_wolf", "frost L2 = frost wolf")
	check_eq(GL.next_enemy(3, "frost")["id"], "ice_golem", "frost L3 = ice golem")
	check_eq(GL.next_enemy(4, "frost")["id"], "frost_acolyte", "frost L4 = frost acolyte")
	check_eq(GL.next_enemy(5, "frost")["id"], "frost_slime", "frost L5 cycles")
	check_eq(GL.next_enemy(8, "frost")["id"], "frost_acolyte", "frost L8 = cycle 3")
	# Ridge (Ember Peak) rotation
	check_eq(GL.next_enemy(1, "ridge")["id"], "ember_wolf", "ridge L1 = ember wolf")
	check_eq(GL.next_enemy(2, "ridge")["id"], "ash_hound", "ridge L2 = ash hound")
	check_eq(GL.next_enemy(3, "ridge")["id"], "magma_imp", "ridge L3 = magma imp")
	check_eq(GL.next_enemy(4, "ridge")["id"], "ridge_drake_whelp", "ridge L4 = drake whelp")
	check_eq(GL.next_enemy(5, "ridge")["id"], "ember_wolf", "ridge L5 cycles")
	# Citadel rotation
	check_eq(GL.next_enemy(1, "citadel")["id"], "citadel_sentinel", "citadel L1 = sentinel")
	check_eq(GL.next_enemy(2, "citadel")["id"], "void_acolyte", "citadel L2 = void acolyte")
	check_eq(GL.next_enemy(3, "citadel")["id"], "warden_elite", "citadel L3 = warden elite")
	check_eq(GL.next_enemy(4, "citadel")["id"], "obsidian_warden", "citadel L4 = obsidian warden")
	check_eq(GL.next_enemy(5, "citadel")["id"], "citadel_sentinel", "citadel L5 cycles")
	# Caves + glade rotations unchanged from v3/Kotlin
	check_eq(GL.next_enemy(1, "caves")["id"], "ember_imp", "caves L1 still imp")
	check_eq(GL.next_enemy(3, "caves")["id"], "stone_golem", "caves L3 still golem")
	check_eq(GL.next_enemy(1, "glade")["id"], "moss_slime", "glade L1 still Kotlin cycle")
	check_eq(GL.next_enemy(4, "glade")["id"], "obsidian_warden", "glade L4 still Kotlin cycle")
	# area_roster() helper agrees with next_enemy
	check_eq(GL.area_roster("frost"), ["frost_slime", "frost_wolf", "ice_golem", "frost_acolyte"], "area_roster frost")
	check_eq(GL.area_roster("ridge"), ["ember_wolf", "ash_hound", "magma_imp", "ridge_drake_whelp"], "area_roster ridge")
	check_eq(GL.area_roster("citadel"), ["citadel_sentinel", "void_acolyte", "warden_elite", "obsidian_warden"], "area_roster citadel")
	check_eq(GL.area_roster("glade"), ["moss_slime", "cave_goblin", "ember_wolf", "obsidian_warden"], "area_roster glade = Kotlin cycle")
	# Every roster id resolves to a real family (no typo'd ids)
	for area_id in GL.AREA_ROSTERS:
		for family_id in GL.AREA_ROSTERS[area_id]:
			check_eq(GL.family_by_id(String(family_id))["id"], family_id, "roster id %s is a real family" % family_id)


func _test_new_family_scaling() -> void:
	# Frost (scale = level + 3)
	var e := GL.make_enemy("frost_slime", 1, "frost") # scale 4
	check_eq(e["name"], "Frost Slime", "frost slime name (v7 naming fix)")
	check_eq(e["hp"], 62, "frost slime hp = 30 + 4*8")
	check_eq(e["attack"], 14, "frost slime atk = 6 + 4*2")
	check_eq(e["defense"], 3, "frost slime def = 1 + 4/2")
	check_eq(e["gold_reward"], 24, "frost slime gold = 12 + 4*3")
	check_eq(e["xp_reward"], 36, "frost slime xp = 16 + 4*5")
	check_eq(e["drop"], "Frost Gel", "frost slime drop")
	check_eq(e["enraged"], false, "regular enemies start unenraged")
	e = GL.make_enemy("frost_wolf", 2, "frost") # scale 5
	check_eq(e["hp"], 82, "frost wolf hp = 42 + 5*8")
	check_eq(e["attack"], 16, "frost wolf atk")
	check_eq(e["defense"], 3, "frost wolf def = 1 + 5/2 (int div)")
	e = GL.make_enemy("ice_golem", 3, "frost") # scale 6
	check_eq(e["name"], "Frost Ice Golem", "ice golem name")
	check_eq(e["hp"], 108, "ice golem hp = 60 + 6*8")
	check_eq(e["defense"], 4, "ice golem def = 1 + 6/2")
	e = GL.make_enemy("frost_acolyte", 4, "frost") # scale 7
	check_eq(e["hp"], 94, "frost acolyte hp = 38 + 7*8")
	check_eq(e["attack"], 20, "frost acolyte atk")
	# Ridge / Ember Peak (scale = level + 4)
	e = GL.make_enemy("ember_wolf", 1, "ridge") # scale 5
	check_eq(e["name"], "Ember Wolf", "ridge wolf name (v7 naming fix)")
	check_eq(e["hp"], 79, "ridge wolf hp = 39 + 5*8")
	e = GL.make_enemy("ash_hound", 2, "ridge") # scale 6
	check_eq(e["name"], "Ember Ash Hound", "ash hound name")
	check_eq(e["hp"], 92, "ash hound hp = 44 + 6*8")
	e = GL.make_enemy("magma_imp", 3, "ridge") # scale 7
	check_eq(e["hp"], 92, "magma imp hp = 36 + 7*8")
	check_eq(e["defense"], 4, "magma imp def = 1 + 7/2 (int div)")
	e = GL.make_enemy("ridge_drake_whelp", 4, "ridge") # scale 8
	check_eq(e["name"], "Ember Drake Whelp", "drake whelp name")
	check_eq(e["hp"], 116, "drake whelp hp = 52 + 8*8")
	check_eq(e["attack"], 22, "drake whelp atk = 6 + 8*2")
	check_eq(e["defense"], 5, "drake whelp def = 1 + 8/2")
	# Citadel (scale = level + 7)
	e = GL.make_enemy("citadel_sentinel", 1, "citadel") # scale 8
	check_eq(e["name"], "Obsidian Citadel Sentinel", "sentinel name")
	check_eq(e["hp"], 122, "sentinel hp = 58 + 8*8")
	e = GL.make_enemy("void_acolyte", 2, "citadel") # scale 9
	check_eq(e["hp"], 118, "void acolyte hp = 46 + 9*8")
	check_eq(e["defense"], 5, "void acolyte def = 1 + 9/2 (int div)")
	e = GL.make_enemy("warden_elite", 3, "citadel") # scale 10
	check_eq(e["name"], "Obsidian Warden Elite", "warden elite name")
	check_eq(e["hp"], 146, "warden elite hp = 66 + 10*8")
	check_eq(e["attack"], 26, "warden elite atk")
	# Scaling is area-driven, not family-driven: same family, different area
	check_eq(GL.make_enemy("frost_slime", 1, "glade")["hp"], 38, "frost slime in glade hp = 30 + 1*8")
	check_eq(GL.make_enemy("frost_slime", 1, "glade")["name"], "Frost Slime", "no prefix in glade")


func _test_travel_unlocks() -> void:
	var logic := fresh()
	check_eq(find_event(logic.travel("frost"), "rejected")["reason"], "area_locked", "frost locked at 0 victories")
	logic.hero["total_victories"] = 4
	check_eq(find_event(logic.travel("frost"), "rejected")["reason"], "area_locked", "frost locked at 4 victories")
	logic.hero["total_victories"] = 5
	logic.travel("frost")
	check_eq(logic.current_area, "frost", "travelled to frost at 5 victories")
	check_eq(logic.enemy["id"], "frost_slime", "frost arrival foe at hero L1")
	check_eq(find_event(logic.travel("ridge"), "rejected")["reason"], "area_locked", "ridge locked at 5 victories")
	logic.hero["total_victories"] = 7
	logic.travel("ridge")
	check_eq(logic.current_area, "ridge", "travelled to ridge at 7")
	check_eq(logic.enemy["id"], "ember_wolf", "ridge arrival foe at hero L1")
	check_eq(find_event(logic.travel("citadel"), "rejected")["reason"], "area_locked", "citadel locked at 7")
	logic.hero["total_victories"] = 13
	logic.travel("citadel")
	check_eq(logic.enemy["id"], "citadel_sentinel", "citadel arrival foe at hero L1")
	# stage_area_battle (title select path) stages frost foes too
	logic = fresh()
	logic.hero["level"] = 3
	logic.stage_area_battle("frost")
	check_eq(logic.current_enemy_id(), "ice_golem", "stage_area_battle frost L3 = ice golem")
	check_eq(logic.enemy["hp"], 108, "staged ice golem scaled hp")


func _test_boss_mapping() -> void:
	check_eq(GL.boss_kind_id(0), "boss_guardian", "boss kind 0 = guardian")
	check_eq(GL.boss_kind_id(1), "boss_frost", "boss kind 1 = frost")
	check_eq(GL.boss_kind_id(2), "boss_storm", "boss kind 2 = storm")
	check_eq(GL.boss_kind_id(3), "boss_guardian", "boss kind rotation wraps")
	check_eq(GL.boss_kind_id(4), "boss_frost", "boss kind 4 = frost")
	# Per-area prefix mapping (Kotlin parity: area display name + kind)
	check_eq(GL.boss_enemy(0, 1, "frost")["name"], "Frost Hollow Guardian", "frost guardian name")
	check_eq(GL.boss_enemy(1, 1, "frost")["name"], "Frost Hollow Frost Colossus", "frost colossus name")
	check_eq(GL.boss_enemy(2, 5, "ridge")["name"], "Ember Peak Storm Drake", "ridge storm drake name")
	check_eq(GL.boss_enemy(0, 9, "citadel")["name"], "Obsidian Citadel Guardian", "citadel guardian name")
	check_eq(GL.boss_enemy(2, 9, "citadel")["id"], "boss_storm", "citadel storm id")
	# Boss scaling uses area enemy_scale: frost colossus at hero L2 -> level 5
	var b := GL.boss_enemy(1, 2, "frost")
	check_eq(b["hp"], 185, "frost colossus hp = 125 + 5*12")
	check_eq(b["attack"], 23, "frost colossus atk = 10 + 55/4 (int div)")
	check_eq(b["defense"], 7, "frost colossus def = 4 + 15/4 (int div)")
	check_eq(b["base_attack"], 23, "boss base_attack recorded")
	check_eq(b["enraged"], false, "boss starts unenraged")
	# challenge_boss in the frost area spawns the frost-prefixed boss
	var logic := boss_logic(1, "frost")
	check_eq(logic.enemy["name"], "Frost Hollow Frost Colossus", "challenge_boss in frost")
	check_eq(logic.boss_phase(), 1, "fresh boss is phase 1")
	check(not logic.is_boss_enraged(), "fresh boss not enraged")


func _test_boss_enrage() -> void:
	# Rounding rule: attack +25%, halves away from zero
	check_eq(GL.boss_enrage_attack(14), 18, "enrage atk 14 -> 18 (17.5 rounds up)")
	check_eq(GL.boss_enrage_attack(12), 15, "enrage atk 12 -> 15")
	check_eq(GL.boss_enrage_attack(10), 13, "enrage atk 10 -> 13 (12.5 rounds up)")
	check_eq(GL.boss_enrage_attack(16), 20, "enrage atk 16 -> 20")
	check_eq(GL.boss_enrage_attack(7), 9, "enrage atk 7 -> 9 (8.75)")

	# Guardian (glade L1): hp 125, atk 14, def 3. Hero strike deals 15.
	# 30% of 125 = 37.5. From 40 hp a strike leaves 25 -> enrage.
	var logic := boss_logic(0)
	logic.enemy["hp"] = 40
	logic.set_roll_queue([0.99, 0.99])
	var events := logic.act(GL.Action.ATTACK)
	var enrage := find_event(events, "boss_enrage")
	check_eq(enrage.get("type", ""), "boss_enrage", "enrage event fires crossing 30%")
	check_eq(enrage["attack_before"], 14, "enrage attack_before")
	check_eq(enrage["attack_after"], 18, "enrage attack_after = round(14*1.25)")
	check_eq(enrage["phase"], 2, "enrage event phase 2")
	check_eq(enrage["kind"], "boss_enrage", "enrage scene kind")
	check_eq(logic.enemy["attack"], 18, "boss attack boosted")
	check(logic.is_boss_enraged(), "is_boss_enraged true")
	check_eq(logic.boss_phase(), 2, "boss_phase 2 after enrage")
	# Boosted attack applies on the same round's enemy turn: raw 18 - 5 = 13
	check_eq(find_event(events, "enemy_strike")["damage"], 13, "enraged strike deals 13")
	check_eq(logic.hero["hp"], 87, "hero hp after enraged strike")
	# Enrage fires ONCE: second crossing strike emits no new event, no re-boost
	logic.set_roll_queue([0.99, 0.99])
	events = logic.act(GL.Action.ATTACK) # 25 - 15 = 10 hp
	check_eq(count_events(events, "boss_enrage"), 0, "enrage does not re-fire")
	check_eq(logic.enemy["attack"], 18, "attack not boosted twice")
	# Snapshot exposes phase/enrage
	check_eq(logic.snapshot()["boss_enraged"], true, "snapshot boss_enraged")
	check_eq(logic.snapshot()["boss_phase"], 2, "snapshot boss_phase")

	# Exact-threshold edge: HP landing exactly ON 30% does not enrage (strict <)
	logic = boss_logic(0)
	logic.enemy["max_hp"] = 100
	logic.enemy["hp"] = 45
	logic.set_roll_queue([0.99, 0.99])
	events = logic.act(GL.Action.ATTACK) # 45 - 15 = 30 = exactly 30%
	check_eq(count_events(events, "boss_enrage"), 0, "exactly 30% does not enrage")
	check(not logic.is_boss_enraged(), "not enraged at exactly 30%")
	logic.set_roll_queue([0.99, 0.99])
	events = logic.act(GL.Action.ATTACK) # 30 - 15 = 15 < 30
	check_eq(count_events(events, "boss_enrage"), 1, "below 30% enrages")

	# A killing blow never enrages (victory instead)
	logic = boss_logic(0)
	logic.enemy["hp"] = 10
	logic.set_roll_queue([0.99])
	events = logic.act(GL.Action.ATTACK)
	check_eq(count_events(events, "boss_enrage"), 0, "killing blow does not enrage")
	check(logic.victory(), "killing blow wins")

	# Non-bosses never enrage
	logic = fresh()
	logic.enemy["hp"] = 20 # opening slime, max 36: strike leaves 4 (< 30%)
	logic.set_roll_queue([0.99, 0.99])
	events = logic.act(GL.Action.ATTACK)
	check_eq(count_events(events, "boss_enrage"), 0, "non-boss does not enrage")
	check_eq(logic.boss_phase(), 1, "non-boss phase 1")

	# Burn tick crossing the line enrages before the enemy strike.
	# Guardian max 125 (30% = 37.5). hp 53 -> strike 15 -> 38 (no enrage yet)
	# -> flame burn 4 -> 34 (< 37.5) -> enrage -> strike raw 18 - 5 = 13.
	logic = boss_logic(0)
	logic.hero["flame_rank"] = 1
	logic.enemy["hp"] = 53
	logic.set_roll_queue([0.99, 0.99])
	events = logic.act(GL.Action.ATTACK)
	check_eq(find_event(events, "burn")["damage"], 4, "burn tick 4 before enrage check")
	check_eq(count_events(events, "boss_enrage"), 1, "burn crossing enrages")
	check_eq(find_event(events, "enemy_strike")["damage"], 13, "burn-enraged strike uses boosted attack")
	check_eq(logic.hero["hp"], 87, "hero hp after burn-enraged strike")

	# Split-turn API: enrage event arrives with the player phase
	logic = boss_logic(0)
	logic.enemy["hp"] = 40
	logic.set_roll_queue([0.99, 0.99])
	events = logic.player_attack()
	check_eq(count_events(events, "boss_enrage"), 1, "split API: enrage in player phase")
	check_eq(logic.hero["hp"], 100, "split API: hero untouched before enemy turn")
	events = logic.enemy_turn()
	check_eq(find_event(events, "enemy_strike")["damage"], 13, "split API: enraged enemy strike")


func _test_boss_nova_and_embers_enraged() -> void:
	# Nova period (every 3rd enemy turn) and embers (every 4th) still hold
	# while enraged; nova math uses the boosted attack.
	# Guardian atk 14 -> enraged 18; raw vs hero def 5 = 13.
	var logic := boss_logic(0)
	logic.enemy["hp"] = 36 # strike -> 21 (< 37.5) enrages on turn 1
	logic.set_roll_queue([0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99])
	var events := logic.act(GL.Action.ATTACK) # turn 1: raw 13
	check_eq(find_event(events, "enemy_strike")["boss_nova"], false, "no nova turn 1")
	check_eq(logic.hero["hp"], 87, "turn 1 enraged hit 13")
	events = logic.act(GL.Action.DEFEND) # turn 2: guarded int(13/2) = 6
	check_eq(find_event(events, "enemy_strike")["boss_nova"], false, "no nova turn 2")
	check_eq(logic.hero["hp"], 81, "turn 2 guarded hit 6")
	events = logic.act(GL.Action.DEFEND) # turn 3: nova guarded int(6*1.4) = 8
	var strike := find_event(events, "enemy_strike")
	check_eq(strike["boss_nova"], true, "nova on turn 3")
	check_eq(strike["damage"], 8, "enraged guarded nova = int(6*1.4)")
	check_eq(count_events(events, "embers"), 0, "no embers on turn 3")
	check_eq(logic.hero["hp"], 73, "hp after enraged nova")
	events = logic.act(GL.Action.ATTACK) # turn 4: raw 13 + embers 3 (enemy 21-15=6)
	check_eq(find_event(events, "enemy_strike")["boss_nova"], false, "no nova turn 4")
	check_eq(find_event(events, "embers")["damage"], 3, "embers on turn 4")
	check_eq(logic.hero["hp"], 57, "73 - 13 - 3 embers")
	events = logic.act(GL.Action.DEFEND) # turn 5: guarded 6
	check_eq(count_events(events, "embers"), 0, "no embers on turn 5")
	events = logic.act(GL.Action.DEFEND) # turn 6: nova again
	check_eq(find_event(events, "enemy_strike")["boss_nova"], true, "nova on turn 6 (period 3)")
	check_eq(logic.hero["hp"], 43, "57 - 6 - 8 second nova")


func _test_last_boss_defeated_area() -> void:
	var logic := fresh()
	check_eq(logic.last_boss_defeated_area, "", "no boss defeated initially")
	# Glade boss victory records "glade"
	logic = boss_logic(0, "glade")
	logic.enemy["hp"] = 1
	logic.set_roll_queue([0.99])
	var events := logic.act(GL.Action.ATTACK)
	check_eq(logic.last_boss_defeated_area, "glade", "glade boss victory recorded")
	check_eq(find_event(events, "victory")["is_boss"], true, "victory event flags boss")
	check_eq(find_event(events, "victory")["area"], "glade", "victory event area")
	# Frost boss victory overwrites it
	logic.stage_area_battle("frost")
	logic.set_battle_over(true)
	logic.challenge_boss()
	logic.enemy["hp"] = 1
	logic.set_roll_queue([0.99])
	logic.act(GL.Action.ATTACK)
	check_eq(logic.last_boss_defeated_area, "frost", "frost boss victory recorded")
	check_eq(logic.bosses_defeated, 2, "two bosses defeated")
	# A normal victory does not change it
	logic.stage_area_battle("caves")
	logic.start_battle()
	logic.enemy["hp"] = 1
	logic.set_roll_queue([0.99, 0.99])
	logic.act(GL.Action.ATTACK)
	check_eq(logic.last_boss_defeated_area, "frost", "normal victory leaves boss flag")
	# Snapshot + save round-trip carry it
	check_eq(logic.snapshot()["last_boss_defeated_area"], "frost", "snapshot boss area")
	var path := "user://test_v4_save.json"
	GL.reset_save(path)
	check(logic.save_game(path), "save with boss area succeeds")
	var loaded := fresh()
	check(loaded.load_game(path), "load succeeds")
	check_eq(loaded.last_boss_defeated_area, "frost", "boss area round-trips through save")
	GL.reset_save(path)


func _test_warden_elite_rules() -> void:
	# "Obsidian Warden Elite": Warden name (2 shards) + Obsidian Shard drop
	# (+1) = 3 shards; "Elite" name progresses elite_breaker.
	var logic := fresh()
	logic.stage_area_battle("citadel")
	logic.start_battle("warden_elite")
	logic.enemy["hp"] = 1
	logic.set_roll_queue([0.99, 0.99]) # crit roll, bonus roll (0.99 = no Warden Plate)
	var victory_event := find_event(logic.act(GL.Action.ATTACK), "victory")
	check_eq(victory_event["shards"], 3, "warden elite yields 3 shards")
	var elite_progress := -1
	for quest in logic.quests:
		if quest["id"] == "elite_breaker":
			elite_progress = int(quest["progress"])
	check_eq(elite_progress, 1, "warden elite progresses elite_breaker")
	check_eq(int(logic.inventory["Obsidian Shard"]), 1, "warden elite drop banked")


func _test_model_maps() -> void:
	# Every v4 family has a model entry whose file exists in the project.
	var v4_families := ["frost_slime", "frost_wolf", "ice_golem", "frost_acolyte",
		"ash_hound", "magma_imp", "ridge_drake_whelp",
		"citadel_sentinel", "void_acolyte", "warden_elite"]
	for family_id in v4_families:
		check(GL.FAMILY_MODELS.has(family_id), "FAMILY_MODELS covers %s" % family_id)
		var asset := String(GL.FAMILY_MODELS[family_id]["asset"])
		check(FileAccess.file_exists(asset), "model file exists for %s (%s)" % [family_id, asset])
		check(float(GL.FAMILY_MODELS[family_id]["target_height"]) > 0.0, "target height set for %s" % family_id)
	# Boss models: one per kind, files exist.
	for kind_id in ["boss_frost", "boss_storm", "boss_guardian"]:
		check(GL.BOSS_MODELS.has(kind_id), "BOSS_MODELS covers %s" % kind_id)
		check(FileAccess.file_exists(String(GL.BOSS_MODELS[kind_id]["asset"])), "boss model file exists for %s" % kind_id)
	check_eq(GL.BOSS_MODELS["boss_storm"]["scale_mult"], 2.2, "storm drake scale 2.2x")
	# The two new downloads are present and loadable (post-import).
	check(FileAccess.file_exists("res://assets/drake_whelp.glb"), "drake_whelp.glb present")
	check(FileAccess.file_exists("res://assets/sentinel.glb"), "sentinel.glb present")
	if ResourceLoader.exists("res://assets/drake_whelp.glb"):
		var drake_inst: Node = load("res://assets/drake_whelp.glb").instantiate()
		var drake_anim := _find_animation_player(drake_inst)
		check(drake_anim != null, "drake has an AnimationPlayer")
		if drake_anim:
			check(drake_anim.has_animation("DragonArmature|Dragon_Attack"), "drake attack clip")
			check(drake_anim.has_animation("DragonArmature|Dragon_Hit"), "drake hit clip")
			check(drake_anim.has_animation("DragonArmature|Dragon_Death"), "drake death clip")
			check(drake_anim.has_animation("DragonArmature|Dragon_Flying"), "drake flying clip")
		drake_inst.free()
	if ResourceLoader.exists("res://assets/sentinel.glb"):
		var sentinel_inst: Node = load("res://assets/sentinel.glb").instantiate()
		var sentinel_anim := _find_animation_player(sentinel_inst)
		check(sentinel_anim != null, "sentinel has an AnimationPlayer")
		if sentinel_anim:
			check(sentinel_anim.has_animation("Idle"), "sentinel idle clip")
			check(sentinel_anim.has_animation("1H_Melee_Attack_Chop"), "sentinel attack clip")
			check(sentinel_anim.has_animation("Death_C_Skeletons"), "sentinel death clip")
		sentinel_inst.free()


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null


func _count_nodes(node: Node) -> int:
	var n := 1
	for child in node.get_children():
		n += _count_nodes(child)
	return n


func _count_class(node: Node, klass: String) -> int:
	var n := 1 if node.is_class(klass) else 0
	for child in node.get_children():
		n += _count_class(child, klass)
	return n


func _test_stage_builders() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	# Glade/caves/unknown keep battle.gd's builders: dispatcher returns {}
	check_eq(AV4.build_for_area("glade", rng), {}, "glade not handled by areas_v4")
	check_eq(AV4.build_for_area("caves", rng), {}, "caves not handled by areas_v4")
	check_eq(AV4.build_for_area("nowhere", rng), {}, "unknown area returns {}")

	var env_keys := ["root", "area_id", "display_name", "sky_top_color", "sky_horizon_color",
		"ground_bottom_color", "ground_horizon_color", "ambient_color", "ambient_energy",
		"fog_color", "fog_density", "sun_color", "sun_energy", "rim_color", "rim_energy",
		"lava_lights", "floating_shards", "aurora_bands"]

	# Frost Hollow
	var frost := AV4.build_for_area("frost", rng)
	for key in env_keys:
		check(frost.has(key), "frost stage has key %s" % key)
	check_eq(frost["area_id"], "frost", "frost stage area id")
	check_eq(frost["display_name"], "Frost Hollow", "frost stage display name")
	var froot: Node3D = frost["root"]
	check(froot is Node3D, "frost root is Node3D")
	check(_count_nodes(froot) > 60, "frost stage is fully built (>60 nodes)")
	check(_count_class(froot, "GPUParticles3D") >= 2, "frost has snowfall + stars particles")
	check(_count_class(froot, "SpotLight3D") >= 1, "frost has pool light")
	check(_count_class(froot, "OmniLight3D") >= 1, "frost has crystal light")
	check_eq(frost["aurora_bands"].size(), 4, "frost aurora has 4 bands")
	check_eq(frost["lava_lights"].size(), 0, "frost has no lava lights")
	check(float(frost["fog_density"]) > 0.0, "frost fog density set")
	froot.free()

	# Ember Peak
	var ember := AV4.build_for_area("ridge", rng)
	for key in env_keys:
		check(ember.has(key), "ember stage has key %s" % key)
	check_eq(ember["area_id"], "ridge", "ember stage area id")
	check_eq(ember["display_name"], "Ember Peak", "ember stage display name")
	var eroot: Node3D = ember["root"]
	check(_count_nodes(eroot) > 60, "ember stage is fully built (>60 nodes)")
	check_eq(ember["lava_lights"].size(), 8, "ember has 4 pool + 4 vent lava lights")
	check(_count_class(eroot, "GPUParticles3D") >= 6, "ember has ashfall + vent + mote particles")
	check(_count_class(eroot, "OmniLight3D") >= 8, "ember omni lights present")
	eroot.free()

	# Obsidian Citadel
	var citadel := AV4.build_for_area("citadel", rng)
	for key in env_keys:
		check(citadel.has(key), "citadel stage has key %s" % key)
	check_eq(citadel["area_id"], "citadel", "citadel stage area id")
	var croot: Node3D = citadel["root"]
	check(_count_nodes(croot) > 60, "citadel stage is fully built (>60 nodes)")
	check_eq(citadel["floating_shards"].size(), 8, "citadel has 8 floating shards")
	var shards_have_meta := true
	for shard in citadel["floating_shards"]:
		if not shard.has_meta("base_y") or not shard.has_meta("phase"):
			shards_have_meta = false
	check(shards_have_meta, "floating shards carry base_y/phase meta")
	check(_count_class(croot, "GPUParticles3D") >= 2, "citadel has motes + stars particles")
	check(_count_class(croot, "SpotLight3D") >= 2, "citadel has pool + rim spots")
	croot.free()

	# Null rng falls back to a fixed seed (builders stay pure/deterministic)
	var frost2 := AV4.build_frost_hollow()
	check(frost2["root"] != null, "frost builds with null rng")
	(frost2["root"] as Node3D).free()
