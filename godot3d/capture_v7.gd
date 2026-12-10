extends SceneTree
## v7 deliverable screenshots: Chapter 2 map, Sunken Harbor battle,
## crafting panel, Ember Fox companion in battle, achievements panel.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --resolution 1080x2400 -s capture_v7.gd
## Audit mode (720x1600 clipping check): CAPTURE_AUDIT=1 ... --resolution 720x1600

var battle: Node
var frame := 0
var phase := 0
var audit := false
var only_companion := false


func _initialize() -> void:
	Engine.time_scale = 3.0
	audit = OS.get_environment("CAPTURE_AUDIT") == "1"
	only_companion = OS.get_environment("CAPTURE_ONLY") == "companion"
	var scene: PackedScene = load("res://main.tscn")
	battle = scene.instantiate()
	root.add_child(battle)


func _shot(fname: String) -> void:
	var img := root.get_texture().get_image()
	var err := img.save_png("res://../" + fname)
	print("CAPTURE ", fname, " err=", err, " size=", img.get_size())


func _unlock_all() -> void:
	var prog: Variant = battle.get("prog")
	for a in ["glade", "caves", "frost", "peak", "citadel", "harbor", "library"]:
		prog.unlock_next(a)
	# Give the hero crafting materials + gold so the forge shot is lively.
	var logic: Variant = battle.get("logic")
	logic.hero["gold"] = 1200
	logic.hero["shards"] = 6
	var cs: Dictionary = battle.get("crafting_state")
	cs["materials"] = {"frost_crystal": 4, "harbor_pearl": 3, "star_iron": 2}
	cs["greater_potions"] = 1
	cs["revive_feathers"] = 1
	battle.set("crafting_state", cs)
	# Seed a few achievements for the progress shot.
	battle.call("_record_achievement", {"type": "victory", "is_boss": true, "flawless": true, "gold": 250})
	battle.call("_record_achievement", {"type": "victory", "is_boss": false, "gold": 80})
	battle.call("_refresh_ui")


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
				_unlock_all()
				if only_companion:
					var comp: Dictionary = battle.get("companion_state")
					comp["unlocked"] = true
					battle.set("companion_state", comp)
					battle.call("_show_companion")
					phase = 10
					frame = 0
					return false
				# Pre-mark every screen visited so first-visit tips stay hidden.
				var visited := {}
				for scr in ["map", "shop", "hero", "quests", "modes", "custom"]:
					visited[scr] = true
				battle.set("visited_screens", visited)
				battle.set("tooltips_seen", visited.duplicate())
				battle.call("_show_map")
				phase = 2
				frame = 0
		2:
			if frame == 12:
				# Scroll the map path down to the Chapter 2 section.
				var ms: Node = battle.get("map_screen")
				var tp: Variant = battle.get("tooltip_panel")
				if tp:
					(tp as Control).visible = false
				for c in ms.find_children("*", "ScrollContainer", true, false):
					var sc := c as ScrollContainer
					sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value)
			if frame == 30:
				_shot("godot3d-v7-audit-map.png" if audit else "godot3d-v7-shot-1-chapter2-map.png")
				battle.call("_hide_screens")
				battle.call("_enter_area_variant", "harbor")
				phase = 3
				frame = 0
		3:
			if frame == 60:
				_shot("godot3d-v7-audit-battle.png" if audit else "godot3d-v7-shot-2-harbor-battle.png")
				if audit:
					battle.call("_show_shop")
					phase = 7
				else:
					battle.call("_show_crafting")
					phase = 4
				frame = 0
		4:
			if frame == 30:
				_shot("godot3d-v7-shot-3-crafting.png")
				battle.call("_close_v5_panel", battle.get("craft_panel"))
				var comp: Dictionary = battle.get("companion_state")
				comp["unlocked"] = true
				comp["name"] = "Ember"
				battle.set("companion_state", comp)
				battle.call("_spawn_companion")
				battle.call("_refresh_crit")
				phase = 5
				frame = 0
		5:
			if frame == 30:
				_shot("godot3d-v7-shot-4-companion.png")
				battle.call("_show_companion")
				phase = 6
				frame = 0
		6:
			if frame == 30:
				_shot("godot3d-v7-shot-4b-companion-panel.png")
				battle.call("_close_v5_panel", battle.get("companion_panel"))
				battle.call("_show_achievements")
				phase = 8
				frame = 0
		7:
			if frame == 30:
				_shot("godot3d-v7-audit-shop.png")
				battle.call("_hide_screens")
				battle.call("_show_settings")
				phase = 9
				frame = 0
		8:
			if frame == 30:
				_shot("godot3d-v7-shot-5-achievements.png")
				print("CAPTURE V7 DONE")
				return true
		10:
			if frame == 30:
				_shot("godot3d-v7-shot-4b-companion-panel.png")
				print("CAPTURE V7 COMPANION DONE")
				return true
		9:
			if frame == 30:
				_shot("godot3d-v7-audit-settings.png")
				print("CAPTURE V7 AUDIT DONE")
				return true
	return false
