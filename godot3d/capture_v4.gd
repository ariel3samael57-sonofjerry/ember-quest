extends SceneTree
## v4 deliverable screenshots: title, map (+Frost preview), shop, Frost
## battle, boss intro, victory tally, hero screen.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --resolution 1080x2400 -s capture_v4.gd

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
			if frame == 40:
				_shot("godot3d-v4-shot-1-title.png")
				battle.call("_show_map")
				phase = 1
				frame = 0
		1:
			if frame == 45:
				# Open the Frost preview card for a richer map shot.
				var ms = battle.get("map_screen")
				if ms and ms.has_method("show_preview"):
					ms.call("show_preview", "frost")
			if frame == 90:
				_shot("godot3d-v4-shot-2-map.png")
				battle.call("_hide_screens")
				battle.call("_show_shop")
				phase = 2
				frame = 0
		2:
			if frame == 70:
				_shot("godot3d-v4-shot-3-shop.png")
				battle.call("_hide_screens")
				# Unlock everything + boss eligibility for capture only.
				battle.prog.set("unlocked_areas", ["glade", "caves", "frost", "peak", "citadel"])
				battle.logic.hero["total_victories"] = 9
				battle.logic.hero["gold"] = 240
				battle.call("_begin_from_title", "frost")
				phase = 3
				frame = 0
		3:
			if frame == 200:
				_shot("godot3d-v4-shot-4-frost.png")
				# Weaken foe, finish it, then challenge the boss.
				battle.logic.enemy["hp"] = 1
				battle.call("_on_action", "attack")
				phase = 4
				frame = 0
		4:
			if battle.logic.battle_over() and not battle.get("busy"):
				battle.call("_start_boss_battle")
				phase = 5
				frame = 0
		5:
			if frame == 55:
				_shot("godot3d-v4-shot-5-boss.png")
			if frame == 220 and not battle.get("busy"):
				battle.logic.enemy["hp"] = 1
				battle.call("_on_action", "attack")
				phase = 6
				frame = 0
		6:
			if frame == 160:
				_shot("godot3d-v4-shot-6-victory.png")
				battle.call("_show_hero")
				phase = 7
				frame = 0
		7:
			if frame == 70:
				_shot("godot3d-v4-shot-7-hero.png")
				print("CAPTURE V4 DONE victory=", battle.logic.victory())
				return true
	return false
