class_name PolishV5
extends RefCounted
## Ember Quest v5 — POLISH module: area banners, low-HP feedback, combo
## tracker, crit damage pop, pause menu, consolidated settings, Android
## back-button routing. NEW file only; battle.gd is NOT edited here — the
## coordinator mounts these builders at the hooks listed below.
##
## Visual style matches shop_screen.gd / battle.gd: dark green-black panels
## Color(0.05, 0.08, 0.07), orange accents Color(1.0, 0.62, 0.1), gold
## Color(1.0, 0.85, 0.3), 14px corners, soft shadow, big touch targets
## (178-unit buttons where space allows, >=110 elsewhere), 1080x2400
## design space, per-control theme overrides (no central Theme resource).
##
## ---------------------------------------------------------------------------
## COORDINATOR INTEGRATION MAP (battle.gd line refs are v4, Dec 10)
## ---------------------------------------------------------------------------
## 1. AREA BANNER — mount on ui_layer above ui_root, below the fade layer:
##      var banner := PolishV5.build_area_banner(ui_layer, _area_display_name(stage_area), subtitle, a11y.reduce_flash)
##      banner.play()   # returns Tween; await banner.play_finished if needed
##    Call from _begin_from_title() and the area-switch path (~line 2926)
##    when the stage area actually changes. Subtitle: reuse map_screen's
##    area subtitle strings. Rebuild or call banner.set_area(...) per area.
##
## 2. LOW HP — two integration depths:
##    (a) Minimal: keep battle.gd's existing `vignette` TextureRect and
##        replace the fixed-rate _process block (lines ~621-627) with
##          vignette.modulate.a = PolishV5.pulse_alpha(frac, elapsed, a11y.reduce_flash)
##        plus a heartbeat accumulator:
##          var st := PolishV5.low_hp_state(frac)
##          _hb_t += delta
##          if st["active"] and not logic.battle_over() and _hb_t >= PolishV5.heartbeat_interval(frac):
##              _hb_t = 0.0
##              _sfx(PolishV5.HEARTBEAT_SFX, PolishV5.heartbeat_volume_db(frac), PolishV5.HEARTBEAT_PITCH)
##    (b) Full: var vig := PolishV5.build_low_hp_vignette(ui_layer, a11y.reduce_flash)
##        then vig.set_hp_frac(frac) wherever HP refreshes (_refresh_ui).
##        Delete the old vignette build (lines ~2190-2207) if you do this.
##    HEARTBEAT SOUND HOOK: reuses the existing "hero_hurt" sfx at low
##    volume / low pitch (HEARTBEAT_SFX / HEARTBEAT_PITCH constants). No
##    new audio asset needed; swap the constant if a thump asset lands.
##
## 3. COMBO — replaces `var combo` / `combo_label` / _update_combo_label()
##    (lines 185-186, 2278-2283, 3351-3362):
##      var combo_tracker := PolishV5.ComboTracker.new()
##      var combo_ui := PolishV5.build_combo_label(bar2)   # top-bar slot
##      # hero damaging hit (_anim_strike ~3409, fireburst ~3479):
##      combo_tracker.register_hit(crit); combo_ui.refresh_from_tracker(crit)
##      var word := combo_tracker.consume_milestone()
##      if word != "": _show_turn(word + "!"); _sfx("crit", -4.0)
##      # enemy damaging hit (~3413): combo_tracker.register_miss_or_enemy_turn()
##      # _new_battle (~2746): combo_tracker.reset_all()
##    BEHAVIOR NOTE: v4 resets combo only when the enemy deals damage;
##    a dodged enemy strike (damage 0) keeps the combo. v5 keeps that
##    wiring choice available — register_miss_or_enemy_turn() is the
##    coordinator's call, so only invoke it where v4 reset (enemy damage),
##    or also on hero 0-damage events if a hero-miss mechanic ever lands.
##
## 4. CRIT POP — v4 already has partial crit styling (verified, see
##    crit_pop_scale doc below). Coordinator: in _float_text() replace the
##    hard-coded font size / peak scale with PolishV5.damage_font_size(big)
##    and PolishV5.crit_pop_scale(big), and use damage_color(crit) at the
##    fireburst call site (~3494) to unify its orange with strike gold.
##
## 5. PAUSE — replaces _show_pause() (lines 524-562, tap-anywhere panel):
##      var pause_menu := PolishV5.build_pause_menu(ui_layer, {
##          "resume": func() -> void: _sfx("click"),
##          "settings": func() -> void: settings_panel.open(),
##          "quit_to_map": _on_quit_to_map})
##      # focus-out handler (lines 368-372): pause_menu.open()
##    The menu root is PROCESS_MODE_ALWAYS and open()/close() own
##    get_tree().paused. Resume unpauses then emits; Quit unpauses, hides,
##    then emits (coordinator: save progress, show map/title, disable
##    battle buttons). Settings emits WITHOUT unpausing — the settings
##    panel is also ALWAYS, so it works above the pause menu and closing
##    it returns to the still-paused menu. NOTE (v6): tapping the dim
##    outside the pause panel resumes (same as Resume); tapping the
##    settings dim closes settings and emits closed.
##
## 6. SETTINGS — one panel replaces the title-screen scatter: a11y toggle
##    row (~2555-2578), Music/SFX sliders (~2579-2604), Sound ON/OFF
##    button (~2605-2618), and optionally the top-bar Speed/Sound buttons
##    (~2254-2277, keep as shortcuts synced via panel.refresh(state)).
##      var settings_panel := PolishV5.build_settings_panel(ui_layer,
##          PolishV5.merge_settings_state(battle_settings_dict, a11y.to_dict()),
##          {"setting_changed": _apply_polish_setting, "closed": func() -> void: _sfx("ui_back", -5.0)})
##      a11y.apply_to_control_tree(settings_panel)  # like other screens
##    _apply_polish_setting(key, value) mapping:
##      "muted"         -> _set_muted(value)                    (saves battle file)
##      "music_vol"/"sfx_vol" -> set var, _apply_bus_volumes(), _save_settings()
##      "speed"         -> speed_mult = value; Engine.time_scale = value; _save_settings(); _refresh_top_bar()
##      "high_contrast" -> a11y.set_high_contrast(value); a11y.apply_to_control_tree(ui_root); a11y.apply_outlines(hero/enemy)
##      "text_size"     -> a11y.set_text_size(value); a11y.apply_to_control_tree(ui_root)
##      "reduce_flash"  -> a11y.set_reduce_flash(value)
##    STATE KEYS TO UNIFY (single in-memory dict; two save files stay):
##      battle file user://emberquest_settings.json: muted, speed, music_vol, sfx_vol
##      a11y file   user://emberquest_accessibility.json: high_contrast, text_size, reduce_flash
##    split_settings_state() returns exactly those two sub-dicts.
##
## 7. BACK BUTTON — in battle.gd _ready(): get_tree().quit_on_go_back = false
##    then route both Android back and Esc through back_action():
##      func _notification(what: int) -> void:
##          if what == NOTIFICATION_WM_GO_BACK_REQUEST: _handle_back()
##          ... (existing focus-out handling)
##      func _unhandled_input(event: InputEvent) -> void:
##          if event.is_action_pressed("ui_cancel"):
##              _handle_back(); get_viewport().set_input_as_handled()
##      func _handle_back() -> void:
##          var ctx := PolishV5.context_from_visibility({
##              "settings_open": settings_panel.is_open(), "pause_open": pause_menu.is_open(),
##              "shop_open": shop_screen.visible, "map_open": map_screen.visible,
##              "hero_open": hero_screen.visible, "title_open": title_panel != null,
##              "in_battle": battle_started})
##          match PolishV5.back_action(ctx):
##              "open_pause": pause_menu.open()
##              "close_panel": _close_top_panel(ctx)  # hide topmost, unpause if ctx == "pause"
##              "go_title": _return_to_title()
##              _: pass  # "ignore" — title screen root; stay put
##
## PROCESS MODES: PauseMenu and SettingsPanel roots are PROCESS_MODE_ALWAYS
## (children inherit), so their buttons/sliders and tweens run while the
## tree is paused. Banner / combo / vignette keep the default pausable
## mode — their tweens freeze during pause, which is correct. The battle
## root itself stays pausable, so _process heartbeat accumulation stops
## while paused without extra code.

# ------------------------------------------------------------------ palette
const COL_PANEL := Color(0.05, 0.08, 0.07, 0.97)
const COL_PANEL_SOFT := Color(0.05, 0.09, 0.07, 0.94)
const COL_TITLE := Color(1.0, 0.62, 0.1)
const COL_GOLD := Color(1.0, 0.85, 0.3)
const COL_COMBO := Color(1.0, 0.72, 0.2)
const COL_PRIMARY := Color(0.85, 0.45, 0.08)
const COL_SECONDARY := Color(0.1, 0.26, 0.36)
const COL_CLOSE := Color(0.35, 0.2, 0.14)
const COL_DIM := Color(0.0, 0.0, 0.0, 0.55)
const TOUCH_HEIGHT := 232.0
const BUTTON_HEIGHT := 190.0

# ------------------------------------------------------------- low-HP consts
const LOW_HP_THRESHOLD := 0.30
const HEARTBEAT_SFX := "hero_hurt"
const HEARTBEAT_PITCH := 0.6
const HEARTBEAT_INTERVAL_FAST := 0.45 # seconds at 0% HP
const HEARTBEAT_INTERVAL_SLOW := 1.1 # seconds at 30% HP

# --------------------------------------------------------------- crit consts
const CRIT_GOLD := Color(1.0, 0.8, 0.2)
const NORMAL_DAMAGE_COLOR := Color.WHITE
const CRIT_POP_SCALE := 1.45
const NORMAL_POP_SCALE := 1.18
const CRIT_FONT_SIZE := 128
const NORMAL_FONT_SIZE := 96

# --------------------------------------------------------------- back consts
const ACTION_OPEN_PAUSE := "open_pause"
const ACTION_CLOSE_PANEL := "close_panel"
const ACTION_GO_TITLE := "go_title"
const ACTION_IGNORE := "ignore"

const _META_TWEEN := "polish_v5_tween"


# ===========================================================================
# 1. AREA INTRO BANNER
# ===========================================================================

## Full-width area banner band. play() slides+fades it in, holds
## HOLD_SECONDS (1.6s), fades out and hides. With reduce_flash it only
## fades (no slide). Safe to play() repeatedly; retriggering kills the
## in-flight tween. play_finished fires when the band has hidden.
class AreaBanner extends PanelContainer:
	signal play_finished

	const HOLD_SECONDS := 1.6
	const SLIDE_DISTANCE := 220.0

	var _title_label: Label
	var _subtitle_label: Label
	var _reduce_flash := false
	var _tween: Tween
	var _playing := false
	var _rest_top := -100.0
	var _rest_bottom := 100.0

	func _init() -> void:
		name = "AreaBanner"
		anchor_left = 0.0
		anchor_right = 1.0
		anchor_top = 0.16
		anchor_bottom = 0.16
		offset_left = 0.0
		offset_right = 0.0
		offset_top = _rest_top
		offset_bottom = _rest_bottom
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.08, 0.07, 0.95)
		sb.border_color = COL_TITLE
		sb.border_width_top = 4
		sb.border_width_bottom = 4
		sb.shadow_size = 10
		sb.shadow_color = Color(0, 0, 0, 0.55)
		sb.shadow_offset = Vector2(0, 4)
		sb.content_margin_top = 28
		sb.content_margin_bottom = 28
		add_theme_stylebox_override("panel", sb)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		add_child(vb)
		_title_label = Label.new()
		_title_label.name = "AreaBannerTitle"
		_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_title_label.add_theme_font_size_override("font_size", 68)
		_title_label.add_theme_color_override("font_color", COL_TITLE)
		vb.add_child(_title_label)
		_subtitle_label = Label.new()
		_subtitle_label.name = "AreaBannerSubtitle"
		_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_subtitle_label.add_theme_font_size_override("font_size", 38)
		_subtitle_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
		vb.add_child(_subtitle_label)
		visible = false
		modulate.a = 0.0

	func set_area(area_name: String, subtitle: String, reduce_flash: bool = false) -> void:
		_title_label.text = area_name
		_subtitle_label.text = subtitle
		_subtitle_label.visible = subtitle != ""
		_reduce_flash = reduce_flash

	func set_reduce_flash(v: bool) -> void:
		_reduce_flash = v

	func is_playing() -> bool:
		return _playing

	## Plays the banner; returns the Tween (await tween.finished or the
	## play_finished signal). Returns null when not inside the tree yet,
	## in which case the banner is simply shown.
	func play() -> Tween:
		if _tween != null and _tween.is_valid():
			_tween.kill()
		visible = true
		if not is_inside_tree():
			modulate.a = 1.0
			offset_top = _rest_top
			offset_bottom = _rest_bottom
			_playing = false
			return null
		_playing = true
		modulate.a = 0.0
		_tween = create_tween()
		if _reduce_flash:
			offset_top = _rest_top
			offset_bottom = _rest_bottom
			_tween.tween_property(self, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			offset_top = _rest_top - SLIDE_DISTANCE
			offset_bottom = _rest_bottom - SLIDE_DISTANCE
			_tween.tween_property(self, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_tween.parallel().tween_property(self, "offset_top", _rest_top, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_tween.parallel().tween_property(self, "offset_bottom", _rest_bottom, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_interval(HOLD_SECONDS)
		_tween.tween_property(self, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_callback(_on_play_done)
		return _tween

	func dismiss() -> void:
		if _tween != null and _tween.is_valid():
			_tween.kill()
		_on_play_done()

	func _on_play_done() -> void:
		_playing = false
		visible = false
		modulate.a = 0.0
		offset_top = _rest_top
		offset_bottom = _rest_bottom
		play_finished.emit()


## Builds an AreaBanner under `parent` and returns it (hidden). Call
## .play() on the result. `parent` should be the battle CanvasLayer.
static func build_area_banner(parent: Node, area_name: String, subtitle: String, reduce_flash: bool = false) -> AreaBanner:
	var banner := AreaBanner.new()
	banner.set_area(area_name, subtitle, reduce_flash)
	if parent != null:
		parent.add_child(banner)
	return banner


## Convenience: build + play in one call. Returns the banner.
static func play_area_banner(parent: Node, area_name: String, subtitle: String, reduce_flash: bool = false) -> AreaBanner:
	var banner := build_area_banner(parent, area_name, subtitle, reduce_flash)
	banner.play()
	return banner


# ===========================================================================
# 2. LOW-HP FEEDBACK
# ===========================================================================

## Pure low-HP state for a hero HP fraction (0..1, clamped).
## active below 30%; intensity 0 at the threshold rising to 1 at 0 HP.
## battle.gd v4 already pulses a vignette below 30% at a fixed rate;
## intensity/heartbeat scale the effect with urgency instead.
static func low_hp_state(hp_frac: float) -> Dictionary:
	var frac := clampf(hp_frac, 0.0, 1.0)
	var active := frac < LOW_HP_THRESHOLD
	var intensity := clampf((LOW_HP_THRESHOLD - frac) / LOW_HP_THRESHOLD, 0.0, 1.0) if active else 0.0
	return {"active": active, "intensity": intensity, "hp_frac": frac}


## Seconds between heartbeat thumps. 0.0 = no heartbeat (HP healthy).
## Faster as HP drops: 1.1s at 30% HP -> 0.45s at 0% HP, monotonic.
static func heartbeat_interval(hp_frac: float) -> float:
	var frac := clampf(hp_frac, 0.0, 1.0)
	if frac >= LOW_HP_THRESHOLD:
		return 0.0
	return lerpf(HEARTBEAT_INTERVAL_FAST, HEARTBEAT_INTERVAL_SLOW, frac / LOW_HP_THRESHOLD)


## Heartbeat volume (dB) for the hero_hurt reuse hook: quiet at the
## threshold (-18 dB), more present near death (-10 dB). -80 = silent.
static func heartbeat_volume_db(hp_frac: float) -> float:
	var frac := clampf(hp_frac, 0.0, 1.0)
	if frac >= LOW_HP_THRESHOLD:
		return -80.0
	return lerpf(-10.0, -18.0, frac / LOW_HP_THRESHOLD)


## Pure vignette alpha at time `t` (seconds), for coordinators driving
## an existing TextureRect from _process like battle.gd v4 does.
## Pulses at the heartbeat rate; steady (no pulse) under reduce_flash.
static func pulse_alpha(hp_frac: float, t: float, reduce_flash: bool = false) -> float:
	var st := low_hp_state(hp_frac)
	if not bool(st["active"]):
		return 0.0
	var intensity := float(st["intensity"])
	var base := 0.25 + 0.3 * intensity
	if reduce_flash:
		return clampf(base, 0.0, 0.85)
	var amp := 0.12 + 0.18 * intensity
	var phase := 0.5 + 0.5 * sin(t * TAU / heartbeat_interval(hp_frac))
	return clampf(base + amp * phase, 0.0, 0.85)


## Shader-less red edge vignette: radial GradientTexture2D on a
## TextureRect (same construction as battle.gd's v4 vignette), pulsing
## via a looping tween at the heartbeat rate. set_hp_frac() drives it;
## reduce_flash holds a steady alpha instead of pulsing.
class LowHpVignette extends TextureRect:
	var _reduce_flash := false
	var _hp_frac := 1.0
	var _tween: Tween

	func _init(reduce_flash: bool = false) -> void:
		name = "LowHpVignette"
		_reduce_flash = reduce_flash
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.55, 1.0])
		grad.colors = PackedColorArray([Color(0.6, 0.0, 0.0, 0.0), Color(0.6, 0.0, 0.0, 0.85)])
		var gtex := GradientTexture2D.new()
		gtex.gradient = grad
		gtex.fill = GradientTexture2D.FILL_RADIAL
		gtex.fill_from = Vector2(0.5, 0.5)
		gtex.fill_to = Vector2(1.0, 0.5)
		gtex.width = 256
		gtex.height = 256
		texture = gtex
		set_anchors_preset(Control.PRESET_FULL_RECT)
		stretch_mode = TextureRect.STRETCH_SCALE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		modulate.a = 0.0

	func set_reduce_flash(v: bool) -> void:
		_reduce_flash = v
		set_hp_frac(_hp_frac)

	## Updates the vignette for a new HP fraction; returns low_hp_state().
	func set_hp_frac(frac: float) -> Dictionary:
		_hp_frac = clampf(frac, 0.0, 1.0)
		var st := PolishV5.low_hp_state(_hp_frac)
		if _tween != null and _tween.is_valid():
			_tween.kill()
		if not bool(st["active"]):
			modulate.a = 0.0
			return st
		var intensity := float(st["intensity"])
		var base := 0.25 + 0.3 * intensity
		modulate.a = base
		if _reduce_flash or not is_inside_tree():
			return st
		var hi := clampf(base + 0.12 + 0.18 * intensity, 0.0, 0.85)
		var half := PolishV5.heartbeat_interval(_hp_frac) * 0.5
		_tween = create_tween().set_loops()
		_tween.tween_property(self, "modulate:a", hi, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tween.tween_property(self, "modulate:a", base, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		return st

	func clear() -> void:
		set_hp_frac(1.0)

	func hp_frac() -> float:
		return _hp_frac


## Builds a LowHpVignette under `parent` (battle CanvasLayer, below the
## hit-flash ColorRect) and returns it, alpha 0.
static func build_low_hp_vignette(parent: Node, reduce_flash: bool = false) -> LowHpVignette:
	var vig := LowHpVignette.new(reduce_flash)
	if parent != null:
		parent.add_child(vig)
	return vig


# ===========================================================================
# 3. COMBO COUNTER
# ===========================================================================

## Consecutive-hit combo tracker. A hero hit adds 1 (a crit adds 1 extra,
## CRIT_COMBO_BONUS); register_miss_or_enemy_turn() resets the chain.
## Display starts at x2 (matching battle.gd v4). Milestones: x5 RAMPAGE,
## x10 UNSTOPPABLE (kid-safe). milestone_reached fires once per crossing;
## consume_milestone() is the polling equivalent for tween-driven code.
class ComboTracker extends RefCounted:
	signal milestone_reached(word: String)

	const COMBO_MIN_DISPLAY := 2
	const CRIT_COMBO_BONUS := 1
	const MILESTONE_5 := "RAMPAGE"
	const MILESTONE_10 := "UNSTOPPABLE"

	var count := 0
	var best := 0
	var crit_hits := 0
	var _milestone_pending := ""

	## Registers a landed hero hit; returns the new combo count.
	func register_hit(is_crit: bool = false) -> int:
		var before := count
		count += 1 + (CRIT_COMBO_BONUS if is_crit else 0)
		if is_crit:
			crit_hits += 1
		best = maxi(best, count)
		var word := milestone_for(count)
		if word != "" and milestone_for(before) != word:
			_milestone_pending = word
			milestone_reached.emit(word)
		return count

	## A hero miss or a damaging enemy turn breaks the chain.
	func register_miss_or_enemy_turn() -> void:
		reset()

	## Breaks the chain; `best` (this battle's peak) is preserved.
	func reset() -> void:
		count = 0
		crit_hits = 0
		_milestone_pending = ""

	## Full reset including `best` — call at battle start.
	func reset_all() -> void:
		reset()
		best = 0

	func is_displayed() -> bool:
		return count >= COMBO_MIN_DISPLAY

	## "" below x2, else "x3 COMBO", with the milestone word appended
	## from x5 up: "x5 COMBO · RAMPAGE", "x10 COMBO · UNSTOPPABLE".
	func combo_text() -> String:
		if not is_displayed():
			return ""
		var word := milestone_for(count)
		return "x%d COMBO" % count + ((" · " + word) if word != "" else "")

	## The milestone word for a count: "" / "RAMPAGE" / "UNSTOPPABLE".
	static func milestone_for(c: int) -> String:
		if c >= 10:
			return MILESTONE_10
		if c >= 5:
			return MILESTONE_5
		return ""

	## Returns a newly-crossed milestone word once, then "".
	func consume_milestone() -> String:
		var word := _milestone_pending
		_milestone_pending = ""
		return word


## Combo label with a pop animation on increment (battle.gd v4 style:
## scale to 1.3 in 0.08s, settle with TRANS_BACK; milestone pops bigger
## and gold). Bind a tracker, then refresh_from_tracker() per hit.
class ComboLabel extends Label:
	var _tracker: ComboTracker

	func _init() -> void:
		name = "ComboLabel"
		add_theme_font_size_override("font_size", 48)
		add_theme_color_override("font_color", COL_COMBO)
		add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		add_theme_constant_override("outline_size", 8)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		modulate.a = 0.0

	func bind(tracker: ComboTracker) -> void:
		_tracker = tracker
		refresh_from_tracker(false)

	## Syncs text/color from the tracker and pops when visible.
	func refresh_from_tracker(is_crit: bool = false) -> void:
		if _tracker == null:
			text = ""
			modulate.a = 0.0
			return
		text = _tracker.combo_text()
		if text == "":
			modulate.a = 0.0
			return
		modulate.a = 1.0
		var milestone := ComboTracker.milestone_for(_tracker.count) != ""
		add_theme_color_override("font_color", CRIT_GOLD if (is_crit or milestone) else COL_COMBO)
		pop(milestone)

	func pop(big: bool = false) -> void:
		if not is_inside_tree():
			return
		PolishV5._kill_meta_tween(self)
		pivot_offset = size * 0.5
		var tw := create_tween()
		set_meta(_META_TWEEN, tw)
		tw.tween_property(self, "scale", Vector2.ONE * (1.6 if big else 1.3), 0.08)
		tw.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Builds a ComboLabel under `parent` (the battle top bar, replacing
## battle.gd's combo_label slot) and returns it. Optionally pre-binds.
static func build_combo_label(parent: Node, tracker: ComboTracker = null) -> ComboLabel:
	var label := ComboLabel.new()
	if parent != null:
		parent.add_child(label)
	if tracker != null:
		label.bind(tracker)
	return label


# ===========================================================================
# 4. DAMAGE NUMBER CRIT POP
# ===========================================================================
## v4 VERDICT (battle.gd _float_text, lines ~2057-2079): crit gold pop
## PARTIALLY exists. Damage numbers are Label3D floaters; crits already
## get gold Color(1.0, 0.8, 0.2), the text "CRITICAL %d", and a larger
## font (128 vs 96). What does NOT exist: a crit-specific pop — every
## floater peaks at the same scale 1.18 regardless of crit, and the
## fireburst crit call site (~3494) uses orange Color(1.0, 0.6, 0.2)
## instead of the strike gold. The helpers below keep the existing
## look, add the missing crit overshoot, and unify the color.

## Peak scale of a damage number's pop (settle target is 1.0).
static func crit_pop_scale(is_crit: bool) -> float:
	return CRIT_POP_SCALE if is_crit else NORMAL_POP_SCALE


static func damage_color(is_crit: bool) -> Color:
	return CRIT_GOLD if is_crit else NORMAL_DAMAGE_COLOR


static func damage_font_size(is_crit: bool) -> int:
	return CRIT_FONT_SIZE if is_crit else NORMAL_FONT_SIZE


static func damage_text(amount: int, is_crit: bool) -> String:
	return ("CRITICAL %d" % amount) if is_crit else ("%d" % amount)


## Applies the v4 floater styling (font size, color, dark outline) for
## a crit/non-crit hit. Returns the peak pop scale to tween to.
static func style_damage_label(label: Label3D, is_crit: bool) -> float:
	if label == null:
		return 1.0
	label.font_size = damage_font_size(is_crit)
	label.modulate = damage_color(is_crit)
	label.outline_size = 16
	label.outline_modulate = Color(0, 0, 0, 0.85)
	return crit_pop_scale(is_crit)


## The pop half of _float_text with the crit overshoot: scale 0.55 ->
## peak (1.45 crit / 1.18 normal) -> 1.0. Rise+fade stays coordinator
## code (or keep _float_text's second tween). Null if not in tree.
static func pop_damage_label(label: Label3D, is_crit: bool) -> Tween:
	if label == null or not label.is_inside_tree():
		return null
	label.scale = Vector3.ONE * 0.55
	var tw := label.create_tween()
	tw.tween_property(label, "scale", Vector3.ONE * crit_pop_scale(is_crit), 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "scale", Vector3.ONE, 0.1)
	return tw


# ===========================================================================
# 5. PAUSE MENU
# ===========================================================================

## Dim overlay + centered pause panel (Resume / Settings / Quit to Map).
## Root process_mode is ALWAYS so it works while get_tree().paused.
## open() pauses the tree; Resume and Quit unpause before emitting;
## Settings emits while staying paused (settings panel is also ALWAYS).
class PauseMenu extends Control:
	signal resume_requested
	signal settings_requested
	signal quit_to_map_requested

	var _resume_btn: Button
	var _open := false

	func _init() -> void:
		name = "PauseMenu"
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var dim := ColorRect.new()
		dim.name = "PauseDim"
		dim.color = COL_DIM
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_STOP
		dim.gui_input.connect(_on_dim_gui_input)
		add_child(dim)
		var panel := PanelContainer.new()
		panel.name = "PausePanel"
		panel.anchor_left = 0.5
		panel.anchor_right = 0.5
		panel.anchor_top = 0.5
		panel.anchor_bottom = 0.5
		panel.offset_left = -400
		panel.offset_right = 400
		panel.offset_top = -440
		panel.offset_bottom = 440
		panel.add_theme_stylebox_override("panel", PolishV5._panel_stylebox(COL_TITLE))
		add_child(panel)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 22)
		panel.add_child(vb)
		var title := PolishV5._make_label("PAUSED", 68, COL_GOLD)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(title)
		_resume_btn = _make_menu_button("PauseResume", "Resume", COL_PRIMARY)
		_resume_btn.pressed.connect(_on_resume)
		vb.add_child(_resume_btn)
		var settings_btn := _make_menu_button("PauseSettings", "Settings", COL_SECONDARY)
		settings_btn.pressed.connect(func() -> void: settings_requested.emit())
		vb.add_child(settings_btn)
		var quit_btn := _make_menu_button("PauseQuit", "Quit to Map", COL_CLOSE)
		quit_btn.pressed.connect(_on_quit)
		vb.add_child(quit_btn)
		visible = false

	func _make_menu_button(btn_name: String, text: String, bg: Color) -> Button:
		var b := Button.new()
		b.name = btn_name
		b.text = text
		PolishV5._style_button(b, bg, 54, BUTTON_HEIGHT)
		return b

	func _on_dim_gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			_on_resume()

	## Shows the menu and pauses the tree.
	func open() -> void:
		_open = true
		visible = true
		if is_inside_tree():
			get_tree().paused = true
			_resume_btn.call_deferred("grab_focus")

	## Hides the menu and unpauses the tree (no signal emitted).
	func close() -> void:
		_open = false
		visible = false
		if is_inside_tree():
			get_tree().paused = false

	func is_open() -> bool:
		return _open

	func _on_resume() -> void:
		close()
		resume_requested.emit()

	func _on_quit() -> void:
		close()
		quit_to_map_requested.emit()


## Builds a PauseMenu under `parent` (battle CanvasLayer) and returns
## it, hidden. `callbacks` may carry Callables under "resume",
## "settings", "quit_to_map"; the signals fire regardless, so the
## coordinator can connect either way.
static func build_pause_menu(parent: Node, callbacks: Dictionary = {}) -> PauseMenu:
	var menu := PauseMenu.new()
	if parent != null:
		parent.add_child(menu)
	if callbacks.get("resume") is Callable:
		menu.resume_requested.connect(callbacks["resume"])
	if callbacks.get("settings") is Callable:
		menu.settings_requested.connect(callbacks["settings"])
	if callbacks.get("quit_to_map") is Callable:
		menu.quit_to_map_requested.connect(callbacks["quit_to_map"])
	return menu


# ===========================================================================
# 6. SETTINGS CONSOLIDATION
# ===========================================================================

## The unified settings state: battle-file keys (muted, speed, music_vol,
## sfx_vol) merged with accessibility.gd keys (high_contrast, text_size,
## reduce_flash). Defaults match battle.gd _load_settings / Accessibility.
static func default_settings_state() -> Dictionary:
	return {
		"muted": false,
		"music_vol": 0.8,
		"sfx_vol": 0.9,
		"speed": 1.0,
		"high_contrast": false,
		"text_size": "normal",
		"reduce_flash": false,
		"one_hand": "off",
		"orientation": "portrait",
		"auto_battle": false,
		"confirm_quit": false,
	}


## Clamps/coerces any partial settings dict into a complete valid state:
## volumes 0..1, speed snapped to 1x/2x, text_size validated.
static func normalize_settings_state(d: Dictionary) -> Dictionary:
	var out := default_settings_state()
	out["muted"] = bool(d.get("muted", out["muted"]))
	out["music_vol"] = clampf(float(d.get("music_vol", out["music_vol"])), 0.0, 1.0)
	out["sfx_vol"] = clampf(float(d.get("sfx_vol", out["sfx_vol"])), 0.0, 1.0)
	out["speed"] = 2.0 if float(d.get("speed", 1.0)) >= 1.5 else 1.0
	out["high_contrast"] = bool(d.get("high_contrast", false))
	var ts := str(d.get("text_size", "normal"))
	out["text_size"] = ts if ts in ["normal", "large"] else "normal"
	out["reduce_flash"] = bool(d.get("reduce_flash", false))
	var oh := str(d.get("one_hand", "off"))
	out["one_hand"] = oh if oh in ["off", "left", "right"] else "off"
	var ori := str(d.get("orientation", "portrait"))
	out["orientation"] = ori if ori in ["portrait", "landscape", "auto"] else "portrait"
	out["auto_battle"] = bool(d.get("auto_battle", false))
	out["confirm_quit"] = bool(d.get("confirm_quit", false))
	return out


## Merges the two persisted dicts (battle settings file + Accessibility
## .to_dict()) into one normalized panel state.
static func merge_settings_state(battle_settings: Dictionary, accessibility_dict: Dictionary) -> Dictionary:
	var merged := battle_settings.duplicate()
	for key in accessibility_dict:
		merged[key] = accessibility_dict[key]
	return normalize_settings_state(merged)


## Splits a panel state back into the two persisted dicts, keyed exactly
## as the existing save files expect:
##   {"battle": {muted, speed, music_vol, sfx_vol},
##    "accessibility": {high_contrast, text_size, reduce_flash}}
static func split_settings_state(state: Dictionary) -> Dictionary:
	var s := normalize_settings_state(state)
	return {
		"battle": {
			"muted": s["muted"], "speed": s["speed"],
			"music_vol": s["music_vol"], "sfx_vol": s["sfx_vol"],
			"one_hand": s["one_hand"], "orientation": s["orientation"],
			"auto_battle": s["auto_battle"], "confirm_quit": s["confirm_quit"],
		},
		"accessibility": {
			"high_contrast": s["high_contrast"], "text_size": s["text_size"],
			"reduce_flash": s["reduce_flash"],
		},
	}


## One settings panel replacing the title-screen scatter. Sections
## (v6 order): Sound (Music/SFX sliders, Sound on/off), Display (Text
## Size, One-Hand Mode, Orientation), Gameplay (Battle Speed 1x/2x,
## Auto-Battle, Confirm Before Quit, Replay Tutorial), Accessibility
## (High Contrast, Reduce Flash). Emits setting_changed(key, value)
## per change and closed on Close (or tap outside the panel on the
## dim). Root is PROCESS_MODE_ALWAYS so it works from the pause menu.
## refresh() syncs controls without emitting.
class SettingsPanel extends Control:
	signal setting_changed(key: String, value: Variant)
	signal closed

	var _state: Dictionary
	var _music_slider: HSlider
	var _sfx_slider: HSlider
	var _music_value: Label
	var _sfx_value: Label
	var _mute_btn: Button
	var _contrast_btn: Button
	var _text_btn: Button
	var _flash_btn: Button
	var _speed1_btn: Button
	var _speed2_btn: Button
	var _one_hand_btn: Button
	var _orientation_btn: Button
	var _auto_battle_btn: Button
	var _confirm_quit_btn: Button
	var _replay_tutorial_btn: Button
	var _open := false

	func _init(state: Dictionary = {}) -> void:
		name = "SettingsPanel"
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		_state = PolishV5.normalize_settings_state(state)
		var dim := ColorRect.new()
		dim.name = "SettingsDim"
		dim.color = COL_DIM
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_STOP
		dim.gui_input.connect(_on_dim_gui_input)
		add_child(dim)
		var panel := PanelContainer.new()
		panel.name = "SettingsPanelBox"
		panel.anchor_left = 0.5
		panel.anchor_right = 0.5
		panel.anchor_top = 0.5
		panel.anchor_bottom = 0.5
		panel.offset_left = -440
		panel.offset_right = 440
		panel.offset_top = -920
		panel.offset_bottom = 920
		panel.add_theme_stylebox_override("panel", PolishV5._panel_stylebox(COL_TITLE))
		add_child(panel)
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		panel.add_child(scroll)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 16)
		scroll.add_child(vb)
		var title := PolishV5._make_label("SETTINGS", 64, COL_TITLE)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(title)

		_add_section(vb, "Sound")
		_music_slider = _add_slider_row(vb, "Music", "MusicSlider", "MusicValue")
		_music_value = vb.find_child("MusicValue", true, false) as Label
		_music_slider.value_changed.connect(func(v: float) -> void: _apply_change("music_vol", v))
		_sfx_slider = _add_slider_row(vb, "Sound FX", "SfxSlider", "SfxValue")
		_sfx_value = vb.find_child("SfxValue", true, false) as Label
		_sfx_slider.value_changed.connect(func(v: float) -> void: _apply_change("sfx_vol", v))
		_mute_btn = _add_toggle_row(vb, "MuteToggle")
		_mute_btn.toggled.connect(func(on: bool) -> void: _apply_change("muted", not on))

		_add_section(vb, "Display")
		_text_btn = _add_toggle_row(vb, "TextSizeToggle")
		_text_btn.toggled.connect(func(on: bool) -> void: _apply_change("text_size", "large" if on else "normal"))
		_one_hand_btn = _add_cycle_row(vb, "OneHandButton")
		_one_hand_btn.pressed.connect(_on_one_hand_pressed)
		_orientation_btn = _add_cycle_row(vb, "OrientationButton")
		_orientation_btn.pressed.connect(_on_orientation_pressed)

		_add_section(vb, "Gameplay")
		var speed_row := HBoxContainer.new()
		speed_row.add_theme_constant_override("separation", 12)
		vb.add_child(speed_row)
		var speed_label := PolishV5._make_label("Battle Speed", 40, Color.WHITE)
		speed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		speed_row.add_child(speed_label)
		_speed1_btn = _make_speed_button("Speed1Button", "1x")
		_speed1_btn.pressed.connect(func() -> void: _apply_change("speed", 1.0))
		speed_row.add_child(_speed1_btn)
		_speed2_btn = _make_speed_button("Speed2Button", "2x")
		_speed2_btn.pressed.connect(func() -> void: _apply_change("speed", 2.0))
		speed_row.add_child(_speed2_btn)
		_auto_battle_btn = _add_toggle_row(vb, "AutoBattleToggle")
		_auto_battle_btn.toggled.connect(func(on: bool) -> void: _apply_change("auto_battle", on))
		_confirm_quit_btn = _add_toggle_row(vb, "ConfirmQuitToggle")
		_confirm_quit_btn.toggled.connect(func(on: bool) -> void: _apply_change("confirm_quit", on))
		_replay_tutorial_btn = Button.new()
		_replay_tutorial_btn.name = "ReplayTutorialButton"
		_replay_tutorial_btn.text = "Replay Tutorial"
		PolishV5._style_button(_replay_tutorial_btn, COL_SECONDARY, 44, 144.0)
		_replay_tutorial_btn.pressed.connect(func() -> void: setting_changed.emit("replay_tutorial", true))
		vb.add_child(_replay_tutorial_btn)

		_add_section(vb, "Accessibility")
		_contrast_btn = _add_toggle_row(vb, "ContrastToggle")
		_contrast_btn.toggled.connect(func(on: bool) -> void: _apply_change("high_contrast", on))
		_flash_btn = _add_toggle_row(vb, "ReduceFlashToggle")
		_flash_btn.toggled.connect(func(on: bool) -> void: _apply_change("reduce_flash", on))

		var close_btn := Button.new()
		close_btn.name = "SettingsClose"
		close_btn.text = "Close"
		PolishV5._style_button(close_btn, COL_CLOSE, 54, BUTTON_HEIGHT)
		close_btn.pressed.connect(func() -> void:
			close()
			closed.emit())
		vb.add_child(close_btn)
		visible = false
		refresh(_state)

	func _add_section(vb: VBoxContainer, text: String) -> void:
		var l := PolishV5._make_label(text, 48, COL_GOLD)
		vb.add_child(l)

	func _on_dim_gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			close()
			closed.emit()

	func _on_one_hand_pressed() -> void:
		var cur := str(_state.get("one_hand", "off"))
		var nxt := "left" if cur == "off" else ("right" if cur == "left" else "off")
		_apply_change("one_hand", nxt)

	func _on_orientation_pressed() -> void:
		var cur := str(_state.get("orientation", "portrait"))
		var nxt := "landscape" if cur == "portrait" else ("auto" if cur == "landscape" else "portrait")
		_apply_change("orientation", nxt)

	func _add_cycle_row(vb: VBoxContainer, btn_name: String) -> Button:
		var b := Button.new()
		b.name = btn_name
		PolishV5._style_button(b, COL_SECONDARY, 44, 144.0)
		vb.add_child(b)
		return b

	func _add_slider_row(vb: VBoxContainer, label_text: String, slider_name: String, value_name: String) -> HSlider:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		vb.add_child(row)
		var lab := PolishV5._make_label(label_text, 40, Color.WHITE)
		lab.custom_minimum_size = Vector2(260, 0)
		row.add_child(lab)
		var slider := HSlider.new()
		slider.name = slider_name
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.custom_minimum_size = Vector2(0, 120)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		PolishV5._style_slider(slider)
		row.add_child(slider)
		var val := PolishV5._make_label("", 40, COL_GOLD)
		val.name = value_name
		val.custom_minimum_size = Vector2(130, 0)
		row.add_child(val)
		return slider

	func _add_toggle_row(vb: VBoxContainer, btn_name: String) -> Button:
		var b := Button.new()
		b.name = btn_name
		b.toggle_mode = true
		PolishV5._style_button(b, COL_SECONDARY, 44, 144.0)
		vb.add_child(b)
		return b

	func _make_speed_button(btn_name: String, text: String) -> Button:
		var b := Button.new()
		b.name = btn_name
		b.text = text
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(210, 144)
		PolishV5._style_button(b, COL_SECONDARY, 48, 144.0)
		return b

	func open() -> void:
		_open = true
		visible = true

	func close() -> void:
		_open = false
		visible = false

	func is_open() -> bool:
		return _open

	func get_state() -> Dictionary:
		return _state.duplicate()

	## Syncs every control from `state` without emitting setting_changed.
	func refresh(state: Dictionary) -> void:
		_state = PolishV5.normalize_settings_state(state)
		_music_slider.set_value_no_signal(float(_state["music_vol"]))
		_sfx_slider.set_value_no_signal(float(_state["sfx_vol"]))
		_music_value.text = "%d%%" % int(round(float(_state["music_vol"]) * 100.0))
		_sfx_value.text = "%d%%" % int(round(float(_state["sfx_vol"]) * 100.0))
		_set_toggle(_mute_btn, not bool(_state["muted"]), "Sound: ON" if not bool(_state["muted"]) else "Sound: OFF")
		_set_toggle(_contrast_btn, bool(_state["high_contrast"]), "High Contrast: ON" if bool(_state["high_contrast"]) else "High Contrast: OFF")
		_set_toggle(_text_btn, str(_state["text_size"]) == "large", "Text Size: Large" if str(_state["text_size"]) == "large" else "Text Size: Normal")
		_set_toggle(_flash_btn, bool(_state["reduce_flash"]), "Reduce Flash: ON" if bool(_state["reduce_flash"]) else "Reduce Flash: OFF")
		_set_toggle(_speed1_btn, float(_state["speed"]) < 1.5, "1x")
		_set_toggle(_speed2_btn, float(_state["speed"]) >= 1.5, "2x")
		_set_toggle(_auto_battle_btn, bool(_state["auto_battle"]), "Auto-Battle: ON" if bool(_state["auto_battle"]) else "Auto-Battle: OFF")
		_set_toggle(_confirm_quit_btn, bool(_state["confirm_quit"]), "Confirm Before Quit: ON" if bool(_state["confirm_quit"]) else "Confirm Before Quit: OFF")
		var oh := str(_state["one_hand"])
		_one_hand_btn.text = "One-Hand: Left" if oh == "left" else ("One-Hand: Right" if oh == "right" else "One-Hand: Off")
		PolishV5._style_button(_one_hand_btn, COL_PRIMARY if oh != "off" else COL_SECONDARY, 44, 144.0)
		var ori := str(_state["orientation"])
		_orientation_btn.text = "Orientation: Landscape" if ori == "landscape" else ("Orientation: Auto" if ori == "auto" else "Orientation: Portrait")
		PolishV5._style_button(_orientation_btn, COL_SECONDARY, 44, 144.0)
		_replay_tutorial_btn.text = "Replay Tutorial"
		PolishV5._style_button(_replay_tutorial_btn, COL_SECONDARY, 44, 144.0)

	func _set_toggle(b: Button, on: bool, text: String) -> void:
		b.set_pressed_no_signal(on)
		b.text = text
		var font_size := 48 if b.name in ["Speed1Button", "Speed2Button"] else 44
		PolishV5._style_button(b, COL_PRIMARY if on else COL_SECONDARY, font_size, 144.0)

	func _apply_change(key: String, value: Variant) -> void:
		_state[key] = value
		_state = PolishV5.normalize_settings_state(_state)
		refresh(_state)
		setting_changed.emit(key, _state[key])


## Builds a SettingsPanel under `parent` (battle CanvasLayer) and
## returns it, hidden. `state` is a merged settings dict (see
## merge_settings_state). `callbacks` may carry "setting_changed"
## (Callable(key, value)) and "closed" (Callable()).
static func build_settings_panel(parent: Node, state: Dictionary = {}, callbacks: Dictionary = {}) -> SettingsPanel:
	var panel := SettingsPanel.new(state)
	if parent != null:
		parent.add_child(panel)
	if callbacks.get("setting_changed") is Callable:
		panel.setting_changed.connect(callbacks["setting_changed"])
	if callbacks.get("closed") is Callable:
		panel.closed.connect(callbacks["closed"])
	return panel


# ===========================================================================
# 7. BACK-BUTTON ROUTING
# ===========================================================================

## Pure mapping from the topmost UI context to the back-button action:
##   battle   -> open_pause   (back pauses mid-battle)
##   pause    -> close_panel  (back resumes)
##   settings -> close_panel  (back returns to pause/title beneath)
##   shop     -> close_panel
##   map      -> close_panel  (returns to title or result panel beneath)
##   hero     -> close_panel  (bonus context beyond the v5 spec set)
##   story    -> close_panel  (dismiss the story overlay, stay in flow)
##   result   -> go_title     (bonus: victory/defeat panel backs to title)
##   title    -> ignore       (root screen; coordinator may allow quit)
##   anything else -> ignore
## Context names are case/whitespace tolerant. Coordinator hookup:
## NOTIFICATION_WM_GO_BACK_REQUEST + ui_cancel, see header map §7.
static func back_action(context: String) -> String:
	match context.strip_edges().to_lower():
		"battle":
			return ACTION_OPEN_PAUSE
		"pause", "settings", "shop", "map", "hero", "story", "quests", "modes", "custom", "levelup", "tutorial":
			return ACTION_CLOSE_PANEL
		"result":
			return ACTION_GO_TITLE
		_:
			return ACTION_IGNORE


## Derives the topmost context from visibility flags, in stacking order
## settings > pause > tutorial > quests/modes/custom/levelup > shop >
## hero > map > result > story > title > battle. Flags (all optional
## bools): settings_open, pause_open, tutorial_open, quest_open,
## modes_open, custom_open, levelup_open, shop_open, hero_open,
## map_open, result_open, story_open, title_open, in_battle. With
## nothing open: "battle" if in_battle else "title".
static func context_from_visibility(flags: Dictionary) -> String:
	if bool(flags.get("settings_open", false)):
		return "settings"
	if bool(flags.get("pause_open", false)):
		return "pause"
	if bool(flags.get("tutorial_open", false)):
		return "tutorial"
	if bool(flags.get("quest_open", false)):
		return "quests"
	if bool(flags.get("modes_open", false)):
		return "modes"
	if bool(flags.get("custom_open", false)):
		return "custom"
	if bool(flags.get("levelup_open", false)):
		return "levelup"
	if bool(flags.get("shop_open", false)):
		return "shop"
	if bool(flags.get("hero_open", false)):
		return "hero"
	if bool(flags.get("map_open", false)):
		return "map"
	if bool(flags.get("result_open", false)):
		return "result"
	if bool(flags.get("story_open", false)):
		return "story"
	if bool(flags.get("title_open", false)):
		return "title"
	return "battle" if bool(flags.get("in_battle", false)) else "title"


# ===========================================================================
# Shared styling helpers (shop_screen.gd / battle.gd _style_btn style)
# ===========================================================================

static func _make_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func _panel_stylebox(border_color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_PANEL
	sb.set_corner_radius_all(14)
	sb.border_color = border_color
	sb.set_border_width_all(3)
	sb.shadow_size = 10
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = 36
	sb.content_margin_right = 36
	sb.content_margin_top = 32
	sb.content_margin_bottom = 32
	return sb


## battle.gd _style_btn equivalent: 14px corners, shadow, disabled dim,
## hover/pressed lightened, big minimum height.
static func _style_button(b: Button, bg: Color, font_size: int, min_height: float = TOUCH_HEIGHT) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(14)
	sb.content_margin_top = 28
	sb.content_margin_bottom = 28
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
	if b.custom_minimum_size.y < min_height:
		b.custom_minimum_size.y = min_height


static func _style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.08, 0.08, 0.1, 0.9)
	track.set_corner_radius_all(8)
	track.content_margin_top = 14
	track.content_margin_bottom = 14
	slider.add_theme_stylebox_override("slider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = COL_PRIMARY
	fill.set_corner_radius_all(8)
	fill.content_margin_top = 14
	fill.content_margin_bottom = 14
	slider.add_theme_stylebox_override("grabber_area", fill)
	var fill_hi := fill.duplicate() as StyleBoxFlat
	fill_hi.bg_color = COL_TITLE
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hi)


static func _kill_meta_tween(node: Node) -> void:
	if node.has_meta(_META_TWEEN):
		var old: Variant = node.get_meta(_META_TWEEN)
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
		node.remove_meta(_META_TWEEN)
