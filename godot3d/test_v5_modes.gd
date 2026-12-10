extends SceneTree

# Preloads (not global class names) so the test runs even before the
# project has generated its global script class cache (test_logic.gd style).
const GL := preload("game_logic.gd")
const Modes := preload("modes_v5.gd")
const Prog := preload("progression.gd")

## Headless tests for Ember Quest v5 modes (modes_v5.gd): Endless scaling
## + boss waves, Daily determinism + modifiers, Boss Rush sequence/timer,
## local bests, run-state advancement, and save-key round-trips.
## Run:  godot --headless -s res://test_v5_modes.gd
##   e.g. ../godot-toolchain/Godot_v4.7-stable_linux.x86_64 --headless -s test_v5_modes.gd
## Exits 0 when all checks pass, 1 otherwise.

var _passed := 0
var _failed := 0


func _init() -> void:
	_test_endless_scaling()
	_test_endless_boss_waves()
	_test_endless_build_and_heal()
	_test_endless_run_state()
	_test_daily_determinism()
	_test_daily_modifiers()
	_test_daily_build_and_run()
	_test_boss_rush()
	_test_timer()
	_test_bests()
	_test_mode_select()
	_test_save_key()
	print("TEST_V5_MODES: %d passed, %d failed" % [_passed, _failed])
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


func check_approx(actual: float, expected: float, name: String) -> void:
	if absf(actual - expected) < 0.0001:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s — expected %f, got %f" % [name, expected, actual])


# ---------------------------------------------------------------------------
func _test_endless_scaling() -> void:
	# Level formula: 1 + wave/2 (integer division).
	check_eq(Modes.endless_level_for_wave(1), 1, "endless: wave 1 level 1")
	check_eq(Modes.endless_level_for_wave(2), 2, "endless: wave 2 level 2")
	check_eq(Modes.endless_level_for_wave(3), 2, "endless: wave 3 level 2")
	check_eq(Modes.endless_level_for_wave(4), 3, "endless: wave 4 level 3")
	check_eq(Modes.endless_level_for_wave(10), 6, "endless: wave 10 level 6")
	check_eq(Modes.endless_level_for_wave(0), 1, "endless: wave 0 clamps to 1")

	# Multipliers start at 1.0 and compound ~8%/wave.
	check_approx(Modes.endless_hp_mult(1), 1.0, "endless: wave 1 hp_mult 1.0")
	check_approx(Modes.endless_hp_mult(2), 1.08, "endless: wave 2 hp_mult 1.08")
	check_approx(Modes.endless_hp_mult(3), 1.08 * 1.08, "endless: wave 3 hp_mult compounds")
	check_approx(Modes.endless_atk_mult(2), 1.08, "endless: wave 2 atk_mult 1.08")
	check_approx(Modes.endless_reward_mult(2), 1.05, "endless: wave 2 reward_mult 1.05")

	# Monotonic non-decreasing across a long run, and capped.
	var prev_hp := 0.0
	var prev_atk := 0.0
	var prev_reward := 0.0
	var monotonic := true
	for wave in range(1, 201):
		var hp := Modes.endless_hp_mult(wave)
		var atk := Modes.endless_atk_mult(wave)
		var reward := Modes.endless_reward_mult(wave)
		if hp < prev_hp or atk < prev_atk or reward < prev_reward:
			monotonic = false
		prev_hp = hp
		prev_atk = atk
		prev_reward = reward
	check(monotonic, "endless: multipliers monotonic over waves 1..200")
	check_approx(Modes.endless_hp_mult(1000), Modes.ENDLESS_HP_MULT_CAP, "endless: hp_mult caps")
	check_approx(Modes.endless_atk_mult(1000), Modes.ENDLESS_ATK_MULT_CAP, "endless: atk_mult caps")
	check_approx(Modes.endless_reward_mult(1000), Modes.ENDLESS_REWARD_MULT_CAP, "endless: reward_mult caps")
	check(Modes.endless_hp_mult(20) < Modes.ENDLESS_HP_MULT_CAP, "endless: hp_mult still growing at wave 20")
	check(Modes.endless_hp_mult(20) > Modes.endless_hp_mult(10), "endless: hp_mult grows wave 10 -> 20")

	# Spec shape: required keys present and consistent with the helpers.
	var spec := Modes.endless_enemy_for_wave(7, 12345)
	for key in ["enemy_id", "level", "hp_mult", "atk_mult", "reward_mult"]:
		check(spec.has(key), "endless: spec has %s" % key)
	check_eq(spec["level"], Modes.endless_level_for_wave(7), "endless: spec level matches helper")
	check_approx(float(spec["hp_mult"]), Modes.endless_hp_mult(7), "endless: spec hp_mult matches helper")

	# Spec is a pure function of (wave, seed); different seeds diverge.
	check_eq(Modes.endless_enemy_for_wave(7, 12345), spec, "endless: same (wave, seed) -> same spec")
	var seen: Array = []
	for seed_value in range(1, 41):
		var eid := String(Modes.endless_enemy_for_wave(3, seed_value)["enemy_id"])
		if not seen.has(eid):
			seen.append(eid)
	check(seen.size() >= 5, "endless: seeds draw varied foes from the roster")
	check(Modes.full_roster().has(String(spec["enemy_id"])), "endless: normal wave foe is in the full roster")
	check_eq(Modes.full_roster().size(), GL.ENEMY_FAMILIES.size(), "endless: full roster covers every family")

	# Score = waves survived; points are the richer display tally.
	check_eq(Modes.endless_score(12), 12, "endless: score = waves survived")
	check_eq(Modes.endless_score(0), 0, "endless: score 0 at start")
	check_eq(Modes.endless_points(10, 1, 1), 10 * 100 + 100 + 250, "endless: points tally waves + bosses")


func _test_endless_boss_waves() -> void:
	check_eq(Modes.endless_wave_kind(1), "normal", "boss waves: wave 1 normal")
	check_eq(Modes.endless_wave_kind(4), "normal", "boss waves: wave 4 normal")
	check_eq(Modes.endless_wave_kind(5), "mini_boss", "boss waves: wave 5 mini-boss")
	check_eq(Modes.endless_wave_kind(9), "normal", "boss waves: wave 9 normal")
	check_eq(Modes.endless_wave_kind(10), "boss", "boss waves: wave 10 full boss")
	check_eq(Modes.endless_wave_kind(15), "mini_boss", "boss waves: wave 15 mini-boss")
	check_eq(Modes.endless_wave_kind(20), "boss", "boss waves: wave 20 full boss")
	check_eq(Modes.endless_wave_kind(25), "mini_boss", "boss waves: wave 25 mini-boss")
	check_eq(Modes.endless_wave_kind(30), "boss", "boss waves: wave 30 full boss")

	var mini := Modes.endless_enemy_for_wave(5, 777)
	check(mini["is_mini_boss"], "boss waves: wave 5 flags mini-boss")
	check(not mini["is_boss"], "boss waves: wave 5 is not a full boss")
	check(GL.BOSS_MODELS.has(String(mini["enemy_id"])), "boss waves: mini-boss uses a boss model id")
	check_approx(float(mini["scale_mult"]), Modes.MINI_BOSS_SCALE, "boss waves: mini-boss visual scale")
	check(float(mini["stat_factor"]) < 1.0, "boss waves: mini-boss stats scaled down")

	var boss := Modes.endless_enemy_for_wave(10, 777)
	check(boss["is_boss"], "boss waves: wave 10 flags full boss")
	check(not boss["is_mini_boss"], "boss waves: wave 10 is not a mini-boss")
	check(GL.BOSS_MODELS.has(String(boss["enemy_id"])), "boss waves: full boss uses a boss model id")
	check_approx(float(boss["stat_factor"]), 1.0, "boss waves: full boss unscaled")

	# Boss kind rotation: guardian -> frost -> storm across boss waves.
	check_eq(Modes.endless_boss_kind(10), "boss_guardian", "boss waves: wave 10 guardian")
	check_eq(Modes.endless_boss_kind(20), "boss_frost", "boss waves: wave 20 frost")
	check_eq(Modes.endless_boss_kind(30), "boss_storm", "boss waves: wave 30 storm")
	check_eq(Modes.endless_boss_kind(40), "boss_guardian", "boss waves: wave 40 rotation wraps")
	# Mini-boss kinds rotate on their own slot count.
	check_eq(Modes.endless_boss_kind(5), "boss_guardian", "boss waves: wave 5 mini guardian")
	check_eq(Modes.endless_boss_kind(15), "boss_storm", "boss waves: wave 15 mini storm")
	check_eq(Modes.endless_boss_kind(25), "boss_frost", "boss waves: wave 25 mini frost")

	# hp_mult stays monotonic through boss waves (mini factor is separate).
	check(Modes.endless_hp_mult(5) > Modes.endless_hp_mult(4), "boss waves: hp_mult monotonic into mini-boss wave")
	check(Modes.endless_hp_mult(10) > Modes.endless_hp_mult(9), "boss waves: hp_mult monotonic into boss wave")


func _test_endless_build_and_heal() -> void:
	# Built normal foe: scaled stats match make_enemy + multipliers.
	var foe := Modes.endless_build_enemy(1, 42)
	var base := GL.make_enemy(String(foe["id"]), 1, String(foe["area_id"]))
	check_eq(foe["max_hp"], base["max_hp"], "build: wave 1 hp unscaled (mult 1.0)")
	check_eq(foe["hp"], foe["max_hp"], "build: foe starts at full hp")
	check(not foe["is_boss"], "build: wave 1 not a boss")

	var foe8 := Modes.endless_build_enemy(8, 42)
	var base8 := GL.make_enemy(String(foe8["id"]), Modes.endless_level_for_wave(8), String(foe8["area_id"]))
	check_eq(foe8["max_hp"], int(round(float(base8["max_hp"]) * Modes.endless_hp_mult(8))), "build: wave 8 hp scaled")
	check_eq(foe8["attack"], int(round(float(base8["attack"]) * Modes.endless_atk_mult(8))), "build: wave 8 atk scaled")
	check_eq(foe8["gold_reward"], int(round(float(base8["gold_reward"]) * Modes.endless_reward_mult(8))), "build: wave 8 gold scaled")
	check(foe8["max_hp"] > foe["max_hp"], "build: later waves are tougher")

	# Built mini-boss: boss model, is_boss false (no nova/enrage), tankier
	# than the normal wave before it thanks to the boss base stats.
	var mini := Modes.endless_build_enemy(5, 42)
	check(GL.BOSS_MODELS.has(String(mini["id"])), "build: mini-boss carries boss model id")
	check(not mini["is_boss"], "build: mini-boss is_boss false")
	check(mini["is_mini_boss"], "build: mini-boss flagged")
	check(String(mini["name"]).contains("Lesser"), "build: mini-boss name marked Lesser")
	var wave4 := Modes.endless_build_enemy(4, 42)
	check(mini["max_hp"] > wave4["max_hp"], "build: mini-boss out-tanks wave 4")

	# Built full boss: is_boss true, enrage plumbing intact.
	var boss := Modes.endless_build_enemy(10, 42)
	check(boss["is_boss"], "build: wave 10 is_boss true")
	check(boss.has("base_attack"), "build: boss carries base_attack for enrage")
	check_eq(boss["attack"], boss["base_attack"], "build: boss attack == base before enrage")

	# Between-wave heal: 25% of max HP.
	var hero := GL.make_hero()
	hero["hp"] = 40
	var res := Modes.apply_between_waves(hero, 3)
	check(res["ok"], "heal: between-wave heal ok")
	check_eq(res["healed"], 25, "heal: 25% of 100 max HP")
	check_eq(hero["hp"], 65, "heal: hp 40 -> 65")
	check_eq(res["potions_added"], 0, "heal: no potion refill on wave 3")

	# Potion refill every 5th wave, capped.
	hero["hp"] = 10
	hero["potions"] = 2
	res = Modes.apply_between_waves(hero, 5)
	check_eq(res["potions_added"], 1, "heal: wave 5 refills a potion")
	check_eq(hero["potions"], 3, "heal: potions 2 -> 3")
	res = Modes.apply_between_waves(hero, 10)
	check_eq(res["potions_added"], 1, "heal: wave 10 refills a potion")
	hero["potions"] = Modes.ENDLESS_POTION_CAP
	res = Modes.apply_between_waves(hero, 15)
	check_eq(res["potions_added"], 0, "heal: refill respects the potion cap")
	check_eq(hero["potions"], Modes.ENDLESS_POTION_CAP, "heal: potions stay at cap")

	# Heal caps at max HP; the fallen are not healed.
	hero["hp"] = 95
	res = Modes.apply_between_waves(hero, 1)
	check_eq(hero["hp"], 100, "heal: capped at max HP")
	check_eq(res["healed"], 5, "heal: only the missing 5 restored")
	hero["hp"] = 0
	res = Modes.apply_between_waves(hero, 5)
	check(not res["ok"], "heal: fallen hero not healed")
	check_eq(hero["hp"], 0, "heal: fallen hero stays at 0")
	check_eq(res["potions_added"], 0, "heal: no refill for the fallen")

	# Wave reward table.
	check(not Modes.endless_wave_reward(4)["potion_refill"], "heal: wave 4 no refill")
	check(Modes.endless_wave_reward(5)["potion_refill"], "heal: wave 5 refill")
	check(not Modes.endless_wave_reward(0)["potion_refill"], "heal: wave 0 no refill")
	check_approx(float(Modes.endless_wave_reward(7)["heal_fraction"]), 0.25, "heal: fraction 0.25")


func _test_endless_run_state() -> void:
	var run := Modes.endless_run_new(999)
	check_eq(run["wave"], 1, "run: starts at wave 1")
	check_eq(run["score"], 0, "run: starts at score 0")
	check(not run["finished"], "run: not finished at start")

	run = Modes.endless_advance(run, true)
	check_eq(run["wave"], 2, "run: victory advances to wave 2")
	check_eq(run["waves_survived"], 1, "run: 1 wave survived")
	check_eq(run["score"], 1, "run: score tracks waves survived")
	check(not run["potion_refill"], "run: no refill after wave 1")

	# Clear through wave 5: mini-boss counted, refill reported.
	for i in 4:
		run = Modes.endless_advance(run, true)
	check_eq(run["wave"], 6, "run: wave 6 after clearing 5")
	check_eq(run["mini_bosses_defeated"], 1, "run: mini-boss counted")
	check(run["potion_refill"], "run: refill reported after wave 5")

	# Defeat finishes the run with score = waves survived.
	run = Modes.endless_advance(run, false)
	check(run["finished"], "run: defeat finishes the run")
	check_eq(run["score"], 5, "run: final score = 5 waves survived")
	var frozen := Modes.endless_advance(run, true)
	check_eq(frozen["score"], 5, "run: finished run does not advance")


# ---------------------------------------------------------------------------
func _test_daily_determinism() -> void:
	var a := Modes.daily_sequence("2026-12-10")
	var b := Modes.daily_sequence("2026-12-10")
	check_eq(a, b, "daily: same date -> identical sequence")
	check_eq(Modes.daily_seed("2026-12-10"), Modes.daily_seed("2026-12-10"), "daily: same date -> same seed")
	check(Modes.daily_seed("2026-12-10") != Modes.daily_seed("2026-12-11"), "daily: different dates -> different seeds")
	check(Modes.daily_seed("2026-12-10") >= 0, "daily: seed is non-negative")

	var c := Modes.daily_sequence("2026-12-11")
	check(a != c, "daily: different dates -> different trials")

	# Across a month of dates, trials vary and every modifier appears.
	var modifiers_seen: Array = []
	var trials_seen: Array = []
	for day in range(1, 32):
		var date := "2027-01-%02d" % day
		var seq := Modes.daily_sequence(date)
		if not modifiers_seen.has(seq["modifier"]):
			modifiers_seen.append(seq["modifier"])
		var key := JSON.stringify(seq["enemies"]) + String(seq["modifier"])
		if not trials_seen.has(key):
			trials_seen.append(key)
	check_eq(modifiers_seen.size(), Modes.MODIFIERS.size(), "daily: all 7 modifiers appear over a month")
	check(trials_seen.size() >= 25, "daily: trials vary across dates")

	# Sequence shape: 5 distinct foes, escalating levels, valid modifier.
	check_eq(a["enemies"].size(), 5, "daily: 5 enemies")
	var ids: Array = []
	for foe in a["enemies"]:
		check(Modes.full_roster().has(String(foe["enemy_id"])), "daily: foe in full roster")
		check(not ids.has(String(foe["enemy_id"])), "daily: foes are distinct")
		ids.append(String(foe["enemy_id"]))
	check_eq(a["enemies"][0]["level"], 2, "daily: first foe level 2")
	check_eq(a["enemies"][4]["level"], 6, "daily: last foe level 6")
	check(not Modes.modifier_def(String(a["modifier"])).is_empty(), "daily: modifier is a known modifier")
	check_eq(a["modifier_id"], Modes.modifier_id(String(a["modifier"])), "daily: modifier id consistent")

	# Date validation.
	check(Modes.daily_date_valid("2026-12-10"), "daily: valid date accepted")
	check(not Modes.daily_date_valid("2026-13-10"), "daily: month 13 rejected")
	check(not Modes.daily_date_valid("10-12-2026"), "daily: swapped date rejected")
	check(not Modes.daily_date_valid(""), "daily: empty date rejected")
	check(not Modes.daily_date_valid("2026/12/10"), "daily: slash date rejected")
	check(Modes.daily_date_valid(Modes.daily_today()), "daily: today() is a valid date")


func _test_daily_modifiers() -> void:
	# The seven modifiers, by exact display name.
	var names: Array = []
	for mod in Modes.MODIFIERS:
		names.append(String(mod["name"]))
	check_eq(names, ["No potions", "Crits deal 3x", "Enemy ATK +20%", "Hero heals on crit",
		"Double gold", "No Defend", "Quick Strike cooldown 0"], "modifier: exact modifier list")

	# Crits deal 3x: crit multiplier 3.0 (vs standard 1.5), on-top mult 2.0.
	check_approx(Modes.modifier_crit_multiplier("Crits deal 3x"), 3.0, "modifier: crits 3x multiplier")
	check_approx(Modes.modifier_crit_multiplier("Double gold"), 1.5, "modifier: standard crit multiplier otherwise")
	check_approx(Modes.modifier_damage_mult("Crits deal 3x", true), 2.0, "modifier: crit damage on-top mult 2.0")
	check_approx(Modes.modifier_damage_mult("Crits deal 3x", false), 1.0, "modifier: non-crit unaffected by crits-3x")
	check_approx(Modes.modifier_damage_mult("No potions", true), 1.0, "modifier: other mods leave damage alone")
	# Net crit damage = 3x base: 1.5 (GL) * 2.0 (on-top) == 3.0.
	check_approx(GL.CRIT_MULTIPLIER * Modes.modifier_damage_mult("Crits deal 3x", true), 3.0, "modifier: net crit = 3x base")

	# Enemy ATK +20% / Double gold.
	check_approx(Modes.modifier_enemy_atk_mult("Enemy ATK +20%"), 1.2, "modifier: enemy atk +20%")
	check_approx(Modes.modifier_enemy_atk_mult("No Defend"), 1.0, "modifier: enemy atk neutral otherwise")
	check_approx(Modes.modifier_gold_mult("Double gold"), 2.0, "modifier: double gold")
	check_approx(Modes.modifier_gold_mult("Crits deal 3x"), 1.0, "modifier: gold neutral otherwise")

	# Action gates.
	check(not Modes.modifier_allows_potion("No potions"), "modifier: No potions blocks potions")
	check(Modes.modifier_allows_potion("Double gold"), "modifier: potions allowed otherwise")
	check(not Modes.modifier_allows_defend("No Defend"), "modifier: No Defend blocks defend")
	check(Modes.modifier_allows_defend("No potions"), "modifier: defend allowed otherwise")
	check(not Modes.modifier_allows_action("No potions", "potion"), "modifier: action gate blocks potion")
	check(Modes.modifier_allows_action("No potions", "attack"), "modifier: action gate allows attack")
	check(not Modes.modifier_allows_action("No Defend", "defend"), "modifier: action gate blocks defend")
	check(Modes.modifier_allows_action("No Defend", "quick"), "modifier: action gate allows quick strike")

	# Quick Strike cooldown 0.
	check_eq(Modes.modifier_quick_strike_cooldown("Quick Strike cooldown 0"), 0, "modifier: quick cd 0")
	check_eq(Modes.modifier_quick_strike_cooldown("Double gold"), GL.QUICK_STRIKE_COOLDOWN, "modifier: quick cd standard otherwise")

	# Hero heals on crit: 25% of damage, min 1; 0 under other modifiers.
	check_eq(Modes.modifier_crit_heal("Hero heals on crit", 40), 10, "modifier: crit heal 25% of 40")
	check_eq(Modes.modifier_crit_heal("Hero heals on crit", 2), 1, "modifier: crit heal minimum 1")
	check_eq(Modes.modifier_crit_heal("Double gold", 40), 0, "modifier: no crit heal otherwise")

	# Ids resolve the same as display names; unknown modifiers are neutral.
	check_approx(Modes.modifier_enemy_atk_mult("enemy_atk_up"), 1.2, "modifier: id form resolves")
	check_eq(Modes.modifier_id("No potions"), "no_potions", "modifier: name -> id")
	check(Modes.modifier_allows_potion(""), "modifier: empty modifier is neutral")
	check(Modes.modifier_allows_potion("Bogus Mod"), "modifier: unknown modifier is neutral")
	check_approx(Modes.modifier_damage_mult("Bogus Mod", true), 1.0, "modifier: unknown modifier damage neutral")


func _test_daily_build_and_run() -> void:
	# Built foes match the sequence specs and carry modifier scaling.
	var date := "2026-12-10"
	var seq := Modes.daily_sequence(date)
	for i in 5:
		var foe := Modes.daily_build_enemy(date, i)
		check_eq(foe["id"], seq["enemies"][i]["enemy_id"], "daily build: foe %d matches spec" % i)
		check_eq(foe["daily_index"], i, "daily build: index tagged")
		check_eq(foe["hp"], foe["max_hp"], "daily build: starts at full hp")

	# Find a date with each stat modifier and verify pre-scaling.
	var atk_date := ""
	var gold_date := ""
	for day in range(1, 90):
		var d := "2027-03-%02d" % ((day % 28) + 1)
		var s := Modes.daily_sequence(d)
		if s["modifier_id"] == "enemy_atk_up" and atk_date == "":
			atk_date = d
		if s["modifier_id"] == "double_gold" and gold_date == "":
			gold_date = d
	check(atk_date != "", "daily build: found an Enemy ATK +20% date")
	check(gold_date != "", "daily build: found a Double gold date")
	var atk_foe := Modes.daily_build_enemy(atk_date, 0)
	var atk_base := GL.make_enemy(String(atk_foe["id"]), int(atk_foe["level"]), String(atk_foe["area_id"]))
	check_eq(atk_foe["attack"], int(round(float(atk_base["attack"]) * 1.2)), "daily build: enemy atk pre-scaled +20%")
	var gold_foe := Modes.daily_build_enemy(gold_date, 0)
	var gold_base := GL.make_enemy(String(gold_foe["id"]), int(gold_foe["level"]), String(gold_foe["area_id"]))
	check_eq(gold_foe["gold_reward"], gold_base["gold_reward"] * 2, "daily build: gold pre-doubled")

	# Run advancement: 5 victories complete; defeat finishes incomplete.
	var run := Modes.daily_run_new(date)
	check_eq(run["index"], 0, "daily run: starts at foe 0")
	check_eq(run["modifier"], seq["modifier"], "daily run: carries the day's modifier")
	for i in 4:
		run = Modes.daily_advance(run, true)
	check_eq(run["enemies_defeated"], 4, "daily run: 4 defeated")
	check(not run["completed"], "daily run: not complete at 4")
	run = Modes.daily_advance(run, true)
	check(run["completed"], "daily run: 5th victory completes")
	check(run["finished"], "daily run: completed run is finished")

	run = Modes.daily_run_new(date)
	run = Modes.daily_advance(run, true)
	run = Modes.daily_advance(run, false)
	check(run["finished"], "daily run: defeat finishes")
	check(not run["completed"], "daily run: defeat is not a completion")
	check_eq(run["enemies_defeated"], 1, "daily run: partial progress kept")


# ---------------------------------------------------------------------------
func _test_boss_rush() -> void:
	var seq := Modes.boss_rush_sequence(5)
	check_eq(seq.size(), 3, "rush: 3 bosses")
	check_eq(seq[0]["boss_kind"], "boss_guardian", "rush: guardian first")
	check_eq(seq[1]["boss_kind"], "boss_frost", "rush: frost second")
	check_eq(seq[2]["boss_kind"], "boss_storm", "rush: storm third")
	check(seq[0]["level"] < seq[1]["level"] and seq[1]["level"] < seq[2]["level"], "rush: levels escalate")
	check(float(seq[0]["hp_mult"]) < float(seq[1]["hp_mult"]) and float(seq[1]["hp_mult"]) < float(seq[2]["hp_mult"]), "rush: hp scaling escalates")
	check(float(seq[0]["atk_mult"]) < float(seq[2]["atk_mult"]), "rush: atk scaling escalates")
	for i in 3:
		check(GL.BOSS_MODELS.has(String(seq[i]["enemy_id"])), "rush: slot %d is a boss model" % i)
		check(seq[i]["is_boss"], "rush: slot %d flagged boss" % i)

	# Built bosses: real GameLogic bosses, kind matches slot, scaling applied.
	for i in 3:
		var foe := Modes.boss_rush_build_enemy(i, 5)
		check_eq(foe["id"], seq[i]["boss_kind"], "rush build: slot %d kind matches" % i)
		check(foe["is_boss"], "rush build: slot %d is_boss" % i)
		check_eq(foe["hp"], foe["max_hp"], "rush build: slot %d full hp" % i)
	var first := Modes.boss_rush_build_enemy(0, 5)
	var last := Modes.boss_rush_build_enemy(2, 5)
	check(last["max_hp"] > first["max_hp"], "rush build: final boss is tankiest")

	# 50% heal between bosses.
	var hero := GL.make_hero()
	hero["hp"] = 30
	var res := Modes.apply_boss_rush_heal(hero)
	check_eq(res["healed"], 50, "rush heal: 50% of 100 max HP")
	check_eq(hero["hp"], 80, "rush heal: hp 30 -> 80")
	hero["hp"] = 90
	res = Modes.apply_boss_rush_heal(hero)
	check_eq(hero["hp"], 100, "rush heal: capped at max HP")

	# Run flow: heal between bosses, clock stops on clear/defeat.
	var run := Modes.boss_rush_run_new(5, 1000)
	check_eq(run["index"], 0, "rush run: starts at boss 0")
	run = Modes.boss_rush_advance(run, true, 61000)
	check(run["heal_between"], "rush run: heal offered after boss 1")
	check_eq(run["index"], 1, "rush run: advances to boss 1")
	run = Modes.boss_rush_advance(run, true, 121000)
	check(run["heal_between"], "rush run: heal offered after boss 2")
	run = Modes.boss_rush_advance(run, true, 181000)
	check(run["completed"], "rush run: 3rd victory completes")
	check(run["finished"], "rush run: completed run finished")
	check(not run["heal_between"], "rush run: no heal after the final boss")
	check_eq(run["final_time_ms"], 180000, "rush run: final time 180s")
	check_eq(Modes.format_time(run["final_time_ms"]), "03:00.0", "rush run: final time formats")

	run = Modes.boss_rush_run_new(5, 0)
	run = Modes.boss_rush_advance(run, false, 30000)
	check(run["finished"], "rush run: defeat finishes")
	check(not run["completed"], "rush run: defeat not a clear")
	check_eq(run["final_time_ms"], 30000, "rush run: clock stops at defeat")


func _test_timer() -> void:
	var t := Modes.timer_start(1000)
	check(t["running"], "timer: start runs")
	check_eq(Modes.timer_elapsed_ms(t, 1000), 0, "timer: 0 at start")
	check_eq(Modes.timer_elapsed_ms(t, 3500), 2500, "timer: elapsed accrues")
	t = Modes.timer_stop(t, 3500)
	check(not t["running"], "timer: stop halts")
	check_eq(Modes.timer_elapsed_ms(t, 99999), 2500, "timer: stopped timer frozen")
	check_eq(Modes.timer_elapsed_ms(Modes.timer_new(), 5000), 0, "timer: fresh timer reads 0")

	check_eq(Modes.format_time(0), "00:00.0", "timer: 0 -> 00:00.0")
	check_eq(Modes.format_time(999), "00:00.9", "timer: sub-second tenths")
	check_eq(Modes.format_time(1000), "00:01.0", "timer: 1s")
	check_eq(Modes.format_time(61000), "01:01.0", "timer: 61s -> 01:01.0")
	check_eq(Modes.format_time(75400), "01:15.4", "timer: tenths digit")
	check_eq(Modes.format_time(599999), "09:59.9", "timer: just under 10 min")
	check_eq(Modes.format_time(3600000), "60:00.0", "timer: minutes grow past 59")
	check_eq(Modes.format_time(-500), "00:00.0", "timer: negative clamps to 0")


# ---------------------------------------------------------------------------
func _test_bests() -> void:
	var bests := Modes.bests_default()
	check_eq(bests["endless_best_wave"], 0, "bests: endless wave starts 0")
	check_eq(bests["endless_best_score"], 0, "bests: endless score starts 0")
	check_eq(bests["daily_best"], {}, "bests: daily empty")
	check_eq(bests["boss_rush_best_time"], 0, "bests: rush time 0 = unset")

	# Endless: only improvements stick; input not mutated (pure).
	var updated := Modes.update_bests(bests, {"mode": "endless", "wave": 12, "score": 12})
	check_eq(updated["endless_best_wave"], 12, "bests: endless best wave recorded")
	check_eq(bests["endless_best_wave"], 0, "bests: update is pure (input untouched)")
	updated = Modes.update_bests(updated, {"mode": "endless", "wave": 7, "score": 7})
	check_eq(updated["endless_best_wave"], 12, "bests: worse run does not lower best")
	check_eq(updated["endless_runs"], 2, "bests: runs still counted")
	updated = Modes.update_bests(updated, {"mode": "endless", "wave": 20, "score": 20})
	check_eq(updated["endless_best_wave"], 20, "bests: better run raises best")
	check_eq(updated["endless_best_score"], 20, "bests: score best tracks")

	# Report form flags improvements.
	var report := Modes.update_bests_report(updated, {"mode": "endless", "wave": 3, "score": 3})
	check(not report["improved"], "bests: report flags non-improvement")
	report = Modes.update_bests_report(updated, {"mode": "endless", "wave": 21, "score": 21})
	check(report["improved"], "bests: report flags new best")

	# Daily: per-date entries, better attempt wins, completion flag.
	updated = Modes.update_bests(updated, {"mode": "daily", "date": "2026-12-10",
		"completed": false, "enemies_defeated": 3, "modifier": "No potions"})
	check(not Modes.daily_completed(updated, "2026-12-10"), "bests: partial daily not completed")
	check_eq(Modes.daily_result_for(updated, "2026-12-10")["enemies_defeated"], 3, "bests: partial progress stored")
	updated = Modes.update_bests(updated, {"mode": "daily", "date": "2026-12-10",
		"completed": false, "enemies_defeated": 2, "modifier": "No potions"})
	check_eq(Modes.daily_result_for(updated, "2026-12-10")["enemies_defeated"], 3, "bests: worse retry keeps better entry")
	updated = Modes.update_bests(updated, {"mode": "daily", "date": "2026-12-10",
		"completed": true, "enemies_defeated": 5, "modifier": "No potions"})
	check(Modes.daily_completed(updated, "2026-12-10"), "bests: completed daily flagged")
	updated = Modes.update_bests(updated, {"mode": "daily", "date": "2026-12-11",
		"completed": true, "enemies_defeated": 5, "modifier": "Double gold"})
	check_eq(Modes.daily_completed_count(updated), 2, "bests: completion count 2")
	check(not Modes.daily_completed(updated, "2026-12-12"), "bests: unplayed date not completed")
	# Bad dates are ignored.
	var before := Modes.daily_completed_count(updated)
	updated = Modes.update_bests(updated, {"mode": "daily", "date": "not-a-date",
		"completed": true, "enemies_defeated": 5})
	check_eq(Modes.daily_completed_count(updated), before, "bests: invalid date ignored")

	# Boss rush: only clears count, lower time wins.
	updated = Modes.update_bests(updated, {"mode": "boss_rush", "completed": false, "time_ms": 60000})
	check_eq(updated["boss_rush_best_time"], 0, "bests: failed rush sets no time")
	check_eq(updated["boss_rush_clears"], 0, "bests: failed rush not a clear")
	updated = Modes.update_bests(updated, {"mode": "boss_rush", "completed": true, "time_ms": 240000})
	check_eq(updated["boss_rush_best_time"], 240000, "bests: first clear sets time")
	updated = Modes.update_bests(updated, {"mode": "boss_rush", "completed": true, "time_ms": 300000})
	check_eq(updated["boss_rush_best_time"], 240000, "bests: slower clear does not replace")
	check_eq(updated["boss_rush_clears"], 2, "bests: clears counted")
	updated = Modes.update_bests(updated, {"mode": "boss_rush", "completed": true, "time_ms": 180000})
	check_eq(updated["boss_rush_best_time"], 180000, "bests: faster clear replaces")

	# Leaderboard lines.
	var lines := Modes.bests_lines(updated)
	check_eq(lines.size(), 3, "bests: 3 leaderboard lines")
	check(String(lines[0]).contains("Wave: 20"), "bests: endless line shows best wave")
	check(String(lines[1]).contains("Completed: 2"), "bests: daily line shows completions")
	check(String(lines[2]).contains("03:00.0"), "bests: rush line shows formatted best time")
	var empty_lines := Modes.bests_lines(Modes.bests_default())
	check(String(empty_lines[0]).contains("No runs yet"), "bests: empty endless line")
	check(String(empty_lines[2]).contains("Not cleared yet"), "bests: empty rush line")

	# Normalize survives JSON floats and junk.
	var parsed: Variant = JSON.parse_string(JSON.stringify(updated))
	var normalized := Modes.normalize_bests(parsed)
	check_eq(normalized["endless_best_wave"], 20, "bests: JSON round-trip keeps wave")
	check(normalized["endless_best_wave"] is int, "bests: JSON float coerced to int")
	check_eq(normalized["boss_rush_best_time"], 180000, "bests: JSON round-trip keeps time")
	check(Modes.daily_completed(normalized, "2026-12-10"), "bests: JSON round-trip keeps daily flags")
	check_eq(Modes.normalize_bests(null), Modes.bests_default(), "bests: null normalizes to defaults")
	check_eq(Modes.normalize_bests("junk"), Modes.bests_default(), "bests: junk normalizes to defaults")


func _test_mode_select() -> void:
	check_eq(Modes.MODES.size(), 3, "modes: 3 mode entries")
	check_eq(Modes.mode_def("endless")["name"], "Endless", "modes: endless def")
	check_eq(Modes.mode_def("daily")["name"], "Daily Challenge", "modes: daily def")
	check_eq(Modes.mode_def("boss_rush")["name"], "Boss Rush", "modes: boss rush def")
	check(Modes.mode_def("bogus").is_empty(), "modes: unknown mode has no def")

	var fresh_state := Prog.new(GL.make_hero()).state_dict()
	check(Modes.mode_unlocked("endless", fresh_state), "modes: endless open from start")
	check(Modes.mode_unlocked("daily", fresh_state), "modes: daily open from start")
	check(not Modes.mode_unlocked("boss_rush", fresh_state), "modes: boss rush locked before any boss")
	check(Modes.mode_lock_hint("boss_rush", fresh_state) != "", "modes: locked rush shows a hint")
	check_eq(Modes.mode_lock_hint("endless", fresh_state), "", "modes: open mode has no hint")

	var prog = Prog.new(GL.make_hero())
	prog.on_boss_victory("glade")
	check(Modes.mode_unlocked("boss_rush", prog.state_dict()), "modes: boss rush opens after first boss")


func _test_save_key() -> void:
	# Bests ride the save file under SAVE_KEY; v4 saves (no key) default.
	var v4_save := Prog.serialize(GL.make_hero(), Prog.new(GL.make_hero()).state_dict(),
		GL.default_inventory(), 0, "glade")
	check_eq(Modes.extract_bests(v4_save), Modes.bests_default(), "save: v4 save extracts default bests")

	var bests := Modes.update_bests(Modes.bests_default(),
		{"mode": "endless", "wave": 9, "score": 9})
	var v5_save := v4_save.duplicate(true)
	v5_save[Modes.SAVE_KEY] = bests
	var parsed: Variant = JSON.parse_string(JSON.stringify(v5_save))
	var extracted := Modes.extract_bests(parsed)
	check_eq(extracted["endless_best_wave"], 9, "save: bests round-trip through JSON save")
	check_eq(Modes.SAVE_KEY, "modes_bests", "save: save key is modes_bests")
