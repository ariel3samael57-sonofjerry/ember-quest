extends RefCounted
class_name ModesV5

## Ember Quest v5 — GAME MODES (pure logic, no scenes/UI).
## Endless waves, Daily Challenge, Boss Rush, and local bests.
##
## ---------------------------------------------------------------------------
## COORDINATOR API (wire against this; internals below may change)
## ---------------------------------------------------------------------------
## Mode select (title screen):
##   ModesV5.MODES -> [{id, name, desc}] for the three mode buttons.
##   ModesV5.mode_unlocked(mode_id, prog_state_dict) -> bool
##       endless/daily: always open. boss_rush: needs >= 1 area boss
##       cleared (prog_state["bosses_cleared"] has any true).
##   ModesV5.mode_lock_hint(mode_id, prog_state) -> String ("" if open)
##
## Endless:
##   var run := ModesV5.endless_run_new(run_seed)   # {mode, wave: 1, ...}
##   var foe := ModesV5.endless_build_enemy(run["wave"], run["seed"])
##       -> full GameLogic enemy Dictionary, scaled, ready to stage:
##          logic.enemy = foe; logic._reset_battle_fields()
##          (or logic.start_battle(foe["id"], foe["area_id"]) then replace
##          logic.enemy with foe BEFORE the intro reads stats — build is
##          the source of truth for scaled stats.)
##   On victory:  run = ModesV5.endless_advance(run, true)
##       -> {finished: false, wave: n+1, score, heal_fraction,
##           potion_refill, ...}; then
##          ModesV5.apply_between_waves(logic.hero, completed_wave)
##          heals 25% of max HP and refills +1 potion every 5th wave.
##   On defeat:   run = ModesV5.endless_advance(run, false)  # finished
##          bests = ModesV5.update_bests(bests,
##              {"mode": "endless", "wave": run["waves_survived"],
##               "score": run["score"]})
##   Spec-only access (UI preview / tests):
##   ModesV5.endless_enemy_for_wave(wave, rng_seed) ->
##       {enemy_id, level, hp_mult, atk_mult, reward_mult, kind, ...}
##
## Daily Challenge:
##   var daily := ModesV5.daily_sequence(today)  # today = "YYYY-MM-DD"
##       -> {date, seed, modifier, modifier_id, enemies: [5 specs]}
##       Deterministic: same date -> identical result on any run/device.
##   var foe := ModesV5.daily_build_enemy(today, index)  # 0..4
##   Modifier application points (see MODIFIER HOOKS below).
##   On run end: bests = update_bests(bests, {"mode": "daily",
##       "date": today, "completed": cleared_all_5,
##       "enemies_defeated": n, "modifier": daily["modifier"]})
##   ModesV5.daily_completed(bests, today) -> bool  # "done today" badge
##
## Boss Rush:
##   var rush := ModesV5.boss_rush_run_new(logic.hero["level"], now_ms)
##   var foe := ModesV5.boss_rush_build_enemy(rush["index"], hero_level)
##   Between bosses: ModesV5.apply_boss_rush_heal(logic.hero)  # +50%
##   rush = ModesV5.boss_rush_advance(rush, victory, now_ms)
##   Timer display: ModesV5.format_time(ModesV5.timer_elapsed_ms(
##       rush["timer"], Time.get_ticks_msec()))  # "mm:ss.t"
##   On clear: bests = update_bests(bests, {"mode": "boss_rush",
##       "completed": true, "time_ms": rush["final_time_ms"]})
##
## Bests / leaderboard / save:
##   ModesV5.bests_default() / normalize_bests(raw) / update_bests(...)
##   ModesV5.bests_lines(bests) -> Array[String] for the leaderboard screen
##   Save: store under top-level key ModesV5.SAVE_KEY ("modes_bests") in
##   the v5 save file next to "progression"; load with
##   ModesV5.extract_bests(save_data) (v4 saves without the key load as
##   defaults — no migration step needed).
##
## ---------------------------------------------------------------------------
## MODIFIER HOOKS (Daily) — where each modifier bites in GameLogic
## ---------------------------------------------------------------------------
##   "No potions"            -> modifier_allows_potion(): disable the
##       Potion button AND reject Action.POTION in _player_phase.
##   "Crits deal 3x"         -> modifier_crit_multiplier() replaces
##       GameLogic.CRIT_MULTIPLIER (1.5) in _strike; equivalently multiply
##       crit damage by modifier_damage_mult(mod, true) == 2.0 after the
##       normal crit calc.
##   "Enemy ATK +20%"        -> modifier_enemy_atk_mult(): scale
##       enemy["attack"]/["base_attack"] at daily_build_enemy time (done
##       for you there) or at battle start.
##   "Hero heals on crit"    -> after a player_strike event with
##       critical == true: hero hp += modifier_crit_heal(mod, damage),
##       capped at max_hp.
##   "Double gold"           -> modifier_gold_mult(): multiply the gold
##       gain in _process_victory (daily_build_enemy pre-scales
##       gold_reward, so staging built foes covers it).
##   "No Defend"             -> modifier_allows_defend(): disable the
##       Defend button AND reject Action.DEFEND in _player_phase.
##   "Quick Strike cooldown 0" -> modifier_quick_strike_cooldown(mod):
##       use as the cooldown value where GameLogic sets
##       _next_quick_cd = QUICK_STRIKE_COOLDOWN, and treat quick strike
##       as always available (can_use check passes at any quick_cd).
##   modifier_allows_action(mod, "potion"|"defend"|...) is the one-call
##   gate for button enablement + action rejection.

const GL := preload("game_logic.gd")

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------
const SAVE_KEY := "modes_bests" # top-level key in the v5 save file
const BESTS_VERSION := 5

const MODES := [
	{"id": "endless", "name": "Endless", "desc": "Survive escalating waves. How far can you go?"},
	{"id": "daily", "name": "Daily Challenge", "desc": "Five foes, one twist. A new trial every day."},
	{"id": "boss_rush", "name": "Boss Rush", "desc": "All three bosses, back to back, against the clock."},
]

# Endless scaling: +8%/wave compounding on HP and ATK, capped so very deep
# runs stay bounded (level growth in GameLogic.make_enemy keeps scaling
# linearly past the cap). Rewards grow slower (+5%/wave) and cap lower.
const ENDLESS_GROWTH := 1.08
const ENDLESS_HP_MULT_CAP := 8.0
const ENDLESS_ATK_MULT_CAP := 5.0
const ENDLESS_REWARD_GROWTH := 1.05
const ENDLESS_REWARD_MULT_CAP := 4.0
const ENDLESS_HEAL_FRACTION := 0.25 # heal between waves
const ENDLESS_POTION_REFILL_EVERY := 5 # +1 potion after every 5th wave
const ENDLESS_POTION_REFILL_AMOUNT := 1
const ENDLESS_POTION_CAP := 9 # refill never pushes potions past this
const MINI_BOSS_EVERY := 5 # every 5th wave is a mini-boss...
const BOSS_EVERY := 10 # ...every 10th a full boss (supersedes mini)
const MINI_BOSS_HP_FACTOR := 0.65 # mini-boss: boss base stats x this (HP)
const MINI_BOSS_ATK_FACTOR := 0.85 # mini-boss ATK factor
const MINI_BOSS_SCALE := 0.7 # visual scale vs the full boss model
const ENDLESS_POINTS_PER_WAVE := 100 # display points (score itself = waves)
const ENDLESS_POINTS_PER_BOSS := 250
const ENDLESS_POINTS_PER_MINI_BOSS := 100

# Boss kinds in rush order; matches GameLogic.boss_kind_id(0,1,2) and
# GameLogic.boss_enemy's count % 3 rotation (0 guardian, 1 frost, 2 storm).
const BOSS_ORDER := ["boss_guardian", "boss_frost", "boss_storm"]
const BOSS_RUSH_AREAS := {"boss_guardian": "citadel", "boss_frost": "frost", "boss_storm": "ridge"}
const BOSS_RUSH_HP_MULTS := [1.0, 1.15, 1.3]
const BOSS_RUSH_ATK_MULTS := [1.0, 1.1, 1.2]
const BOSS_RUSH_LEVEL_BONUS := [0, 2, 4] # added to hero level per boss
const BOSS_RUSH_REWARD_MULTS := [1.0, 1.25, 1.5]
const BOSS_RUSH_HEAL_FRACTION := 0.5 # partial heal between bosses

const DAILY_ENEMY_COUNT := 5
const DAILY_BASE_LEVEL := 2 # daily foes run levels 2,3,4,5,6
const DAILY_CRIT_MULTIPLIER := 3.0 # "Crits deal 3x"
const DAILY_ENEMY_ATK_MULT := 1.2 # "Enemy ATK +20%"
const DAILY_GOLD_MULT := 2.0 # "Double gold"
const DAILY_CRIT_HEAL_FRACTION := 0.25 # "Hero heals on crit": 25% of damage

const MODIFIERS := [
	{"id": "no_potions", "name": "No potions", "desc": "Potions are sealed for this trial."},
	{"id": "crits_3x", "name": "Crits deal 3x", "desc": "Critical hits deal triple damage."},
	{"id": "enemy_atk_up", "name": "Enemy ATK +20%", "desc": "Every foe hits 20% harder."},
	{"id": "heal_on_crit", "name": "Hero heals on crit", "desc": "Critical hits restore HP."},
	{"id": "double_gold", "name": "Double gold", "desc": "Victories pay double gold."},
	{"id": "no_defend", "name": "No Defend", "desc": "Defend is disabled. No turtling."},
	{"id": "quick_cd_0", "name": "Quick Strike cooldown 0", "desc": "Quick Strike is always ready."},
]

# ---------------------------------------------------------------------------
# Shared helpers
# ---------------------------------------------------------------------------

## Every non-boss family id in GameLogic (all areas' rosters combined).
static func full_roster() -> Array:
	var out: Array = []
	for family in GL.ENEMY_FAMILIES:
		out.append(String(family["id"]))
	return out


## Seeded RNG. All mode randomness flows through here — never the global
## RNG — so results are reproducible from their seed alone.
static func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


## Fisher-Yates shuffle driven by `rng` (Array.shuffle() uses the global
## RNG and would break daily determinism).
static func _shuffled(items: Array, rng: RandomNumberGenerator) -> Array:
	var out := items.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


## Apply stat multipliers to a built enemy Dictionary (returns a scaled
## copy; the input is not mutated). HP/ATK/rewards round to nearest int,
## floored at 1. Boss "base_attack" scales with attack so enrage math
## (GameLogic.boss_enrage_attack) stays consistent.
static func apply_enemy_scaling(enemy: Dictionary, hp_mult: float, atk_mult: float, reward_mult: float) -> Dictionary:
	var out := enemy.duplicate(true)
	var hp := maxi(int(round(float(int(out.get("max_hp", 1))) * hp_mult)), 1)
	out["hp"] = hp
	out["max_hp"] = hp
	out["attack"] = maxi(int(round(float(int(out.get("attack", 1))) * atk_mult)), 1)
	if out.has("base_attack"):
		out["base_attack"] = maxi(int(round(float(int(out["base_attack"])) * atk_mult)), 1)
	out["gold_reward"] = maxi(int(round(float(int(out.get("gold_reward", 0))) * reward_mult)), 0)
	out["xp_reward"] = maxi(int(round(float(int(out.get("xp_reward", 0))) * reward_mult)), 0)
	return out


## Heal `fraction` of max HP (rounded, min 1 when hurt, capped at max).
## Mutates `hero` in place (Progression.use_elixir style) and reports.
static func apply_fractional_heal(hero: Dictionary, fraction: float) -> Dictionary:
	if hero.is_empty():
		return {"ok": false, "healed": 0, "hp": 0, "max_hp": 0}
	var max_hp := maxi(int(hero.get("max_hp", 0)), 0)
	var hp := clampi(int(hero.get("hp", 0)), 0, max_hp)
	if hp <= 0:
		return {"ok": false, "healed": 0, "hp": hp, "max_hp": max_hp} # the fallen don't heal
	var amount := maxi(int(round(float(max_hp) * clampf(fraction, 0.0, 1.0))), 1) if hp < max_hp else 0
	var healed := mini(amount, max_hp - hp)
	hero["hp"] = hp + healed
	return {"ok": true, "healed": healed, "hp": int(hero["hp"]), "max_hp": max_hp}


# ---------------------------------------------------------------------------
# Mode select
# ---------------------------------------------------------------------------

static func mode_def(mode_id: String) -> Dictionary:
	for mode in MODES:
		if mode["id"] == mode_id:
			return (mode as Dictionary).duplicate()
	return {}


## Boss Rush needs at least one area boss cleared; Endless and Daily are
## open from the start. `prog_state` is Progression.state_dict() shape.
static func mode_unlocked(mode_id: String, prog_state: Dictionary) -> bool:
	match mode_id:
		"endless", "daily":
			return true
		"boss_rush":
			var cleared: Variant = prog_state.get("bosses_cleared", {})
			if cleared is Dictionary:
				for area_id in cleared:
					if bool(cleared[area_id]):
						return true
			return false
	return false


static func mode_lock_hint(mode_id: String, prog_state: Dictionary) -> String:
	if mode_unlocked(mode_id, prog_state):
		return ""
	if mode_id == "boss_rush":
		return "Defeat any area boss to unlock Boss Rush."
	return "Locked."


# ---------------------------------------------------------------------------
# ENDLESS
# ---------------------------------------------------------------------------

## Enemy level for a wave: 1 + wave/2 (integer division; wave 1 -> 1,
## wave 2 -> 2, wave 3 -> 2, wave 4 -> 3, ...).
static func endless_level_for_wave(wave: int) -> int:
	return 1 + maxi(wave, 1) / 2


## Wave scaling multipliers: +8%/wave compounding from wave 1 (= 1.0),
## capped. Monotonic non-decreasing in wave.
static func endless_hp_mult(wave: int) -> float:
	return minf(pow(ENDLESS_GROWTH, float(maxi(wave, 1) - 1)), ENDLESS_HP_MULT_CAP)


static func endless_atk_mult(wave: int) -> float:
	return minf(pow(ENDLESS_GROWTH, float(maxi(wave, 1) - 1)), ENDLESS_ATK_MULT_CAP)


static func endless_reward_mult(wave: int) -> float:
	return minf(pow(ENDLESS_REWARD_GROWTH, float(maxi(wave, 1) - 1)), ENDLESS_REWARD_MULT_CAP)


## Wave kind: "boss" every 10th, "mini_boss" every 5th, else "normal".
static func endless_wave_kind(wave: int) -> String:
	var w := maxi(wave, 1)
	if w % BOSS_EVERY == 0:
		return "boss"
	if w % MINI_BOSS_EVERY == 0:
		return "mini_boss"
	return "normal"


## Boss kind for a boss/mini-boss wave (rotates guardian -> frost -> storm).
static func endless_boss_kind(wave: int) -> String:
	var w := maxi(wave, 1)
	var slot := (w / BOSS_EVERY - 1) if w % BOSS_EVERY == 0 else (w / MINI_BOSS_EVERY - 1)
	return String(BOSS_ORDER[posmod(slot, BOSS_ORDER.size())])


## The spec for one endless wave. Pure: same (wave, rng_seed) always
## yields the same spec. Normal waves draw from the full roster (all
## areas' families) plus a seeded stage area; boss waves name a boss
## kind. hp_mult/atk_mult are the pure wave scaling (monotonic); a
## mini-boss additionally carries stat_factor < 1 applied to the boss
## base stats at build time (boss base >> normal base, so a mini-boss
## still out-tanks the waves around it).
static func endless_enemy_for_wave(wave: int, rng_seed: int) -> Dictionary:
	var w := maxi(wave, 1)
	var kind := endless_wave_kind(w)
	var rng := _rng(rng_seed * 1000003 + w * 9176 + 17)
	var area_ids: Array = []
	for area in GL.AREAS:
		area_ids.append(String(area["id"]))
	var area_id := String(area_ids[rng.randi_range(0, area_ids.size() - 1)])
	var spec := {
		"wave": w,
		"kind": kind,
		"level": endless_level_for_wave(w),
		"hp_mult": endless_hp_mult(w),
		"atk_mult": endless_atk_mult(w),
		"reward_mult": endless_reward_mult(w),
		"area_id": area_id,
		"is_boss": kind == "boss",
		"is_mini_boss": kind == "mini_boss",
		"stat_factor": 1.0,
		"atk_factor": 1.0,
		"scale_mult": 1.0,
		"boss_kind": "",
		"enemy_id": "",
	}
	if kind == "normal":
		var roster := full_roster()
		spec["enemy_id"] = String(roster[rng.randi_range(0, roster.size() - 1)])
	else:
		var boss_kind := endless_boss_kind(w)
		spec["enemy_id"] = boss_kind
		spec["boss_kind"] = boss_kind
		# Stage the boss in its home area (frost boss on the frost stage...).
		spec["area_id"] = String(BOSS_RUSH_AREAS.get(boss_kind, area_id))
		if kind == "mini_boss":
			spec["stat_factor"] = MINI_BOSS_HP_FACTOR
			spec["atk_factor"] = MINI_BOSS_ATK_FACTOR
			spec["scale_mult"] = MINI_BOSS_SCALE
	return spec


## Full scaled enemy Dictionary for a wave, ready to stage in GameLogic.
## Normal: GameLogic.make_enemy at the wave level in the spec's area.
## Boss/mini-boss: GameLogic.boss_enemy (rotation count chosen so the
## kind matches the spec) with the wave level as its hero-level input.
## Mini-bosses keep is_boss = false (no nova/enrage) but carry the boss
## model id + scale_mult for the scene; full bosses keep is_boss = true.
static func endless_build_enemy(wave: int, rng_seed: int) -> Dictionary:
	var spec := endless_enemy_for_wave(wave, rng_seed)
	var enemy: Dictionary
	if spec["kind"] == "normal":
		enemy = GL.make_enemy(String(spec["enemy_id"]), int(spec["level"]), String(spec["area_id"]))
	else:
		# boss_enemy rotates kind by count % 3: guardian 0, frost 1, storm 2.
		var count := BOSS_ORDER.find(String(spec["boss_kind"]))
		enemy = GL.boss_enemy(count, int(spec["level"]), String(spec["area_id"]))
		if spec["kind"] == "mini_boss":
			enemy["is_boss"] = false
			enemy["name"] = String(enemy["name"]) + " (Lesser)"
	enemy = apply_enemy_scaling(enemy,
		float(spec["hp_mult"]) * float(spec["stat_factor"]),
		float(spec["atk_mult"]) * float(spec["atk_factor"]),
		float(spec["reward_mult"]))
	enemy["area_id"] = spec["area_id"]
	enemy["mode_wave"] = spec["wave"]
	enemy["mode_kind"] = spec["kind"]
	enemy["is_mini_boss"] = spec["is_mini_boss"]
	enemy["scale_mult"] = spec["scale_mult"]
	enemy["level"] = spec["level"]
	return enemy


## Score = waves survived. (Display points are a separate, richer tally.)
static func endless_score(waves_survived: int) -> int:
	return maxi(waves_survived, 0)


static func endless_points(waves_survived: int, mini_bosses_defeated: int = 0, bosses_defeated: int = 0) -> int:
	return maxi(waves_survived, 0) * ENDLESS_POINTS_PER_WAVE \
		+ maxi(mini_bosses_defeated, 0) * ENDLESS_POINTS_PER_MINI_BOSS \
		+ maxi(bosses_defeated, 0) * ENDLESS_POINTS_PER_BOSS


## Between-wave rewards for clearing `completed_wave`: heal fraction and
## whether a potion refill lands (every 5th wave).
static func endless_wave_reward(completed_wave: int) -> Dictionary:
	var w := maxi(completed_wave, 0)
	return {
		"heal_fraction": ENDLESS_HEAL_FRACTION,
		"potion_refill": w > 0 and w % ENDLESS_POTION_REFILL_EVERY == 0,
		"potions": ENDLESS_POTION_REFILL_AMOUNT if w > 0 and w % ENDLESS_POTION_REFILL_EVERY == 0 else 0,
	}


## Apply the between-wave recovery to `hero` (mutates in place): heal
## 25% of max HP; +1 potion after every 5th wave (capped). A fallen hero
## (hp <= 0) is not healed — the run is over.
static func apply_between_waves(hero: Dictionary, completed_wave: int) -> Dictionary:
	var reward := endless_wave_reward(completed_wave)
	var heal := apply_fractional_heal(hero, float(reward["heal_fraction"]))
	var potions_added := 0
	if heal["ok"] and bool(reward["potion_refill"]):
		var before := int(hero.get("potions", 0))
		hero["potions"] = mini(before + int(reward["potions"]), ENDLESS_POTION_CAP)
		potions_added = int(hero["potions"]) - before
	return {"ok": heal["ok"], "healed": heal["healed"], "hp": heal["hp"],
		"max_hp": heal["max_hp"], "potions_added": potions_added,
		"potions": int(hero.get("potions", 0))}


## Fresh endless run state. The coordinator owns the seed (e.g. a random
## int per run, or a fixed seed for a seeded challenge).
static func endless_run_new(rng_seed: int) -> Dictionary:
	return {"mode": "endless", "seed": rng_seed, "wave": 1,
		"waves_survived": 0, "mini_bosses_defeated": 0, "bosses_defeated": 0,
		"score": 0, "points": 0, "finished": false}


## Advance an endless run after a wave battle. Victory: waves_survived
## grows, wave increments, and the between-wave reward for the cleared
## wave is reported (coordinator applies it via apply_between_waves).
## Defeat: the run finishes with score = waves survived.
static func endless_advance(run: Dictionary, victory: bool) -> Dictionary:
	var out := run.duplicate(true)
	if bool(out.get("finished", false)):
		return out
	var wave := maxi(int(out.get("wave", 1)), 1)
	if victory:
		var kind := endless_wave_kind(wave)
		if kind == "mini_boss":
			out["mini_bosses_defeated"] = int(out.get("mini_bosses_defeated", 0)) + 1
		elif kind == "boss":
			out["bosses_defeated"] = int(out.get("bosses_defeated", 0)) + 1
		out["waves_survived"] = int(out.get("waves_survived", 0)) + 1
		out["wave"] = wave + 1
		out["last_cleared_wave"] = wave
		var reward := endless_wave_reward(wave)
		out["heal_fraction"] = reward["heal_fraction"]
		out["potion_refill"] = reward["potion_refill"]
	else:
		out["finished"] = true
		out["heal_fraction"] = 0.0
		out["potion_refill"] = false
	out["score"] = endless_score(int(out.get("waves_survived", 0)))
	out["points"] = endless_points(int(out.get("waves_survived", 0)),
		int(out.get("mini_bosses_defeated", 0)), int(out.get("bosses_defeated", 0)))
	return out


# ---------------------------------------------------------------------------
# DAILY CHALLENGE
# ---------------------------------------------------------------------------

## Deterministic seed for a "YYYY-MM-DD" date string: FNV-1a 32-bit over
## the UTF-8 bytes (stable across runs, devices, and engine versions —
## unlike String.hash(), whose algorithm is an engine implementation
## detail). Malformed dates still hash deterministically; validity is
## checked separately by daily_date_valid().
static func daily_seed(date_string: String) -> int:
	var hash_value := 2166136261 # FNV offset basis
	for byte in date_string.strip_edges().to_utf8_buffer():
		hash_value = (hash_value ^ int(byte)) * 16777619 # FNV prime
		hash_value &= 0xFFFFFFFF
	return int(hash_value & 0x7FFFFFFF) # keep it a positive 31-bit seed


## Loose "YYYY-MM-DD" shape check (digits + dashes, sane month/day).
static func daily_date_valid(date_string: String) -> bool:
	var parts := date_string.strip_edges().split("-")
	if parts.size() != 3:
		return false
	if parts[0].length() != 4 or parts[1].length() != 2 or parts[2].length() != 2:
		return false
	for part in parts:
		for ch in part:
			if not ch.is_valid_int():
				return false
	var month := int(parts[1])
	var day := int(parts[2])
	return month >= 1 and month <= 12 and day >= 1 and day <= 31


## Today's date string (local time) in "YYYY-MM-DD" form.
static func daily_today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]


## The daily trial for a date: 5 distinct foes (levels 2..6, seeded
## areas) + 1 modifier. Draw order is fixed — modifier first, then the
## roster shuffle, then per-foe areas — so the sequence is stable.
static func daily_sequence(date_string: String) -> Dictionary:
	var date := date_string.strip_edges()
	var seed_value := daily_seed(date)
	var rng := _rng(seed_value)
	var modifier: Dictionary = MODIFIERS[rng.randi_range(0, MODIFIERS.size() - 1)]
	var roster := _shuffled(full_roster(), rng)
	var area_ids: Array = []
	for area in GL.AREAS:
		area_ids.append(String(area["id"]))
	var enemies: Array = []
	for i in DAILY_ENEMY_COUNT:
		enemies.append({
			"index": i,
			"enemy_id": String(roster[i]),
			"level": DAILY_BASE_LEVEL + i,
			"area_id": String(area_ids[rng.randi_range(0, area_ids.size() - 1)]),
			"hp_mult": 1.0,
			"atk_mult": 1.0,
			"reward_mult": 1.0,
		})
	return {"date": date, "seed": seed_value,
		"modifier": String(modifier["name"]), "modifier_id": String(modifier["id"]),
		"modifier_desc": String(modifier["desc"]), "enemies": enemies}


## Full scaled enemy Dictionary for daily foe `index` (0..4), with the
## day's stat modifiers pre-applied ("Enemy ATK +20%", "Double gold").
static func daily_build_enemy(date_string: String, index: int) -> Dictionary:
	var daily := daily_sequence(date_string)
	var enemies: Array = daily["enemies"]
	var i := clampi(index, 0, enemies.size() - 1)
	var spec: Dictionary = enemies[i]
	var enemy := GL.make_enemy(String(spec["enemy_id"]), int(spec["level"]), String(spec["area_id"]))
	var mod := String(daily["modifier"])
	enemy = apply_enemy_scaling(enemy, 1.0, modifier_enemy_atk_mult(mod), 1.0)
	enemy["gold_reward"] = int(round(float(int(enemy["gold_reward"])) * modifier_gold_mult(mod)))
	enemy["area_id"] = spec["area_id"]
	enemy["mode_kind"] = "daily"
	enemy["daily_index"] = i
	enemy["daily_modifier"] = mod
	enemy["level"] = spec["level"]
	return enemy


## Fresh daily run state for a date.
static func daily_run_new(date_string: String) -> Dictionary:
	var daily := daily_sequence(date_string)
	return {"mode": "daily", "date": daily["date"], "seed": daily["seed"],
		"modifier": daily["modifier"], "modifier_id": daily["modifier_id"],
		"index": 0, "enemies_defeated": 0, "completed": false, "finished": false,
		"total": DAILY_ENEMY_COUNT}


## Advance a daily run. Victory moves to the next foe (clearing the 5th
## completes the trial); defeat finishes the run incomplete.
static func daily_advance(run: Dictionary, victory: bool) -> Dictionary:
	var out := run.duplicate(true)
	if bool(out.get("finished", false)):
		return out
	if victory:
		out["enemies_defeated"] = mini(int(out.get("enemies_defeated", 0)) + 1, DAILY_ENEMY_COUNT)
		out["index"] = int(out["enemies_defeated"])
		if int(out["enemies_defeated"]) >= DAILY_ENEMY_COUNT:
			out["completed"] = true
			out["finished"] = true
	else:
		out["finished"] = true
	return out


# ---------------------------------------------------------------------------
# Daily modifiers (accept the display name or the id)
# ---------------------------------------------------------------------------

static func modifier_def(modifier: String) -> Dictionary:
	var key := modifier.strip_edges()
	for mod in MODIFIERS:
		if mod["name"] == key or mod["id"] == key:
			return (mod as Dictionary).duplicate()
	return {}


static func modifier_id(modifier: String) -> String:
	return String(modifier_def(modifier).get("id", ""))


static func modifier_description(modifier: String) -> String:
	return String(modifier_def(modifier).get("desc", ""))


## Crit multiplier to use in place of GameLogic.CRIT_MULTIPLIER (1.5):
## 3.0 under "Crits deal 3x", else the standard 1.5.
static func modifier_crit_multiplier(modifier: String) -> float:
	return DAILY_CRIT_MULTIPLIER if modifier_id(modifier) == "crits_3x" else GL.CRIT_MULTIPLIER


## Multiplier to apply ON TOP of GameLogic's normal damage calc: under
## "Crits deal 3x" a crit's already-1.5x damage scales by 2.0 (net 3x);
## everything else is 1.0.
static func modifier_damage_mult(modifier: String, is_crit: bool) -> float:
	if is_crit and modifier_id(modifier) == "crits_3x":
		return DAILY_CRIT_MULTIPLIER / GL.CRIT_MULTIPLIER
	return 1.0


static func modifier_enemy_atk_mult(modifier: String) -> float:
	return DAILY_ENEMY_ATK_MULT if modifier_id(modifier) == "enemy_atk_up" else 1.0


static func modifier_gold_mult(modifier: String) -> float:
	return DAILY_GOLD_MULT if modifier_id(modifier) == "double_gold" else 1.0


static func modifier_allows_potion(modifier: String) -> bool:
	return modifier_id(modifier) != "no_potions"


static func modifier_allows_defend(modifier: String) -> bool:
	return modifier_id(modifier) != "no_defend"


## One-call action gate. `action_key` uses GameLogic's scene keys:
## "attack" | "quick" | "fireburst" | "evade" | "defend" | "potion".
static func modifier_allows_action(modifier: String, action_key: String) -> bool:
	match action_key.strip_edges().to_lower():
		"potion":
			return modifier_allows_potion(modifier)
		"defend":
			return modifier_allows_defend(modifier)
	return true


## Quick Strike cooldown under the modifier: 0 for "Quick Strike
## cooldown 0", else GameLogic.QUICK_STRIKE_COOLDOWN (2).
static func modifier_quick_strike_cooldown(modifier: String) -> int:
	return 0 if modifier_id(modifier) == "quick_cd_0" else GL.QUICK_STRIKE_COOLDOWN


## HP restored by a crit dealing `damage` under "Hero heals on crit"
## (25% of damage, min 1); 0 under any other modifier. Coordinator caps
## at max_hp when applying.
static func modifier_crit_heal(modifier: String, damage: int) -> int:
	if modifier_id(modifier) != "heal_on_crit":
		return 0
	return maxi(int(round(float(maxi(damage, 0)) * DAILY_CRIT_HEAL_FRACTION)), 1)


# ---------------------------------------------------------------------------
# BOSS RUSH
# ---------------------------------------------------------------------------

## The rush lineup: guardian -> frost -> storm, each scaled a step harder
## (level bonus, HP/ATK/reward multipliers grow per boss).
static func boss_rush_sequence(hero_level: int = 1) -> Array:
	var out: Array = []
	for i in BOSS_ORDER.size():
		var kind := String(BOSS_ORDER[i])
		out.append({
			"index": i,
			"boss_kind": kind,
			"enemy_id": kind,
			"area_id": String(BOSS_RUSH_AREAS[kind]),
			"level": maxi(hero_level, 1) + int(BOSS_RUSH_LEVEL_BONUS[i]),
			"hp_mult": float(BOSS_RUSH_HP_MULTS[i]),
			"atk_mult": float(BOSS_RUSH_ATK_MULTS[i]),
			"reward_mult": float(BOSS_RUSH_REWARD_MULTS[i]),
			"is_boss": true,
		})
	return out


## Full scaled boss Dictionary for rush slot `index` (0..2).
static func boss_rush_build_enemy(index: int, hero_level: int = 1) -> Dictionary:
	var sequence := boss_rush_sequence(hero_level)
	var i := clampi(index, 0, sequence.size() - 1)
	var spec: Dictionary = sequence[i]
	# boss_enemy adds the area scale to its level input; pass the hero
	# level + this slot's bonus so the boss lands at spec["level"] + scale.
	var enemy := GL.boss_enemy(i, int(spec["level"]), String(spec["area_id"]))
	enemy = apply_enemy_scaling(enemy, float(spec["hp_mult"]), float(spec["atk_mult"]), float(spec["reward_mult"]))
	enemy["area_id"] = spec["area_id"]
	enemy["mode_kind"] = "boss_rush"
	enemy["rush_index"] = i
	enemy["level"] = spec["level"]
	return enemy


## Partial heal between rush bosses: +50% of max HP (mutates hero).
static func apply_boss_rush_heal(hero: Dictionary) -> Dictionary:
	return apply_fractional_heal(hero, BOSS_RUSH_HEAL_FRACTION)


# --- Timer (pure dict state; coordinator passes Time.get_ticks_msec()) ---

static func timer_new() -> Dictionary:
	return {"running": false, "started_ms": 0, "elapsed_ms": 0}


static func timer_start(now_ms: int) -> Dictionary:
	return {"running": true, "started_ms": now_ms, "elapsed_ms": 0}


static func timer_elapsed_ms(timer: Dictionary, now_ms: int) -> int:
	var elapsed := maxi(int(timer.get("elapsed_ms", 0)), 0)
	if bool(timer.get("running", false)):
		elapsed += maxi(now_ms - int(timer.get("started_ms", now_ms)), 0)
	return elapsed


static func timer_stop(timer: Dictionary, now_ms: int) -> Dictionary:
	return {"running": false, "started_ms": int(timer.get("started_ms", 0)),
		"elapsed_ms": timer_elapsed_ms(timer, now_ms)}


## "mm:ss.t" — minutes zero-padded to 2 (grows past 59), tenths digit.
static func format_time(ms: int) -> String:
	var total := maxi(ms, 0)
	var minutes := total / 60000
	var seconds := (total % 60000) / 1000
	var tenths := (total % 1000) / 100
	return "%02d:%02d.%d" % [minutes, seconds, tenths]


## Fresh boss-rush run state; the timer starts immediately.
static func boss_rush_run_new(hero_level: int, now_ms: int) -> Dictionary:
	return {"mode": "boss_rush", "hero_level": maxi(hero_level, 1),
		"index": 0, "bosses_defeated": 0, "total": BOSS_ORDER.size(),
		"timer": timer_start(now_ms), "completed": false, "finished": false,
		"final_time_ms": 0}


## Advance a rush run. Victory: next boss (clearing the 3rd stops the
## clock and completes the run); the coordinator applies
## apply_boss_rush_heal() between bosses when "heal_between" is true.
## Defeat: run finishes, clock stopped, not completed.
static func boss_rush_advance(run: Dictionary, victory: bool, now_ms: int) -> Dictionary:
	var out := run.duplicate(true)
	if bool(out.get("finished", false)):
		return out
	out["heal_between"] = false
	if victory:
		out["bosses_defeated"] = mini(int(out.get("bosses_defeated", 0)) + 1, BOSS_ORDER.size())
		out["index"] = int(out["bosses_defeated"])
		if int(out["bosses_defeated"]) >= BOSS_ORDER.size():
			out["completed"] = true
			out["finished"] = true
			out["timer"] = timer_stop(out["timer"], now_ms)
			out["final_time_ms"] = timer_elapsed_ms(out["timer"], now_ms)
		else:
			out["heal_between"] = true
			out["heal_fraction"] = BOSS_RUSH_HEAL_FRACTION
	else:
		out["finished"] = true
		out["timer"] = timer_stop(out["timer"], now_ms)
		out["final_time_ms"] = timer_elapsed_ms(out["timer"], now_ms)
	return out


# ---------------------------------------------------------------------------
# LOCAL BESTS (leaderboard state; persisted under SAVE_KEY)
# ---------------------------------------------------------------------------

## Fresh bests. boss_rush_best_time is milliseconds; 0 = not cleared yet.
## daily_best maps "YYYY-MM-DD" -> {completed, enemies_defeated, modifier}.
static func bests_default() -> Dictionary:
	return {
		"version": BESTS_VERSION,
		"endless_best_wave": 0,
		"endless_best_score": 0,
		"endless_runs": 0,
		"daily_best": {},
		"boss_rush_best_time": 0,
		"boss_rush_clears": 0,
	}


## Clean any raw bests value (save load / JSON floats) into the canonical
## shape. Unknown/missing fields fall back to defaults.
static func normalize_bests(raw: Variant) -> Dictionary:
	var out := bests_default()
	if not (raw is Dictionary):
		return out
	var data: Dictionary = raw
	out["endless_best_wave"] = maxi(int(data.get("endless_best_wave", 0)), 0)
	out["endless_best_score"] = maxi(int(data.get("endless_best_score", 0)), 0)
	out["endless_runs"] = maxi(int(data.get("endless_runs", 0)), 0)
	out["boss_rush_best_time"] = maxi(int(data.get("boss_rush_best_time", 0)), 0)
	out["boss_rush_clears"] = maxi(int(data.get("boss_rush_clears", 0)), 0)
	var daily: Dictionary = {}
	var raw_daily: Variant = data.get("daily_best", {})
	if raw_daily is Dictionary:
		for date in raw_daily:
			var entry: Variant = raw_daily[date]
			if entry is Dictionary and daily_date_valid(String(date)):
				daily[String(date)] = {
					"completed": bool(entry.get("completed", false)),
					"enemies_defeated": clampi(int(entry.get("enemies_defeated", 0)), 0, DAILY_ENEMY_COUNT),
					"modifier": String(entry.get("modifier", "")),
				}
	out["daily_best"] = daily
	return out


## Pull bests out of a whole save Dictionary ({} / v4 saves -> defaults).
static func extract_bests(save_data: Dictionary) -> Dictionary:
	return normalize_bests(save_data.get(SAVE_KEY, {}))


## Is `candidate` a better daily entry than `current` for the same date?
## More enemies defeated wins; completion breaks ties upward.
static func _daily_entry_better(candidate: Dictionary, current: Dictionary) -> bool:
	if current.is_empty():
		return true
	var cand_n := int(candidate.get("enemies_defeated", 0))
	var cur_n := int(current.get("enemies_defeated", 0))
	if cand_n != cur_n:
		return cand_n > cur_n
	return bool(candidate.get("completed", false)) and not bool(current.get("completed", false))


## Fold a finished run's result into bests. PURE: returns a new bests
## Dictionary; the input is not mutated. Bests only ever improve:
##   endless:   best wave/score are maxes (runs counter still ticks)
##   daily:     per-date entry keeps the better attempt
##   boss_rush: only completed runs count; lower time wins
## Result shapes:
##   {"mode": "endless", "wave": waves_survived, "score": score}
##   {"mode": "daily", "date": "YYYY-MM-DD", "completed": bool,
##    "enemies_defeated": n, "modifier": name}
##   {"mode": "boss_rush", "completed": bool, "time_ms": ms}
static func update_bests(bests: Dictionary, result: Dictionary) -> Dictionary:
	return update_bests_report(bests, result)["bests"]


## update_bests with a report: {bests, improved, message} for the
## results screen ("New best!" fanfare).
static func update_bests_report(bests: Dictionary, result: Dictionary) -> Dictionary:
	var out := normalize_bests(bests)
	var improved := false
	var message := ""
	match String(result.get("mode", "")):
		"endless":
			out["endless_runs"] = int(out["endless_runs"]) + 1
			var wave := maxi(int(result.get("wave", 0)), 0)
			var score := maxi(int(result.get("score", wave)), 0)
			if wave > int(out["endless_best_wave"]):
				out["endless_best_wave"] = wave
				improved = true
			if score > int(out["endless_best_score"]):
				out["endless_best_score"] = score
				improved = true
			message = "New endless best: wave %d!" % wave if improved else "Endless run ended at wave %d." % wave
		"daily":
			var date := String(result.get("date", "")).strip_edges()
			if daily_date_valid(date):
				var entry := {
					"completed": bool(result.get("completed", false)),
					"enemies_defeated": clampi(int(result.get("enemies_defeated", 0)), 0, DAILY_ENEMY_COUNT),
					"modifier": String(result.get("modifier", "")),
				}
				var daily: Dictionary = out["daily_best"]
				if _daily_entry_better(entry, daily.get(date, {})):
					daily[date] = entry
					out["daily_best"] = daily
					improved = true
				message = "Daily %s: %s (%d/%d)." % [date,
					"completed" if bool(entry["completed"]) else "attempted",
					int(entry["enemies_defeated"]), DAILY_ENEMY_COUNT]
		"boss_rush":
			if bool(result.get("completed", false)):
				out["boss_rush_clears"] = int(out["boss_rush_clears"]) + 1
				var time_ms := maxi(int(result.get("time_ms", 0)), 0)
				var best := int(out["boss_rush_best_time"])
				if time_ms > 0 and (best == 0 or time_ms < best):
					out["boss_rush_best_time"] = time_ms
					improved = true
				message = "Boss Rush cleared in %s!" % format_time(time_ms) if improved else "Boss Rush cleared in %s." % format_time(time_ms)
			else:
				message = "Boss Rush attempt ended early."
		_:
			message = "Unknown mode result ignored."
	return {"bests": out, "improved": improved, "message": message}


## Daily completion flag: has this date's trial been completed?
static func daily_completed(bests: Dictionary, date_string: String) -> bool:
	var daily: Dictionary = normalize_bests(bests)["daily_best"]
	var entry: Variant = daily.get(date_string.strip_edges(), {})
	return entry is Dictionary and bool(entry.get("completed", false))


static func daily_result_for(bests: Dictionary, date_string: String) -> Dictionary:
	var daily: Dictionary = normalize_bests(bests)["daily_best"]
	var entry: Variant = daily.get(date_string.strip_edges(), {})
	return (entry as Dictionary).duplicate() if entry is Dictionary else {}


static func daily_completed_count(bests: Dictionary) -> int:
	var daily: Dictionary = normalize_bests(bests)["daily_best"]
	var count := 0
	for date in daily:
		if bool(daily[date].get("completed", false)):
			count += 1
	return count


## Leaderboard display lines for the bests screen.
static func bests_lines(bests: Dictionary) -> Array:
	var b := normalize_bests(bests)
	var lines: Array = []
	if int(b["endless_best_wave"]) > 0:
		lines.append("Endless — Best Wave: %d (Score %d, %d runs)" % [
			int(b["endless_best_wave"]), int(b["endless_best_score"]), int(b["endless_runs"])])
	else:
		lines.append("Endless — No runs yet")
	var daily: Dictionary = b["daily_best"]
	var completed := daily_completed_count(b)
	if daily.is_empty():
		lines.append("Daily Challenge — No trials yet")
	else:
		var dates: Array = daily.keys()
		dates.sort()
		var last_date := String(dates[dates.size() - 1])
		var last: Dictionary = daily[last_date]
		lines.append("Daily Challenge — Completed: %d (Last: %s, %d/%d%s)" % [
			completed, last_date, int(last.get("enemies_defeated", 0)), DAILY_ENEMY_COUNT,
			", cleared" if bool(last.get("completed", false)) else ""])
	if int(b["boss_rush_best_time"]) > 0:
		lines.append("Boss Rush — Best Time: %s (%d clears)" % [
			format_time(int(b["boss_rush_best_time"])), int(b["boss_rush_clears"])])
	else:
		lines.append("Boss Rush — Not cleared yet")
	return lines
