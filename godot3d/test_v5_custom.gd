extends SceneTree

# Preloads (not global class names) so the test runs even before the
# project has generated its global script class cache (test_logic.gd style).
const GL := preload("game_logic.gd")
const Prog := preload("progression.gd")
const Tiers := preload("hero_tiers.gd")
const Custom := preload("customization_v5.gd")

## Headless tests for Ember Quest v5 hero customization:
## customization_v5.gd (name sanitization, palettes, trail tiers,
## persistence, UI panel) and the hero_tiers.gd custom-cape override.
## Run:  godot --headless -s res://test_v5_custom.gd
##   e.g. ../godot-toolchain/Godot_v4.7-stable_linux.x86_64 --headless -s test_v5_custom.gd
## Exits 0 when all checks pass, 1 otherwise.

var _passed := 0
var _failed := 0


func _init() -> void:
	_test_sanitize_name()
	_test_defaults_and_clamp()
	_test_palettes()
	_test_trail_tiers()
	_test_cape_override_precedence()
	_test_scene_application()
	_test_apply_customization()
	_test_persistence_roundtrip()
	_test_ui_panel()
	print("TEST_V5_CUSTOM: %d passed, %d failed" % [_passed, _failed])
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
func _test_sanitize_name() -> void:
	check_eq(Custom.sanitize_name("Ash"), "Ash", "name: plain name passes")
	check_eq(Custom.sanitize_name("  Ash  "), "Ash", "name: trimmed")
	check_eq(Custom.sanitize_name(""), "Ash", "name: empty -> Ash")
	check_eq(Custom.sanitize_name("   "), "Ash", "name: spaces only -> Ash")
	check_eq(Custom.sanitize_name("!@#$%"), "Ash", "name: punctuation only -> Ash")
	check_eq(Custom.sanitize_name("A$s!h@#"), "Ash", "name: punctuation dropped")
	check_eq(Custom.sanitize_name("Sir Ash 2"), "Sir Ash 2", "name: letters/space/digit kept")
	check_eq(Custom.sanitize_name("123"), "123", "name: digits kept")
	check_eq(Custom.sanitize_name("Ash   the"), "Ash the", "name: space runs collapse")
	check_eq(Custom.sanitize_name("A\tsh\n"), "Ash", "name: tab/newline dropped")
	check_eq(Custom.sanitize_name("AlexanderTheGreat"), "AlexanderThe", "name: capped at 12")
	check_eq(Custom.sanitize_name("Ash the Wanderer"), "Ash the Wand", "name: long name capped at 12")
	check(Custom.sanitize_name("Ash the Wanderer").length() <= Custom.NAME_MAX_LENGTH, "name: length within cap")
	check_eq(Custom.sanitize_name("12345678901 2"), "12345678901", "name: cap trims trailing space")
	check_eq(Custom.sanitize_name("Kai-9_x"), "Kai9x", "name: hyphen/underscore dropped")


func _test_defaults_and_clamp() -> void:
	var d := Custom.customization_default()
	check_eq(d, {"hero_name": "Ash", "cape": 0, "plume": 0}, "default: Ash / cape 0 / plume 0")
	check_eq(Custom.normalize_customization({}), d, "normalize: empty dict -> default")
	check_eq(Custom.normalize_customization({"cape": 99, "plume": -3}),
		{"hero_name": "Ash", "cape": 5, "plume": 0}, "normalize: indices clamped")
	check_eq(Custom.normalize_customization({"hero_name": "  Kai!! ", "cape": 2.0, "plume": 4.0}),
		{"hero_name": "Kai", "cape": 2, "plume": 4}, "normalize: name sanitized, JSON floats coerced")
	check(Custom.normalize_customization({"cape": 2.0})["cape"] is int, "normalize: cape is int after JSON float")
	check_eq(Custom.normalize_customization({"name": "Rin"})["hero_name"], "Rin", "normalize: 'name' alias accepted")
	check_eq(Custom.normalize_customization({"cape": 1, "bogus": true}).size(), 3, "normalize: unknown keys dropped")
	check_eq(Custom.clamp_cape_index(-5), 0, "clamp: cape low")
	check_eq(Custom.clamp_cape_index(99), 5, "clamp: cape high")
	check_eq(Custom.clamp_plume_index(-1), 0, "clamp: plume low")
	check_eq(Custom.clamp_plume_index(42), 5, "clamp: plume high")
	check_eq(Custom.cape_color(-5), Custom.cape_color(0), "clamp: cape_color clamps low")
	check_eq(Custom.cape_color(99), Custom.cape_color(5), "clamp: cape_color clamps high")
	check_eq(Custom.plume_color(99), Custom.plume_color(5), "clamp: plume_color clamps high")


func _test_palettes() -> void:
	check_eq(Custom.CAPE_COLORS.size(), 6, "palette: 6 cape colors")
	check_eq(Custom.CAPE_NAMES.size(), 6, "palette: 6 cape names")
	check_eq(Custom.PLUME_COLORS.size(), 6, "palette: 6 plume colors")
	check_eq(Custom.PLUME_NAMES.size(), 6, "palette: 6 plume names")
	check_eq(Custom.CAPE_NAMES, ["Ember Red", "Royal Blue", "Forest Green", "Violet", "Gold", "Midnight"], "palette: cape names in order")
	# Index 0/1/5 must preserve the shipped v3/v4 cape look exactly.
	check_eq(Custom.cape_color(0), Tiers.CAPE_RED, "palette: cape 0 == tier deep red")
	check_eq(Custom.cape_color(1), Tiers.CAPE_BLUE, "palette: cape 1 == tier royal blue")
	check_eq(Custom.cape_color(5), Tiers.CAPE_BLACK, "palette: cape 5 == tier black")
	check_eq(Custom.plume_color(0), Color(0.88, 0.13, 0.15), "palette: plume 0 == v3 plume red")
	check_eq(Custom.cape_name(2), "Forest Green", "palette: cape_name lookup")
	check_eq(Custom.plume_name(4), "Gold", "palette: plume_name lookup")
	# All six cape colors are visually distinct.
	var seen: Array = []
	for i in Custom.CAPE_COLORS.size():
		seen.append(Custom.cape_color(i))
	check_eq(seen.size(), 6, "palette: cape colors distinct (count)")
	for i in seen.size():
		for j in range(i + 1, seen.size()):
			check(seen[i] != seen[j], "palette: cape %d != cape %d" % [i, j])
	# Material helpers are material-ready.
	var mat := Custom.make_cape_material(2)
	check(mat is StandardMaterial3D, "material: cape material built")
	check_eq(mat.albedo_color, Custom.cape_color(2), "material: cape albedo set")
	check(mat.emission_enabled, "material: cape emission on")
	var pmat := Custom.make_plume_material(3)
	check_eq(pmat.albedo_color, Custom.plume_color(3), "material: plume albedo set")
	check(pmat.emission_enabled, "material: plume emission on")


func _test_trail_tiers() -> void:
	# Thresholds align with hero_tiers sword glow levels 3/5/8/10.
	check_eq(Custom.trail_tier_for_level(1), 0, "trail: Lv1 tier 0")
	check_eq(Custom.trail_tier_for_level(2), 0, "trail: Lv2 tier 0")
	check_eq(Custom.trail_tier_for_level(3), 1, "trail: Lv3 tier 1")
	check_eq(Custom.trail_tier_for_level(4), 1, "trail: Lv4 tier 1")
	check_eq(Custom.trail_tier_for_level(5), 2, "trail: Lv5 tier 2")
	check_eq(Custom.trail_tier_for_level(7), 2, "trail: Lv7 tier 2")
	check_eq(Custom.trail_tier_for_level(8), 3, "trail: Lv8 tier 3")
	check_eq(Custom.trail_tier_for_level(9), 3, "trail: Lv9 tier 3")
	check_eq(Custom.trail_tier_for_level(10), 4, "trail: Lv10 tier 4")
	check_eq(Custom.trail_tier_for_level(15), 4, "trail: Lv15 tier 4")
	# Never drifts from HeroTiers' own sword tier.
	for level in range(1, 16):
		check_eq(Custom.trail_tier_for_level(level), int(Tiers.tier_for_level(level)["sword_tier"]),
			"trail: tier matches HeroTiers at Lv%d" % level)
	# Colors echo the blade emission colors hero_tiers applies.
	check_eq(Custom.trail_color_for_level(3), Color(0.65, 0.78, 1.0), "trail: faint color == blade emission")
	check_eq(Custom.trail_color_for_level(5), Color(0.25, 0.5, 1.0), "trail: azure color == blade emission")
	check_eq(Custom.trail_color_for_level(8), Color(1.0, 0.72, 0.2), "trail: gold color == blade emission")
	check(Custom.trail_color_for_level(1) != Custom.trail_color_for_level(10), "trail: plain != ember")
	check(Custom.trail_color_for_level(10).a > 0.9, "trail: ember trail opaque")


func _test_cape_override_precedence() -> void:
	var forest := Custom.cape_color(2)
	# No customization (sentinel / omitted): pure tier behavior.
	check_eq(Tiers.cape_color_for(1), Tiers.CAPE_RED, "override: Lv1 tier red by default")
	check_eq(Tiers.cape_color_for(7), Tiers.CAPE_BLUE, "override: Lv7 tier blue by default")
	check_eq(Tiers.cape_color_for(12), Tiers.CAPE_BLACK, "override: Lv12 tier black by default")
	check_eq(Tiers.cape_color_for(7, Color(0, 0, 0, 0)), Tiers.CAPE_BLUE, "override: transparent sentinel falls back")
	# Custom color wins at every level, including the Lv10+ black tier.
	check_eq(Tiers.cape_color_for(1, forest), forest, "override: custom wins at Lv1")
	check_eq(Tiers.cape_color_for(7, forest), forest, "override: custom wins over Lv5 blue")
	check_eq(Tiers.cape_color_for(12, forest), forest, "override: custom wins over Lv10 black")
	# Emissions follow the same precedence.
	check_eq(Tiers.cape_emission_for(12), Tiers.CAPE_GOLD_EMISSION, "override: tier gold emission by default")
	check_eq(Tiers.cape_emission_for(12, forest), Custom.cape_emission(2), "override: custom emission wins")
	# describe() stays backward compatible and names a custom cape.
	check(Tiers.describe(1).contains("crimson cape"), "describe: v4 text unchanged")
	check(Tiers.describe(7, "Forest Green").contains("forest green cape"), "describe: custom cape named")


## Synthetic hero tree mirroring battle.gd's _style_character("hero")
## node contract (see hero_tiers.gd header).
func _make_synthetic_hero() -> Node3D:
	var root := Node3D.new()
	var sword := Node3D.new()
	sword.name = "1H_Sword"
	var blade := MeshInstance3D.new()
	var blade_mesh := BoxMesh.new()
	blade_mesh.size = Vector3(0.05, 0.9, 0.02)
	blade.mesh = blade_mesh
	sword.add_child(blade)
	root.add_child(sword)
	var cape := MeshInstance3D.new()
	cape.name = "Knight_Cape"
	var cape_mesh := BoxMesh.new()
	cape_mesh.size = Vector3(0.4, 0.8, 0.02)
	cape.mesh = cape_mesh
	root.add_child(cape)
	var chest := BoneAttachment3D.new()
	root.add_child(chest)
	var cloth := MeshInstance3D.new()
	var cloth_mesh := BoxMesh.new()
	cloth_mesh.size = Vector3(0.52, 0.95, 0.03)
	cloth.mesh = cloth_mesh
	chest.add_child(cloth)
	var head := BoneAttachment3D.new()
	root.add_child(head)
	var plume := MeshInstance3D.new()
	var plume_mesh := SphereMesh.new()
	plume_mesh.radius = 0.14
	plume_mesh.height = 0.24
	plume.mesh = plume_mesh
	head.add_child(plume)
	return root


func _cape_albedo(root: Node3D) -> Color:
	var cape := root.get_node("Knight_Cape") as MeshInstance3D
	var mat := cape.material_override as StandardMaterial3D
	return mat.albedo_color if mat != null else Color(0, 0, 0, 0)


func _test_scene_application() -> void:
	var hero := _make_synthetic_hero()
	var forest := Custom.cape_color(2)

	# Tier-only application (v4 behavior, old 2-arg call).
	var info := Tiers.apply_tier(hero, 7)
	check(info["cape_found"], "scene: cape found")
	check(info["cape_cloth_found"], "scene: cape cloth found")
	check(not info["cape_custom"], "scene: no custom flag by default")
	check_eq(_cape_albedo(hero), Tiers.CAPE_BLUE, "scene: Lv7 tier blue applied")

	# Custom color overrides on both cape surfaces.
	info = Tiers.apply_tier(hero, 7, forest)
	check(info["cape_custom"], "scene: custom flag set")
	check_eq(info["cape_color"], forest, "scene: info reports custom color")
	check_eq(_cape_albedo(hero), forest, "scene: custom cape applied")
	var cloth := hero.get_child(2).get_child(0) as MeshInstance3D
	check_eq((cloth.material_override as StandardMaterial3D).albedo_color, forest, "scene: custom cloth applied")

	# Re-applying without a custom color restores the tier color.
	info = Tiers.apply_tier(hero, 1)
	check_eq(_cape_albedo(hero), Tiers.CAPE_RED, "scene: fallback restores tier red")

	# Lv10+: custom color wins, gold trim still lands on the cloth.
	info = Tiers.apply_tier(hero, 12, forest)
	check_eq(_cape_albedo(hero), forest, "scene: custom wins at Lv12")
	check(info["trim_added"], "scene: Lv10 gold trim still added")
	check(cloth.get_node_or_null("TierCapeTrim") != null, "scene: trim node present")

	# Null hero is a safe no-op.
	info = Tiers.apply_tier(null, 5, forest)
	check(not info["cape_found"], "scene: null hero reports not found")
	check_eq(info["cape_color"], forest, "scene: null hero still resolves color")
	hero.free()


func _test_apply_customization() -> void:
	var hero := _make_synthetic_hero()
	var custom := {"hero_name": "Kai", "cape": 2, "plume": 4}
	var info := Custom.apply_customization(hero, custom, 5)
	check(info["cape_custom"], "apply: cape custom applied")
	check_eq(_cape_albedo(hero), Custom.cape_color(2), "apply: cape color on hero")
	check(info["plume_found"], "apply: plume found")
	check_eq(info["plume_color"], Custom.plume_color(4), "apply: plume color reported")
	var plume := Custom.find_plume(hero)
	check(plume != null, "apply: find_plume locates plume")
	check_eq((plume.material_override as StandardMaterial3D).albedo_color, Custom.plume_color(4), "apply: plume recolored")
	check_eq(info["trail_color"], Custom.trail_color_for_level(5), "apply: trail color for level")
	check_eq(info["customization"], Custom.normalize_customization(custom), "apply: normalized dict reported")

	# Raw/partial dicts normalize on the way in.
	info = Custom.apply_customization(hero, {"cape": 99}, 1)
	check_eq(_cape_albedo(hero), Custom.cape_color(5), "apply: out-of-range cape clamped")
	check_eq(info["customization"]["hero_name"], "Ash", "apply: missing name defaults")

	# Null hero: colors still resolve, nothing crashes.
	info = Custom.apply_customization(null, custom, 8)
	check(not info["plume_found"], "apply: null hero plume not found")
	check_eq(info["trail_color"], Custom.trail_color_for_level(8), "apply: null hero trail resolves")
	hero.free()


func _test_persistence_roundtrip() -> void:
	var custom := {"hero_name": "Kai 9", "cape": 3, "plume": 5}
	# dict -> save dict -> JSON -> dict.
	var parsed: Variant = JSON.parse_string(JSON.stringify(Custom.to_save_dict(custom)))
	check_eq(Custom.from_save_dict(parsed), custom, "persist: JSON round-trip lossless")
	check(Custom.from_save_dict(parsed)["cape"] is int, "persist: cape int after JSON")
	# Garbage in -> default out.
	check_eq(Custom.from_save_dict(null), Custom.customization_default(), "persist: null -> default")
	check_eq(Custom.from_save_dict("nope"), Custom.customization_default(), "persist: non-dict -> default")
	check_eq(Custom.from_save_dict({"hero_name": "!!!", "cape": "x"}),
		{"hero_name": "Ash", "cape": 0, "plume": 0}, "persist: junk values normalized")

	# Hero-dict round-trip (the save vehicle).
	var hero := GL.make_hero()
	Custom.apply_to_hero(hero, custom)
	check_eq(hero["name"], "Kai 9", "persist: hero name mirrored")
	check_eq(Custom.customization_from_hero(hero), custom, "persist: hero round-trip")
	check_eq(Custom.customization_from_hero(GL.make_hero()), Custom.customization_default(), "persist: pre-v5 hero -> default")

	# The v4 Progression save carries hero["customization"] untouched.
	var data := Prog.serialize(hero, Prog.new(hero).state_dict(), GL.default_inventory(), 0, "glade")
	var state := Prog.deserialize(JSON.parse_string(JSON.stringify(data)))
	check_eq(Custom.customization_from_hero(state["hero"]), custom, "persist: survives Progression v4 save")
	check_eq(state["hero"]["name"], "Kai 9", "persist: custom name survives v4 save")


func _find_named(root: Node, node_name: String) -> Node:
	if root.name == node_name:
		return root
	for child in root.get_children():
		var found := _find_named(child, node_name)
		if found != null:
			return found
	return null


func _swatch_border(swatch: Button) -> int:
	var sb := swatch.get_theme_stylebox("normal") as StyleBoxFlat
	return sb.border_width_left if sb != null else -1


func _test_ui_panel() -> void:
	var changes: Array = []
	var parent := Control.new()
	var panel := Custom.build_customization_panel(parent, Custom.customization_default(),
		func(updated: Dictionary) -> void: changes.append(updated))
	check(panel != null, "ui: panel built")
	check(panel.get_parent() == parent, "ui: panel added to parent")

	var name_edit := _find_named(panel, "CustomNameEdit") as LineEdit
	check(name_edit != null, "ui: name LineEdit exists")
	check_eq(name_edit.max_length, Custom.NAME_MAX_LENGTH, "ui: name max length 12")
	check_eq(name_edit.placeholder_text, "Ash", "ui: name placeholder is Ash")
	check_eq(name_edit.text, "Ash", "ui: name starts at current value")
	check(name_edit.custom_minimum_size.y >= 64.0, "ui: name field >= 64dp")

	# Six swatches per row, all >= 64dp, index 0 outlined as selected.
	for i in 6:
		var cape_swatch := _find_named(panel, "CapeSwatch_%d" % i) as Button
		var plume_swatch := _find_named(panel, "PlumeSwatch_%d" % i) as Button
		check(cape_swatch != null and plume_swatch != null, "ui: swatches %d exist" % i)
		check(cape_swatch.custom_minimum_size.x >= 64.0 and cape_swatch.custom_minimum_size.y >= 64.0, "ui: cape swatch %d >= 64dp" % i)
	check_eq(_swatch_border(_find_named(panel, "CapeSwatch_0") as Button), 6, "ui: selected cape swatch outlined")
	check_eq(_swatch_border(_find_named(panel, "CapeSwatch_1") as Button), 2, "ui: unselected cape swatch thin border")
	check((_find_named(panel, "CustomPreview") as Label).text.contains("Ash"), "ui: preview shows name")
	check((_find_named(panel, "CustomPreview") as Label).text.contains("Ember Red cape"), "ui: preview shows cape")

	# Cape tap: callback fires with the new index, outline + preview move.
	(_find_named(panel, "CapeSwatch_2") as Button).pressed.emit()
	check_eq(changes.size(), 1, "ui: cape tap fires on_change")
	check_eq(changes[0]["cape"], 2, "ui: cape tap reports index 2")
	check_eq(_swatch_border(_find_named(panel, "CapeSwatch_2") as Button), 6, "ui: outline moves to tapped cape")
	check_eq(_swatch_border(_find_named(panel, "CapeSwatch_0") as Button), 2, "ui: old cape outline cleared")
	check_eq((_find_named(panel, "CapeColorName") as Label).text, "Forest Green", "ui: cape name label updates")
	check((_find_named(panel, "CustomPreview") as Label).text.contains("Forest Green cape"), "ui: preview updates cape")

	# Plume tap.
	(_find_named(panel, "PlumeSwatch_4") as Button).pressed.emit()
	check_eq(changes.size(), 2, "ui: plume tap fires on_change")
	check_eq(changes[1]["plume"], 4, "ui: plume tap reports index 4")
	check_eq(changes[1]["cape"], 2, "ui: plume tap keeps cape choice")
	check_eq((_find_named(panel, "PlumeColorName") as Label).text, "Gold", "ui: plume name label updates")

	# Name submit: sanitized, field rewritten, callback fires.
	name_edit.text = "  Kai!! "
	name_edit.text_submitted.emit(name_edit.text)
	check_eq(changes.size(), 3, "ui: name submit fires on_change")
	check_eq(changes[2]["hero_name"], "Kai", "ui: submitted name sanitized")
	check_eq(name_edit.text, "Kai", "ui: field rewritten with clean name")
	check((_find_named(panel, "CustomPreview") as Label).text.contains("Kai"), "ui: preview updates name")

	# Empty name falls back to Ash.
	name_edit.text = "   "
	name_edit.text_submitted.emit(name_edit.text)
	check_eq(changes[3]["hero_name"], "Ash", "ui: empty name -> Ash")

	# Refresh pushes a new dict in without firing on_change.
	var before := changes.size()
	Custom.refresh_customization_panel(panel, {"hero_name": "Rin", "cape": 5, "plume": 1})
	check_eq(changes.size(), before, "ui: refresh does not fire on_change")
	check_eq(name_edit.text, "Rin", "ui: refresh updates name field")
	check_eq(_swatch_border(_find_named(panel, "CapeSwatch_5") as Button), 6, "ui: refresh moves cape outline")
	check_eq((_find_named(panel, "PlumeColorName") as Label).text, "Royal Blue", "ui: refresh updates plume label")

	parent.free()
