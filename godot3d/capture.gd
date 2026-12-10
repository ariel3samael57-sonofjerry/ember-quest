extends SceneTree
## Headless screenshot capture: title, battle idle, mid-attack, victory,
## cast lineup (stage / silhouette-on-white / silhouette-on-black).
## Run: xvfb-run godot --path . --rendering-driver opengl3 --resolution 540x1200 -s capture.gd
## Quick mode (single battle shot at a given resolution):
##   ... -s capture.gd -- quick <prefix>

var battle: Node
var frame := 0
var phase := 0
var attacks := 0
var quick := false
var prefix := "godot3d"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2 and args[0] == "quick":
		quick = true
		prefix = args[1]
	var scene: PackedScene = load("res://main.tscn")
	battle = scene.instantiate()
	root.add_child(battle)

func _process(_delta: float) -> bool:
	frame += 1
	if quick:
		if prefix == "lineup":
			if frame == 20:
				battle.call("_build_lineup")
			elif frame == 110:
				_shot("godot3d-shot-5-lineup.png")
				battle.call("_set_silhouette", true, Color(0, 0, 0), Color(1, 1, 1))
			elif frame == 140:
				_shot("godot3d-shot-6-silhouette-white.png")
				battle.call("_set_silhouette", true, Color(1, 1, 1), Color(0, 0, 0))
			elif frame == 170:
				_shot("godot3d-shot-7-silhouette-black.png")
				print("CAPTURE LINEUP DONE")
				return true
			return false
		if frame == 30:
			battle.call("_begin_from_title")
		elif frame == 130:
			_shot(prefix + "-battle.png")
			print("CAPTURE QUICK DONE")
			return true
		return false
	match phase:
		0:
			if frame == 40:
				_shot("godot3d-shot-1-title.png")
				battle.call("_begin_from_title")
				phase = 1
		1:
			if frame == 140:
				_shot("godot3d-shot-2-battle.png")
				battle.call("_on_action", "attack")
				phase = 2
		2:
			if frame == 172:
				_shot("godot3d-shot-3-attack.png")
				phase = 3
		3:
			if not battle.get("busy") and not battle.logic.battle_over() and attacks < 40:
				attacks += 1
				battle.call("_on_action", "attack")
			if battle.logic.battle_over():
				phase = 4
				frame = 0
		4:
			if frame == 60:
				_shot("godot3d-shot-4-victory.png")
				battle.call("_build_lineup")
				phase = 5
				frame = 0
		5:
			if frame == 80:
				_shot("godot3d-shot-5-lineup.png")
				battle.call("_set_silhouette", true, Color(0, 0, 0), Color(1, 1, 1))
				phase = 6
				frame = 0
		6:
			if frame == 25:
				_shot("godot3d-shot-6-silhouette-white.png")
				battle.call("_set_silhouette", true, Color(1, 1, 1), Color(0, 0, 0))
				phase = 7
				frame = 0
		7:
			if frame == 25:
				_shot("godot3d-shot-7-silhouette-black.png")
				print("CAPTURE DONE victory=", battle.logic.victory(), " attacks=", attacks)
				return true
	return false

func _shot(fname: String) -> void:
	var img := root.get_texture().get_image()
	var path := "res://" + fname
	var err := img.save_png(path)
	print("CAPTURE ", fname, " err=", err, " size=", img.get_size())
