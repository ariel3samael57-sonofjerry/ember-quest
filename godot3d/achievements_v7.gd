extends RefCounted
class_name AchievementsV7

## Ember Quest v7 — ACHIEVEMENTS (pure logic, no scenes/UI).
## Twenty achievements tracked from gameplay counters: victories, bosses,
## Endless waves, Daily Challenge streaks, forge/armor progress, quests,
## crits, potions, gold, Chapter 2, the Ember Fox companion, areas, level,
## gems, revives, perfect dailies, and Boss Rush clears. The coordinator
## feeds gameplay events to record() and shows a toast for each id in the
## returned newly_unlocked list; the achievements panel renders lines().
##
## ---------------------------------------------------------------------------
## COORDINATOR API (wire against this; internals below may change)
## ---------------------------------------------------------------------------
## State (JSON-safe; nest it under an "achievements" key in the save file):
##   var ach: Dictionary = AchievementsV7.default_state()
##   ach = AchievementsV7.normalize_state(loaded.get("achievements", {}))
##   # state shape: {"unlocked": {ach_id: true}, "counters": {metric: int},
##   #               "daily_dates": ["YYYY-MM-DD", ...] (sorted, unique),
##   #               "best_daily_streak": int}
##
## Recording gameplay (call at each hook, then toast the unlocks):
##   var res := AchievementsV7.record(ach, {"type": "victory",
##       "is_boss": true, "flawless": hero_took_no_damage, "gold": gold_gain})
##   ach = res["state"]
##   for ach_id in res["newly_unlocked"]:
##       show_toast(AchievementsV7.toast_text(ach_id))  # "★ Achievement: ..."
##   record() is pure: it returns a NEW state and never mutates its input.
##   newly_unlocked lists each achievement exactly once, in DEFS order, at
##   the event that first reaches its goal.
##
## Event catalogue (event["type"] -> counters updated):
##   "victory"          {is_boss: bool, flawless: bool, gold: int}
##                      victories +1; boss_victories +1 when is_boss;
##                      flawless_boss +1 when is_boss and flawless (the hero
##                      lost 0 HP to enemy actions during that boss fight);
##                      gold_earned += max(gold, 0).
##   "endless_wave"     {wave: int}   endless_wave = max(counter, wave).
##                      Pass waves_survived (highest wave cleared).
##   "daily_complete"   {date: "YYYY-MM-DD", perfect: bool}
##                      Records the date once (replays of a date do not
##                      double-count); daily_completions = unique dates;
##                      daily_streak tracks the best consecutive-day run;
##                      daily_perfect +1 when perfect (trial cleared with
##                      no lost battle in that attempt). Invalid calendar
##                      dates (e.g. 2026-02-30) are ignored entirely.
##   "forge"            {sword_plus: int}  sword_plus = max(counter, value).
##   "armor"            {tier: int}        armor_tier = max(counter, tier).
##   "quest_claim"      {}                 quests_claimed +1 per claim.
##   "crit"             {}                 crits +1 per hero critical hit.
##   "potion"           {}                 potions_used +1 per potion drunk.
##   "chapter2_clear"   {}                 chapter2_clear set to 1.
##   "companion_unlock" {}                 companion_unlocked set to 1.
##   "areas"            {count: int}       areas_unlocked = max(counter, count).
##   "level"            {level: int}       level = max(counter, level).
##   "gems_held"        {gems: int}        gems_held = max(counter, gems).
##                      Fire whenever hero gems change (rewards, shop),
##                      passing the hero's current held gem count.
##   "revive"           {}                 revives +1 per revive.
##   "boss_rush_clear"  {}                 boss_rush_clear +1 per clear.
##   Counted events (quest_claim/crit/potion/revive/boss_rush_clear) accept
##   an optional "count" int (default 1) for batched reporting. Unknown
##   event types are a safe no-op.
##
## Counter rules: counted metrics accumulate; max metrics (endless_wave,
## sword_plus, armor_tier, areas_unlocked, level, gems_held, daily_streak)
## only ever rise, so a lower later report never regresses progress.
## daily_streak is derived from daily_dates: the current streak is the run
## of consecutive calendar days ending at the latest recorded date, and
## best_daily_streak (the counter the achievement reads) keeps the longest
## run ever, across month/year/leap boundaries. current_streak() exposes
## the live run for UI ("3-day streak!").
##
## Panel / queries:
##   AchievementsV7.lines(ach) -> [{id, title, desc, current, goal, done}]
##       sorted unlocked-first, then by progress fraction descending
##       (DEFS order breaks ties). current is clamped to goal for display.
##   AchievementsV7.progress(ach, "crit_machine")
##       -> {current, goal, done, fraction} (unknown id -> all zeros).
##   AchievementsV7.unlocked_count(ach) -> int (0..20).
##   AchievementsV7.def_by_id("fox_friend") -> the DEFS entry (or {}).
##
## normalize_state() repairs any loaded value: JSON floats coerce to ints,
## negative counters clamp to 0, unknown achievement/metric ids drop out,
## daily_dates keep only real calendar dates (unique, sorted), derived
## daily counters are recomputed, and unlocked is reconciled so an
## achievement whose counter already meets its goal reads as unlocked.

## Every tracked metric, in catalogue order. DEFS uses each metric once.
const METRICS := [
	"victories", "boss_victories", "flawless_boss", "endless_wave",
	"daily_completions", "daily_streak", "sword_plus", "armor_tier",
	"quests_claimed", "crits", "potions_used", "gold_earned",
	"chapter2_clear", "companion_unlocked", "areas_unlocked", "level",
	"gems_held", "revives", "daily_perfect", "boss_rush_clear",
]

## Metrics that take the maximum reported value instead of accumulating.
const MAX_METRICS := [
	"endless_wave", "sword_plus", "armor_tier", "areas_unlocked",
	"level", "gems_held", "daily_streak",
]

## The 20 achievements: {id, title, desc, goal, metric}. One per metric.
const DEFS := [
	{"id": "first_victory", "title": "First Victory", "desc": "Win your first battle.", "goal": 1, "metric": "victories"},
	{"id": "boss_breaker", "title": "Boss Breaker", "desc": "Defeat your first boss.", "goal": 1, "metric": "boss_victories"},
	{"id": "flawless", "title": "Flawless", "desc": "Defeat a boss without taking damage.", "goal": 1, "metric": "flawless_boss"},
	{"id": "endless_20", "title": "Endless Twenty", "desc": "Clear wave 20 in Endless mode.", "goal": 20, "metric": "endless_wave"},
	{"id": "daily_first", "title": "Daily Debut", "desc": "Complete your first Daily Challenge.", "goal": 1, "metric": "daily_completions"},
	{"id": "daily_streak_7", "title": "Seven-Day Streak", "desc": "Complete the Daily Challenge 7 days in a row.", "goal": 7, "metric": "daily_streak"},
	{"id": "forge_5", "title": "Forge Master", "desc": "Raise your sword to +5.", "goal": 5, "metric": "sword_plus"},
	{"id": "star_armor", "title": "Star Armor", "desc": "Reach armor tier 4.", "goal": 4, "metric": "armor_tier"},
	{"id": "quest_hero", "title": "Quest Hero", "desc": "Claim 10 quest rewards.", "goal": 10, "metric": "quests_claimed"},
	{"id": "crit_machine", "title": "Crit Machine", "desc": "Land 50 critical hits.", "goal": 50, "metric": "crits"},
	{"id": "potion_pal", "title": "Potion Pal", "desc": "Use 20 potions.", "goal": 20, "metric": "potions_used"},
	{"id": "gold_rush", "title": "Gold Rush", "desc": "Earn 1,000 gold from victories.", "goal": 1000, "metric": "gold_earned"},
	{"id": "chapter2", "title": "Chapter Two", "desc": "Clear Chapter 2.", "goal": 1, "metric": "chapter2_clear"},
	{"id": "fox_friend", "title": "Fox Friend", "desc": "Befriend the Ember Fox companion.", "goal": 1, "metric": "companion_unlocked"},
	{"id": "explorer", "title": "Explorer", "desc": "Unlock 8 areas.", "goal": 8, "metric": "areas_unlocked"},
	{"id": "level_15", "title": "Level Fifteen", "desc": "Reach hero level 15.", "goal": 15, "metric": "level"},
	{"id": "gem_hoard", "title": "Gem Hoard", "desc": "Hold 30 gems at once.", "goal": 30, "metric": "gems_held"},
	{"id": "back_on_your_feet", "title": "Back on Your Feet", "desc": "Revive 3 times and keep fighting.", "goal": 3, "metric": "revives"},
	{"id": "perfect_day", "title": "Perfect Day", "desc": "Complete a Daily Challenge without a defeat.", "goal": 1, "metric": "daily_perfect"},
	{"id": "rush_champion", "title": "Rush Champion", "desc": "Clear Boss Rush.", "goal": 1, "metric": "boss_rush_clear"},
]


# ---------------------------------------------------------------------------
# Definitions
# ---------------------------------------------------------------------------

## The DEFS entry for an achievement id (a copy), or {} when unknown.
static func def_by_id(ach_id: String) -> Dictionary:
	for def in DEFS:
		if String(def["id"]) == ach_id:
			return (def as Dictionary).duplicate()
	return {}


## Toast text for an unlock: "★ Achievement: <Title>" ("" for unknown ids).
static func toast_text(ach_id: String) -> String:
	var def := def_by_id(ach_id)
	if def.is_empty():
		return ""
	return "★ Achievement: %s" % String(def["title"])


# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

static func default_state() -> Dictionary:
	return {"unlocked": {}, "counters": {}, "daily_dates": [], "best_daily_streak": 0}


## Clean any loaded achievements value into the canonical shape (see the
## header for the repair rules). Counters stay sparse: only metrics that
## have been reported (or derived above zero) appear as keys.
static func normalize_state(raw: Variant) -> Dictionary:
	var out := default_state()
	if not (raw is Dictionary):
		return out
	var data: Dictionary = raw
	var raw_counters: Variant = data.get("counters", {})
	if raw_counters is Dictionary:
		for metric in METRICS:
			if (raw_counters as Dictionary).has(metric):
				out["counters"][metric] = maxi(int(raw_counters[metric]), 0)
	var raw_dates: Variant = data.get("daily_dates", [])
	if raw_dates is Array:
		var dates: Array = []
		for entry in raw_dates:
			if entry is String:
				var date := String(entry).strip_edges()
				if _parse_date(date)["ok"] and not dates.has(date):
					dates.append(date)
		dates.sort()
		out["daily_dates"] = dates
	out["best_daily_streak"] = maxi(int(data.get("best_daily_streak", 0)), 0)
	_refresh_derived(out)
	var raw_unlocked: Variant = data.get("unlocked", {})
	if raw_unlocked is Dictionary:
		for def in DEFS:
			var ach_id := String(def["id"])
			if bool((raw_unlocked as Dictionary).get(ach_id, false)):
				out["unlocked"][ach_id] = true
	# Reconcile: a counter at goal means the achievement is earned.
	for def in DEFS:
		if _counter(out, String(def["metric"])) >= int(def["goal"]):
			out["unlocked"][String(def["id"])] = true
	return out


static func _counter(state: Dictionary, metric: String) -> int:
	var counters: Dictionary = state.get("counters", {})
	return maxi(int(counters.get(metric, 0)), 0)


## Recompute the derived daily counters from daily_dates: best_daily_streak
## keeps the longest consecutive run ever (never below a stored value),
## daily_streak mirrors it, and daily_completions counts unique dates.
static func _refresh_derived(state: Dictionary) -> void:
	var streaks := _streaks(state["daily_dates"])
	var best := maxi(int(state["best_daily_streak"]), int(streaks["best"]))
	best = maxi(best, _counter(state, "daily_streak"))
	state["best_daily_streak"] = best
	if best > 0:
		state["counters"]["daily_streak"] = best
	var completions := maxi(_counter(state, "daily_completions"), (state["daily_dates"] as Array).size())
	if completions > 0:
		state["counters"]["daily_completions"] = completions


# ---------------------------------------------------------------------------
# Recording events
# ---------------------------------------------------------------------------

## Fold one gameplay event into the state. Returns
## {"state": new_state, "newly_unlocked": [ach ids in DEFS order]}.
## The input state is not mutated; unknown event types change nothing.
static func record(state: Dictionary, event: Dictionary) -> Dictionary:
	var out := normalize_state(state)
	var before_unlocked: Dictionary = (out["unlocked"] as Dictionary).duplicate()
	_apply_event(out, event)
	_refresh_derived(out)
	var newly: Array = []
	for def in DEFS:
		var ach_id := String(def["id"])
		if not before_unlocked.has(ach_id) and _counter(out, String(def["metric"])) >= int(def["goal"]):
			out["unlocked"][ach_id] = true
			newly.append(ach_id)
	return {"state": out, "newly_unlocked": newly}


static func _apply_event(state: Dictionary, event: Dictionary) -> void:
	var counters: Dictionary = state["counters"]
	match String(event.get("type", "")):
		"victory":
			_bump(counters, "victories", 1)
			if bool(event.get("is_boss", false)):
				_bump(counters, "boss_victories", 1)
				if bool(event.get("flawless", false)):
					_bump(counters, "flawless_boss", 1)
			_bump(counters, "gold_earned", maxi(int(event.get("gold", 0)), 0))
		"endless_wave":
			_raise(counters, "endless_wave", int(event.get("wave", 0)))
		"daily_complete":
			var date_raw: Variant = event.get("date", "")
			var date := String(date_raw).strip_edges() if date_raw is String else ""
			if _parse_date(date)["ok"]:
				var dates: Array = state["daily_dates"]
				if not dates.has(date):
					dates.append(date)
					dates.sort()
				if bool(event.get("perfect", false)):
					_bump(counters, "daily_perfect", 1)
		"forge":
			_raise(counters, "sword_plus", int(event.get("sword_plus", 0)))
		"armor":
			_raise(counters, "armor_tier", int(event.get("tier", 0)))
		"quest_claim":
			_bump(counters, "quests_claimed", _event_count(event))
		"crit":
			_bump(counters, "crits", _event_count(event))
		"potion":
			_bump(counters, "potions_used", _event_count(event))
		"chapter2_clear":
			_raise(counters, "chapter2_clear", 1)
		"companion_unlock":
			_raise(counters, "companion_unlocked", 1)
		"areas":
			_raise(counters, "areas_unlocked", int(event.get("count", 0)))
		"level":
			_raise(counters, "level", int(event.get("level", 0)))
		"gems_held":
			_raise(counters, "gems_held", int(event.get("gems", event.get("count", 0))))
		"revive":
			_bump(counters, "revives", _event_count(event))
		"boss_rush_clear":
			_bump(counters, "boss_rush_clear", _event_count(event))


## Optional batch size for counted events (default 1, never negative).
static func _event_count(event: Dictionary) -> int:
	return maxi(int(event.get("count", 1)), 0)


static func _bump(counters: Dictionary, metric: String, delta: int) -> void:
	counters[metric] = maxi(int(counters.get(metric, 0)), 0) + maxi(delta, 0)


static func _raise(counters: Dictionary, metric: String, value: int) -> void:
	counters[metric] = maxi(maxi(int(counters.get(metric, 0)), 0), maxi(value, 0))


# ---------------------------------------------------------------------------
# Queries / panel data
# ---------------------------------------------------------------------------

## Progress toward one achievement: {current, goal, done, fraction}.
## current is clamped to goal; fraction is clamped to 0..1.
static func progress(state: Dictionary, ach_id: String) -> Dictionary:
	var def := def_by_id(ach_id)
	if def.is_empty():
		return {"current": 0, "goal": 0, "done": false, "fraction": 0.0}
	var clean := normalize_state(state)
	var goal := int(def["goal"])
	var raw := _counter(clean, String(def["metric"]))
	return {
		"current": mini(raw, goal),
		"goal": goal,
		"done": bool((clean["unlocked"] as Dictionary).get(ach_id, false)) or raw >= goal,
		"fraction": clampf(float(raw) / float(goal), 0.0, 1.0),
	}


static func unlocked_count(state: Dictionary) -> int:
	return (normalize_state(state)["unlocked"] as Dictionary).size()


## The live daily streak: consecutive calendar days ending at the latest
## recorded date (0 when no daily has been completed).
static func current_streak(state: Dictionary) -> int:
	return int(_streaks(normalize_state(state)["daily_dates"])["current"])


## Panel rows: {id, title, desc, current, goal, done} for all 20
## achievements, unlocked first, then by progress fraction descending,
## DEFS order breaking ties.
static func lines(state: Dictionary) -> Array:
	var clean := normalize_state(state)
	var entries: Array = []
	for i in DEFS.size():
		var def: Dictionary = DEFS[i]
		var goal := int(def["goal"])
		var raw := _counter(clean, String(def["metric"]))
		entries.append({
			"id": String(def["id"]),
			"title": String(def["title"]),
			"desc": String(def["desc"]),
			"current": mini(raw, goal),
			"goal": goal,
			"done": bool((clean["unlocked"] as Dictionary).get(String(def["id"]), false)) or raw >= goal,
			"_fraction": clampf(float(raw) / float(goal), 0.0, 1.0),
			"_idx": i,
		})
	# Insertion sort (20 rows): unlocked first, fraction desc, DEFS order.
	for i in range(1, entries.size()):
		var j := i
		while j > 0 and _comes_before(entries[j], entries[j - 1]):
			var tmp: Variant = entries[j]
			entries[j] = entries[j - 1]
			entries[j - 1] = tmp
			j -= 1
	var out: Array = []
	for entry in entries:
		out.append({
			"id": entry["id"], "title": entry["title"], "desc": entry["desc"],
			"current": entry["current"], "goal": entry["goal"], "done": entry["done"],
		})
	return out


static func _comes_before(a: Dictionary, b: Dictionary) -> bool:
	if bool(a["done"]) != bool(b["done"]):
		return bool(a["done"])
	var fa := float(a["_fraction"])
	var fb := float(b["_fraction"])
	if absf(fa - fb) > 0.000001:
		return fa > fb
	return int(a["_idx"]) < int(b["_idx"])


# ---------------------------------------------------------------------------
# Calendar helpers (streak math across month/year/leap boundaries)
# ---------------------------------------------------------------------------

## Parse a padded "YYYY-MM-DD" string. Returns {"ok": bool, "days": int}
## where days is a civil day number (days_from_civil) for streak math.
static func _parse_date(date_string: String) -> Dictionary:
	var parts := date_string.strip_edges().split("-")
	if parts.size() != 3 or parts[0].length() != 4 or parts[1].length() != 2 or parts[2].length() != 2:
		return {"ok": false, "days": 0}
	for part in parts:
		if not part.is_valid_int():
			return {"ok": false, "days": 0}
	var year := int(parts[0])
	var month := int(parts[1])
	var day := int(parts[2])
	if year < 1 or month < 1 or month > 12 or day < 1 or day > _days_in_month(year, month):
		return {"ok": false, "days": 0}
	return {"ok": true, "days": _days_from_civil(year, month, day)}


static func _days_in_month(year: int, month: int) -> int:
	match month:
		2:
			return 29 if _is_leap_year(year) else 28
		4, 6, 9, 11:
			return 30
	return 31


static func _is_leap_year(year: int) -> bool:
	return (year % 4 == 0 and year % 100 != 0) or year % 400 == 0


## Days since civil 1970-01-01-style epoch (Howard Hinnant's algorithm);
## only differences matter here, so any consistent epoch works. All
## intermediate values are non-negative for year >= 1, so GDScript's
## truncating int division matches the algorithm's floor division.
static func _days_from_civil(year: int, month: int, day: int) -> int:
	var y := year - (1 if month <= 2 else 0)
	var era := y / 400
	var yoe := y - era * 400
	var mp := month - 3 if month > 2 else month + 9
	var doy := (153 * mp + 2) / 5 + day - 1
	var doe := yoe * 365 + yoe / 4 - yoe / 100 + doy
	return era * 146097 + doe


## {current, best} consecutive-day runs over a date list. current is the
## run ending at the latest date; best is the longest run anywhere.
static func _streaks(dates: Array) -> Dictionary:
	var days: Array = []
	for entry in dates:
		if entry is String:
			var parsed := _parse_date(String(entry))
			if parsed["ok"] and not days.has(int(parsed["days"])):
				days.append(int(parsed["days"]))
	if days.is_empty():
		return {"current": 0, "best": 0}
	days.sort()
	var best := 1
	var run := 1
	for i in range(1, days.size()):
		run = run + 1 if int(days[i]) == int(days[i - 1]) + 1 else 1
		best = maxi(best, run)
	var current := 1
	var i := days.size() - 1
	while i > 0 and int(days[i - 1]) == int(days[i]) - 1:
		current += 1
		i -= 1
	return {"current": current, "best": best}
