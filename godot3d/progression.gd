extends RefCounted
class_name Progression

## Ember Quest v4 — PROGRESSION (pure logic, no scenes/UI).
## Worker B (v4): world-map unlocks, level-up stat allocation, shop, save v4.
##
## ---------------------------------------------------------------------------
## COORDINATOR API (wire against this; internals below may change)
## ---------------------------------------------------------------------------
## Construction:
##   var prog := Progression.new(logic.hero)   # hero Dictionary is held BY
##                                             # REFERENCE; shop/allocation
##                                             # mutate it in place.
##   prog.set_hero(logic.hero)                 # rebind after a load replaces
##                                             # logic.hero with a new dict.
##
## Area unlocks (v4 BOSS-GATE rule is primary):
##   prog.is_unlocked(area_id) -> bool
##   prog.unlock_next(area_id) -> String   # call on BOSS VICTORY in area_id.
##       Marks bosses_cleared[area_id] and unlocks ONLY the next area in
##       AREA_ORDER. Returns the newly unlocked id, or "" when nothing new
##       unlocked (already unlocked / final area / area itself locked).
##   prog.on_boss_victory(area_id) -> Dictionary  # {ok, unlocked, message}
##   prog.next_locked_area() -> String     # first locked id, "" if all open
##   prog.is_boss_cleared(area_id) -> bool
##   prog.unlock_hint(area_id) -> String   # "Defeat the Caves boss" style text
##   prog.state_dict() -> Dictionary       # {unlocked_areas, bosses_cleared,
##                                         #  unspent_points} (deep copy)
##   prog.apply_state(state: Dictionary)   # inverse of state_dict()
##   Legacy Kotlin victory thresholds are kept as FALLBACK INFO only
##   (victory_threshold(), derived_unlocks()); they no longer gate travel
##   in v4 — the boss gate does. GameLogic.travel() still uses victories;
##   the coordinator should gate map travel with prog.is_unlocked().
##
## Level-up allocation (1 stat point per level-up):
##   prog.grant_levelup_points(count := 1) # call once per level_up event
##   prog.unspent_points -> int            # pending points; survives save
##   prog.allocate(stat) -> Dictionary     # {ok, message, ...}
##       stat in {"attack", "defense", "max_hp"}:
##         attack +2 | defense +1 | max_hp +10 and heal 10 (capped)
##       Fails (no change) with no points or an unknown stat.
##   NOTE: hero["skill_points"] is the separate legacy Kotlin skill
##   currency (still granted by GameLogic level-ups). v4 stat allocation
##   spends unspent_points ONLY; do not spend skill_points here.
##
## Shop (all return {ok: bool, message: String, gold: int, ...}):
##   prog.buy_potion()   # 15 gold  -> hero["potions"] += 1
##   prog.buy_elixir()   # 60 gold  -> hero["elixirs"] += 1
##   prog.sell_gem()     # hero["gems"] -= 1   -> +25 gold
##   prog.sell_shard()   # hero["shards"] -= 1 -> +40 gold
##   prog.buy(item) / prog.sell(item)      # item in {"potion","elixir",
##                                         # "whetstone","focus_charm"} /
##                                         # {"gem","shard"} (UI dispatch)
##
## B2 deepened progression:
##   prog.on_boss_victory(area_id) -> {ok, unlocked, message, first_clear,
##       gems, charm, charm_name, restocked}  # first clear pays +15 gems
##       and the area's permanent charm (CHARM_DEFS); every boss clear
##       restocks the shop (+1 whetstone, Charm of Focus to full).
##   prog.can_grind(area_id) / prog.is_first_cleared(area_id)
##   prog.allocate("crit")                 # +2% crit/point, cap +20%
##   prog.effective_crit_chance(base=0.15) # base + charms + focus +
##       allocation, clamped [0, 0.50]; coordinator calls
##       logic.set_critical_chance(prog.effective_crit_chance()) on load
##       and after charm/crit changes.
##   prog.xp_progress(hero) -> {level, xp, xp_to_next, fraction,
##       xp_remaining}  # threshold = level * 40 (game_logic.gd:940)
##   prog.buy_whetstone()                  # 40g, stock 3: +3 ATK next battle
##   prog.apply_battle_buffs() -> int      # battle start: fold +ATK in
##   prog.clear_battle_buffs() -> {...}    # battle end: remove + spend 1
##   prog.buy_focus_charm()                # 120g, stock 1, max 3: +3% crit
##   prog.shop_state() / prog.stock(item) / prog.restock_shop()
##   Statics for UI: first_clear_reward(id), recommended_level(id),
##       default_boss_name(id), default_area_enemies(id), charm_def(id),
##       crit_bonus_from_state(state), xp_progress_for(hero).
##   prog.use_elixir()   # consume 1 elixir, heal ELIXIR_HEAL (80), capped;
##                       # rejected at full HP / zero elixirs. Battle use
##                       # is the coordinator's wiring; logic lives here.
##   Prices: POTION_PRICE, ELIXIR_PRICE, GEM_SELL_PRICE, SHARD_SELL_PRICE.
##
## Save schema v4 (same file as v3: user://emberquest_save.json):
##   Progression.serialize(hero, prog_state, inventory, bosses_defeated,
##       current_area, quests := [], story_chapter := 0,
##       selected_branch := "") -> Dictionary   # {"version": 4, ...}
##   Progression.deserialize(data) -> Dictionary  # normalized v4 state:
##       {version, hero, inventory, quests, current_area, bosses_defeated,
##        story_chapter, selected_branch,
##        progression: {unlocked_areas, bosses_cleared, unspent_points}}
##       Accepts v4 AND legacy saves (dispatches to migrate_v3).
##   Progression.migrate_v3(data) -> Dictionary   # legacy -> v4 state
##   Progression.save_file(path, hero, prog_state, inventory,
##       bosses_defeated, current_area, quests, story_chapter,
##       selected_branch) -> bool
##   Progression.load_file(path) -> Dictionary    # {} on missing/bad file
##   Typical load wiring:
##       var state := Progression.load_file()
##       if not state.is_empty():
##           logic.hero = state["hero"]; logic.inventory = state["inventory"]
##           logic.quests = state["quests"]; ... prog.apply_state(state["progression"])
##           prog.set_hero(logic.hero)
##
## Areas: v4 chain is glade -> caves -> frost -> peak -> citadel.
## Legacy id "ridge" (GameLogic.AREAS, v3) is accepted everywhere and
## normalized to "peak" (Ember Ridge == Ember Peak tier). "frost" is the
## new v4 area inserted between caves and peak; it has no v3 equivalent.
## GameLogic has no frost/peak enemy scaling yet — the coordinator maps
## frost/peak battles onto existing scaling (e.g. ridge) until it does.

const GL := preload("game_logic.gd")

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------
const SAVE_PATH := "user://emberquest_save.json" # same file as v3 (GameLogic.SAVE_PATH)
const SAVE_VERSION := 6 # v6 adds top-level "crafting" + "companion" + "achievements" blocks (v5: story + modes_bests)
const LEGACY_SAVE_VERSION := 1 # v3 prototype wrote GameLogic.SAVE_VERSION = 1

const POTION_PRICE := 15
const ELIXIR_PRICE := 60
const GEM_SELL_PRICE := 25
const SHARD_SELL_PRICE := 40
const ELIXIR_HEAL := 80

const ALLOC_ATTACK_BONUS := 2
const ALLOC_DEFENSE_BONUS := 1
const ALLOC_MAX_HP_BONUS := 10
const ALLOC_MAX_HP_HEAL := 10
const POINTS_PER_LEVEL := 1

# --- B2: first-clear rewards, charms, crit, whetstone, shop stock ---
const FIRST_CLEAR_GEMS := 15 # gem burst on an area's first boss clear
const ALLOC_CRIT_BONUS := 0.02 # +2% crit per crit allocation point
const ALLOC_CRIT_CAP := 0.20 # allocation crit capped at +20% (10 points)
const ALLOC_CRIT_MAX_POINTS := 10 # ALLOC_CRIT_CAP / ALLOC_CRIT_BONUS
const BASE_CRIT_CHANCE := 0.15 # GameLogic.critical_chance default (game_logic.gd:167)
const CRIT_CHANCE_MAX := 0.50 # GameLogic.set_critical_chance clamp (game_logic.gd:627)
const XP_PER_LEVEL_FACTOR := 40 # level-up threshold = level * 40 (game_logic.gd:940)

const WHETSTONE_PRICE := 40
const WHETSTONE_ATK_BONUS := 3 # +3 ATK while active (does not stack)
const WHETSTONE_BATTLES := 1 # battles granted per whetstone (duration stacks)
const WHETSTONE_STOCK_MAX := 3
const FOCUS_CHARM_PRICE := 120
const FOCUS_CHARM_CRIT_BONUS := 0.03 # +3% crit each, permanent
const FOCUS_CHARM_MAX := 3 # max Charms of Focus carried
const FOCUS_CHARM_STOCK_MAX := 1

## Permanent boss-drop charms, one per area (first clear only). ATK/DEF/HP
## effects apply directly to the hero dict on grant; crit effects are
## tracked here and exposed via effective_crit_chance() because crit lives
## on GameLogic.critical_chance, not the hero dict. NOTE: "Frostward Charm"
## reuses the Kotlin craftable-armor name (hero["armor"] == "Frostward
## Charm" halves chill / negates shock in GameLogic); the B2 charm is a
## separate progression-owned item and does NOT set hero["armor"].
const CHARM_DEFS := {
	"glade": {"id": "ember_charm", "name": "Ember Charm", "crit_bonus": 0.05, "atk_bonus": 0, "def_bonus": 0, "max_hp_bonus": 0, "desc": "+5% critical chance"},
	"caves": {"id": "stoneheart_charm", "name": "Stoneheart Charm", "crit_bonus": 0.0, "atk_bonus": 0, "def_bonus": 2, "max_hp_bonus": 0, "desc": "+2 Defense"},
	"frost": {"id": "frostward_charm", "name": "Frostward Charm", "crit_bonus": 0.0, "atk_bonus": 0, "def_bonus": 0, "max_hp_bonus": 10, "desc": "+10 Max HP"},
	"peak": {"id": "stormcaller_charm", "name": "Stormcaller Charm", "crit_bonus": 0.0, "atk_bonus": 3, "def_bonus": 0, "max_hp_bonus": 0, "desc": "+3 Attack"},
	"citadel": {"id": "obsidian_crown", "name": "Obsidian Crown", "crit_bonus": 0.05, "atk_bonus": 0, "def_bonus": 2, "max_hp_bonus": 0, "desc": "+5% critical chance, +2 Defense"},
	# v7 Chapter 2 charms.
	"harbor": {"id": "tidepearl_charm", "name": "Tidepearl Charm", "crit_bonus": 0.0, "atk_bonus": 0, "def_bonus": 0, "max_hp_bonus": 15, "desc": "+15 Max HP"},
	"library": {"id": "sageleaf_charm", "name": "Sageleaf Charm", "crit_bonus": 0.05, "atk_bonus": 2, "def_bonus": 0, "max_hp_bonus": 0, "desc": "+5% critical chance, +2 Attack"},
	"summit": {"id": "starfall_crown", "name": "Starfall Crown", "crit_bonus": 0.05, "atk_bonus": 3, "def_bonus": 2, "max_hp_bonus": 10, "desc": "+5% critical chance, +3 Attack, +2 Defense, +10 Max HP"},
}

## Suggested hero level per area (map preview default; coordinator may
## override via state["recommended_levels"]).
const RECOMMENDED_LEVELS := {"glade": 1, "caves": 3, "frost": 5, "peak": 7, "citadel": 10, "harbor": 12, "library": 14, "summit": 16}

# v4 area chain. unlock_victories = legacy Kotlin threshold, FALLBACK INFO
# only (migration + hints); the boss gate is the v4 rule. frost and peak
# share the old ridge tier (7) for migration: a v3 player who had ridge
# keeps equivalent access (both frost and peak) after migrating.
const AREAS_V4 := [
	{"id": "glade", "name": "Ashen Glade", "subtitle": "A quiet forest with restless slimes.", "unlock_victories": 0},
	{"id": "caves", "name": "Whispering Caves", "subtitle": "Goblin scouts guard the crystal seams.", "unlock_victories": 3},
	{"id": "frost", "name": "Frostfall Hollow", "subtitle": "Frozen pines hide a colossus of ice.", "unlock_victories": 7},
	{"id": "peak", "name": "Ember Peak", "subtitle": "Ash storms hide fierce fire-beasts.", "unlock_victories": 7},
	{"id": "citadel", "name": "Obsidian Citadel", "subtitle": "A shattered fortress full of elite foes.", "unlock_victories": 13},
	# v7 Chapter 2 (boss-gated: harbor unlocks on the Citadel boss clear).
	{"id": "harbor", "name": "Sunken Harbor", "subtitle": "Tide-worn docks where the drowned still wander.", "unlock_victories": 20},
	{"id": "library", "name": "Ashen Library", "subtitle": "Burned halls where pages whisper back.", "unlock_victories": 26},
	{"id": "summit", "name": "Starfall Summit", "subtitle": "A peak where fallen stars still burn.", "unlock_victories": 33},
]
const AREA_ORDER := ["glade", "caves", "frost", "peak", "citadel", "harbor", "library", "summit"]
const AREA_ALIASES := {"ridge": "peak"} # v3 id -> v4 id

# Hero int fields coerced on load (JSON numbers arrive as floats).
const _HERO_INT_FIELDS := [
	"level", "hp", "max_hp", "attack", "defense", "gold", "gems", "potions",
	"elixirs", "xp", "shards", "quests_completed", "total_victories",
	"skill_points", "power_rank", "vitality_rank", "ward_rank", "flame_rank",
	"weapon_upgrade_level", "armor_upgrade_level",
	"weapon_temper_level", "armor_temper_level", "unspent_points",
]

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------
var hero: Dictionary = {}
var unlocked_areas: Array = ["glade"] # Array[String], chain order
var bosses_cleared: Dictionary = {} # area_id -> bool
var unspent_points := 0
# --- B2 state (all persisted in the v4 progression block) ---
var charms_owned: Array = [] # Array[String] of CHARM_DEFS ids
var first_clears: Dictionary = {} # area_id -> bool (first-clear reward paid)
var crit_points := 0 # allocation points spent on crit (cap ALLOC_CRIT_MAX_POINTS)
var focus_charms := 0 # Charms of Focus carried (0..FOCUS_CHARM_MAX)
var temp_atk_bonus := 0 # whetstone ATK bonus while active (0 = inactive)
var temp_atk_battles := 0 # battles the whetstone bonus still covers
var temp_applied := 0 # bonus currently folded into hero["attack"] mid-battle
var shop_stock: Dictionary = {"whetstone": WHETSTONE_STOCK_MAX, "focus_charm": FOCUS_CHARM_STOCK_MAX}


func _init(hero_dict: Dictionary = {}) -> void:
	set_hero(hero_dict)


## Bind (or rebind) the hero Dictionary this instance mutates. Ensures the
## v4 hero fields exist so shop/allocation never crash on a v3 hero.
func set_hero(hero_dict: Dictionary) -> void:
	hero = hero_dict
	if hero.is_empty():
		return
	if not hero.has("elixirs"):
		hero["elixirs"] = 0
	# Pending allocation may ride on the hero dict (save mirror); adopt it
	# when this instance has none of its own yet.
	if unspent_points == 0 and hero.has("unspent_points"):
		unspent_points = maxi(int(hero["unspent_points"]), 0)
	_sync_hero_mirror()


func _sync_hero_mirror() -> void:
	if not hero.is_empty():
		hero["unspent_points"] = unspent_points
		if not hero.has("elixirs"):
			hero["elixirs"] = 0


# ---------------------------------------------------------------------------
# Areas: lookup helpers (static, alias-aware)
# ---------------------------------------------------------------------------

static func normalize_area_id(area_id: String) -> String:
	var id := area_id.strip_edges().to_lower()
	return String(AREA_ALIASES.get(id, id))


static func area_index(area_id: String) -> int:
	return AREA_ORDER.find(normalize_area_id(area_id))


static func area_by_id(area_id: String) -> Dictionary:
	var id := normalize_area_id(area_id)
	for area in AREAS_V4:
		if area["id"] == id:
			return area
	return AREAS_V4[0]


static func area_name(area_id: String) -> String:
	return String(area_by_id(area_id)["name"])


## Short label for hints ("Caves", "Frostfall", ...): first word of name.
static func area_short_name(area_id: String) -> String:
	return area_name(area_id).split(" ")[0]


static func next_area_id(area_id: String) -> String:
	var idx := area_index(area_id)
	if idx < 0 or idx + 1 >= AREA_ORDER.size():
		return ""
	return String(AREA_ORDER[idx + 1])


static func previous_area_id(area_id: String) -> String:
	var idx := area_index(area_id)
	if idx <= 0:
		return ""
	return String(AREA_ORDER[idx - 1])


## Legacy Kotlin victory threshold (fallback info / migration only).
static func victory_threshold(area_id: String) -> int:
	return int(area_by_id(area_id)["unlock_victories"])


## Areas a v3 player had open at this victory count (Kotlin thresholds
## 3/7/13; the 7-tier opens both frost and peak = old ridge access).
static func derived_unlocks(total_victories: int) -> Array:
	var out: Array = []
	for area in AREAS_V4:
		if total_victories >= int(area["unlock_victories"]):
			out.append(String(area["id"]))
	if out.is_empty():
		out.append("glade")
	return out


# ---------------------------------------------------------------------------
# Area unlocks (boss gate)
# ---------------------------------------------------------------------------

func is_unlocked(area_id: String) -> bool:
	return unlocked_areas.has(normalize_area_id(area_id))


func is_boss_cleared(area_id: String) -> bool:
	return bool(bosses_cleared.get(normalize_area_id(area_id), false))


## Boss victory in `area_id`: mark its boss cleared and unlock ONLY the
## next area in the chain. Returns the newly unlocked area id, or "".
## No-op (returns "") when `area_id` itself is still locked — a boss can
## only be challenged in an unlocked area, so this guards chain-skipping.
func unlock_next(area_id: String) -> String:
	var id := normalize_area_id(area_id)
	if area_index(id) < 0 or not is_unlocked(id):
		return ""
	bosses_cleared[id] = true
	var nxt := next_area_id(id)
	if nxt == "" or is_unlocked(nxt):
		return ""
	unlocked_areas.append(nxt)
	_sort_unlocks()
	return nxt


## Boss victory entry point (B2): unlocks the next area, pays the
## first-clear reward ONCE per area (+FIRST_CLEAR_GEMS gems and the area's
## permanent charm), and restocks the shop (+1 whetstone up to max, Charm
## of Focus back to full) on EVERY boss clear, first or repeat.
## Returns {ok, unlocked, message, first_clear, gems, charm, charm_name,
## restocked: {whetstone, focus_charm}}. The coordinator should call THIS
## (not unlock_next) on boss victory so rewards/stock stay consistent;
## unlock_next remains the pure unlock primitive. First-clear is judged
## by first_clears only, so a migrated v3 player (first_clears empty) can
## still earn each charm by re-clearing that boss once.
func on_boss_victory(area_id: String) -> Dictionary:
	var id := normalize_area_id(area_id)
	var was_cleared := is_boss_cleared(id)
	var unlocked := unlock_next(id)
	if not is_boss_cleared(id):
		return {"ok": false, "unlocked": "", "first_clear": false, "gems": 0,
			"charm": "", "charm_name": "", "restocked": {},
			"message": "%s is still locked." % area_name(id)}
	var first_clear := not bool(first_clears.get(id, false))
	var gems := 0
	var charm_id := ""
	var charm_name := ""
	if first_clear:
		first_clears[id] = true
		gems = FIRST_CLEAR_GEMS
		if not hero.is_empty():
			hero["gems"] = int(hero.get("gems", 0)) + gems
		var granted := _grant_charm(id)
		charm_id = String(granted.get("id", ""))
		charm_name = String(granted.get("name", ""))
	var restocked := restock_shop()
	var message := ""
	if unlocked != "":
		message = "%s boss defeated! %s is now open." % [area_name(id), area_name(unlocked)]
	elif not was_cleared:
		message = "%s boss defeated!" % area_name(id)
	else:
		message = "%s boss defeated again!" % area_name(id)
	if first_clear:
		message += " First clear: +%d gems" % gems
		if charm_name != "":
			message += " and the %s!" % charm_name
		else:
			message += "!"
	return {"ok": true, "unlocked": unlocked, "first_clear": first_clear,
		"gems": gems, "charm": charm_id, "charm_name": charm_name,
		"restocked": restocked, "message": message}


## Cleared areas stay enterable for grinding: any unlocked area can be
## farmed for gold/XP/drops. (Travel gating is is_unlocked(); this names
## the intent for map/battle wiring.)
func can_grind(area_id: String) -> bool:
	return is_unlocked(area_id)


func is_first_cleared(area_id: String) -> bool:
	return bool(first_clears.get(normalize_area_id(area_id), false))


func has_charm(charm_id: String) -> bool:
	return charms_owned.has(charm_id)


## Grant area_id's charm (once). ATK/DEF/MaxHP apply to the hero dict
## immediately (MaxHP also heals the same amount, capped, like the
## max_hp allocation); crit is tracked via crit_bonus_from_state().
## Returns the charm def, or {} when already owned / unknown area.
func _grant_charm(area_id: String) -> Dictionary:
	var def: Dictionary = CHARM_DEFS.get(normalize_area_id(area_id), {})
	if def.is_empty() or charms_owned.has(String(def["id"])):
		return {}
	charms_owned.append(String(def["id"]))
	if not hero.is_empty():
		hero["attack"] = int(hero.get("attack", 0)) + int(def["atk_bonus"])
		hero["defense"] = int(hero.get("defense", 0)) + int(def["def_bonus"])
		var hp_bonus := int(def["max_hp_bonus"])
		if hp_bonus > 0:
			hero["max_hp"] = int(hero.get("max_hp", 0)) + hp_bonus
			hero["hp"] = mini(int(hero.get("hp", 0)) + hp_bonus, int(hero["max_hp"]))
	return def


# ---------------------------------------------------------------------------
# Charms, crit, XP (B2 statics shared with the UI screens)
# ---------------------------------------------------------------------------

static func charm_def_for_area(area_id: String) -> Dictionary:
	return (CHARM_DEFS.get(normalize_area_id(area_id), {}) as Dictionary).duplicate()


static func charm_def(charm_id: String) -> Dictionary:
	for area_id in CHARM_DEFS:
		if String(CHARM_DEFS[area_id]["id"]) == charm_id:
			return (CHARM_DEFS[area_id] as Dictionary).duplicate()
	return {}


## First-clear reward preview for `area_id`:
## {gems, charm_id, charm_name, charm_desc}.
static func first_clear_reward(area_id: String) -> Dictionary:
	var def := charm_def_for_area(area_id)
	return {"gems": FIRST_CLEAR_GEMS, "charm_id": String(def.get("id", "")),
		"charm_name": String(def.get("name", "")), "charm_desc": String(def.get("desc", ""))}


static func recommended_level(area_id: String) -> int:
	return int(RECOMMENDED_LEVELS.get(normalize_area_id(area_id), 1))


## GameLogic area id for a v4 progression id (peak is "ridge" in GL).
static func gl_area_id(area_id: String) -> String:
	var id := normalize_area_id(area_id)
	return "ridge" if id == "peak" else id


## Default boss display name for previews: GameLogic.boss_enemy with the
## boss kind rotating by chain position (coordinator may override via
## state["area_bosses"] with the live boss).
static func default_boss_name(area_id: String) -> String:
	var idx := maxi(area_index(area_id), 0)
	return String(GL.boss_enemy(idx, 1, gl_area_id(area_id))["name"])


## Default enemy display names for previews: the area's GameLogic roster
## family names (coordinator may override via state["area_enemies"]).
static func default_area_enemies(area_id: String) -> Array:
	var out: Array = []
	for family_id in GL.area_roster(gl_area_id(area_id)):
		out.append(String(GL.family_by_id(String(family_id))["name"]))
	return out


## Crit bonus breakdown from a progression state dict (state_dict() shape):
## {charm, focus, allocation, total}. Allocation is capped at
## ALLOC_CRIT_CAP. UI screens use this so hero/map/shop agree.
static func crit_bonus_from_state(state: Dictionary) -> Dictionary:
	var charm := 0.0
	var owned: Variant = state.get("charms_owned", [])
	if owned is Array:
		for charm_id in owned:
			charm += float(charm_def(String(charm_id)).get("crit_bonus", 0.0))
	var focus := clampi(int(state.get("focus_charms", 0)), 0, FOCUS_CHARM_MAX) * FOCUS_CHARM_CRIT_BONUS
	var allocation := minf(clampi(int(state.get("crit_points", 0)), 0, ALLOC_CRIT_MAX_POINTS) * ALLOC_CRIT_BONUS, ALLOC_CRIT_CAP)
	return {"charm": charm, "focus": focus, "allocation": allocation, "total": charm + focus + allocation}


func crit_breakdown() -> Dictionary:
	return crit_bonus_from_state(state_dict())


func charm_crit_bonus() -> float:
	return float(crit_breakdown()["charm"])


func allocation_crit_bonus() -> float:
	return float(crit_breakdown()["allocation"])


## Total crit bonus over base (boss charms + Charms of Focus + allocation).
func effective_crit_bonus() -> float:
	return float(crit_breakdown()["total"])


## Effective crit chance for GameLogic: base + charms + allocation,
## clamped to GameLogic.set_critical_chance's range [0, 0.50].
## COORDINATOR: after any charm/crit change (and on load), call
## logic.set_critical_chance(prog.effective_crit_chance()).
func effective_crit_chance(base: float = BASE_CRIT_CHANCE) -> float:
	return clampf(base + effective_crit_bonus(), 0.0, CRIT_CHANCE_MAX)


## XP progress toward the next level: {level, xp, xp_to_next, fraction,
## xp_remaining}. Mirrors GameLogic._process_victory exactly
## (game_logic.gd:936-942, BattleEngine.kt:106-112): threshold =
## level * 40; on level-up xp -= threshold, so hero["xp"] is always
## progress within the current level and xp_to_next = level * 40.
static func xp_progress_for(hero_dict: Dictionary) -> Dictionary:
	var level := maxi(int(hero_dict.get("level", 1)), 1)
	var xp := maxi(int(hero_dict.get("xp", 0)), 0)
	var threshold := level * XP_PER_LEVEL_FACTOR
	return {"level": level, "xp": xp, "xp_to_next": threshold,
		"fraction": clampf(float(xp) / float(threshold), 0.0, 1.0),
		"xp_remaining": maxi(threshold - xp, 0)}


func xp_progress(hero_dict: Dictionary = {}) -> Dictionary:
	return xp_progress_for(hero_dict if not hero_dict.is_empty() else hero)


func next_locked_area() -> String:
	for id in AREA_ORDER:
		if not is_unlocked(String(id)):
			return String(id)
	return ""


## "Defeat the Caves boss" — the gate standing in front of `area_id`.
func unlock_hint(area_id: String) -> String:
	if is_unlocked(area_id):
		return ""
	return hint_for_locked(area_id)


## Static form of unlock_hint() for views that only hold a state dict.
static func hint_for_locked(area_id: String) -> String:
	var prev := previous_area_id(area_id)
	if prev == "":
		return ""
	return "Defeat the %s boss" % area_short_name(prev)


func _sort_unlocks() -> void:
	var ordered: Array = []
	for id in AREA_ORDER:
		if unlocked_areas.has(String(id)):
			ordered.append(String(id))
	# Keep any unknown ids (future areas) at the end rather than dropping.
	for id in unlocked_areas:
		if not ordered.has(id):
			ordered.append(id)
	unlocked_areas = ordered


# ---------------------------------------------------------------------------
# Level-up allocation
# ---------------------------------------------------------------------------

func grant_levelup_points(count: int = POINTS_PER_LEVEL) -> int:
	unspent_points = maxi(unspent_points + count, 0)
	_sync_hero_mirror()
	return unspent_points


func can_allocate() -> bool:
	return unspent_points > 0 and not hero.is_empty()


## Spend one point on `stat` ("attack" | "defense" | "max_hp" | "crit").
## max_hp also heals ALLOC_MAX_HP_HEAL (capped at the new max). crit adds
## ALLOC_CRIT_BONUS (+2%) per point, capped at ALLOC_CRIT_CAP (+20% from
## allocation); crit lives in progression state (crit_points), not the
## hero dict — the coordinator applies effective_crit_chance() to
## GameLogic after a successful crit allocation.
func allocate(stat: String) -> Dictionary:
	var s := stat.strip_edges().to_lower()
	if s == "critical" or s == "critical_chance":
		s = "crit"
	if hero.is_empty():
		return {"ok": false, "message": "No hero to allocate to.", "stat": s, "unspent_points": unspent_points}
	if not ["attack", "defense", "max_hp", "crit"].has(s):
		return {"ok": false, "message": "Unknown stat: %s" % stat, "stat": s, "unspent_points": unspent_points}
	if unspent_points <= 0:
		return {"ok": false, "message": "No stat points to spend.", "stat": s, "unspent_points": unspent_points}
	if s == "crit" and crit_points >= ALLOC_CRIT_MAX_POINTS:
		return {"ok": false, "message": "Crit allocation is capped at +%d%%." % int(ALLOC_CRIT_CAP * 100.0),
			"stat": s, "unspent_points": unspent_points, "crit_points": crit_points}
	var message := ""
	match s:
		"attack":
			hero["attack"] = int(hero.get("attack", 0)) + ALLOC_ATTACK_BONUS
			message = "Attack +%d (now %d)." % [ALLOC_ATTACK_BONUS, int(hero["attack"])]
		"defense":
			hero["defense"] = int(hero.get("defense", 0)) + ALLOC_DEFENSE_BONUS
			message = "Defense +%d (now %d)." % [ALLOC_DEFENSE_BONUS, int(hero["defense"])]
		"max_hp":
			hero["max_hp"] = int(hero.get("max_hp", 0)) + ALLOC_MAX_HP_BONUS
			hero["hp"] = mini(int(hero.get("hp", 0)) + ALLOC_MAX_HP_HEAL, int(hero["max_hp"]))
			message = "Max HP +%d (now %d), healed %d." % [ALLOC_MAX_HP_BONUS, int(hero["max_hp"]), ALLOC_MAX_HP_HEAL]
		"crit":
			crit_points += 1
			message = "Crit +%d%% (allocation +%d%%, effective %d%%)." % [
				int(ALLOC_CRIT_BONUS * 100.0), int(allocation_crit_bonus() * 100.0),
				int(round(effective_crit_chance() * 100.0))]
	unspent_points -= 1
	_sync_hero_mirror()
	return {"ok": true, "message": message, "stat": s, "unspent_points": unspent_points,
		"attack": int(hero.get("attack", 0)), "defense": int(hero.get("defense", 0)),
		"max_hp": int(hero.get("max_hp", 0)), "hp": int(hero.get("hp", 0)),
		"crit_points": crit_points, "crit_bonus": effective_crit_bonus(),
		"effective_crit_chance": effective_crit_chance()}


# ---------------------------------------------------------------------------
# Shop
# ---------------------------------------------------------------------------

func _shop_fail(message: String) -> Dictionary:
	return {"ok": false, "message": message, "gold": int(hero.get("gold", 0)),
		"gems": int(hero.get("gems", 0)), "shards": int(hero.get("shards", 0)),
		"potions": int(hero.get("potions", 0)), "elixirs": int(hero.get("elixirs", 0)),
		"whetstone_stock": stock("whetstone"), "focus_stock": stock("focus_charm"),
		"focus_charms": focus_charms, "temp_atk_bonus": temp_atk_bonus,
		"temp_atk_battles": temp_atk_battles}


func _shop_ok(message: String) -> Dictionary:
	var out := _shop_fail(message)
	out["ok"] = true
	return out


func buy_potion() -> Dictionary:
	if hero.is_empty():
		return _shop_fail("No hero.")
	if int(hero.get("gold", 0)) < POTION_PRICE:
		return _shop_fail("Not enough gold for a potion (%d needed)." % POTION_PRICE)
	hero["gold"] = int(hero["gold"]) - POTION_PRICE
	hero["potions"] = int(hero.get("potions", 0)) + 1
	return _shop_ok("Bought a potion for %d gold." % POTION_PRICE)


func buy_elixir() -> Dictionary:
	if hero.is_empty():
		return _shop_fail("No hero.")
	if int(hero.get("gold", 0)) < ELIXIR_PRICE:
		return _shop_fail("Not enough gold for an elixir (%d needed)." % ELIXIR_PRICE)
	hero["gold"] = int(hero["gold"]) - ELIXIR_PRICE
	hero["elixirs"] = int(hero.get("elixirs", 0)) + 1
	return _shop_ok("Bought an elixir for %d gold." % ELIXIR_PRICE)


func sell_gem() -> Dictionary:
	if hero.is_empty():
		return _shop_fail("No hero.")
	if int(hero.get("gems", 0)) < 1:
		return _shop_fail("No gems to sell.")
	hero["gems"] = int(hero["gems"]) - 1
	hero["gold"] = int(hero.get("gold", 0)) + GEM_SELL_PRICE
	return _shop_ok("Sold a gem for %d gold." % GEM_SELL_PRICE)


func sell_shard() -> Dictionary:
	if hero.is_empty():
		return _shop_fail("No hero.")
	if int(hero.get("shards", 0)) < 1:
		return _shop_fail("No shards to sell.")
	hero["shards"] = int(hero["shards"]) - 1
	hero["gold"] = int(hero.get("gold", 0)) + SHARD_SELL_PRICE
	return _shop_ok("Sold a shard for %d gold." % SHARD_SELL_PRICE)


## Current merchant stock for a limited item ("whetstone" | "focus_charm").
func stock(item: String) -> int:
	return int(shop_stock.get(item.strip_edges().to_lower(), 0))


## Restock after a boss clear: +1 whetstone (to WHETSTONE_STOCK_MAX) and
## the Charm of Focus back to full. Returns the new stock counts.
func restock_shop() -> Dictionary:
	shop_stock["whetstone"] = mini(stock("whetstone") + 1, WHETSTONE_STOCK_MAX)
	shop_stock["focus_charm"] = FOCUS_CHARM_STOCK_MAX
	return {"whetstone": stock("whetstone"), "focus_charm": stock("focus_charm")}


## Whetstone (40g, stock-limited): +WHETSTONE_ATK_BONUS ATK for the next
## battle. The bonus itself never stacks past +3; buying another while
## active adds battle(s) of duration instead.
func buy_whetstone() -> Dictionary:
	if hero.is_empty():
		return _shop_fail("No hero.")
	if stock("whetstone") <= 0:
		return _shop_fail("Whetstones are out of stock. Defeat a boss to restock.")
	if int(hero.get("gold", 0)) < WHETSTONE_PRICE:
		return _shop_fail("Not enough gold for a whetstone (%d needed)." % WHETSTONE_PRICE)
	hero["gold"] = int(hero["gold"]) - WHETSTONE_PRICE
	shop_stock["whetstone"] = stock("whetstone") - 1
	temp_atk_bonus = WHETSTONE_ATK_BONUS
	temp_atk_battles += WHETSTONE_BATTLES
	return _shop_ok("Whetstone bought: +%d ATK for your next %d battle%s." % [
		WHETSTONE_ATK_BONUS, temp_atk_battles, "s" if temp_atk_battles != 1 else ""])


## Charm of Focus (120g, stock 1, max FOCUS_CHARM_MAX carried): +3% crit
## permanently per charm. The coordinator re-applies
## effective_crit_chance() to GameLogic after a successful buy.
func buy_focus_charm() -> Dictionary:
	if hero.is_empty():
		return _shop_fail("No hero.")
	if focus_charms >= FOCUS_CHARM_MAX:
		return _shop_fail("You already carry %d Charms of Focus." % FOCUS_CHARM_MAX)
	if stock("focus_charm") <= 0:
		return _shop_fail("The Charm of Focus is out of stock. Defeat a boss to restock.")
	if int(hero.get("gold", 0)) < FOCUS_CHARM_PRICE:
		return _shop_fail("Not enough gold for a Charm of Focus (%d needed)." % FOCUS_CHARM_PRICE)
	hero["gold"] = int(hero["gold"]) - FOCUS_CHARM_PRICE
	shop_stock["focus_charm"] = stock("focus_charm") - 1
	focus_charms += 1
	return _shop_ok("Charm of Focus bought: +%d%% crit (now %d%%)." % [
		int(FOCUS_CHARM_CRIT_BONUS * 100.0), int(round(effective_crit_chance() * 100.0))])


## UI dispatch: item in {"potion", "elixir", "whetstone", "focus_charm"}.
func buy(item: String) -> Dictionary:
	match item.strip_edges().to_lower():
		"potion":
			return buy_potion()
		"elixir":
			return buy_elixir()
		"whetstone":
			return buy_whetstone()
		"focus_charm", "charm_of_focus", "focus":
			return buy_focus_charm()
	return _shop_fail("Unknown item: %s" % item)


# ---------------------------------------------------------------------------
# Whetstone temp buff lifecycle (B2)
# ---------------------------------------------------------------------------
# COORDINATOR WIRING: at battle start call apply_battle_buffs() (folds the
# bonus into hero["attack"]; idempotent within a battle); at battle end —
# victory OR defeat — call clear_battle_buffs() (removes the folded bonus
# and spends one battle of duration; the buff expires at 0 battles).
# temp_applied is persisted, so a save/load mid-battle neither double-
# applies nor loses the removal.

func temp_attack_bonus() -> int:
	return temp_atk_bonus if temp_atk_battles > 0 else 0


func temp_battles_remaining() -> int:
	return temp_atk_battles


## Battle start: fold the whetstone bonus into hero["attack"].
## Returns the bonus applied (0 when inactive or already applied).
func apply_battle_buffs() -> int:
	if hero.is_empty() or temp_applied > 0:
		return 0
	var bonus := temp_attack_bonus()
	if bonus <= 0:
		return 0
	hero["attack"] = int(hero.get("attack", 0)) + bonus
	temp_applied = bonus
	return bonus


## Battle end: remove the folded bonus and spend one battle of duration.
## Returns {removed, battles_remaining, expired}.
func clear_battle_buffs() -> Dictionary:
	var removed := temp_applied
	if removed > 0 and not hero.is_empty():
		hero["attack"] = int(hero.get("attack", 0)) - removed
	temp_applied = 0
	if temp_atk_battles > 0:
		temp_atk_battles -= 1
	var expired := temp_atk_battles <= 0
	if expired:
		temp_atk_battles = 0
		temp_atk_bonus = 0
	return {"removed": removed, "battles_remaining": temp_atk_battles, "expired": expired}


## Flat shop/temp snapshot for shop_screen state dicts.
func shop_state() -> Dictionary:
	return {"whetstone_stock": stock("whetstone"), "focus_stock": stock("focus_charm"),
		"focus_charms": focus_charms, "temp_atk_bonus": temp_atk_bonus,
		"temp_atk_battles": temp_atk_battles}


## UI dispatch: item in {"gem", "shard"}.
func sell(item: String) -> Dictionary:
	match item.strip_edges().to_lower():
		"gem", "gems":
			return sell_gem()
		"shard", "shards":
			return sell_shard()
	return _shop_fail("Unknown item: %s" % item)


## Consume one elixir: heal ELIXIR_HEAL (80), capped at max_hp.
## Rejected (nothing consumed) with zero elixirs or at full HP,
## mirroring GameLogic's potion rejection rule.
func use_elixir() -> Dictionary:
	if hero.is_empty():
		return {"ok": false, "message": "No hero.", "healed": 0}
	if int(hero.get("elixirs", 0)) <= 0:
		return {"ok": false, "message": "You're out of elixirs.", "healed": 0}
	var hp := int(hero.get("hp", 0))
	var max_hp := int(hero.get("max_hp", hp))
	if hp >= max_hp:
		return {"ok": false, "message": "Your HP is already full.", "healed": 0}
	var healed := mini(ELIXIR_HEAL, max_hp - hp)
	hero["hp"] = hp + healed
	hero["elixirs"] = int(hero["elixirs"]) - 1
	return {"ok": true, "message": "Elixir restores %d HP." % healed, "healed": healed,
		"hp": int(hero["hp"]), "elixirs": int(hero["elixirs"])}


# ---------------------------------------------------------------------------
# Progression state (de)serialization
# ---------------------------------------------------------------------------

func state_dict() -> Dictionary:
	return {
		"unlocked_areas": unlocked_areas.duplicate(),
		"bosses_cleared": bosses_cleared.duplicate(true),
		"unspent_points": unspent_points,
		"charms_owned": charms_owned.duplicate(),
		"first_clears": first_clears.duplicate(true),
		"crit_points": crit_points,
		"focus_charms": focus_charms,
		"temp_atk_bonus": temp_atk_bonus,
		"temp_atk_battles": temp_atk_battles,
		"temp_applied": temp_applied,
		"shop_stock": shop_stock.duplicate(true),
	}


func apply_state(state: Dictionary) -> void:
	unlocked_areas = _clean_unlocks(state.get("unlocked_areas", ["glade"]))
	bosses_cleared = _clean_bosses(state.get("bosses_cleared", {}))
	unspent_points = maxi(int(state.get("unspent_points", 0)), 0)
	charms_owned = _clean_charms(state.get("charms_owned", []))
	first_clears = _clean_bosses(state.get("first_clears", {}))
	crit_points = clampi(int(state.get("crit_points", 0)), 0, ALLOC_CRIT_MAX_POINTS)
	focus_charms = clampi(int(state.get("focus_charms", 0)), 0, FOCUS_CHARM_MAX)
	temp_atk_bonus = maxi(int(state.get("temp_atk_bonus", 0)), 0)
	temp_atk_battles = maxi(int(state.get("temp_atk_battles", 0)), 0)
	temp_applied = maxi(int(state.get("temp_applied", 0)), 0)
	shop_stock = _clean_stock(state.get("shop_stock", {}))
	_sync_hero_mirror()


static func _clean_charms(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for charm_id in raw:
			var cid := String(charm_id)
			if not charm_def(cid).is_empty() and not out.has(cid):
				out.append(cid)
	return out


static func _clean_stock(raw: Variant) -> Dictionary:
	var out := {"whetstone": WHETSTONE_STOCK_MAX, "focus_charm": FOCUS_CHARM_STOCK_MAX}
	if raw is Dictionary:
		out["whetstone"] = clampi(int(raw.get("whetstone", WHETSTONE_STOCK_MAX)), 0, WHETSTONE_STOCK_MAX)
		out["focus_charm"] = clampi(int(raw.get("focus_charm", FOCUS_CHARM_STOCK_MAX)), 0, FOCUS_CHARM_STOCK_MAX)
	return out


## The full B2 progression block, cleaned (shared by serialize/deserialize).
static func _clean_prog_block(raw: Dictionary, hero_unspent: int = 0) -> Dictionary:
	return {
		"unlocked_areas": _clean_unlocks(raw.get("unlocked_areas", ["glade"])),
		"bosses_cleared": _clean_bosses(raw.get("bosses_cleared", {})),
		"unspent_points": maxi(int(raw.get("unspent_points", hero_unspent)), 0),
		"charms_owned": _clean_charms(raw.get("charms_owned", [])),
		"first_clears": _clean_bosses(raw.get("first_clears", {})),
		"crit_points": clampi(int(raw.get("crit_points", 0)), 0, ALLOC_CRIT_MAX_POINTS),
		"focus_charms": clampi(int(raw.get("focus_charms", 0)), 0, FOCUS_CHARM_MAX),
		"temp_atk_bonus": maxi(int(raw.get("temp_atk_bonus", 0)), 0),
		"temp_atk_battles": maxi(int(raw.get("temp_atk_battles", 0)), 0),
		"temp_applied": maxi(int(raw.get("temp_applied", 0)), 0),
		"shop_stock": _clean_stock(raw.get("shop_stock", {})),
	}


static func _clean_unlocks(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for id in raw:
			var nid := normalize_area_id(String(id))
			if area_index(nid) >= 0 and not out.has(nid):
				out.append(nid)
	if not out.has("glade"):
		out.append("glade")
	var ordered: Array = []
	for id in AREA_ORDER:
		if out.has(String(id)):
			ordered.append(String(id))
	return ordered


static func _clean_bosses(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for key in raw:
			var nid := normalize_area_id(String(key))
			if area_index(nid) >= 0:
				out[nid] = bool(raw[key])
	return out


## Merge a loaded hero over GameLogic defaults; coerce JSON floats to
## ints; guarantee v4 fields (elixirs, unspent_points) exist.
static func normalize_hero(raw: Variant) -> Dictionary:
	var hero_out: Dictionary = GL.make_hero()
	hero_out["elixirs"] = 0
	hero_out["unspent_points"] = 0
	if raw is Dictionary:
		for key in raw:
			hero_out[key] = raw[key]
	for field in _HERO_INT_FIELDS:
		if hero_out.has(field):
			hero_out[field] = int(hero_out[field])
	hero_out["elixirs"] = maxi(int(hero_out.get("elixirs", 0)), 0)
	hero_out["unspent_points"] = maxi(int(hero_out.get("unspent_points", 0)), 0)
	return hero_out


# ---------------------------------------------------------------------------
# Save schema v4
# ---------------------------------------------------------------------------
# v4 file (user://emberquest_save.json, same path as v3):
#   {
#     "version": 4,
#     "hero": {..., "elixirs": int, "unspent_points": int},   # mirror
#     "inventory": {...}, "quests": [...],
#     "current_area": "glade", "bosses_defeated": int,
#     "story_chapter": int, "selected_branch": "",
#     "progression": {
#       "unlocked_areas": ["glade", ...],
#       "bosses_cleared": {"glade": true, ...},
#       "unspent_points": int            # authoritative copy
#     }
#   }
# v3 file (GameLogic SAVE_VERSION 1): same top-level keys minus
# "progression"/"selected_branch", hero without elixirs/unspent_points.
# Migration (migrate_v3): unlocked_areas derived from total_victories via
# Kotlin thresholds 3/7/13 (7-tier => frost+peak, the old ridge access);
# bosses_cleared inferred for every unlocked area except the highest one
# (boss-gate consistency: reaching an area implies the previous boss fell);
# elixirs = 0, unspent_points = 0; current_area "ridge" -> "peak".
# ---------------------------------------------------------------------------

static func serialize(hero_dict: Dictionary, progression_state: Dictionary, inventory: Dictionary, bosses_defeated: int, current_area: String, quests: Array = [], story_chapter: int = 0, selected_branch: String = "", story_state: Dictionary = {}, modes_bests: Dictionary = {}, v7_state: Dictionary = {}) -> Dictionary:
	var hero_out := normalize_hero(hero_dict)
	var prog := _clean_prog_block(progression_state, int(hero_out.get("unspent_points", 0)))
	hero_out["unspent_points"] = int(prog["unspent_points"])
	return {
		"version": SAVE_VERSION,
		"hero": hero_out,
		"inventory": _clean_inventory(inventory),
		"quests": _clean_quests(quests),
		"current_area": normalize_area_id(current_area) if area_index(current_area) >= 0 else "glade",
		"bosses_defeated": bosses_defeated,
		"story_chapter": story_chapter,
		"selected_branch": selected_branch,
		"progression": prog,
		# v5 blocks: stored verbatim; StoryV5/ModesV5 normalize on load.
		"story": story_state.duplicate(true),
		"modes_bests": modes_bests.duplicate(true),
		# v7 blocks: stored verbatim; CraftingV7/CompanionV7/AchievementsV7 normalize on load.
		"crafting": (v7_state.get("crafting", {}) as Dictionary).duplicate(true) if v7_state.get("crafting", {}) is Dictionary else {},
		"companion": (v7_state.get("companion", {}) as Dictionary).duplicate(true) if v7_state.get("companion", {}) is Dictionary else {},
		"achievements": (v7_state.get("achievements", {}) as Dictionary).duplicate(true) if v7_state.get("achievements", {}) is Dictionary else {},
	}


## Normalize any save dict (v4 or legacy) into the v4 state shape.
## Lossless for v4 fields: serialize(deserialize(x)) preserves hero,
## inventory, quests, area, counters and the full progression block.
static func deserialize(data: Dictionary) -> Dictionary:
	if data.is_empty():
		return {}
	if int(data.get("version", LEGACY_SAVE_VERSION)) < 4 or not data.has("progression"):
		return migrate_v3(data)
	var hero_out := normalize_hero(data.get("hero", {}))
	var raw_prog: Dictionary = data.get("progression", {})
	var prog := _clean_prog_block(raw_prog, int(hero_out.get("unspent_points", 0)))
	hero_out["unspent_points"] = int(prog["unspent_points"])
	return {
		"version": SAVE_VERSION,
		"hero": hero_out,
		"inventory": _clean_inventory(data.get("inventory", GL.default_inventory())),
		"quests": _clean_quests(data.get("quests", GL.default_quests())),
		"current_area": _clean_current_area(String(data.get("current_area", "glade")), prog["unlocked_areas"]),
		"bosses_defeated": int(data.get("bosses_defeated", 0)),
		"story_chapter": int(data.get("story_chapter", 0)),
		"selected_branch": String(data.get("selected_branch", "")),
		"progression": prog,
		# v5 blocks (v4 saves lack them -> empty; StoryV5/ModesV5 default).
		"story": (data.get("story", {}) as Dictionary).duplicate(true) if data.get("story", {}) is Dictionary else {},
		"modes_bests": (data.get("modes_bests", {}) as Dictionary).duplicate(true) if data.get("modes_bests", {}) is Dictionary else {},
		# v7 blocks (older saves lack them -> empty; v7 modules default).
		"crafting": (data.get("crafting", {}) as Dictionary).duplicate(true) if data.get("crafting", {}) is Dictionary else {},
		"companion": (data.get("companion", {}) as Dictionary).duplicate(true) if data.get("companion", {}) is Dictionary else {},
		"achievements": (data.get("achievements", {}) as Dictionary).duplicate(true) if data.get("achievements", {}) is Dictionary else {},
	}


## Legacy (v3-prototype, schema v1) save -> v4 state. See schema note above.
static func migrate_v3(data: Dictionary) -> Dictionary:
	var hero_out := normalize_hero(data.get("hero", {}))
	hero_out["elixirs"] = 0
	hero_out["unspent_points"] = 0
	var unlocks := derived_unlocks(int(hero_out.get("total_victories", 0)))
	# Boss-gate consistency: every unlocked area except the highest one
	# implies its boss was cleared to open the next.
	var cleared := {}
	for i in unlocks.size() - 1:
		cleared[String(unlocks[i])] = true
	return {
		"version": SAVE_VERSION,
		"hero": hero_out,
		"inventory": _clean_inventory(data.get("inventory", GL.default_inventory())),
		"quests": _clean_quests(data.get("quests", GL.default_quests())),
		"current_area": _clean_current_area(String(data.get("current_area", "glade")), unlocks),
		"bosses_defeated": int(data.get("bosses_defeated", 0)),
		"story_chapter": int(data.get("story_chapter", 0)),
		"selected_branch": String(data.get("selected_branch", "")),
		# B2 fields default empty/full-stock: charms are earned by
		# re-clearing each boss once (first_clears starts empty).
		"progression": _clean_prog_block({
			"unlocked_areas": unlocks,
			"bosses_cleared": cleared,
			"unspent_points": 0,
		}),
		"story": {},
		"modes_bests": {},
		"crafting": {},
		"companion": {},
		"achievements": {},
	}



## Inventory counts are ints; JSON would otherwise round-trip them as
## floats (6 -> 6.0), breaking lossless v4 round-trips.
static func _clean_inventory(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for key in raw:
			out[String(key)] = int(raw[key])
	return out


## Quest numeric fields are ints (goal/progress/rewards), claimed is bool.
static func _clean_quests(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for q in raw:
			if q is Dictionary:
				var quest: Dictionary = q.duplicate(true)
				for field in ["goal", "progress", "reward_gold", "reward_gems"]:
					if quest.has(field):
						quest[field] = int(quest[field])
				if quest.has("claimed"):
					quest["claimed"] = bool(quest["claimed"])
				out.append(quest)
	return out

static func _clean_current_area(raw: String, unlocks: Array) -> String:
	var id := normalize_area_id(raw)
	if area_index(id) < 0:
		return "glade"
	# A save standing in a now-locked area (shouldn't happen; v3 travel
	# was victory-gated and migration preserves that access) falls back
	# to the highest unlocked area instead of stranding the hero.
	if unlocks.has(id):
		return id
	return String(unlocks[unlocks.size() - 1]) if not unlocks.is_empty() else "glade"


static func save_file(path: String, hero_dict: Dictionary, progression_state: Dictionary, inventory: Dictionary, bosses_defeated: int, current_area: String, quests: Array = [], story_chapter: int = 0, selected_branch: String = "", story_state: Dictionary = {}, modes_bests: Dictionary = {}, v7_state: Dictionary = {}) -> bool:
	var data := serialize(hero_dict, progression_state, inventory, bosses_defeated, current_area, quests, story_chapter, selected_branch, story_state, modes_bests, v7_state)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	return true


## Load + normalize (v4 or legacy) from disk. {} when missing/unparseable.
static func load_file(path: String = SAVE_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return {}
	return deserialize(parsed)
