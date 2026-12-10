extends RefCounted
class_name CraftingV7

## Ember Quest v7 — CRAFTING + FORGE (pure logic, no scenes/UI).
## Companion to game_logic.gd (battle/hero), progression.gd (unlocks/shop)
## and story_v5.gd (quests). This file adds the forge: victory material
## drops, sword forging (+1..+5), armor tiers (1..4), and two consumables
## (Greater Potion, Revive Feather). It never touches the scene tree; the
## coordinator owns a crafting state Dictionary and calls these helpers at
## the hooks listed below.
##
## ---------------------------------------------------------------------------
## COORDINATOR API (wire against this; internals below may change)
## ---------------------------------------------------------------------------
## State (JSON-safe; nest it under a "crafting" key in the save file):
##   var crafting: Dictionary = CraftingV7.default_state()
##   crafting = CraftingV7.normalize_state(loaded.get("crafting", {}))  # load
##   # state shape:
##   #   {sword_plus: int 0..5, armor_tier: int 0..4,
##   #    materials: {frost_crystal, star_iron, harbor_pearl} counts,
##   #    greater_potions: int, revive_feathers: int}
##   # Ember Shards are NOT in this state: they live in hero["shards"]
##   # (GameLogic hero), and every helper reads/writes them there.
##
## Battle victory (battle.gd victory tally):
##   var drop := CraftingV7.roll_drop(area_id, is_boss, rng)
##   # drop: {material, amount, secondary_material, secondary_amount}
##   # amount 0 = no drop. Grant it with:
##   var granted := CraftingV7.grant_drop(crafting, logic.hero, drop)
##   crafting = granted["state"]; logic.hero = granted["hero"]
##
## Forge / crafting screen:
##   for line in CraftingV7.recipe_lines(crafting, hero): add_row(line)
##   var check := CraftingV7.can_craft(crafting, hero, "sword")
##   if check["ok"]:
##       var res := CraftingV7.craft(crafting, hero, "sword")
##       crafting = res["state"]; hero = res["hero"]
##       spawn_sparks(CraftingV7.forge_spark_color("sword"))
##       show_message(res["message"])
##   # recipe_id is one of RECIPE_IDS: "sword" | "armor" |
##   # "greater_potion" | "revive_feather". craft() never mutates its
##   # inputs; on failure it returns copies equal to the normalized inputs.
##   # Cape tint for the hero model: CraftingV7.armor_tint(crafting["armor_tier"])
##
## Battle consumables (these two DO mutate the passed dictionaries in
## place, GameLogic-hero style, and also return them under "state"/"hero"):
##   var res := CraftingV7.use_greater_potion(crafting, hero)  # heals 90
##   var rev := CraftingV7.try_revive(crafting, hero)  # on defeat, before
##   if rev["revived"]: continue_battle()  # the defeat flow runs
##
## DROP RULES: a normal victory drops 1 of the area material with 45%
## chance. A boss victory always drops 2-3 of the area material, and
## Citadel/Summit bosses additionally have a 30% chance of 1 secondary
## material (Citadel -> Star Iron — the Citadel's star-iron chance;
## Summit -> Ember Shard, the paired summit/citadel material). All rolls
## go through the caller's RandomNumberGenerator, so a seeded rng makes
## drops fully deterministic.
##
## FORGE RULES: each sword + grants +4 attack (max +5, +20 total) and
## renames the weapon "<base> +N" (base = current weapon name with any
## trailing " +N" stripped). Each armor tier grants +2 defense (applied
## cumulatively on craft) and renames the armor. Costs are gold + one
## material; a failed craft (maxed / cannot afford) changes nothing.

# ---------------------------------------------------------------------------
# Materials + areas
# ---------------------------------------------------------------------------

const MATERIALS := {
	"ember_shard": {"name": "Ember Shard", "icon": "◆"},
	"frost_crystal": {"name": "Frost Crystal"},
	"star_iron": {"name": "Star Iron"},
	"harbor_pearl": {"name": "Harbor Pearl"},
}

## Primary drop material per area. "peak" is the progression.gd alias of
## "ridge" and maps the same way. Citadel's extra Star Iron chance is the
## boss secondary roll (see roll_drop).
const AREA_MATERIAL := {
	"glade": "ember_shard",
	"caves": "ember_shard",
	"ridge": "ember_shard",
	"peak": "ember_shard",
	"citadel": "ember_shard",
	"library": "ember_shard",
	"frost": "frost_crystal",
	"harbor": "harbor_pearl",
	"summit": "star_iron",
}

const NORMAL_DROP_CHANCE := 0.45
const BOSS_SECONDARY_CHANCE := 0.30
## Bosses in these areas roll the secondary-material chance; the secondary
## material is the paired summit/citadel material (never the primary).
const SECONDARY_MATERIAL := {
	"citadel": "star_iron",
	"summit": "ember_shard",
}

# ---------------------------------------------------------------------------
# Recipes
# ---------------------------------------------------------------------------

const RECIPE_IDS := ["sword", "armor", "greater_potion", "revive_feather"]

const MAX_SWORD_PLUS := 5
const SWORD_ATK_BONUS := 4
const SWORD_GOLD := [30, 60, 110, 180, 280]
const SWORD_MATERIALS := [
	{"material": "ember_shard", "count": 2}, # +1
	{"material": "ember_shard", "count": 3}, # +2
	{"material": "frost_crystal", "count": 2}, # +3
	{"material": "harbor_pearl", "count": 2}, # +4
	{"material": "star_iron", "count": 3}, # +5
]

const MAX_ARMOR_TIER := 4
const ARMOR_DEF_BONUS := 2
const ARMOR_NAMES := ["Emberweave Armor", "Frostguard Plate", "Pearlguard Armor", "Starforged Armor"]
const ARMOR_GOLD := [50, 100, 170, 260]
const ARMOR_MATERIALS := [
	{"material": "ember_shard", "count": 3}, # tier 1
	{"material": "frost_crystal", "count": 3}, # tier 2
	{"material": "harbor_pearl", "count": 3}, # tier 3
	{"material": "star_iron", "count": 3}, # tier 4
]

const GREATER_POTION_HEAL := 90
const GREATER_POTION_GOLD := 25
const GREATER_POTION_MATERIAL := "ember_shard"
const GREATER_POTION_MATERIAL_COUNT := 1

const REVIVE_FEATHER_GOLD := 80
const REVIVE_FEATHER_MATERIAL := "star_iron"
const REVIVE_FEATHER_MATERIAL_COUNT := 1
const REVIVE_HP_FRACTION := 0.5


# ---------------------------------------------------------------------------
# Areas / materials
# ---------------------------------------------------------------------------

static func normalize_area_id(area_id: String) -> String:
	return area_id.strip_edges().to_lower()


## Primary drop material for an area; unknown areas fall back to Ember Shard.
static func material_for_area(area_id: String) -> String:
	return String(AREA_MATERIAL.get(normalize_area_id(area_id), "ember_shard"))


static func material_name(mat_id: String) -> String:
	var entry: Dictionary = MATERIALS.get(mat_id, {})
	return String(entry.get("name", mat_id))


## Roll a victory drop. Returns {material, amount, secondary_material,
## secondary_amount}: amount 0 (and secondary_amount 0) means no drop.
## Normal victory: 45% chance of 1 primary material. Boss victory:
## guaranteed 2-3 primary, plus a 30% secondary roll in Citadel/Summit.
## Deterministic for a given rng seed. A null rng rolls unseeded.
static func roll_drop(area_id: String, is_boss: bool, rng: RandomNumberGenerator) -> Dictionary:
	var roller := rng
	if roller == null:
		roller = RandomNumberGenerator.new()
		roller.randomize()
	var area := normalize_area_id(area_id)
	var primary := material_for_area(area)
	var result := {
		"material": primary, "amount": 0,
		"secondary_material": "", "secondary_amount": 0,
	}
	if is_boss:
		result["amount"] = roller.randi_range(2, 3)
		if SECONDARY_MATERIAL.has(area) and roller.randf() < BOSS_SECONDARY_CHANCE:
			result["secondary_material"] = String(SECONDARY_MATERIAL[area])
			result["secondary_amount"] = 1
	elif roller.randf() < NORMAL_DROP_CHANCE:
		result["amount"] = 1
	return result


# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------

static func default_state() -> Dictionary:
	return {
		"sword_plus": 0,
		"armor_tier": 0,
		"materials": {"frost_crystal": 0, "star_iron": 0, "harbor_pearl": 0},
		"greater_potions": 0,
		"revive_feathers": 0,
	}


## Clean any loaded crafting dict (JSON floats, missing keys, junk) into
## the v7 state shape: sword_plus clamped 0..5, armor_tier 0..4, every
## count clamped >= 0. Unknown keys/materials are dropped.
static func normalize_state(raw: Variant) -> Dictionary:
	var state := default_state()
	if not (raw is Dictionary):
		return state
	var data: Dictionary = raw
	state["sword_plus"] = clampi(int(data.get("sword_plus", 0)), 0, MAX_SWORD_PLUS)
	state["armor_tier"] = clampi(int(data.get("armor_tier", 0)), 0, MAX_ARMOR_TIER)
	state["greater_potions"] = maxi(int(data.get("greater_potions", 0)), 0)
	state["revive_feathers"] = maxi(int(data.get("revive_feathers", 0)), 0)
	var raw_materials: Variant = data.get("materials", {})
	if raw_materials is Dictionary:
		for mat_id in state["materials"]:
			state["materials"][mat_id] = maxi(int(raw_materials.get(mat_id, 0)), 0)
	return state


## Owned count of a material. Ember Shards read hero["shards"]; the rest
## read state["materials"]. Unknown material ids count as 0.
static func material_count(state: Dictionary, hero: Dictionary, mat_id: String) -> int:
	if mat_id == "ember_shard":
		return maxi(int(hero.get("shards", 0)), 0)
	if not MATERIALS.has(mat_id):
		return 0
	var clean := normalize_state(state)
	return int(clean["materials"].get(mat_id, 0))


## Add materials (e.g. a granted drop). Pure: returns {state, hero} copies
## with the count applied — Ember Shards land in hero["shards"]. Unknown
## material ids and non-positive amounts are no-ops.
static func add_material(state: Dictionary, hero: Dictionary, mat_id: String, amount: int) -> Dictionary:
	var out_state := normalize_state(state)
	var out_hero := hero.duplicate(true)
	var gain := maxi(amount, 0)
	if gain > 0 and MATERIALS.has(mat_id):
		if mat_id == "ember_shard":
			out_hero["shards"] = maxi(int(out_hero.get("shards", 0)), 0) + gain
		else:
			out_state["materials"][mat_id] = int(out_state["materials"][mat_id]) + gain
	return {"state": out_state, "hero": out_hero}


## Grant a roll_drop() result (primary + any secondary). Pure: returns
## {state, hero} copies. A zero-amount drop changes nothing.
static func grant_drop(state: Dictionary, hero: Dictionary, drop: Dictionary) -> Dictionary:
	var granted := add_material(state, hero, String(drop.get("material", "")), int(drop.get("amount", 0)))
	granted = add_material(granted["state"], granted["hero"],
		String(drop.get("secondary_material", "")), int(drop.get("secondary_amount", 0)))
	return granted


# ---------------------------------------------------------------------------
# Recipe lookup
# ---------------------------------------------------------------------------

## Sword forge recipe for reaching +next_plus (1..5); {} out of range.
## Returns {gold, material, count, atk_bonus, name, plus}.
static func sword_recipe(next_plus: int) -> Dictionary:
	if next_plus < 1 or next_plus > MAX_SWORD_PLUS:
		return {}
	var mat: Dictionary = SWORD_MATERIALS[next_plus - 1]
	return {
		"gold": int(SWORD_GOLD[next_plus - 1]),
		"material": String(mat["material"]),
		"count": int(mat["count"]),
		"atk_bonus": SWORD_ATK_BONUS,
		"name": "Forge Sword +%d" % next_plus,
		"plus": next_plus,
	}


## Armor recipe for reaching tier next_tier (1..4); {} out of range.
## Returns {gold, material, count, def_bonus, name, tier}.
static func armor_recipe(next_tier: int) -> Dictionary:
	if next_tier < 1 or next_tier > MAX_ARMOR_TIER:
		return {}
	var mat: Dictionary = ARMOR_MATERIALS[next_tier - 1]
	return {
		"gold": int(ARMOR_GOLD[next_tier - 1]),
		"material": String(mat["material"]),
		"count": int(mat["count"]),
		"def_bonus": ARMOR_DEF_BONUS,
		"name": String(ARMOR_NAMES[next_tier - 1]),
		"tier": next_tier,
	}


## Cape tint for an armor tier: 1 ember orange, 2 frost cyan, 3 pearl
## white, 4 star gold. Tier 0 (no crafted armor) is a neutral grey;
## tiers above 4 clamp to the Starforged gold.
static func armor_tint(tier: int) -> Color:
	match clampi(tier, 0, MAX_ARMOR_TIER):
		1:
			return Color(1.0, 0.45, 0.1)
		2:
			return Color(0.35, 0.85, 1.0)
		3:
			return Color(0.95, 0.95, 0.9)
		4:
			return Color(1.0, 0.8, 0.25)
	return Color(0.5, 0.5, 0.55)


## Forge spark color for a recipe's UI effect; unknown ids spark white.
static func forge_spark_color(recipe_id: String) -> Color:
	match recipe_id:
		"sword":
			return Color(1.0, 0.55, 0.15)
		"armor":
			return Color(1.0, 0.75, 0.3)
		"greater_potion":
			return Color(0.4, 1.0, 0.5)
		"revive_feather":
			return Color(1.0, 0.95, 0.7)
	return Color(1.0, 1.0, 1.0)


## The recipe a craft call would use right now, with an "id" key added.
## {} when the recipe is unknown or its gear line is already maxed.
static func _recipe_for(clean_state: Dictionary, recipe_id: String) -> Dictionary:
	match recipe_id:
		"sword":
			var recipe := sword_recipe(int(clean_state["sword_plus"]) + 1)
			if not recipe.is_empty():
				recipe["id"] = "sword"
			return recipe
		"armor":
			var recipe := armor_recipe(int(clean_state["armor_tier"]) + 1)
			if not recipe.is_empty():
				recipe["id"] = "armor"
			return recipe
		"greater_potion":
			return {"id": "greater_potion", "name": "Greater Potion",
				"gold": GREATER_POTION_GOLD, "material": GREATER_POTION_MATERIAL,
				"count": GREATER_POTION_MATERIAL_COUNT}
		"revive_feather":
			return {"id": "revive_feather", "name": "Revive Feather",
				"gold": REVIVE_FEATHER_GOLD, "material": REVIVE_FEATHER_MATERIAL,
				"count": REVIVE_FEATHER_MATERIAL_COUNT}
	return {}


# ---------------------------------------------------------------------------
# Crafting
# ---------------------------------------------------------------------------

## Can this recipe be crafted right now? Returns {ok, reason}; reason
## names the blocker (maxed / gold / material) when ok is false.
static func can_craft(state: Dictionary, hero: Dictionary, recipe_id: String) -> Dictionary:
	if not RECIPE_IDS.has(recipe_id):
		return {"ok": false, "reason": "Unknown recipe."}
	var clean := normalize_state(state)
	var recipe := _recipe_for(clean, recipe_id)
	if recipe.is_empty():
		if recipe_id == "sword":
			return {"ok": false, "reason": "Sword is already +%d (max)." % MAX_SWORD_PLUS}
		return {"ok": false, "reason": "%s is already forged (max tier)." % String(ARMOR_NAMES[MAX_ARMOR_TIER - 1])}
	var gold_have := maxi(int(hero.get("gold", 0)), 0)
	if gold_have < int(recipe["gold"]):
		return {"ok": false, "reason": "Need %d gold (have %d)." % [int(recipe["gold"]), gold_have]}
	var mat_id := String(recipe["material"])
	var mat_have := material_count(clean, hero, mat_id)
	if mat_have < int(recipe["count"]):
		return {"ok": false, "reason": "Need %dx %s (have %d)." % [int(recipe["count"]), material_name(mat_id), mat_have]}
	return {"ok": true, "reason": "Ready to craft."}


## Craft a recipe. Pure: inputs are never mutated. Returns
## {ok, message, state, hero} — on success the copies have gold/materials
## deducted and the effect applied (sword: attack +4 and weapon renamed
## "<base> +N"; armor: defense +2 and armor renamed; consumables: count
## +1). On failure the copies equal the normalized inputs.
static func craft(state: Dictionary, hero: Dictionary, recipe_id: String) -> Dictionary:
	var out_state := normalize_state(state)
	var out_hero := hero.duplicate(true)
	var check := can_craft(out_state, out_hero, recipe_id)
	if not check["ok"]:
		return {"ok": false, "message": String(check["reason"]), "state": out_state, "hero": out_hero}
	var recipe := _recipe_for(out_state, recipe_id)
	out_hero["gold"] = maxi(int(out_hero.get("gold", 0)), 0) - int(recipe["gold"])
	_deduct_material(out_state, out_hero, String(recipe["material"]), int(recipe["count"]))
	var message := ""
	match recipe_id:
		"sword":
			var new_plus := int(recipe["plus"])
			out_state["sword_plus"] = new_plus
			out_hero["attack"] = int(out_hero.get("attack", 0)) + SWORD_ATK_BONUS
			var base := _weapon_base(String(out_hero.get("weapon", "")))
			if base == "":
				base = "Ember Blade"
			out_hero["weapon"] = "%s +%d" % [base, new_plus]
			message = "Forged %s! Attack +%d." % [String(out_hero["weapon"]), SWORD_ATK_BONUS]
		"armor":
			var new_tier := int(recipe["tier"])
			out_state["armor_tier"] = new_tier
			out_hero["defense"] = int(out_hero.get("defense", 0)) + ARMOR_DEF_BONUS
			out_hero["armor"] = String(ARMOR_NAMES[new_tier - 1])
			message = "Crafted %s! Defense +%d." % [String(out_hero["armor"]), ARMOR_DEF_BONUS]
		"greater_potion":
			out_state["greater_potions"] = int(out_state["greater_potions"]) + 1
			message = "Brewed a Greater Potion (heals %d)." % GREATER_POTION_HEAL
		"revive_feather":
			out_state["revive_feathers"] = int(out_state["revive_feathers"]) + 1
			message = "Crafted a Revive Feather."
	return {"ok": true, "message": message, "state": out_state, "hero": out_hero}


static func _deduct_material(clean_state: Dictionary, hero: Dictionary, mat_id: String, count: int) -> void:
	if mat_id == "ember_shard":
		hero["shards"] = maxi(maxi(int(hero.get("shards", 0)), 0) - count, 0)
	elif clean_state["materials"].has(mat_id):
		clean_state["materials"][mat_id] = maxi(int(clean_state["materials"][mat_id]) - count, 0)


## Weapon name with any trailing " +N" stripped ("Ember Blade +3" ->
## "Ember Blade"); names without a numeric suffix pass through trimmed.
static func _weapon_base(weapon_name: String) -> String:
	var trimmed := weapon_name.strip_edges()
	var idx := trimmed.rfind(" +")
	if idx > 0 and trimmed.substr(idx + 2).is_valid_int():
		return trimmed.substr(0, idx).strip_edges()
	return trimmed


# ---------------------------------------------------------------------------
# Consumables (mutate the passed dictionaries in place; see header)
# ---------------------------------------------------------------------------

## Drink a Greater Potion: heals min(90, max_hp - hp). Rejected (no
## mutation) when none are owned, HP is full, or the hero is down.
## Returns {ok, healed, message, state, hero}.
static func use_greater_potion(state: Dictionary, hero: Dictionary) -> Dictionary:
	var count := maxi(int(state.get("greater_potions", 0)), 0)
	var hp := int(hero.get("hp", 0))
	var max_hp := int(hero.get("max_hp", 0))
	if count <= 0:
		return {"ok": false, "healed": 0, "message": "No Greater Potions left.", "state": state, "hero": hero}
	if hp <= 0:
		return {"ok": false, "healed": 0, "message": "Ash is down — a Revive Feather is needed.", "state": state, "hero": hero}
	if max_hp <= 0 or hp >= max_hp:
		return {"ok": false, "healed": 0, "message": "HP is already full.", "state": state, "hero": hero}
	var healed := mini(GREATER_POTION_HEAL, max_hp - hp)
	hero["hp"] = hp + healed
	state["greater_potions"] = count - 1
	return {"ok": true, "healed": healed,
		"message": "Greater Potion restores %d HP." % healed, "state": state, "hero": hero}


## Defeat check: when hero hp <= 0 and a Revive Feather is owned, consume
## one and restore ceil(50% of max_hp). Returns {revived, hp, message,
## state, hero}; hp echoes the hero's HP after the check. No mutation
## when the hero is standing or no feather is owned.
static func try_revive(state: Dictionary, hero: Dictionary) -> Dictionary:
	var hp := int(hero.get("hp", 0))
	if hp > 0:
		return {"revived": false, "hp": hp, "message": "Still standing — no feather needed.", "state": state, "hero": hero}
	var feathers := maxi(int(state.get("revive_feathers", 0)), 0)
	if feathers <= 0:
		return {"revived": false, "hp": hp, "message": "No Revive Feathers left.", "state": state, "hero": hero}
	var new_hp := int(ceil(float(maxi(int(hero.get("max_hp", 0)), 1)) * REVIVE_HP_FRACTION))
	state["revive_feathers"] = feathers - 1
	hero["hp"] = new_hp
	return {"revived": true, "hp": new_hp,
		"message": "The Revive Feather flares! Ash rises with %d HP." % new_hp, "state": state, "hero": hero}


# ---------------------------------------------------------------------------
# Forge UI lines
# ---------------------------------------------------------------------------

## Display rows for the forge screen: a materials summary line, then one
## row per recipe — name, gold + material cost, owned counts, effect,
## and a ✓ (craftable now) / • (not yet) marker. Maxed gear lines read
## MAX instead of a cost.
static func recipe_lines(state: Dictionary, hero: Dictionary) -> Array:
	var clean := normalize_state(state)
	var lines: Array = []
	var summary: Array = []
	for mat_id in ["ember_shard", "frost_crystal", "harbor_pearl", "star_iron"]:
		summary.append("%s x%d" % [material_name(mat_id), material_count(clean, hero, mat_id)])
	lines.append("Materials: %s" % ", ".join(summary))
	for recipe_id in RECIPE_IDS:
		lines.append(_recipe_line(clean, hero, String(recipe_id)))
	return lines


static func _recipe_line(clean_state: Dictionary, hero: Dictionary, recipe_id: String) -> String:
	var recipe := _recipe_for(clean_state, recipe_id)
	if recipe.is_empty():
		if recipe_id == "sword":
			return "✓ Forge Sword +%d — MAX (fully forged, Attack +%d total)" % [MAX_SWORD_PLUS, MAX_SWORD_PLUS * SWORD_ATK_BONUS]
		return "✓ %s — MAX (fully forged, Defense +%d total)" % [String(ARMOR_NAMES[MAX_ARMOR_TIER - 1]), MAX_ARMOR_TIER * ARMOR_DEF_BONUS]
	var marker := "✓" if can_craft(clean_state, hero, recipe_id)["ok"] else "•"
	var gold_have := maxi(int(hero.get("gold", 0)), 0)
	var mat_id := String(recipe["material"])
	var cost := "%dg + %dx %s (gold %d, %s %d)" % [
		int(recipe["gold"]), int(recipe["count"]), material_name(mat_id),
		gold_have, material_name(mat_id), material_count(clean_state, hero, mat_id)]
	match recipe_id:
		"sword":
			return "%s %s — %s — Attack +%d" % [marker, String(recipe["name"]), cost, SWORD_ATK_BONUS]
		"armor":
			return "%s %s — %s — Defense +%d" % [marker, String(recipe["name"]), cost, ARMOR_DEF_BONUS]
		"greater_potion":
			return "%s Greater Potion — %s — heals %d — owned %d" % [marker, cost, GREATER_POTION_HEAL, int(clean_state["greater_potions"])]
		"revive_feather":
			return "%s Revive Feather — %s — revives at 50%% HP — owned %d" % [marker, cost, int(clean_state["revive_feathers"])]
	return "%s %s — %s" % [marker, String(recipe["name"]), cost]
