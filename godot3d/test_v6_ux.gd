extends SceneTree
## v6 UX tests: button sizes in the live scene tree, tutorial flow,
## intent/preview math, contrast, one-hand + settings wiring.
## Run: godot --headless --path . -s test_v6_ux.gd

var _passed := 0
var _failed := 0
var battle: Node
var frame := 0
var phase := 0


func _initialize() -> void:
	Engine.time_scale = 4.0
	var scene: PackedScene = load("res://main.tscn")
	battle = scene.instantiate()
	root.add_child(battle)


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


func _process(_delta: float) -> bool:
	frame += 1
	match phase:
		0:
			if frame >= 20:
				_test_pure()
				battle.call("_begin_from_title")
				phase = 1
				frame = 0
		1:
			if frame >= 60:
				_test_scene_ui()
				_test_tutorial_flow()
				print("TEST_V6_UX: %d passed, %d failed" % [_passed, _failed])
				quit(1 if _failed > 0 else 0)
				return true
	return false


func _test_pure() -> void:
	# Contrast: white text on every battle color must clear WCAG AA large (3:1).
	for key in UxV6.BATTLE_COLORS:
		var ratio := UxV6.contrast_ratio(Color.WHITE, UxV6.BATTLE_COLORS[key])
		check(ratio >= 3.0, "contrast: %s white-on-color %.2f >= 3.0" % [key, ratio])
	# Damage preview mirrors logic math.
	var hero := {"attack": 18, "defense": 5, "weapon": "", "hp": 50, "max_hp": 100, "potions": 2}
	var enemy := {"defense": 3, "attack": 10, "hp": 40, "max_hp": 40, "is_boss": false, "enraged": false}
	var pv := UxV6.damage_preview("attack", hero, enemy, 0.1, 0, 0)
	check_eq(int(pv["base"]), 15, "preview: attack base 18-3=15")
	check_eq(int(pv["crit"]), 22, "preview: attack crit floor(15*1.5)=22")
	var pvq := UxV6.damage_preview("quick", hero, enemy, 0.1, 0, 0)
	check_eq(int(pvq["base"]), 27, "preview: quick 15*1.8=27")
	var pvf := UxV6.damage_preview("fireburst", hero, enemy, 0.1, 0, 0)
	check_eq(int(pvf["base"]), 21, "preview: fireburst 15*1.4=21")
	var pvc := UxV6.damage_preview("attack", hero, enemy, 0.1, 1, 0)
	check_eq(int(pvc["base"]), 11, "preview: chill 15*0.75=11")
	var pvp := UxV6.damage_preview("potion", hero, enemy, 0.1, 0, 0)
	check_eq(int(pvp["base"]), 35, "preview: potion heals 35")
	# Intent telegraphs.
	var boss := {"defense": 4, "attack": 20, "hp": 90, "max_hp": 100, "is_boss": true, "enraged": false, "name": "Frost Warden", "id": "boss"}
	var intent := UxV6.enemy_intent(boss, hero, 2, 0)
	check_eq(int(intent["severity"]), 2, "intent: nova next turn severity 2")
	check(String(intent["text"]).contains("Charging"), "intent: nova text charges")
	check_eq(int(intent["expected_damage"]), 30, "intent: nova expected (20-5)*2=30")
	var intent2 := UxV6.enemy_intent(enemy, hero, 0, 0)
	check_eq(int(intent2["severity"]), 0, "intent: normal strike severity 0")
	check_eq(int(intent2["expected_damage"]), 5, "intent: strike 10-5=5")
	var enraged := boss.duplicate()
	enraged["enraged"] = true
	var intent3 := UxV6.enemy_intent(enraged, hero, 0, 0)
	check(String(intent3["text"]).contains("ENRAGED"), "intent: enraged text")
	# Status chips.
	var chips := UxV6.status_chips(3, 1, 0, false, true)
	check_eq(chips.size(), 3, "chips: burn+chill+nova = 3")
	# Auto-battle rules.
	check_eq(UxV6.auto_action(20, 100, 1, true), "potion", "auto: low HP drinks potion")
	check_eq(UxV6.auto_action(90, 100, 1, true), "fireburst", "auto: healthy uses fireburst")
	check_eq(UxV6.auto_action(90, 100, 1, false), "attack", "auto: falls back to attack")
	check_eq(UxV6.auto_action(20, 100, 0, false), "attack", "auto: no potions attacks")
	# Settings normalize.
	var ux := UxV6.normalize_ux_settings({"one_hand": "left", "orientation": "bogus", "auto_battle": true})
	check_eq(String(ux["one_hand"]), "left", "ux settings: one_hand kept")
	check_eq(String(ux["orientation"]), "portrait", "ux settings: bad orientation defaults")
	check_eq(bool(ux["auto_battle"]), true, "ux settings: auto_battle kept")
	# Tutorial FSM (pure).
	var tut := UxV6.Tutorial.new()
	tut.start()
	check_eq(tut.target_action(), "attack", "tutorial: step 1 targets attack")
	check(not tut.on_action("defend"), "tutorial: wrong action does not advance")
	check(tut.on_action("attack"), "tutorial: attack advances")
	check_eq(tut.target_action(), "fireburst", "tutorial: step 2 targets fireburst")
	check(tut.on_action("fireburst"), "tutorial: fireburst advances")
	check(tut.on_action("defend"), "tutorial: defend completes potion step")
	check(tut.is_done(), "tutorial: done after 3 steps")
	var tut2 := UxV6.Tutorial.new()
	tut2.start()
	tut2.skip()
	check(tut2.is_done() and tut2.skipped, "tutorial: skip ends + flags skipped")
	# Tooltips exist for every badge screen.
	for scr in UxV6.BADGE_SCREENS:
		check(UxV6.tooltip_for(scr) != "", "tooltip: %s has text" % scr)


func _test_scene_ui() -> void:
	var buttons: Dictionary = battle.get("buttons")
	check_eq(buttons.size(), 6, "ui: 6 action buttons")
	for key in buttons:
		var b := buttons[key] as Button
		check(b.custom_minimum_size.y >= 232.0, "ui: %s min height %.0f >= 232" % [key, b.custom_minimum_size.y])
		check(b.get_theme_font_size("font_size") >= 58, "ui: %s font >= 58" % key)
		check(b.size.y >= 200.0, "ui: %s laid-out height %.0f" % [key, b.size.y])
	# Full-tree audit: nothing tappable below 120px min height.
	var violations := UxV6.audit_touch_targets(battle.get("ui_root"), 120.0)
	check_eq(violations.size(), 0, "ui: audit 0 violations (got %s)" % str(violations))
	# Top-bar buttons.
	for btn_name in ["_area_button", "_speed_button", "_sound_button"]:
		var tb := battle.get(btn_name) as Button
		check(tb != null and tb.custom_minimum_size.y >= 120.0, "ui: top %s >= 120" % btn_name)
	var auto_btn := battle.get("auto_button") as Button
	check(auto_btn != null and auto_btn.custom_minimum_size.y >= 120.0, "ui: auto button >= 120")
	# Intent + preview present.
	var intent_label := battle.get("intent_label") as Label
	check(intent_label != null and intent_label.text != "", "ui: intent label populated")
	battle.call("_show_preview", "fireburst")
	var preview := battle.get("preview_label") as Label
	check(preview.text.contains("Fireburst"), "ui: preview shows fireburst")
	# One-hand anchoring.
	battle.call("_apply_setting", "one_hand", "right")
	var grid := battle.get("action_grid") as GridContainer
	check(grid.custom_minimum_size.x >= 680.0, "ui: one-hand right grid anchored (min w %.0f)" % grid.custom_minimum_size.x)
	var cam := battle.get("camera") as Camera3D
	check(cam.h_offset > 0.0, "ui: one-hand right shifts camera")
	battle.call("_apply_setting", "one_hand", "off")
	check_eq(cam.h_offset, 0.0, "ui: one-hand off recenters camera")
	# Settings panel has v6 sections/controls.
	battle.call("_show_settings")
	var panel: Node = battle.get("settings_panel")
	for cname in ["OneHandButton", "OrientationButton", "AutoBattleToggle", "ConfirmQuitToggle", "ReplayTutorialButton"]:
		check(panel.find_child(cname, true, false) != null, "settings: %s exists" % cname)
	(panel as Control).visible = false
	# Text-size scaling grows buttons.
	battle.call("_apply_setting", "text_size", "large")
	var ab := buttons["attack"] as Button
	check(ab.custom_minimum_size.y > 232.0, "ui: large text grows attack button (%.0f)" % ab.custom_minimum_size.y)
	battle.call("_apply_setting", "text_size", "normal")


func _test_tutorial_flow() -> void:
	# Fresh tutorial in the live battle: prompt shows, actions advance it.
	battle.set("tutorial_done", false)
	battle.call("_maybe_start_tutorial", true)
	var tut: Variant = battle.get("tutorial")
	check(tut != null and tut.active, "tutorial flow: active in battle")
	var bar := battle.get("tutorial_bar") as Control
	check(bar.visible, "tutorial flow: bar visible")
	var prompt := battle.get("tutorial_prompt") as Label
	check(prompt.text.contains("ATTACK"), "tutorial flow: prompt asks for attack")
	var skip_btn := bar.find_child("TutorialSkip", true, false) as Button
	check(skip_btn != null and skip_btn.custom_minimum_size.y >= 120.0, "tutorial flow: skip button big")
	# Drive the real action path.
	battle.call("_on_action", "attack")
	check_eq(tut.target_action(), "fireburst", "tutorial flow: attack advanced to fireburst")
	# Skip path.
	battle.call("_skip_tutorial")
	check(not bar.visible, "tutorial flow: skip hides bar")
	check_eq(bool(battle.get("tutorial_done")), true, "tutorial flow: skip persists done")
	# Back routing: quest/modes contexts close panels.
	check_eq(PolishV5.back_action("quests"), PolishV5.ACTION_CLOSE_PANEL, "back: quests closes")
	check_eq(PolishV5.back_action("tutorial"), PolishV5.ACTION_CLOSE_PANEL, "back: tutorial closes")
	check_eq(PolishV5.context_from_visibility({"quest_open": true, "in_battle": true}), "quests", "back: quest context wins over battle")
