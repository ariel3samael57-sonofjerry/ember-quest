extends SceneTree

# Preloads (not global class names) so the test runs even before the
# project has generated its global script class cache (test_logic.gd style).
const GL := preload("game_logic.gd")
const Prog := preload("progression.gd")
const MapScr := preload("map_screen.gd")
const ShopScr := preload("shop_screen.gd")
const HeroScr := preload("hero_screen.gd")

## Headless tests for Ember Quest v4 progression (Worker B):
## progression.gd (boss-gate unlocks, stat allocation, shop, save v4 +
## v3 migration), map_screen.gd and shop_screen.gd (build/refresh/signals).
## Run:  godot --headless -s res://test_v4_progression.gd
##   e.g. ../godot-toolchain/Godot_v4.7-stable_linux.x86_64 --headless -s test_v4_progression.gd
## Exits 0 when all checks pass, 1 otherwise.

var _passed := 0
var _failed := 0


func _init() -> void:
	_test_unlock_chain()
	_test_allocation()
	_test_shop()
	_test_elixir_use()
	_test_save_roundtrip_v4()
	_test_migration_v3()
	_test_save_file_io()
	_test_map_ui()
	_test_levelup_panel_ui()
	_test_shop_ui()
	# B2 deepening
	_test_first_clear_rewards()
	_test_crit_allocation()
	_test_xp_progress()
	_test_whetstone_lifecycle()
	_test_focus_charm_shop()
	_test_save_b2()
	_test_map_preview_ui()
	_test_inventory_strip()
	_test_hero_screen()
	print("TEST_V4_PROGRESSION: %d passed, %d failed" % [_passed, _failed])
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


func fresh_prog():
	return Prog.new(GL.make_hero())


# ---------------------------------------------------------------------------
func _test_unlock_chain() -> void:
	var prog = fresh_prog()
	check(prog.is_unlocked("glade"), "unlock: glade starts unlocked")
	check(not prog.is_unlocked("caves"), "unlock: caves starts locked")
	check(not prog.is_unlocked("citadel"), "unlock: citadel starts locked")
	check_eq(prog.next_locked_area(), "caves", "unlock: next locked is caves")
	check_eq(prog.unlock_hint("caves"), "Defeat the Ashen boss", "unlock: hint names glade boss (first word)")
	check_eq(prog.unlock_hint("glade"), "", "unlock: no hint for unlocked area")

	# Boss victory unlocks ONLY the next area.
	check_eq(prog.unlock_next("glade"), "caves", "unlock: glade boss opens caves")
	check(prog.is_unlocked("caves"), "unlock: caves now unlocked")
	check(not prog.is_unlocked("frost"), "unlock: frost NOT skipped open")
	check(prog.is_boss_cleared("glade"), "unlock: glade boss marked cleared")
	check_eq(prog.next_locked_area(), "frost", "unlock: next locked advances to frost")
	check_eq(prog.unlock_hint("frost"), "Defeat the Whispering boss", "unlock: frost hint names caves boss")

	# Re-clearing the same boss unlocks nothing new.
	check_eq(prog.unlock_next("glade"), "", "unlock: re-clear opens nothing")
	check(not prog.is_unlocked("frost"), "unlock: re-clear does not skip")

	# Chain continues one step at a time.
	check_eq(prog.unlock_next("caves"), "frost", "unlock: caves boss opens frost")
	check_eq(prog.unlock_next("frost"), "peak", "unlock: frost boss opens peak")
	check_eq(prog.unlock_next("peak"), "citadel", "unlock: peak boss opens citadel")
	# v7: Chapter 2 extends the chain past the Citadel.
	check_eq(prog.next_locked_area(), "harbor", "unlock: citadel is no longer chain end (v7)")
	check_eq(prog.unlock_next("citadel"), "harbor", "unlock: citadel boss opens harbor (Chapter 2)")
	check_eq(prog.unlock_next("harbor"), "library", "unlock: harbor boss opens library")
	check_eq(prog.unlock_next("library"), "summit", "unlock: library boss opens summit")
	check_eq(prog.next_locked_area(), "", "unlock: nothing locked at end of chain")
	check_eq(prog.unlock_next("summit"), "", "unlock: final boss opens nothing")
	check(prog.is_boss_cleared("citadel"), "unlock: citadel boss marked cleared")

	# Locked-area boss victory is a no-op (cannot skip the chain).
	prog = fresh_prog()
	check_eq(prog.unlock_next("caves"), "", "unlock: locked-area boss is no-op")
	check(not prog.is_boss_cleared("caves"), "unlock: locked-area boss not marked")
	check(not prog.is_unlocked("frost"), "unlock: locked-area boss opens nothing")

	# Legacy id alias: ridge == peak.
	prog = fresh_prog()
	prog.unlock_next("glade")
	prog.unlock_next("caves")
	prog.unlock_next("frost")
	check(prog.is_unlocked("ridge"), "unlock: ridge alias resolves to peak")
	check_eq(Prog.normalize_area_id("ridge"), "peak", "unlock: ridge normalizes to peak")
	check_eq(Prog.area_name("ridge"), "Ember Peak", "unlock: ridge name is Ember Peak")

	# on_boss_victory messaging.
	prog = fresh_prog()
	var res := prog.on_boss_victory("glade")
	check(res["ok"], "unlock: on_boss_victory ok")
	check_eq(res["unlocked"], "caves", "unlock: on_boss_victory reports caves")
	res = prog.on_boss_victory("citadel")
	check(not res["ok"], "unlock: on_boss_victory locked area fails")

	# Victory thresholds remain as fallback info (Kotlin 3/7/13).
	check_eq(Prog.victory_threshold("caves"), 3, "unlock: caves legacy threshold 3")
	check_eq(Prog.victory_threshold("citadel"), 13, "unlock: citadel legacy threshold 13")
	check_eq(Prog.derived_unlocks(0), ["glade"], "unlock: 0 victories -> glade only")
	check_eq(Prog.derived_unlocks(3), ["glade", "caves"], "unlock: 3 victories -> +caves")
	check_eq(Prog.derived_unlocks(7), ["glade", "caves", "frost", "peak"], "unlock: 7 victories -> +frost+peak (ridge tier)")
	check_eq(Prog.derived_unlocks(13), ["glade", "caves", "frost", "peak", "citadel"], "unlock: 13 victories -> all")


func _test_allocation() -> void:
	var prog = fresh_prog()
	check_eq(prog.unspent_points, 0, "alloc: starts with 0 points")
	check(not prog.can_allocate(), "alloc: cannot allocate at 0")
	var res := prog.allocate("attack")
	check(not res["ok"], "alloc: allocate with 0 points fails")
	check_eq(prog.hero["attack"], 18, "alloc: failed allocate changes nothing")

	prog.grant_levelup_points()
	check_eq(prog.unspent_points, 1, "alloc: level-up grants 1 point")
	check_eq(prog.hero["unspent_points"], 1, "alloc: hero mirror synced")

	res = prog.allocate("attack")
	check(res["ok"], "alloc: attack allocation ok")
	check_eq(prog.hero["attack"], 20, "alloc: attack +2 (18 -> 20)")
	check_eq(prog.unspent_points, 0, "alloc: point spent")

	prog.grant_levelup_points(2)
	res = prog.allocate("defense")
	check(res["ok"], "alloc: defense allocation ok")
	check_eq(prog.hero["defense"], 6, "alloc: defense +1 (5 -> 6)")

	prog.hero["hp"] = 95
	res = prog.allocate("max_hp")
	check(res["ok"], "alloc: max_hp allocation ok")
	check_eq(prog.hero["max_hp"], 110, "alloc: max_hp +10 (100 -> 110)")
	check_eq(prog.hero["hp"], 105, "alloc: max_hp heals 10 (95 -> 105)")
	check_eq(prog.unspent_points, 0, "alloc: all points spent")

	# Heal cap: hp near max cannot exceed the new max.
	prog.grant_levelup_points()
	prog.hero["hp"] = 108
	prog.allocate("max_hp")
	check_eq(prog.hero["max_hp"], 120, "alloc: max_hp stacks")
	check_eq(prog.hero["hp"], 118, "alloc: heal 10 under new cap")

	# Unknown stat rejected without spending.
	prog.grant_levelup_points()
	res = prog.allocate("luck")
	check(not res["ok"], "alloc: unknown stat fails")
	check_eq(prog.unspent_points, 1, "alloc: unknown stat spends nothing")

	# Case/whitespace tolerance.
	res = prog.allocate(" Attack ")
	check(res["ok"], "alloc: stat name normalized")
	check_eq(prog.hero["attack"], 22, "alloc: second attack point stacks")

	# Pending points survive state round-trip (save path uses this).
	prog.grant_levelup_points(3)
	var prog2 = fresh_prog()
	prog2.apply_state(prog.state_dict())
	check_eq(prog2.unspent_points, 3, "alloc: unspent points survive state round-trip")
	check_eq(prog2.hero["unspent_points"], 3, "alloc: loaded points mirror onto hero")


func _test_shop() -> void:
	var prog = fresh_prog()
	prog.hero["gold"] = 100
	prog.hero["gems"] = 2
	prog.hero["shards"] = 1
	prog.hero["potions"] = 2

	var res := prog.buy_potion()
	check(res["ok"], "shop: buy potion ok")
	check_eq(prog.hero["gold"], 85, "shop: potion costs 15 (100 -> 85)")
	check_eq(prog.hero["potions"], 3, "shop: potion count +1")

	res = prog.buy_elixir()
	check(res["ok"], "shop: buy elixir ok")
	check_eq(prog.hero["gold"], 25, "shop: elixir costs 60 (85 -> 25)")
	check_eq(prog.hero["elixirs"], 1, "shop: elixir count +1")

	res = prog.buy_elixir()
	check(not res["ok"], "shop: elixir unaffordable at 25 gold")
	check_eq(prog.hero["gold"], 25, "shop: failed buy spends nothing")
	check_eq(prog.hero["elixirs"], 1, "shop: failed buy adds nothing")

	res = prog.sell_gem()
	check(res["ok"], "shop: sell gem ok")
	check_eq(prog.hero["gems"], 1, "shop: gem count -1")
	check_eq(prog.hero["gold"], 50, "shop: gem sells for 25 (25 -> 50)")

	res = prog.sell_shard()
	check(res["ok"], "shop: sell shard ok")
	check_eq(prog.hero["shards"], 0, "shop: shard count -1")
	check_eq(prog.hero["gold"], 90, "shop: shard sells for 40 (50 -> 90)")

	res = prog.sell_shard()
	check(not res["ok"], "shop: sell shard at zero fails")
	check_eq(prog.hero["gold"], 90, "shop: failed sell adds nothing")

	prog.hero["gems"] = 0
	res = prog.sell_gem()
	check(not res["ok"], "shop: sell gem at zero fails")

	# Exact-price boundary: 15 gold buys a potion, leaving 0.
	prog.hero["gold"] = 15
	res = prog.buy_potion()
	check(res["ok"], "shop: exact gold buys potion")
	check_eq(prog.hero["gold"], 0, "shop: gold drained to 0")
	res = prog.buy_potion()
	check(not res["ok"], "shop: 0 gold cannot buy")

	# Generic dispatch (UI signals route through these).
	prog.hero["gold"] = 200
	prog.hero["gems"] = 1
	check(prog.buy("elixir")["ok"], "shop: buy('elixir') dispatch")
	check(prog.sell("gem")["ok"], "shop: sell('gem') dispatch")
	check(not prog.buy("sword")["ok"], "shop: buy unknown item fails")
	check(not prog.sell("potion")["ok"], "shop: sell non-sellable fails")

	# Prices are the spec consts.
	check_eq(Prog.POTION_PRICE, 15, "shop: POTION_PRICE 15")
	check_eq(Prog.ELIXIR_PRICE, 60, "shop: ELIXIR_PRICE 60")
	check_eq(Prog.GEM_SELL_PRICE, 25, "shop: GEM_SELL_PRICE 25")
	check_eq(Prog.SHARD_SELL_PRICE, 40, "shop: SHARD_SELL_PRICE 40")


func _test_elixir_use() -> void:
	var prog = fresh_prog()
	prog.hero["elixirs"] = 2
	prog.hero["hp"] = 10
	var res := prog.use_elixir()
	check(res["ok"], "elixir: use ok")
	check_eq(res["healed"], 80, "elixir: heals 80")
	check_eq(prog.hero["hp"], 90, "elixir: hp 10 -> 90")
	check_eq(prog.hero["elixirs"], 1, "elixir: consumed")
	prog.hero["hp"] = 95
	res = prog.use_elixir()
	check_eq(res["healed"], 5, "elixir: heal capped at max")
	check_eq(prog.hero["hp"], 100, "elixir: hp capped at 100")
	res = prog.use_elixir()
	check(not res["ok"], "elixir: none left fails")
	prog.hero["elixirs"] = 1
	res = prog.use_elixir()
	check(not res["ok"], "elixir: full HP rejected")
	check_eq(prog.hero["elixirs"], 1, "elixir: full-HP rejection consumes nothing")


func _test_save_roundtrip_v4() -> void:
	var prog = fresh_prog()
	prog.hero["level"] = 5
	prog.hero["gold"] = 321
	prog.hero["gems"] = 7
	prog.hero["shards"] = 4
	prog.hero["potions"] = 3
	prog.hero["elixirs"] = 2
	prog.hero["hp"] = 77
	prog.hero["total_victories"] = 11
	prog.unlock_next("glade")
	prog.unlock_next("caves")
	prog.grant_levelup_points(2)
	var inventory := GL.default_inventory()
	inventory["Slime Core"] = 6
	var quests := GL.default_quests()
	quests[0]["progress"] = 1

	var data := Prog.serialize(prog.hero, prog.state_dict(), inventory, 2, "frost", quests, 1, "crystal")
	check_eq(data["version"], 6, "save: version 6 (v7)")
	check_eq(data["current_area"], "frost", "save v4: current area stored")
	check(data.has("progression"), "save v4: progression block present")

	# Through real JSON (floats) and back.
	var parsed: Variant = JSON.parse_string(JSON.stringify(data))
	var state := Prog.deserialize(parsed)
	check_eq(state["version"], 6, "save: deserialized version 6 (v7)")
	check_eq(state["hero"]["level"], 5, "save v4: level round-trips")
	check(state["hero"]["level"] is int, "save v4: JSON float coerced to int")
	check_eq(state["hero"]["gold"], 321, "save v4: gold round-trips")
	check_eq(state["hero"]["elixirs"], 2, "save v4: elixirs round-trip")
	check_eq(state["hero"]["hp"], 77, "save v4: hp round-trips")
	check_eq(state["hero"]["total_victories"], 11, "save v4: victories round-trip")
	check_eq(int(state["inventory"]["Slime Core"]), 6, "save v4: inventory round-trips")
	check_eq(state["bosses_defeated"], 2, "save v4: bosses_defeated round-trips")
	check_eq(state["story_chapter"], 1, "save v4: story chapter round-trips")
	check_eq(state["selected_branch"], "crystal", "save v4: branch round-trips")
	check_eq(state["current_area"], "frost", "save v4: area round-trips")
	check_eq(state["progression"]["unlocked_areas"], ["glade", "caves", "frost"], "save v4: unlocks round-trip")
	check_eq(state["progression"]["bosses_cleared"], {"glade": true, "caves": true}, "save v4: bosses cleared round-trip")
	check_eq(state["progression"]["unspent_points"], 2, "save v4: pending points round-trip")
	check_eq(state["hero"]["unspent_points"], 2, "save v4: hero mirror matches")

	# Lossless: serialize(deserialize(x)) == x for v4 fields.
	var again := Prog.serialize(state["hero"], state["progression"], state["inventory"], state["bosses_defeated"], state["current_area"], state["quests"], state["story_chapter"], state["selected_branch"])
	check_eq(JSON.stringify(again), JSON.stringify(data), "save v4: round-trip is lossless")

	# Applying to a fresh Progression restores behavior.
	var prog2 = Prog.new(state["hero"])
	prog2.apply_state(state["progression"])
	check(prog2.is_unlocked("frost"), "save v4: applied unlocks work")
	check_eq(prog2.unlock_next("frost"), "peak", "save v4: chain continues after load")
	check_eq(prog2.unspent_points, 2, "save v4: applied points work")

	# Ridge alias in current_area normalizes to peak.
	var ridge_data := Prog.serialize(prog.hero, prog.state_dict(), inventory, 0, "ridge")
	check_eq(ridge_data["current_area"], "peak", "save v4: ridge current_area -> peak")


func _v3_save(total_victories: int, current_area: String = "glade") -> Dictionary:
	# Exactly the shape GameLogic.save_game() writes (schema v1, no
	# progression block, hero without elixirs/unspent_points).
	var hero := GL.make_hero()
	hero["level"] = 4
	hero["gold"] = 150
	hero["total_victories"] = total_victories
	return {
		"version": 1,
		"hero": hero,
		"inventory": GL.default_inventory(),
		"quests": GL.default_quests(),
		"current_area": current_area,
		"bosses_defeated": 1,
		"story_chapter": 1,
	}


func _test_migration_v3() -> void:
	# 8 victories: v3 had caves (3) + ridge (7) open -> frost+peak.
	var state := Prog.migrate_v3(_v3_save(8, "ridge"))
	check_eq(state["version"], 6, "migrate: version upgraded to 6 (v7)")
	check_eq(state["progression"]["unlocked_areas"], ["glade", "caves", "frost", "peak"], "migrate: 8 victories keeps caves+ridge-tier access")
	check_eq(state["progression"]["bosses_cleared"], {"glade": true, "caves": true, "frost": true}, "migrate: bosses inferred below highest unlock")
	check_eq(state["progression"]["unspent_points"], 0, "migrate: unspent defaults 0")
	check_eq(state["hero"]["elixirs"], 0, "migrate: elixirs default 0")
	check_eq(state["hero"]["gold"], 150, "migrate: hero fields preserved")
	check_eq(state["current_area"], "peak", "migrate: ridge current_area -> peak")
	check_eq(state["bosses_defeated"], 1, "migrate: bosses_defeated preserved")
	check_eq(state["story_chapter"], 1, "migrate: story chapter preserved")

	# Threshold boundaries.
	check_eq(Prog.migrate_v3(_v3_save(2))["progression"]["unlocked_areas"], ["glade"], "migrate: 2 victories -> glade only")
	check_eq(Prog.migrate_v3(_v3_save(3))["progression"]["unlocked_areas"], ["glade", "caves"], "migrate: 3 victories -> +caves")
	check_eq(Prog.migrate_v3(_v3_save(6))["progression"]["unlocked_areas"], ["glade", "caves"], "migrate: 6 victories -> still caves")
	check_eq(Prog.migrate_v3(_v3_save(13))["progression"]["unlocked_areas"], ["glade", "caves", "frost", "peak", "citadel"], "migrate: 13 victories -> all areas")

	# deserialize() dispatches legacy saves to migration automatically.
	var auto := Prog.deserialize(_v3_save(8))
	check_eq(auto["progression"]["unlocked_areas"], ["glade", "caves", "frost", "peak"], "migrate: deserialize auto-migrates v3")

	# Migrated state is playable: boss gate continues from peak.
	var prog = Prog.new(auto["hero"])
	prog.apply_state(auto["progression"])
	check(prog.is_unlocked("peak"), "migrate: applied state unlocks peak")
	check_eq(prog.unlock_next("peak"), "citadel", "migrate: peak boss opens citadel")

	# JSON-shaped v3 (floats everywhere) migrates cleanly too.
	var json_v3: Variant = JSON.parse_string(JSON.stringify(_v3_save(8)))
	var from_json := Prog.deserialize(json_v3)
	check(from_json["hero"]["total_victories"] is int, "migrate: JSON floats coerced")
	check_eq(from_json["progression"]["unlocked_areas"].size(), 4, "migrate: JSON v3 unlocks derived")


func _test_save_file_io() -> void:
	var path := "user://test_v4_progression_save.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	check(Prog.load_file(path).is_empty(), "file: missing file loads empty")

	var prog = fresh_prog()
	prog.hero["gold"] = 999
	prog.unlock_next("glade")
	prog.grant_levelup_points(1)
	check(Prog.save_file(path, prog.hero, prog.state_dict(), GL.default_inventory(), 1, "caves", GL.default_quests(), 0, ""), "file: save_file succeeds")

	var state := Prog.load_file(path)
	check_eq(state["hero"]["gold"], 999, "file: gold round-trips through disk")
	check_eq(state["progression"]["unlocked_areas"], ["glade", "caves"], "file: unlocks round-trip through disk")
	check_eq(state["progression"]["unspent_points"], 1, "file: points round-trip through disk")
	check_eq(state["current_area"], "caves", "file: area round-trips through disk")

	# A v3 file on disk loads migrated.
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(_v3_save(8, "caves")))
	f.close()
	state = Prog.load_file(path)
	check_eq(state["version"], 6, "file: v3 file loads as v6")
	check_eq(state["progression"]["unlocked_areas"].size(), 4, "file: v3 file unlocks migrated")
	DirAccess.remove_absolute(path)


# ---------------------------------------------------------------------------
# UI smoke tests: build real Controls headless, drive signals, check state.
# ---------------------------------------------------------------------------

func _find_named(root: Node, node_name: String) -> Node:
	if root.name == node_name:
		return root
	for child in root.get_children():
		var found := _find_named(child, node_name)
		if found != null:
			return found
	return null


func _test_map_ui() -> void:
	var chosen: Array = []
	var map = MapScr.new()
	map.area_chosen.connect(func(area_id: String) -> void: chosen.append(area_id))
	var state := {
		"current_area": "caves",
		"progression": {"unlocked_areas": ["glade", "caves"], "bosses_cleared": {"glade": true}, "unspent_points": 0},
		"hero": GL.make_hero(),
	}
	var built = map.build(state)
	check(built == map, "map UI: build returns the screen")
	check(built is Control, "map UI: build returns a Control")

	var glade_btn := _find_named(map, "Node_glade") as Button
	var caves_btn := _find_named(map, "Node_caves") as Button
	var frost_btn := _find_named(map, "Node_frost") as Button
	var citadel_btn := _find_named(map, "Node_citadel") as Button
	check(glade_btn != null and caves_btn != null and frost_btn != null and citadel_btn != null, "map UI: all 5 area nodes exist")
	check(not glade_btn.disabled, "map UI: unlocked node enabled")
	check(glade_btn.text.contains("Ashen Glade"), "map UI: node shows area name")
	check(glade_btn.text.contains("quiet forest"), "map UI: node shows subtitle")
	check(glade_btn.text.contains("BOSS CLEARED"), "map UI: cleared boss marked")
	check(caves_btn.text.contains("YOU ARE HERE"), "map UI: current area highlighted")
	check(not frost_btn.disabled, "map UI: locked node tappable (opens lock preview)")
	check(frost_btn.text.contains("LOCKED"), "map UI: locked node labeled")
	check(frost_btn.text.contains("Defeat the Whispering boss"), "map UI: locked node shows unlock hint")
	check_eq(glade_btn.custom_minimum_size.y, 216.0, "map UI: node touch height 216")
	check(_find_named(map, "Medallion_glade") != null, "map UI: area medallion exists")
	check((_find_named(map, "BossBadge_glade") as Label).text == "✓", "map UI: cleared boss badge is a check")
	check((_find_named(map, "BossBadge_caves") as Label).text == "BOSS", "map UI: uncleared boss badge shown")
	check_eq(map.hero_token_area(), "caves", "map UI: hero token docked at current area")

	# B2: node tap opens the preview; Enter emits area_chosen.
	caves_btn.pressed.emit()
	check(map.is_preview_open(), "map UI: node tap opens preview")
	check_eq(chosen, [], "map UI: node tap alone does not travel")
	(_find_named(map, "PreviewEnter") as Button).pressed.emit()
	check_eq(chosen, ["caves"], "map UI: preview Enter emits area_chosen")
	check(not map.is_preview_open(), "map UI: preview closes on Enter")

	# Refresh unlocks frost in place.
	state["progression"]["unlocked_areas"] = ["glade", "caves", "frost"]
	state["progression"]["bosses_cleared"] = {"glade": true, "caves": true}
	state["current_area"] = "frost"
	map.refresh(state)
	check(not frost_btn.disabled, "map UI: refresh unlocks node")
	check(frost_btn.text.contains("YOU ARE HERE"), "map UI: refresh moves current marker")
	check(caves_btn.text.contains("BOSS CLEARED"), "map UI: refresh marks cleared boss")
	check_eq(map.hero_token_area(), "frost", "map UI: refresh moves hero token")
	var token := _find_named(map, "HeroToken")
	check(token != null and token.get_parent() != null and token.get_parent().name == "TokenAnchor_frost", "map UI: token docked under frost anchor")
	map.free()


func _test_levelup_panel_ui() -> void:
	var allocated: Array = []
	var closed_count := [0]
	var map = MapScr.new()
	map.allocate_requested.connect(func(stat: String) -> void: allocated.append(stat))
	map.levelup_closed.connect(func() -> void: closed_count[0] += 1)
	var hero := GL.make_hero()
	var panel = map.build_levelup_panel(2, hero)
	check(panel is Control, "levelup UI: panel is a Control")
	var atk_btn := _find_named(panel, "Alloc_attack") as Button
	var hp_btn := _find_named(panel, "Alloc_max_hp") as Button
	var crit_btn := _find_named(panel, "Alloc_crit") as Button
	check(atk_btn != null and hp_btn != null and crit_btn != null, "levelup UI: 4 stat buttons exist (incl crit)")
	check(not atk_btn.disabled, "levelup UI: buttons enabled with points")
	check((_find_named(panel, "AllocPreview_attack") as Label).text == "ATK 18 → 20", "levelup UI: attack preview shows current -> new")
	check((_find_named(panel, "AllocPreview_crit") as Label).text == "Crit 15% → 17%", "levelup UI: crit preview shows current -> new")
	atk_btn.pressed.emit()
	check_eq(allocated, ["attack"], "levelup UI: attack emits allocate_requested")
	crit_btn.pressed.emit()
	check_eq(allocated, ["attack", "crit"], "levelup UI: crit emits allocate_requested")
	# Crit cap: at 10 crit points the crit button disables with MAX preview.
	map.refresh_levelup(2, hero, {"crit_points": 10})
	check(crit_btn.disabled, "levelup UI: crit disables at allocation cap")
	check((_find_named(panel, "AllocPreview_crit") as Label).text.contains("MAX"), "levelup UI: crit preview shows MAX at cap")
	check(not atk_btn.disabled, "levelup UI: other stats stay enabled at crit cap")
	map.refresh_levelup(0, hero)
	check(atk_btn.disabled, "levelup UI: buttons disable at 0 points")
	(_find_named(panel, "LevelUpLater") as Button).pressed.emit()
	check_eq(closed_count[0], 1, "levelup UI: Later emits levelup_closed")
	panel.free()
	map.free()


func _test_shop_ui() -> void:
	var buys: Array = []
	var sells: Array = []
	var closed_count := [0]
	var shop = ShopScr.new()
	shop.buy_requested.connect(func(item: String) -> void: buys.append(item))
	shop.sell_requested.connect(func(item: String) -> void: sells.append(item))
	shop.closed.connect(func() -> void: closed_count[0] += 1)
	var hero := GL.make_hero()
	hero["gold"] = 20
	hero["gems"] = 0
	hero["shards"] = 3
	hero["potions"] = 2
	hero["elixirs"] = 0
	shop.build({"hero": hero})

	var buy_potion := _find_named(shop, "Buy_potion") as Button
	var buy_elixir := _find_named(shop, "Buy_elixir") as Button
	var buy_whetstone := _find_named(shop, "Buy_whetstone") as Button
	var buy_focus := _find_named(shop, "Buy_focus_charm") as Button
	var sell_gem := _find_named(shop, "Sell_gem") as Button
	var sell_shard := _find_named(shop, "Sell_shard") as Button
	check(buy_potion != null and buy_elixir != null and sell_gem != null and sell_shard != null, "shop UI: original 4 rows exist")
	check(buy_whetstone != null and buy_focus != null, "shop UI: whetstone + focus rows exist")
	check(_find_named(shop, "Medallion_whetstone") != null, "shop UI: item medallion exists")
	check(not buy_potion.disabled, "shop UI: potion affordable at 20 gold")
	check(buy_elixir.disabled, "shop UI: elixir unaffordable at 20 gold")
	check(buy_whetstone.disabled, "shop UI: whetstone unaffordable at 20 gold")
	check(buy_focus.disabled, "shop UI: focus charm unaffordable at 20 gold")
	check(sell_gem.disabled, "shop UI: gem sell disabled at 0 gems")
	check(not sell_shard.disabled, "shop UI: shard sell enabled at 3 shards")
	check(buy_potion.text.contains("15g"), "shop UI: potion price shown")
	check(buy_whetstone.text.contains("40g"), "shop UI: whetstone price shown")
	check(sell_shard.text.contains("40g"), "shop UI: shard price shown")

	# B2 two-tap confirm: first tap arms, second tap buys.
	buy_potion.pressed.emit()
	check_eq(buys, [], "shop UI: first Buy tap does not buy yet")
	check_eq(shop.confirm_pending(), "potion", "shop UI: first tap arms confirm")
	check(buy_potion.text.contains("Confirm"), "shop UI: armed button shows Confirm")
	buy_potion.pressed.emit()
	check_eq(buys, ["potion"], "shop UI: second Buy tap emits buy_requested")
	check_eq(shop.confirm_pending(), "", "shop UI: confirm clears after buy")
	sell_shard.pressed.emit()
	check_eq(sells, ["shard"], "shop UI: Sell emits immediately (no confirm)")

	# Refresh after a transaction flips enablement.
	hero["gold"] = 500
	hero["gems"] = 1
	shop.refresh({"hero": hero})
	check(not buy_elixir.disabled, "shop UI: refresh enables elixir at 500 gold")
	check(not sell_gem.disabled, "shop UI: refresh enables gem sell")
	check(not buy_whetstone.disabled, "shop UI: refresh enables whetstone at 500 gold")

	# Confirm expiry: armed confirm lapses after CONFIRM_SECONDS.
	buy_elixir.pressed.emit()
	check_eq(shop.confirm_pending(), "elixir", "shop UI: elixir confirm armed")
	shop._check_confirm_expiry(shop._confirm_deadline_ms + 1)
	check_eq(shop.confirm_pending(), "", "shop UI: confirm expires")
	check(buy_elixir.text.contains("60g"), "shop UI: expired confirm restores price text")
	buy_elixir.pressed.emit()
	check_eq(buys, ["potion"], "shop UI: tap after expiry re-arms instead of buying")

	# Stock gating: whetstone stock 0 disables its Buy.
	shop.refresh({"hero": hero, "progression": {"shop_stock": {"whetstone": 0, "focus_charm": 1}}})
	check(buy_whetstone.disabled, "shop UI: whetstone disabled at 0 stock")
	check((_find_named(shop, "Count_whetstone") as Label).text.contains("Stock: 0"), "shop UI: whetstone stock shown")
	check_eq(shop.confirm_pending(), "", "shop UI: refresh disarms confirm")

	# notify_purchase_result emits purchase_completed on success only.
	var completed: Array = []
	shop.purchase_completed.connect(func(item: String) -> void: completed.append(item))
	shop.notify_purchase_result("potion", {"ok": true, "message": "Bought a potion for 15 gold."})
	shop.notify_purchase_result("elixir", {"ok": false, "message": "Not enough gold."})
	check_eq(completed, ["potion"], "shop UI: purchase_completed fires on ok only")

	shop.show_message("Bought a potion for 15 gold.")
	(_find_named(shop, "CloseButton") as Button).pressed.emit()
	check_eq(closed_count[0], 1, "shop UI: Close emits closed")
	shop.free()


# ---------------------------------------------------------------------------
# B2: first-clear rewards, charms, crit, XP, whetstone, focus, save, UI
# ---------------------------------------------------------------------------

func _test_first_clear_rewards() -> void:
	var prog = fresh_prog()
	check_eq(prog.hero["gems"], 10, "first-clear: hero starts with 10 gems")
	check(prog.can_grind("glade"), "first-clear: unlocked area can grind")
	check(not prog.can_grind("caves"), "first-clear: locked area cannot grind")

	var res := prog.on_boss_victory("glade")
	check(res["ok"], "first-clear: glade boss victory ok")
	check(res["first_clear"], "first-clear: glade first clear flagged")
	check_eq(res["gems"], 15, "first-clear: +15 gems reported")
	check_eq(prog.hero["gems"], 25, "first-clear: gems paid (10 -> 25)")
	check_eq(res["charm"], "ember_charm", "first-clear: Ember Charm granted")
	check_eq(res["charm_name"], "Ember Charm", "first-clear: charm name reported")
	check(prog.has_charm("ember_charm"), "first-clear: charm owned")
	check(absf(prog.charm_crit_bonus() - 0.05) < 0.0001, "first-clear: Ember Charm +5% crit")
	check(absf(prog.effective_crit_chance() - 0.20) < 0.0001, "first-clear: effective crit 15+5=20%")
	check(prog.is_first_cleared("glade"), "first-clear: first_clears recorded")
	check_eq(res["unlocked"], "caves", "first-clear: next area still unlocks")

	# Repeat clear: no second reward.
	res = prog.on_boss_victory("glade")
	check(res["ok"], "first-clear: repeat clear ok")
	check(not res["first_clear"], "first-clear: repeat is not a first clear")
	check_eq(res["gems"], 0, "first-clear: repeat pays no gems")
	check_eq(res["charm"], "", "first-clear: repeat grants no charm")
	check_eq(prog.hero["gems"], 25, "first-clear: repeat leaves gems alone")
	check_eq(prog.charms_owned.size(), 1, "first-clear: charm not duplicated")

	# Caves: Stoneheart +2 DEF applied to hero.
	var def_before: int = prog.hero["defense"]
	res = prog.on_boss_victory("caves")
	check_eq(res["charm"], "stoneheart_charm", "first-clear: Stoneheart Charm granted")
	check_eq(prog.hero["defense"], def_before + 2, "first-clear: Stoneheart +2 DEF applied")

	# Frost: Frostward +10 max HP and heal 10.
	prog.hero["hp"] = 50
	var max_before: int = prog.hero["max_hp"]
	res = prog.on_boss_victory("frost")
	check_eq(res["charm"], "frostward_charm", "first-clear: Frostward Charm granted")
	check_eq(prog.hero["max_hp"], max_before + 10, "first-clear: Frostward +10 max HP")
	check_eq(prog.hero["hp"], 60, "first-clear: Frostward heals 10")

	# Peak: Stormcaller +3 ATK.
	var atk_before: int = prog.hero["attack"]
	res = prog.on_boss_victory("peak")
	check_eq(res["charm"], "stormcaller_charm", "first-clear: Stormcaller Charm granted")
	check_eq(prog.hero["attack"], atk_before + 3, "first-clear: Stormcaller +3 ATK applied")

	# Citadel: Obsidian Crown +5% crit and +2 DEF.
	def_before = prog.hero["defense"]
	res = prog.on_boss_victory("citadel")
	check_eq(res["charm"], "obsidian_crown", "first-clear: Obsidian Crown granted")
	check_eq(prog.hero["defense"], def_before + 2, "first-clear: Crown +2 DEF applied")
	check(absf(prog.charm_crit_bonus() - 0.10) < 0.0001, "first-clear: charm crit totals +10%")
	check(absf(prog.effective_crit_chance() - 0.25) < 0.0001, "first-clear: effective crit 15+10=25%")
	check_eq(prog.charms_owned.size(), 5, "first-clear: all 5 charms owned")
	check_eq(prog.hero["gems"], 10 + 5 * 15, "first-clear: 5 gem bursts paid")

	# Locked-area victory pays nothing.
	prog = fresh_prog()
	res = prog.on_boss_victory("citadel")
	check(not res["ok"], "first-clear: locked boss victory fails")
	check_eq(prog.hero["gems"], 10, "first-clear: locked victory pays no gems")
	check(prog.charms_owned.is_empty(), "first-clear: locked victory grants no charm")

	# Reward preview statics agree with grants.
	var reward := Prog.first_clear_reward("frost")
	check_eq(reward["gems"], 15, "first-clear: preview gems 15")
	check_eq(reward["charm_name"], "Frostward Charm", "first-clear: preview charm name")
	check_eq(Prog.recommended_level("citadel"), 10, "first-clear: recommended level default")


func _test_crit_allocation() -> void:
	var prog = fresh_prog()
	prog.grant_levelup_points(3)
	var res := prog.allocate("crit")
	check(res["ok"], "crit: allocation ok")
	check_eq(prog.crit_points, 1, "crit: point recorded")
	check(absf(prog.allocation_crit_bonus() - 0.02) < 0.0001, "crit: +2% per point")
	check(absf(prog.effective_crit_chance() - 0.17) < 0.0001, "crit: effective 15+2=17%")
	check(absf(float(res["effective_crit_chance"]) - 0.17) < 0.0001, "crit: result reports effective crit")
	prog.allocate("crit")
	prog.allocate("crit")
	check(absf(prog.effective_crit_chance() - 0.21) < 0.0001, "crit: 3 points -> 21%")

	# Cap: +20% from allocation (10 points); the 11th fails, spends nothing.
	prog.grant_levelup_points(10)
	for i in 7:
		prog.allocate("crit")
	check_eq(prog.crit_points, 10, "crit: 10 points at cap")
	check(absf(prog.allocation_crit_bonus() - 0.20) < 0.0001, "crit: allocation bonus capped at 20%")
	var points_before: int = prog.unspent_points
	res = prog.allocate("crit")
	check(not res["ok"], "crit: 11th point rejected at cap")
	check_eq(prog.unspent_points, points_before, "crit: capped allocation spends nothing")
	check_eq(prog.crit_points, 10, "crit: cap holds")

	# Effective crit clamps to GameLogic's 0.50 ceiling.
	check(absf(prog.effective_crit_chance(0.45) - 0.50) < 0.0001, "crit: effective clamps to 50%")
	# Aliases normalize.
	prog = fresh_prog()
	prog.grant_levelup_points(1)
	check(prog.allocate(" Critical ")["ok"], "crit: 'critical' alias accepted")


func _test_xp_progress() -> void:
	# Mirrors GameLogic._process_victory: threshold = level * 40.
	for level in range(1, 9):
		var hero := GL.make_hero()
		hero["level"] = level
		hero["xp"] = 0
		var p := Prog.xp_progress_for(hero)
		check_eq(p["xp_to_next"], level * 40, "xp: threshold level %d = %d" % [level, level * 40])
		check_eq(p["fraction"], 0.0, "xp: fraction 0 at level start")
	var hero := GL.make_hero()
	hero["level"] = 3
	hero["xp"] = 60
	var p := Prog.xp_progress_for(hero)
	check_eq(p["level"], 3, "xp: level reported")
	check_eq(p["xp"], 60, "xp: xp reported")
	check_eq(p["xp_to_next"], 120, "xp: level 3 needs 120")
	check(absf(float(p["fraction"]) - 0.5) < 0.0001, "xp: fraction 60/120 = 0.5")
	check_eq(p["xp_remaining"], 60, "xp: remaining 60")
	hero["xp"] = 119
	p = Prog.xp_progress_for(hero)
	check_eq(p["xp_remaining"], 1, "xp: 1 XP from level 4")
	# Instance form uses the bound hero.
	var prog = Prog.new(hero)
	check_eq(prog.xp_progress()["xp_to_next"], 120, "xp: instance form uses bound hero")
	# Cross-check against a real GameLogic level-up boundary: at xp ==
	# threshold the GL loop levels up (xp -= threshold), so fraction 1.0
	# is exactly the level-up point.
	hero["level"] = 1
	hero["xp"] = 40
	check_eq(Prog.xp_progress_for(hero)["fraction"], 1.0, "xp: fraction 1.0 at GL level-up threshold")


func _test_whetstone_lifecycle() -> void:
	var prog = fresh_prog()
	prog.hero["gold"] = 200
	check_eq(prog.stock("whetstone"), 3, "whetstone: starts at stock 3")
	var res := prog.buy_whetstone()
	check(res["ok"], "whetstone: buy ok")
	check_eq(prog.hero["gold"], 160, "whetstone: costs 40 (200 -> 160)")
	check_eq(prog.stock("whetstone"), 2, "whetstone: stock decremented")
	check_eq(prog.temp_attack_bonus(), 3, "whetstone: +3 ATK armed")
	check_eq(prog.temp_battles_remaining(), 1, "whetstone: 1 battle armed")

	# Battle start folds the bonus in exactly once.
	var atk_before: int = prog.hero["attack"]
	check_eq(prog.apply_battle_buffs(), 3, "whetstone: battle start applies +3")
	check_eq(prog.hero["attack"], atk_before + 3, "whetstone: hero ATK raised")
	check_eq(prog.apply_battle_buffs(), 0, "whetstone: second apply is a no-op")
	check_eq(prog.hero["attack"], atk_before + 3, "whetstone: no double-apply")
	# Battle end removes it and expires the buff.
	var cleared := prog.clear_battle_buffs()
	check_eq(cleared["removed"], 3, "whetstone: battle end removes +3")
	check(cleared["expired"], "whetstone: buff expires after its battle")
	check_eq(prog.hero["attack"], atk_before, "whetstone: hero ATK restored")
	check_eq(prog.temp_attack_bonus(), 0, "whetstone: bonus gone after expiry")
	check_eq(prog.apply_battle_buffs(), 0, "whetstone: nothing to apply after expiry")

	# Duration stacks, bonus does not.
	prog.buy_whetstone()
	prog.buy_whetstone()
	check_eq(prog.temp_battles_remaining(), 2, "whetstone: two buys stack duration")
	check_eq(prog.temp_attack_bonus(), 3, "whetstone: bonus stays +3 (no stacking)")
	check_eq(prog.stock("whetstone"), 0, "whetstone: stock drained")
	res = prog.buy_whetstone()
	check(not res["ok"], "whetstone: buy at 0 stock fails")
	prog.apply_battle_buffs()
	cleared = prog.clear_battle_buffs()
	check(not cleared["expired"], "whetstone: first of 2 battles does not expire")
	check_eq(prog.temp_attack_bonus(), 3, "whetstone: still armed for battle 2")
	prog.apply_battle_buffs()
	cleared = prog.clear_battle_buffs()
	check(cleared["expired"], "whetstone: expires after battle 2")

	# Boss clear restocks +1 (capped at 3).
	check_eq(prog.stock("whetstone"), 0, "whetstone: stock still 0 before boss")
	var boss := prog.on_boss_victory("glade")
	check_eq(boss["restocked"]["whetstone"], 1, "whetstone: boss clear restocks +1")
	prog.restock_shop()
	prog.restock_shop()
	prog.restock_shop()
	check_eq(prog.stock("whetstone"), 3, "whetstone: restock caps at 3")

	# buy() dispatch reaches the whetstone.
	check(prog.buy("whetstone")["ok"], "whetstone: buy('whetstone') dispatch")


func _test_focus_charm_shop() -> void:
	var prog = fresh_prog()
	prog.hero["gold"] = 500
	check_eq(prog.stock("focus_charm"), 1, "focus: starts at stock 1")
	var res := prog.buy_focus_charm()
	check(res["ok"], "focus: buy ok")
	check_eq(prog.hero["gold"], 380, "focus: costs 120 (500 -> 380)")
	check_eq(prog.focus_charms, 1, "focus: charm carried")
	check_eq(prog.stock("focus_charm"), 0, "focus: stock consumed")
	check(absf(prog.effective_crit_chance() - 0.18) < 0.0001, "focus: +3% crit (15 -> 18)")
	res = prog.buy_focus_charm()
	check(not res["ok"], "focus: out-of-stock buy fails")
	check_eq(prog.hero["gold"], 380, "focus: failed buy spends nothing")

	# Boss clear restocks the charm; max 3 carried.
	prog.on_boss_victory("glade")
	check_eq(prog.stock("focus_charm"), 1, "focus: boss clear restocks charm")
	prog.buy_focus_charm()
	prog.on_boss_victory("caves")
	prog.buy_focus_charm()
	check_eq(prog.focus_charms, 3, "focus: 3 charms carried")
	check(absf(float(prog.crit_breakdown()["focus"]) - 0.09) < 0.0001, "focus: 3 charms = +9% crit")
	prog.on_boss_victory("frost")
	res = prog.buy_focus_charm()
	check(not res["ok"], "focus: 4th charm rejected at max 3")
	check_eq(prog.focus_charms, 3, "focus: max holds")
	check(prog.buy("charm_of_focus")["ok"] == false, "focus: alias dispatch reaches focus buy")


func _test_save_b2() -> void:
	var prog = fresh_prog()
	prog.hero["gold"] = 400
	prog.on_boss_victory("glade")
	prog.on_boss_victory("caves")
	prog.grant_levelup_points(5)
	prog.allocate("crit")
	prog.allocate("crit")
	prog.buy_whetstone()
	prog.apply_battle_buffs() # mid-battle save: temp_applied must persist
	prog.buy_focus_charm()
	var data := Prog.serialize(prog.hero, prog.state_dict(), GL.default_inventory(), 2, "frost", GL.default_quests(), 0, "")
	var parsed: Variant = JSON.parse_string(JSON.stringify(data))
	var state := Prog.deserialize(parsed)
	var block: Dictionary = state["progression"]
	check_eq(block["charms_owned"], ["ember_charm", "stoneheart_charm"], "save b2: charms round-trip")
	check_eq(block["first_clears"], {"glade": true, "caves": true}, "save b2: first_clears round-trip")
	check_eq(block["crit_points"], 2, "save b2: crit_points round-trip")
	check_eq(block["focus_charms"], 1, "save b2: focus charms round-trip")
	check_eq(block["temp_atk_bonus"], 3, "save b2: temp bonus round-trips")
	check_eq(block["temp_atk_battles"], 1, "save b2: temp battles round-trip")
	check_eq(block["temp_applied"], 3, "save b2: temp_applied round-trips")
	check_eq(block["shop_stock"], {"whetstone": 2, "focus_charm": 0}, "save b2: shop stock round-trips")

	# Lossless through a second serialize.
	var again := Prog.serialize(state["hero"], state["progression"], state["inventory"], state["bosses_defeated"], state["current_area"], state["quests"], state["story_chapter"], state["selected_branch"])
	check_eq(JSON.stringify(again), JSON.stringify(data), "save b2: round-trip is lossless")

	# Applied state behaves: crit math + mid-battle buff removal.
	var prog2 = Prog.new(state["hero"])
	prog2.apply_state(state["progression"])
	check(absf(prog2.effective_crit_chance() - 0.27) < 0.0001, "save b2: crit 15+5+3+4=27% after load")
	var atk_loaded: int = prog2.hero["attack"]
	prog2.clear_battle_buffs()
	check_eq(prog2.hero["attack"], atk_loaded - 3, "save b2: loaded temp buff removes cleanly")
	var res := prog2.on_boss_victory("glade")
	check(not res["first_clear"], "save b2: loaded first clear does not re-pay")

	# Migration defaults: empty charms/crit/first_clears, full stock.
	var migrated := Prog.migrate_v3(_v3_save(8))
	check_eq(migrated["progression"]["charms_owned"], [], "save b2: migration charms default empty")
	check_eq(migrated["progression"]["crit_points"], 0, "save b2: migration crit defaults 0")
	check_eq(migrated["progression"]["first_clears"], {}, "save b2: migration first_clears default empty")
	check_eq(migrated["progression"]["shop_stock"], {"whetstone": 3, "focus_charm": 1}, "save b2: migration stock full")
	check_eq(migrated["progression"]["temp_atk_bonus"], 0, "save b2: migration temp buff inactive")


func _test_map_preview_ui() -> void:
	var chosen: Array = []
	var previewed: Array = []
	var map = MapScr.new()
	map.area_chosen.connect(func(area_id: String) -> void: chosen.append(area_id))
	map.preview_requested.connect(func(area_id: String) -> void: previewed.append(area_id))
	var hero := GL.make_hero()
	hero["level"] = 4
	var state := {
		"current_area": "caves",
		"hero": hero,
		"progression": {"unlocked_areas": ["glade", "caves"], "bosses_cleared": {"glade": true},
			"first_clears": {"glade": true}, "unspent_points": 0},
		"area_enemies": {"caves": ["Ember Imp", "Stone Golem"]},
		"area_bosses": {"caves": "Cave Test Boss"},
		"recommended_levels": {"caves": 4},
	}
	map.build(state)

	# Locked preview: lock requirement instead of Enter.
	(_find_named(map, "Node_frost") as Button).pressed.emit()
	check(map.is_preview_open(), "preview: locked node opens preview")
	check_eq(previewed, ["frost"], "preview: preview_requested emitted")
	check_eq(map.preview_area(), "frost", "preview: preview area tracked")
	check(not (_find_named(map, "PreviewEnter") as Button).visible, "preview: locked preview hides Enter")
	var lock_label := _find_named(map, "PreviewLock") as Label
	check(lock_label.visible and lock_label.text.contains("Defeat the Whispering boss"), "preview: lock requirement shown")
	check((_find_named(map, "PreviewTitle") as Label).text == "Frostfall Hollow", "preview: area name shown")
	check((_find_named(map, "PreviewEnemies") as Label).text.contains("Frost Slime"), "preview: default enemy roster shown")
	check((_find_named(map, "PreviewRewards") as Label).text.contains("Frostward Charm"), "preview: first-clear reward hinted")
	(_find_named(map, "PreviewClose") as Button).pressed.emit()
	check(not map.is_preview_open(), "preview: Close hides preview")
	check_eq(chosen, [], "preview: locked preview never travels")

	# Unlocked preview: coordinator-supplied data wins; Enter travels.
	(_find_named(map, "Node_caves") as Button).pressed.emit()
	check((_find_named(map, "PreviewEnemies") as Label).text.contains("Stone Golem"), "preview: supplied enemies shown")
	check((_find_named(map, "PreviewBoss") as Label).text.contains("Cave Test Boss"), "preview: supplied boss shown")
	check((_find_named(map, "PreviewLevel") as Label).text.contains("Recommended level: 4"), "preview: supplied recommended level shown")
	check((_find_named(map, "PreviewLevel") as Label).text.contains("Your level: 4"), "preview: hero level shown")
	check((_find_named(map, "PreviewEnter") as Button).visible, "preview: unlocked preview shows Enter")
	(_find_named(map, "PreviewEnter") as Button).pressed.emit()
	check_eq(chosen, ["caves"], "preview: Enter emits area_chosen")

	# Cleared area preview: grind hint instead of first-clear reward.
	(_find_named(map, "Node_glade") as Button).pressed.emit()
	check((_find_named(map, "PreviewRewards") as Label).text.contains("grind freely"), "preview: cleared area shows grind hint")
	check((_find_named(map, "PreviewBoss") as Label).text.contains("defeated"), "preview: cleared boss marked defeated")
	map.free()


func _test_inventory_strip() -> void:
	var potion_uses := [0]
	var elixir_uses := [0]
	var hero := GL.make_hero()
	hero["potions"] = 2
	hero["elixirs"] = 0
	var strip = ShopScr.build_inventory_strip(hero)
	check(strip is Control, "strip: builder returns a Control")
	strip.use_potion_requested.connect(func() -> void: potion_uses[0] += 1)
	strip.use_elixir_requested.connect(func() -> void: elixir_uses[0] += 1)
	var potion_btn := _find_named(strip, "StripPotion") as Button
	var elixir_btn := _find_named(strip, "StripElixir") as Button
	check(potion_btn != null and elixir_btn != null, "strip: both item buttons exist")
	check(not potion_btn.disabled, "strip: potion enabled at 2")
	check(elixir_btn.disabled, "strip: elixir disabled at 0")
	check((potion_btn.get_node("Count") as Label).text == "x 2", "strip: potion count shown")
	potion_btn.pressed.emit()
	check_eq(potion_uses[0], 1, "strip: potion tap emits use_potion_requested")
	hero["potions"] = 0
	hero["elixirs"] = 1
	strip.refresh_counts(hero)
	check(potion_btn.disabled, "strip: potion disables at 0 after refresh")
	check(not elixir_btn.disabled, "strip: elixir enables after refresh")
	elixir_btn.pressed.emit()
	check_eq(elixir_uses[0], 1, "strip: elixir tap emits use_elixir_requested")
	strip.free()


func _test_hero_screen() -> void:
	var closed_count := [0]
	var screen = HeroScr.new()
	screen.closed.connect(func() -> void: closed_count[0] += 1)
	var hero := GL.make_hero()
	hero["level"] = 3
	hero["xp"] = 60
	hero["attack"] = 24
	hero["gold"] = 321
	hero["potions"] = 4
	hero["elixirs"] = 1
	var state := {"hero": hero, "progression": {
		"charms_owned": ["ember_charm"], "crit_points": 2, "focus_charms": 1,
		"temp_atk_bonus": 3, "temp_atk_battles": 1}}
	var built = screen.build(state)
	check(built == screen, "hero UI: build returns the screen")
	check((_find_named(screen, "HeroName") as Label).text.contains("Level 3"), "hero UI: name + level shown")
	var xp_bar := _find_named(screen, "XpBar") as ProgressBar
	check(xp_bar != null, "hero UI: XP bar exists")
	check_eq(int(xp_bar.max_value), 120, "hero UI: XP bar max = level*40")
	check_eq(int(xp_bar.value), 60, "hero UI: XP bar value = xp")
	check((_find_named(screen, "XpLabel") as Label).text.contains("XP 60/120"), "hero UI: XP x/y label shown")
	check((_find_named(screen, "Stat_attack") as Label).text == "24", "hero UI: ATK stat shown")
	check((_find_named(screen, "Stat_crit") as Label).text == "27%", "hero UI: crit 15+5+3+4=27%")
	check((_find_named(screen, "Stat_gold") as Label).text == "321", "hero UI: gold stat shown")
	check((_find_named(screen, "Stat_potions") as Label).text == "4", "hero UI: potions stat shown")
	check((_find_named(screen, "Stat_elixirs") as Label).text == "1", "hero UI: elixirs stat shown")
	check((_find_named(screen, "Charm_ember_charm") as Label).text.contains("✓"), "hero UI: owned charm checked")
	check((_find_named(screen, "Charm_obsidian_crown") as Label).text.contains("defeat the Obsidian boss"), "hero UI: locked charm shows source")
	check((_find_named(screen, "Charm_focus") as Label).text.contains("x1"), "hero UI: focus charm count shown")
	check((_find_named(screen, "BuffLabel") as Label).visible, "hero UI: active whetstone buff shown")
	# Refresh updates in place.
	hero["xp"] = 119
	screen.refresh(state)
	check_eq(int(xp_bar.value), 119, "hero UI: refresh updates XP bar")
	(_find_named(screen, "CloseButton") as Button).pressed.emit()
	check_eq(closed_count[0], 1, "hero UI: Close emits closed")
	screen.free()
