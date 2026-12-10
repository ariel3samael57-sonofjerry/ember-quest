extends Control
class_name MapScreen

## Ember Quest v4 — WORLD MAP + LEVEL-UP ALLOCATION UI (code-built).
## Worker B (v4) + B2 deepening: illustrated node path with medallions,
## boss badges, animated hero token, area preview cards, 4-option
## level-up panel with stat previews. Pure view: owns no game state;
## the coordinator feeds it state dictionaries and reacts to signals.
##
## ---------------------------------------------------------------------------
## COORDINATOR API
## ---------------------------------------------------------------------------
##   var map := MapScreen.new()
##   parent.add_child(map.build(state))     # build() returns self (full-rect)
##   # or: var map := MapScreen.create(state); parent.add_child(map)
##   map.area_chosen.connect(_on_area_chosen)        # func(area_id: String)
##       Emitted when the player taps Enter on an area preview card.
##   map.preview_requested.connect(...)              # func(area_id: String)
##       Emitted when a node is tapped (preview opens immediately after).
##   map.allocate_requested.connect(_on_allocate)    # func(stat: String)
##       stat in {"attack","defense","max_hp","crit"} -> prog.allocate(stat)
##   map.closed.connect(_on_map_closed)              # Close button
##   map.levelup_closed.connect(_on_levelup_done)    # allocation "Later"
##   map.refresh(new_state)                 # after unlocks / travel / spends;
##                                          # the hero token tweens to the
##                                          # new current area automatically
##   map.move_token_to(area_id)             # token-only animated move
##   map.show_preview(area_id) / map.hide_preview() / map.is_preview_open()
##
## State dictionary (all keys optional; missing = fresh-game defaults):
##   {
##     "current_area": "glade",
##     "unlocked_areas": ["glade", "caves"],        # or progression.* below
##     "bosses_cleared": {"glade": true},
##     "unspent_points": 2,
##     "hero": {...},                               # level-up panel + token
##     "progression": {...},                        # Progression.state_dict()
##     "recommended_levels": {"caves": 3},          # B2 preview (optional)
##     "area_enemies": {"caves": ["Ember Imp"]},    # B2 preview (optional)
##     "area_bosses": {"caves": "Cave Guardian"},   # B2 preview (optional)
##   }
## Preview defaults come from Progression statics (RECOMMENDED_LEVELS,
## default_area_enemies(), default_boss_name()), so old state dicts work.
## A Progression.deserialize()/load_file() result works as-is.
##
## Interaction (B2): tapping ANY node (locked included) opens its preview
## card — name, subtitle, foes, boss, recommended level, first-clear
## reward hint, [Enter] + [Close]. Locked previews show the unlock
## requirement instead of Enter. Enter emits area_chosen.
##
## Level-up allocation panel:
##   var panel := map.build_levelup_panel(points, hero, prog_state)
##   map.refresh_levelup(points, hero, prog_state)   # prog_state optional
##   4 options (Attack +2 / Defense +1 / Max HP +10 heal 10 / Crit +2%)
##   each showing a current -> new stat preview. Crit disables at the
##   +20% allocation cap. Buttons emit allocate_requested(stat);
##   "Later" emits levelup_closed (points stay unspent; they persist).
##
## Layout: 1080x2400 design space (project.godot). Vertical illustrated
## path Glade -> Caves -> Frost -> Peak -> Citadel: colored medallion
## (initial letter, battle.gd medallion style) + boss badge per node,
## drawn path connectors, hero token medallion docked at the current
## area. Style matches battle.gd: dark panels, orange/blue palette,
## 14px corners, soft shadows.

signal area_chosen(area_id: String)
signal preview_requested(area_id: String)
signal allocate_requested(stat: String)
signal closed
signal levelup_closed

const Prog := preload("progression.gd")

# Palette (battle.gd): dark green-black panels, ember orange, gold, blue.
const COL_PANEL := Color(0.05, 0.08, 0.07, 0.97)
const COL_TITLE := Color(1.0, 0.62, 0.1)
const COL_GOLD := Color(1.0, 0.85, 0.3)
const COL_NODE := Color(0.1, 0.26, 0.36) # unlocked: deep blue
const COL_NODE_CURRENT := Color(0.85, 0.45, 0.08) # current: ember orange
const COL_NODE_LOCKED := Color(0.16, 0.16, 0.19) # locked: grey
const COL_ALLOC := Color(0.12, 0.32, 0.2)
const COL_CLOSE := Color(0.35, 0.2, 0.14)
const COL_ENTER := Color(0.85, 0.45, 0.08)
const NODE_HEIGHT := 216.0 # touch target height (v6 UX)
const MEDALLION_SIZE := 112.0
const TOKEN_SIZE := 96.0

# Distinct medallion color per area (battle.gd medallion: rounded panel +
# centered initial letter).
const AREA_COLORS := {
	"glade": Color(0.18, 0.45, 0.22),
	"caves": Color(0.38, 0.24, 0.5),
	"frost": Color(0.2, 0.55, 0.7),
	"peak": Color(0.8, 0.32, 0.1),
	"citadel": Color(0.3, 0.14, 0.42),
	"harbor": Color(0.1, 0.5, 0.55),
	"library": Color(0.55, 0.38, 0.16),
	"summit": Color(0.22, 0.3, 0.65),
}


## Drawn path segment between two nodes (robust headless: pure _draw).
class PathConnector extends Control:
	var top_color := Color(1, 1, 1, 0.4)
	var bottom_color := Color(1, 1, 1, 0.4)

	func _init() -> void:
		custom_minimum_size = Vector2(0, 58)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var cx := size.x * 0.5
		# Two half-segments blending the neighbouring area colors.
		draw_line(Vector2(cx, 2), Vector2(cx, size.y * 0.5), top_color, 7.0, true)
		draw_line(Vector2(cx, size.y * 0.5), Vector2(cx, size.y - 2), bottom_color, 7.0, true)
		draw_circle(Vector2(cx, size.y * 0.5), 7.0, Color(1, 1, 1, 0.55))
		# Chevron pointing down the path.
		var cy := size.y - 14.0
		draw_line(Vector2(cx - 12, cy - 8), Vector2(cx, cy + 4), bottom_color, 5.0, true)
		draw_line(Vector2(cx + 12, cy - 8), Vector2(cx, cy + 4), bottom_color, 5.0, true)


var _node_buttons: Dictionary = {} # area_id -> Button
var _medallions: Dictionary = {} # area_id -> Panel
var _badge_labels: Dictionary = {} # area_id -> Label
var _token_anchors: Dictionary = {} # area_id -> Control
var _hero_token: Panel
var _token_label: Label
var _token_area := ""
var _token_tween: Tween
var _points_label: Label
var _preview_overlay: Control
var _preview_box: VBoxContainer
var _preview_area := ""
var _last_state: Dictionary = {} # normalized state for preview/token
var _levelup_panel: PanelContainer
var _levelup_points_label: Label
var _levelup_stat_labels: Dictionary = {} # stat -> Label
var _levelup_buttons: Dictionary = {} # stat -> Button
var _levelup_prog_state: Dictionary = {}
var _built := false


static func create(state: Dictionary) -> Control:
	# load() instead of the class name so this compiles before the
	# project's global script class cache exists (test_logic.gd style).
	var screen = load("res://map_screen.gd").new()
	screen.build(state)
	return screen


## Build the full-rect map into self and return self for add_child().
## Safe to call again: rebuilds from scratch.
func build(state: Dictionary) -> Control:
	for child in get_children():
		child.queue_free()
	_node_buttons.clear()
	_medallions.clear()
	_badge_labels.clear()
	_token_anchors.clear()
	_token_area = ""
	_preview_area = ""
	if _token_tween != null:
		_token_tween.kill()
		_token_tween = null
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
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	var title := _label("WORLD MAP", 58, COL_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)

	_points_label = _label("", 38, COL_GOLD)
	_points_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_points_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var path_box := VBoxContainer.new()
	path_box.name = "PathBox"
	path_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path_box.add_theme_constant_override("separation", 10)
	scroll.add_child(path_box)

	var ch1 := _label("CHAPTER 1 — THE EMBER HEART", 36, COL_GOLD)
	ch1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	path_box.add_child(ch1)
	for i in Prog.AREA_ORDER.size():
		var area_id := String(Prog.AREA_ORDER[i])
		if area_id == "harbor":
			var ch2 := _label("CHAPTER 2 — THE SHATTERED CROWN", 36, COL_GOLD)
			ch2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			path_box.add_child(ch2)
		if i > 0:
			var connector := PathConnector.new()
			connector.name = "Path_" + area_id
			connector.top_color = _area_color(String(Prog.AREA_ORDER[i - 1]))
			connector.bottom_color = _area_color(area_id)
			path_box.add_child(connector)
		path_box.add_child(_build_node_row(area_id))

	var close_btn := Button.new()
	close_btn.name = "CloseButton"
	close_btn.text = "Close"
	_style_button(close_btn, COL_CLOSE, 52)
	close_btn.pressed.connect(func() -> void: closed.emit())
	root.add_child(close_btn)

	_hero_token = _build_hero_token()
	_build_preview_overlay()

	_built = true
	refresh(state)
	return self


func _build_node_row(area_id: String) -> Control:
	var aid := area_id
	var row := HBoxContainer.new()
	row.name = "NodeRow_" + aid
	row.add_theme_constant_override("separation", 18)

	var medallion := _make_medallion(Prog.area_name(aid).substr(0, 1), _area_color(aid), MEDALLION_SIZE)
	medallion.name = "Medallion_" + aid
	row.add_child(medallion)
	_medallions[aid] = medallion

	var badge := _label("", 32, COL_GOLD)
	badge.name = "BossBadge_" + aid
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	badge.offset_top = -46
	badge.offset_bottom = -4
	medallion.add_child(badge)
	_badge_labels[aid] = badge

	var anchor := Control.new()
	anchor.name = "TokenAnchor_" + aid
	anchor.custom_minimum_size = Vector2(TOKEN_SIZE + 12, TOKEN_SIZE + 12)
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(anchor)
	_token_anchors[aid] = anchor

	var btn := Button.new()
	btn.name = "Node_" + aid
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(func() -> void: _on_node_pressed(aid))
	row.add_child(btn)
	_node_buttons[aid] = btn
	return row


## Rounded medallion with a centered initial (battle.gd:2085 style).
func _make_medallion(letter: String, color: Color, size_px: float) -> Panel:
	var panel := Panel.new()
	panel.custom_minimum_size = Vector2(size_px, size_px)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(size_px * 0.5))
	sb.border_color = Color(1, 1, 1, 0.35)
	sb.set_border_width_all(3)
	sb.shadow_size = 6
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_offset = Vector2(0, 3)
	panel.add_theme_stylebox_override("panel", sb)
	var label := _label(letter, int(size_px * 0.52), Color.WHITE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(label)
	return panel


func _build_hero_token() -> Panel:
	var token := Panel.new()
	token.name = "HeroToken"
	token.custom_minimum_size = Vector2(TOKEN_SIZE, TOKEN_SIZE)
	token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.1, 0.06)
	sb.set_corner_radius_all(int(TOKEN_SIZE * 0.5))
	sb.border_color = COL_GOLD
	sb.set_border_width_all(4)
	sb.shadow_size = 6
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_offset = Vector2(0, 3)
	token.add_theme_stylebox_override("panel", sb)
	_token_label = _label("A", 48, COL_GOLD)
	_token_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_token_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_token_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	token.add_child(_token_label)
	return token


## Update node states (locked / current / boss-cleared), medallions,
## badges and the hero token from `state`. The token tweens along the
## path when the current area changed since the last refresh.
func refresh(state: Dictionary) -> void:
	if not _built:
		build(state)
		return
	var norm := _normalize_state(state)
	_last_state = norm
	var current := String(norm["current_area"])
	var unlocks: Array = norm["unlocked_areas"]
	var cleared: Dictionary = norm["bosses_cleared"]
	var points := int(norm["unspent_points"])

	_points_label.text = "★ %d stat point%s to spend — level up panel below the map" % [points, "s" if points != 1 else ""] if points > 0 else "Defeat each area's boss to open the next land."

	for area_id in Prog.AREA_ORDER:
		var id := String(area_id)
		var btn: Button = _node_buttons.get(id)
		if btn == null:
			continue
		var area := Prog.area_by_id(id)
		var unlocked := unlocks.has(id)
		var is_current := id == current
		var boss_done := bool(cleared.get(id, false))
		var status := ""
		var bg := COL_NODE
		if not unlocked:
			bg = COL_NODE_LOCKED
			status = "LOCKED — %s" % Prog.hint_for_locked(id)
		elif is_current:
			bg = COL_NODE_CURRENT
			status = "▶ YOU ARE HERE" + ("  ★ BOSS CLEARED" if boss_done else "")
		elif boss_done:
			status = "★ BOSS CLEARED — tap to travel"
		else:
			status = "Tap for area details"
		btn.text = "%s\n%s\n%s" % [String(area["name"]), String(area["subtitle"]), status]
		btn.disabled = false # locked nodes stay tappable: preview explains the lock
		_style_button(btn, bg, 46)
		btn.custom_minimum_size = Vector2(0, NODE_HEIGHT)
		if is_current:
			_add_border(btn, COL_GOLD, 5)

		var medallion: Panel = _medallions.get(id)
		if medallion != null:
			var msb := medallion.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
			var base_color := _area_color(id)
			msb.bg_color = base_color if unlocked else base_color.darkened(0.55)
			msb.border_color = COL_GOLD if is_current else Color(1, 1, 1, 0.35)
			msb.set_border_width_all(5 if is_current else 3)
			medallion.add_theme_stylebox_override("panel", msb)
		var badge: Label = _badge_labels.get(id)
		if badge != null:
			if boss_done:
				badge.text = "✓"
				badge.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55))
			else:
				badge.text = "BOSS"
				badge.add_theme_color_override("font_color", COL_GOLD if unlocked else Color(1, 1, 1, 0.4))

	var hero: Dictionary = norm["hero"]
	if not hero.is_empty():
		_token_label.text = String(hero.get("name", "A")).substr(0, 1)
	_place_token(current, _token_area != "" and _token_area != current)

	if _preview_area != "":
		show_preview(_preview_area)
	if _levelup_panel != null and is_instance_valid(_levelup_panel):
		refresh_levelup(points, hero, norm["progression"])


# ---------------------------------------------------------------------------
# Hero token
# ---------------------------------------------------------------------------

func hero_token_area() -> String:
	return _token_area


## Move the hero token to `area_id`'s node, sliding along the path when
## animated. refresh() calls this automatically on area change; the
## coordinator may also call it directly after travel.
func move_token_to(area_id: String, animate: bool = true) -> void:
	_place_token(Prog.normalize_area_id(area_id), animate)


func _place_token(area_id: String, animate: bool) -> void:
	if _hero_token == null or not _token_anchors.has(area_id):
		return
	var previous := _token_area
	_token_area = area_id
	var anchor: Control = _token_anchors[area_id]
	if animate and previous != "" and previous != area_id and is_inside_tree() \
			and _hero_token.is_inside_tree() and anchor.size != Vector2.ZERO:
		var from_global := _hero_token.global_position
		_hero_token.reparent(self)
		_hero_token.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_hero_token.global_position = from_global
		var target := anchor.global_position + (anchor.size - _hero_token.size) * 0.5
		if _token_tween != null:
			_token_tween.kill()
		_token_tween = create_tween()
		_token_tween.tween_property(_hero_token, "global_position", target, 0.45)
		_token_tween.tween_callback(func() -> void: _dock_token(area_id))
	else:
		_dock_token(area_id)


func _dock_token(area_id: String) -> void:
	var anchor: Control = _token_anchors.get(area_id)
	if anchor == null or _hero_token == null:
		return
	var parent := _hero_token.get_parent()
	if parent == null:
		anchor.add_child(_hero_token) # first dock: reparent() needs a parent
	elif parent != anchor:
		_hero_token.reparent(anchor)
	_hero_token.set_anchors_preset(Control.PRESET_CENTER)
	_hero_token.offset_left = -TOKEN_SIZE * 0.5
	_hero_token.offset_top = -TOKEN_SIZE * 0.5
	_hero_token.offset_right = TOKEN_SIZE * 0.5
	_hero_token.offset_bottom = TOKEN_SIZE * 0.5


# ---------------------------------------------------------------------------
# Area preview card
# ---------------------------------------------------------------------------

func _build_preview_overlay() -> void:
	_preview_overlay = Control.new()
	_preview_overlay.name = "PreviewOverlay"
	_preview_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preview_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_preview_overlay.visible = false
	add_child(_preview_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preview_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preview_overlay.add_child(center)

	var card := PanelContainer.new()
	card.name = "PreviewCard"
	card.custom_minimum_size = Vector2(920, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_PANEL
	sb.set_corner_radius_all(18)
	sb.border_color = COL_GOLD
	sb.set_border_width_all(3)
	sb.shadow_size = 10
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_offset = Vector2(0, 5)
	sb.content_margin_left = 44
	sb.content_margin_right = 44
	sb.content_margin_top = 38
	sb.content_margin_bottom = 38
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	_preview_box = VBoxContainer.new()
	_preview_box.add_theme_constant_override("separation", 14)
	card.add_child(_preview_box)


func _on_node_pressed(area_id: String) -> void:
	preview_requested.emit(area_id)
	show_preview(area_id)


func is_preview_open() -> bool:
	return _preview_overlay != null and _preview_overlay.visible


func preview_area() -> String:
	return _preview_area


func hide_preview() -> void:
	_preview_area = ""
	if _preview_overlay != null:
		_preview_overlay.visible = false


## Open the preview card for `area_id` using the last refreshed state
## (or fresh-game defaults when called before any refresh).
func show_preview(area_id: String) -> void:
	if _preview_overlay == null:
		return
	var id := Prog.normalize_area_id(area_id)
	if Prog.area_index(id) < 0:
		return
	_preview_area = id
	var norm := _last_state if not _last_state.is_empty() else _normalize_state({})
	var area := Prog.area_by_id(id)
	var unlocked: bool = (norm["unlocked_areas"] as Array).has(id)
	var boss_done := bool((norm["bosses_cleared"] as Dictionary).get(id, false))
	var first_done := bool((norm["first_clears"] as Dictionary).get(id, false))
	var hero: Dictionary = norm["hero"]

	for child in _preview_box.get_children():
		_preview_box.remove_child(child)
		child.queue_free()

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	var medallion := _make_medallion(String(area["name"]).substr(0, 1), _area_color(id), MEDALLION_SIZE)
	medallion.name = "PreviewMedallion"
	header.add_child(medallion)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := _label(String(area["name"]), 52, COL_TITLE)
	title.name = "PreviewTitle"
	titles.add_child(title)
	var subtitle := _label(String(area["subtitle"]), 36, Color(1, 1, 1, 0.75))
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(subtitle)
	header.add_child(titles)
	_preview_box.add_child(header)

	var rec_level := int((norm["recommended_levels"] as Dictionary).get(id, Prog.recommended_level(id)))
	var level_text := "Recommended level: %d" % rec_level
	if not hero.is_empty():
		level_text += "   ·   Your level: %d" % int(hero.get("level", 1))
	var level_label := _label(level_text, 40, COL_GOLD)
	level_label.name = "PreviewLevel"
	_preview_box.add_child(level_label)

	var enemies: Array = (norm["area_enemies"] as Dictionary).get(id, Prog.default_area_enemies(id))
	var enemy_names: Array = []
	for enemy_name in enemies:
		enemy_names.append(String(enemy_name))
	var enemies_label := _label("Foes: %s" % ", ".join(enemy_names), 38, Color.WHITE)
	enemies_label.name = "PreviewEnemies"
	enemies_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_box.add_child(enemies_label)

	var boss_name := String((norm["area_bosses"] as Dictionary).get(id, Prog.default_boss_name(id)))
	var boss_label := _label("Boss: %s%s" % [boss_name, "  ✓ defeated" if boss_done else ""], 40, Color(1.0, 0.6, 0.45))
	boss_label.name = "PreviewBoss"
	boss_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_box.add_child(boss_label)

	var rewards_label := _label("", 38, Color(0.7, 1.0, 0.75))
	rewards_label.name = "PreviewRewards"
	rewards_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if first_done:
		rewards_label.text = "Boss cleared — grind freely for gold, XP and drops."
	else:
		var reward := Prog.first_clear_reward(id)
		rewards_label.text = "First clear reward: +%d gems & %s (%s)." % [
			int(reward["gems"]), String(reward["charm_name"]), String(reward["charm_desc"])]
	_preview_box.add_child(rewards_label)

	var lock_label := _label("", 40, Color(1.0, 0.55, 0.45))
	lock_label.name = "PreviewLock"
	lock_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lock_label.visible = not unlocked
	if not unlocked:
		lock_label.text = "Locked — %s to unlock this area." % Prog.hint_for_locked(id)
	_preview_box.add_child(lock_label)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	var enter_btn := Button.new()
	enter_btn.name = "PreviewEnter"
	enter_btn.text = "Enter"
	enter_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enter_btn.visible = unlocked
	_style_button(enter_btn, COL_ENTER, 52)
	enter_btn.pressed.connect(func() -> void:
		hide_preview()
		area_chosen.emit(id))
	buttons.add_child(enter_btn)
	var close_btn := Button.new()
	close_btn.name = "PreviewClose"
	close_btn.text = "Close"
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(close_btn, COL_CLOSE, 52)
	close_btn.pressed.connect(func() -> void: hide_preview())
	buttons.add_child(close_btn)
	_preview_box.add_child(buttons)

	_preview_overlay.visible = true


# ---------------------------------------------------------------------------
# Level-up allocation panel
# ---------------------------------------------------------------------------

## Build (or rebuild) the allocation panel. Add the returned Control to
## any parent (e.g. centered over the map or battle). Emits
## allocate_requested(stat) / levelup_closed. Buttons disable at 0
## points; Crit also disables at the +20% allocation cap.
## prog_state (optional) is a Progression.state_dict() used for the
## crit preview; without it crit previews from crit_points = 0.
func build_levelup_panel(points: int, hero: Dictionary = {}, prog_state: Dictionary = {}) -> Control:
	if _levelup_panel != null and is_instance_valid(_levelup_panel):
		_levelup_panel.queue_free()
	_levelup_stat_labels.clear()
	_levelup_buttons.clear()
	if not prog_state.is_empty():
		_levelup_prog_state = prog_state.duplicate(true)

	_levelup_panel = PanelContainer.new()
	_levelup_panel.name = "LevelUpPanel"
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_PANEL
	sb.set_corner_radius_all(18)
	sb.border_color = COL_GOLD
	sb.set_border_width_all(3)
	sb.shadow_size = 8
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = 32
	sb.content_margin_right = 32
	sb.content_margin_top = 28
	sb.content_margin_bottom = 28
	_levelup_panel.add_theme_stylebox_override("panel", sb)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_levelup_panel.add_child(box)

	var title := _label("LEVEL UP!", 56, COL_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_levelup_points_label = _label("", 42, COL_GOLD)
	_levelup_points_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_levelup_points_label)

	var rows := [
		{"stat": "attack", "text": "Attack +%d" % Prog.ALLOC_ATTACK_BONUS},
		{"stat": "defense", "text": "Defense +%d" % Prog.ALLOC_DEFENSE_BONUS},
		{"stat": "max_hp", "text": "Max HP +%d (heal %d)" % [Prog.ALLOC_MAX_HP_BONUS, Prog.ALLOC_MAX_HP_HEAL]},
		{"stat": "crit", "text": "Crit +%d%%" % int(Prog.ALLOC_CRIT_BONUS * 100.0)},
	]
	for row in rows:
		var stat := String(row["stat"])
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 16)
		var btn := Button.new()
		btn.name = "Alloc_" + stat
		btn.text = String(row["text"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_button(btn, COL_ALLOC, 50)
		btn.pressed.connect(func() -> void: allocate_requested.emit(stat))
		hbox.add_child(btn)
		var cur := _label("", 40, Color.WHITE)
		cur.name = "AllocPreview_" + stat
		cur.custom_minimum_size = Vector2(340, 0)
		cur.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hbox.add_child(cur)
		box.add_child(hbox)
		_levelup_buttons[stat] = btn
		_levelup_stat_labels[stat] = cur

	var later := Button.new()
	later.name = "LevelUpLater"
	later.text = "Later"
	_style_button(later, COL_CLOSE, 48)
	later.custom_minimum_size = Vector2(0, 160)
	later.pressed.connect(func() -> void: levelup_closed.emit())
	box.add_child(later)

	refresh_levelup(points, hero, prog_state)
	return _levelup_panel


func refresh_levelup(points: int, hero: Dictionary = {}, prog_state: Dictionary = {}) -> void:
	if _levelup_panel == null or not is_instance_valid(_levelup_panel):
		return
	if not prog_state.is_empty():
		_levelup_prog_state = prog_state.duplicate(true)
	_levelup_points_label.text = "%d stat point%s to spend" % [points, "s" if points != 1 else ""] if points > 0 else "No stat points to spend"
	var crit_points := clampi(int(_levelup_prog_state.get("crit_points", 0)), 0, Prog.ALLOC_CRIT_MAX_POINTS)
	for stat in _levelup_buttons:
		var btn := _levelup_buttons[stat] as Button
		btn.disabled = points <= 0 or (stat == "crit" and crit_points >= Prog.ALLOC_CRIT_MAX_POINTS)
	if hero.is_empty():
		return
	var atk := int(hero.get("attack", 0))
	var def := int(hero.get("defense", 0))
	var max_hp := int(hero.get("max_hp", 0))
	(_levelup_stat_labels["attack"] as Label).text = "ATK %d → %d" % [atk, atk + Prog.ALLOC_ATTACK_BONUS]
	(_levelup_stat_labels["defense"] as Label).text = "DEF %d → %d" % [def, def + Prog.ALLOC_DEFENSE_BONUS]
	(_levelup_stat_labels["max_hp"] as Label).text = "HP %d → %d" % [max_hp, max_hp + Prog.ALLOC_MAX_HP_BONUS]
	var breakdown := Prog.crit_bonus_from_state(_levelup_prog_state)
	var base_crit := float(_levelup_prog_state.get("base_crit", Prog.BASE_CRIT_CHANCE))
	var now_pct := int(round(clampf(base_crit + float(breakdown["total"]), 0.0, Prog.CRIT_CHANCE_MAX) * 100.0))
	if crit_points >= Prog.ALLOC_CRIT_MAX_POINTS:
		(_levelup_stat_labels["crit"] as Label).text = "Crit %d%% (MAX)" % now_pct
	else:
		var next_pct := int(round(clampf(base_crit + float(breakdown["total"]) + Prog.ALLOC_CRIT_BONUS, 0.0, Prog.CRIT_CHANCE_MAX) * 100.0))
		(_levelup_stat_labels["crit"] as Label).text = "Crit %d%% → %d%%" % [now_pct, next_pct]


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _area_color(area_id: String) -> Color:
	return AREA_COLORS.get(Prog.normalize_area_id(area_id), COL_NODE)


## Accept the state shapes documented at the top; return one clean shape.
func _normalize_state(state: Dictionary) -> Dictionary:
	var prog: Dictionary = state.get("progression", {})
	var hero: Dictionary = state.get("hero", {})
	var unlocks_raw: Variant = state.get("unlocked_areas", prog.get("unlocked_areas", ["glade"]))
	var cleared_raw: Variant = state.get("bosses_cleared", prog.get("bosses_cleared", {}))
	var first_raw: Variant = state.get("first_clears", prog.get("first_clears", {}))
	var points := int(state.get("unspent_points", prog.get("unspent_points", hero.get("unspent_points", 0))))
	var unlocks: Array = []
	if unlocks_raw is Array:
		for id in unlocks_raw:
			var nid := Prog.normalize_area_id(String(id))
			if Prog.area_index(nid) >= 0 and not unlocks.has(nid):
				unlocks.append(nid)
	if not unlocks.has("glade"):
		unlocks.append("glade")
	var cleared := {}
	if cleared_raw is Dictionary:
		for key in cleared_raw:
			cleared[Prog.normalize_area_id(String(key))] = bool(cleared_raw[key])
	var first_clears := {}
	if first_raw is Dictionary:
		for key in first_raw:
			first_clears[Prog.normalize_area_id(String(key))] = bool(first_raw[key])
	var current := Prog.normalize_area_id(String(state.get("current_area", "glade")))
	if Prog.area_index(current) < 0:
		current = "glade"

	# B2 preview data: Progression defaults, coordinator overrides win.
	var recommended := {}
	var enemies := {}
	var bosses := {}
	for area_id in Prog.AREA_ORDER:
		var id := String(area_id)
		recommended[id] = Prog.recommended_level(id)
		enemies[id] = Prog.default_area_enemies(id)
		bosses[id] = Prog.default_boss_name(id)
	var rec_raw: Variant = state.get("recommended_levels", {})
	if rec_raw is Dictionary:
		for key in rec_raw:
			recommended[Prog.normalize_area_id(String(key))] = int(rec_raw[key])
	var enemies_raw: Variant = state.get("area_enemies", {})
	if enemies_raw is Dictionary:
		for key in enemies_raw:
			enemies[Prog.normalize_area_id(String(key))] = enemies_raw[key]
	var bosses_raw: Variant = state.get("area_bosses", {})
	if bosses_raw is Dictionary:
		for key in bosses_raw:
			bosses[Prog.normalize_area_id(String(key))] = String(bosses_raw[key])

	return {"current_area": current, "unlocked_areas": unlocks, "bosses_cleared": cleared,
		"first_clears": first_clears, "unspent_points": maxi(points, 0), "hero": hero,
		"progression": prog, "recommended_levels": recommended,
		"area_enemies": enemies, "area_bosses": bosses}


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## battle.gd _style_btn equivalent (14px corners, NODE_HEIGHT tall, shadow).
func _style_button(b: Button, bg: Color, font_size: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(14)
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.shadow_size = 6
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_offset = Vector2(0, 3)
	b.custom_minimum_size = Vector2(0, NODE_HEIGHT)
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
	dis.bg_color = bg.darkened(0.35)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.6))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 6)
	b.add_theme_font_size_override("font_size", font_size)


func _add_border(b: Button, color: Color, width: int) -> void:
	var sb := b.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	sb.border_color = color
	sb.set_border_width_all(width)
	b.add_theme_stylebox_override("normal", sb)
