extends SceneTree

# Preload (not the global class name) so the test runs even before the
# project regenerates its global script class cache (test_logic.gd style).
const Polish := preload("polish_v5.gd")

## Headless tests for Ember Quest v5 polish (polish_v5.gd): combo
## tracker increments/reset/milestones, low-HP thresholds + heartbeat
## monotonicity, crit pop values, back_action mapping, settings state
## normalization, and UI smoke tests for banner / vignette / combo
## label / pause menu / settings panel.
## Run:  godot --headless -s res://test_v5_polish.gd
##   e.g. ../godot-toolchain/Godot_v4.7-stable_linux.x86_64 --headless -s test_v5_polish.gd
## Exits 0 when all checks pass, 1 otherwise.

var _passed := 0
var _failed := 0


func _init() -> void:
	# Deferred so the SceneTree is initialized: banner tweens, tree
	# pausing and slider signals only behave once nodes are in the tree
	# (test_v4_progression.gd needs no deferral — its UI tests never
	# enter the tree). The check/check_eq/quit harness is identical.
	_run.call_deferred()


func _run() -> void:
	_test_combo_tracker()
	_test_low_hp()
	_test_heartbeat()
	_test_crit_pop()
	_test_back_action()
	_test_context_from_visibility()
	_test_settings_state()
	_test_banner_ui()
	_test_vignette_ui()
	_test_combo_label_ui()
	_test_pause_menu_ui()
	_test_settings_panel_ui()
	print("TEST_V5_POLISH: %d passed, %d failed" % [_passed, _failed])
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


func check_approx(actual: float, expected: float, name: String) -> void:
	check(absf(actual - expected) < 0.0001, "%s (expected %f, got %f)" % [name, expected, actual])


func _find_named(root_node: Node, node_name: String) -> Node:
	if root_node.name == node_name:
		return root_node
	for child in root_node.get_children():
		var found := _find_named(child, node_name)
		if found != null:
			return found
	return null


# ---------------------------------------------------------------------------
func _test_combo_tracker() -> void:
	var t = Polish.ComboTracker.new()
	check_eq(t.count, 0, "combo: starts at 0")
	check_eq(t.combo_text(), "", "combo: no text at 0")
	check(not t.is_displayed(), "combo: hidden at 0")

	check_eq(t.register_hit(false), 1, "combo: hit -> 1")
	check_eq(t.combo_text(), "", "combo: still hidden at x1 (display from x2)")
	check_eq(t.register_hit(false), 2, "combo: hit -> 2")
	check_eq(t.combo_text(), "x2 COMBO", "combo: text at x2")
	check_eq(t.register_hit(false), 3, "combo: hit -> 3")
	check_eq(t.combo_text(), "x3 COMBO", "combo: text at x3")

	# Crit adds the bonus: 3 + 1 + 1 = 5, crossing RAMPAGE.
	check_eq(t.register_hit(true), 5, "combo: crit counts double (3 -> 5)")
	check_eq(t.crit_hits, 1, "combo: crit hit recorded")
	check_eq(t.combo_text(), "x5 COMBO · RAMPAGE", "combo: RAMPAGE text at x5")
	check_eq(t.consume_milestone(), "RAMPAGE", "combo: milestone pending at x5")
	check_eq(t.consume_milestone(), "", "combo: milestone consumed once")
	check_eq(Polish.ComboTracker.milestone_for(4), "", "combo: no milestone at 4")
	check_eq(Polish.ComboTracker.milestone_for(5), "RAMPAGE", "combo: milestone_for 5")
	check_eq(Polish.ComboTracker.milestone_for(9), "RAMPAGE", "combo: milestone_for 9 still RAMPAGE")
	check_eq(Polish.ComboTracker.milestone_for(10), "UNSTOPPABLE", "combo: milestone_for 10")

	# Milestone signal fires exactly on crossing.
	var heard: Array = []
	t.milestone_reached.connect(func(word: String) -> void: heard.append(word))
	for i in 5:
		t.register_hit(false)
	check_eq(t.count, 10, "combo: 5 more hits -> 10")
	check_eq(t.combo_text(), "x10 COMBO · UNSTOPPABLE", "combo: UNSTOPPABLE text at x10")
	check_eq(heard, ["UNSTOPPABLE"], "combo: signal fired once at x10 crossing")
	check_eq(t.consume_milestone(), "UNSTOPPABLE", "combo: UNSTOPPABLE pending")
	check_eq(t.best, 10, "combo: best tracks peak")

	# Reset on miss/enemy turn; best survives, chain restarts clean.
	t.register_miss_or_enemy_turn()
	check_eq(t.count, 0, "combo: enemy turn resets count")
	check_eq(t.combo_text(), "", "combo: text cleared on reset")
	check_eq(t.best, 10, "combo: best preserved across reset")
	check_eq(t.consume_milestone(), "", "combo: no pending milestone after reset")
	t.register_hit(false)
	t.register_hit(false)
	check_eq(t.combo_text(), "x2 COMBO", "combo: chain rebuilds after reset")
	check_eq(t.best, 10, "combo: best not lowered by new chain")

	# reset_all clears best too (battle start).
	t.reset_all()
	check_eq(t.count, 0, "combo: reset_all clears count")
	check_eq(t.best, 0, "combo: reset_all clears best")

	# Milestone re-arms after a reset.
	for i in 5:
		t.register_hit(false)
	check_eq(t.consume_milestone(), "RAMPAGE", "combo: milestone re-arms after reset")


func _test_low_hp() -> void:
	var st: Dictionary = Polish.low_hp_state(1.0)
	check(not bool(st["active"]), "lowhp: inactive at full HP")
	check_approx(float(st["intensity"]), 0.0, "lowhp: intensity 0 at full HP")

	st = Polish.low_hp_state(0.30)
	check(not bool(st["active"]), "lowhp: inactive at exactly 30% (active is <30%)")
	check_approx(float(st["intensity"]), 0.0, "lowhp: intensity 0 at threshold")

	st = Polish.low_hp_state(0.299)
	check(bool(st["active"]), "lowhp: active just under 30%")
	check(float(st["intensity"]) > 0.0, "lowhp: intensity positive under threshold")

	st = Polish.low_hp_state(0.15)
	check(bool(st["active"]), "lowhp: active at 15%")
	check_approx(float(st["intensity"]), 0.5, "lowhp: intensity 0.5 at 15%")

	st = Polish.low_hp_state(0.0)
	check(bool(st["active"]), "lowhp: active at 0%")
	check_approx(float(st["intensity"]), 1.0, "lowhp: intensity 1 at 0%")

	# Intensity rises monotonically as HP falls.
	var prev := -1.0
	var monotonic := true
	for frac in [0.29, 0.25, 0.2, 0.15, 0.1, 0.05, 0.0]:
		var inten := float(Polish.low_hp_state(frac)["intensity"])
		if inten < prev:
			monotonic = false
		prev = inten
	check(monotonic, "lowhp: intensity monotonic as HP drops")

	# Out-of-range fractions clamp instead of misbehaving.
	check(not bool(Polish.low_hp_state(1.5)["active"]), "lowhp: frac >1 clamps to healthy")
	check_approx(float(Polish.low_hp_state(-0.5)["intensity"]), 1.0, "lowhp: frac <0 clamps to max intensity")

	# Pulse alpha: 0 when healthy, bounded when active, steady reduced.
	check_approx(Polish.pulse_alpha(0.8, 1.23), 0.0, "lowhp: pulse alpha 0 when healthy")
	var a1 := Polish.pulse_alpha(0.1, 0.0)
	var a2 := Polish.pulse_alpha(0.1, 0.37)
	check(a1 >= 0.0 and a1 <= 0.85 and a2 >= 0.0 and a2 <= 0.85, "lowhp: pulse alpha within 0..0.85")
	check(absf(a1 - a2) > 0.001, "lowhp: pulse alpha varies with time")
	check_approx(Polish.pulse_alpha(0.1, 0.0, true), Polish.pulse_alpha(0.1, 5.0, true), "lowhp: reduce_flash pulse is steady")
	check(Polish.pulse_alpha(0.05, 0.0, true) > Polish.pulse_alpha(0.25, 0.0, true), "lowhp: steady alpha stronger at lower HP")


func _test_heartbeat() -> void:
	check_approx(Polish.heartbeat_interval(1.0), 0.0, "heartbeat: silent at full HP")
	check_approx(Polish.heartbeat_interval(0.30), 0.0, "heartbeat: silent at threshold")
	check_approx(Polish.heartbeat_interval(0.0), Polish.HEARTBEAT_INTERVAL_FAST, "heartbeat: fastest at 0%")
	check(Polish.heartbeat_interval(0.29) <= Polish.HEARTBEAT_INTERVAL_SLOW, "heartbeat: near-threshold within slow bound")
	check(Polish.heartbeat_interval(0.29) > Polish.heartbeat_interval(0.15), "heartbeat: faster at 15% than 29%")
	check(Polish.heartbeat_interval(0.15) > Polish.heartbeat_interval(0.05), "heartbeat: faster at 5% than 15%")

	# Strictly monotonic: interval grows with HP fraction.
	var prev := -1.0
	var monotonic := true
	for frac in [0.0, 0.05, 0.1, 0.15, 0.2, 0.25, 0.29]:
		var iv := Polish.heartbeat_interval(frac)
		if iv <= prev:
			monotonic = false
		prev = iv
	check(monotonic, "heartbeat: interval strictly monotonic in HP frac")

	# Volume hook: silent when healthy, louder as HP drops.
	check_approx(Polish.heartbeat_volume_db(0.9), -80.0, "heartbeat: volume silent when healthy")
	check(Polish.heartbeat_volume_db(0.05) > Polish.heartbeat_volume_db(0.25), "heartbeat: louder at lower HP")
	check_eq(Polish.HEARTBEAT_SFX, "hero_hurt", "heartbeat: reuses hero_hurt sfx")


func _test_crit_pop() -> void:
	check_approx(Polish.crit_pop_scale(true), 1.45, "crit: crit pop scale 1.45")
	check_approx(Polish.crit_pop_scale(false), 1.18, "crit: normal pop scale 1.18 (v4 peak)")
	check(Polish.crit_pop_scale(true) > Polish.crit_pop_scale(false), "crit: crit pops bigger than normal")
	check_eq(Polish.damage_color(true), Color(1.0, 0.8, 0.2), "crit: crit color is v4 strike gold")
	check_eq(Polish.damage_color(false), Color.WHITE, "crit: normal color white")
	check_eq(Polish.CRIT_GOLD, Color(1.0, 0.8, 0.2), "crit: CRIT_GOLD matches battle.gd strike crit")
	check_eq(Polish.damage_font_size(true), 128, "crit: crit font 128 (v4 big)")
	check_eq(Polish.damage_font_size(false), 96, "crit: normal font 96 (v4)")
	check_eq(Polish.damage_text(42, true), "CRITICAL 42", "crit: crit text")
	check_eq(Polish.damage_text(42, false), "42", "crit: normal text")

	# style_damage_label applies the v4 floater look and reports peak.
	var l := Label3D.new()
	var peak := Polish.style_damage_label(l, true)
	check_approx(peak, 1.45, "crit: style returns crit peak")
	check_eq(l.font_size, 128, "crit: style sets crit font size")
	check_eq(l.modulate, Color(1.0, 0.8, 0.2), "crit: style sets gold")
	peak = Polish.style_damage_label(l, false)
	check_approx(peak, 1.18, "crit: style returns normal peak")
	check_eq(l.font_size, 96, "crit: style sets normal font size")
	check_eq(l.modulate, Color.WHITE, "crit: style sets white")
	l.free()


func _test_back_action() -> void:
	check_eq(Polish.back_action("battle"), "open_pause", "back: battle -> open_pause")
	check_eq(Polish.back_action("pause"), "close_panel", "back: pause -> close_panel (resume)")
	check_eq(Polish.back_action("settings"), "close_panel", "back: settings -> close_panel")
	check_eq(Polish.back_action("shop"), "close_panel", "back: shop -> close_panel")
	check_eq(Polish.back_action("map"), "close_panel", "back: map -> close_panel")
	check_eq(Polish.back_action("story"), "close_panel", "back: story -> close_panel")
	check_eq(Polish.back_action("title"), "ignore", "back: title -> ignore (root)")
	check_eq(Polish.back_action("hero"), "close_panel", "back: hero -> close_panel (bonus context)")
	check_eq(Polish.back_action("result"), "go_title", "back: result -> go_title (bonus context)")
	check_eq(Polish.back_action(""), "ignore", "back: empty context -> ignore")
	check_eq(Polish.back_action("nonsense"), "ignore", "back: unknown context -> ignore")
	check_eq(Polish.back_action("  BATTLE "), "open_pause", "back: case/whitespace tolerant")
	check_eq(Polish.back_action("Settings"), "close_panel", "back: capitalized context works")


func _test_context_from_visibility() -> void:
	check_eq(Polish.context_from_visibility({}), "title", "context: nothing open, not in battle -> title")
	check_eq(Polish.context_from_visibility({"in_battle": true}), "battle", "context: in battle, nothing open -> battle")
	check_eq(Polish.context_from_visibility({"title_open": true}), "title", "context: title open -> title")
	check_eq(Polish.context_from_visibility({"in_battle": true, "pause_open": true}), "pause", "context: pause over battle")
	check_eq(Polish.context_from_visibility({"pause_open": true, "settings_open": true}), "settings", "context: settings above pause")
	check_eq(Polish.context_from_visibility({"shop_open": true, "map_open": true}), "shop", "context: shop above map")
	check_eq(Polish.context_from_visibility({"map_open": true, "title_open": true}), "map", "context: map above title")
	check_eq(Polish.context_from_visibility({"story_open": true, "in_battle": true}), "story", "context: story overlay over battle")
	check_eq(Polish.context_from_visibility({"result_open": true, "in_battle": true}), "result", "context: result over battle")
	# End-to-end: visibility -> context -> action.
	check_eq(Polish.back_action(Polish.context_from_visibility({"in_battle": true})), "open_pause", "context: battle back opens pause")
	check_eq(Polish.back_action(Polish.context_from_visibility({"in_battle": true, "pause_open": true})), "close_panel", "context: paused back resumes")
	check_eq(Polish.back_action(Polish.context_from_visibility({"title_open": true, "shop_open": true})), "close_panel", "context: shop-from-title back closes shop")


func _test_settings_state() -> void:
	var d := Polish.default_settings_state()
	check_eq(d["muted"], false, "settings: default unmuted")
	check_approx(float(d["music_vol"]), 0.8, "settings: default music 0.8 (battle.gd)")
	check_approx(float(d["sfx_vol"]), 0.9, "settings: default sfx 0.9 (battle.gd)")
	check_approx(float(d["speed"]), 1.0, "settings: default speed 1x")
	check_eq(d["text_size"], "normal", "settings: default text normal")

	var n := Polish.normalize_settings_state({"music_vol": 1.7, "sfx_vol": -0.2, "speed": 1.8, "text_size": "huge", "muted": true})
	check_approx(float(n["music_vol"]), 1.0, "settings: music clamps to 1")
	check_approx(float(n["sfx_vol"]), 0.0, "settings: sfx clamps to 0")
	check_approx(float(n["speed"]), 2.0, "settings: speed 1.8 snaps to 2x")
	check_eq(n["text_size"], "normal", "settings: invalid text_size -> normal")
	check_eq(n["muted"], true, "settings: muted coerced")
	check_approx(float(Polish.normalize_settings_state({"speed": 1.2})["speed"]), 1.0, "settings: speed 1.2 snaps to 1x")
	check_eq(Polish.normalize_settings_state({"text_size": "large"})["text_size"], "large", "settings: large text kept")
	check_eq(Polish.normalize_settings_state({})["high_contrast"], false, "settings: missing keys default")

	# Merge the two save-file dicts; split returns them key-exact.
	var merged := Polish.merge_settings_state(
		{"muted": true, "speed": 2.0, "music_vol": 0.5, "sfx_vol": 0.25},
		{"high_contrast": true, "text_size": "large", "reduce_flash": true})
	check_eq(merged["muted"], true, "settings: merge keeps battle muted")
	check_eq(merged["high_contrast"], true, "settings: merge keeps a11y contrast")
	check_eq(merged["text_size"], "large", "settings: merge keeps a11y text")
	var split := Polish.split_settings_state(merged)
	check_eq(split["battle"], {"muted": true, "speed": 2.0, "music_vol": 0.5, "sfx_vol": 0.25, "one_hand": "off", "orientation": "portrait", "auto_battle": false, "confirm_quit": false}, "settings: split battle dict key-exact (v6 keys)")
	check_eq(split["accessibility"], {"high_contrast": true, "text_size": "large", "reduce_flash": true}, "settings: split a11y dict key-exact")


# ---------------------------------------------------------------------------
# UI smoke tests
# ---------------------------------------------------------------------------

func _test_banner_ui() -> void:
	var host := Control.new()
	root.add_child(host)
	var banner = Polish.build_area_banner(host, "Ashen Glade", "a quiet forest")
	check(banner is Control, "banner: builder returns a Control")
	check_eq((_find_named(banner, "AreaBannerTitle") as Label).text, "Ashen Glade", "banner: area name shown")
	check_eq((_find_named(banner, "AreaBannerSubtitle") as Label).text, "a quiet forest", "banner: subtitle shown")
	check(not banner.visible, "banner: hidden before play")
	var tw: Tween = banner.play()
	check(tw != null, "banner: play returns a Tween in tree")
	check(banner.visible, "banner: visible during play")
	check(banner.is_playing(), "banner: is_playing during play")
	banner.dismiss()
	check(not banner.visible, "banner: dismiss hides")
	check(not banner.is_playing(), "banner: not playing after dismiss")

	# Reduce-flash variant: fade only — offsets stay at rest during play.
	var rf = Polish.build_area_banner(host, "Frostfall Hollow", "", true)
	rf.play()
	check_approx(rf.offset_top, -100.0, "banner: reduce-flash does not slide (offset at rest)")
	check(not (_find_named(rf, "AreaBannerSubtitle") as Label).visible, "banner: empty subtitle hidden")
	rf.dismiss()
	# Normal variant starts slid up.
	banner.play()
	check(banner.offset_top < -100.0, "banner: normal play starts slid up")
	banner.dismiss()
	host.free()


func _test_vignette_ui() -> void:
	var host := Control.new()
	root.add_child(host)
	var vig = Polish.build_low_hp_vignette(host)
	check(vig is TextureRect, "vignette: builder returns a TextureRect")
	check(vig.texture is GradientTexture2D, "vignette: radial gradient texture (shader-less)")
	check_approx(vig.modulate.a, 0.0, "vignette: starts transparent")
	var st: Dictionary = vig.set_hp_frac(0.8)
	check(not bool(st["active"]), "vignette: inactive state at 80%")
	check_approx(vig.modulate.a, 0.0, "vignette: transparent at 80%")
	st = vig.set_hp_frac(0.1)
	check(bool(st["active"]), "vignette: active state at 10%")
	check(vig.modulate.a > 0.0, "vignette: visible at 10%")
	vig.clear()
	check_approx(vig.modulate.a, 0.0, "vignette: clear() hides")
	host.free()


func _test_combo_label_ui() -> void:
	var host := Control.new()
	root.add_child(host)
	var tracker = Polish.ComboTracker.new()
	var label = Polish.build_combo_label(host, tracker)
	check(label is Label, "combo UI: builder returns a Label")
	check_eq(label.text, "", "combo UI: empty at x0")
	tracker.register_hit(false)
	label.refresh_from_tracker(false)
	check_eq(label.text, "", "combo UI: hidden at x1")
	tracker.register_hit(false)
	label.refresh_from_tracker(false)
	check_eq(label.text, "x2 COMBO", "combo UI: shows x2")
	check_approx(label.modulate.a, 1.0, "combo UI: opaque when shown")
	tracker.register_hit(true)
	label.refresh_from_tracker(true)
	check_eq(label.text, "x4 COMBO", "combo UI: crit double-counts to x4")
	tracker.register_miss_or_enemy_turn()
	label.refresh_from_tracker(false)
	check_eq(label.text, "", "combo UI: cleared on reset")
	check_approx(label.modulate.a, 0.0, "combo UI: transparent on reset")
	host.free()


func _test_pause_menu_ui() -> void:
	var host := Control.new()
	root.add_child(host)
	var events: Array = []
	var menu = Polish.build_pause_menu(host, {
		"resume": func() -> void: events.append("resume"),
		"settings": func() -> void: events.append("settings"),
		"quit_to_map": func() -> void: events.append("quit"),
	})
	check(menu is Control, "pause UI: builder returns a Control")
	check_eq(menu.process_mode, Node.PROCESS_MODE_ALWAYS, "pause UI: root process_mode ALWAYS")
	check(not menu.visible, "pause UI: hidden before open")
	check(not menu.is_open(), "pause UI: is_open false before open")
	var resume_btn := _find_named(menu, "PauseResume") as Button
	var settings_btn := _find_named(menu, "PauseSettings") as Button
	var quit_btn := _find_named(menu, "PauseQuit") as Button
	check(resume_btn != null and settings_btn != null and quit_btn != null, "pause UI: Resume/Settings/Quit buttons exist")
	check(resume_btn.custom_minimum_size.y >= 150.0, "pause UI: big touch targets")

	menu.open()
	check(menu.visible and menu.is_open(), "pause UI: open shows menu")
	check(paused, "pause UI: open pauses the tree")
	settings_btn.pressed.emit()
	check_eq(events, ["settings"], "pause UI: Settings fires callback")
	check(paused, "pause UI: Settings keeps tree paused (panel opens above)")
	check(menu.is_open(), "pause UI: menu stays open under settings")
	resume_btn.pressed.emit()
	check_eq(events, ["settings", "resume"], "pause UI: Resume fires callback")
	check(not paused, "pause UI: Resume unpauses")
	check(not menu.visible, "pause UI: Resume hides menu")

	menu.open()
	quit_btn.pressed.emit()
	check_eq(events, ["settings", "resume", "quit"], "pause UI: Quit fires callback")
	check(not paused, "pause UI: Quit unpauses before coordinator navigates")
	check(not menu.is_open(), "pause UI: Quit closes menu")
	host.free()


func _test_settings_panel_ui() -> void:
	var host := Control.new()
	root.add_child(host)
	var changes: Array = []
	var closed_count := [0]
	var panel = Polish.build_settings_panel(host,
		Polish.merge_settings_state({"music_vol": 0.5, "speed": 2.0}, {"reduce_flash": true}),
		{
			"setting_changed": func(key: String, value: Variant) -> void: changes.append([key, value]),
			"closed": func() -> void: closed_count[0] += 1,
		})
	check(panel is Control, "settings UI: builder returns a Control")
	check_eq(panel.process_mode, Node.PROCESS_MODE_ALWAYS, "settings UI: root process_mode ALWAYS (works from pause)")
	check(not panel.visible, "settings UI: hidden before open")

	var music := _find_named(panel, "MusicSlider") as HSlider
	var sfx := _find_named(panel, "SfxSlider") as HSlider
	var mute_btn := _find_named(panel, "MuteToggle") as Button
	var contrast_btn := _find_named(panel, "ContrastToggle") as Button
	var text_btn := _find_named(panel, "TextSizeToggle") as Button
	var flash_btn := _find_named(panel, "ReduceFlashToggle") as Button
	var speed1 := _find_named(panel, "Speed1Button") as Button
	var speed2 := _find_named(panel, "Speed2Button") as Button
	check(music != null and sfx != null, "settings UI: music/sfx sliders exist")
	check(mute_btn != null and contrast_btn != null and text_btn != null and flash_btn != null, "settings UI: mute + a11y toggles exist")
	check(speed1 != null and speed2 != null, "settings UI: speed 1x/2x buttons exist")
	check_approx(music.value, 0.5, "settings UI: music slider seeded from state")
	check(flash_btn.button_pressed, "settings UI: reduce_flash toggle seeded ON")
	check(flash_btn.text.contains("ON"), "settings UI: reduce_flash label shows ON")
	check(speed2.button_pressed and not speed1.button_pressed, "settings UI: 2x selected from state")
	check_eq(changes, [], "settings UI: seeding emits nothing")

	panel.open()
	check(panel.visible and panel.is_open(), "settings UI: open shows panel")

	# Slider change emits (key, value) and updates state + % label.
	music.value = 0.75
	check_eq(changes.size(), 1, "settings UI: slider change emits once")
	check_eq(changes[0][0], "music_vol", "settings UI: slider emits music_vol key")
	check_approx(float(changes[0][1]), 0.75, "settings UI: slider emits new value")
	check_eq((_find_named(panel, "MusicValue") as Label).text, "75%", "settings UI: percent label updates")
	check_approx(float(panel.get_state()["music_vol"]), 0.75, "settings UI: state tracks slider")

	# Toggles emit accessibility.gd keys.
	contrast_btn.button_pressed = true
	check_eq(changes[-1][0], "high_contrast", "settings UI: contrast emits high_contrast")
	check_eq(changes[-1][1], true, "settings UI: contrast emits true")
	text_btn.button_pressed = true
	check_eq(changes[-1], ["text_size", "large"], "settings UI: text toggle emits large")
	mute_btn.button_pressed = false
	check_eq(changes[-1], ["muted", true], "settings UI: Sound OFF emits muted=true")
	check(mute_btn.text.contains("OFF"), "settings UI: mute label shows OFF")

	# Speed buttons emit snapped speeds and move selection.
	speed1.pressed.emit()
	check_eq(changes[-1][0], "speed", "settings UI: speed emits speed key")
	check_approx(float(changes[-1][1]), 1.0, "settings UI: 1x emits 1.0")
	check(speed1.button_pressed and not speed2.button_pressed, "settings UI: selection moves to 1x")

	# refresh() syncs without emitting.
	var before := changes.size()
	panel.refresh(Polish.default_settings_state())
	check_eq(changes.size(), before, "settings UI: refresh emits nothing")
	check_approx(music.value, 0.8, "settings UI: refresh resets music slider")
	check(not flash_btn.button_pressed, "settings UI: refresh resets flash toggle")

	# Close hides and emits closed.
	(_find_named(panel, "SettingsClose") as Button).pressed.emit()
	check_eq(closed_count[0], 1, "settings UI: Close emits closed")
	check(not panel.visible and not panel.is_open(), "settings UI: Close hides panel")
	host.free()
