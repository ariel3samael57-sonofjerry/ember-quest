extends SceneTree
## v6 quick recapture: tutorial, battle, one-hand, landscape (after camera fix).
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
				battle.call("_apply_setting", "one_hand", "off")
				phase = 1
				frame = 0
		1:
			if frame == 70:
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
				phase = 31
				frame = 0
		31:
			if frame == 25:
				# Dismiss the first-visit tip for a clean shop shot.
				var tip := battle.get("tooltip_panel") as Control
				if tip:
					tip.visible = false
				_shot("godot3d-v6-shot-3-shop.png")
				battle.call("_hide_screens")
				battle.call("_show_map")
				phase = 32
				frame = 0
		32:
			if frame == 20:
				var tip2 := battle.get("tooltip_panel") as Control
				if tip2:
					tip2.visible = false
			if frame == 28:
				_shot("godot3d-v6-shot-4-map.png")
				battle.call("_hide_screens")
				battle.call("_apply_setting", "one_hand", "right")
				phase = 4
				frame = 0
		4:
			if frame == 25:
				_shot("godot3d-v6-shot-7-onehand.png")
				battle.call("_apply_setting", "one_hand", "off")
				root.size = Vector2i(2400, 1080)
				phase = 5
				frame = 0
		5:
			if frame == 40:
				_shot("godot3d-v6-shot-8-landscape.png")
				print("CAPTURE V6 QUICK DONE landscape=", battle.get("_landscape"))
				return true
	return false
