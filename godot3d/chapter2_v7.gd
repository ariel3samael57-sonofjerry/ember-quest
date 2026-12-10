extends RefCounted
class_name Chapter2V7

## Ember Quest v7 — CHAPTER 2: "The Shattered Crown" (pure data + static
## helpers, no scenes/UI). Companion to game_logic.gd (battle), story_v5.gd
## (Chapter 1 story/quests) and areas_ch2_v7.gd (Chapter 2 stages).
##
## Chapter 2 opens after the Obsidian Citadel boss falls (Chapter 1 finale).
## Beyond the Citadel lie three new lands — Sunken Harbor, Ashen Library and
## Starfall Summit — holding the three lost gems of the Shattered Crown.
## Along the way Ash rescues the Ember Fox, who joins as a companion.
##
## ---------------------------------------------------------------------------
## COORDINATOR API (wire against this; internals below may change)
## ---------------------------------------------------------------------------
## Gating:
##   if Chapter2V7.chapter2_unlocked(bosses_cleared):  # citadel cleared
##       # offer AREAS_CH2 on the map; Chapter 1 areas stay available.
##   # bosses_cleared shape: {area_id: bool} or {quest_id: bool} — either
##   # "citadel" or "citadel_boss" truthy (bool true or int > 0) unlocks.
##
## Battle setup for a Chapter 2 area:
##   var def := Chapter2V7.area_def(area_id)          # AREAS-shaped + extras
##   var roster := Chapter2V7.families_for_area(area_id)  # 3 family ids
##   var fam := Chapter2V7.family_by_id(roster[i])    # ENEMY_FAMILIES-shaped
##   #   + "area", "asset", "restyle", "target_height" for the 3D scene.
##   var boss_id := Chapter2V7.boss_for_area(area_id) # "boss_tide"|"boss_star"
##   var boss := Chapter2V7.boss_def(boss_id)         # BOSS_MODELS-shaped
##   #   + "id", "name", "drop", "move_name" (signature move, nova slot).
##   # HP scaling reuses GameLogic's formula: hp = base_hp + enemy_scale * 8.
##
## Quests (same field shape and chain rules as story_v5 AREA_QUESTS —
## hunt -> collect_shards -> boss; chain gating is the coordinator's /
## StoryV5-style state machine's job, this file only supplies the data):
##   for quest in Chapter2V7.quests_for_area(area_id): ...
##   # harbor_boss carries "unlocks_companion": "ember_fox" — on completion
##   # (claim), grant the Ember Fox companion (rescued in harbor_collect).
##
## Story / dialogue / music:
##   Chapter2V7.INTRO_PANELS        # show once on first Chapter 2 entry
##   Chapter2V7.ENDING_CH2          # show when summit_boss completes
##   Chapter2V7.CREDITS_LINES_CH2   # append after StoryV5.CREDITS_LINES
##   Chapter2V7.merchant_line(area_id, seed) / .boss_taunt(boss_id, seed)
##   Chapter2V7.music_key_for_area(area_id)  # "music_harbor" etc. (track
##   # keys for music_v5-style lookup; audio files are a later asset pass)
##
## Naming rule: no Chapter 2 family name starts with its area's prefix word
## (Sunken / Ashen / Starfall), so GameLogic-style name prefixing can never
## produce a doubled prefix ("Starfall Starfall ..."). Enforced by tests.

const CHAPTER := 2
const CHAPTER_TITLE := "Chapter 2: The Shattered Crown"
const COMPANION_ID := "ember_fox"
const COMPANION_NAME := "Ember Fox"

# Area ids in Chapter 2 travel order.
const AREA_ORDER_CH2 := ["harbor", "library", "summit"]
const AREA_PREFIXES := {"harbor": "Sunken", "library": "Ashen", "summit": "Starfall"}

# ---------------------------------------------------------------------------
# Areas — fields match game_logic.gd AREAS (id, name, subtitle,
# unlock_victories, enemy_scale) plus chapter / recommended_level.
# enemy_scale continues Chapter 1's ladder (citadel 7 -> 9 / 11 / 13);
# unlock_victories continue past citadel's 13.
# ---------------------------------------------------------------------------
const AREAS_CH2 := [
	{"id": "harbor", "name": "Sunken Harbor", "subtitle": "Drowned docks where the tide keeps its secrets.", "unlock_victories": 20, "enemy_scale": 9, "chapter": 2, "recommended_level": 12},
	{"id": "library", "name": "Ashen Library", "subtitle": "Dusty halls of whispering pages and living ink.", "unlock_victories": 26, "enemy_scale": 11, "chapter": 2, "recommended_level": 14},
	{"id": "summit", "name": "Starfall Summit", "subtitle": "A high peak where fallen stars still glow.", "unlock_victories": 33, "enemy_scale": 13, "chapter": 2, "recommended_level": 16},
]

# ---------------------------------------------------------------------------
# Enemy families — fields match game_logic.gd ENEMY_FAMILIES (id, cycle -1 =
# roster-only, name, drop, base_hp, bonus_drop, bonus_drop_chance) plus
# "area", and the FAMILY_MODELS trio ("asset", "restyle", "target_height")
# folded in so the coordinator needs no second lookup. All models are
# existing CC0 assets restyled by palette, as in v4.
# ---------------------------------------------------------------------------
const ENEMIES_CH2 := [
	# --- Sunken Harbor (enemy_scale 9) ---
	{"id": "tide_crab", "cycle": -1, "name": "Tide Crab", "drop": "Barnacle Shell", "base_hp": 58, "bonus_drop": "Tide Pearl", "bonus_drop_chance": 0.16,
		"area": "harbor", "asset": "res://assets/spider.glb", "restyle": "tide: teal barnacle-crusted shell, seaweed tufts, pearl-white claw tips", "target_height": 1.1},
	{"id": "harbor_wraith", "cycle": -1, "name": "Harbor Wraith", "drop": "Drowned Lantern", "base_hp": 62, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.16,
		"area": "harbor", "asset": "res://assets/warden_mage.glb", "restyle": "drowned: deep teal robe, sea-glass orb, mist trail at the hem", "target_height": 2.1},
	{"id": "pearl_golem", "cycle": -1, "name": "Pearl Golem", "drop": "Pearl Core", "base_hp": 78, "bonus_drop": "Warden Plate", "bonus_drop_chance": 0.14,
		"area": "harbor", "asset": "res://assets/golem.glb", "restyle": "pearl: pearl-white polished stone, iridescent pink-teal sheen, shell inlays", "target_height": 2.7},
	# --- Ashen Library (enemy_scale 11) ---
	{"id": "page_wraith", "cycle": -1, "name": "Page Wraith", "drop": "Gilded Page", "base_hp": 64, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.18,
		"area": "library", "asset": "res://assets/warden_mage.glb", "restyle": "parchment: cream parchment robe with faded script trim, amber orb, fluttering page particles", "target_height": 2.1},
	{"id": "ink_imp", "cycle": -1, "name": "Ink Imp", "drop": "Ink Vial", "base_hp": 60, "bonus_drop": "Gilded Page", "bonus_drop_chance": 0.14,
		"area": "library", "asset": "res://assets/imp.glb", "restyle": "ink: ink-black glossy skin, violet sheen, quill-sharp trident", "target_height": 1.15},
	{"id": "tome_sentinel", "cycle": -1, "name": "Tome Sentinel", "drop": "Brass Bookmark", "base_hp": 84, "bonus_drop": "Warden Plate", "bonus_drop_chance": 0.16,
		"area": "library", "asset": "res://assets/sentinel.glb", "restyle": "tome: deep leather-brown armor, gold page-edge trim, amber eye glow", "target_height": 2.4},
	# --- Starfall Summit (enemy_scale 13) ---
	{"id": "comet_sprite", "cycle": -1, "name": "Comet Sprite", "drop": "Comet Tail", "base_hp": 70, "bonus_drop": "Star Dust", "bonus_drop_chance": 0.16,
		"area": "summit", "asset": "res://assets/imp.glb", "restyle": "comet: star-blue skin, white-hot core glow, sparkling tail particles", "target_height": 1.1},
	{"id": "star_wolf", "cycle": -1, "name": "Star Wolf", "drop": "Star Fur", "base_hp": 76, "bonus_drop": "Ancient Rune", "bonus_drop_chance": 0.15,
		"area": "summit", "asset": "res://assets/wolf.glb", "restyle": "starlight: midnight-blue fur with white star specks, silver eyes", "target_height": 1.25},
	{"id": "meteor_golem", "cycle": -1, "name": "Meteor Golem", "drop": "Meteor Heart", "base_hp": 92, "bonus_drop": "Warden Plate", "bonus_drop_chance": 0.18,
		"area": "summit", "asset": "res://assets/golem.glb", "restyle": "meteor: dark meteor iron, glowing orange crater cracks, ember core", "target_height": 2.8},
]

# Per-area rosters (3 families each, ENEMIES_CH2 order).
const AREA_ROSTERS_CH2 := {
	"harbor": ["tide_crab", "harbor_wraith", "pearl_golem"],
	"library": ["page_wraith", "ink_imp", "tome_sentinel"],
	"summit": ["comet_sprite", "star_wolf", "meteor_golem"],
}

# ---------------------------------------------------------------------------
# Bosses — fields match game_logic.gd BOSS_MODELS (asset, restyle,
# scale_mult, target_height) plus id, name, drop and move_name (the
# signature move shown in the boss banner / nova slot).
# Boss assignment: harbor -> boss_tide, library -> boss_star,
# summit -> boss_star (the Starfall Warden guards the crown's last gem;
# the library's star-chart vault is its first stand).
# ---------------------------------------------------------------------------
const BOSSES_CH2 := {
	"boss_tide": {"id": "boss_tide", "name": "Tide Leviathan", "asset": "res://assets/drake_whelp.glb",
		"restyle": "leviathan: deep-sea teal scales, pearl belly, barnacle crest, spray particles",
		"scale_mult": 2.4, "target_height": 3.8, "drop": "Leviathan Pearl", "move_name": "TIDEBREAK"},
	"boss_star": {"id": "boss_star", "name": "Starfall Warden", "asset": "res://assets/warden_mage.glb",
		"restyle": "starfall: midnight robe with star-speck trim, brilliant starlight orb, orbiting spark motes",
		"scale_mult": 1.6, "target_height": 3.4, "drop": "Crown Fragment", "move_name": "STARFALL"},
}

const AREA_BOSS_CH2 := {
	"harbor": "boss_tide",
	"library": "boss_star",
	"summit": "boss_star",
}

# ---------------------------------------------------------------------------
# Quests — exactly 3 per area in chain order hunt -> collect_shards -> boss,
# same field shape as story_v5.gd AREA_QUESTS: id, area, type
# ("hunt" | "collect_shards" | "boss"), target (family id / "ember_shard" /
# "area_boss"), count, reward {gold, gems, potions}, title, flavor.
# Chapter 2 counts: hunt 4, collect 3, boss 1. Rewards continue past the
# Citadel's (300 gold / 10 gems / 2 potions). harbor_boss additionally
# carries "unlocks_companion": completing it grants the Ember Fox rescued
# during harbor_collect.
# ---------------------------------------------------------------------------
const QUESTS_CH2 := {
	"harbor": [
		{"id": "harbor_hunt", "area": "harbor", "type": "hunt", "target": "tide_crab", "count": 4,
			"reward": {"gold": 220, "gems": 0, "potions": 2},
			"title": "Crabs on the Dock",
			"flavor": "Tide Crabs have claimed the drowned docks and snap at every boot. Gently bonk 4 of them back into the shallows."},
		{"id": "harbor_collect", "area": "harbor", "type": "collect_shards", "target": "ember_shard", "count": 3,
			"reward": {"gold": 260, "gems": 8, "potions": 0},
			"title": "A Fox in the Tide",
			"flavor": "Gather 3 ember shards from harbor victories to light the drowned lanterns — a small Ember Fox is trapped on the far pier, and your light will show it the way home."},
		{"id": "harbor_boss", "area": "harbor", "type": "boss", "target": "area_boss", "count": 1,
			"reward": {"gold": 380, "gems": 12, "potions": 2},
			"title": "The Tide Leviathan",
			"flavor": "The Tide Leviathan circles the sunken bell tower, guarding the crown's first gem. Defeat it, and the rescued Ember Fox will join your adventure as a companion!",
			"unlocks_companion": "ember_fox"},
	],
	"library": [
		{"id": "library_hunt", "area": "library", "type": "hunt", "target": "page_wraith", "count": 4,
			"reward": {"gold": 280, "gems": 0, "potions": 2},
			"title": "Whispering Pages",
			"flavor": "Page Wraiths flutter between the shelves, shuffling every book out of order. Settle 4 of them so the library can rest."},
		{"id": "library_collect", "area": "library", "type": "collect_shards", "target": "ember_shard", "count": 3,
			"reward": {"gold": 320, "gems": 9, "potions": 0},
			"title": "Reading by Emberlight",
			"flavor": "Collect 3 ember shards from library victories. Their warm glow will reveal the star-chart hidden in the oldest atlas."},
		{"id": "library_boss", "area": "library", "type": "boss", "target": "area_boss", "count": 1,
			"reward": {"gold": 450, "gems": 14, "potions": 2},
			"title": "Warden of the Vault",
			"flavor": "The Starfall Warden guards the crown's second gem in the star-chart vault. Defeat it to claim the gem and the road to the summit."},
	],
	"summit": [
		{"id": "summit_hunt", "area": "summit", "type": "hunt", "target": "comet_sprite", "count": 4,
			"reward": {"gold": 340, "gems": 0, "potions": 2},
			"title": "Sprites on the Wind",
			"flavor": "Comet Sprites zip around the summit cairns, giggling and scattering the trail stars. Calm 4 of them so the path stays lit."},
		{"id": "summit_collect", "area": "summit", "type": "collect_shards", "target": "ember_shard", "count": 3,
			"reward": {"gold": 390, "gems": 10, "potions": 1},
			"title": "Sparks Among Stars",
			"flavor": "Gather 3 ember shards from summit victories. Held high, they will answer the fallen stars and show where the last gem sleeps."},
		{"id": "summit_boss", "area": "summit", "type": "boss", "target": "area_boss", "count": 1,
			"reward": {"gold": 550, "gems": 16, "potions": 3},
			"title": "The Last Gem",
			"flavor": "At the very top, the Starfall Warden makes its final stand over the crown's last gem. Defeat it, and the Shattered Crown can be made whole again."},
	],
}

# ---------------------------------------------------------------------------
# Chapter 2 intro — 3 panels. "icon" is a text hint for the coordinator's
# medallion, matching story_v5.gd INTRO_PANELS.
# ---------------------------------------------------------------------------
const INTRO_PANELS := [
	{
		"title": "Beyond the Citadel",
		"body": "The Ember Heart glowed warm and bright again — but on the far shore beyond the Citadel, Ash found an old harbor bell half-sunk in the tide, still ringing softly all by itself. Something out there was asking for help.",
		"icon": "bell",
	},
	{
		"title": "The Shattered Crown",
		"body": "Long ago, the Ember Crown kept the lands beyond the Citadel safe: its three gems watched over the harbor tides, the library's star-charts, and the falling stars. When it broke, folk named it the Shattered Crown, its gems scattered — and the roads went wild and grumpy once more.",
		"icon": "crown",
	},
	{
		"title": "Three New Roads",
		"body": "From the Sunken Harbor to the Ashen Library and up the Starfall Summit, each land holds one lost gem. Ash lifted the lantern, and somewhere on the drowned docks a little fox yipped for help. Chapter 2 begins now!",
		"icon": "map",
	},
]

# Two-line flavour shown when entering a Chapter 2 area.
const AREA_INTROS_CH2 := {
	"harbor": "Teal water laps at drowned docks under drifting mist. Tide Crabs click their claws, and a small fox watches from the far pier.",
	"library": "Amber dust motes drift between towering shelves. Pages whisper as they turn themselves, and ink glistens where no pen has been.",
	"summit": "Deep blue night wraps the highest peak. Fallen stars glow in the snow, and new ones streak down to join them.",
}

# ---------------------------------------------------------------------------
# Ending + credits
# ---------------------------------------------------------------------------
const ENDING_CH2 := {
	"title": "The Crown Made Whole",
	"body": "With the third gem set in place, the Ember Crown shone like a small sunrise. Its light rolled down the Starfall Summit, through the Ashen Library's quiet halls, and across the Sunken Harbor — and everywhere it touched, the tides calmed, the pages settled, and the stars fell gentle and slow. Ash hung the Crown above the harbor bell, where its glow could guide every traveller home. And at Ash's side, tail wagging, trotted the Ember Fox — proof that every rescue, however small, can change the whole story. Thank you for playing Chapter 2 of Ember Quest!",
	"icon": "crown",
}

# Append after StoryV5.CREDITS_LINES when Chapter 2 content is present.
const CREDITS_LINES_CH2 := [
	"",
	"CHAPTER 2: THE SHATTERED CROWN",
	"Sunken Harbor, Ashen Library, and Starfall Summit — and one very brave Ember Fox.",
	"Chapter 2 creatures are palette restyles of the same CC0 models credited above; no new model packs were added.",
	"The adventure continues — thank you for playing!",
]

# ---------------------------------------------------------------------------
# Merchant dialogue — 4 rotating lines per Chapter 2 area.
# ---------------------------------------------------------------------------
const MERCHANT_LINES_CH2 := {
	"harbor": [
		"Welcome to the Sunken Harbor! Mind the puddles — half of them are the sea saying hello.",
		"Tide Crab shells make fine soup bowls. I sell the potions to go in them.",
		"That little fox on the pier watches you, knight. Foxes know a kind heart when they see one.",
		"The Leviathan out there guards something shiny. Shiny things and I have an understanding: I admire them from here.",
	],
	"library": [
		"Shhh — welcome! The books nap at noon, but my prices are wide awake.",
		"Page Wraiths keep reshelving my stock by color. Honestly? It looks rather nice.",
		"An ember shard makes the finest reading light. I accept gems, gold, and good stories.",
		"The Warden in the vault has read every book here twice. It still cannot resist a bargain.",
	],
	"summit": [
		"Come in out of the starfall! The kettle is on and the roof only leaks starlight.",
		"Comet Sprites trade me Star Dust for hot cocoa. A fair deal, I say.",
		"Your lantern and the fallen stars — the summit has never been brighter, knight.",
		"The Warden makes its stand at the very top. Take an elixir; the view alone is worth the climb.",
	],
}

# ---------------------------------------------------------------------------
# Boss taunts — 3 per Chapter 2 boss. Kid-safe bluster, no cruelty.
# ---------------------------------------------------------------------------
const BOSS_TAUNTS_CH2 := {
	"boss_tide": [
		"THE TIDE ANSWERS TO ME! Mind the splash zone, little knight — I make excellent waves!",
		"A hundred storms I have weathered! Your lantern is brave, but my bell tower is braver!",
		"Come closer and feel the TIDEBREAK! ...That is my signature move. I practiced the name all winter.",
	],
	"boss_star": [
		"I HAVE COUNTED EVERY STAR IN THE SKY! You are star number... hmm. You are a new one. How exciting!",
		"The Crown's gems are under MY guard! Step forward, knight, and be measured against the heavens!",
		"BEHOLD — STARFALL! It is my signature move, and also, coincidentally, the weather. I plan nothing. It just happens.",
	],
}

# ---------------------------------------------------------------------------
# Music — track keys per area (music_v5.gd TRACK_PATHS-style keys; the
# coordinator maps keys to audio files when the Chapter 2 tracks land).
# ---------------------------------------------------------------------------
const MUSIC_CH2 := {
	"harbor": "music_harbor",
	"library": "music_library",
	"summit": "music_summit",
}

# ---------------------------------------------------------------------------
# Helpers (pure; inputs are never mutated, returned dicts/arrays are copies)
# ---------------------------------------------------------------------------

## True once the Obsidian Citadel boss is cleared — the Chapter 2 gate.
## bosses_cleared may be keyed by area id ("citadel") or by Chapter 1 boss
## quest id ("citadel_boss"); a value counts as cleared when it is bool
## true or an int/float greater than 0.
static func chapter2_unlocked(bosses_cleared: Dictionary) -> bool:
	for key in ["citadel", "citadel_boss"]:
		var value: Variant = bosses_cleared.get(key, false)
		if value is bool and bool(value):
			return true
		if (value is int or value is float) and float(value) > 0.0:
			return true
	return false


static func is_chapter2_area(area_id: String) -> bool:
	return AREA_ORDER_CH2.has(area_id.strip_edges().to_lower())


## AREAS-shaped definition for a Chapter 2 area (copy); {} when unknown.
static func area_def(area_id: String) -> Dictionary:
	var id := area_id.strip_edges().to_lower()
	for area in AREAS_CH2:
		if String(area["id"]) == id:
			return (area as Dictionary).duplicate(true)
	return {}


static func area_name(area_id: String) -> String:
	var def := area_def(area_id)
	return String(def.get("name", "Sunken Harbor"))


static func area_intro(area_id: String) -> String:
	return String(AREA_INTROS_CH2.get(area_id.strip_edges().to_lower(), ""))


## The 3 enemy family ids rostered in a Chapter 2 area ([] when unknown).
static func families_for_area(area_id: String) -> Array:
	var roster: Array = AREA_ROSTERS_CH2.get(area_id.strip_edges().to_lower(), [])
	return roster.duplicate()


## ENEMIES_CH2 entry (copy) for a family id; {} when unknown.
static func family_by_id(family_id: String) -> Dictionary:
	for family in ENEMIES_CH2:
		if String(family["id"]) == family_id:
			return (family as Dictionary).duplicate(true)
	return {}


## Boss kind id guarding a Chapter 2 area ("" when unknown).
## harbor -> boss_tide, library -> boss_star, summit -> boss_star.
static func boss_for_area(area_id: String) -> String:
	return String(AREA_BOSS_CH2.get(area_id.strip_edges().to_lower(), ""))


## BOSSES_CH2 entry (copy) for a boss kind id; {} when unknown.
static func boss_def(boss_id: String) -> Dictionary:
	var def: Dictionary = BOSSES_CH2.get(boss_id, {})
	return def.duplicate(true)


## The area's 3 quests in chain order hunt -> collect_shards -> boss
## (deep copies; [] when the area is unknown).
static func quests_for_area(area_id: String) -> Array:
	var id := area_id.strip_edges().to_lower()
	if not QUESTS_CH2.has(id):
		return []
	return (QUESTS_CH2[id] as Array).duplicate(true)


## Chain position of a Chapter 2 quest within its area (0 hunt, 1 collect,
## 2 boss); -1 when the quest id is not a Chapter 2 quest.
static func quest_chain_index(quest_id: String) -> int:
	for area_id in AREA_ORDER_CH2:
		var chain: Array = QUESTS_CH2[area_id]
		for i in chain.size():
			if String(chain[i]["id"]) == quest_id:
				return i
	return -1


## Music track key for a Chapter 2 area ("" when unknown).
static func music_key_for_area(area_id: String) -> String:
	return String(MUSIC_CH2.get(area_id.strip_edges().to_lower(), ""))


## Merchant line for a Chapter 2 area; seed rotates without immediate
## repeats (same coprime-stride picker as story_v5.gd).
static func merchant_line(area_id: String, seed: int) -> String:
	var pool: Array = MERCHANT_LINES_CH2.get(area_id.strip_edges().to_lower(), [])
	if pool.is_empty():
		return ""
	return String(pool[_pick_index(seed, pool.size(), 3)])


## Taunt for a Chapter 2 boss kind id; seed rotates without repeats.
static func boss_taunt(boss_id: String, seed: int) -> String:
	var pool: Array = BOSS_TAUNTS_CH2.get(boss_id, [])
	if pool.is_empty():
		return ""
	return String(pool[_pick_index(seed, pool.size(), 2)])


## Index = (seed * stride + seed / size) mod size (story_v5.gd picker):
## consecutive seeds never land on the same line for our pool sizes.
static func _pick_index(seed: int, size: int, stride: int) -> int:
	if size <= 1:
		return 0
	var s := posmod(seed, size * 1024)
	return posmod(s * stride + (s / size) * 2, size)
