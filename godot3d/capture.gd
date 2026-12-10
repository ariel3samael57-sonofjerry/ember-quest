extends SceneTree
## Headless screenshot capture for the prototype: title, battle idle, mid-attack.
## Run: xvfb-run godot --path . --rendering-driver opengl3 -s capture.gd

var battle: Node
var frame := 0

func _initialize() -> void:
	var scene: PackedScene = load("res://main.tscn")
	battle = scene.instantiate()
	root.add_child(battle)

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 80:
		_shot("godot3d-shot-1-title.png")
		var tp: Node = battle.get("title_panel")
		if tp:
			tp.queue_free()
		battle.call("_new_battle")
	elif frame == 220:
		_shot("godot3d-shot-2-battle.png")
		battle.call("_on_action", "attack")
	elif frame == 245:
		_shot("godot3d-shot-3-attack.png")
	elif frame == 420:
		_shot("godot3d-shot-4-after.png")
		return true
	return false

func _shot(fname: String) -> void:
	var img := root.get_texture().get_image()
	var path := "res://" + fname
	var err := img.save_png(path)
	print("CAPTURE ", fname, " err=", err, " size=", img.get_size())
