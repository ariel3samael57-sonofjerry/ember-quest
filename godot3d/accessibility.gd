class_name Accessibility
extends RefCounted
## Ember Quest v4 — accessibility settings + apply helpers (Worker C).
##
## State: {high_contrast: bool, text_size: "normal"/"large", reduce_flash: bool}
## Persisted to user://emberquest_accessibility.json using the same
## FileAccess + JSON convention as battle.gd's v3 settings
## (user://emberquest_settings.json), kept in a separate file so the v3
## settings file is untouched.
##
## Coordinator integration (battle.gd currently styles UI with per-control
## theme overrides — add_theme_font_size_override / StyleBoxFlat overrides —
## and there is no central Theme resource):
##   var a11y := Accessibility.new()          # auto-loads saved settings
##   a11y.apply_to_control_tree(ui_root)      # scales font overrides, HC styleboxes
##   a11y.apply_outlines(hero_node, a11y.high_contrast)
##   a11y.apply_outlines(enemy_node, a11y.high_contrast)   # re-call per enemy spawn
##   # in _flash_hit_vignette():  if not a11y.flash_enabled(): return
##   # when setting shake_amp:    shake_amp = base * a11y.shake_scale()
##   # fireburst flash light:     energy *= a11y.flash_alpha_scale()
## Re-call apply_to_control_tree / apply_outlines after any toggle changes.
## Both apply functions are idempotent and restore originals when a setting
## is turned back off (originals are stashed in node metadata).

const SAVE_PATH := "user://emberquest_accessibility.json"
const TEXT_SCALE_LARGE := 1.25
const TEXT_SIZES: Array[String] = ["normal", "large"]

const _META_FONT_BASE := "a11y_base_font_size"
const _META_NORMAL_FONT_BASE := "a11y_base_normal_font_size"
const _META_SB_PREFIX := "a11y_orig_sb_"
const _META_COLOR_PREFIX := "a11y_orig_color_"
const _META_OUTLINE := "a11y_outline"

var high_contrast := false
var text_size := "normal"
var reduce_flash := false

var _outline_shader: Shader


func _init(auto_load: bool = true) -> void:
	if auto_load:
		load_settings()


# ------------------------------------------------------------------ state
func load_settings() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		apply_dict(parsed)
		return true
	return false


func save_settings() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict()))
	f.close()
	return true


func to_dict() -> Dictionary:
	return {
		"high_contrast": high_contrast,
		"text_size": text_size,
		"reduce_flash": reduce_flash,
	}


func apply_dict(d: Dictionary) -> void:
	high_contrast = bool(d.get("high_contrast", false))
	var ts := str(d.get("text_size", "normal"))
	text_size = ts if TEXT_SIZES.has(ts) else "normal"
	reduce_flash = bool(d.get("reduce_flash", false))


func set_high_contrast(v: bool) -> void:
	high_contrast = v
	save_settings()


func set_text_size(v: String) -> void:
	text_size = v if TEXT_SIZES.has(v) else "normal"
	save_settings()


func set_reduce_flash(v: bool) -> void:
	reduce_flash = v
	save_settings()


# ------------------------------------------------------- reduce-flash flags
## Screen-space flashes (hit vignette, _flash bursts, fireburst light) should
## be skipped entirely when this returns false.
func flash_enabled() -> bool:
	return not reduce_flash


## Multiplier for camera shake amplitude (battle.gd `shake_amp`).
func shake_scale() -> float:
	return 0.25 if reduce_flash else 1.0


## Multiplier for flash alphas/energies if the coordinator prefers dimming
## over skipping (0.0 = fully suppressed).
func flash_alpha_scale() -> float:
	return 0.0 if reduce_flash else 1.0


func text_scale() -> float:
	return TEXT_SCALE_LARGE if text_size == "large" else 1.0


# ------------------------------------------------------------------- theme
## Applies the settings to a Theme resource (for any UI the coordinator
## themes centrally). High contrast: near-black panels, 3px light borders,
## white text. Large text: default font size scaled x1.25 (base 32 matches
## the v3 body-text size used across battle.gd). When both settings are off
## this writes v3-like defaults, so it is safe to call unconditionally.
func apply_to_theme(theme: Theme) -> void:
	if theme == null:
		return
	var scale := text_scale()
	theme.default_font_size = int(round(32.0 * scale))
	theme.set_font_size("font_size", "Label", int(round(32.0 * scale)))
	theme.set_font_size("font_size", "Button", int(round(52.0 * scale)))
	theme.set_font_size("normal_font_size", "RichTextLabel", int(round(32.0 * scale)))

	var text_col := Color.WHITE if high_contrast else Color(0.92, 0.95, 0.92)
	theme.set_color("font_color", "Label", text_col)
	theme.set_color("font_color", "Button", text_col)
	theme.set_color("font_hover_color", "Button", text_col)
	theme.set_color("font_pressed_color", "Button", text_col)
	theme.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.55))
	theme.set_color("default_color", "RichTextLabel", text_col)
	if high_contrast:
		theme.set_color("font_outline_color", "Label", Color.BLACK)
		theme.set_constant("outline_size", "Label", 8)
		theme.set_color("font_outline_color", "Button", Color.BLACK)
		theme.set_constant("outline_size", "Button", 8)
	else:
		theme.set_constant("outline_size", "Label", 0)
		theme.set_constant("outline_size", "Button", 0)

	theme.set_stylebox("panel", "PanelContainer", _panel_stylebox())
	theme.set_stylebox("panel", "Panel", _panel_stylebox())
	theme.set_stylebox("normal", "Button", _button_stylebox(Color(0.16, 0.3, 0.18)))
	theme.set_stylebox("hover", "Button", _button_stylebox(Color(0.22, 0.4, 0.24)))
	theme.set_stylebox("pressed", "Button", _button_stylebox(Color(0.22, 0.4, 0.24)))
	theme.set_stylebox("disabled", "Button", _button_stylebox(Color(0.1, 0.12, 0.1)))
	var bar_bg := _flat(Color(0.02, 0.02, 0.03, 0.95), 8)
	if high_contrast:
		_set_border(bar_bg, Color.WHITE, 2)
	theme.set_stylebox("background", "ProgressBar", bar_bg)


func _panel_stylebox() -> StyleBoxFlat:
	if high_contrast:
		var sb := _flat(Color(0.015, 0.015, 0.02, 0.97), 14)
		_set_border(sb, Color(1.0, 0.95, 0.6), 3)
		return sb
	return _flat(Color(0.05, 0.09, 0.06, 0.92), 14)


func _button_stylebox(base: Color) -> StyleBoxFlat:
	var sb := _flat(Color(0.03, 0.03, 0.04, 0.98) if high_contrast else base, 14)
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	sb.shadow_size = 6
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_offset = Vector2(0, 3)
	if high_contrast:
		_set_border(sb, Color.WHITE, 3)
	return sb


func _flat(bg: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	return sb


func _set_border(sb: StyleBoxFlat, col: Color, width: int) -> void:
	sb.border_color = col
	sb.border_width_left = width
	sb.border_width_right = width
	sb.border_width_top = width
	sb.border_width_bottom = width


# ------------------------------------------------- per-control tree apply
## Walks a Control tree and adjusts the per-control theme overrides that
## battle.gd v3 uses: scales existing font_size / normal_font_size overrides
## by text_scale() (base sizes stashed in metadata, so repeated calls never
## compound), and in high-contrast mode forces white text with a black
## outline plus 3px light borders on panel/button styleboxes. Turning a
## setting off restores the stashed originals. Returns controls adjusted.
func apply_to_control_tree(root: Control) -> int:
	if root == null:
		return 0
	var count := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Control:
			if _apply_to_control(cur as Control):
				count += 1
		for c in cur.get_children():
			stack.append(c)
	return count


func _apply_to_control(c: Control) -> bool:
	var changed := false
	var scale := text_scale()
	# Font sizes: scale from the stashed base, never from the scaled value.
	if c.has_theme_font_size_override("font_size"):
		if not c.has_meta(_META_FONT_BASE):
			c.set_meta(_META_FONT_BASE, c.get_theme_font_size("font_size"))
		c.add_theme_font_size_override("font_size", int(round(float(c.get_meta(_META_FONT_BASE)) * scale)))
		changed = true
	if c.has_theme_font_size_override("normal_font_size"):
		if not c.has_meta(_META_NORMAL_FONT_BASE):
			c.set_meta(_META_NORMAL_FONT_BASE, c.get_theme_font_size("normal_font_size"))
		c.add_theme_font_size_override("normal_font_size", int(round(float(c.get_meta(_META_NORMAL_FONT_BASE)) * scale)))
		changed = true
	# Text color + outline.
	for color_name in ["font_color", "default_color"]:
		if c.has_theme_color_override(color_name):
			var meta: String = _META_COLOR_PREFIX + String(color_name)
			if high_contrast:
				if not c.has_meta(meta):
					c.set_meta(meta, c.get_theme_color(color_name))
				c.add_theme_color_override(color_name, Color.WHITE)
			elif c.has_meta(meta):
				c.add_theme_color_override(color_name, c.get_meta(meta))
			changed = true
	if high_contrast and (c is Label or c is Button or c is RichTextLabel):
		c.add_theme_color_override("font_outline_color", Color.BLACK)
		c.add_theme_constant_override("outline_size", 8)
		changed = true
	elif not high_contrast and c is Button:
		# v6: buttons keep a readability outline in normal mode too.
		c.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		c.add_theme_constant_override("outline_size", 6)
		changed = true
	elif not high_contrast and c.has_theme_constant_override("outline_size"):
		c.remove_theme_constant_override("outline_size")
		c.remove_theme_color_override("font_outline_color")
		changed = true
	# v6: large text also grows touch targets (base stashed, never compounds).
	if c is Button or c is HSlider or c is LineEdit:
		if c.custom_minimum_size.y > 0.0:
			if not c.has_meta("a11y_base_min_h"):
				c.set_meta("a11y_base_min_h", c.custom_minimum_size.y)
			c.custom_minimum_size.y = float(c.get_meta("a11y_base_min_h")) * scale
			changed = true
	# Styleboxes: panels, buttons, bars.
	for sb_name in ["panel", "normal", "hover", "pressed", "disabled", "background", "fill"]:
		if c.has_theme_stylebox_override(sb_name):
			var meta: String = _META_SB_PREFIX + String(sb_name)
			if high_contrast:
				if not c.has_meta(meta):
					c.set_meta(meta, c.get_theme_stylebox(sb_name).duplicate())
				var sb := (c.get_meta(meta) as StyleBox).duplicate() as StyleBoxFlat
				if sb != null:
					if sb_name == "panel" or sb_name == "background":
						sb.bg_color = Color(0.015, 0.015, 0.02, 0.97)
					_set_border(sb, Color(1.0, 0.95, 0.6) if sb_name == "panel" else Color.WHITE, 3)
					c.add_theme_stylebox_override(sb_name, sb)
					changed = true
			elif c.has_meta(meta):
				c.add_theme_stylebox_override(sb_name, (c.get_meta(meta) as StyleBox).duplicate())
				changed = true
	return changed


# ------------------------------------------------------------- 3D outlines
## Fresnel rim/outline material for high-contrast character readability.
## Same shader family as battle.gd's v3 _rim_material (blend_add fresnel
## next_pass), but stronger and tighter to the silhouette edge so characters
## separate from busy backgrounds. Safe on skinned meshes (no vertex
## displacement, fragment-only).
func make_outline_material(color: Color = Color(1.0, 0.95, 0.55), strength: float = 1.8) -> ShaderMaterial:
	if _outline_shader == null:
		_outline_shader = Shader.new()
		_outline_shader.code = "shader_type spatial;\nrender_mode blend_add, depth_draw_never, cull_back;\nuniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.55, 1.0);\nuniform float strength = 1.8;\nvoid fragment() {\n\tfloat f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);\n\tfloat a = clamp(f * strength, 0.0, 1.0);\n\tALBEDO = rim_color.rgb * a;\n\tALPHA = a;\n}\n"
	var sm := ShaderMaterial.new()
	sm.shader = _outline_shader
	sm.set_shader_parameter("rim_color", color)
	sm.set_shader_parameter("strength", strength)
	sm.set_meta(_META_OUTLINE, true)
	return sm


## Adds (enabled=true) or removes (enabled=false) the outline material on
## every MeshInstance3D under `root`. The outline is appended at the END of
## each material's next_pass chain, so battle.gd's v3 rim pass keeps
## rendering underneath it; disabling splices only our pass back out.
## Materials that only exist on the mesh resource are duplicated into
## surface overrides first (shared resources are never mutated).
## Returns the number of surfaces whose chain changed.
func apply_outlines(root: Node3D, enabled: bool, color: Color = Color(1.0, 0.95, 0.55)) -> int:
	if root == null:
		return 0
	var changed := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			changed += _apply_outline_to_mesh(cur as MeshInstance3D, enabled, color)
		for c in cur.get_children():
			stack.append(c)
	return changed


func _apply_outline_to_mesh(mi: MeshInstance3D, enabled: bool, color: Color) -> int:
	if mi.mesh == null:
		return 0
	var changed := 0
	if mi.material_override != null:
		if _chain_outline(mi.material_override, enabled, color):
			changed += 1
		return changed
	for i in mi.mesh.get_surface_count():
		var mat := mi.get_surface_override_material(i)
		if mat == null:
			var mesh_mat := mi.mesh.surface_get_material(i)
			if mesh_mat == null:
				continue
			if not enabled:
				continue  # nothing of ours can be on a pristine mesh material
			mat = mesh_mat.duplicate()
			mi.set_surface_override_material(i, mat)
		if _chain_outline(mat, enabled, color):
			changed += 1
	return changed


func _chain_outline(mat: Material, enabled: bool, color: Color) -> bool:
	if enabled:
		var tail := mat
		while tail.next_pass != null:
			if tail.next_pass.has_meta(_META_OUTLINE):
				return false  # already applied
			tail = tail.next_pass
		tail.next_pass = make_outline_material(color)
		return true
	var prev := mat
	while prev.next_pass != null:
		if prev.next_pass.has_meta(_META_OUTLINE):
			prev.next_pass = prev.next_pass.next_pass
			return true
		prev = prev.next_pass
	return false
