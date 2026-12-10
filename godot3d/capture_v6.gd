extends SceneTree
## v6 deliverable screenshots: battle big buttons + tutorial, shop, map,
## customization, settings (one-hand), landscape battle.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --resolution 1080x2400 -s capture_v6.gd
## Landscape shot re-runs at 2400x1080 via CAPTURE_LANDSCAPE=1 env in phase 6 (window resize).

var battle: Node
var frame := 0
var phase := 0


func _initialize() -> void:
	Engine.time_scale = 3.0
	var scene: PackedScene = load("res://main.tscn")
	battle = scene.instantiate()
	root.add_child(battle)


func _shot(fname: String) -> void:
	var img := root.get_texture().get_image()
	var err := img.save_png("res://../" + fname)
	print("CAPTURE ", fname, " err=", err, " size=", img.get_size())


func _process(_delta: float) -> bool:
	frame += 1
	match phase:
		0:
			if frame == 15:
				battle.call("_skip_story")
				battle.call("_begin_from_title")
				phase = 1
				frame = 0
		1:
			if frame == 70:
				# Tutorial shot: force the guided first battle.
				battle.set("tutorial_done", false)
				battle.call("_maybe_start_tutorial", true)
				phase = 2
				frame = 0
		2:
			if frame == 25:
				_shot("godot3d-v6-shot-1-tutorial.png")
				battle.call("_skip_tutorial")
				battle.call("_show_preview", "fireburst")
				phase = 3
				frame = 0
		3:
			if frame == 20:
				_shot("godot3d-v6-shot-2-battle.png")
				battle.call("_show_shop")
				phase = 4
				frame = 0
		4:
			if frame == 25:
				_shot("godot3d-v6-shot-3-shop.png")
				battle.call("_hide_screens")
				battle.call("_show_map")
				phase = 5
				frame = 0
		5:
			if frame == 25:
				_shot("godot3d-v6-shot-4-map.png")
				battle.call("_hide_screens")
				battle.call("_show_customize")
				phase = 6
				frame = 0
		6:
			if frame == 25:
				_shot("godot3d-v6-shot-5-customize.png")
				battle.call("_hide_screens")
				battle.call("_apply_setting", "one_hand", "right")
				battle.call("_show_settings")
				phase = 7
				frame = 0
		7:
			if frame == 25:
				_shot("godot3d-v6-shot-6-settings.png")
				(battle.get("settings_panel") as Control).visible = false
				phase = 8
				frame = 0
		8:
			if frame == 20:
				_shot("godot3d-v6-shot-7-onehand.png")
				battle.call("_apply_setting", "one_hand", "off")
				# Landscape check: resize the window and let layout respond.
				root.size = Vector2i(2400, 1080)
				phase = 9
				frame = 0
		9:
			if frame == 40:
				_shot("godot3d-v6-shot-8-landscape.png")
				print("CAPTURE V6 DONE landscape=", battle.get("_landscape"))
				return true
	return false
