extends SceneTree
## Boss-intro banner shot: starts a boss battle and captures mid-intro.

var battle: Node
var frame := 0
var phase := 0


func _initialize() -> void:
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
			if frame == 30:
				battle.prog.set("unlocked_areas", ["glade", "caves", "frost", "peak", "citadel"])
				battle.logic.hero["total_victories"] = 9
				battle.call("_begin_from_title", "frost")
				phase = 1
				frame = 0
		1:
			if frame == 120:
				battle.logic.enemy["hp"] = 1
				battle.call("_on_action", "attack")
				phase = 2
				frame = 0
		2:
			if battle.logic.battle_over() and not battle.get("busy"):
				battle.call("_start_boss_battle")
				phase = 3
				frame = 0
		3:
			if frame == 14:
				_shot("godot3d-v4-shot-5b-boss-intro.png")
				print("CAPTURE BOSS INTRO DONE")
				return true
	return false
