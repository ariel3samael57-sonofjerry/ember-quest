extends SceneTree
## v5 deliverable screenshots: story panel, quest log, customization,
## endless battle, boss rush battle.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --resolution 1080x2400 -s capture_v5.gd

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
				battle.call("_show_story_intro")
				phase = 1
				frame = 0
		1:
			if frame == 25:
				_shot("godot3d-v5-shot-1-story.png")
				battle.call("_skip_story")
				# Seed a little quest progress for a richer quest log.
				var StoryV5 = load("res://story_v5.gd")
				var st: Dictionary = battle.get("story_state")
				var res: Dictionary = StoryV5.on_victory(st, "moss_slime", "glade", 1, false)
				battle.set("story_state", res["state"])
				battle.call("_show_quests")
				phase = 2
				frame = 0
		2:
			if frame == 25:
				_shot("godot3d-v5-shot-2-quests.png")
				battle.call("_hide_screens")
				battle.call("_show_customize")
				phase = 3
				frame = 0
		3:
			if frame == 25:
				_shot("godot3d-v5-shot-3-customize.png")
				battle.call("_hide_screens")
				battle.call("_start_endless")
				phase = 4
				frame = 0
		4:
			if frame == 50:
				_shot("godot3d-v5-shot-4-endless.png")
				battle.call("_start_boss_rush")
				phase = 5
				frame = 0
		5:
			if frame == 90:
				_shot("godot3d-v5-shot-5-bossrush.png")
				print("CAPTURE V5 DONE mode=", battle.get("active_mode"))
				return true
	return false
