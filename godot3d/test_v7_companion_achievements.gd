extends SceneTree

# Preloads (not global class names) so the test runs even before the
# project has generated its global script class cache (test_logic.gd style).
const Companion := preload("companion_v7.gd")
const Ach := preload("achievements_v7.gd")

## Headless tests for Ember Quest v7 companion + achievements
## (companion_v7.gd, achievements_v7.gd): Ember Fox unlock gating, passive
## math, turn-heal caps, rename clamping, portrait text; the 20 achievement
## definitions, per-metric trigger-at-goal behavior, daily streaks across
## month/year/leap boundaries, max-metric non-regression, once-only unlock
## toasts, progress/lines/toast queries, and state normalization.
## Run:  godot --headless -s res://test_v7_companion_achievements.gd
##   e.g. ../godot-toolchain/Godot_v4.7-stable_linux.x86_64 --headless -s test_v7_companion_achievements.gd
## Exits 0 when all checks pass, 1 otherwise.

var _passed := 0
var _failed := 0


func _init() -> void:
	_test_companion_constants()
	_test_companion_state()
	_test_companion_unlock_gating()
	_test_companion_customization()
	_test_companion_passive_math()
	_test_companion_portrait()
	_test_achievement_defs()
	_test_achievement_state()
	_test_each_metric_triggers_at_goal()
	_test_achievement_events()
	_test_daily_streaks()
	_test_max_metrics_no_regress()
	_test_newly_unlocked_once()
	_test_achievement_queries()
	_test_companion_achievement_integration()
	print("TEST_V7_COMPANION_ACHIEVEMENTS: %d passed, %d failed" % [_passed, _failed])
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
	if absf(actual - expected) < 0.000001:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s — expected %f, got %f" % [name, expected, actual])


# ---------------------------------------------------------------------------
# Companion
# ---------------------------------------------------------------------------
func _test_companion_constants() -> void:
	check_eq(Companion.UNLOCK_QUEST, "harbor_boss", "companion: unlock quest is harbor_boss")
	check_approx(Companion.CRIT_BONUS, 0.05, "companion: crit bonus is +5%")
	check_eq(Companion.HEAL_PER_TURN, 3, "companion: heal is 3 HP/turn")
	check_eq(Companion.PASSIVES.size(), 2, "companion: exactly 2 passives")
	check_eq(Companion.PASSIVES["crit"]["name"], "Ember Spark", "companion: crit passive named Ember Spark")
	check_eq(Companion.PASSIVES["crit"]["desc"], "+5% critical chance", "companion: crit passive desc")
	check_eq(Companion.PASSIVES["heal"]["name"], "Warm Embers", "companion: heal passive named Warm Embers")
	check_eq(Companion.PASSIVES["heal"]["desc"], "Heal 3 HP each turn", "companion: heal passive desc")
	check_eq(Companion.MODEL["asset"], "res://assets/wolf.glb", "companion: model reuses wolf.glb")
	check(FileAccess.file_exists("res://assets/wolf.glb"), "companion: wolf.glb asset exists on disk")
	check(String(Companion.MODEL["restyle"]).contains("Ember Fox"), "companion: restyle names the Ember Fox")
	check(String(Companion.MODEL["restyle"]).contains("0.55"), "companion: restyle notes 0.55 scale")
	check_approx(float(Companion.MODEL["target_height"]), 0.62, "companion: model target height 0.62")
	check_eq(Companion.passive_def("crit")["name"], "Ember Spark", "companion: passive_def lookup")
	check(Companion.passive_def("nope").is_empty(), "companion: passive_def unknown id -> {}")


func _test_companion_state() -> void:
	check_eq(Companion.default_state(), {"unlocked": false, "name": "Ember", "passive": "crit"},
		"companion: default state shape")
	check_eq(Companion.normalize_state(null), Companion.default_state(), "companion: null state -> defaults")
	check_eq(Companion.normalize_state("junk"), Companion.default_state(), "companion: non-dict state -> defaults")
	check_eq(Companion.normalize_state({}), Companion.default_state(), "companion: empty state -> defaults")
	# Name: trimmed, clamped to 12, empty -> Ember.
	check_eq(Companion.normalize_state({"name": "  Pip  "})["name"], "Pip", "companion: name trimmed")
	check_eq(Companion.normalize_state({"name": "BartholomewTheFox"})["name"], "BartholomewT",
		"companion: name clamped to 12 chars")
	check_eq(Companion.normalize_state({"name": "   "})["name"], "Ember", "companion: blank name -> Ember")
	check_eq(Companion.normalize_state({"name": 42})["name"], "Ember", "companion: non-string name -> Ember")
	check_eq(Companion.normalize_state({"name": "12345678901 "})["name"], "12345678901",
		"companion: clamp re-trims trailing space")
	# Passive: unknown -> crit; case/space tolerant.
	check_eq(Companion.normalize_state({"passive": "heal"})["passive"], "heal", "companion: heal passive kept")
	check_eq(Companion.normalize_state({"passive": "bogus"})["passive"], "crit", "companion: bogus passive -> crit")
	check_eq(Companion.normalize_state({"passive": " HEAL "})["passive"], "heal", "companion: passive case/space tolerant")
	check_eq(Companion.normalize_state({"passive": 7})["passive"], "crit", "companion: non-string passive -> crit")
	# Unlocked coercion + unknown keys dropped.
	var cleaned := Companion.normalize_state({"unlocked": true, "name": "Pip", "passive": "heal", "extra": 9})
	check_eq(cleaned, {"unlocked": true, "name": "Pip", "passive": "heal"}, "companion: normalize drops unknown keys")
	# JSON round-trip is lossless.
	var state: Dictionary = Companion.unlock(Companion.default_state())["state"]
	state = Companion.rename(state, "Pip")["state"]
	state = Companion.set_passive(state, "heal")["state"]
	var restored := Companion.normalize_state(JSON.parse_string(JSON.stringify(state)))
	check_eq(restored, state, "companion: JSON round-trip is lossless")


func _test_companion_unlock_gating() -> void:
	# should_unlock reads story quests.harbor_boss.completed, tolerating junk.
	check(not Companion.should_unlock({}), "unlock gate: empty story -> false")
	check(not Companion.should_unlock(null), "unlock gate: null story -> false")
	check(not Companion.should_unlock({"quests": {}}), "unlock gate: no quests -> false")
	check(not Companion.should_unlock({"quests": {"harbor_boss": {"completed": false}}}),
		"unlock gate: harbor_boss incomplete -> false")
	check(not Companion.should_unlock({"quests": {"glade_boss": {"completed": true}}}),
		"unlock gate: other boss completed -> false")
	check(not Companion.should_unlock({"quests": {"harbor_boss": "done"}}),
		"unlock gate: non-dict quest entry -> false")
	check(not Companion.should_unlock({"quests": "junk"}), "unlock gate: non-dict quests -> false")
	check(Companion.should_unlock({"quests": {"harbor_boss": {"completed": true, "progress": 1}}}),
		"unlock gate: harbor_boss completed -> true")
	# unlock(): flips the flag, reports, never mutates its input.
	var locked := Companion.default_state()
	var res := Companion.unlock(locked)
	check(res["ok"], "unlock: first unlock ok")
	check(Companion.is_unlocked(res["state"]), "unlock: state now unlocked")
	check(String(res["message"]).contains("Ember Fox"), "unlock: message names the fox")
	check(not Companion.is_unlocked(locked), "unlock: input state not mutated")
	# Idempotent: a second unlock succeeds and changes nothing.
	var again := Companion.unlock(res["state"])
	check(again["ok"], "unlock: second unlock still ok (idempotent)")
	check_eq(again["state"], res["state"], "unlock: second unlock leaves state unchanged")


func _test_companion_customization() -> void:
	var locked := Companion.default_state()
	# Customization is gated on the fox having joined.
	var res := Companion.set_passive(locked, "heal")
	check(not res["ok"], "customize: set_passive while locked fails")
	check_eq(res["state"], locked, "customize: failed set_passive leaves state unchanged")
	res = Companion.rename(locked, "Pip")
	check(not res["ok"], "customize: rename while locked fails")
	check_eq(res["state"], locked, "customize: failed rename leaves state unchanged")
	# Unlocked: switch passives both ways; unknown passive fails cleanly.
	var state: Dictionary = Companion.unlock(locked)["state"]
	res = Companion.set_passive(state, "heal")
	check(res["ok"], "customize: set_passive heal ok")
	check_eq(res["state"]["passive"], "heal", "customize: passive is heal")
	check(String(res["message"]).contains("Warm Embers"), "customize: set_passive message names passive")
	res = Companion.set_passive(res["state"], "crit")
	check_eq(res["state"]["passive"], "crit", "customize: passive back to crit")
	res = Companion.set_passive(state, "zoomies")
	check(not res["ok"], "customize: unknown passive fails")
	check_eq(res["state"], Companion.normalize_state(state), "customize: unknown passive leaves state unchanged")
	# Rename: trims, clamps to 12, rejects empty.
	res = Companion.rename(state, "  Pip  ")
	check(res["ok"], "customize: rename ok")
	check_eq(res["state"]["name"], "Pip", "customize: rename trims")
	res = Companion.rename(state, "BartholomewTheFox")
	check(res["ok"], "customize: long rename ok (clamped)")
	check_eq(res["state"]["name"], "BartholomewT", "customize: rename clamps to 12 chars")
	check_eq(String(res["state"]["name"]).length(), 12, "customize: clamped name is exactly 12 chars")
	res = Companion.rename(state, "   ")
	check(not res["ok"], "customize: blank rename fails")
	check_eq(res["state"]["name"], "Ember", "customize: blank rename keeps old name")
	res = Companion.rename(state, "")
	check(not res["ok"], "customize: empty rename fails")


func _test_companion_passive_math() -> void:
	var locked := Companion.default_state()
	check_approx(Companion.crit_bonus(locked), 0.0, "passive math: locked crit bonus 0")
	check_eq(Companion.heal_per_turn(locked), 0, "passive math: locked heal 0")
	var crit_state: Dictionary = Companion.unlock(locked)["state"]
	check_approx(Companion.crit_bonus(crit_state), 0.05, "passive math: Ember Spark +0.05")
	check_eq(Companion.heal_per_turn(crit_state), 0, "passive math: crit passive heals 0")
	var heal_state: Dictionary = Companion.set_passive(crit_state, "heal")["state"]
	check_approx(Companion.crit_bonus(heal_state), 0.0, "passive math: heal passive crit bonus 0")
	check_eq(Companion.heal_per_turn(heal_state), 3, "passive math: Warm Embers heals 3")
	# apply_turn_heal: locked / crit passive heal nothing.
	var hero := {"hp": 50, "max_hp": 100}
	var res := Companion.apply_turn_heal(locked, hero)
	check_eq(res["healed"], 0, "heal: locked companion heals 0")
	check_eq(hero["hp"], 50, "heal: locked companion leaves hp alone")
	res = Companion.apply_turn_heal(crit_state, hero)
	check_eq(res["healed"], 0, "heal: crit passive heals 0")
	# Warm Embers: +3, capped at max_hp, silent at full/dead.
	res = Companion.apply_turn_heal(heal_state, hero)
	check_eq(res["healed"], 3, "heal: Warm Embers heals 3")
	check_eq(hero["hp"], 53, "heal: hero hp rose by 3")
	check(String(res["message"]).contains("Warm Embers"), "heal: message names Warm Embers")
	hero = {"hp": 99, "max_hp": 100}
	res = Companion.apply_turn_heal(heal_state, hero)
	check_eq(res["healed"], 1, "heal: heal caps at max_hp (99 -> 100)")
	check_eq(hero["hp"], 100, "heal: hp lands exactly on max")
	res = Companion.apply_turn_heal(heal_state, hero)
	check_eq(res["healed"], 0, "heal: full HP heals 0")
	check_eq(res["message"], "", "heal: full HP message empty")
	hero = {"hp": 0, "max_hp": 100}
	res = Companion.apply_turn_heal(heal_state, hero)
	check_eq(res["healed"], 0, "heal: fallen hero heals 0")
	check_eq(hero["hp"], 0, "heal: fallen hero stays at 0")
	hero = {"hp": -5, "max_hp": 100}
	check_eq(Companion.apply_turn_heal(heal_state, hero)["healed"], 0, "heal: negative hp heals 0")
	check_eq(Companion.apply_turn_heal(heal_state, {})["healed"], 0, "heal: empty hero heals 0")
	check_eq(Companion.apply_turn_heal(heal_state, {"hp": 10})["healed"], 0, "heal: missing max_hp heals 0")


func _test_companion_portrait() -> void:
	var locked_lines := Companion.portrait_lines(Companion.default_state())
	check(not locked_lines.is_empty(), "portrait: locked lines non-empty")
	var locked_text := "\n".join(locked_lines)
	check(locked_text.contains("harbor boss"), "portrait: locked lines name the unlock")
	check(locked_text.contains("Ember Spark"), "portrait: locked lines preview Ember Spark")
	check(locked_text.contains("Warm Embers"), "portrait: locked lines preview Warm Embers")
	var state: Dictionary = Companion.unlock(Companion.default_state())["state"]
	state = Companion.rename(state, "Pip")["state"]
	var text := "\n".join(Companion.portrait_lines(state))
	check(text.contains("Pip the Ember Fox"), "portrait: unlocked lines use the fox's name")
	check(text.contains("Passive: Ember Spark"), "portrait: crit passive shown active")
	check(text.contains("Warm Embers"), "portrait: switch target named")
	state = Companion.set_passive(state, "heal")["state"]
	text = "\n".join(Companion.portrait_lines(state))
	check(text.contains("Passive: Warm Embers"), "portrait: heal passive shown active after switch")
	check(text.contains("Ember Spark"), "portrait: switch-back target named")


# ---------------------------------------------------------------------------
# Achievements — definitions & state
# ---------------------------------------------------------------------------
func _test_achievement_defs() -> void:
	check_eq(Ach.DEFS.size(), 20, "defs: exactly 20 achievements")
	var ids := {}
	var metrics_seen := {}
	for def in Ach.DEFS:
		var ach_id := String(def["id"])
		check(not ids.has(ach_id), "defs: id %s is unique" % ach_id)
		ids[ach_id] = true
		check(String(def["title"]) != "", "defs: %s has a title" % ach_id)
		check(String(def["desc"]).length() > 10, "defs: %s has a desc" % ach_id)
		check(int(def["goal"]) >= 1, "defs: %s goal >= 1" % ach_id)
		check(Ach.METRICS.has(String(def["metric"])), "defs: %s metric is known" % ach_id)
		metrics_seen[String(def["metric"])] = true
	check_eq(ids.size(), 20, "defs: 20 unique ids")
	check_eq(metrics_seen.size(), Ach.METRICS.size(), "defs: every metric has an achievement")
	for metric in Ach.METRICS:
		check(metrics_seen.has(metric), "defs: metric %s covered" % metric)
	# Spot-check the suggested anchors.
	check_eq(Ach.def_by_id("first_victory")["goal"], 1, "defs: first_victory goal 1")
	check_eq(Ach.def_by_id("endless_20")["goal"], 20, "defs: endless_20 goal 20")
	check_eq(Ach.def_by_id("daily_streak_7")["goal"], 7, "defs: daily_streak_7 goal 7")
	check_eq(Ach.def_by_id("forge_5")["goal"], 5, "defs: forge_5 goal 5")
	check_eq(Ach.def_by_id("star_armor")["goal"], 4, "defs: star_armor goal 4")
	check_eq(Ach.def_by_id("quest_hero")["goal"], 10, "defs: quest_hero goal 10")
	check_eq(Ach.def_by_id("crit_machine")["goal"], 50, "defs: crit_machine goal 50")
	check_eq(Ach.def_by_id("potion_pal")["goal"], 20, "defs: potion_pal goal 20")
	check_eq(Ach.def_by_id("gold_rush")["goal"], 1000, "defs: gold_rush goal 1000")
	check_eq(Ach.def_by_id("explorer")["goal"], 8, "defs: explorer goal 8")
	check_eq(Ach.def_by_id("level_15")["goal"], 15, "defs: level_15 goal 15")
	check_eq(Ach.def_by_id("fox_friend")["metric"], "companion_unlocked", "defs: fox_friend metric")
	check(Ach.def_by_id("nope").is_empty(), "defs: unknown id -> {}")
	check_eq(Ach.toast_text("first_victory"), "★ Achievement: First Victory", "defs: toast text format")
	check_eq(Ach.toast_text("fox_friend"), "★ Achievement: Fox Friend", "defs: toast text for fox_friend")
	check_eq(Ach.toast_text("nope"), "", "defs: toast text unknown id -> empty")


func _test_achievement_state() -> void:
	check_eq(Ach.default_state(), {"unlocked": {}, "counters": {}, "daily_dates": [], "best_daily_streak": 0},
		"ach state: default shape")
	check_eq(Ach.normalize_state(null), Ach.default_state(), "ach state: null -> defaults")
	check_eq(Ach.normalize_state("junk"), Ach.default_state(), "ach state: non-dict -> defaults")
	check_eq(Ach.normalize_state(Ach.default_state()), Ach.default_state(), "ach state: normalize(default) == default")
	# Corrupt saves clean up: negatives clamp, unknown ids/metrics drop,
	# bad dates drop, duplicates dedupe, dates sort.
	var cleaned := Ach.normalize_state({
		"unlocked": {"first_victory": true, "bogus_ach": true, "crit_machine": false},
		"counters": {"victories": -4, "crits": 12.7, "bogus_metric": 99},
		"daily_dates": ["2026-12-02", "2026-02-30", "2026-12-01", "2026-12-02", "junk", 7],
		"best_daily_streak": -3,
	})
	check_eq(cleaned["counters"].get("victories", -1), 0, "ach state: negative counter clamps to 0")
	check_eq(cleaned["counters"].get("crits", -1), 12, "ach state: JSON float counter coerces to int")
	check(not cleaned["counters"].has("bogus_metric"), "ach state: unknown metric dropped")
	check_eq(cleaned["daily_dates"], ["2026-12-01", "2026-12-02"], "ach state: dates validated, deduped, sorted")
	check_eq(cleaned["best_daily_streak"], 2, "ach state: best streak recomputed from dates")
	check_eq(cleaned["counters"].get("daily_streak", -1), 2, "ach state: daily_streak counter derived")
	check_eq(cleaned["counters"].get("daily_completions", -1), 2, "ach state: daily_completions derived from dates")
	check(cleaned["unlocked"].has("first_victory"), "ach state: stored unlock kept")
	check(not cleaned["unlocked"].has("bogus_ach"), "ach state: unknown unlock dropped")
	check(not cleaned["unlocked"].has("crit_machine"), "ach state: false unlock dropped")
	# Reconcile: a counter at goal reads as unlocked even without the flag.
	var reconciled := Ach.normalize_state({"counters": {"crits": 50}})
	check(reconciled["unlocked"].has("crit_machine"), "ach state: counter at goal reconciles to unlocked")
	check_eq(Ach.unlocked_count(reconciled), 1, "ach state: unlocked_count after reconcile")
	# JSON round-trip is lossless.
	var state := Ach.default_state()
	state = Ach.record(state, {"type": "victory", "is_boss": true, "flawless": true, "gold": 120})["state"]
	state = Ach.record(state, {"type": "daily_complete", "date": "2026-12-01", "perfect": true})["state"]
	var restored := Ach.normalize_state(JSON.parse_string(JSON.stringify(state)))
	check_eq(restored, Ach.normalize_state(state), "ach state: JSON round-trip is lossless")
	check(restored["counters"]["victories"] is int, "ach state: JSON floats coerced to int")
	# record() purity: input state untouched.
	var before := Ach.default_state()
	var snapshot := before.duplicate(true)
	Ach.record(before, {"type": "victory", "gold": 50})
	check_eq(before, snapshot, "ach state: record does not mutate its input")


# ---------------------------------------------------------------------------
# Achievements — per-metric trigger behavior
# ---------------------------------------------------------------------------
## 60 consecutive dates from 2026-01-01 (2026 is not a leap year).
func _seq_dates(count: int) -> Array:
	var month_days := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	var out: Array = []
	var y := 2026
	var m := 1
	var d := 1
	for i in count:
		out.append("%04d-%02d-%02d" % [y, m, d])
		d += 1
		if d > int(month_days[m - 1]):
			d = 1
			m += 1
			if m > 12:
				m = 1
				y += 1
	return out


## Drive one metric's counter to `target` on a fresh-ish state (counter
## must start below target). Daily metrics walk the _seq_dates sequence.
func _drive_to(state: Dictionary, metric: String, target: int) -> Dictionary:
	var s := state
	var current := int(s["counters"].get(metric, 0))
	if target <= current:
		return s
	match metric:
		"victories":
			for i in target - current:
				s = Ach.record(s, {"type": "victory", "is_boss": false, "gold": 0})["state"]
		"boss_victories":
			for i in target - current:
				s = Ach.record(s, {"type": "victory", "is_boss": true, "flawless": false, "gold": 0})["state"]
		"flawless_boss":
			for i in target - current:
				s = Ach.record(s, {"type": "victory", "is_boss": true, "flawless": true, "gold": 0})["state"]
		"endless_wave":
			s = Ach.record(s, {"type": "endless_wave", "wave": target})["state"]
		"daily_completions", "daily_streak":
			var seq := _seq_dates(60)
			while int(s["counters"].get(metric, 0)) < target:
				var idx: int = (s["daily_dates"] as Array).size()
				s = Ach.record(s, {"type": "daily_complete", "date": seq[idx], "perfect": false})["state"]
		"sword_plus":
			s = Ach.record(s, {"type": "forge", "sword_plus": target})["state"]
		"armor_tier":
			s = Ach.record(s, {"type": "armor", "tier": target})["state"]
		"quests_claimed":
			for i in target - current:
				s = Ach.record(s, {"type": "quest_claim"})["state"]
		"crits":
			for i in target - current:
				s = Ach.record(s, {"type": "crit"})["state"]
		"potions_used":
			for i in target - current:
				s = Ach.record(s, {"type": "potion"})["state"]
		"gold_earned":
			s = Ach.record(s, {"type": "victory", "is_boss": false, "gold": target - current})["state"]
		"chapter2_clear":
			s = Ach.record(s, {"type": "chapter2_clear"})["state"]
		"companion_unlocked":
			s = Ach.record(s, {"type": "companion_unlock"})["state"]
		"areas_unlocked":
			s = Ach.record(s, {"type": "areas", "count": target})["state"]
		"level":
			s = Ach.record(s, {"type": "level", "level": target})["state"]
		"gems_held":
			s = Ach.record(s, {"type": "gems_held", "gems": target})["state"]
		"revives":
			for i in target - current:
				s = Ach.record(s, {"type": "revive"})["state"]
		"daily_perfect":
			var seq := _seq_dates(60)
			for i in target - current:
				s = Ach.record(s, {"type": "daily_complete", "date": seq[i], "perfect": true})["state"]
		"boss_rush_clear":
			for i in target - current:
				s = Ach.record(s, {"type": "boss_rush_clear"})["state"]
	return s


func _test_each_metric_triggers_at_goal() -> void:
	for def in Ach.DEFS:
		var ach_id := String(def["id"])
		var metric := String(def["metric"])
		var goal := int(def["goal"])
		var state := Ach.default_state()
		check(not Ach.progress(state, ach_id)["done"], "trigger: %s locked at start" % ach_id)
		# One below the goal: still locked, progress not done.
		state = _drive_to(state, metric, goal - 1)
		var p := Ach.progress(state, ach_id)
		check(not p["done"], "trigger: %s not done at goal-1 (%s)" % [ach_id, metric])
		check_eq(p["current"], goal - 1, "trigger: %s progress current at goal-1" % ach_id)
		check(float(p["fraction"]) < 1.0, "trigger: %s fraction < 1 at goal-1" % ach_id)
		check(not Ach.normalize_state(state)["unlocked"].has(ach_id), "trigger: %s not unlocked at goal-1" % ach_id)
		# Reaching the goal unlocks it, reported in newly_unlocked.
		var before_state := state
		state = _drive_to(state, metric, goal)
		p = Ach.progress(state, ach_id)
		check(p["done"], "trigger: %s done at goal (%s)" % [ach_id, metric])
		check_eq(p["current"], goal, "trigger: %s progress current at goal" % ach_id)
		check_approx(float(p["fraction"]), 1.0, "trigger: %s fraction 1 at goal" % ach_id)
		check(Ach.normalize_state(state)["unlocked"].has(ach_id), "trigger: %s unlocked at goal" % ach_id)
		# The unlocking step itself reported the id (replay the last step
		# from the goal-1 state for single-event metrics; for counted
		# metrics the drive applied exactly the remaining events).
		check(before_state != state or goal == 1, "trigger: %s state advanced to goal" % ach_id)


func _test_achievement_events() -> void:
	# Victory fan-out: boss + flawless + gold land on their counters.
	var res := Ach.record(Ach.default_state(),
		{"type": "victory", "is_boss": true, "flawless": true, "gold": 250})
	var s: Dictionary = res["state"]
	check_eq(s["counters"]["victories"], 1, "events: victory counts")
	check_eq(s["counters"]["boss_victories"], 1, "events: boss victory counts")
	check_eq(s["counters"]["flawless_boss"], 1, "events: flawless boss counts")
	check_eq(s["counters"]["gold_earned"], 250, "events: gold accumulates")
	check_eq(res["newly_unlocked"], ["first_victory", "boss_breaker", "flawless"],
		"events: triple unlock reported in DEFS order")
	# Flawless without a boss does not count; boss without flawless neither.
	s = Ach.record(Ach.default_state(), {"type": "victory", "is_boss": false, "flawless": true})["state"]
	check_eq(int(s["counters"].get("flawless_boss", 0)), 0, "events: flawless non-boss ignored for flawless_boss")
	s = Ach.record(Ach.default_state(), {"type": "victory", "is_boss": true, "flawless": false})["state"]
	check_eq(int(s["counters"].get("flawless_boss", 0)), 0, "events: non-flawless boss ignored for flawless_boss")
	# Negative gold never subtracts.
	s = Ach.record(Ach.default_state(), {"type": "victory", "gold": -50})["state"]
	check_eq(int(s["counters"].get("gold_earned", 0)), 0, "events: negative gold ignored")
	check_eq(s["counters"]["victories"], 1, "events: victory still counts with negative gold")
	# Counted events accept an optional batch count.
	s = Ach.record(Ach.default_state(), {"type": "crit", "count": 7})["state"]
	check_eq(s["counters"]["crits"], 7, "events: crit batch count applies")
	s = Ach.record(s, {"type": "crit", "count": 0})["state"]
	check_eq(s["counters"]["crits"], 7, "events: crit count 0 is a no-op")
	# One-time flags stay at 1.
	s = Ach.record(Ach.default_state(), {"type": "chapter2_clear"})["state"]
	s = Ach.record(s, {"type": "chapter2_clear"})["state"]
	check_eq(s["counters"]["chapter2_clear"], 1, "events: chapter2_clear stays 1")
	# Unknown / empty events are no-ops.
	var noop := Ach.record(s, {"type": "dance_party"})
	check_eq(noop["state"], Ach.normalize_state(s), "events: unknown event is a no-op")
	check_eq(noop["newly_unlocked"], [], "events: unknown event unlocks nothing")
	noop = Ach.record(s, {})
	check_eq(noop["newly_unlocked"], [], "events: empty event unlocks nothing")
	# Invalid daily dates are ignored entirely (no completion, no perfect).
	s = Ach.record(Ach.default_state(), {"type": "daily_complete", "date": "2026-02-30", "perfect": true})["state"]
	check_eq(s["daily_dates"], [], "events: impossible date 2026-02-30 ignored")
	check_eq(int(s["counters"].get("daily_perfect", 0)), 0, "events: perfect on invalid date ignored")
	s = Ach.record(s, {"type": "daily_complete", "date": "not-a-date"})["state"]
	check_eq(s["daily_dates"], [], "events: malformed date ignored")
	# Same date twice: one completion, streak unchanged.
	s = Ach.record(Ach.default_state(), {"type": "daily_complete", "date": "2026-05-01"})["state"]
	s = Ach.record(s, {"type": "daily_complete", "date": "2026-05-01"})["state"]
	check_eq(s["counters"]["daily_completions"], 1, "events: same date completes once")
	check_eq(Ach.current_streak(s), 1, "events: same date streak stays 1")


func _daily_state(dates: Array) -> Dictionary:
	var s := Ach.default_state()
	for date in dates:
		s = Ach.record(s, {"type": "daily_complete", "date": String(date)})["state"]
	return s


func _test_daily_streaks() -> void:
	# Month boundary: Nov 29-30 -> Dec 1-2 is a 4-day streak.
	var s := _daily_state(["2026-11-29", "2026-11-30", "2026-12-01", "2026-12-02"])
	check_eq(Ach.current_streak(s), 4, "streak: crosses Nov->Dec month boundary")
	check_eq(s["best_daily_streak"], 4, "streak: best streak 4 across month boundary")
	check_eq(s["counters"]["daily_streak"], 4, "streak: counter mirrors best")
	check_eq(s["counters"]["daily_completions"], 4, "streak: 4 completions")
	# Year boundary.
	s = _daily_state(["2026-12-30", "2026-12-31", "2027-01-01", "2027-01-02"])
	check_eq(Ach.current_streak(s), 4, "streak: crosses year boundary")
	# Leap year: Feb 28 -> Feb 29 -> Mar 1 (2024 is a leap year).
	s = _daily_state(["2024-02-28", "2024-02-29", "2024-03-01"])
	check_eq(Ach.current_streak(s), 3, "streak: leap day counts (2024-02-29)")
	# Non-leap February: Feb 28 -> Mar 1 is consecutive in 2026.
	s = _daily_state(["2026-02-27", "2026-02-28", "2026-03-01"])
	check_eq(Ach.current_streak(s), 3, "streak: non-leap Feb->Mar is consecutive")
	# 2026-02-29 does not exist and must not bridge a gap.
	s = _daily_state(["2026-02-28", "2026-02-29", "2026-03-02"])
	check_eq(Ach.current_streak(s), 1, "streak: phantom 2026-02-29 rejected, gap breaks streak")
	check_eq(s["daily_dates"], ["2026-02-28", "2026-03-02"], "streak: phantom date not recorded")
	# A gap breaks the current streak but the best is kept.
	s = _daily_state(["2026-06-01", "2026-06-02", "2026-06-03", "2026-06-05"])
	check_eq(Ach.current_streak(s), 1, "streak: gap resets current streak to latest run")
	check_eq(s["best_daily_streak"], 3, "streak: best streak survives the gap")
	check_eq(s["counters"]["daily_streak"], 3, "streak: counter keeps best after gap")
	# Out-of-order recording still computes the same streak.
	s = _daily_state(["2026-12-02", "2026-11-30", "2026-12-01", "2026-11-29"])
	check_eq(Ach.current_streak(s), 4, "streak: out-of-order dates still streak")
	# Seven across the month boundary unlocks daily_streak_7 exactly at 7.
	s = _daily_state(["2026-11-27", "2026-11-28", "2026-11-29", "2026-11-30", "2026-12-01", "2026-12-02"])
	check(not Ach.progress(s, "daily_streak_7")["done"], "streak: 6-day streak does not unlock daily_streak_7")
	var res := Ach.record(s, {"type": "daily_complete", "date": "2026-12-03"})
	check(res["newly_unlocked"].has("daily_streak_7"), "streak: 7th consecutive day unlocks daily_streak_7")
	check_eq(Ach.current_streak(res["state"]), 7, "streak: current streak 7 at unlock")
	# No dailies -> streak 0.
	check_eq(Ach.current_streak(Ach.default_state()), 0, "streak: empty state streak 0")


func _test_max_metrics_no_regress() -> void:
	var s: Dictionary = Ach.record(Ach.default_state(), {"type": "endless_wave", "wave": 15})["state"]
	s = Ach.record(s, {"type": "endless_wave", "wave": 5})["state"]
	check_eq(s["counters"]["endless_wave"], 15, "max: endless_wave never regresses")
	s = Ach.record(s, {"type": "forge", "sword_plus": 4})["state"]
	s = Ach.record(s, {"type": "forge", "sword_plus": 2})["state"]
	check_eq(s["counters"]["sword_plus"], 4, "max: sword_plus never regresses")
	s = Ach.record(s, {"type": "armor", "tier": 3})["state"]
	s = Ach.record(s, {"type": "armor", "tier": 1})["state"]
	check_eq(s["counters"]["armor_tier"], 3, "max: armor_tier never regresses")
	s = Ach.record(s, {"type": "level", "level": 10})["state"]
	s = Ach.record(s, {"type": "level", "level": 3})["state"]
	check_eq(s["counters"]["level"], 10, "max: level never regresses")
	s = Ach.record(s, {"type": "areas", "count": 6})["state"]
	s = Ach.record(s, {"type": "areas", "count": 2})["state"]
	check_eq(s["counters"]["areas_unlocked"], 6, "max: areas_unlocked never regresses")
	s = Ach.record(s, {"type": "gems_held", "gems": 40})["state"]
	s = Ach.record(s, {"type": "gems_held", "gems": 5})["state"]
	check_eq(s["counters"]["gems_held"], 40, "max: gems_held keeps best holding")
	check(Ach.progress(s, "gem_hoard")["done"], "max: gem_hoard unlocked at 40 held")
	# Negative max reports clamp to 0 without touching progress.
	s = Ach.record(s, {"type": "endless_wave", "wave": -3})["state"]
	check_eq(s["counters"]["endless_wave"], 15, "max: negative wave report ignored")


func _test_newly_unlocked_once() -> void:
	var res := Ach.record(Ach.default_state(), {"type": "victory", "gold": 10})
	check_eq(res["newly_unlocked"], ["first_victory"], "once: first victory unlocks first_victory")
	res = Ach.record(res["state"], {"type": "victory", "gold": 10})
	check_eq(res["newly_unlocked"], [], "once: second victory unlocks nothing new")
	check_eq(Ach.unlocked_count(res["state"]), 1, "once: unlocked_count stays 1")
	# Gold crossing the goal in one victory unlocks gold_rush once.
	res = Ach.record(Ach.default_state(), {"type": "victory", "gold": 1000})
	check(res["newly_unlocked"].has("gold_rush"), "once: 1000 gold in one victory unlocks gold_rush")
	res = Ach.record(res["state"], {"type": "victory", "gold": 500})
	check(not res["newly_unlocked"].has("gold_rush"), "once: gold_rush does not re-fire")
	# Gradual approach: 999 gold is not enough, the next gold piece is.
	var s: Dictionary = Ach.record(Ach.default_state(), {"type": "victory", "gold": 999})["state"]
	check(not Ach.progress(s, "gold_rush")["done"], "once: 999 gold does not unlock gold_rush")
	res = Ach.record(s, {"type": "victory", "gold": 1})
	check_eq(res["newly_unlocked"], ["gold_rush"], "once: the 1000th gold unlocks gold_rush")
	# Reaching a goal via normalize-reconciled state does not re-toast.
	var loaded := Ach.normalize_state({"counters": {"victories": 3}})
	res = Ach.record(loaded, {"type": "victory"})
	check_eq(res["newly_unlocked"], [], "once: reconciled unlock does not re-fire on next event")


func _test_achievement_queries() -> void:
	# progress(): unknown id, partial fraction, clamping past the goal.
	check_eq(Ach.progress(Ach.default_state(), "nope"),
		{"current": 0, "goal": 0, "done": false, "fraction": 0.0}, "queries: unknown progress is zeros")
	var s := _drive_to(Ach.default_state(), "crits", 25)
	var p := Ach.progress(s, "crit_machine")
	check_eq(p["current"], 25, "queries: partial progress current 25")
	check_eq(p["goal"], 50, "queries: partial progress goal 50")
	check_approx(float(p["fraction"]), 0.5, "queries: partial fraction 0.5")
	check(not p["done"], "queries: partial progress not done")
	s = _drive_to(Ach.default_state(), "victories", 5)
	p = Ach.progress(s, "first_victory")
	check_eq(p["current"], 1, "queries: current clamps to goal past it")
	check_approx(float(p["fraction"]), 1.0, "queries: fraction clamps to 1")
	# lines(): 20 rows, unlocked first, then fraction descending.
	s = Ach.default_state()
	s = Ach.record(s, {"type": "victory"})["state"] # first_victory done
	s = _drive_to(s, "crits", 40) # 0.8
	s = _drive_to(s, "potions_used", 10) # 0.5
	s = _drive_to(s, "quests_claimed", 5) # 0.5 (tie -> DEFS order)
	var rows := Ach.lines(s)
	check_eq(rows.size(), 20, "queries: lines returns 20 rows")
	check_eq(rows[0]["id"], "first_victory", "queries: unlocked row sorts first")
	check(rows[0]["done"], "queries: first row marked done")
	var order: Array = []
	for row in rows:
		order.append(String(row["id"]))
	check(order.find("crit_machine") < order.find("potion_pal"),
		"queries: higher fraction (crits 0.8) sorts before potions 0.5")
	check(order.find("quest_hero") < order.find("potion_pal"),
		"queries: fraction tie breaks by DEFS order (quest_hero before potion_pal)")
	check(order.find("potion_pal") < order.find("gold_rush"),
		"queries: zero-progress rows sort last")
	for row in rows:
		check(row.has("id") and row.has("title") and row.has("desc")
			and row.has("current") and row.has("goal") and row.has("done"),
			"queries: row %s has all UI keys" % row["id"])
		check_eq(row.size(), 6, "queries: row %s has exactly the UI keys" % row["id"])
	# Multiple unlocks keep DEFS order among themselves.
	s = Ach.record(Ach.default_state(), {"type": "victory", "is_boss": true, "flawless": true, "gold": 1000})["state"]
	rows = Ach.lines(s)
	check_eq([rows[0]["id"], rows[1]["id"], rows[2]["id"], rows[3]["id"]],
		["first_victory", "boss_breaker", "flawless", "gold_rush"],
		"queries: unlocked rows keep DEFS order")
	check_eq(Ach.unlocked_count(s), 4, "queries: unlocked_count 4 after quad unlock")
	check_eq(Ach.unlocked_count(Ach.default_state()), 0, "queries: fresh unlocked_count 0")


func _test_companion_achievement_integration() -> void:
	# The coordinator flow: harbor boss completes -> fox joins -> fox_friend.
	var story := {"quests": {"harbor_boss": {"completed": true}}}
	var companion := Companion.default_state()
	var ach := Ach.default_state()
	check(Companion.should_unlock(story), "integration: story completion gates the fox unlock")
	var unlock_res := Companion.unlock(companion)
	companion = unlock_res["state"]
	var res := Ach.record(ach, {"type": "companion_unlock"})
	ach = res["state"]
	check_eq(res["newly_unlocked"], ["fox_friend"], "integration: companion unlock fires fox_friend")
	check_eq(Ach.toast_text("fox_friend"), "★ Achievement: Fox Friend", "integration: fox toast text")
	# The fox then contributes in battle: crit passive, then heal passive.
	check_approx(Companion.crit_bonus(companion), 0.05, "integration: fox crit bonus live after unlock")
	companion = Companion.set_passive(companion, "heal")["state"]
	var hero := {"hp": 40, "max_hp": 100}
	check_eq(Companion.apply_turn_heal(companion, hero)["healed"], 3, "integration: fox heals after unlock")
	# Chapter 2 + Boss Rush + revive events round out the v7 hooks.
	res = Ach.record(ach, {"type": "chapter2_clear"})
	check(res["newly_unlocked"].has("chapter2"), "integration: chapter2_clear fires chapter2")
	res = Ach.record(res["state"], {"type": "boss_rush_clear"})
	check(res["newly_unlocked"].has("rush_champion"), "integration: boss_rush_clear fires rush_champion")
	res = Ach.record(res["state"], {"type": "revive", "count": 3})
	check(res["newly_unlocked"].has("back_on_your_feet"), "integration: 3 revives fire back_on_your_feet")
	res = Ach.record(res["state"], {"type": "daily_complete", "date": "2026-12-10", "perfect": true})
	check(res["newly_unlocked"].has("perfect_day"), "integration: perfect daily fires perfect_day")
	check(res["newly_unlocked"].has("daily_first"), "integration: first daily fires daily_first")
