extends Control
class_name HeroScreen

## Ember Quest v4 — HERO SCREEN (code-built). Worker B2.
## Pure view: owns no game state; the coordinator feeds it state
## dictionaries and reacts to its closed signal. Open from title/battle.
##
## ---------------------------------------------------------------------------
## COORDINATOR API
## ---------------------------------------------------------------------------
##   var hero_screen := HeroScreen.new()
##   parent.add_child(hero_screen.build(state))  # build() returns self
##   # or: var hero_screen := HeroScreen.create(state); add_child(...)
##   hero_screen.closed.connect(_on_hero_closed)
##   hero_screen.refresh(new_state)              # after battles/buys
##
## State dictionary (all keys optional):
##   {"hero": {...}, "progression": {...}}   # Progression.state_dict()
##   "base_crit": 0.15        # optional; GameLogic.critical_chance base
##   "effective_crit": 0.27   # optional; overrides computed crit display
## A Progression.deserialize()/load_file() result works as-is. Crit is
## computed as base + charms + Charms of Focus + allocation (clamped to
## GameLogic's 0.50) unless "effective_crit" is supplied.
##
## Shows: portrait medallion (hero initial, tier color by level via
## HeroTiers), name/level + tier description, XP bar with "XP x/y",
## stats grid (ATK/DEF/HP/Crit/Gold/Gems/Potions/Elixirs), active
## whetstone buff line, charm collection (owned + locked with source),
## [Close]. Layout matches map_screen/shop_screen (1080x2400, dark
## panels, ember/gold palette, 14px corners).

signal closed

const Prog := preload("progression.gd")
const Tiers := preload("hero_tiers.gd")

const COL_PANEL := Color(0.05, 0.08, 0.07, 0.97)
const COL_TITLE := Color(1.0, 0.62, 0.1)
const COL_GOLD := Color(1.0, 0.85, 0.3)
const COL_CLOSE := Color(0.35, 0.2, 0.14)
const COL_BAR_BG := Color(0.08, 0.12, 0.1)
const COL_BAR_FILL := Color(1.0, 0.62, 0.1)
const PORTRAIT_SIZE := 168.0

# Portrait medallion color per HeroTiers sword tier (0..4).
const TIER_COLORS := [
	Color(0.35, 0.4, 0.38), # 0 plain
	Color(0.45, 0.55, 0.7), # 1 faint glow
	Color(0.2, 0.45, 0.85), # 2 azure
	Color(0.85, 0.65, 0.15), # 3 golden
	Color(0.9, 0.4, 0.1), # 4 ember flames
]

var _portrait: Panel
var _portrait_label: Label
var _name_label: Label
var _tier_label: Label
var _xp_bar: ProgressBar
var _xp_label: Label
var _stat_values: Dictionary = {} # stat key -> Label
var _buff_label: Label
var _charms_box: VBoxContainer
var _built := false


static func create(state: Dictionary) -> Control:
	# load() instead of the class name so this compiles before the
	# project's global script class cache exists (test_logic.gd style).
	var screen = load("res://hero_screen.gd").new()
	screen.build(state)
	return screen


## Build the full-rect hero screen into self and return self.
## Safe to call again: rebuilds from scratch.
func build(state: Dictionary) -> Control:
	for child in get_children():
		child.queue_free()
	_stat_values.clear()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.04, 0.035, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)

	var title := _label("HERO", 58, COL_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	scroll.add_child(body)

	# Portrait + name block.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 24)
	body.add_child(header)
	_portrait = Panel.new()
	_portrait.name = "HeroPortrait"
	_portrait.custom_minimum_size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_portrait)
	_portrait_label = _label("A", 96, Color.WHITE)
	_portrait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_portrait_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait.add_child(_portrait_label)
	var name_box := VBoxContainer.new()
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.add_theme_constant_override("separation", 6)
	_name_label = _label("", 52, Color.WHITE)
	_name_label.name = "HeroName"
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_box.add_child(_name_label)
	_tier_label = _label("", 38, COL_GOLD)
	_tier_label.name = "HeroTier"
	_tier_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_box.add_child(_tier_label)
	header.add_child(name_box)

	# XP bar.
	_xp_bar = ProgressBar.new()
	_xp_bar.name = "XpBar"
	_xp_bar.custom_minimum_size = Vector2(0, 52)
	_xp_bar.min_value = 0
	_xp_bar.max_value = 40
	_xp_bar.value = 0
	_xp_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = COL_BAR_BG
	bar_bg.set_corner_radius_all(10)
	bar_bg.border_color = Color(1, 1, 1, 0.25)
	bar_bg.set_border_width_all(2)
	_xp_bar.add_theme_stylebox_override("background", bar_bg)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = COL_BAR_FILL
	bar_fill.set_corner_radius_all(10)
	_xp_bar.add_theme_stylebox_override("fill", bar_fill)
	body.add_child(_xp_bar)
	_xp_label = _label("", 38, Color.WHITE)
	_xp_label.name = "XpLabel"
	_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_xp_label)

	# Stats grid (2 columns x 4 rows).
	var grid := GridContainer.new()
	grid.name = "StatsGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	body.add_child(grid)
	for stat in [
		{"key": "attack", "label": "Attack"},
		{"key": "defense", "label": "Defense"},
		{"key": "hp", "label": "HP"},
		{"key": "crit", "label": "Crit"},
		{"key": "gold", "label": "Gold"},
		{"key": "gems", "label": "Gems"},
		{"key": "potions", "label": "Potions"},
		{"key": "elixirs", "label": "Elixirs"},
	]:
		grid.add_child(_build_stat_cell(String(stat["key"]), String(stat["label"])))

	_buff_label = _label("", 38, Color(0.7, 1.0, 0.75))
	_buff_label.name = "BuffLabel"
	_buff_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_buff_label.visible = false
	body.add_child(_buff_label)

	var charms_title := _label("CHARMS", 44, COL_TITLE)
	charms_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(charms_title)
	_charms_box = VBoxContainer.new()
	_charms_box.name = "CharmsList"
	_charms_box.add_theme_constant_override("separation", 10)
	body.add_child(_charms_box)

	var close_btn := Button.new()
	close_btn.name = "CloseButton"
	close_btn.text = "Close"
	_style_button(close_btn, COL_CLOSE, 54)
	close_btn.pressed.connect(func() -> void: closed.emit())
	root.add_child(close_btn)

	_built = true
	refresh(state)
	return self


func _build_stat_cell(key: String, label_text: String) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_PANEL
	sb.set_corner_radius_all(14)
	sb.shadow_size = 6
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var caption := _label(label_text.to_upper(), 32, Color(1, 1, 1, 0.6))
	box.add_child(caption)
	var value := _label("", 46, Color.WHITE)
	value.name = "Stat_" + key
	box.add_child(value)
	panel.add_child(box)
	_stat_values[key] = value
	return panel


## Update portrait, XP, stats and charms from `state`.
func refresh(state: Dictionary) -> void:
	if not _built:
		build(state)
		return
	var hero: Dictionary = state.get("hero", state)
	var prog: Dictionary = state.get("progression", {})
	var level := maxi(int(hero.get("level", 1)), 1)
	var hero_name := String(hero.get("name", "Ash the Wanderer"))

	_portrait_label.text = hero_name.substr(0, 1)
	var tier := Tiers.tier_for_level(level)
	var tier_color: Color = TIER_COLORS[clampi(int(tier["sword_tier"]), 0, TIER_COLORS.size() - 1)]
	var psb := StyleBoxFlat.new()
	psb.bg_color = tier_color
	psb.set_corner_radius_all(int(PORTRAIT_SIZE * 0.5))
	psb.border_color = COL_GOLD
	psb.set_border_width_all(4)
	psb.shadow_size = 8
	psb.shadow_color = Color(0, 0, 0, 0.5)
	psb.shadow_offset = Vector2(0, 4)
	_portrait.add_theme_stylebox_override("panel", psb)

	_name_label.text = "%s\nLevel %d" % [hero_name, level]
	_tier_label.text = Tiers.describe(level)

	var xp := Prog.xp_progress_for(hero)
	_xp_bar.max_value = int(xp["xp_to_next"])
	_xp_bar.value = int(xp["xp"])
	_xp_label.text = "XP %d/%d  ·  %d XP to level %d" % [
		int(xp["xp"]), int(xp["xp_to_next"]), int(xp["xp_remaining"]), level + 1]

	var crit := float(state.get("effective_crit", -1.0))
	if crit < 0.0:
		var breakdown := Prog.crit_bonus_from_state(prog)
		crit = clampf(float(state.get("base_crit", Prog.BASE_CRIT_CHANCE)) + float(breakdown["total"]), 0.0, Prog.CRIT_CHANCE_MAX)

	(_stat_values["attack"] as Label).text = str(int(hero.get("attack", 0)))
	(_stat_values["defense"] as Label).text = str(int(hero.get("defense", 0)))
	(_stat_values["hp"] as Label).text = "%d/%d" % [int(hero.get("hp", 0)), int(hero.get("max_hp", 0))]
	(_stat_values["crit"] as Label).text = "%d%%" % int(round(crit * 100.0))
	(_stat_values["gold"] as Label).text = str(int(hero.get("gold", 0)))
	(_stat_values["gems"] as Label).text = str(int(hero.get("gems", 0)))
	(_stat_values["potions"] as Label).text = str(int(hero.get("potions", 0)))
	(_stat_values["elixirs"] as Label).text = str(int(hero.get("elixirs", 0)))

	var temp_battles := int(prog.get("temp_atk_battles", state.get("temp_atk_battles", 0)))
	var temp_bonus := int(prog.get("temp_atk_bonus", state.get("temp_atk_bonus", 0)))
	_buff_label.visible = temp_battles > 0 and temp_bonus > 0
	if _buff_label.visible:
		_buff_label.text = "Whetstone active: +%d ATK (%d battle%s left)" % [
			temp_bonus, temp_battles, "s" if temp_battles != 1 else ""]

	_refresh_charms(prog)


func _refresh_charms(prog: Dictionary) -> void:
	for child in _charms_box.get_children():
		_charms_box.remove_child(child)
		child.queue_free()
	var owned: Array = prog.get("charms_owned", [])
	for area_id in Prog.AREA_ORDER:
		var id := String(area_id)
		var def := Prog.charm_def_for_area(id)
		var has_it := owned.has(String(def["id"]))
		var row := _label("", 38, COL_GOLD if has_it else Color(1, 1, 1, 0.4))
		row.name = "Charm_" + String(def["id"])
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if has_it:
			row.text = "✓ %s — %s" % [String(def["name"]), String(def["desc"])]
		else:
			row.text = "· %s — defeat the %s boss" % [String(def["name"]), Prog.area_short_name(id)]
		_charms_box.add_child(row)
	var focus := clampi(int(prog.get("focus_charms", 0)), 0, Prog.FOCUS_CHARM_MAX)
	var focus_row := _label("", 38, COL_GOLD if focus > 0 else Color(1, 1, 1, 0.4))
	focus_row.name = "Charm_focus"
	focus_row.text = "✓ Charm of Focus x%d — +%d%% crit" % [focus, int(round(focus * Prog.FOCUS_CHARM_CRIT_BONUS * 100.0))] if focus > 0 \
		else "· Charm of Focus — buy in the shop (120g)"
	_charms_box.add_child(focus_row)


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## battle.gd _style_btn equivalent (14px corners, shadow, disabled dim).
func _style_button(b: Button, bg: Color, font_size: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(14)
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.shadow_size = 6
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_offset = Vector2(0, 3)
	b.add_theme_stylebox_override("normal", sb)
	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.15)
	b.add_theme_stylebox_override("hover", hover)
	var pressed := sb.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.12)
	b.add_theme_stylebox_override("pressed", pressed)
	var focus := sb.duplicate() as StyleBoxFlat
	focus.border_color = Color(1.0, 0.85, 0.3)
	focus.set_border_width_all(4)
	b.add_theme_stylebox_override("focus", focus)
	var dis := sb.duplicate() as StyleBoxFlat
	dis.bg_color = bg.darkened(0.4)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.55))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 6)
	b.add_theme_font_size_override("font_size", font_size)
	b.custom_minimum_size = Vector2(0, 216)
