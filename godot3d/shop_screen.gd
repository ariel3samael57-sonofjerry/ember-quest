extends Control
class_name ShopScreen

## Ember Quest v4 — SHOP UI (code-built). Worker B (v4) + B2 merchant
## deepening: item medallions, whetstone + Charm of Focus rows with
## limited stock, two-tap purchase confirm, inventory strip builder.
## Pure view: owns no game state; the coordinator feeds it state
## dictionaries, reacts to its signals with Progression shop calls,
## then refreshes it with the new state.
##
## ---------------------------------------------------------------------------
## COORDINATOR API
## ---------------------------------------------------------------------------
##   var shop := ShopScreen.new()
##   parent.add_child(shop.build(state))    # build() returns self (full-rect)
##   # or: var shop := ShopScreen.create(state); parent.add_child(shop)
##   shop.buy_requested.connect(_on_buy)     # func(item: String)
##       item in {"potion","elixir","whetstone","focus_charm"}
##       -> var result := prog.buy(item)
##   shop.sell_requested.connect(_on_sell)   # func(item: String)
##       item in {"gem", "shard"}      ->  prog.sell(item)
##   shop.purchase_completed.connect(...)    # func(item: String)
##   shop.closed.connect(_on_shop_closed)
##   shop.refresh(new_state)                 # after every transaction
##   shop.show_message(result["message"])    # optional result line
##
## Purchase flow (B2): Buy buttons use a two-tap confirm — first tap
## arms the button ("Confirm 40g?") for CONFIRM_SECONDS, second tap
## fires buy_requested. Sell buttons fire immediately. After handling
## buy_requested/sell_requested, the coordinator calls:
##   shop.notify_purchase_result(item, result)
## which shows result["message"], emits purchase_completed(item) when
## result["ok"], and refreshes if given a state. COIN SOUND: the
## coordinator plays its "coin" sfx when result["ok"] (the shop has no
## audio); purchase_completed is the hook for that.
##
## State dictionary (all keys optional):
##   {"hero": {...}, "progression": {...}}  # Progression.state_dict()
##   — or flat keys: gold/gems/shards/potions/elixirs + whetstone_stock,
##     focus_stock, focus_charms, temp_atk_bonus, temp_atk_battles
##     (Progression.shop_state() shape). A deserialize()/load_file()
##     result works as-is.
##
## Rows: Potion 15g · Elixir 60g · Whetstone 40g (+3 ATK next battle,
## stock 3) · Charm of Focus 120g (+3% crit permanent, max 3, stock 1)
## · Gem -> 25g · Shard -> 40g. Stock restocks on boss clears
## (Progression.on_boss_victory). Prices/stock come from Progression
## consts (single source of truth).
##
## Inventory strip (battle UI):
##   var strip := ShopScreen.build_inventory_strip(hero)
##   strip.use_potion_requested.connect(...)   # same as battle Potion
##   strip.use_elixir_requested.connect(...)   # -> prog.use_elixir()
##   strip.refresh_counts(hero)                # after any use/purchase
##
## Layout: 1080x2400 design space; 216-unit touch buttons and the dark
## panel / orange-blue palette of battle.gd and map_screen.gd.

signal buy_requested(item: String)
signal sell_requested(item: String)
signal purchase_completed(item: String)
signal closed

const Prog := preload("progression.gd")
const GL := preload("game_logic.gd")

const COL_PANEL := Color(0.05, 0.08, 0.07, 0.97)
const COL_TITLE := Color(1.0, 0.62, 0.1)
const COL_GOLD := Color(1.0, 0.85, 0.3)
const COL_BUY := Color(0.1, 0.26, 0.36)
const COL_BUY_CONFIRM := Color(0.85, 0.45, 0.08)
const COL_SELL := Color(0.12, 0.32, 0.2)
const COL_CLOSE := Color(0.35, 0.2, 0.14)
const ROW_HEIGHT := 216.0
const MEDALLION_SIZE := 120.0
const CONFIRM_SECONDS := 3.0

const ITEM_COLORS := {
	"potion": Color(0.75, 0.2, 0.25),
	"elixir": Color(0.5, 0.25, 0.75),
	"whetstone": Color(0.45, 0.5, 0.55),
	"focus_charm": Color(0.85, 0.65, 0.15),
	"gem": Color(0.2, 0.65, 0.75),
	"shard": Color(0.4, 0.3, 0.55),
}


## Battle inventory strip: potion + elixir medallion buttons with counts.
## Tap = same as the battle Potion button / elixir use. Disabled at 0.
class InventoryStrip extends HBoxContainer:
	signal use_potion_requested
	signal use_elixir_requested

	var _potion_btn: Button
	var _elixir_btn: Button
	var _potion_count: Label
	var _elixir_count: Label

	func _init() -> void:
		name = "InventoryStrip"
		add_theme_constant_override("separation", 20)
		_potion_btn = _make_button("StripPotion", "Potion", ITEM_COLORS["potion"])
		_potion_btn.pressed.connect(func() -> void: use_potion_requested.emit())
		add_child(_potion_btn)
		_elixir_btn = _make_button("StripElixir", "Elixir", ITEM_COLORS["elixir"])
		_elixir_btn.pressed.connect(func() -> void: use_elixir_requested.emit())
		add_child(_elixir_btn)
		_potion_count = _potion_btn.get_node("Count") as Label
		_elixir_count = _elixir_btn.get_node("Count") as Label

	func _make_button(btn_name: String, item_name: String, color: Color) -> Button:
		var btn := Button.new()
		btn.name = btn_name
		btn.custom_minimum_size = Vector2(320, 168)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := StyleBoxFlat.new()
		sb.bg_color = COL_PANEL
		sb.set_corner_radius_all(14)
		sb.border_color = color
		sb.set_border_width_all(3)
		sb.shadow_size = 6
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_offset = Vector2(0, 3)
		btn.add_theme_stylebox_override("normal", sb)
		var hover := sb.duplicate() as StyleBoxFlat
		hover.bg_color = COL_PANEL.lightened(0.15)
		btn.add_theme_stylebox_override("hover", hover)
		var pressed := sb.duplicate() as StyleBoxFlat
		pressed.bg_color = COL_PANEL.darkened(0.12)
		btn.add_theme_stylebox_override("pressed", pressed)
		var focus := sb.duplicate() as StyleBoxFlat
		focus.border_color = Color(1.0, 0.85, 0.3)
		focus.set_border_width_all(4)
		btn.add_theme_stylebox_override("focus", focus)
		var dis := sb.duplicate() as StyleBoxFlat
		dis.bg_color = COL_PANEL.darkened(0.4)
		btn.add_theme_stylebox_override("disabled", dis)
		var initial := Label.new()
		initial.text = item_name.substr(0, 1)
		initial.add_theme_font_size_override("font_size", 64)
		initial.add_theme_color_override("font_color", color.lightened(0.25))
		initial.position = Vector2(24, 18)
		btn.add_child(initial)
		var name_label := Label.new()
		name_label.text = item_name
		name_label.add_theme_font_size_override("font_size", 48)
		name_label.add_theme_color_override("font_color", Color.WHITE)
		name_label.position = Vector2(104, 22)
		btn.add_child(name_label)
		var count := Label.new()
		count.name = "Count"
		count.add_theme_font_size_override("font_size", 44)
		count.add_theme_color_override("font_color", COL_GOLD)
		count.position = Vector2(104, 86)
		btn.add_child(count)
		return btn

	func refresh_counts(hero: Dictionary) -> void:
		var potions := int(hero.get("potions", 0))
		var elixirs := int(hero.get("elixirs", 0))
		_potion_count.text = "x %d" % potions
		_elixir_count.text = "x %d" % elixirs
		_potion_btn.disabled = potions <= 0
		_elixir_btn.disabled = elixirs <= 0


var _header_label: Label
var _message_label: Label
var _count_labels: Dictionary = {} # item -> Label
var _action_buttons: Dictionary = {} # item -> Button
var _prices: Dictionary = {} # item -> int
var _confirm_item := ""
var _showing_hint := false
const HINT_TEXT := "Not enough gold yet — win battles to earn more gold!"
var _confirm_deadline_ms := 0
var _built := false


static func create(state: Dictionary) -> Control:
	# load() instead of the class name so this compiles before the
	# project's global script class cache exists (test_logic.gd style).
	var screen = load("res://shop_screen.gd").new()
	screen.build(state)
	return screen


## Build a battle inventory strip for `hero` (see InventoryStrip above).
static func build_inventory_strip(hero: Dictionary) -> Control:
	var strip := InventoryStrip.new()
	strip.refresh_counts(hero)
	return strip


## Build the full-rect shop into self and return self for add_child().
## Safe to call again: rebuilds from scratch.
func build(state: Dictionary) -> Control:
	for child in get_children():
		child.queue_free()
	_count_labels.clear()
	_action_buttons.clear()
	_prices.clear()
	_confirm_item = ""
	_showing_hint = false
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
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	var title := _label("SHOP", 64, COL_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)

	_header_label = _label("", 46, COL_GOLD)
	_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_header_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var rows_box := VBoxContainer.new()
	rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows_box.add_theme_constant_override("separation", 14)
	scroll.add_child(rows_box)

	var rows := [
		{"item": "potion", "kind": "buy", "name": "Potion", "detail": "Restores %d HP in battle" % GL.POTION_HEAL, "price": Prog.POTION_PRICE},
		{"item": "elixir", "kind": "buy", "name": "Elixir", "detail": "Restores %d HP in battle" % Prog.ELIXIR_HEAL, "price": Prog.ELIXIR_PRICE},
		{"item": "whetstone", "kind": "buy", "name": "Whetstone", "detail": "+%d ATK for your next battle" % Prog.WHETSTONE_ATK_BONUS, "price": Prog.WHETSTONE_PRICE},
		{"item": "focus_charm", "kind": "buy", "name": "Charm of Focus", "detail": "+%d%% critical chance, permanent (max %d)" % [int(Prog.FOCUS_CHARM_CRIT_BONUS * 100.0), Prog.FOCUS_CHARM_MAX], "price": Prog.FOCUS_CHARM_PRICE},
		{"item": "gem", "kind": "sell", "name": "Gem", "detail": "Sell one gem", "price": Prog.GEM_SELL_PRICE},
		{"item": "shard", "kind": "sell", "name": "Shard", "detail": "Sell one shard", "price": Prog.SHARD_SELL_PRICE},
	]
	for row in rows:
		rows_box.add_child(_build_row(row))

	_message_label = _label("", 40, Color.WHITE)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_message_label)

	var close_btn := Button.new()
	close_btn.name = "CloseButton"
	close_btn.text = "Close"
	_style_button(close_btn, COL_CLOSE, 54)
	close_btn.pressed.connect(func() -> void: closed.emit())
	root.add_child(close_btn)

	_built = true
	refresh(state)
	return self


func _build_row(row: Dictionary) -> Control:
	var item := String(row["item"])
	var kind := String(row["kind"])
	var price := int(row["price"])
	_prices[item] = price

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_PANEL
	sb.set_corner_radius_all(14)
	sb.shadow_size = 6
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 32
	sb.content_margin_right = 32
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", sb)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 24)
	panel.add_child(hbox)

	var medallion := _make_medallion(String(row["name"]).substr(0, 1), ITEM_COLORS.get(item, COL_BUY))
	medallion.name = "Medallion_" + item
	hbox.add_child(medallion)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	var name_label := _label(String(row["name"]), 54, Color.WHITE)
	info.add_child(name_label)
	var detail_label := _label(String(row["detail"]), 36, Color(1, 1, 1, 0.7))
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(detail_label)
	var count_label := _label("", 38, COL_GOLD)
	count_label.name = "Count_" + item
	info.add_child(count_label)
	hbox.add_child(info)
	_count_labels[item] = count_label

	var btn := Button.new()
	btn.name = ("Buy_" if kind == "buy" else "Sell_") + item
	btn.custom_minimum_size = Vector2(320, ROW_HEIGHT)
	_style_button(btn, COL_BUY if kind == "buy" else COL_SELL, 52)
	if kind == "buy":
		btn.pressed.connect(func() -> void: _on_buy_pressed(item))
	else:
		btn.pressed.connect(func() -> void: sell_requested.emit(item))
	hbox.add_child(btn)
	_action_buttons[item] = btn
	_restore_button_text(item)
	return panel


## Rounded medallion with a centered initial (battle.gd:2085 style).
func _make_medallion(letter: String, color: Color) -> Panel:
	var panel := Panel.new()
	panel.custom_minimum_size = Vector2(MEDALLION_SIZE, MEDALLION_SIZE)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(MEDALLION_SIZE * 0.5))
	sb.border_color = Color(1, 1, 1, 0.35)
	sb.set_border_width_all(3)
	sb.shadow_size = 6
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_offset = Vector2(0, 3)
	panel.add_theme_stylebox_override("panel", sb)
	var label := _label(letter, 64, Color.WHITE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(label)
	return panel


# ---------------------------------------------------------------------------
# Two-tap purchase confirm
# ---------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if _confirm_item != "":
		_check_confirm_expiry(Time.get_ticks_msec())


func _on_buy_pressed(item: String) -> void:
	if _confirm_item == item:
		cancel_confirm()
		buy_requested.emit(item)
		return
	cancel_confirm()
	_confirm_item = item
	_confirm_deadline_ms = Time.get_ticks_msec() + int(CONFIRM_SECONDS * 1000.0)
	var btn := _action_buttons[item] as Button
	btn.text = "Confirm\n%dg?" % int(_prices[item])
	_style_button(btn, COL_BUY_CONFIRM, 52)


## The item whose Buy button is currently armed, "" when none.
func confirm_pending() -> String:
	return _confirm_item


## Disarm any pending confirm (restores the button). Called on expiry,
## on refresh, and when another Buy is tapped.
func cancel_confirm() -> void:
	if _confirm_item == "":
		return
	var item := _confirm_item
	_confirm_item = ""
	_restore_button_text(item)
	_style_button(_action_buttons[item] as Button, COL_BUY, 52)


func _check_confirm_expiry(now_ms: int) -> void:
	if _confirm_item != "" and now_ms >= _confirm_deadline_ms:
		cancel_confirm()


func _restore_button_text(item: String) -> void:
	var btn := _action_buttons.get(item) as Button
	if btn == null:
		return
	var price := int(_prices.get(item, 0))
	btn.text = "Buy\n%dg" % price if item in ["potion", "elixir", "whetstone", "focus_charm"] else "Sell\n+%dg" % price


# ---------------------------------------------------------------------------
# State / results
# ---------------------------------------------------------------------------

## Update header, counts, stock and button enablement from `state`.
## Buy disables when gold < price or stock is 0 (whetstone/focus);
## Sell disables when owned == 0. Any pending confirm is disarmed.
func refresh(state: Dictionary) -> void:
	if not _built:
		build(state)
		return
	cancel_confirm()
	var c := _counts(state)
	_header_label.text = "Gold %d   ·   Gems %d   ·   Shards %d" % [c["gold"], c["gems"], c["shards"]]
	(_count_labels["potion"] as Label).text = "Owned: %d" % c["potions"]
	(_count_labels["elixir"] as Label).text = "Owned: %d" % c["elixirs"]
	var whetstone_text := "Stock: %d" % c["whetstone_stock"]
	if int(c["temp_atk_battles"]) > 0:
		whetstone_text += "   ·   Active: +%d ATK (%d battle%s)" % [
			int(c["temp_atk_bonus"]), int(c["temp_atk_battles"]), "s" if int(c["temp_atk_battles"]) != 1 else ""]
	(_count_labels["whetstone"] as Label).text = whetstone_text
	(_count_labels["focus_charm"] as Label).text = "Owned: %d/%d   ·   Stock: %d" % [
		int(c["focus_charms"]), Prog.FOCUS_CHARM_MAX, int(c["focus_stock"])]
	(_count_labels["gem"] as Label).text = "Owned: %d" % c["gems"]
	(_count_labels["shard"] as Label).text = "Owned: %d" % c["shards"]
	(_action_buttons["potion"] as Button).disabled = c["gold"] < Prog.POTION_PRICE
	(_action_buttons["elixir"] as Button).disabled = c["gold"] < Prog.ELIXIR_PRICE
	(_action_buttons["whetstone"] as Button).disabled = c["gold"] < Prog.WHETSTONE_PRICE or int(c["whetstone_stock"]) <= 0
	(_action_buttons["focus_charm"] as Button).disabled = c["gold"] < Prog.FOCUS_CHARM_PRICE \
		or int(c["focus_stock"]) <= 0 or int(c["focus_charms"]) >= Prog.FOCUS_CHARM_MAX
	(_action_buttons["gem"] as Button).disabled = c["gems"] < 1
	(_action_buttons["shard"] as Button).disabled = c["shards"] < 1
	# Empty-state hint: nothing affordable yet and no transaction
	# message on screen -> point the player at battles for gold.
	if int(c["gold"]) < Prog.POTION_PRICE:
		if _message_label.text == "" or _showing_hint:
			_message_label.text = HINT_TEXT
			_showing_hint = true
	elif _showing_hint:
		_message_label.text = ""
		_showing_hint = false


## Show a transaction result (e.g. Progression's {message}) under the rows.
func show_message(text: String) -> void:
	_showing_hint = false
	if _message_label != null:
		_message_label.text = text


## Coordinator result hook: shows the message, emits
## purchase_completed(item) on success (coin-sfx hook), and refreshes
## when a fresh state is supplied.
func notify_purchase_result(item: String, result: Dictionary, state: Dictionary = {}) -> void:
	show_message(String(result.get("message", "")))
	if bool(result.get("ok", false)):
		purchase_completed.emit(item)
	if not state.is_empty():
		refresh(state)


func _counts(state: Dictionary) -> Dictionary:
	var hero: Dictionary = state.get("hero", state)
	var prog: Dictionary = state.get("progression", {})
	var stock_dict: Dictionary = prog.get("shop_stock", {})
	return {
		"gold": int(hero.get("gold", 0)),
		"gems": int(hero.get("gems", 0)),
		"shards": int(hero.get("shards", 0)),
		"potions": int(hero.get("potions", 0)),
		"elixirs": int(hero.get("elixirs", 0)),
		"whetstone_stock": int(state.get("whetstone_stock", prog.get("whetstone_stock", stock_dict.get("whetstone", Prog.WHETSTONE_STOCK_MAX)))),
		"focus_stock": int(state.get("focus_stock", prog.get("focus_stock", stock_dict.get("focus_charm", Prog.FOCUS_CHARM_STOCK_MAX)))),
		"focus_charms": int(state.get("focus_charms", prog.get("focus_charms", 0))),
		"temp_atk_bonus": int(state.get("temp_atk_bonus", prog.get("temp_atk_bonus", 0))),
		"temp_atk_battles": int(state.get("temp_atk_battles", prog.get("temp_atk_battles", 0))),
	}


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
	if b.custom_minimum_size.y < ROW_HEIGHT:
		b.custom_minimum_size.y = ROW_HEIGHT
