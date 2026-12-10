extends SceneTree
## v5 mode screenshots only: endless battle, boss rush battle.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --resolution 720x1600 -s capture_v5_modes.gd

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
	var err := img.save_png("res://" + fname)
	print("CAPTURE ", fname, " err=", err, " size=", img.get_size())


func _process(_delta: float) -> bool:
	frame += 1
	match phase:
		0:
			if frame == 15:
				battle.call("_start_endless")
				phase = 1
				frame = 0
		1:
			if frame == 60:
				_shot("godot3d-v5-shot-4-endless.png")
				battle.call("_start_boss_rush")
				phase = 2
				frame = 0
		2:
			if frame == 110:
				_shot("godot3d-v5-shot-5-bossrush.png")
				print("CAPTURE V5 MODES DONE mode=", battle.get("active_mode"))
				return true
	return false
