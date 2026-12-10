class_name CustomizationV5
extends RefCounted
## Ember Quest v5 — HERO CUSTOMIZATION (name, cape color, plume color,
## sword-trail color by level).
##
## Pure logic + one code-built UI panel; no scene ownership. The
## coordinator owns the live hero and the save file.
##
## ---------------------------------------------------------------------------
## COORDINATOR API
## ---------------------------------------------------------------------------
##   var custom := CustomizationV5.customization_default()
##   # {"hero_name": "Ash", "cape": 0, "plume": 0}
##   custom = CustomizationV5.normalize_customization(saved_dict)
##   CustomizationV5.apply_to_hero(logic.hero, custom)   # before saving
##   var info := CustomizationV5.apply_customization(hero_node, custom,
##       logic.hero_level())
##   # -> {cape_found, cape_custom, plume_found, trail_color, ...}
##   var trail := CustomizationV5.trail_color_for_level(logic.hero_level())
##   # feed `trail` to battle.gd's swing-trail burst (_make_burst color)
##
## UI (title screen / hero screen mount):
##   var panel := CustomizationV5.build_customization_panel(parent,
##       custom, func(updated: Dictionary) -> void:
##           custom = updated
##           CustomizationV5.apply_to_hero(logic.hero, custom)
##           CustomizationV5.apply_customization(hero_node, custom,
##               logic.hero_level())
##           save_game())
##   CustomizationV5.refresh_customization_panel(panel, custom)
##
## Save keys: the customization dict rides inside the hero dict under
## hero["customization"] (Progression.normalize_hero copies unknown hero
## keys, so the v4 save file carries it with no schema change). Its own
## keys are "hero_name" (String), "cape" (int 0-5), "plume" (int 0-5).
## apply_to_hero() also mirrors the sanitized name into hero["name"] so
## battle logs, the hero screen and the map token show it immediately.
##
## Cape precedence: a chosen cape color ALWAYS wins over the level-tier
## cape color (HeroTiers.cape_color_for). The Lv10+ gold trim still
## applies on top of a custom cape — trim is a tier reward, color is
## the player's identity. Sword glow tiers are untouched; the trail
## color merely echoes the same 3/5/8/10 thresholds.

const Tiers := preload("hero_tiers.gd")

# ---------------------------------------------------------------------------
# Palette. Index 0 is the shipped v3/v4 look, so a fresh hero (and every
# pre-v5 save) renders exactly as before.
# ---------------------------------------------------------------------------
const CAPE_NAMES := ["Ember Red", "Royal Blue", "Forest Green", "Violet", "Gold", "Midnight"]
const CAPE_COLORS := [
	Color(0.55, 0.07, 0.1), # Ember Red — HeroTiers.CAPE_RED (v3 cape)
	Color(0.1, 0.18, 0.62), # Royal Blue — HeroTiers.CAPE_BLUE (Lv5 tier)
	Color(0.08, 0.42, 0.18), # Forest Green
	Color(0.42, 0.16, 0.62), # Violet
	Color(0.85, 0.6, 0.15), # Gold
	Color(0.05, 0.05, 0.07), # Midnight — HeroTiers.CAPE_BLACK (Lv10 tier)
]

const PLUME_NAMES := ["Ember Red", "Royal Blue", "Forest Green", "Violet", "Gold", "Midnight"]
const PLUME_COLORS := [
	Color(0.88, 0.13, 0.15), # Ember Red — battle.gd v3 plume
	Color(0.15, 0.35, 0.95), # Royal Blue
	Color(0.12, 0.65, 0.25), # Forest Green
	Color(0.6, 0.25, 0.85), # Violet
	Color(1.0, 0.75, 0.2), # Gold
	Color(0.12, 0.12, 0.28), # Midnight (deep navy; pure black would vanish)
]

const DEFAULT_NAME := "Ash"
const NAME_MAX_LENGTH := 12
const SAVE_KEY := "customization" # hero["customization"]

# Sword-trail colors, indexed by HeroTiers sword tier (0-4). Tiers 1-3
# reuse the exact emission colors hero_tiers.gd puts on the blade, so
# the trail always matches the glow; tier 4 uses the ember-flame ramp's
# hot orange, tier 0 a faint steel wisp.
const TRAIL_COLORS := [
	Color(0.75, 0.8, 0.85, 0.35), # 0 plain blade: faint steel
	Color(0.65, 0.78, 1.0), # 1 Lv3+ faint glow
	Color(0.25, 0.5, 1.0), # 2 Lv5+ azure
	Color(1.0, 0.72, 0.2), # 3 Lv8+ gold
	Color(1.0, 0.55, 0.12), # 4 Lv10+ ember flames
]

# UI palette — mirrors shop_screen.gd / map_screen.gd / hero_screen.gd
# (those screens keep private copies of the same constants).
const COL_PANEL := Color(0.05, 0.08, 0.07, 0.97)
const COL_TITLE := Color(1.0, 0.62, 0.1)
const COL_GOLD := Color(1.0, 0.85, 0.3)
const COL_ACCENT := Color(0.85, 0.45, 0.08)
const SWATCH_SIZE := 118.0 # v6 UX: larger touch target (6*118+5*12=768 fits 860 panel)


# ---------------------------------------------------------------------------
# Name validation
# ---------------------------------------------------------------------------

## Trim, keep only letters / numbers / spaces, collapse space runs,
## cap at NAME_MAX_LENGTH chars; empty result falls back to "Ash".
## ASCII letters only — the game's font and save format stay simple,
## and anything else (punctuation, emoji, control chars) is dropped.
static func sanitize_name(s: String) -> String:
	var kept := ""
	for i in s.length():
		var code := s.unicode_at(i)
		var is_letter := (code >= 65 and code <= 90) or (code >= 97 and code <= 122)
		var is_digit := code >= 48 and code <= 57
		if is_letter or is_digit or code == 32: # space
			kept += s[i]
	# Collapse runs of spaces and trim both ends.
	var parts := kept.split(" ", false)
	var clean := " ".join(parts)
	if clean.length() > NAME_MAX_LENGTH:
		clean = clean.substr(0, NAME_MAX_LENGTH).strip_edges()
	return clean if clean != "" else DEFAULT_NAME


# ---------------------------------------------------------------------------
# Customization dict: defaults, normalization, persistence
# ---------------------------------------------------------------------------

static func customization_default() -> Dictionary:
	return {"hero_name": DEFAULT_NAME, "cape": 0, "plume": 0}


static func clamp_cape_index(index: int) -> int:
	return clampi(index, 0, CAPE_COLORS.size() - 1)


static func clamp_plume_index(index: int) -> int:
	return clampi(index, 0, PLUME_COLORS.size() - 1)


## Any raw dict (save file, UI state, partial) -> a complete, valid
## customization dict. Accepts "name" as an alias for "hero_name";
## JSON floats coerce to ints; unknown keys are dropped.
static func normalize_customization(raw: Dictionary) -> Dictionary:
	var out := customization_default()
	if raw.has("hero_name"):
		out["hero_name"] = sanitize_name(String(raw["hero_name"]))
	elif raw.has("name"):
		out["hero_name"] = sanitize_name(String(raw["name"]))
	out["cape"] = clamp_cape_index(int(raw.get("cape", 0)))
	out["plume"] = clamp_plume_index(int(raw.get("plume", 0)))
	return out


## Save-shape copy (plain JSON-safe values, canonical keys).
static func to_save_dict(custom: Dictionary) -> Dictionary:
	return normalize_customization(custom)


## Inverse of to_save_dict(); tolerant of missing/legacy shapes.
static func from_save_dict(raw: Variant) -> Dictionary:
	if raw is Dictionary:
		return normalize_customization(raw)
	return customization_default()


## Write `custom` into a hero dict (in place): hero["customization"]
## for the save file, hero["name"] mirrored for logs/UI.
static func apply_to_hero(hero: Dictionary, custom: Dictionary) -> Dictionary:
	var clean := normalize_customization(custom)
	if not hero.is_empty():
		hero[SAVE_KEY] = clean.duplicate()
		hero["name"] = clean["hero_name"]
	return clean


## Read the customization back out of a hero dict (default when the
## hero predates v5 customization).
static func customization_from_hero(hero: Dictionary) -> Dictionary:
	return from_save_dict(hero.get(SAVE_KEY, {}))


# ---------------------------------------------------------------------------
# Material-ready color helpers
# ---------------------------------------------------------------------------

static func cape_color(index: int) -> Color:
	return CAPE_COLORS[clamp_cape_index(index)]


static func plume_color(index: int) -> Color:
	return PLUME_COLORS[clamp_plume_index(index)]


static func cape_name(index: int) -> String:
	return CAPE_NAMES[clamp_cape_index(index)]


static func plume_name(index: int) -> String:
	return PLUME_NAMES[clamp_plume_index(index)]


## Emission companion for a cape color: same hue, slightly deepened so
## the cloth glows without washing out (matches hero_tiers' ratios).
static func cape_emission(index: int) -> Color:
	var c := cape_color(index)
	return Color(c.r * 0.85, c.g * 0.85, c.b * 0.85)


static func plume_emission(index: int) -> Color:
	var c := plume_color(index)
	return Color(c.r * 0.7, c.g * 0.7, c.b * 0.7)


## Fresh cape material (roughness/emission match battle.gd's cape).
static func make_cape_material(index: int) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	apply_cape_to_material(mat, index)
	return mat


static func apply_cape_to_material(mat: StandardMaterial3D, index: int) -> void:
	mat.albedo_color = cape_color(index)
	mat.roughness = 0.9
	mat.emission_enabled = true
	mat.emission = cape_emission(index)
	mat.emission_energy_multiplier = 0.45


## Fresh plume material (matches battle.gd's plume build).
static func make_plume_material(index: int) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	apply_plume_to_material(mat, index)
	return mat


static func apply_plume_to_material(mat: StandardMaterial3D, index: int) -> void:
	mat.albedo_color = plume_color(index)
	mat.roughness = 0.85
	mat.emission_enabled = true
	mat.emission = plume_emission(index)
	mat.emission_energy_multiplier = 0.5


## Recolor a plume MeshInstance3D in place (creates its material
## override when missing). Returns false when `plume` is null.
static func apply_plume_color(plume: MeshInstance3D, index: int) -> bool:
	if plume == null:
		return false
	var mat := plume.material_override as StandardMaterial3D
	if mat == null:
		plume.material_override = make_plume_material(index)
	else:
		apply_plume_to_material(mat, index)
	return true


# ---------------------------------------------------------------------------
# Sword trail (tier-aligned with hero_tiers.gd glow levels 3/5/8/10)
# ---------------------------------------------------------------------------

## 0 plain · 1 Lv3+ · 2 Lv5+ · 3 Lv8+ · 4 Lv10+ — read straight from
## HeroTiers so the trail can never drift from the sword glow tiers.
static func trail_tier_for_level(level: int) -> int:
	return int(Tiers.tier_for_level(level)["sword_tier"])


static func trail_color_for_level(level: int) -> Color:
	return TRAIL_COLORS[clampi(trail_tier_for_level(level), 0, TRAIL_COLORS.size() - 1)]


# ---------------------------------------------------------------------------
# Applying customization to the live hero scene
# ---------------------------------------------------------------------------

## Defensive plume lookup, mirroring HeroTiers' cape-cloth search:
## battle.gd builds the plume as an unnamed SphereMesh (radius 0.14)
## MeshInstance3D under the head BoneAttachment3D.
static func find_plume(hero_root: Node) -> MeshInstance3D:
	if hero_root == null:
		return null
	var stack: Array[Node] = [hero_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and cur.get_parent() is BoneAttachment3D:
			var sm := (cur as MeshInstance3D).mesh as SphereMesh
			if sm != null and absf(sm.radius - 0.14) < 0.03:
				return cur as MeshInstance3D
		for c in cur.get_children():
			stack.append(c)
	return null


## One-call application for the coordinator: tier visuals with the
## custom cape color winning, plume recolored, trail color reported
## for the swing-trail particles. Safe on a null / partial hero tree.
## Returns HeroTiers.apply_tier's info plus:
##   plume_found, plume_color (Color), trail_color (Color),
##   customization (the normalized dict that was applied)
static func apply_customization(hero_root: Node3D, custom: Dictionary, level: int) -> Dictionary:
	var clean := normalize_customization(custom)
	var info := Tiers.apply_tier(hero_root, level, cape_color(int(clean["cape"])))
	info["plume_found"] = false
	info["plume_color"] = plume_color(int(clean["plume"]))
	info["trail_color"] = trail_color_for_level(level)
	info["customization"] = clean
	if hero_root != null:
		var plume := find_plume(hero_root)
		if plume != null:
			info["plume_found"] = apply_plume_color(plume, int(clean["plume"]))
	return info


# ---------------------------------------------------------------------------
# UI: customization panel (title screen / hero screen mount)
# ---------------------------------------------------------------------------

## Build the panel and add it to `parent` (parent may be null, in
## which case the unparented panel is returned). `on_change` is called
## with a fresh normalized Dictionary after every committed change:
## name submit / focus-out, cape swatch tap, plume swatch tap.
## Node names for coordinator/tests: CustomNameEdit, CapeSwatch_0..5,
## PlumeSwatch_0..5, CapeColorName, PlumeColorName, CapePreview,
## PlumePreview, CustomPreview.
static func build_customization_panel(parent: Control, current: Dictionary, on_change: Callable) -> PanelContainer:
	var state := normalize_customization(current)

	var panel := PanelContainer.new()
	panel.name = "CustomizationPanel"
	panel.set_meta("customization", state)
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_PANEL
	sb.set_corner_radius_all(14)
	sb.border_color = COL_GOLD
	sb.set_border_width_all(2)
	sb.shadow_size = 6
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", sb)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var title := _label("HERO CUSTOMIZATION", 52, COL_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	# --- Name ---
	box.add_child(_label("Hero name", 40, COL_GOLD))
	var name_edit := LineEdit.new()
	name_edit.name = "CustomNameEdit"
	name_edit.max_length = NAME_MAX_LENGTH
	name_edit.placeholder_text = DEFAULT_NAME
	name_edit.text = String(state["hero_name"])
	name_edit.custom_minimum_size = Vector2(0, 140)
	name_edit.add_theme_font_size_override("font_size", 46)
	name_edit.add_theme_color_override("font_color", Color.WHITE)
	name_edit.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.45))
	var edit_sb := StyleBoxFlat.new()
	edit_sb.bg_color = Color(0.08, 0.12, 0.1)
	edit_sb.set_corner_radius_all(14)
	edit_sb.border_color = Color(1, 1, 1, 0.25)
	edit_sb.set_border_width_all(2)
	edit_sb.content_margin_left = 20
	edit_sb.content_margin_right = 20
	name_edit.add_theme_stylebox_override("normal", edit_sb)
	var edit_focus := edit_sb.duplicate() as StyleBoxFlat
	edit_focus.border_color = COL_GOLD
	name_edit.add_theme_stylebox_override("focus", edit_focus)
	box.add_child(name_edit)

	# --- Cape swatches ---
	var cape_head := HBoxContainer.new()
	cape_head.add_theme_constant_override("separation", 12)
	cape_head.add_child(_label("Cape color", 40, COL_GOLD))
	var cape_name_label := _label(cape_name(int(state["cape"])), 40, Color.WHITE)
	cape_name_label.name = "CapeColorName"
	cape_head.add_child(cape_name_label)
	box.add_child(cape_head)
	var cape_row := HBoxContainer.new()
	cape_row.add_theme_constant_override("separation", 12)
	box.add_child(cape_row)
	for i in CAPE_COLORS.size():
		var swatch := Button.new()
		swatch.name = "CapeSwatch_%d" % i
		swatch.custom_minimum_size = Vector2(SWATCH_SIZE, SWATCH_SIZE)
		swatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		swatch.tooltip_text = CAPE_NAMES[i]
		_style_swatch(swatch, CAPE_COLORS[i], i == int(state["cape"]))
		var idx := i
		swatch.pressed.connect(func() -> void:
			var st: Dictionary = panel.get_meta("customization")
			st["cape"] = idx
			_refresh_panel_widgets(panel)
			if on_change.is_valid():
				on_change.call(normalize_customization(st)))
		cape_row.add_child(swatch)

	# --- Plume swatches ---
	var plume_head := HBoxContainer.new()
	plume_head.add_theme_constant_override("separation", 12)
	plume_head.add_child(_label("Plume color", 40, COL_GOLD))
	var plume_name_label := _label(plume_name(int(state["plume"])), 40, Color.WHITE)
	plume_name_label.name = "PlumeColorName"
	plume_head.add_child(plume_name_label)
	box.add_child(plume_head)
	var plume_row := HBoxContainer.new()
	plume_row.add_theme_constant_override("separation", 12)
	box.add_child(plume_row)
	for i in PLUME_COLORS.size():
		var swatch := Button.new()
		swatch.name = "PlumeSwatch_%d" % i
		swatch.custom_minimum_size = Vector2(SWATCH_SIZE, SWATCH_SIZE)
		swatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		swatch.tooltip_text = PLUME_NAMES[i]
		_style_swatch(swatch, PLUME_COLORS[i], i == int(state["plume"]))
		var idx := i
		swatch.pressed.connect(func() -> void:
			var st: Dictionary = panel.get_meta("customization")
			st["plume"] = idx
			_refresh_panel_widgets(panel)
			if on_change.is_valid():
				on_change.call(normalize_customization(st)))
		plume_row.add_child(swatch)

	# --- Live preview ---
	var preview_row := HBoxContainer.new()
	preview_row.add_theme_constant_override("separation", 12)
	var cape_preview := Panel.new()
	cape_preview.name = "CapePreview"
	cape_preview.custom_minimum_size = Vector2(88, 88)
	preview_row.add_child(cape_preview)
	var plume_preview := Panel.new()
	plume_preview.name = "PlumePreview"
	plume_preview.custom_minimum_size = Vector2(88, 88)
	preview_row.add_child(plume_preview)
	var preview_label := _label("", 36, Color(1, 1, 1, 0.85))
	preview_label.name = "CustomPreview"
	preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_row.add_child(preview_label)
	box.add_child(preview_row)
	var note := _label("Changes apply to your hero in battle right away.", 32, Color(1, 1, 1, 0.55))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)

	# Name commits on submit / focus-out (rewriting mid-typing would
	# fight the caret; the field is rewritten with the clean value).
	var commit_name := func() -> void:
		var st: Dictionary = panel.get_meta("customization")
		var clean := sanitize_name(name_edit.text)
		st["hero_name"] = clean
		name_edit.text = clean
		_refresh_panel_widgets(panel)
		if on_change.is_valid():
			on_change.call(normalize_customization(st))
	name_edit.text_submitted.connect(func(_t: String) -> void: commit_name.call())
	name_edit.focus_exited.connect(func() -> void: commit_name.call())

	_refresh_panel_widgets(panel)
	if parent != null:
		parent.add_child(panel)
	return panel


## Push a new customization dict into an existing panel (controls,
## swatch outlines and preview update in place; no on_change fired).
static func refresh_customization_panel(panel: PanelContainer, current: Dictionary) -> void:
	if panel == null:
		return
	panel.set_meta("customization", normalize_customization(current))
	_refresh_panel_widgets(panel)


static func _refresh_panel_widgets(panel: PanelContainer) -> void:
	var state: Dictionary = panel.get_meta("customization", customization_default())
	var cape_idx := clamp_cape_index(int(state.get("cape", 0)))
	var plume_idx := clamp_plume_index(int(state.get("plume", 0)))
	for i in CAPE_COLORS.size():
		var swatch := panel.find_child("CapeSwatch_%d" % i, true, false) as Button
		if swatch != null:
			_style_swatch(swatch, CAPE_COLORS[i], i == cape_idx)
	for i in PLUME_COLORS.size():
		var swatch := panel.find_child("PlumeSwatch_%d" % i, true, false) as Button
		if swatch != null:
			_style_swatch(swatch, PLUME_COLORS[i], i == plume_idx)
	var cape_name_label := panel.find_child("CapeColorName", true, false) as Label
	if cape_name_label != null:
		cape_name_label.text = cape_name(cape_idx)
	var plume_name_label := panel.find_child("PlumeColorName", true, false) as Label
	if plume_name_label != null:
		plume_name_label.text = plume_name(plume_idx)
	var name_edit := panel.find_child("CustomNameEdit", true, false) as LineEdit
	if name_edit != null and not name_edit.has_focus():
		name_edit.text = String(state.get("hero_name", DEFAULT_NAME))
	_style_preview_chip(panel.find_child("CapePreview", true, false) as Panel, cape_color(cape_idx))
	_style_preview_chip(panel.find_child("PlumePreview", true, false) as Panel, plume_color(plume_idx))
	var preview := panel.find_child("CustomPreview", true, false) as Label
	if preview != null:
		preview.text = "Preview: %s · %s cape · %s plume" % [
			sanitize_name(String(state.get("hero_name", DEFAULT_NAME))),
			cape_name(cape_idx), plume_name(plume_idx)]


static func _style_preview_chip(chip: Panel, color: Color) -> void:
	if chip == null:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(14)
	sb.border_color = Color(1, 1, 1, 0.35)
	sb.set_border_width_all(2)
	chip.add_theme_stylebox_override("panel", sb)


## Swatch styling: filled color block, gold outline + check when
## selected (shop/map 14px corners + shadow convention).
static func _style_swatch(b: Button, color: Color, selected: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(14)
	sb.shadow_size = 6
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_offset = Vector2(0, 3)
	if selected:
		sb.border_color = COL_GOLD
		sb.set_border_width_all(6)
	else:
		sb.border_color = Color(1, 1, 1, 0.2)
		sb.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", sb)
	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = color.lightened(0.15)
	b.add_theme_stylebox_override("hover", hover)
	var pressed := sb.duplicate() as StyleBoxFlat
	pressed.bg_color = color.darkened(0.12)
	b.add_theme_stylebox_override("pressed", pressed)
	var focus := sb.duplicate() as StyleBoxFlat
	focus.border_color = Color(1.0, 0.85, 0.3)
	focus.set_border_width_all(6)
	b.add_theme_stylebox_override("focus", focus)
	b.text = "✓" if selected else ""
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 6)
	b.add_theme_font_size_override("font_size", 48)
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 144.0)


static func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
