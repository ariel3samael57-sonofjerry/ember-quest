extends SceneTree

# Preload (not the global class name) so the test runs even before the
# project has generated its global script class cache.
const GL := preload("game_logic.gd")

## Headless tests for game_logic.gd (Ember Quest battle port).
## Run:  godot --headless -s res://test_logic.gd   (from the project root)
## Exits 0 when all checks pass, 1 otherwise. No scene/UI required.
##
## Verified 2026-12-10 on Godot 4.7 headless: 237 passed, 0 failed.
## Run with the project toolchain, e.g.:
##   ../godot-toolchain/Godot_v4.7-stable_linux.x86_64 --headless -s test_logic.gd
## Every expected value below is hand-derived from the Kotlin formulas
## cited in game_logic.gd (and cross-checked against an independent
## transliteration of BattleEngine.act()).
##
## Tests drive GameLogic with scripted roll queues. Roll order per Kotlin
## act(): crit roll (strike actions), then bonus-drop roll (victory) or
## dodge roll (enemy turn). 0.99 = "no crit / no dodge / no bonus drop"
## at default chances (crit 0.15, dodge 0.10).

var _passed := 0
var _failed := 0


func _init() -> void:
	_test_starting_state()
	_test_enemy_scaling()
	_test_attack_damage()
	_test_damage_floor()
	_test_skills_and_cooldowns()
	_test_defend()
	_test_potion()
	_test_dodge_and_evade()
	_test_equipment_bonuses()
	_test_victory_rewards_and_quests()
	_test_bonus_drop_and_shards()
	_test_level_up()
	_test_boss()
	_test_boss_status_effects()
	_test_burn_cannot_kill()
	_test_defeat()
	_test_split_turn_api()
	_test_story_and_travel()
	_test_rng_determinism()
	_test_misc_rules()
	_test_scene_contract()
	_test_save_roundtrip()
	print("TEST_LOGIC: %d passed, %d failed" % [_passed, _failed])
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


func quest_progress(logic: GameLogic, quest_id: String) -> int:
	for quest in logic.quests:
		if quest["id"] == quest_id:
			return int(quest["progress"])
	return -1


# ---------------------------------------------------------------------------
func _test_starting_state() -> void:
	var logic := fresh()
	# Hero defaults, GameModels.kt:3-12
	check_eq(logic.hero["name"], "Ash the Wanderer", "hero name")
	check_eq(logic.hero["level"], 1, "hero level")
	check_eq(logic.hero["hp"], 100, "hero hp")
	check_eq(logic.hero["max_hp"], 100, "hero max hp")
	check_eq(logic.hero["attack"], 18, "hero attack")
	check_eq(logic.hero["defense"], 5, "hero defense")
	check_eq(logic.hero["gold"], 0, "hero gold")
	check_eq(logic.hero["potions"], 2, "hero potions")
	check_eq(logic.hero["xp"], 0, "hero xp")
	check_eq(logic.critical_chance, 0.15, "default crit chance")
	check_eq(logic.dodge_chance, 0.10, "default dodge chance")
	# Hard-coded opening enemy, GameModels.kt:35 (differs from next_enemy(1) — quirk)
	check_eq(logic.enemy["name"], "Moss Slime", "opening enemy")
	check_eq(logic.enemy["hp"], 36, "opening enemy hp")
	check_eq(logic.enemy["attack"], 9, "opening enemy attack (quirk: scaled would be 8)")
	check_eq(logic.enemy["defense"], 2, "opening enemy defense (quirk: scaled would be 1)")
	check_eq(logic.enemy["gold_reward"], 12, "opening enemy gold")
	check_eq(logic.enemy["xp_reward"], 18, "opening enemy xp")


func _test_enemy_scaling() -> void:
	# nextEnemy cycle + scaling, BattleEngine.kt:173-192. Glade scale = level.
	var l1 := GL.next_enemy(1, "glade")
	check_eq(l1["name"], "Moss Slime", "L1 enemy")
	check_eq(l1["hp"], 36, "L1 hp = 28 + 1*8")
	check_eq(l1["attack"], 8, "L1 atk = 6 + 1*2")
	check_eq(l1["defense"], 1, "L1 def = 1 + 1/2 (int div)")
	check_eq(l1["gold_reward"], 15, "L1 gold = 12 + 1*3")
	check_eq(l1["xp_reward"], 21, "L1 xp = 16 + 1*5")
	var l2 := GL.next_enemy(2, "glade")
	check_eq(l2["name"], "Cave Goblin", "L2 enemy")
	check_eq(l2["hp"], 50, "L2 hp = 34 + 2*8")
	check_eq(l2["attack"], 10, "L2 atk")
	check_eq(l2["defense"], 2, "L2 def = 1 + 2/2")
	var l3 := GL.next_enemy(3, "glade")
	check_eq(l3["name"], "Ember Wolf", "L3 enemy")
	check_eq(l3["hp"], 63, "L3 hp = 39 + 3*8")
	var l4 := GL.next_enemy(4, "glade")
	check_eq(l4["name"], "Obsidian Warden", "L4 enemy")
	check_eq(l4["hp"], 80, "L4 hp = 48 + 4*8")
	check_eq(l4["defense"], 3, "L4 def = 1 + 4/2")
	check_eq(GL.next_enemy(5, "glade")["name"], "Moss Slime", "L5 cycles back to slime")
	# Area scaling + name prefix (BattleEngine.kt:182-184).
	# v3: caves rotate the cavern roster (imp/goblin/golem/warden).
	var caves := GL.next_enemy(1, "caves") # scale = 1 + 2 = 3, roster[0] = ember_imp
	check_eq(caves["name"], "Whispering Ember Imp", "caves prefix = first word of area name")
	check_eq(caves["hp"], 56, "caves L1 imp hp = 32 + 3*8")
	check_eq(caves["id"], "ember_imp", "caves L1 id")
	check_eq(GL.next_enemy(2, "caves")["id"], "cave_goblin", "caves L2 = goblin")
	var golem := GL.next_enemy(3, "caves") # scale = 3 + 2 = 5
	check_eq(golem["id"], "stone_golem", "caves L3 = golem")
	check_eq(golem["hp"], 96, "caves L3 golem hp = 56 + 5*8")
	check_eq(golem["attack"], 16, "caves L3 golem atk = 6 + 5*2")
	check_eq(golem["defense"], 3, "caves L3 golem def = 1 + 5/2 (int div)")
	check_eq(GL.next_enemy(4, "caves")["id"], "obsidian_warden", "caves L4 = warden")
	check_eq(GL.next_enemy(5, "caves")["id"], "ember_imp", "caves L5 cycles to imp")
	# v4: ridge/citadel rotate their own rosters (supersedes Kotlin cycle parity).
	check_eq(GL.next_enemy(1, "ridge")["id"], "ember_wolf", "ridge L1 = v4 ridge roster cycle 0")
	var citadel_warden := GL.make_enemy("obsidian_warden", 4, "citadel") # scale = 4 + 7 = 11
	check_eq(citadel_warden["name"], "Obsidian Obsidian Warden", "citadel warden double-prefix quirk")
	check_eq(citadel_warden["hp"], 136, "citadel warden hp = 48 + 11*8")
	# start_battle roster at hero level 1 in the Glade (scale 1 for every family)
	var logic := fresh()
	logic.start_battle("cave_goblin")
	check_eq(logic.enemy["hp"], 42, "start_battle goblin hp = 34 + 8")
	logic.start_battle("ember_wolf")
	check_eq(logic.enemy["hp"], 47, "start_battle wolf hp = 39 + 8")
	logic.start_battle("obsidian_warden")
	check_eq(logic.enemy["hp"], 56, "start_battle warden hp = 48 + 8")
	check_eq(logic.enemy["bonus_drop"], "Warden Plate", "warden bonus drop")
	check_eq(logic.enemy["bonus_drop_chance"], 0.16, "warden bonus chance")


func _test_attack_damage() -> void:
	# base = (18 - 2) * 1.0 = 16; crit = int(16 * 1.5) = 24 (BattleEngine.kt:30-31)
	var logic := fresh()
	logic.set_roll_queue([0.99, 0.99])
	var events := logic.act(GL.Action.ATTACK)
	var strike := find_event(events, "player_strike")
	check_eq(strike["damage"], 16, "attack damage 16")
	check_eq(strike["critical"], false, "roll 0.99 no crit")
	check_eq(logic.enemy["hp"], 20, "enemy hp 36 - 16")
	check_eq(logic.hero["hp"], 96, "enemy hits back for 9 - 5 = 4")
	# Crit
	logic = fresh()
	logic.set_roll_queue([0.10, 0.99])
	strike = find_event(logic.act(GL.Action.ATTACK), "player_strike")
	check_eq(strike["critical"], true, "roll 0.10 < 0.15 crits")
	check_eq(strike["damage"], 24, "crit damage int(16*1.5)")
	# Boundary: roll == chance does NOT crit (strict <, BattleEngine.kt:25)
	logic = fresh()
	logic.set_roll_queue([0.15, 0.99])
	strike = find_event(logic.act(GL.Action.ATTACK), "player_strike")
	check_eq(strike["critical"], false, "roll == 0.15 no crit")
	# No variance: repeated non-crit attacks deal identical damage
	logic = fresh()
	logic.set_roll_queue([0.99, 0.99, 0.99, 0.99])
	var d1: int = find_event(logic.act(GL.Action.ATTACK), "player_strike")["damage"]
	var d2: int = find_event(logic.act(GL.Action.ATTACK), "player_strike")["damage"]
	check_eq(d1, d2, "damage has no variance beyond crit")


func _test_damage_floor() -> void:
	# atk 5 vs def 10: base = max(5-10, 1) = 1; crit floor base+1 = 2 (BattleEngine.kt:30-31)
	var logic := fresh()
	logic.hero["attack"] = 5
	logic.enemy["defense"] = 10
	logic.set_roll_queue([0.99, 0.99])
	check_eq(find_event(logic.act(GL.Action.ATTACK), "player_strike")["damage"], 1, "damage floor 1")
	logic.set_roll_queue([0.0, 0.99])
	check_eq(find_event(logic.act(GL.Action.ATTACK), "player_strike")["damage"], 2, "crit of base 1 deals 2")


func _test_skills_and_cooldowns() -> void:
	# Quick Strike: int(16 * 1.8) = 28 (BattleEngine.kt:43)
	var logic := fresh()
	logic.set_roll_queue([0.99, 0.99])
	check_eq(find_event(logic.act(GL.Action.QUICK_STRIKE), "player_strike")["damage"], 28, "quick strike 28")
	check_eq(logic.quick_cooldown(), 2, "quick cooldown set to 2")
	# Cooldown quirk: spamming Quick Strike never recharges it (reject discards the tick)
	var rejected := find_event(logic.act(GL.Action.QUICK_STRIKE), "rejected")
	check_eq(rejected["reason"], "cooldown", "quick on cooldown rejected")
	check_eq(logic.quick_cooldown(), 2, "rejected use does not tick cooldown")
	# Any other successful action ticks it: cd 2 -> 1, then Quick is usable (check is cd > 1)
	logic.start_battle("obsidian_warden") # hp 56, def 1: base 17
	logic.set_roll_queue([0.99, 0.99, 0.99, 0.99, 0.99, 0.99])
	check_eq(find_event(logic.act(GL.Action.QUICK_STRIKE), "player_strike")["damage"], 30, "quick vs warden int(17*1.8)=30")
	logic.act(GL.Action.ATTACK) # ticks quick cd 2 -> 1; warden 26 -> 9
	check_eq(logic.quick_cooldown(), 1, "attack ticked quick cooldown to 1")
	var kill_events := logic.act(GL.Action.QUICK_STRIKE)
	check_eq(find_event(kill_events, "player_strike")["damage"], 30, "quick usable again at cd 1")
	check(logic.battle_over() and logic.victory(), "warden killed by second quick strike")
	# Fireburst: int(16 * 1.4) = 22, ignites burn 4 ticks of 2 (flame rank 0)
	logic = fresh()
	logic.set_roll_queue([0.99, 0.99])
	var events := logic.act(GL.Action.FIREBURST)
	check_eq(find_event(events, "player_strike")["damage"], 22, "fireburst 22")
	check_eq(find_event(events, "burn")["damage"], 2, "burn tick 2 + 0*2 same turn")
	check_eq(logic.enemy["hp"], 12, "36 - 22 - 2 burn")
	check_eq(logic.enemy_burn_turns, 3, "burn 4 set, 1 consumed")
	check_eq(logic.fireburst_cooldown(), 3, "fireburst cooldown 3")
	# Burn keeps ticking on non-strike turns
	logic.set_roll_queue([0.99])
	events = logic.act(GL.Action.DEFEND)
	check_eq(find_event(events, "burn")["damage"], 2, "burn ticks during defend turn")
	check_eq(logic.enemy["hp"], 10, "burn applied again")


func _test_defend() -> void:
	# Defend halves with int division, min 1 (BattleEngine.kt:130)
	var logic := fresh()
	logic.enemy["attack"] = 10 # raw = 10 - 5 = 5 -> defended 2
	logic.set_roll_queue([0.99])
	var strike := find_event(logic.act(GL.Action.DEFEND), "enemy_strike")
	check_eq(strike["damage"], 2, "defend: int(5/2) = 2")
	check_eq(logic.hero["hp"], 98, "hero took defended damage")
	logic = fresh() # raw 4 -> defended 2
	logic.set_roll_queue([0.99])
	check_eq(find_event(logic.act(GL.Action.DEFEND), "enemy_strike")["damage"], 2, "defend: 4/2 = 2")
	logic = fresh()
	logic.enemy["attack"] = 5 # raw = max(0,1) = 1 -> defended max(0,1) = 1
	logic.set_roll_queue([0.99])
	check_eq(find_event(logic.act(GL.Action.DEFEND), "enemy_strike")["damage"], 1, "defend floor 1")
	# Guard lasts one round only
	logic = fresh()
	logic.set_roll_queue([0.99, 0.99, 0.99])
	logic.act(GL.Action.DEFEND)
	check_eq(find_event(logic.act(GL.Action.ATTACK), "enemy_strike")["damage"], 4, "guard does not persist")


func _test_potion() -> void:
	# Heal 35, capped at maxHp (BattleEngine.kt:63); enemy still attacks
	var logic := fresh()
	logic.hero["hp"] = 50
	logic.set_roll_queue([0.99])
	var events := logic.act(GL.Action.POTION)
	check_eq(find_event(events, "potion")["healed"], 35, "potion heals 35")
	check_eq(logic.hero["potions"], 1, "potion consumed")
	check_eq(logic.hero["hp"], 81, "50 + 35 - 4 enemy hit")
	logic = fresh()
	logic.hero["hp"] = 90
	logic.set_roll_queue([0.99])
	check_eq(find_event(logic.act(GL.Action.POTION), "potion")["healed"], 10, "potion capped at max hp")
	# Full HP: rejected, no enemy turn, no cooldown tick, no potion spent
	logic = fresh()
	logic.quick_cd = 2
	events = logic.act(GL.Action.POTION)
	check_eq(find_event(events, "rejected")["reason"], "potion_unavailable", "potion at full hp rejected")
	check_eq(logic.enemy_turn_count, 0, "failed potion: no enemy turn")
	check_eq(logic.quick_cooldown(), 2, "failed potion: cooldown not ticked")
	check_eq(logic.hero["potions"], 2, "failed potion: not consumed")
	check_eq(logic.player_action_count, 0, "failed potion: action not counted")
	# Out of potions
	logic = fresh()
	logic.hero["hp"] = 10
	logic.hero["potions"] = 0
	check_eq(find_event(logic.act(GL.Action.POTION), "rejected")["message"], "You're out of potions.", "out of potions message")


func _test_dodge_and_evade() -> void:
	# Random dodge: roll < 0.10 (BattleEngine.kt:133)
	var logic := fresh()
	logic.set_roll_queue([0.99, 0.05])
	var strike := find_event(logic.act(GL.Action.ATTACK), "enemy_strike")
	check_eq(strike["dodged"], true, "roll 0.05 dodges")
	check_eq(strike["damage"], 0, "dodged strike deals 0")
	check_eq(logic.hero["hp"], 100, "no damage on dodge")
	# Evade guarantees a miss (BattleEngine.kt:54,134)
	logic = fresh()
	logic.set_roll_queue([0.99]) # dodge roll still consumed
	strike = find_event(logic.act(GL.Action.EVADE), "enemy_strike")
	check_eq(strike["evaded"], true, "evade avoids strike")
	check_eq(logic.hero["hp"], 100, "evade: no damage")
	check_eq(logic.evade_cooldown(), 3, "evade cooldown 3")
	# Windrunner Mantle +0.12 dodge (BattleEngine.kt:132)
	logic = fresh()
	logic.hero["armor"] = "Windrunner Mantle"
	logic.set_dodge_chance(0.0)
	logic.set_roll_queue([0.99, 0.11])
	check_eq(find_event(logic.act(GL.Action.ATTACK), "enemy_strike")["dodged"], true, "windrunner: 0.11 < 0.12 dodges")
	logic.set_roll_queue([0.99, 0.12])
	check_eq(find_event(logic.act(GL.Action.ATTACK), "enemy_strike")["dodged"], false, "windrunner: 0.12 not < 0.12")


func _test_equipment_bonuses() -> void:
	# Stormcaller Edge +8% crit (BattleEngine.kt:24)
	var logic := fresh()
	logic.hero["weapon"] = "Stormcaller Edge"
	logic.set_roll_queue([0.20, 0.99])
	check_eq(find_event(logic.act(GL.Action.ATTACK), "player_strike")["critical"], true, "stormcaller: 0.20 < 0.23 crits")
	# Starforged Blade empowers Quick Strike +0.25 (BattleEngine.kt:26-28): int(16*2.05) = 32
	logic = fresh()
	logic.hero["weapon"] = "Starforged Blade"
	logic.set_roll_queue([0.99, 0.99])
	check_eq(find_event(logic.act(GL.Action.QUICK_STRIKE), "player_strike")["damage"], 32, "starforged quick strike 32")
	# Flamebrand empowers Fireburst +0.25: int(16*1.65) = 26
	logic = fresh()
	logic.hero["weapon"] = "Flamebrand"
	logic.set_roll_queue([0.99, 0.99])
	check_eq(find_event(logic.act(GL.Action.FIREBURST), "player_strike")["damage"], 26, "flamebrand fireburst 26")


func _test_victory_rewards_and_quests() -> void:
	# Opening slime: 3 attacks of 16. Rolls: crit+dodge per round, no bonus roll (blank bonusDrop)
	var logic := fresh()
	logic.set_roll_queue([0.99, 0.99, 0.99, 0.99, 0.99])
	logic.act(GL.Action.ATTACK)
	logic.act(GL.Action.ATTACK)
	var events := logic.act(GL.Action.ATTACK)
	var victory_event := find_event(events, "victory")
	check(logic.battle_over() and logic.victory(), "victory state")
	check_eq(victory_event["gold"], 12, "victory gold 12")
	check_eq(victory_event["xp"], 18, "victory xp 18")
	check_eq(logic.hero["gold"], 12, "gold banked")
	check_eq(logic.hero["xp"], 18, "xp banked")
	check_eq(logic.hero["total_victories"], 1, "victory counted")
	check_eq(int(logic.inventory["Slime Core"]), 1, "drop banked")
	check_eq(logic.hero["hp"], 92, "took two enemy hits of 4")
	# Quest snapshot rule: slime_hunter's prerequisite completed THIS victory does not count yet
	check_eq(quest_progress(logic, "first_blood"), 1, "first_blood progressed")
	check_eq(quest_progress(logic, "slime_hunter"), 0, "slime_hunter waits for next victory (pre-victory snapshot)")
	check_eq(quest_progress(logic, "supply_run"), 0, "supply_run never progresses from victories")
	# Second victory: scaled slime (def 1, base 17), bonus roll consumed (0.99 = no Moonleaf)
	logic.start_next_battle()
	check_eq(logic.enemy["defense"], 1, "next foe is scaled slime")
	logic.set_roll_queue([0.99, 0.99, 0.99, 0.99, 0.99, 0.99])
	logic.act(GL.Action.ATTACK)
	logic.act(GL.Action.ATTACK)
	logic.act(GL.Action.ATTACK)
	check_eq(quest_progress(logic, "slime_hunter"), 1, "slime_hunter progresses on second victory")
	check_eq(logic.hero["gold"], 27, "12 + 15 gold")
	# act() after battle over is a no-op (BattleEngine.kt:9)
	var gold_before: int = logic.hero["gold"]
	check_eq(find_event(logic.act(GL.Action.ATTACK), "ignored")["reason"], "battle_over", "act after victory ignored")
	check_eq(logic.hero["gold"], gold_before, "ignored act changes nothing")


func _test_bonus_drop_and_shards() -> void:
	# Bonus drop: roll < 0.18 for Moonleaf (BattleEngine.kt:74,186)
	var logic := fresh()
	logic.start_battle("moss_slime")
	logic.enemy["hp"] = 1
	logic.set_roll_queue([0.99, 0.10]) # crit roll, bonus roll
	var victory_event := find_event(logic.act(GL.Action.ATTACK), "victory")
	check_eq(victory_event["bonus_drop"], "Moonleaf", "bonus drop rolled")
	check_eq(int(logic.inventory["Moonleaf"]), 1, "bonus drop banked")
	# Obsidian Warden: 2 shards (name) + 1 shard (Obsidian Shard drop) = 3 (BattleEngine.kt:70,89)
	logic = fresh()
	logic.start_battle("obsidian_warden")
	logic.enemy["hp"] = 1
	logic.set_roll_queue([0.99, 0.99])
	victory_event = find_event(logic.act(GL.Action.ATTACK), "victory")
	check_eq(victory_event["shards"], 3, "warden yields 3 shards total")
	check_eq(logic.hero["shards"], 3, "shards banked")


func _test_level_up() -> void:
	# Threshold level*40 (BattleEngine.kt:106-112); level-up fully heals (quirk)
	var logic := fresh()
	logic.hero["xp"] = 30
	logic.hero["hp"] = 40
	logic.enemy["hp"] = 16
	logic.set_roll_queue([0.99])
	var victory_event := find_event(logic.act(GL.Action.ATTACK), "victory")
	check_eq(logic.hero["level"], 2, "leveled to 2 (30+18 >= 40)")
	check_eq(logic.hero["xp"], 8, "xp 48 - 40")
	check_eq(logic.hero["max_hp"], 115, "max hp +15")
	check_eq(logic.hero["hp"], 115, "level-up full heal quirk")
	check_eq(logic.hero["attack"], 21, "attack +3")
	check_eq(logic.hero["defense"], 6, "defense +1")
	check_eq(logic.hero["skill_points"], 1, "skill point +1")
	check_eq(victory_event["level_ups"].size(), 1, "one level-up event")
	# Multi-level: xp 200 + 18 = 218 -> L2 (178) -> L3 (98 < 120)
	logic = fresh()
	logic.hero["xp"] = 200
	logic.enemy["hp"] = 16
	logic.set_roll_queue([0.99])
	logic.act(GL.Action.ATTACK)
	check_eq(logic.hero["level"], 3, "multi-level to 3")
	check_eq(logic.hero["xp"], 98, "xp after two thresholds")
	check_eq(logic.hero["max_hp"], 130, "max hp +30")
	check_eq(logic.hero["skill_points"], 2, "two skill points")


func _boss_logic(bosses_defeated_count: int) -> GameLogic:
	var logic := fresh()
	logic.hero["total_victories"] = 3
	logic.bosses_defeated = bosses_defeated_count
	logic.set_battle_over(true)
	logic.challenge_boss()
	return logic


func _test_boss() -> void:
	# Gating (BattleEngine.kt:207-208)
	var logic := fresh()
	check_eq(find_event(logic.challenge_boss(), "rejected")["reason"], "boss_locked", "boss needs 3 victories")
	logic.hero["total_victories"] = 3
	check_eq(find_event(logic.challenge_boss(), "rejected")["reason"], "battle_in_progress", "boss needs finished battle")
	# Guardian (kind 0) at level 1: hp 125, atk 14, def 3 (BattleEngine.kt:217-218)
	logic = _boss_logic(0)
	check_eq(logic.enemy["name"], "Ashen Glade Guardian", "guardian name")
	check_eq(logic.enemy["hp"], 125, "guardian hp = 110 + 15")
	check_eq(logic.enemy["attack"], 14, "guardian atk = 12 + 11/4")
	check_eq(logic.enemy["defense"], 3, "guardian def = 3 + 3/4")
	logic.set_roll_queue([0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99])
	logic.act(GL.Action.ATTACK) # 15 dmg; raw 9
	check_eq(logic.hero["hp"], 91, "boss turn 1: 9 damage")
	logic.act(GL.Action.ATTACK)
	check_eq(logic.hero["hp"], 82, "boss turn 2: 9 damage")
	# Turn 3 nova, guarded: base int(9/2)=4, nova int(4*1.4)=5 (BattleEngine.kt:131)
	var strike := find_event(logic.act(GL.Action.DEFEND), "enemy_strike")
	check_eq(strike["boss_nova"], true, "nova on turn 3")
	check_eq(strike["damage"], 5, "guarded nova 5")
	check_eq(strike["move_name"], "CINDER NOVA", "guardian move name")
	check_eq(logic.hero["hp"], 77, "hp after guarded nova")
	# Turn 4: normal 9 + lingering embers 3 (BattleEngine.kt:154)
	var events := logic.act(GL.Action.ATTACK)
	check_eq(find_event(events, "enemy_strike")["damage"], 9, "turn 4 normal hit")
	check_eq(find_event(events, "embers")["damage"], 3, "embers on turn 4")
	check_eq(logic.hero["hp"], 65, "77 - 9 - 3 embers")
	# Unguarded nova doubles: fresh boss, attack into turn 3
	logic = _boss_logic(0)
	logic.set_roll_queue([0.99, 0.99, 0.99, 0.99, 0.99, 0.99])
	logic.act(GL.Action.ATTACK)
	logic.act(GL.Action.ATTACK)
	strike = find_event(logic.act(GL.Action.ATTACK), "enemy_strike")
	check_eq(strike["damage"], 18, "unguarded nova = 9 * 2")
	# Boss victory bonus: +75 gold, +60 xp (BattleEngine.kt:70)
	logic = _boss_logic(0)
	logic.enemy["hp"] = 1
	logic.set_roll_queue([0.99])
	var victory_event := find_event(logic.act(GL.Action.ATTACK), "victory")
	check_eq(victory_event["gold"], 78 + 75, "boss gold = 78 + 75")
	check_eq(victory_event["xp"], 63 + 60, "boss xp = 63 + 60")
	check_eq(logic.bosses_defeated, 1, "boss counted")
	check_eq(quest_progress(logic, "boss_slayer"), 1, "boss_slayer progressed")
	check_eq(quest_progress(logic, "elite_breaker"), 1, "elite_breaker counts bosses")


func _test_boss_status_effects() -> void:
	# Frost Colossus (kind 1): hp 137, atk 12, def 4. Nova applies chill 2 (BattleEngine.kt:145-148)
	var logic := _boss_logic(1)
	check_eq(logic.enemy["name"], "Ashen Glade Frost Colossus", "frost boss name")
	check_eq(logic.enemy["hp"], 137, "frost hp = 125 + 12")
	# 7 acts below consume 13 rolls (crit+dodge per attack, dodge-only per defend)
	logic.set_roll_queue([0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99])
	logic.act(GL.Action.ATTACK) # base 14; raw 7
	logic.act(GL.Action.ATTACK)
	var events := logic.act(GL.Action.ATTACK) # nova: 14 damage + chill
	check_eq(find_event(events, "status_applied")["status"], "chill", "frostfall chills")
	check_eq(logic.hero_chill_turns, 2, "chill 2 turns")
	check_eq(logic.hero["hp"], 72, "100 - 7 - 7 - 14")
	# Defend does NOT consume chill (BattleEngine.kt:141)
	logic.act(GL.Action.DEFEND)
	check_eq(logic.hero_chill_turns, 2, "defend does not consume chill")
	# Chilled attack: int(14 * 0.75) = 10, consumes one turn
	var strike := find_event(logic.act(GL.Action.ATTACK), "player_strike")
	check_eq(strike["damage"], 10, "chilled damage 10")
	check_eq(logic.hero_chill_turns, 1, "attack consumes chill")
	logic.act(GL.Action.ATTACK)
	# Turn 6 is another nova turn: chill is reapplied before it can expire
	check_eq(logic.hero_chill_turns, 2, "second nova reapplies chill")
	strike = find_event(logic.act(GL.Action.ATTACK), "player_strike")
	check_eq(strike["damage"], 10, "still chilled after reapplication")
	# Frost boss victory drops a Frost Crystal (BattleEngine.kt:83-86)
	logic.enemy["hp"] = 1
	logic.set_roll_queue([0.99])
	logic.act(GL.Action.ATTACK)
	check_eq(int(logic.inventory["Frost Crystal"]), 1, "frost crystal bonus drop")
	# Storm Drake (kind 2): shock 1, next attack int(16 * 0.85) = 13
	logic = _boss_logic(2)
	check_eq(logic.enemy["name"], "Ashen Glade Storm Drake", "storm boss name")
	logic.set_roll_queue([0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99])
	logic.act(GL.Action.ATTACK)
	logic.act(GL.Action.ATTACK)
	events = logic.act(GL.Action.ATTACK)
	check_eq(find_event(events, "status_applied")["status"], "shock", "stormbreak shocks")
	strike = find_event(logic.act(GL.Action.ATTACK), "player_strike")
	check_eq(strike["damage"], 13, "shocked damage 13")
	check_eq(logic.hero_shock_turns, 0, "shock consumed by attack")
	# Frostward Charm negates shock entirely (quirk, BattleEngine.kt:151)
	logic = _boss_logic(2)
	logic.hero["armor"] = "Frostward Charm"
	logic.set_roll_queue([0.99, 0.99, 0.99, 0.99, 0.99, 0.99])
	logic.act(GL.Action.ATTACK)
	logic.act(GL.Action.ATTACK)
	events = logic.act(GL.Action.ATTACK)
	check_eq(find_event(events, "status_resisted")["status"], "shock", "frostward resists shock")
	check_eq(logic.hero_shock_turns, 0, "no shock with frostward")


func _test_burn_cannot_kill() -> void:
	# Flame rank 1: attack 16 leaves 4 hp; burn 4 would kill but stops at 1 (BattleEngine.kt:120-122)
	var logic := fresh()
	logic.hero["flame_rank"] = 1
	logic.enemy["hp"] = 20
	logic.set_roll_queue([0.99, 0.99])
	var events := logic.act(GL.Action.ATTACK)
	check_eq(find_event(events, "burn")["damage"], 3, "burn dealt capped at hp - 1")
	check_eq(logic.enemy["hp"], 1, "burn leaves 1 hp")
	check(not logic.battle_over(), "burn cannot end the battle")
	check_eq(logic.enemy_burn_turns, 2, "burn 3 set by flame attack, 1 consumed")


func _test_defeat() -> void:
	var logic := fresh()
	logic.hero["hp"] = 3
	logic.set_roll_queue([0.99, 0.99])
	var events := logic.act(GL.Action.ATTACK)
	check_eq(find_event(events, "defeat").get("type", ""), "defeat", "defeat event")
	check(logic.battle_over() and not logic.victory(), "defeat state")
	check_eq(logic.hero["hp"], 0, "hp floored at 0")
	check_eq(logic.hero["gold"], 0, "defeat costs no gold")
	# Rest & retry: full heal, scaled next foe (BattleEngine.kt:195-196)
	logic.start_next_battle()
	check_eq(logic.hero["hp"], 100, "rest restores full hp")
	check_eq(logic.enemy["attack"], 8, "retry foe is scaled slime")
	check(not logic.battle_over(), "new battle active")


func _test_split_turn_api() -> void:
	# player_attack applies only the player phase; enemy_turn finishes the round
	var logic := fresh()
	logic.set_roll_queue([0.99, 0.99])
	var events := logic.player_attack()
	check_eq(find_event(events, "player_strike")["damage"], 16, "split: strike applied")
	check_eq(logic.enemy["hp"], 20, "split: enemy damaged")
	check_eq(logic.hero["hp"], 100, "split: hero untouched before enemy turn")
	check(logic.snapshot()["awaiting_enemy_turn"], "split: awaiting enemy turn")
	# Acting again mid-round is rejected
	check_eq(find_event(logic.player_attack(), "rejected")["reason"], "enemy_turn_pending", "split: double action rejected")
	events = logic.enemy_turn()
	check_eq(find_event(events, "enemy_strike")["damage"], 4, "split: enemy strike lands")
	check_eq(logic.hero["hp"], 96, "split: hero damaged after enemy turn")
	# enemy_turn with nothing pending is ignored
	check_eq(find_event(logic.enemy_turn(), "ignored")["reason"], "no_enemy_turn_pending", "split: stray enemy turn ignored")
	# Split sequence matches atomic act() exactly (fresh instance: the
	# rejected double-action above legitimately added a log line)
	var split := fresh()
	split.set_roll_queue([0.99, 0.99])
	split.player_attack()
	split.enemy_turn()
	var atomic := fresh()
	atomic.set_roll_queue([0.99, 0.99])
	atomic.act(GL.Action.ATTACK)
	check_eq(atomic.hero["hp"], split.hero["hp"], "split == atomic hero hp")
	check_eq(atomic.enemy["hp"], split.enemy["hp"], "split == atomic enemy hp")
	check_eq(atomic.battle_log(), split.battle_log(), "split == atomic log")


func _test_story_and_travel() -> void:
	var logic := fresh()
	check_eq(find_event(logic.challenge_story(), "rejected")["reason"], "battle_in_progress", "story needs finished battle")
	logic.set_battle_over(true)
	logic.challenge_story()
	check_eq(logic.enemy["name"], "Story: Beacon Sentinel", "story chapter 1 enemy")
	check_eq(logic.enemy["hp"], 82, "sentinel hp = 70 + 12")
	logic.enemy["hp"] = 1
	logic.set_roll_queue([0.99, 0.99])
	logic.act(GL.Action.ATTACK)
	check_eq(logic.story_chapter, 1, "story chapter advanced")
	check_eq(quest_progress(logic, "story_beacon"), 1, "story_beacon quest progressed")
	logic.challenge_story()
	check_eq(logic.enemy["name"], "Story: Gate Warden Elite", "story chapter 2 enemy")
	logic.enemy["hp"] = 1
	logic.set_roll_queue([0.99, 0.99])
	logic.act(GL.Action.ATTACK)
	check_eq(logic.story_chapter, 2, "story arc complete")
	check_eq(find_event(logic.challenge_story(), "rejected")["reason"], "story_complete", "no third chapter")
	# Travel gating (BattleEngine.kt:325-331): caves unlock at 3 victories
	logic = fresh()
	check_eq(find_event(logic.travel("caves"), "rejected")["reason"], "area_locked", "caves locked at 0 victories")
	logic.hero["total_victories"] = 3
	logic.travel("caves")
	check_eq(logic.current_area, "caves", "travelled to caves")
	check_eq(logic.enemy["name"], "Whispering Ember Imp", "caves foe on arrival (v3 cavern roster)")


func _test_rng_determinism() -> void:
	var a := fresh()
	var b := fresh()
	a.seed_rng(7)
	b.seed_rng(7)
	for i in 4:
		a.act(GL.Action.ATTACK)
		b.act(GL.Action.ATTACK)
	check_eq(a.hero["hp"], b.hero["hp"], "seeded rng: same hero hp")
	check_eq(a.enemy["hp"], b.enemy["hp"], "seeded rng: same enemy hp")
	check_eq(a.battle_log(), b.battle_log(), "seeded rng: same log")


func _test_misc_rules() -> void:
	# Setter clamps (BattleEngine.kt:280-281)
	var logic := fresh()
	logic.set_critical_chance(0.9)
	check_eq(logic.critical_chance, 0.50, "crit chance clamped to 0.50")
	logic.set_dodge_chance(0.9)
	check_eq(logic.dodge_chance, 0.40, "dodge chance clamped to 0.40")
	# Log capped at 8 (BattleEngine.kt:6)
	logic = fresh()
	logic.hero["hp"] = 100000
	logic.hero["max_hp"] = 100000
	logic.enemy["hp"] = 100000
	logic.enemy["max_hp"] = 100000
	logic.set_roll_queue([0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99, 0.99])
	for i in 5:
		logic.act(GL.Action.ATTACK)
	check(logic.battle_log().size() <= 8, "battle log capped at 8")
	# UI enable helpers mirror MainActivity.kt:136-142
	logic = fresh()
	check(logic.can_use_quick_strike(), "quick usable at cd 0")
	logic.quick_cd = 2
	check(not logic.can_use_quick_strike(), "quick disabled at cd 2")
	check(not logic.can_use_potion(), "potion disabled at full hp")
	logic.hero["hp"] = 50
	check(logic.can_use_potion(), "potion enabled when hurt")
	# Boss move names (BattleEngine.kt:167-171)
	check_eq(GL.boss_move_name({"name": "Ashen Glade Frost Colossus"}), "FROSTFALL", "frost move name")
	check_eq(GL.boss_move_name({"name": "Ashen Glade Storm Drake"}), "STORMBREAK", "storm move name")
	check_eq(GL.boss_move_name({"name": "Ashen Glade Guardian"}), "CINDER NOVA", "guardian move name")


func _test_scene_contract() -> void:
	# The exact calls battle.gd makes: no-arg start_battle(), string-key
	# act(), accessor methods, and "kind"-tagged animation events.
	var logic := fresh()
	logic.start_battle()
	check_eq(logic.enemy_name(), "Moss Slime", "scene: opening slime staged")
	check_eq(logic.enemy_hp(), 36, "scene: enemy hp accessor")
	check_eq(logic.enemy_max_hp(), 36, "scene: enemy max hp accessor")
	check_eq(logic.hero_hp(), 100, "scene: hero hp accessor")
	check_eq(logic.hero_level(), 1, "scene: hero level accessor")
	check_eq(logic.hero_potions(), 2, "scene: potions accessor")
	check_eq(logic.hero_gold(), 0, "scene: gold accessor")
	check_eq(logic.hero_gems(), 10, "scene: gems accessor")
	check_eq(logic.battle_log().size(), 1, "scene: log accessor")
	check(not logic.battle_over(), "scene: battle not over")
	logic.set_roll_queue([0.99, 0.99])
	var events: Array = logic.act("attack")
	check_eq(find_event(events, "player_strike")["kind"], "hero_strike", "scene: hero_strike kind")
	check_eq(find_event(events, "enemy_strike")["kind"], "enemy_strike", "scene: enemy_strike kind")
	logic.set_roll_queue([0.99, 0.05])
	events = logic.act("attack")
	check_eq(find_event(events, "enemy_strike")["kind"], "enemy_miss", "scene: dodged strike is enemy_miss")
	# Kill the slime: enemy_died kind, then start_next + start_battle stages the scaled foe
	logic.enemy["hp"] = 1
	logic.set_roll_queue([0.99])
	events = logic.act("quick")
	check_eq(find_event(events, "victory")["kind"], "enemy_died", "scene: enemy_died kind")
	check(logic.battle_over() and logic.victory(), "scene: victory accessors")
	logic.start_next()
	logic.start_battle()
	check_eq(logic.enemy_name(), "Moss Slime", "scene: next foe staged by start_next")
	check_eq(logic.enemy_hp(), 36, "scene: scaled slime hp")
	check_eq(logic.quick_cooldown(), 0, "scene: cooldowns reset for new battle")
	# Fireburst / potion / defend / evade kinds
	logic.set_roll_queue([0.99, 0.99])
	events = logic.act("fireburst")
	check_eq(find_event(events, "player_strike")["kind"], "hero_fireburst", "scene: hero_fireburst kind")
	check_eq(find_event(events, "burn")["kind"], "burn_tick", "scene: burn_tick kind")
	logic.hero["hp"] = 50
	logic.set_roll_queue([0.99])
	events = logic.act("potion")
	check_eq(find_event(events, "potion")["kind"], "hero_potion", "scene: hero_potion kind")
	check_eq(find_event(events, "potion")["healed"], 35, "scene: healed field")
	logic.set_roll_queue([0.99])
	events = logic.act("defend")
	check_eq(find_event(events, "guard")["kind"], "hero_defend", "scene: hero_defend kind")
	logic.set_roll_queue([0.99])
	events = logic.act("evade")
	check_eq(find_event(events, "evade_ready")["kind"], "hero_evade", "scene: hero_evade kind")
	# Level-up kind follows enemy_died
	logic = fresh()
	logic.hero["xp"] = 30
	logic.enemy["hp"] = 1
	logic.set_roll_queue([0.99])
	events = logic.act("attack")
	check_eq(find_event(events, "level_up")["kind"], "level_up", "scene: level_up kind")
	check_eq(find_event(events, "level_up")["level"], 2, "scene: level_up level field")
	# Defeat kind
	logic = fresh()
	logic.hero["hp"] = 3
	logic.set_roll_queue([0.99, 0.99])
	events = logic.act("attack")
	check_eq(find_event(events, "defeat")["kind"], "hero_died", "scene: hero_died kind")
	check(logic.battle_over() and not logic.victory(), "scene: defeat accessors")

func _test_save_roundtrip() -> void:
	var path := "user://test_save_roundtrip.json"
	GL.reset_save(path)
	check(not GL.has_save(path), "save: no save initially")
	var logic := fresh()
	check(not logic.load_game(path), "save: load missing file returns false")
	check_eq(logic.hero["level"], 1, "save: failed load leaves state untouched")
	# Progress the hero, then save.
	logic.hero["level"] = 4
	logic.hero["xp"] = 17
	logic.hero["gold"] = 231
	logic.hero["gems"] = 14
	logic.hero["potions"] = 3
	logic.hero["hp"] = 88
	logic.hero["total_victories"] = 9
	logic.bosses_defeated = 1
	logic.stage_area_battle("caves")
	check_eq(logic.current_area, "caves", "save: stage_area_battle sets area")
	check_eq(logic.current_enemy_id(), "obsidian_warden", "save: L4 caves stages warden")
	check(logic.save_game(path), "save: save_game succeeds")
	check(GL.has_save(path), "save: has_save after save")
	# Fresh instance loads it back.
	var loaded := fresh()
	check(loaded.load_game(path), "save: load_game succeeds")
	check_eq(loaded.hero["level"], 4, "save: level round-trips")
	check_eq(loaded.hero["xp"], 17, "save: xp round-trips")
	check_eq(loaded.hero["gold"], 231, "save: gold round-trips")
	check_eq(loaded.hero["gems"], 14, "save: gems round-trip")
	check_eq(loaded.hero["potions"], 3, "save: potions round-trip")
	check_eq(loaded.hero["hp"], 88, "save: hp round-trips")
	check_eq(loaded.hero["total_victories"], 9, "save: victories round-trip")
	check_eq(loaded.bosses_defeated, 1, "save: bosses round-trip")
	check_eq(loaded.current_area, "caves", "save: area round-trips")
	check(loaded.hero["level"] is int, "save: JSON float coerced back to int")
	# Loaded state stages a fresh full-HP foe and can battle.
	check_eq(loaded.enemy["hp"], loaded.enemy["max_hp"], "save: staged foe at full hp")
	loaded.start_battle()
	loaded.set_roll_queue([0.99, 0.99])
	var events := loaded.act("attack")
	check(find_event(events, "player_strike").get("damage", 0) > 0, "save: battle works after load")
	# Reset removes the save.
	GL.reset_save(path)
	check(not GL.has_save(path), "save: reset_save removes file")
