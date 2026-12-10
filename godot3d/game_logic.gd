extends RefCounted
class_name GameLogic

## Ember Quest — battle logic ported from Kotlin (Android rc line) to GDScript
## for the Godot 3D prototype. Pure logic: no scenes, no UI, no Node deps.
##
## Sources (line refs below are to these files):
##   BattleEngine.kt (428 lines) — act(), nextEnemy(), startNext(),
##     challengeBoss(), challengeStoryEncounter(), travel(), setters.
##   GameModels.kt (61 lines) — Hero/Enemy/Quest/Area/GameState defaults.
##   MainActivity.kt — how the UI drives BattleEngine (button enable rules).
##
## Out of scope (non-battle Kotlin systems, intentionally not ported):
## shop, crafting, equipment equip/upgrade/temper, skill purchase, daily
## reward, branch choice, quest claiming, save/load. Battle-relevant state
## they touch (weapon/armor names, inventory, quest progress on victory)
## IS ported so a scene can layer those systems on later.
##
## Kotlin's act() is atomic: one call = player action + enemy turn.
## This port splits the turn for animation:
##   player_attack() / player_defend() / ... -> player phase events
##   enemy_turn()                            -> burn tick + enemy strike
## act(action) runs both phases back-to-back and is byte-for-byte the
## Kotlin flow (same RNG roll order: crit roll, then bonus-drop roll on
## victory OR dodge roll on enemy turn). Prefer act() for parity tests;
## prefer the split calls in the 3D scene so animations can play between.

signal battle_event(event: Dictionary)
signal battle_finished(victory: bool)

# PlayerAction enum — GameModels.kt:61
enum Action { ATTACK, QUICK_STRIKE, FIREBURST, EVADE, DEFEND, POTION }

# ---------------------------------------------------------------------------
# Constants (Kotlin literals)
# ---------------------------------------------------------------------------
const POTION_HEAL := 35 # BattleEngine.kt:63  minOf(35, maxHp - hp)
const CRIT_MULTIPLIER := 1.5 # BattleEngine.kt:31
const QUICK_STRIKE_MULTIPLIER := 1.8 # BattleEngine.kt:43
const FIREBURST_MULTIPLIER := 1.4 # BattleEngine.kt:48
const QUICK_STRIKE_COOLDOWN := 2 # BattleEngine.kt:44
const FIREBURST_COOLDOWN := 3 # BattleEngine.kt:50
const EVADE_COOLDOWN := 3 # BattleEngine.kt:54
const CHILL_PENALTY := 0.75 # BattleEngine.kt:19  (25% less damage)
const SHOCK_PENALTY := 0.85 # BattleEngine.kt:20  (15% less damage)
const ABILITY_WEAPON_BONUS := 0.25 # BattleEngine.kt:26-28
const STORMCALLER_CRIT_BONUS := 0.08 # BattleEngine.kt:24
const WINDRUNNER_DODGE_BONUS := 0.12 # BattleEngine.kt:132
const BOSS_BONUS_GOLD := 75 # BattleEngine.kt:70
const BOSS_BONUS_XP := 60 # BattleEngine.kt:70
const BOSS_NOVA_PERIOD := 3 # BattleEngine.kt:128  turnCount % 3 == 0
const BOSS_EMBERS_PERIOD := 4 # BattleEngine.kt:154  turnCount % 4 == 0
const BOSS_EMBERS_DAMAGE := 3 # BattleEngine.kt:155
# v4 boss enrage (Godot-only; no Kotlin counterpart): when a boss's HP drops
# strictly below 30% of max, it enrages once — attack +25% (rounded) for the
# rest of the battle and a {"type": "boss_enrage"} event fires.
const BOSS_ENRAGE_THRESHOLD := 0.30
const BOSS_ENRAGE_ATTACK_MULT := 1.25
const LOG_CAP := 8 # BattleEngine.kt:6  takeLast(8)

# WorldMap.areas — GameModels.kt:24-29 (id, name, subtitle, unlockVictories, enemyScale)
# v4 DEVIATION from Kotlin (4 areas -> 5): "Frost Hollow" (id "frost",
# unlock 5, scale 3) is inserted between the caves and the ridge so the
# stage select reads glade -> caves -> frost -> ridge -> citadel, and the
# ridge's display name becomes "Ember Peak" (id stays "ridge" so saves and
# Kotlin quest/branch ids keep working). Kotlin's own unlock/scale values
# for glade/caves/ridge/citadel are unchanged; frost's 5/3 interpolates
# between caves (3/2) and ridge (7/4).
const AREAS := [
	{"id": "glade", "name": "Ashen Glade", "subtitle": "A quiet forest with restless slimes.", "unlock_victories": 0, "enemy_scale": 0},
	{"id": "caves", "name": "Whispering Caves", "subtitle": "Goblin scouts guard the crystal seams.", "unlock_victories": 3, "enemy_scale": 2},
	{"id": "frost", "name": "Frost Hollow", "subtitle": "Aurora-lit snowfields stalked by ice-beasts.", "unlock_victories": 5, "enemy_scale": 3},
	{"id": "ridge", "name": "Ember Peak", "subtitle": "Ash storms hide fierce fire-beasts.", "unlock_victories": 7, "enemy_scale": 4},
	{"id": "citadel", "name": "Obsidian Citadel", "subtitle": "A shattered fortress full of elite foes.", "unlock_victories": 13, "enemy_scale": 7},
	# v7 Chapter 2 — "The Shattered Crown" (boss-gated after the Citadel).
	{"id": "harbor", "name": "Sunken Harbor", "subtitle": "Tide-worn docks where the drowned still wander.", "unlock_victories": 20, "enemy_scale": 9},
	{"id": "library", "name": "Ashen Library", "subtitle": "Burned halls where pages whisper back.", "unlock_victories": 26, "enemy_scale": 11},
	{"id": "summit", "name": "Starfall Summit", "subtitle": "A peak where fallen stars still burn.", "unlock_victories": 33, "enemy_scale": 13},
]

# Enemy families — BattleEngine.kt:176-190. "cycle" = (level - 1) % 4.
# base_hp feeds hp = base_hp + scale * 8 (BattleEngine.kt:183).
const ENEMY_FAMILIES := [
	{"id": "moss_slime", "cycle": 0, "name": "Moss Slime", "drop": "Slime Core", "base_hp": 28, "bonus_drop": "Moonleaf", "bonus_drop_chance": 0.18},
	{"id": "cave_goblin", "cycle": 1, "name": "Cave Goblin", "drop": "Goblin Ear", "base_hp": 34, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.10},
	{"id": "ember_wolf", "cycle": 2, "name": "Ember Wolf", "drop": "Ember Fur", "base_hp": 39, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.14},
	{"id": "obsidian_warden", "cycle": 3, "name": "Obsidian Warden", "drop": "Obsidian Shard", "base_hp": 48, "bonus_drop": "Warden Plate", "bonus_drop_chance": 0.16},
	# v3 cavern teaser families (cycle -1 = outside the Kotlin level cycle;
	# only reachable through the caves roster below). Same scaling formulas.
	{"id": "ember_imp", "cycle": -1, "name": "Ember Imp", "drop": "Imp Ember", "base_hp": 32, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.12},
	{"id": "stone_golem", "cycle": -1, "name": "Stone Golem", "drop": "Stone Heart", "base_hp": 56, "bonus_drop": "Warden Plate", "bonus_drop_chance": 0.14},
	# v4 Frost Hollow families (cycle -1; reached via the frost roster).
	# Name-prefix quirk applies as in Kotlin: "Frost " + "Frost Slime" reads
	# "Frost Frost Slime", exactly like Kotlin's "Obsidian Obsidian Warden".
	{"id": "frost_slime", "cycle": -1, "name": "Frost Slime", "drop": "Frost Gel", "base_hp": 30, "bonus_drop": "Moonleaf", "bonus_drop_chance": 0.18},
	{"id": "frost_wolf", "cycle": -1, "name": "Frost Wolf", "drop": "Frost Fur", "base_hp": 42, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.14},
	{"id": "ice_golem", "cycle": -1, "name": "Ice Golem", "drop": "Ice Heart", "base_hp": 60, "bonus_drop": "Warden Plate", "bonus_drop_chance": 0.14},
	{"id": "frost_acolyte", "cycle": -1, "name": "Frost Acolyte", "drop": "Frost Rune", "base_hp": 38, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.16},
	# v4 Ember Peak (ridge) families. ember_wolf above joins this roster too.
	{"id": "ash_hound", "cycle": -1, "name": "Ash Hound", "drop": "Ash Fang", "base_hp": 44, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.14},
	{"id": "magma_imp", "cycle": -1, "name": "Magma Imp", "drop": "Magma Ember", "base_hp": 36, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.12},
	{"id": "ridge_drake_whelp", "cycle": -1, "name": "Drake Whelp", "drop": "Drake Scale", "base_hp": 52, "bonus_drop": "Warden Plate", "bonus_drop_chance": 0.15},
	# v4 Obsidian Citadel families. "Warden Elite" contains both "Warden"
	# (2-shard rule, BattleEngine.kt:70) and "Elite" (elite_breaker quest
	# progress, BattleEngine.kt:96) — intended.
	{"id": "citadel_sentinel", "cycle": -1, "name": "Citadel Sentinel", "drop": "Sentinel Plate", "base_hp": 58, "bonus_drop": "Warden Plate", "bonus_drop_chance": 0.16},
	{"id": "void_acolyte", "cycle": -1, "name": "Void Acolyte", "drop": "Void Shard", "base_hp": 46, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.18},
	{"id": "warden_elite", "cycle": -1, "name": "Warden Elite", "drop": "Obsidian Shard", "base_hp": 66, "bonus_drop": "Warden Plate", "bonus_drop_chance": 0.20},
	# v7 Chapter 2 families. Names never start with the area prefix word
	# (Sunken/Ashen/Starfall) so the v7 naming fix yields clean names like
	# "Sunken Tide Crab" / "Starfall Comet Sprite".
	{"id": "tide_crab", "cycle": -1, "name": "Tide Crab", "drop": "Harbor Pearl", "base_hp": 62, "bonus_drop": "Moonleaf", "bonus_drop_chance": 0.16},
	{"id": "harbor_wraith", "cycle": -1, "name": "Harbor Wraith", "drop": "Tide Shroud", "base_hp": 58, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.16},
	{"id": "pearl_golem", "cycle": -1, "name": "Pearl Golem", "drop": "Harbor Pearl", "base_hp": 78, "bonus_drop": "Warden Plate", "bonus_drop_chance": 0.16},
	{"id": "page_wraith", "cycle": -1, "name": "Page Wraith", "drop": "Burned Page", "base_hp": 64, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.18},
	{"id": "ink_imp", "cycle": -1, "name": "Ink Imp", "drop": "Ink Vial", "base_hp": 54, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.14},
	{"id": "tome_sentinel", "cycle": -1, "name": "Tome Sentinel", "drop": "Gilded Bookmark", "base_hp": 82, "bonus_drop": "Warden Plate", "bonus_drop_chance": 0.16},
	{"id": "comet_sprite", "cycle": -1, "name": "Comet Sprite", "drop": "Star Iron", "base_hp": 66, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.16},
	{"id": "star_wolf", "cycle": -1, "name": "Star Wolf", "drop": "Star Pelt", "base_hp": 72, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.15},
	{"id": "meteor_golem", "cycle": -1, "name": "Meteor Golem", "drop": "Star Iron", "base_hp": 90, "bonus_drop": "Warden Plate", "bonus_drop_chance": 0.18},
]

# Per-area rosters, indexed by the same (level - 1) % 4 cycle as Kotlin's
# nextEnemy. v3 gave the caves a cavern roster; v4 generalizes that to
# frost/ridge/citadel. The Glade keeps the pure Kotlin level cycle
# (family_by_cycle) and has no entry here.
const AREA_ROSTERS := {
	"caves": ["ember_imp", "cave_goblin", "stone_golem", "obsidian_warden"],
	"frost": ["frost_slime", "frost_wolf", "ice_golem", "frost_acolyte"],
	"ridge": ["ember_wolf", "ash_hound", "magma_imp", "ridge_drake_whelp"],
	"citadel": ["citadel_sentinel", "void_acolyte", "warden_elite", "obsidian_warden"],
	"harbor": ["tide_crab", "harbor_wraith", "pearl_golem", "tide_crab"],
	"library": ["page_wraith", "ink_imp", "tome_sentinel", "page_wraith"],
	"summit": ["comet_sprite", "star_wolf", "meteor_golem", "star_wolf"],
}
# Back-compat alias (v3 name for the caves roster).
const CAVERN_ROSTER := ["ember_imp", "cave_goblin", "stone_golem", "obsidian_warden"]

# v4 scene asset map for the coordinator: family id -> model + restyle note
# + suggested target height in meters (battle.gd ENEMY_HEIGHTS convention).
# Restyles reuse an existing CC0 model with a material/palette pass in
# battle.gd's _style_character; see assets/MODEL_NOTES_V4.md.
const FAMILY_MODELS := {
	"frost_slime": {"asset": "res://assets/slime.glb", "restyle": "ice: pale cyan glossy/translucent, frost core", "target_height": 1.02},
	"frost_wolf": {"asset": "res://assets/wolf.glb", "restyle": "ice: white-grey fur, cyan eyes, snow-drift particles", "target_height": 1.2},
	"ice_golem": {"asset": "res://assets/golem.glb", "restyle": "ice: pale blue stone, cyan core glow", "target_height": 2.6},
	"frost_acolyte": {"asset": "res://assets/warden_mage.glb", "restyle": "ice: frost-blue robe tint, cyan orb, snow rune ring", "target_height": 2.1},
	"ash_hound": {"asset": "res://assets/wolf.glb", "restyle": "ash: charcoal-grey fur, dull orange eyes, ash-drift particles", "target_height": 1.15},
	"magma_imp": {"asset": "res://assets/imp.glb", "restyle": "magma: dark basalt skin, emissive orange cracks/trident", "target_height": 1.15},
	"ridge_drake_whelp": {"asset": "res://assets/drake_whelp.glb", "restyle": "ember: warm red-orange palette (native Main/Wings materials)", "target_height": 1.6},
	"citadel_sentinel": {"asset": "res://assets/sentinel.glb", "restyle": "obsidian: dark tint, purple eye glow, rune trim", "target_height": 2.3},
	"void_acolyte": {"asset": "res://assets/warden_mage.glb", "restyle": "void: deep purple tint, violet orb, void rune ring", "target_height": 2.1},
	"warden_elite": {"asset": "res://assets/warden_mage.glb", "restyle": "elite: obsidian + gold trim, larger scale, brighter core", "target_height": 2.6},
	# v7 Chapter 2 restyles (existing CC0 meshes, palette/material passes).
	"tide_crab": {"asset": "res://assets/spider.glb", "restyle": "tide: teal barnacle shell, pearl accents", "target_height": 1.1},
	"harbor_wraith": {"asset": "res://assets/warden_mage.glb", "restyle": "drowned: deep teal robe, sea-glass orb", "target_height": 2.2},
	"pearl_golem": {"asset": "res://assets/golem.glb", "restyle": "pearl: pale nacre stone, pearl core", "target_height": 2.7},
	"page_wraith": {"asset": "res://assets/warden_mage.glb", "restyle": "parchment: cream/sepia robe, amber orb", "target_height": 2.2},
	"ink_imp": {"asset": "res://assets/imp.glb", "restyle": "ink: near-black skin, violet ink glow", "target_height": 1.15},
	"tome_sentinel": {"asset": "res://assets/sentinel.glb", "restyle": "tome: leather brown + gold trim, amber eyes", "target_height": 2.4},
	"comet_sprite": {"asset": "res://assets/imp.glb", "restyle": "comet: star-blue skin, bright cyan glow", "target_height": 1.15},
	"star_wolf": {"asset": "res://assets/wolf.glb", "restyle": "star: midnight fur, silver star specks, cyan eyes", "target_height": 1.25},
	"meteor_golem": {"asset": "res://assets/golem.glb", "restyle": "meteor: dark iron stone, orange-hot cracks", "target_height": 2.8},
}

# v4 boss model map: boss kind id (boss_enemy "id") -> model + restyle +
# scale multiplier over the family's normal target height.
const BOSS_MODELS := {
	"boss_frost": {"asset": "res://assets/golem.glb", "restyle": "Frost Colossus: ice golem, cyan core, frost breath particles", "scale_mult": 1.6, "target_height": 4.1},
	"boss_storm": {"asset": "res://assets/drake_whelp.glb", "restyle": "Storm Drake: drake at 2.2x, storm-grey/blue palette, lightning arcs", "scale_mult": 2.2, "target_height": 3.5},
	"boss_guardian": {"asset": "res://assets/warden_mage.glb", "restyle": "Guardian: obsidian warden-mage, gold-trim elite pass", "scale_mult": 1.3, "target_height": 3.2},
	# v7 Chapter 2 bosses.
	"boss_tide": {"asset": "res://assets/drake_whelp.glb", "restyle": "Tide Leviathan: drake at 2.4x, deep-sea teal, pearl horns", "scale_mult": 2.4, "target_height": 3.8},
	"boss_star": {"asset": "res://assets/warden_mage.glb", "restyle": "Starfall Warden: midnight robe, silver star trim, bright core", "scale_mult": 1.5, "target_height": 3.6},
}

# ---------------------------------------------------------------------------
# State (mirrors GameState — GameModels.kt:33-45)
# ---------------------------------------------------------------------------
var hero: Dictionary = {}
var enemy: Dictionary = {}
var _log_lines: Array = [] # Array[String], capped at LOG_CAP; read via battle_log()
var _battle_over := false
var _victory := false
var inventory: Dictionary = {}
var quests: Array = [] # Array[Dictionary]
var current_area := "glade"
var selected_branch := ""
var bosses_defeated := 0
var last_boss_defeated_area := "" # v4: area id of the most recent boss victory ("" = none yet); coordinator-readable
var story_chapter := 0
var enemy_burn_turns := 0
var enemy_turn_count := 0
# v5 mode modifiers (Daily Challenge etc.). Defaults are neutral so the
# Kotlin-parity paths are untouched outside modes. Set by battle.gd from
# ModesV5 helpers; cleared when a mode ends.
var mode_crit_mult := 1.0 # multiplies CRIT_MULTIPLIER on crits (3x daily => 2.0)
var mode_block_potion := false
var mode_block_defend := false
var mode_quick_cd_override := -1 # >=0 replaces QUICK_STRIKE_COOLDOWN
# v7 hooks (set by battle.gd; neutral defaults keep parity paths untouched):
var revive_available := false # a Revive Feather is ready: first lethal hit revives at 50% HP
var companion_heal := 0 # Ember Fox "Warm Embers": HP healed after each enemy turn
var quick_cd := 0
var fire_cd := 0
var evade_cd := 0
var evading := false # state-level evade flag (see quirk note in enemy_turn)
var player_action_count := 0
var critical_chance := 0.15 # GameModels.kt:44
var dodge_chance := 0.10 # GameModels.kt:44
var hero_chill_turns := 0
var hero_shock_turns := 0

# Split-turn pending data (Kotlin keeps these as locals inside act()).
var _battle_prepared := false # a foe is staged; start_battle("") begins it as-is
var _awaiting_enemy_turn := false
var _pending_action := -1
var _pending_guarding := false
var _pending_evading := false
var _pending_fireburst_used := false
var _next_quick_cd := 0
var _next_fire_cd := 0
var _next_evade_cd := 0

# RNG injection. Kotlin: act(..., roll: () -> Double = { Random.nextDouble() })
# BattleEngine.kt:8. Tests: set_roll_queue([...]) or seed_rng(n).
var rng := RandomNumberGenerator.new()
var roll_override := Callable() # if valid, called for every roll; must return float in [0, 1)
var _roll_queue: Array = []


func _init() -> void:
	rng.randomize()
	new_game()


func seed_rng(seed_value: int) -> void:
	rng.seed = seed_value


## Scripted rolls consumed in order before falling back to rng.
## Roll order per Kotlin act(): strike crit roll (strike actions only),
## then bonus-drop roll (victory only) or dodge roll (enemy turn).
func set_roll_queue(rolls: Array) -> void:
	_roll_queue = rolls.duplicate()


func _roll() -> float:
	if roll_override.is_valid():
		return float(roll_override.call())
	if not _roll_queue.is_empty():
		return float(_roll_queue.pop_front())
	return rng.randf()


# ---------------------------------------------------------------------------
# Factories (static; mirror Kotlin data-class defaults)
# ---------------------------------------------------------------------------

## Hero defaults — GameModels.kt:3-12 (rc6 starting values).
static func make_hero() -> Dictionary:
	return {
		"name": "Ash the Wanderer", "level": 1, "hp": 100, "max_hp": 100,
		"attack": 18, "defense": 5, "gold": 0, "gems": 10,
		"potions": 2, "xp": 0, "weapon": "Traveler's Blade", "armor": "Worn Leather",
		"shards": 0, "quests_completed": 0, "total_victories": 0,
		"weapon_rarity": "Common", "armor_rarity": "Common",
		"skill_points": 0, "power_rank": 0, "vitality_rank": 0, "ward_rank": 0, "flame_rank": 0,
		"weapon_upgrade_level": 0, "armor_upgrade_level": 0,
		"weapon_temper_level": 0, "armor_temper_level": 0,
	}


static func area_by_id(area_id: String) -> Dictionary:
	for area in AREAS:
		if area["id"] == area_id:
			return area
	return AREAS[0] # Kotlin: firstOrNull ?: areas.first() (BattleEngine.kt:174)


## Position of an area in AREAS order (glade 0 ... citadel 4); -1 if unknown.
static func area_index(area_id: String) -> int:
	for i in AREAS.size():
		if AREAS[i]["id"] == area_id:
			return i
	return -1


## True when total_victories meets the area's unlock threshold
## (BattleEngine.travel gate, BattleEngine.kt:325-331).
static func area_unlocked(area_id: String, total_victories: int) -> bool:
	var area := area_by_id(area_id)
	if area["id"] != area_id:
		return false
	return total_victories >= int(area["unlock_victories"])


## The 4 family ids an area rotates by level cycle. The Glade has no
## AREA_ROSTERS entry; its roster is the Kotlin cycle itself.
static func area_roster(area_id: String) -> Array:
	if AREA_ROSTERS.has(area_id):
		return (AREA_ROSTERS[area_id] as Array).duplicate()
	var roster: Array = []
	for cycle in 4:
		roster.append(String(family_by_cycle(cycle)["id"]))
	return roster


static func family_by_id(enemy_id: String) -> Dictionary:
	for family in ENEMY_FAMILIES:
		if family["id"] == enemy_id:
			return family
	return ENEMY_FAMILIES[0]


static func family_by_cycle(cycle: int) -> Dictionary:
	for family in ENEMY_FAMILIES:
		if family["cycle"] == cycle:
			return family
	return ENEMY_FAMILIES[3] # Kotlin else-branch: Obsidian Warden


## Scaled enemy for one family. Formulas — BattleEngine.kt:182-192:
##   scale = level + area.enemyScale
##   hp = base_hp + scale * 8;  attack = 6 + scale * 2
##   defense = 1 + scale / 2   (Kotlin Int division, truncates)
##   goldReward = 12 + scale * 3;  xpReward = 16 + scale * 5
##   prefix = "" in the Glade, else first word of area name + " "
## v7 NAMING FIX: the prefix is skipped when the family name already starts
## with it, so "Frost Acolyte" in Frost Hollow stays "Frost Acolyte" (was
## "Frost Frost Acolyte") and "Obsidian Warden" in the Citadel stays clean.
static func make_enemy(enemy_id: String, level: int, area_id: String) -> Dictionary:
	var area := area_by_id(area_id)
	var family := family_by_id(enemy_id)
	var scale: int = level + int(area["enemy_scale"])
	var hp: int = int(family["base_hp"]) + scale * 8
	var prefix := ""
	if area["id"] != "glade":
		var word := String(area["name"]).split(" ")[0]
		if not String(family["name"]).begins_with(word + " "):
			prefix = word + " "
	return {
		"id": family["id"], "name": prefix + String(family["name"]),
		"hp": hp, "max_hp": hp,
		"attack": 6 + scale * 2, "defense": 1 + scale / 2,
		"gold_reward": 12 + scale * 3, "xp_reward": 16 + scale * 5,
		"drop": family["drop"], "is_boss": false, "enraged": false,
		"bonus_drop": family["bonus_drop"], "bonus_drop_chance": family["bonus_drop_chance"],
	}


## BattleEngine.nextEnemy (BattleEngine.kt:173-193): family cycles by hero level.
## v3 deviation (documented): the caves rotate CAVERN_ROSTER by the same cycle.
## v4: frost/ridge/citadel rotate their AREA_ROSTERS the same way; the
## Glade keeps the pure Kotlin cycle.
static func next_enemy(level: int, area_id: String = "glade") -> Dictionary:
	var cycle: int = (level - 1) % 4
	if AREA_ROSTERS.has(area_id):
		return make_enemy(String(AREA_ROSTERS[area_id][cycle]), level, area_id)
	return make_enemy(String(family_by_cycle(cycle)["id"]), level, area_id)


## The hard-coded opening enemy — GameModels.kt:35.
## QUIRK preserved: these stats (atk 9, def 2, gold 12, xp 18) do NOT match
## next_enemy(1, "glade") (atk 8, def 1, gold 15, xp 21). Kotlin ships both.
static func initial_enemy() -> Dictionary:
	return {
		"id": "moss_slime", "name": "Moss Slime", "hp": 36, "max_hp": 36,
		"attack": 9, "defense": 2, "gold_reward": 12, "xp_reward": 18,
		"drop": "Slime Core", "is_boss": false, "enraged": false, "bonus_drop": "", "bonus_drop_chance": 0.0,
	}


## Boss kind id for a bosses-defeated count (BattleEngine.kt:211 rotation).
## v7: Chapter 2 areas rotate the two new kinds (tide/star) instead.
static func boss_kind_id(bosses_defeated_count: int, area_id: String = "") -> String:
	if area_id == "harbor" or area_id == "library" or area_id == "summit":
		return "boss_tide" if bosses_defeated_count % 2 == 0 else "boss_star"
	match bosses_defeated_count % 3:
		1:
			return "boss_frost"
		2:
			return "boss_storm"
		_:
			return "boss_guardian"


## Enraged attack value: base attack +25%, rounded to nearest (halves away
## from zero, Godot round()).
static func boss_enrage_attack(base_attack: int) -> int:
	return int(round(float(base_attack) * BOSS_ENRAGE_ATTACK_MULT))


## Regional boss — BattleEngine.kt:210-220. bossKind = bossesDefeated % 3
## rotates kind only; boss level = hero.level + area.enemyScale.
## All divisions are Kotlin Int division (truncating).
## Per-area mapping (v4): every area's boss is this same rotation with the
## area's display name prefixed (e.g. "Frost Hollow Frost Colossus",
## "Ember Peak Storm Drake", "Obsidian Citadel Guardian") — Kotlin parity.
## "base_attack" preserves the pre-enrage attack; "enraged" starts false.
static func boss_enemy(bosses_defeated_count: int, hero_level: int, area_id: String) -> Dictionary:
	var area := area_by_id(area_id)
	var level: int = hero_level + int(area["enemy_scale"])
	var area_name := String(area["name"])
	# v7 Chapter 2 bosses rotate tide/star.
	if area_id == "harbor" or area_id == "library" or area_id == "summit":
		if bosses_defeated_count % 2 == 0:
			var thp := 140 + level * 14
			var tatk := 13 + level * 11 / 4
			return {"id": "boss_tide", "name": area_name + " Tide Leviathan", "hp": thp, "max_hp": thp,
				"attack": tatk, "base_attack": tatk, "defense": 3 + level * 3 / 4,
				"gold_reward": 110 + level * 9, "xp_reward": 80 + level * 9,
				"drop": "Harbor Pearl", "is_boss": true, "enraged": false, "bonus_drop": "", "bonus_drop_chance": 0.0}
		var shp := 135 + level * 15
		var satk := 14 + level * 11 / 4
		return {"id": "boss_star", "name": area_name + " Starfall Warden", "hp": shp, "max_hp": shp,
			"attack": satk, "base_attack": satk, "defense": 4 + level * 3 / 4,
			"gold_reward": 120 + level * 9, "xp_reward": 85 + level * 9,
			"drop": "Star Iron", "is_boss": true, "enraged": false, "bonus_drop": "", "bonus_drop_chance": 0.0}
	match bosses_defeated_count % 3:
		1:
			var hp := 125 + level * 12
			var atk := 10 + level * 11 / 4
			return {"id": "boss_frost", "name": area_name + " Frost Colossus", "hp": hp, "max_hp": hp,
				"attack": atk, "base_attack": atk, "defense": 4 + level * 3 / 4,
				"gold_reward": 85 + level * 8, "xp_reward": 65 + level * 8,
				"drop": "Frost Core", "is_boss": true, "enraged": false, "bonus_drop": "", "bonus_drop_chance": 0.0}
		2:
			var hp := 115 + level * 13
			var atk := 12 + level * 11 / 4
			return {"id": "boss_storm", "name": area_name + " Storm Drake", "hp": hp, "max_hp": hp,
				"attack": atk, "base_attack": atk, "defense": 2 + level * 3 / 4,
				"gold_reward": 95 + level * 8, "xp_reward": 70 + level * 8,
				"drop": "Storm Scale", "is_boss": true, "enraged": false, "bonus_drop": "", "bonus_drop_chance": 0.0}
		_:
			var hp := 110 + level * 15
			var atk := 12 + level * 11 / 4
			return {"id": "boss_guardian", "name": area_name + " Guardian", "hp": hp, "max_hp": hp,
				"attack": atk, "base_attack": atk, "defense": 3 + level * 3 / 4,
				"gold_reward": 70 + level * 8, "xp_reward": 55 + level * 8,
				"drop": "Obsidian Shard", "is_boss": true, "enraged": false, "bonus_drop": "", "bonus_drop_chance": 0.0}


## Story encounters — BattleEngine.kt:233-234.
static func story_enemy(chapter: int, hero_level: int, area_id: String) -> Dictionary:
	var level: int = hero_level + int(area_by_id(area_id)["enemy_scale"])
	if chapter == 0:
		var hp := 70 + level * 12
		return {"id": "story_beacon", "name": "Story: Beacon Sentinel", "hp": hp, "max_hp": hp,
			"attack": 8 + level * 2, "defense": 2 + level / 2,
			"gold_reward": 45 + level * 4, "xp_reward": 40 + level * 5,
			"drop": "Ancient Rune", "is_boss": false, "enraged": false, "bonus_drop": "Moonleaf", "bonus_drop_chance": 0.35}
	var hp := 95 + level * 14
	return {"id": "story_gate", "name": "Story: Gate Warden Elite", "hp": hp, "max_hp": hp,
		"attack": 10 + level * 2, "defense": 3 + level / 2,
		"gold_reward": 65 + level * 5, "xp_reward": 55 + level * 6,
		"drop": "Warden Plate", "is_boss": false, "enraged": false, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.45}


## Boss signature move name — BattleEngine.kt:167-171.
## NOTE: Kotlin contains() here is case-SENSITIVE (unlike the nova status
## checks at :145/:150 which pass ignoreCase = true). Preserved.
static func boss_move_name(enemy_dict: Dictionary) -> String:
	var enemy_name := String(enemy_dict.get("name", ""))
	if enemy_name.contains("Tide"):
		return "TIDEBREAK"
	if enemy_name.contains("Starfall"):
		return "STARFALL"
	if enemy_name.contains("Frost"):
		return "FROSTFALL"
	if enemy_name.contains("Storm"):
		return "STORMBREAK"
	return "CINDER NOVA"


## defaultQuests() — GameModels.kt:48-59.
static func default_quests() -> Array:
	return [
		{"id": "first_blood", "title": "First Blood", "description": "Win 1 encounter", "goal": 1, "progress": 0, "reward_gold": 25, "reward_gems": 2, "claimed": false, "prerequisite": "", "branch": ""},
		{"id": "slime_hunter", "title": "Slime Hunter", "description": "Win 3 encounters", "goal": 3, "progress": 0, "reward_gold": 50, "reward_gems": 3, "claimed": false, "prerequisite": "first_blood", "branch": ""},
		{"id": "supply_run", "title": "Supply Run", "description": "Own 3 potions", "goal": 3, "progress": 0, "reward_gold": 30, "reward_gems": 0, "claimed": false, "prerequisite": "", "branch": ""},
		{"id": "cave_path", "title": "The Crystal Trail", "description": "Choose a path and win 3 encounters", "goal": 3, "progress": 0, "reward_gold": 65, "reward_gems": 2, "claimed": false, "prerequisite": "slime_hunter", "branch": "crystal"},
		{"id": "ridge_path", "title": "The Ashen Oath", "description": "Choose a path and win 3 encounters", "goal": 3, "progress": 0, "reward_gold": 65, "reward_gems": 2, "claimed": false, "prerequisite": "slime_hunter", "branch": "ember"},
		{"id": "boss_slayer", "title": "The Crown Breaker", "description": "Defeat a regional boss", "goal": 1, "progress": 0, "reward_gold": 100, "reward_gems": 5, "claimed": false, "prerequisite": "", "branch": ""},
		{"id": "relic_hunter", "title": "Relic Hunter", "description": "Find 3 Ancient Runes", "goal": 3, "progress": 0, "reward_gold": 80, "reward_gems": 3, "claimed": false, "prerequisite": "", "branch": ""},
		{"id": "elite_breaker", "title": "Elite Breaker", "description": "Defeat 3 elite encounters", "goal": 3, "progress": 0, "reward_gold": 90, "reward_gems": 4, "claimed": false, "prerequisite": "", "branch": ""},
		{"id": "story_beacon", "title": "The Broken Beacon", "description": "Complete the first story encounter", "goal": 1, "progress": 0, "reward_gold": 60, "reward_gems": 2, "claimed": false, "prerequisite": "", "branch": ""},
		{"id": "story_gate", "title": "The Sealed Gate", "description": "Complete the second story encounter", "goal": 1, "progress": 0, "reward_gold": 100, "reward_gems": 4, "claimed": false, "prerequisite": "story_beacon", "branch": ""},
	]


static func default_inventory() -> Dictionary:
	# GameModels.kt:38
	return {"Slime Core": 0, "Goblin Ear": 0, "Ember Fur": 0, "Obsidian Shard": 0,
		"Frost Core": 0, "Storm Scale": 0, "Frost Crystal": 0, "Storm Essence": 0,
		"Ancient Rune": 0, "Warden Plate": 0, "Moonleaf": 0}


# ---------------------------------------------------------------------------
# Game / battle setup
# ---------------------------------------------------------------------------

## Fresh GameState() — GameModels.kt:33-45, incl. the hard-coded opener.
func new_game() -> void:
	hero = make_hero()
	enemy = initial_enemy()
	_log_lines = ["You enter the Ashen Glade. A Moss Slime blocks the path."]
	_battle_over = false
	_victory = false
	inventory = default_inventory()
	quests = default_quests()
	current_area = "glade"
	selected_branch = ""
	bosses_defeated = 0
	last_boss_defeated_area = ""
	story_chapter = 0
	enemy_burn_turns = 0
	enemy_turn_count = 0
	quick_cd = 0
	fire_cd = 0
	evade_cd = 0
	evading = false
	player_action_count = 0
	critical_chance = 0.15
	dodge_chance = 0.10
	hero_chill_turns = 0
	hero_shock_turns = 0
	_battle_prepared = true
	_clear_pending()


func _reset_battle_fields() -> void:
	_battle_over = false
	_victory = false
	enemy_burn_turns = 0
	enemy_turn_count = 0
	quick_cd = 0
	fire_cd = 0
	evade_cd = 0
	evading = false
	player_action_count = 0
	hero_chill_turns = 0
	hero_shock_turns = 0
	_battle_prepared = true
	_clear_pending()


func _clear_pending() -> void:
	_awaiting_enemy_turn = false
	_pending_action = -1
	_pending_guarding = false
	_pending_evading = false
	_pending_fireburst_used = false


## Scene API: start a battle against a chosen family at Kotlin scaling
## (scale = hero.level + area enemyScale, BattleEngine.kt:182).
## enemy_id: any ENEMY_FAMILIES id ("moss_slime", "cave_goblin",
## "ember_wolf", "obsidian_warden", "ember_imp", "stone_golem",
## "frost_slime", "frost_wolf", "ice_golem", "frost_acolyte", "ash_hound",
## "magma_imp", "ridge_drake_whelp", "citadel_sentinel", "void_acolyte",
## "warden_elite").
## With no enemy_id, begins the staged battle as-is (the opening slime
## after new_game(), or the foe staged by start_next()); if none is
## staged, falls back to start_next_battle().
## (Kotlin itself only picks the family by level cycle — see start_next_battle.)
func start_battle(enemy_id: String = "", area_id: String = "") -> Array:
	if enemy_id == "":
		if _battle_prepared:
			_battle_prepared = false
			_clear_pending()
			return _emit_all([{"type": "battle_started", "enemy": enemy.duplicate()}])
		return start_next_battle()
	if area_id != "":
		current_area = String(area_by_id(area_id)["id"])
	enemy = make_enemy(enemy_id, int(hero["level"]), current_area)
	_reset_battle_fields()
	_battle_prepared = false
	_log_lines = ["A %s blocks the path." % enemy["name"]]
	return _emit_all([{"type": "battle_started", "enemy": enemy.duplicate()}])


## BattleEngine.startNext (BattleEngine.kt:195-204): after defeat the hero
## rests to full HP; the next foe cycles by hero level.
func start_next_battle() -> Array:
	if not _victory:
		hero["hp"] = hero["max_hp"]
	enemy = next_enemy(int(hero["level"]), current_area)
	_reset_battle_fields()
	_battle_prepared = true
	_log_lines = ["A new foe approaches!" if _victory else "You rest at camp and recover HP."]
	return _emit_all([{"type": "battle_started", "enemy": enemy.duplicate()}])


## Alias matching the battle scene's call (battle.gd _on_next).
func start_next() -> Array:
	return start_next_battle()


## v3 scene helper: enter an area and stage its next foe (not yet begun;
## start_battle("") begins it). Used by the title area select.
func stage_area_battle(area_id: String) -> void:
	current_area = String(area_by_id(area_id)["id"])
	enemy = next_enemy(int(hero["level"]), current_area)
	_reset_battle_fields()
	_log_lines = ["You enter the %s. A %s blocks the path." % [String(area_by_id(current_area)["name"]), String(enemy["name"])]]


## Current enemy family id ("moss_slime", "ember_imp", ...); scene asset key.
func current_enemy_id() -> String:
	return String(enemy.get("id", "moss_slime"))


## v4: true once the current boss has enraged (HP fell below 30% of max).
func is_boss_enraged() -> bool:
	return bool(enemy.get("is_boss", false)) and bool(enemy.get("enraged", false))


## v4: boss phase — 2 once enraged, otherwise 1 (non-bosses report 1).
func boss_phase() -> int:
	return 2 if is_boss_enraged() else 1


## v4 boss enrage check: fires at most once per battle, the first time a
## living boss's HP is strictly below BOSS_ENRAGE_THRESHOLD of max. Boosts
## attack to boss_enrage_attack(base_attack) and appends a boss_enrage
## event. Called after every HP reduction that cannot end the battle
## (player strike, burn tick).
func _check_boss_enrage(events: Array) -> void:
	if not bool(enemy.get("is_boss", false)) or bool(enemy.get("enraged", false)):
		return
	var hp := int(enemy["hp"])
	if hp <= 0 or float(hp) >= BOSS_ENRAGE_THRESHOLD * float(int(enemy["max_hp"])):
		return
	var base_attack := int(enemy.get("base_attack", enemy["attack"]))
	enemy["enraged"] = true
	enemy["attack"] = boss_enrage_attack(base_attack)
	_push_log("%s ENRAGES! Its attack surges!" % enemy["name"])
	events.append({"type": "boss_enrage", "enemy_id": enemy["id"], "attack_before": base_attack,
		"attack_after": enemy["attack"], "enemy_hp_after": hp, "phase": 2})


# ---------------------------------------------------------------------------
# v3 persistence — JSON save at user://emberquest_save.json.
# Stores hero progression (level/xp/gold/gems/potions/equipment...), area,
# bosses/story progress, inventory and quests. Battle-transient state
# (cooldowns, burn, enemy HP) is NOT saved; loading stages a fresh foe.
# ---------------------------------------------------------------------------
const SAVE_PATH := "user://emberquest_save.json"
const SAVE_VERSION := 1


func save_game(path: String = SAVE_PATH) -> bool:
	var data := {
		"version": SAVE_VERSION,
		"hero": hero.duplicate(true),
		"inventory": inventory.duplicate(true),
		"quests": quests.duplicate(true),
		"current_area": current_area,
		"bosses_defeated": bosses_defeated,
		"last_boss_defeated_area": last_boss_defeated_area,
		"story_chapter": story_chapter,
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	return true


static func has_save(path: String = SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


static func reset_save(path: String = SAVE_PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## Load a save into this instance. Returns false (state untouched) when the
## file is missing or unparseable. Hero fields merge over make_hero()
## defaults so older saves survive new fields; JSON floats coerce to int
## wherever the default is an int.
func load_game(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return false
	var data: Dictionary = parsed
	var defaults := make_hero()
	var loaded_hero: Dictionary = data.get("hero", {})
	for key in defaults:
		if loaded_hero.has(key):
			var v: Variant = loaded_hero[key]
			defaults[key] = int(v) if defaults[key] is int else v
	hero = defaults
	inventory = data.get("inventory", default_inventory())
	quests = data.get("quests", default_quests())
	current_area = String(area_by_id(String(data.get("current_area", "glade")))["id"])
	bosses_defeated = int(data.get("bosses_defeated", 0))
	last_boss_defeated_area = String(data.get("last_boss_defeated_area", ""))
	story_chapter = int(data.get("story_chapter", 0))
	enemy = next_enemy(int(hero["level"]), current_area)
	_reset_battle_fields()
	_log_lines = ["Welcome back, Ash. A %s blocks the path." % String(enemy["name"])]
	return true


## BattleEngine.challengeBoss (BattleEngine.kt:206-226).
func challenge_boss() -> Array:
	if int(hero["total_victories"]) < 3:
		return _emit_all([_rejected("boss_locked", "Defeat 3 foes before challenging a regional boss.")])
	if not _battle_over:
		return _emit_all([_rejected("battle_in_progress", "Finish the current encounter before challenging a boss.")])
	enemy = boss_enemy(bosses_defeated, int(hero["level"]), current_area)
	_reset_battle_fields()
	_log_lines = ["BOSS CHALLENGE: %s emerges! Signature move: %s every third enemy turn." % [enemy["name"], boss_move_name(enemy)]]
	return _emit_all([{"type": "battle_started", "enemy": enemy.duplicate(), "boss": true}])


## BattleEngine.challengeStoryEncounter (BattleEngine.kt:228-245).
func challenge_story() -> Array:
	if not _battle_over:
		return _emit_all([_rejected("battle_in_progress", "Finish the current encounter before entering the story encounter.")])
	if story_chapter >= 2:
		return _emit_all([_rejected("story_complete", "The current story arc is complete. More chapters are coming.")])
	enemy = story_enemy(story_chapter, int(hero["level"]), current_area)
	_reset_battle_fields()
	_log_lines = ["STORY: A broken beacon pulses beneath the ruins. Defeat its Sentinel." if story_chapter == 0 else "STORY: The sealed gate stirs. Defeat the Elite Warden."]
	return _emit_all([{"type": "battle_started", "enemy": enemy.duplicate(), "story": true}])


## BattleEngine.travel (BattleEngine.kt:325-331).
func travel(area_id: String) -> Array:
	var area := area_by_id(area_id)
	if area["id"] != area_id:
		return _emit_all([_rejected("unknown_area", "Unknown area.")])
	if int(hero["total_victories"]) < int(area["unlock_victories"]):
		return _emit_all([_rejected("area_locked", "%s unlocks after %d victories." % [area["name"], int(area["unlock_victories"])])])
	current_area = area_id
	enemy = next_enemy(int(hero["level"]), area_id)
	_reset_battle_fields()
	_log_lines = ["You travel to %s. %s" % [area["name"], area["subtitle"]]]
	return _emit_all([{"type": "battle_started", "enemy": enemy.duplicate(), "area": area_id}])


## v5: public log append (boss taunts, mode banners from battle.gd).
func push_log(line: String) -> void:
	_push_log(line)


## v5 modes: clear all mode modifiers back to neutral (Kotlin parity).
func clear_mode_modifiers() -> void:
	mode_crit_mult = 1.0
	mode_block_potion = false
	mode_block_defend = false
	mode_quick_cd_override = -1


## v5 modes: heal the hero by up to `amount` (crit-heal daily modifier).
## Returns the amount actually healed. Does not consume a turn or potion.
func mode_heal(amount: int) -> int:
	if amount <= 0 or _battle_over:
		return 0
	var healed: int = mini(amount, int(hero["max_hp"]) - int(hero["hp"]))
	if healed > 0:
		hero["hp"] = int(hero["hp"]) + healed
		_push_log("Ember light mends %d HP." % healed)
	return healed


## BattleEngine.setCriticalChance / setDodgeChance (BattleEngine.kt:280-281).
func set_critical_chance(value: float) -> void:
	critical_chance = clampf(value, 0.0, 0.50)


func set_dodge_chance(value: float) -> void:
	dodge_chance = clampf(value, 0.0, 0.40)


# ---------------------------------------------------------------------------
# Player phase
# ---------------------------------------------------------------------------

func player_attack() -> Array:
	return _player_phase(Action.ATTACK)


func player_quick_strike() -> Array:
	return _player_phase(Action.QUICK_STRIKE)


func player_fireburst() -> Array:
	return _player_phase(Action.FIREBURST)


func player_evade() -> Array:
	return _player_phase(Action.EVADE)


func player_defend() -> Array:
	return _player_phase(Action.DEFEND)


func player_potion() -> Array:
	return _player_phase(Action.POTION)


## Atomic Kotlin act() (BattleEngine.kt:8): player phase + enemy turn.
## Accepts an Action enum value or a scene key string:
## "attack" | "quick" | "fireburst" | "evade" | "defend" | "potion".
func act(action: Variant) -> Array:
	var parsed := _parse_action(action)
	if parsed < 0:
		return _emit_all([_rejected("unknown_action", "Unknown action.")])
	var events := _player_phase(parsed)
	if _awaiting_enemy_turn and not _battle_over:
		events.append_array(enemy_turn())
	return events


func _parse_action(action: Variant) -> int:
	if action is int:
		return action if action >= Action.ATTACK and action <= Action.POTION else -1
	match String(action).to_lower():
		"attack":
			return Action.ATTACK
		"quick", "quick_strike":
			return Action.QUICK_STRIKE
		"fireburst":
			return Action.FIREBURST
		"evade":
			return Action.EVADE
		"defend":
			return Action.DEFEND
		"potion":
			return Action.POTION
	return -1


func _player_phase(action: int) -> Array:
	if _battle_over:
		return _emit_all([{"type": "ignored", "reason": "battle_over"}]) # BattleEngine.kt:9
	if _awaiting_enemy_turn:
		# Split-API guard only; Kotlin act() is atomic so this state cannot
		# arise there. Call enemy_turn() (or act()) to finish the round.
		return _emit_all([_rejected("enemy_turn_pending", "The enemy turn is still pending.")])

	# Cooldowns tick at act() start (BattleEngine.kt:15-17) but are only
	# committed on non-rejected paths; rejects return state unchanged
	# apart from the log (BattleEngine.kt:42,47,53,65).
	_next_quick_cd = maxi(quick_cd - 1, 0)
	_next_fire_cd = maxi(fire_cd - 1, 0)
	_next_evade_cd = maxi(evade_cd - 1, 0)
	_pending_action = action
	_pending_guarding = false
	_pending_evading = false
	_pending_fireburst_used = false

	var events: Array = []
	match action:
		Action.ATTACK:
			events.append(_strike(1.0, "%s's attack" % hero["name"])) # BattleEngine.kt:38
			if int(hero["flame_rank"]) > 0 and int(enemy["hp"]) > 0:
				_push_log("Flame mastery scorches %s." % enemy["name"]) # BattleEngine.kt:39
		Action.QUICK_STRIKE:
			# Availability checks the PRE-tick cooldown (BattleEngine.kt:42).
			if quick_cd > 1:
				return _emit_all([_rejected("cooldown", "Quick Strike recharges in %d turn(s)." % (quick_cd - 1), {"skill": "quick_strike", "turns_remaining": quick_cd - 1})])
			events.append(_strike(QUICK_STRIKE_MULTIPLIER, "Quick Strike"))
			_next_quick_cd = mode_quick_cd_override if mode_quick_cd_override >= 0 else QUICK_STRIKE_COOLDOWN
		Action.FIREBURST:
			if fire_cd > 1:
				return _emit_all([_rejected("cooldown", "Fireburst recharges in %d turn(s)." % (fire_cd - 1), {"skill": "fireburst", "turns_remaining": fire_cd - 1})])
			events.append(_strike(FIREBURST_MULTIPLIER, "Fireburst"))
			if int(enemy["hp"]) > 0:
				_pending_fireburst_used = true
				_push_log("Fireburst ignites %s!" % enemy["name"]) # BattleEngine.kt:49
			_next_fire_cd = FIREBURST_COOLDOWN
		Action.EVADE:
			if evade_cd > 1:
				return _emit_all([_rejected("cooldown", "Evasive Roll recharges in %d turn(s)." % (evade_cd - 1), {"skill": "evade", "turns_remaining": evade_cd - 1})])
			_pending_evading = true
			_next_evade_cd = EVADE_COOLDOWN
			_push_log("You roll clear. The next enemy strike will miss.")
			events.append({"type": "evade_ready"})
		Action.DEFEND:
			if mode_block_defend:
				return _emit_all([_rejected("mode_no_defend", "Today's challenge forbids Defend.")])
			_pending_guarding = true # BattleEngine.kt:57; halves this round's enemy damage
			_push_log("%s raises their guard." % hero["name"])
			events.append({"type": "guard"})
		Action.POTION:
			if mode_block_potion:
				return _emit_all([_rejected("mode_no_potion", "Today's challenge forbids potions.")])
			if int(hero["potions"]) <= 0 or int(hero["hp"]) >= int(hero["max_hp"]):
				var msg := "You're out of potions." if int(hero["potions"]) <= 0 else "Your HP is already full."
				return _emit_all([_rejected("potion_unavailable", msg)]) # no enemy turn, no cooldown tick (BattleEngine.kt:60-65)
			var healed: int = mini(POTION_HEAL, int(hero["max_hp"]) - int(hero["hp"])) # BattleEngine.kt:63
			hero["hp"] = int(hero["hp"]) + healed
			hero["potions"] = int(hero["potions"]) - 1
			_push_log("Potion restores %d HP." % healed)
			events.append({"type": "potion", "healed": healed, "hero_hp_after": hero["hp"], "potions_after": hero["potions"]})

	if int(enemy["hp"]) <= 0:
		events.append_array(_process_victory()) # BattleEngine.kt:68
		var out := _emit_all(events)
		battle_finished.emit(true)
		return out

	_check_boss_enrage(events) # v4: a strike that crosses 30% enrages before the enemy turn
	_awaiting_enemy_turn = true
	return _emit_all(events)


## Kotlin strike() (BattleEngine.kt:22-36). No damage variance exists in
## Kotlin: damage is fully determined by stats, multiplier, debuffs, and
## the single crit roll.
func _strike(multiplier: float, label: String) -> Dictionary:
	var equipment_crit := STORMCALLER_CRIT_BONUS if hero["weapon"] == "Stormcaller Edge" else 0.0
	var crit_chance := clampf(critical_chance + equipment_crit, 0.0, 0.75) # BattleEngine.kt:25
	var critical := _roll() < crit_chance
	var ability_bonus := 0.0
	if label == "Quick Strike" and hero["weapon"] == "Starforged Blade":
		ability_bonus = ABILITY_WEAPON_BONUS
	elif label == "Fireburst" and hero["weapon"] == "Flamebrand":
		ability_bonus = ABILITY_WEAPON_BONUS
	var chill_penalty := CHILL_PENALTY if hero_chill_turns > 0 else 1.0 # BattleEngine.kt:19
	var shock_penalty := SHOCK_PENALTY if hero_shock_turns > 0 else 1.0 # BattleEngine.kt:20
	# BattleEngine.kt:30 — Kotlin Double.toInt() truncates toward zero.
	var base := maxi(int(maxi(int(hero["attack"]) - int(enemy["defense"]), 1) * (multiplier + ability_bonus) * chill_penalty * shock_penalty), 1)
	# BattleEngine.kt:31 — crit floor of base + 1: even base 1 crits for 2.
	var damage := maxi(int(base * CRIT_MULTIPLIER * mode_crit_mult), base + 1) if critical else base
	enemy["hp"] = maxi(int(enemy["hp"]) - damage, 0)
	_push_log("%s%s deals %d damage to %s." % ["CRITICAL! " if critical else "", label, damage, enemy["name"]])
	if critical:
		_push_log("Critical hit! Your configured critical chance is %d%% before equipment bonuses." % int(critical_chance * 100.0))
	return {"type": "player_strike", "label": label, "damage": damage, "critical": critical,
		"base_damage": base, "enemy_hp_after": enemy["hp"], "enemy_died": int(enemy["hp"]) <= 0}


# ---------------------------------------------------------------------------
# Enemy phase (burn tick, then enemy strike) — BattleEngine.kt:116-165
# ---------------------------------------------------------------------------

func enemy_turn() -> Array:
	if _battle_over or not _awaiting_enemy_turn:
		return _emit_all([{"type": "ignored", "reason": "no_enemy_turn_pending"}])
	var events: Array = []

	# Burn refresh + tick (BattleEngine.kt:117-127). Kotlin precedence:
	# (flameRank > 0 && action == ATTACK) || fireburstUsed.
	if ((int(hero["flame_rank"]) > 0 and _pending_action == Action.ATTACK) or _pending_fireburst_used) and int(enemy["hp"]) > 0:
		enemy_burn_turns = maxi(enemy_burn_turns, 4 if _pending_fireburst_used else 3)
	if enemy_burn_turns > 0 and int(enemy["hp"]) > 0:
		var burn := 2 + int(hero["flame_rank"]) * 2 # BattleEngine.kt:119
		# Status ticks cannot kill: leave at least 1 HP (BattleEngine.kt:120-122).
		var hp_after_burn := maxi(int(enemy["hp"]) - burn, 1)
		var dealt := int(enemy["hp"]) - hp_after_burn
		enemy["hp"] = hp_after_burn
		enemy_burn_turns -= 1
		if dealt > 0:
			_push_log("Burn deals %d damage to %s." % [dealt, enemy["name"]])
		events.append({"type": "burn", "damage": dealt, "enemy_hp_after": enemy["hp"], "burn_turns_after": enemy_burn_turns})

	_check_boss_enrage(events) # v4: burn can cross the 30% line; the boosted attack applies this same turn
	enemy_turn_count += 1 # BattleEngine.kt:127
	var boss_nova: bool = bool(enemy["is_boss"]) and enemy_turn_count % BOSS_NOVA_PERIOD == 0 # BattleEngine.kt:128
	var raw := maxi(int(enemy["attack"]) - int(hero["defense"]), 1) # BattleEngine.kt:129
	# Defend: integer halving, min 1 (BattleEngine.kt:130).
	var base_damage := maxi(raw / 2, 1) if _pending_guarding else raw
	# Nova: guarded = int(halved * 1.4), unguarded = raw * 2 (BattleEngine.kt:131).
	var damage := maxi(int(base_damage * 1.4), 1) if (boss_nova and _pending_guarding) else (maxi(base_damage * 2, 1) if boss_nova else base_damage)

	var dodge_bonus := WINDRUNNER_DODGE_BONUS if hero["armor"] == "Windrunner Mantle" else 0.0
	# The dodge roll is consumed every enemy turn, even when evading (BattleEngine.kt:133-134).
	var random_dodge := _roll() < clampf(dodge_chance + dodge_bonus, 0.0, 0.75)
	# QUIRK preserved: state-level `evading` is always false after a Kotlin
	# act() returns, so that branch is dead in the original flow; kept for parity.
	var dodged: bool = evading or _pending_evading or random_dodge
	var evaded: bool = evading or _pending_evading
	if dodged:
		_push_log("EVADE! You avoid the incoming strike." if evaded else "DODGE! Your agility avoids the strike.")
	else:
		hero["hp"] = maxi(int(hero["hp"]) - damage, 0)
		if boss_nova:
			_push_log("%s unleashes %s for %d damage!" % [enemy["name"], boss_move_name(enemy), damage])
		else:
			_push_log("%s hits for %d damage." % [enemy["name"], damage])
	events.append({"type": "enemy_strike", "damage": 0 if dodged else damage, "rolled_damage": damage,
		"dodged": dodged, "evaded": evaded, "boss_nova": boss_nova,
		"move_name": boss_move_name(enemy) if boss_nova else "", "guarding": _pending_guarding,
		"hero_hp_after": hero["hp"]})

	# Debuffs are consumed only by strike actions (BattleEngine.kt:141-143);
	# the penalty already applied to this round's strike at phase start.
	var consumes_debuff := _pending_action == Action.ATTACK or _pending_action == Action.QUICK_STRIKE or _pending_action == Action.FIREBURST
	if consumes_debuff:
		hero_chill_turns = maxi(hero_chill_turns - 1, 0)
		hero_shock_turns = maxi(hero_shock_turns - 1, 0)

	# Nova status effects land only when the nova hits (BattleEngine.kt:145-153).
	# Name checks here are case-insensitive (Kotlin ignoreCase = true).
	var enemy_name_lower := String(enemy["name"]).to_lower()
	if boss_nova and not dodged and enemy_name_lower.contains("frost") and int(hero["hp"]) > 0:
		hero_chill_turns = 1 if hero["armor"] == "Frostward Charm" else 2
		_push_log("FROSTFALL chills you: your next %s 25%% less damage." % ("attack deals" if hero_chill_turns == 1 else "two attacks deal"))
		events.append({"type": "status_applied", "status": "chill", "turns": hero_chill_turns})
	if boss_nova and not dodged and enemy_name_lower.contains("storm") and int(hero["hp"]) > 0:
		# QUIRK preserved: the Frostward Charm also negates shock (BattleEngine.kt:151).
		hero_shock_turns = 0 if hero["armor"] == "Frostward Charm" else 1
		if hero_shock_turns > 0:
			_push_log("STORMBREAK shocks you: your next attack deals 15% less damage.")
			events.append({"type": "status_applied", "status": "shock", "turns": hero_shock_turns})
		else:
			_push_log("Your Frostward Charm shrugs off the shock.")
			events.append({"type": "status_resisted", "status": "shock"})

	# Lingering embers (BattleEngine.kt:154-157): every 4th boss turn, only on a hit.
	if bool(enemy["is_boss"]) and enemy_turn_count % BOSS_EMBERS_PERIOD == 0 and int(hero["hp"]) > 0 and not dodged:
		hero["hp"] = maxi(int(hero["hp"]) - BOSS_EMBERS_DAMAGE, 0)
		_push_log("Lingering embers deal 3 additional damage.")
		events.append({"type": "embers", "damage": BOSS_EMBERS_DAMAGE, "hero_hp_after": hero["hp"]})

	# v7 companion heal: after the enemy strike, before defeat is judged.
	if companion_heal > 0 and int(hero["hp"]) > 0 and int(hero["hp"]) < int(hero["max_hp"]):
		var healed := mini(companion_heal, int(hero["max_hp"]) - int(hero["hp"]))
		hero["hp"] = int(hero["hp"]) + healed
		_push_log("Your Ember Fox's warmth restores %d HP." % healed)
		events.append({"type": "companion_heal", "healed": healed, "hero_hp_after": hero["hp"]})

	_commit_round()
	var defeated := int(hero["hp"]) <= 0
	# v7 Revive Feather: the first lethal blow revives at 50% HP instead.
	if defeated and revive_available:
		revive_available = false
		hero["hp"] = int(ceil(float(int(hero["max_hp"])) * 0.5))
		_push_log("The Revive Feather flares! You rise again with %d HP." % int(hero["hp"]))
		events.append({"type": "revived", "hero_hp_after": hero["hp"]})
		defeated = false
	if defeated:
		_push_log("You fell in battle. Rest to recover; your currency is safe.") # BattleEngine.kt:159
		_battle_over = true
		_victory = false
		events.append({"type": "defeat"})
	var out := _emit_all(events)
	if defeated:
		battle_finished.emit(false)
	return out


func _commit_round() -> void:
	# Kotlin returns defending = false and evading = false after every act()
	# (BattleEngine.kt:163): guard/evade last only for the round they were used.
	quick_cd = _next_quick_cd
	fire_cd = _next_fire_cd
	evade_cd = _next_evade_cd
	player_action_count += 1 # BattleEngine.kt:18 (committed only on non-rejected paths)
	evading = false
	_clear_pending()


# ---------------------------------------------------------------------------
# Victory pipeline — BattleEngine.kt:68-115
# ---------------------------------------------------------------------------

func _process_victory() -> Array:
	var events: Array = []
	var is_boss := bool(enemy["is_boss"])
	var gold_gain := int(enemy["gold_reward"]) + (BOSS_BONUS_GOLD if is_boss else 0)
	var xp_gain := int(enemy["xp_reward"]) + (BOSS_BONUS_XP if is_boss else 0)
	hero["gold"] = int(hero["gold"]) + gold_gain
	hero["xp"] = int(hero["xp"]) + xp_gain
	hero["total_victories"] = int(hero["total_victories"]) + 1
	# BattleEngine.kt:70: any enemy whose name contains "Warden" (case-sensitive) grants 2 shards.
	var shard_gain := 2 if String(enemy["name"]).contains("Warden") else 0
	hero["shards"] = int(hero["shards"]) + shard_gain

	inventory[enemy["drop"]] = int(inventory.get(enemy["drop"], 0)) + 1
	var bonus_dropped := String(enemy["bonus_drop"]) != "" and _roll() < float(enemy["bonus_drop_chance"]) # BattleEngine.kt:74
	if bonus_dropped:
		inventory[enemy["bonus_drop"]] = int(inventory.get(enemy["bonus_drop"], 0)) + 1
		_push_log("Rare loot found: %s!" % enemy["bonus_drop"])

	var enemy_name := String(enemy["name"])
	if enemy_name.begins_with("Story:"):
		story_chapter = mini(story_chapter + 1, 2) # BattleEngine.kt:79-81
		_push_log("Story chapter %d complete!" % story_chapter)
	if is_boss and enemy_name.to_lower().contains("frost"):
		inventory["Frost Crystal"] = int(inventory.get("Frost Crystal", 0)) + 1
		_push_log("Bonus boss drop: Frost Crystal.")
	if is_boss and enemy_name.to_lower().contains("storm"):
		inventory["Storm Essence"] = int(inventory.get("Storm Essence", 0)) + 1
		_push_log("Bonus boss drop: Storm Essence.")
	if enemy["drop"] == "Obsidian Shard":
		# Stacks with the Warden-name shards: Obsidian Warden yields 3 total.
		hero["shards"] = int(hero["shards"]) + 1
		shard_gain += 1

	_update_quest_progress(bonus_dropped)
	_push_log("%s defeated! +%d Gold, +%d XP, found %s." % [enemy_name, gold_gain, xp_gain, enemy["drop"]]) # BattleEngine.kt:104

	# Level-ups (BattleEngine.kt:106-112): threshold = level * 40, looped.
	# QUIRK preserved: hp is set to the NEW maxHp — a full heal on level-up.
	var level_ups: Array = []
	while int(hero["xp"]) >= int(hero["level"]) * 40:
		var threshold := int(hero["level"]) * 40
		hero["level"] = int(hero["level"]) + 1
		hero["xp"] = int(hero["xp"]) - threshold
		hero["max_hp"] = int(hero["max_hp"]) + 15
		hero["hp"] = int(hero["max_hp"])
		hero["attack"] = int(hero["attack"]) + 3
		hero["defense"] = int(hero["defense"]) + 1
		hero["skill_points"] = int(hero["skill_points"]) + 1
		_push_log("LEVEL UP! Level %d — your stats increased." % int(hero["level"]))
		level_ups.append({"level": hero["level"], "max_hp": hero["max_hp"], "attack": hero["attack"], "defense": hero["defense"]})

	if is_boss:
		bosses_defeated += 1
		last_boss_defeated_area = current_area # v4 coordinator flag
	enemy_burn_turns = 0 # BattleEngine.kt:113
	enemy_turn_count = 0
	_battle_over = true
	_victory = true
	_commit_round()
	events.append({"type": "victory", "gold": gold_gain, "xp": xp_gain, "shards": shard_gain,
		"drop": enemy["drop"], "bonus_drop": enemy["bonus_drop"] if bonus_dropped else "",
		"is_boss": is_boss, "area": current_area,
		"level_ups": level_ups, "hero": hero.duplicate()})
	for level_up in level_ups:
		var level_event := {"type": "level_up"}
		level_event.merge(level_up)
		events.append(level_event)
	return events


## Quest progress on victory — BattleEngine.kt:91-102. Progress counts once
## the prerequisite is COMPLETE (progress >= goal), even before claiming.
func _update_quest_progress(bonus_dropped: bool) -> void:
	var is_boss := bool(enemy["is_boss"])
	var enemy_name := String(enemy["name"])
	# Kotlin's map() reads prerequisites from the PRE-victory quest list
	# (BattleEngine.kt:91-102): a prerequisite completed by this very
	# victory does not unlock its dependent until the next victory.
	var before: Array = []
	for quest in quests:
		before.append(quest.duplicate())
	for quest in quests:
		var branch := String(quest["branch"])
		var active := branch == "" or branch == selected_branch
		var prerequisite := String(quest["prerequisite"])
		var prerequisite_done := prerequisite == ""
		if not prerequisite_done:
			for other in before:
				if other["id"] == prerequisite and (bool(other["claimed"]) or int(other["progress"]) >= int(other["goal"])):
					prerequisite_done = true
					break
		var counts: bool = not bool(quest["claimed"]) and active and quest["id"] != "supply_run" \
			and (quest["id"] != "boss_slayer" or is_boss) \
			and (quest["id"] != "elite_breaker" or is_boss or enemy_name.contains("Elite")) \
			and (quest["id"] != "story_beacon" or enemy_name.contains("Story: Beacon")) \
			and (quest["id"] != "story_gate" or enemy_name.contains("Story: Gate")) \
			and (quest["id"] != "relic_hunter" or (enemy["bonus_drop"] == "Ancient Rune" and bonus_dropped)) \
			and prerequisite_done
		if counts:
			quest["progress"] = mini(int(quest["progress"]) + 1, int(quest["goal"]))


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _push_log(message: String) -> void:
	_log_lines.append(message)
	while _log_lines.size() > LOG_CAP: # takeLast(8), BattleEngine.kt:6
		_log_lines.pop_front()


func _rejected(reason: String, message: String, extra: Dictionary = {}) -> Dictionary:
	_push_log(message) # Kotlin rejects only append to the log (BattleEngine.kt:6)
	var event := {"type": "rejected", "reason": reason, "message": message}
	event.merge(extra)
	return event


func _emit_all(events: Array) -> Array:
	for event in events:
		if not event.has("kind"):
			event["kind"] = _scene_kind(event)
		battle_event.emit(event)
	return events


## Maps logic event types to the battle scene's animation kinds
## (battle.gd _play_events). Events keep both "type" (logic/tests)
## and "kind" (scene animation hooks).
func _scene_kind(event: Dictionary) -> String:
	match String(event.get("type", "")):
		"player_strike":
			return "hero_fireburst" if event.get("label", "") == "Fireburst" else "hero_strike"
		"guard":
			return "hero_defend"
		"evade_ready":
			return "hero_evade"
		"potion":
			return "hero_potion"
		"enemy_strike":
			return "enemy_miss" if bool(event.get("dodged", false)) else "enemy_strike"
		"burn":
			return "burn_tick"
		"boss_enrage":
			return "boss_enrage"
		"victory":
			return "enemy_died"
		"defeat":
			return "hero_died"
		"level_up":
			return "level_up"
	return String(event.get("type", ""))


## Read-only snapshot for scene/UI binding.
func snapshot() -> Dictionary:
	return {
		"hero": hero.duplicate(), "enemy": enemy.duplicate(),
		"battle_log": battle_log(), "battle_over": _battle_over, "victory": _victory,
		"awaiting_enemy_turn": _awaiting_enemy_turn,
		"quick_strike_cooldown": quick_cd, "fireburst_cooldown": fire_cd,
		"evade_cooldown": evade_cd, "enemy_burn_turns": enemy_burn_turns,
		"hero_chill_turns": hero_chill_turns, "hero_shock_turns": hero_shock_turns,
		"critical_chance": critical_chance, "dodge_chance": dodge_chance,
		"current_area": current_area, "bosses_defeated": bosses_defeated, "story_chapter": story_chapter,
		"last_boss_defeated_area": last_boss_defeated_area,
		"boss_enraged": is_boss_enraged(), "boss_phase": boss_phase(),
	}


## UI enable rules from MainActivity.kt BattlePanel (:136-142), for the scene:
## skills usable when cooldown <= 1; potion when potions > 0 and hp < max_hp.
func can_use_quick_strike() -> bool:
	return not _battle_over and quick_cd <= 1


func can_use_fireburst() -> bool:
	return not _battle_over and fire_cd <= 1


func can_use_evade() -> bool:
	return not _battle_over and evade_cd <= 1


func can_use_potion() -> bool:
	return not _battle_over and int(hero["potions"]) > 0 and int(hero["hp"]) < int(hero["max_hp"])


# ---------------------------------------------------------------------------
# Scene accessors (battle.gd contract)
# ---------------------------------------------------------------------------

func battle_over() -> bool:
	return _battle_over


func victory() -> bool:
	return _victory


func battle_log() -> Array:
	return _log_lines.duplicate()


func hero_name() -> String:
	return String(hero["name"])


func hero_hp() -> int:
	return int(hero["hp"])


func hero_max_hp() -> int:
	return int(hero["max_hp"])


func hero_level() -> int:
	return int(hero["level"])


func hero_potions() -> int:
	return int(hero["potions"])


func hero_gold() -> int:
	return int(hero["gold"])


func hero_gems() -> int:
	return int(hero["gems"])


func enemy_name() -> String:
	return String(enemy["name"])


func enemy_hp() -> int:
	return int(enemy["hp"])


func enemy_max_hp() -> int:
	return int(enemy["max_hp"])


## Raw Kotlin cooldown values: skill usable when <= 1; the Android UI
## displays (cooldown - 1) as turns remaining (MainActivity.kt:137).
func quick_cooldown() -> int:
	return quick_cd


func fireburst_cooldown() -> int:
	return fire_cd


func evade_cooldown() -> int:
	return evade_cd


## Test/scene setup helper: mark the current battle finished without
## running the victory/defeat pipeline (e.g. to stage a boss challenge).
func set_battle_over(value: bool) -> void:
	_battle_over = value
	_clear_pending()
