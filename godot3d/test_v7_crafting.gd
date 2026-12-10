extends SceneTree

# Preloads (not global class names) so the test runs even before the
# project has generated its global script class cache (test_logic.gd style).
const Craft := preload("crafting_v7.gd")
const GL := preload("game_logic.gd")

## Headless tests for Ember Quest v7 crafting (crafting_v7.gd): material
## drops (seeded determinism, boss guarantee, secondary rolls), sword and
## armor forge math, max-tier and insufficient-funds rejection with no
## mutation, Greater Potion heal cap, Revive Feather consumption, forge
## UI lines, and state normalization.
## Run:  godot --headless -s res://test_v7_crafting.gd
##   e.g. ../godot-toolchain/Godot_v4.7-stable_linux.x86_64 --headless -s test_v7_crafting.gd
## Exits 0 when all checks pass, 1 otherwise.

var _passed := 0
var _failed := 0


func _init() -> void:
	_test_materials_and_areas()
	_test_drop_determinism()
	_test_boss_drops()
	_test_normal_drop_rate()
	_test_recipes()
	_test_sword_craft_math()
	_test_armor_craft_math()
	_test_consumable_crafting()
	_test_rejections_no_mutation()
	_test_greater_potion_use()
	_test_revive()
	_test_recipe_lines_and_colors()
	_test_grant_drop()
	_test_state_normalization()
	print("TEST_V7_CRAFTING: %d passed, %d failed" % [_passed, _failed])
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


func _seeded_rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _rich_hero() -> Dictionary:
	var hero := GL.make_hero()
	hero["gold"] = 5000
	hero["shards"] = 50
	return hero


func _rich_state() -> Dictionary:
	return {
		"sword_plus": 0, "armor_tier": 0,
		"materials": {"frost_crystal": 50, "star_iron": 50, "harbor_pearl": 50},
		"greater_potions": 0, "revive_feathers": 0,
	}


# ---------------------------------------------------------------------------
func _test_materials_and_areas() -> void:
	check_eq(Craft.MATERIALS.size(), 4, "materials: exactly 4 materials")
	check_eq(Craft.MATERIALS["ember_shard"]["name"], "Ember Shard", "materials: ember shard named")
	check_eq(Craft.MATERIALS["ember_shard"]["icon"], "◆", "materials: ember shard icon")
	check_eq(Craft.MATERIALS["frost_crystal"]["name"], "Frost Crystal", "materials: frost crystal named")
	check_eq(Craft.MATERIALS["star_iron"]["name"], "Star Iron", "materials: star iron named")
	check_eq(Craft.MATERIALS["harbor_pearl"]["name"], "Harbor Pearl", "materials: harbor pearl named")

	check_eq(Craft.material_for_area("glade"), "ember_shard", "areas: glade drops ember shards")
	check_eq(Craft.material_for_area("caves"), "ember_shard", "areas: caves drop ember shards")
	check_eq(Craft.material_for_area("ridge"), "ember_shard", "areas: ridge drops ember shards")
	check_eq(Craft.material_for_area("peak"), "ember_shard", "areas: peak alias drops ember shards")
	check_eq(Craft.material_for_area("citadel"), "ember_shard", "areas: citadel primary is ember shards")
	check_eq(Craft.material_for_area("library"), "ember_shard", "areas: library drops ember shards")
	check_eq(Craft.material_for_area("frost"), "frost_crystal", "areas: frost drops frost crystals")
	check_eq(Craft.material_for_area("harbor"), "harbor_pearl", "areas: harbor drops harbor pearls")
	check_eq(Craft.material_for_area("summit"), "star_iron", "areas: summit drops star iron")
	check_eq(Craft.material_for_area("nowhere"), "ember_shard", "areas: unknown area falls back to ember shards")
	check_eq(Craft.material_for_area(" Frost "), "frost_crystal", "areas: area ids are trimmed/lowercased")

	# material_count: ember shards live in hero["shards"], the rest in state.
	var state := _rich_state()
	var hero := _rich_hero()
	check_eq(Craft.material_count(state, hero, "ember_shard"), 50, "count: ember shards read hero shards")
	check_eq(Craft.material_count(state, hero, "star_iron"), 50, "count: star iron reads state materials")
	check_eq(Craft.material_count(Craft.default_state(), GL.make_hero(), "frost_crystal"), 0, "count: fresh state has no frost crystals")
	check_eq(Craft.material_count(state, hero, "bogus"), 0, "count: unknown material counts 0")


func _test_drop_determinism() -> void:
	# Same seed, same sequence — across areas and boss flags.
	var rng_a := _seeded_rng(424242)
	var rng_b := _seeded_rng(424242)
	var areas := ["glade", "frost", "harbor", "summit", "citadel", "library"]
	for i in 60:
		var area := String(areas[i % areas.size()])
		var boss := i % 3 == 0
		var drop_a := Craft.roll_drop(area, boss, rng_a)
		var drop_b := Craft.roll_drop(area, boss, rng_b)
		check_eq(drop_a, drop_b, "drops: seeded roll %d is deterministic" % i)
		check_eq(drop_a["material"], Craft.material_for_area(area), "drops: roll %d primary matches area" % i)
		if boss:
			check(int(drop_a["amount"]) >= 2 and int(drop_a["amount"]) <= 3, "drops: boss roll %d amount 2-3" % i)
		else:
			check(int(drop_a["amount"]) == 0 or int(drop_a["amount"]) == 1, "drops: normal roll %d amount 0-1" % i)
			check_eq(int(drop_a["secondary_amount"]), 0, "drops: normal roll %d has no secondary" % i)
	# A different seed gives a different sequence (sanity, not equality).
	var rng_c := _seeded_rng(424242)
	var rng_d := _seeded_rng(777)
	var differ := false
	for i in 20:
		if Craft.roll_drop("glade", false, rng_c) != Craft.roll_drop("glade", false, rng_d):
			differ = true
	check(differ, "drops: different seeds diverge")


func _test_boss_drops() -> void:
	# Boss drops are guaranteed: every seed pays 2-3 of the area material.
	for area_id in ["glade", "caves", "frost", "ridge", "citadel", "harbor", "library", "summit"]:
		for seed_value in 25:
			var drop := Craft.roll_drop(area_id, true, _seeded_rng(seed_value * 31 + 7))
			check(int(drop["amount"]) >= 2 and int(drop["amount"]) <= 3,
				"boss: %s seed %d guaranteed 2-3" % [area_id, seed_value])
			check_eq(drop["material"], Craft.material_for_area(area_id),
				"boss: %s seed %d primary material" % [area_id, seed_value])

	# Secondary rolls: Citadel -> Star Iron, Summit -> Ember Shard, and
	# only there; both occur over a seeded run, amounts always 1.
	var citadel_secondaries := 0
	var summit_secondaries := 0
	var rng := _seeded_rng(20261210)
	for i in 300:
		var drop := Craft.roll_drop("citadel", true, rng)
		if int(drop["secondary_amount"]) > 0:
			citadel_secondaries += 1
			check_eq(drop["secondary_material"], "star_iron", "boss: citadel secondary is star iron")
			check_eq(int(drop["secondary_amount"]), 1, "boss: citadel secondary amount is 1")
		drop = Craft.roll_drop("summit", true, rng)
		if int(drop["secondary_amount"]) > 0:
			summit_secondaries += 1
			check_eq(drop["secondary_material"], "ember_shard", "boss: summit secondary is ember shard")
		drop = Craft.roll_drop("glade", true, rng)
		check_eq(int(drop["secondary_amount"]), 0, "boss: glade boss has no secondary")
		check_eq(String(drop["secondary_material"]), "", "boss: glade secondary material empty")
	check(citadel_secondaries > 0, "boss: citadel secondary occurs over 300 rolls")
	check(summit_secondaries > 0, "boss: summit secondary occurs over 300 rolls")
	# 30% of 300 is 90; allow a wide deterministic band.
	check(citadel_secondaries >= 55 and citadel_secondaries <= 125,
		"boss: citadel secondary rate near 30%% (got %d/300)" % citadel_secondaries)
	check(summit_secondaries >= 55 and summit_secondaries <= 125,
		"boss: summit secondary rate near 30%% (got %d/300)" % summit_secondaries)


func _test_normal_drop_rate() -> void:
	var rng := _seeded_rng(12345)
	var drops := 0
	for i in 1000:
		if int(Craft.roll_drop("glade", false, rng)["amount"]) > 0:
			drops += 1
	# 45% of 1000 is 450; seeded count must land in a wide band around it.
	check(drops >= 380 and drops <= 520, "drops: normal rate near 45%% (got %d/1000)" % drops)


func _test_recipes() -> void:
	var expected_sword := [
		{"gold": 30, "material": "ember_shard", "count": 2},
		{"gold": 60, "material": "ember_shard", "count": 3},
		{"gold": 110, "material": "frost_crystal", "count": 2},
		{"gold": 180, "material": "harbor_pearl", "count": 2},
		{"gold": 280, "material": "star_iron", "count": 3},
	]
	for plus in range(1, 6):
		var recipe := Craft.sword_recipe(plus)
		check_eq(int(recipe["gold"]), int(expected_sword[plus - 1]["gold"]), "sword recipe +%d gold" % plus)
		check_eq(String(recipe["material"]), String(expected_sword[plus - 1]["material"]), "sword recipe +%d material" % plus)
		check_eq(int(recipe["count"]), int(expected_sword[plus - 1]["count"]), "sword recipe +%d count" % plus)
		check_eq(int(recipe["atk_bonus"]), 4, "sword recipe +%d grants +4 attack" % plus)
		check_eq(String(recipe["name"]), "Forge Sword +%d" % plus, "sword recipe +%d name" % plus)
	check(Craft.sword_recipe(0).is_empty(), "sword recipe: +0 is out of range")
	check(Craft.sword_recipe(6).is_empty(), "sword recipe: +6 is out of range")

	var expected_armor_names := ["Emberweave Armor", "Frostguard Plate", "Pearlguard Armor", "Starforged Armor"]
	var expected_armor := [
		{"gold": 50, "material": "ember_shard", "count": 3},
		{"gold": 100, "material": "frost_crystal", "count": 3},
		{"gold": 170, "material": "harbor_pearl", "count": 3},
		{"gold": 260, "material": "star_iron", "count": 3},
	]
	for tier in range(1, 5):
		var recipe := Craft.armor_recipe(tier)
		check_eq(int(recipe["gold"]), int(expected_armor[tier - 1]["gold"]), "armor recipe %d gold" % tier)
		check_eq(String(recipe["material"]), String(expected_armor[tier - 1]["material"]), "armor recipe %d material" % tier)
		check_eq(int(recipe["count"]), int(expected_armor[tier - 1]["count"]), "armor recipe %d count" % tier)
		check_eq(int(recipe["def_bonus"]), 2, "armor recipe %d grants +2 defense" % tier)
		check_eq(String(recipe["name"]), String(expected_armor_names[tier - 1]), "armor recipe %d name" % tier)
	check(Craft.armor_recipe(0).is_empty(), "armor recipe: tier 0 is out of range")
	check(Craft.armor_recipe(5).is_empty(), "armor recipe: tier 5 is out of range")

	# Armor tints: distinct per tier, warm-to-cool progression, clamped.
	check(Craft.armor_tint(1).r > 0.9 and Craft.armor_tint(1).b < 0.3, "tint: tier 1 is ember orange")
	check(Craft.armor_tint(2).b > 0.9 and Craft.armor_tint(2).r < 0.5, "tint: tier 2 is frost cyan")
	check(Craft.armor_tint(3).r > 0.9 and Craft.armor_tint(3).g > 0.9, "tint: tier 3 is pearl white")
	check(Craft.armor_tint(4).r > 0.9 and Craft.armor_tint(4).g > 0.7 and Craft.armor_tint(4).b < 0.4, "tint: tier 4 is star gold")
	check_eq(Craft.armor_tint(99), Craft.armor_tint(4), "tint: tier above max clamps to star gold")
	check(Craft.armor_tint(0) != Craft.armor_tint(1), "tint: tier 0 differs from tier 1")


func _test_sword_craft_math() -> void:
	var state := Craft.default_state()
	var hero := GL.make_hero()
	hero["gold"] = 100
	hero["shards"] = 5
	var state_before := state.duplicate(true)
	var hero_before := hero.duplicate(true)

	var res := Craft.craft(state, hero, "sword")
	check(res["ok"], "sword: +1 craft succeeds")
	check_eq(int(res["hero"]["gold"]), 70, "sword: +1 deducts 30 gold")
	check_eq(int(res["hero"]["shards"]), 3, "sword: +1 deducts 2 ember shards from hero")
	check_eq(int(res["hero"]["attack"]), int(hero_before["attack"]) + 4, "sword: +1 grants +4 attack")
	check_eq(String(res["hero"]["weapon"]), "Traveler's Blade +1", "sword: weapon renamed with +1")
	check_eq(int(res["state"]["sword_plus"]), 1, "sword: state sword_plus is 1")
	check_eq(state, state_before, "sword: craft does not mutate input state")
	check_eq(hero, hero_before, "sword: craft does not mutate input hero")

	# Full chain to +5: exact totals, suffix replaced not stacked.
	state = _rich_state()
	hero = _rich_hero()
	var atk_start := int(hero["attack"])
	for plus in range(1, 6):
		res = Craft.craft(state, hero, "sword")
		check(res["ok"], "sword: +%d craft succeeds" % plus)
		state = res["state"]
		hero = res["hero"]
		check_eq(String(hero["weapon"]), "Traveler's Blade +%d" % plus, "sword: weapon suffix is +%d (not stacked)" % plus)
	check_eq(int(hero["attack"]), atk_start + 20, "sword: +5 grants +20 attack total")
	check_eq(int(hero["gold"]), 5000 - 660, "sword: full chain costs 660 gold total")
	check_eq(int(hero["shards"]), 50 - 5, "sword: chain spends 2+3 ember shards")
	check_eq(int(state["materials"]["frost_crystal"]), 48, "sword: +3 spends 2 frost crystals")
	check_eq(int(state["materials"]["harbor_pearl"]), 48, "sword: +4 spends 2 harbor pearls")
	check_eq(int(state["materials"]["star_iron"]), 47, "sword: +5 spends 3 star iron")
	check_eq(int(state["sword_plus"]), 5, "sword: chain ends at +5")

	# Base-name stripping: an already-suffixed weapon keeps its base.
	state = _rich_state()
	state["sword_plus"] = 3
	hero = _rich_hero()
	hero["weapon"] = "Ember Blade +3"
	res = Craft.craft(state, hero, "sword")
	check_eq(String(res["hero"]["weapon"]), "Ember Blade +4", "sword: Ember Blade +3 forges to +4")
	# A weapon with a non-numeric suffix keeps its full name as the base.
	hero["weapon"] = "Blade +X"
	res = Craft.craft(state, hero, "sword")
	check_eq(String(res["hero"]["weapon"]), "Blade +X +4", "sword: non-numeric suffix is part of the base")


func _test_armor_craft_math() -> void:
	var state := _rich_state()
	var hero := _rich_hero()
	var def_start := int(hero["defense"])
	var names := ["Emberweave Armor", "Frostguard Plate", "Pearlguard Armor", "Starforged Armor"]
	var res: Dictionary = {}
	for tier in range(1, 5):
		res = Craft.craft(state, hero, "armor")
		check(res["ok"], "armor: tier %d craft succeeds" % tier)
		state = res["state"]
		hero = res["hero"]
		check_eq(String(hero["armor"]), String(names[tier - 1]), "armor: tier %d renames armor" % tier)
		check_eq(int(hero["defense"]), def_start + 2 * tier, "armor: tier %d defense is cumulative" % tier)
		check_eq(int(state["armor_tier"]), tier, "armor: state tier is %d" % tier)
	check_eq(int(hero["gold"]), 5000 - 580, "armor: full chain costs 580 gold total")
	check_eq(int(hero["shards"]), 47, "armor: tier 1 spends 3 ember shards")
	check_eq(int(state["materials"]["frost_crystal"]), 47, "armor: tier 2 spends 3 frost crystals")
	check_eq(int(state["materials"]["harbor_pearl"]), 47, "armor: tier 3 spends 3 harbor pearls")
	check_eq(int(state["materials"]["star_iron"]), 47, "armor: tier 4 spends 3 star iron")


func _test_consumable_crafting() -> void:
	var state := Craft.default_state()
	var hero := GL.make_hero()
	hero["gold"] = 200
	hero["shards"] = 3
	var res := Craft.craft(state, hero, "greater_potion")
	check(res["ok"], "potion: craft succeeds")
	check_eq(int(res["hero"]["gold"]), 175, "potion: costs 25 gold")
	check_eq(int(res["hero"]["shards"]), 2, "potion: costs 1 ember shard")
	check_eq(int(res["state"]["greater_potions"]), 1, "potion: count increments")
	check_eq(int(res["hero"]["potions"]), int(hero["potions"]), "potion: regular potions untouched")
	res = Craft.craft(res["state"], res["hero"], "greater_potion")
	check_eq(int(res["state"]["greater_potions"]), 2, "potion: second craft stacks")

	state = _rich_state()
	hero = _rich_hero()
	res = Craft.craft(state, hero, "revive_feather")
	check(res["ok"], "feather: craft succeeds")
	check_eq(int(res["hero"]["gold"]), 4920, "feather: costs 80 gold")
	check_eq(int(res["state"]["materials"]["star_iron"]), 49, "feather: costs 1 star iron")
	check_eq(int(res["state"]["revive_feathers"]), 1, "feather: count increments")
	check_eq(int(res["hero"]["shards"]), 50, "feather: ember shards untouched")


func _test_rejections_no_mutation() -> void:
	# Maxed sword / armor reject cleanly.
	var state := _rich_state()
	state["sword_plus"] = 5
	state["armor_tier"] = 4
	var hero := _rich_hero()
	var state_before := state.duplicate(true)
	var hero_before := hero.duplicate(true)
	check(not Craft.can_craft(state, hero, "sword")["ok"], "reject: maxed sword cannot craft")
	check(String(Craft.can_craft(state, hero, "sword")["reason"]).contains("max"), "reject: maxed sword reason names max")
	var res := Craft.craft(state, hero, "sword")
	check(not res["ok"], "reject: maxed sword craft fails")
	check_eq(res["state"], Craft.normalize_state(state_before), "reject: maxed sword state unchanged")
	check_eq(res["hero"], hero_before, "reject: maxed sword hero unchanged")
	check(not Craft.can_craft(state, hero, "armor")["ok"], "reject: maxed armor cannot craft")
	res = Craft.craft(state, hero, "armor")
	check(not res["ok"], "reject: maxed armor craft fails")
	check_eq(res["hero"], hero_before, "reject: maxed armor hero unchanged")

	# Insufficient gold: no deduction of anything.
	state = Craft.default_state()
	hero = GL.make_hero()
	hero["gold"] = 10
	hero["shards"] = 5
	state_before = state.duplicate(true)
	hero_before = hero.duplicate(true)
	var check_res := Craft.can_craft(state, hero, "sword")
	check(not check_res["ok"], "reject: poor hero cannot forge sword")
	check(String(check_res["reason"]).contains("gold"), "reject: gold shortage named")
	res = Craft.craft(state, hero, "sword")
	check(not res["ok"], "reject: unaffordable sword craft fails")
	check_eq(res["state"], state_before, "reject: unaffordable craft leaves state unchanged")
	check_eq(res["hero"], hero_before, "reject: unaffordable craft leaves hero unchanged (no partial deduction)")

	# Insufficient material with plenty of gold.
	hero["gold"] = 500
	hero["shards"] = 1
	check_res = Craft.can_craft(state, hero, "sword")
	check(not check_res["ok"], "reject: shard shortage blocks sword")
	check(String(check_res["reason"]).contains("Ember Shard"), "reject: material shortage named")
	res = Craft.craft(state, hero, "sword")
	check(not res["ok"], "reject: material-short craft fails")
	check_eq(int(res["hero"]["gold"]), 500, "reject: gold not deducted when material is short")

	# Unknown recipe id.
	check(not Craft.can_craft(state, hero, "laser")["ok"], "reject: unknown recipe cannot craft")
	res = Craft.craft(state, hero, "laser")
	check(not res["ok"], "reject: unknown recipe craft fails")
	check_eq(int(res["hero"]["gold"]), 500, "reject: unknown recipe deducts nothing")

	# Consumables have no max: rich hero can always craft them.
	check(Craft.can_craft(_rich_state(), _rich_hero(), "greater_potion")["ok"], "craft: greater potion craftable when rich")
	check(Craft.can_craft(_rich_state(), _rich_hero(), "revive_feather")["ok"], "craft: revive feather craftable when rich")


func _test_greater_potion_use() -> void:
	var state := Craft.default_state()
	state["greater_potions"] = 2
	var hero := GL.make_hero()
	hero["hp"] = 50
	hero["max_hp"] = 100
	var res := Craft.use_greater_potion(state, hero)
	check(res["ok"], "potion use: succeeds when hurt")
	check_eq(int(res["healed"]), 50, "potion use: heal caps at missing HP (50 of 90)")
	check_eq(int(hero["hp"]), 100, "potion use: hero healed to full")
	check_eq(int(state["greater_potions"]), 1, "potion use: count decrements")

	# Full HP rejects without consuming.
	res = Craft.use_greater_potion(state, hero)
	check(not res["ok"], "potion use: rejected at full HP")
	check_eq(int(res["healed"]), 0, "potion use: full-HP rejection heals 0")
	check_eq(int(state["greater_potions"]), 1, "potion use: full-HP rejection consumes nothing")

	# Full 90 heal when the wound is deep enough.
	hero["hp"] = 5
	hero["max_hp"] = 200
	res = Craft.use_greater_potion(state, hero)
	check_eq(int(res["healed"]), 90, "potion use: heals the full 90")
	check_eq(int(hero["hp"]), 95, "potion use: HP lands at 95")
	check_eq(int(state["greater_potions"]), 0, "potion use: last potion consumed")

	# Zero count rejects; a downed hero cannot drink (feather's job).
	res = Craft.use_greater_potion(state, hero)
	check(not res["ok"], "potion use: rejected with zero potions")
	state["greater_potions"] = 1
	hero["hp"] = 0
	res = Craft.use_greater_potion(state, hero)
	check(not res["ok"], "potion use: downed hero cannot drink")
	check_eq(int(state["greater_potions"]), 1, "potion use: downed rejection consumes nothing")
	check_eq(int(hero["hp"]), 0, "potion use: downed hero stays down")


func _test_revive() -> void:
	var state := Craft.default_state()
	state["revive_feathers"] = 1
	var hero := GL.make_hero()
	hero["hp"] = 0
	hero["max_hp"] = 100
	var res := Craft.try_revive(state, hero)
	check(res["revived"], "revive: feather revives a downed hero")
	check_eq(int(res["hp"]), 50, "revive: restores 50% of max HP")
	check_eq(int(hero["hp"]), 50, "revive: hero HP updated")
	check_eq(int(state["revive_feathers"]), 0, "revive: feather consumed")

	# Consumes once: a second defeat with no feathers stays down.
	hero["hp"] = 0
	res = Craft.try_revive(state, hero)
	check(not res["revived"], "revive: no feather, no revive")
	check_eq(int(hero["hp"]), 0, "revive: hero stays down without a feather")

	# Standing hero: no consumption.
	state["revive_feathers"] = 2
	hero["hp"] = 30
	res = Craft.try_revive(state, hero)
	check(not res["revived"], "revive: standing hero needs no feather")
	check_eq(int(res["hp"]), 30, "revive: standing hero HP echoed")
	check_eq(int(state["revive_feathers"]), 2, "revive: standing hero consumes nothing")

	# Odd max HP rounds up (ceil).
	hero["hp"] = 0
	hero["max_hp"] = 101
	res = Craft.try_revive(state, hero)
	check_eq(int(res["hp"]), 51, "revive: ceil(101 * 0.5) is 51")


func _test_recipe_lines_and_colors() -> void:
	var lines := Craft.recipe_lines(Craft.default_state(), GL.make_hero())
	check_eq(lines.size(), 5, "lines: materials summary + 4 recipe rows")
	check(String(lines[0]).contains("Ember Shard x0"), "lines: summary shows shard count")
	var joined := "\n".join(lines)
	check(joined.contains("Forge Sword +1"), "lines: sword row names next forge")
	check(joined.contains("Emberweave Armor"), "lines: armor row names next tier")
	check(joined.contains("Greater Potion"), "lines: greater potion row present")
	check(joined.contains("Revive Feather"), "lines: revive feather row present")
	check(joined.contains("30g"), "lines: sword cost shown")
	check(joined.contains("•"), "lines: unaffordable rows carry the • marker")
	check(not joined.contains("✓ Forge Sword"), "lines: fresh hero cannot afford the sword")

	lines = Craft.recipe_lines(_rich_state(), _rich_hero())
	joined = "\n".join(lines)
	check(joined.contains("✓ Forge Sword +1"), "lines: rich hero sword row is craftable")
	check(joined.contains("✓ Greater Potion"), "lines: rich hero potion row is craftable")
	check(joined.contains("owned 0"), "lines: consumable owned count shown")

	var maxed := _rich_state()
	maxed["sword_plus"] = 5
	maxed["armor_tier"] = 4
	joined = "\n".join(Craft.recipe_lines(maxed, _rich_hero()))
	check(joined.contains("MAX"), "lines: maxed gear rows read MAX")
	check(joined.contains("Starforged Armor"), "lines: maxed armor row names Starforged Armor")

	# Spark colors: distinct per recipe, unknown falls back to white.
	var colors := {}
	for recipe_id in Craft.RECIPE_IDS:
		var color := Craft.forge_spark_color(String(recipe_id))
		check(not colors.has(color), "sparks: %s color is distinct" % recipe_id)
		colors[color] = true
	check_eq(Craft.forge_spark_color("laser"), Color(1.0, 1.0, 1.0), "sparks: unknown recipe sparks white")
	check(Craft.forge_spark_color("greater_potion").g > 0.9, "sparks: potion sparks green")


func _test_grant_drop() -> void:
	var state := Craft.default_state()
	var hero := GL.make_hero()
	var granted := Craft.grant_drop(state, hero, {"material": "frost_crystal", "amount": 2, "secondary_material": "", "secondary_amount": 0})
	check_eq(int(granted["state"]["materials"]["frost_crystal"]), 2, "grant: frost crystals land in state")
	check_eq(int(granted["hero"]["shards"]), 0, "grant: hero shards untouched by frost drop")
	check_eq(state, Craft.default_state(), "grant: input state not mutated")

	granted = Craft.grant_drop(granted["state"], granted["hero"],
		{"material": "ember_shard", "amount": 3, "secondary_material": "star_iron", "secondary_amount": 1})
	check_eq(int(granted["hero"]["shards"]), 3, "grant: ember shards land in hero shards")
	check_eq(int(granted["state"]["materials"]["star_iron"]), 1, "grant: secondary star iron lands in state")

	granted = Craft.grant_drop(granted["state"], granted["hero"],
		{"material": "ember_shard", "amount": 0, "secondary_material": "", "secondary_amount": 0})
	check_eq(int(granted["hero"]["shards"]), 3, "grant: zero drop changes nothing")
	granted = Craft.add_material(granted["state"], granted["hero"], "bogus", 5)
	check_eq(int(granted["hero"]["shards"]), 3, "grant: unknown material is a no-op")


func _test_state_normalization() -> void:
	check_eq(Craft.default_state(), {
		"sword_plus": 0, "armor_tier": 0,
		"materials": {"frost_crystal": 0, "star_iron": 0, "harbor_pearl": 0},
		"greater_potions": 0, "revive_feathers": 0,
	}, "state: default shape matches spec")

	var cleaned := Craft.normalize_state({
		"sword_plus": 99, "armor_tier": -2,
		"materials": {"frost_crystal": -5, "star_iron": 3.9, "harbor_pearl": 2, "bogus_mat": 7},
		"greater_potions": -1, "revive_feathers": 4.2, "junk_key": true,
	})
	check_eq(int(cleaned["sword_plus"]), 5, "state: sword_plus clamps to 5")
	check_eq(int(cleaned["armor_tier"]), 0, "state: negative armor_tier clamps to 0")
	check_eq(int(cleaned["materials"]["frost_crystal"]), 0, "state: negative material clamps to 0")
	check_eq(int(cleaned["materials"]["star_iron"]), 3, "state: JSON float truncates to int")
	check_eq(int(cleaned["materials"]["harbor_pearl"]), 2, "state: valid material count kept")
	check(not cleaned["materials"].has("bogus_mat"), "state: unknown materials dropped")
	check_eq(int(cleaned["greater_potions"]), 0, "state: negative potions clamp to 0")
	check_eq(int(cleaned["revive_feathers"]), 4, "state: feather float truncates to int")
	check(not cleaned.has("junk_key"), "state: unknown keys dropped")

	check_eq(int(Craft.normalize_state({"armor_tier": 99})["armor_tier"]), 4, "state: armor_tier clamps to 4")
	check_eq(Craft.normalize_state(null), Craft.default_state(), "state: null state -> defaults")
	check_eq(Craft.normalize_state("junk"), Craft.default_state(), "state: non-dict state -> defaults")
	check_eq(Craft.normalize_state({}), Craft.default_state(), "state: empty state -> defaults")

	# JSON round-trip is lossless.
	var state := _rich_state()
	state["sword_plus"] = 3
	state["armor_tier"] = 2
	state["greater_potions"] = 5
	var parsed: Variant = JSON.parse_string(JSON.stringify(state))
	check_eq(Craft.normalize_state(parsed), Craft.normalize_state(state), "state: JSON round-trip is lossless")
