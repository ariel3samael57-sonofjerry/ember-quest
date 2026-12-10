extends SceneTree

# Preloads (not global class names) so the test runs even before the
# project has generated its global script class cache (test_logic.gd style).
const Ch2 := preload("chapter2_v7.gd")
const AreasCh2 := preload("areas_ch2_v7.gd")
const GL := preload("game_logic.gd")
const Story := preload("story_v5.gd")

## Headless tests for Ember Quest v7 Chapter 2 (chapter2_v7.gd data +
## areas_ch2_v7.gd stage builders): area/enemy/boss/quest counts and field
## shapes, citadel gating, the no-double-prefix naming rule, asset
## existence, quest chain order, music keys, dialogue pools, story panels,
## and stage-builder return shape.
## Run:  godot --headless -s res://test_v7_chapter2.gd
##   e.g. ../godot-toolchain/Godot_v4.7-stable_linux.x86_64 --headless -s test_v7_chapter2.gd
## Exits 0 when all checks pass, 1 otherwise.

var _passed := 0
var _failed := 0


func _init() -> void:
	_test_areas()
	_test_gating()
	_test_enemies()
	_test_bosses()
	_test_quests()
	_test_story_dialogue_music()
	_test_stage_builders()
	print("TEST_V7_CHAPTER2: %d passed, %d failed" % [_passed, _failed])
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


# ---------------------------------------------------------------------------
func _test_areas() -> void:
	check_eq(Ch2.AREAS_CH2.size(), 3, "areas: exactly 3 Chapter 2 areas")
	check_eq(Ch2.AREA_ORDER_CH2, ["harbor", "library", "summit"], "areas: travel order harbor/library/summit")
	var expected := {
		"harbor": {"name": "Sunken Harbor", "enemy_scale": 9, "unlock_victories": 20, "recommended_level": 12},
		"library": {"name": "Ashen Library", "enemy_scale": 11, "unlock_victories": 26, "recommended_level": 14},
		"summit": {"name": "Starfall Summit", "enemy_scale": 13, "unlock_victories": 33, "recommended_level": 16},
	}
	var citadel_scale := int(GL.area_by_id("citadel")["enemy_scale"])
	var citadel_unlock := int(GL.area_by_id("citadel")["unlock_victories"])
	for area in Ch2.AREAS_CH2:
		var id := String(area["id"])
		# Field shape matches game_logic AREAS + chapter extras.
		for field in ["id", "name", "subtitle", "unlock_victories", "enemy_scale", "chapter", "recommended_level"]:
			check(area.has(field), "areas: %s has field %s" % [id, field])
		check_eq(area["name"], expected[id]["name"], "areas: %s display name" % id)
		check_eq(int(area["enemy_scale"]), int(expected[id]["enemy_scale"]), "areas: %s enemy_scale" % id)
		check_eq(int(area["unlock_victories"]), int(expected[id]["unlock_victories"]), "areas: %s unlock_victories" % id)
		check_eq(int(area["recommended_level"]), int(expected[id]["recommended_level"]), "areas: %s recommended_level" % id)
		check_eq(int(area["chapter"]), 2, "areas: %s tagged chapter 2" % id)
		check(String(area["subtitle"]).length() > 20, "areas: %s subtitle is substantive" % id)
		# Cross-consistency: when game_logic.gd carries the Chapter 2 area
		# (v7 integration), its structural fields must agree with this data.
		if GL.area_index(id) >= 0:
			var gl_area := GL.area_by_id(id)
			check_eq(gl_area["name"], area["name"], "areas: game_logic agrees on %s name" % id)
			check_eq(int(gl_area["enemy_scale"]), int(area["enemy_scale"]), "areas: game_logic agrees on %s scale" % id)
			check_eq(int(gl_area["unlock_victories"]), int(area["unlock_victories"]), "areas: game_logic agrees on %s unlock" % id)
		check(int(area["enemy_scale"]) > citadel_scale, "areas: %s scale continues past citadel" % id)
		check(int(area["unlock_victories"]) > citadel_unlock, "areas: %s unlock continues past citadel" % id)
	# Scales and unlocks strictly increase along travel order.
	for i in range(1, Ch2.AREAS_CH2.size()):
		check(int(Ch2.AREAS_CH2[i]["enemy_scale"]) > int(Ch2.AREAS_CH2[i - 1]["enemy_scale"]),
			"areas: enemy_scale increases at %s" % Ch2.AREAS_CH2[i]["id"])
		check(int(Ch2.AREAS_CH2[i]["unlock_victories"]) > int(Ch2.AREAS_CH2[i - 1]["unlock_victories"]),
			"areas: unlock_victories increases at %s" % Ch2.AREAS_CH2[i]["id"])
	# Helpers.
	check(Ch2.is_chapter2_area("harbor"), "areas: is_chapter2_area(harbor)")
	check(not Ch2.is_chapter2_area("citadel"), "areas: citadel is not a Chapter 2 area")
	check(not Ch2.is_chapter2_area("nope"), "areas: unknown area rejected")
	check_eq(String(Ch2.area_def("library")["name"]), "Ashen Library", "areas: area_def(library)")
	check(Ch2.area_def("glade").is_empty(), "areas: area_def of Chapter 1 area is {}")
	check_eq(Ch2.area_name("summit"), "Starfall Summit", "areas: area_name(summit)")
	for area_id in Ch2.AREA_ORDER_CH2:
		check(Ch2.area_intro(String(area_id)).length() > 30, "areas: %s has an area intro" % area_id)


func _test_gating() -> void:
	check(not Ch2.chapter2_unlocked({}), "gating: locked with no bosses cleared")
	check(not Ch2.chapter2_unlocked({"glade": true, "caves": true, "frost": true, "peak": true}),
		"gating: locked before the citadel falls")
	check(not Ch2.chapter2_unlocked({"citadel": false}), "gating: citadel=false stays locked")
	check(not Ch2.chapter2_unlocked({"citadel": 0}), "gating: citadel=0 stays locked")
	check(Ch2.chapter2_unlocked({"citadel": true}), "gating: unlocked after citadel cleared (area key)")
	check(Ch2.chapter2_unlocked({"citadel_boss": true}), "gating: unlocked after citadel_boss quest (quest key)")
	check(Ch2.chapter2_unlocked({"citadel": 1}), "gating: numeric clear count unlocks")
	check(Ch2.chapter2_unlocked({"glade": true, "citadel": true}), "gating: full Chapter 1 clear unlocks")


func _test_enemies() -> void:
	check_eq(Ch2.ENEMIES_CH2.size(), 9, "enemies: exactly 9 Chapter 2 families")
	var seen := {}
	var per_area := {"harbor": 0, "library": 0, "summit": 0}
	for family in Ch2.ENEMIES_CH2:
		var id := String(family["id"])
		# Field shape matches game_logic ENEMY_FAMILIES + area/model extras.
		for field in ["id", "cycle", "name", "drop", "base_hp", "bonus_drop", "bonus_drop_chance", "area", "asset", "restyle", "target_height"]:
			check(family.has(field), "enemies: %s has field %s" % [id, field])
		check_eq(int(family["cycle"]), -1, "enemies: %s is roster-only (cycle -1)" % id)
		check(not seen.has(id), "enemies: id %s is unique" % id)
		seen[id] = true
		# Cross-consistency: when game_logic.gd carries this family (v7
		# integration), name/cycle/model asset must agree with this data.
		# (Balance numbers — base_hp/drops — are reconciled by the
		# coordinator; this module is the Chapter 2 source of truth.)
		var gl_family := GL.family_by_id(id)
		if String(gl_family.get("id", "")) == id:
			check_eq(gl_family["name"], family["name"], "enemies: game_logic agrees on %s name" % id)
			check_eq(int(gl_family["cycle"]), -1, "enemies: game_logic agrees %s is roster-only" % id)
			if GL.FAMILY_MODELS.has(id):
				check_eq(String(GL.FAMILY_MODELS[id]["asset"]), String(family["asset"]),
					"enemies: game_logic agrees on %s model asset" % id)
		var area_id := String(family["area"])
		check(per_area.has(area_id), "enemies: %s belongs to a Chapter 2 area" % id)
		per_area[area_id] = int(per_area[area_id]) + 1
		check(int(family["base_hp"]) >= 40, "enemies: %s base_hp is Chapter-2 sized" % id)
		check(String(family["drop"]) != "", "enemies: %s has a drop" % id)
		check(String(family["bonus_drop"]) != "", "enemies: %s has a bonus drop" % id)
		var chance := float(family["bonus_drop_chance"])
		check(chance > 0.0 and chance < 1.0, "enemies: %s bonus_drop_chance in (0,1)" % id)
		check(float(family["target_height"]) > 0.5, "enemies: %s target_height sane" % id)
		check(String(family["restyle"]).length() > 20, "enemies: %s restyle note is substantive" % id)
		# Asset exists on disk.
		check(ResourceLoader.exists(String(family["asset"])), "enemies: %s asset exists (%s)" % [id, family["asset"]])
		# No-double-prefix rule: name must not start with its area prefix word.
		var prefix := String(Ch2.AREA_PREFIXES[area_id])
		check(not String(family["name"]).begins_with(prefix),
			"enemies: %s name '%s' does not start with area prefix '%s'" % [id, family["name"], prefix])
		# Prefix also agrees with the area display name's first word.
		check_eq(prefix, Ch2.area_name(area_id).split(" ")[0], "enemies: prefix for %s matches area name" % area_id)
		# HP under GameLogic scaling beats the citadel's toughest family.
		var hp := int(family["base_hp"]) + int(Ch2.area_def(area_id)["enemy_scale"]) * 8
		check(hp > 66 + 7 * 8, "enemies: %s scaled HP %d exceeds citadel max" % [id, hp])
	for area_id in Ch2.AREA_ORDER_CH2:
		check_eq(int(per_area[area_id]), 3, "enemies: %s has exactly 3 families" % area_id)
		var roster := Ch2.families_for_area(String(area_id))
		check_eq(roster.size(), 3, "enemies: families_for_area(%s) returns 3 ids" % area_id)
		for fid in roster:
			check_eq(String(Ch2.family_by_id(String(fid))["area"]), String(area_id),
				"enemies: roster family %s is tagged %s" % [fid, area_id])
	check_eq(Ch2.families_for_area("glade"), [], "enemies: Chapter 1 area roster is []")
	check(Ch2.family_by_id("moss_slime").is_empty(), "enemies: family_by_id ignores Chapter 1 ids")
	# The nine specified families, with their specified models.
	var specified := {
		"tide_crab": "res://assets/spider.glb", "harbor_wraith": "res://assets/warden_mage.glb",
		"pearl_golem": "res://assets/golem.glb", "page_wraith": "res://assets/warden_mage.glb",
		"ink_imp": "res://assets/imp.glb", "tome_sentinel": "res://assets/sentinel.glb",
		"comet_sprite": "res://assets/imp.glb", "star_wolf": "res://assets/wolf.glb",
		"meteor_golem": "res://assets/golem.glb",
	}
	for fid in specified:
		check_eq(String(Ch2.family_by_id(String(fid))["asset"]), String(specified[fid]),
			"enemies: %s uses %s" % [fid, specified[fid]])


func _test_bosses() -> void:
	check_eq(Ch2.BOSSES_CH2.size(), 2, "bosses: exactly 2 Chapter 2 bosses")
	var expected := {
		"boss_tide": {"name": "Tide Leviathan", "asset": "res://assets/drake_whelp.glb", "move_name": "TIDEBREAK"},
		"boss_star": {"name": "Starfall Warden", "asset": "res://assets/warden_mage.glb", "move_name": "STARFALL"},
	}
	for boss_id in expected:
		var boss := Ch2.boss_def(String(boss_id))
		check(not boss.is_empty(), "bosses: %s defined" % boss_id)
		for field in ["id", "name", "asset", "restyle", "scale_mult", "target_height", "drop", "move_name"]:
			check(boss.has(field), "bosses: %s has field %s" % [boss_id, field])
		check_eq(boss["name"], expected[boss_id]["name"], "bosses: %s display name" % boss_id)
		check_eq(boss["asset"], expected[boss_id]["asset"], "bosses: %s model" % boss_id)
		check_eq(boss["move_name"], expected[boss_id]["move_name"], "bosses: %s signature move" % boss_id)
		check(ResourceLoader.exists(String(boss["asset"])), "bosses: %s asset exists" % boss_id)
		check(float(boss["scale_mult"]) > 1.0, "bosses: %s is scaled up" % boss_id)
		check(float(boss["target_height"]) > 3.0, "bosses: %s towers over normal foes" % boss_id)
		check(String(boss["drop"]) != "", "bosses: %s has a drop" % boss_id)
		check(String(boss["restyle"]).length() > 20, "bosses: %s restyle note is substantive" % boss_id)
		# Cross-consistency with game_logic BOSS_MODELS when integrated.
		if GL.BOSS_MODELS.has(boss_id):
			check_eq(String(GL.BOSS_MODELS[boss_id]["asset"]), String(boss["asset"]),
				"bosses: game_logic agrees on %s model asset" % boss_id)
			check(float(GL.BOSS_MODELS[boss_id]["scale_mult"]) > 1.0,
				"bosses: game_logic scales %s up" % boss_id)
	# Area assignment: harbor tide, library star, summit star.
	check_eq(Ch2.boss_for_area("harbor"), "boss_tide", "bosses: harbor guarded by boss_tide")
	check_eq(Ch2.boss_for_area("library"), "boss_star", "bosses: library guarded by boss_star")
	check_eq(Ch2.boss_for_area("summit"), "boss_star", "bosses: summit guarded by boss_star")
	check_eq(Ch2.boss_for_area("citadel"), "", "bosses: Chapter 1 area has no Chapter 2 boss")
	check(Ch2.boss_def("boss_guardian").is_empty(), "bosses: boss_def ignores Chapter 1 bosses")
	# Every Chapter 2 boss is used by at least one area.
	var used := {}
	for area_id in Ch2.AREA_ORDER_CH2:
		used[Ch2.boss_for_area(String(area_id))] = true
	check_eq(used.size(), 2, "bosses: both Chapter 2 bosses guard an area")


func _test_quests() -> void:
	var total := 0
	var seen := {}
	for area_id in Ch2.AREA_ORDER_CH2:
		var quests := Ch2.quests_for_area(String(area_id))
		check_eq(quests.size(), 3, "quests: %s has exactly 3 quests" % area_id)
		total += quests.size()
		# Chain order: hunt < collect < boss (indices 0, 1, 2).
		check_eq(quests[0]["type"], "hunt", "quests: %s quest 1 is the hunt" % area_id)
		check_eq(quests[1]["type"], "collect_shards", "quests: %s quest 2 is shard collecting" % area_id)
		check_eq(quests[2]["type"], "boss", "quests: %s quest 3 is the boss" % area_id)
		check_eq(quests[0]["id"], "%s_hunt" % area_id, "quests: %s hunt id" % area_id)
		check_eq(quests[1]["id"], "%s_collect" % area_id, "quests: %s collect id" % area_id)
		check_eq(quests[2]["id"], "%s_boss" % area_id, "quests: %s boss id" % area_id)
		check_eq(int(quests[0]["count"]), 4, "quests: %s hunt count is 4" % area_id)
		check_eq(int(quests[1]["count"]), 3, "quests: %s collect count is 3" % area_id)
		check_eq(int(quests[2]["count"]), 1, "quests: %s boss count is 1" % area_id)
		for i in quests.size():
			var quest: Dictionary = quests[i]
			# Field shape matches story_v5 AREA_QUESTS exactly (plus the
			# documented unlocks_companion extra on harbor_boss only).
			for field in ["id", "area", "type", "target", "count", "reward", "title", "flavor"]:
				check(quest.has(field), "quests: %s has field %s" % [quest["id"], field])
			check_eq(quest["area"], area_id, "quests: %s area tag" % quest["id"])
			check(String(quest["title"]) != "", "quests: %s has a title" % quest["id"])
			check(String(quest["flavor"]).length() > 30, "quests: %s has flavor text" % quest["id"])
			var reward: Dictionary = quest["reward"]
			for field in ["gold", "gems", "potions"]:
				check(reward.has(field), "quests: %s reward has %s" % [quest["id"], field])
			check(int(reward["gold"]) + int(reward["gems"]) + int(reward["potions"]) > 0,
				"quests: %s reward is non-empty" % quest["id"])
			check(not seen.has(String(quest["id"])), "quests: id %s is unique" % quest["id"])
			seen[String(quest["id"])] = true
			check_eq(Ch2.quest_chain_index(String(quest["id"])), i, "quests: %s chain index %d" % [quest["id"], i])
		# Hunt target is a real Chapter 2 family in this area's roster.
		var target := String(quests[0]["target"])
		check(Ch2.families_for_area(String(area_id)).has(target),
			"quests: %s hunt target %s is in the area roster" % [area_id, target])
		check_eq(String(quests[1]["target"]), "ember_shard", "quests: %s collect target is ember_shard" % area_id)
		check_eq(String(quests[2]["target"]), "area_boss", "quests: %s boss target is area_boss" % area_id)
		# Boss rewards continue past the Citadel boss reward (300 gold).
		check(int(quests[2]["reward"]["gold"]) > 300, "quests: %s boss gold beats citadel boss" % area_id)
		# Cross-consistency: when story_v5.gd carries this area (v7
		# integration), its chain must run hunt -> collect -> boss with the
		# same hunt/boss quest ids. (Its collect id follows the Chapter 1
		# *_shards convention; this module's *_collect ids and 4/3/1 counts
		# are the Chapter 2 spec the coordinator reconciles against.)
		var story_chain := Story.quests_for_area(String(area_id))
		if not story_chain.is_empty():
			check_eq(story_chain.size(), 3, "quests: story_v5 carries 3 quests for %s" % area_id)
			check_eq(story_chain[0]["type"], "hunt", "quests: story_v5 %s chain starts with hunt" % area_id)
			check_eq(story_chain[1]["type"], "collect_shards", "quests: story_v5 %s chain collect second" % area_id)
			check_eq(story_chain[2]["type"], "boss", "quests: story_v5 %s chain ends with boss" % area_id)
			check_eq(story_chain[0]["id"], quests[0]["id"], "quests: story_v5 agrees on %s hunt id" % area_id)
			check_eq(story_chain[2]["id"], quests[2]["id"], "quests: story_v5 agrees on %s boss id" % area_id)
	check_eq(total, 9, "quests: 9 quests total (3 areas x 3)")
	check_eq(seen.size(), 9, "quests: 9 unique quest ids")
	check_eq(Ch2.quests_for_area("citadel"), [], "quests: Chapter 1 area has no Chapter 2 quests")
	check_eq(Ch2.quest_chain_index("citadel_boss"), -1, "quests: chain index -1 for Chapter 1 quest")
	# Ember Fox companion hook: rescued in harbor_collect, granted by harbor_boss.
	var harbor := Ch2.quests_for_area("harbor")
	check(String(harbor[1]["flavor"]).contains("Ember Fox"), "quests: harbor_collect mentions rescuing the Ember Fox")
	check(String(harbor[2]["flavor"]).contains("Ember Fox"), "quests: harbor_boss mentions the Ember Fox joining")
	check_eq(String(harbor[2].get("unlocks_companion", "")), Ch2.COMPANION_ID,
		"quests: harbor_boss unlocks the Ember Fox companion")
	check_eq(Ch2.COMPANION_ID, "ember_fox", "quests: companion id is ember_fox")
	for area_id in ["library", "summit"]:
		for quest in Ch2.quests_for_area(String(area_id)):
			check(not quest.has("unlocks_companion"), "quests: %s grants no companion" % quest["id"])


func _test_story_dialogue_music() -> void:
	# Intro: 3 panels for "Chapter 2: The Shattered Crown".
	check_eq(Ch2.INTRO_PANELS.size(), 3, "story: exactly 3 Chapter 2 intro panels")
	check_eq(Ch2.CHAPTER_TITLE, "Chapter 2: The Shattered Crown", "story: chapter title")
	var intro_text := ""
	for i in Ch2.INTRO_PANELS.size():
		var panel: Dictionary = Ch2.INTRO_PANELS[i]
		check(String(panel.get("title", "")) != "", "story: intro panel %d has a title" % i)
		check(String(panel.get("body", "")).length() > 40, "story: intro panel %d body is substantive" % i)
		intro_text += String(panel["body"]) + " "
	check(intro_text.contains("Shattered Crown"), "story: intro names the Shattered Crown")
	check(intro_text.contains("Sunken Harbor"), "story: intro names the Sunken Harbor")
	check(intro_text.contains("Starfall Summit"), "story: intro names the Starfall Summit")
	# Ending + credits.
	check(String(Ch2.ENDING_CH2.get("title", "")) != "", "story: Chapter 2 ending has a title")
	check(String(Ch2.ENDING_CH2.get("body", "")).length() > 100, "story: Chapter 2 ending body is substantive")
	check(String(Ch2.ENDING_CH2["body"]).contains("Ember Fox"), "story: ending resolves the Ember Fox")
	check(String(Ch2.ENDING_CH2["body"]).contains("Crown"), "story: ending resolves the Crown")
	var credits := "\n".join(Ch2.CREDITS_LINES_CH2)
	check(credits.contains("CHAPTER 2"), "story: Chapter 2 credits lines present")
	check(credits.contains("CC0"), "story: Chapter 2 credits note the CC0 restyles")
	# Merchant lines: 4 per new area, rotation never repeats back-to-back.
	for area_id in Ch2.AREA_ORDER_CH2:
		var pool: Array = Ch2.MERCHANT_LINES_CH2[area_id]
		check_eq(pool.size(), 4, "merchant: %s has exactly 4 lines" % area_id)
		for line in pool:
			check(String(line).length() > 20, "merchant: %s line is substantive" % area_id)
		var prev := ""
		var repeats := 0
		var covered := {}
		for seed in 40:
			var line := Ch2.merchant_line(String(area_id), seed)
			if line == prev:
				repeats += 1
			prev = line
			covered[line] = true
		check_eq(repeats, 0, "merchant: %s never repeats back-to-back" % area_id)
		check_eq(covered.size(), pool.size(), "merchant: %s rotation covers every line" % area_id)
	check_eq(Ch2.merchant_line("glade", 0), "", "merchant: Chapter 1 area has no Chapter 2 line")
	# Boss taunts: 3 per new boss, rotation never repeats back-to-back.
	for boss_id in Ch2.BOSSES_CH2:
		var pool: Array = Ch2.BOSS_TAUNTS_CH2[boss_id]
		check_eq(pool.size(), 3, "taunts: %s has exactly 3 taunts" % boss_id)
		for line in pool:
			check(String(line).length() > 20, "taunts: %s taunt is substantive" % boss_id)
		var prev := ""
		var repeats := 0
		for seed in 30:
			var line := Ch2.boss_taunt(String(boss_id), seed)
			if line == prev:
				repeats += 1
			prev = line
		check_eq(repeats, 0, "taunts: %s never repeats back-to-back" % boss_id)
	check_eq(Ch2.boss_taunt("boss_guardian", 0), "", "taunts: Chapter 1 boss has no Chapter 2 taunt")
	# Music keys present per area with the specified track keys.
	check_eq(Ch2.MUSIC_CH2.size(), 3, "music: 3 Chapter 2 track keys")
	check_eq(Ch2.music_key_for_area("harbor"), "music_harbor", "music: harbor -> music_harbor")
	check_eq(Ch2.music_key_for_area("library"), "music_library", "music: library -> music_library")
	check_eq(Ch2.music_key_for_area("summit"), "music_summit", "music: summit -> music_summit")
	check_eq(Ch2.music_key_for_area("citadel"), "", "music: Chapter 1 area has no Chapter 2 key")
	for area_id in Ch2.AREA_ORDER_CH2:
		check(Ch2.MUSIC_CH2.has(String(area_id)), "music: key present for %s" % area_id)


func _test_stage_builders() -> void:
	# Props the builders place must exist (null-guarded at runtime, but the
	# shipped set should cover every name the builders ask for).
	for prop in ["log.glb", "stump_old.glb", "rock_largeB.glb", "stone_largeA.glb",
			"rock_smallA.glb", "plant_bushSmall.glb", "tree_pineRoundC.glb", "tree_tall_dark.glb"]:
		check(ResourceLoader.exists("res://assets/props/" + prop), "stages: prop %s exists" % prop)
	var builders := {
		"harbor": AreasCh2.build_harbor,
		"library": AreasCh2.build_library,
		"summit": AreasCh2.build_summit,
	}
	var required_keys := ["root", "area_id", "display_name", "sky_top_color", "sky_horizon_color",
		"ground_bottom_color", "ground_horizon_color", "ambient_color", "ambient_energy",
		"fog_color", "fog_density", "sun_color", "sun_energy", "rim_color", "rim_energy",
		"lava_lights", "floating_shards", "aurora_bands"]
	for area_id in Ch2.AREA_ORDER_CH2:
		var parent := Node3D.new()
		var stage: Dictionary = builders[area_id].call(parent)
		check(not stage.is_empty(), "stages: %s builder returns a stage" % area_id)
		for key in required_keys:
			check(stage.has(key), "stages: %s returns key %s (areas_v4 shape)" % [area_id, key])
		check_eq(String(stage["area_id"]), String(area_id), "stages: %s area_id" % area_id)
		check_eq(String(stage["display_name"]), Ch2.area_name(String(area_id)), "stages: %s display_name" % area_id)
		var root: Node3D = stage["root"]
		check(root != null, "stages: %s root built" % area_id)
		check_eq(parent.get_child_count(), 1, "stages: %s root added under parent" % area_id)
		check(parent.get_child(0) == root, "stages: %s parent holds the returned root" % area_id)
		check(root.get_child_count() >= 20, "stages: %s stage is populated (%d nodes)" % [area_id, root.get_child_count()])
		check(stage["sky_top_color"] is Color, "stages: %s sky colors are Colors" % area_id)
		check(float(stage["fog_density"]) > 0.0, "stages: %s fog density positive" % area_id)
		check(float(stage["sun_energy"]) > 0.0, "stages: %s sun energy positive" % area_id)
		# Bobbing nodes carry the coordinator meta, as in areas_v4.
		for shard in stage["floating_shards"]:
			check(shard.has_meta("base_y") and shard.has_meta("phase"),
				"stages: %s floating node carries base_y/phase meta" % area_id)
		for light in stage["lava_lights"]:
			check(light is OmniLight3D, "stages: %s flicker lights are OmniLight3D" % area_id)
		# Stage contains at least one particle system (weather/motes).
		var particles := 0
		var stack: Array = [root]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is GPUParticles3D:
				particles += 1
			for c in cur.get_children():
				stack.append(c)
		check(particles >= 1, "stages: %s has particle weather" % area_id)
		parent.free()
	# Detached build (no parent) still returns a usable root.
	var detached: Dictionary = AreasCh2.build_harbor()
	check(detached["root"] != null and detached["root"].get_parent() == null,
		"stages: detached build leaves root unparented")
	detached["root"].free()
	# Dispatcher + unknown area.
	var parent2 := Node3D.new()
	var via_dispatch: Dictionary = AreasCh2.build_for_area("summit", parent2)
	check_eq(String(via_dispatch["area_id"]), "summit", "stages: build_for_area dispatches summit")
	parent2.free()
	check(AreasCh2.build_for_area("frost").is_empty(), "stages: Chapter 1 area returns {}")
	# Per-area animation slots match the documented mapping.
	var harbor_parent := Node3D.new()
	var harbor: Dictionary = AreasCh2.build_harbor(harbor_parent)
	check(not harbor["lava_lights"].is_empty(), "stages: harbor exposes water/lantern flicker lights")
	check(not harbor["floating_shards"].is_empty(), "stages: harbor exposes bobbing glow-orbs")
	check(harbor["aurora_bands"].is_empty(), "stages: harbor has no aurora bands")
	harbor_parent.free()
	var summit_parent := Node3D.new()
	var summit: Dictionary = AreasCh2.build_summit(summit_parent)
	check(not summit["aurora_bands"].is_empty(), "stages: summit exposes nebula bands")
	check(not summit["floating_shards"].is_empty(), "stages: summit exposes bobbing star shards")
	check(summit["lava_lights"].is_empty(), "stages: summit has no flicker lights")
	summit_parent.free()
