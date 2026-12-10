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
var v3 := false
var perf := false
var prefix := "godot3d"
var perf_frames: Array[float] = []
var perf_last_usec := 0
var perf_attacks := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2 and args[0] == "quick":
		quick = true
		prefix = args[1]
	if args.size() >= 1 and args[0] == "v3":
		v3 = true
	if args.size() >= 1 and args[0] == "perf":
		perf = true
	var scene: PackedScene = load("res://main.tscn")
	battle = scene.instantiate()
	root.add_child(battle)

func _process(_delta: float) -> bool:
	frame += 1
	if perf:
		return _perf_process()
	if v3:
		return _v3_process()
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
			if prefix == "cavern":
				battle.call("_begin_from_title", "caves")
			elif prefix == "golem":
				battle.call("_begin_from_title", "caves")
				battle.logic.set("enemy", GameLogic.make_enemy("stone_golem", 1, "caves"))
				battle.logic.set("_battle_prepared", true)
				battle.call("_new_battle")
			elif prefix == "goblin":
				battle.call("_begin_from_title", "glade")
				battle.logic.set("enemy", GameLogic.make_enemy("cave_goblin", 1, "glade"))
				battle.logic.set("_battle_prepared", true)
				battle.call("_new_battle")
			else:
				battle.call("_begin_from_title")
		elif frame == 150:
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


# ---------------------------------------------------------------- v3 shots
func _v3_process() -> bool:
	match phase:
		0:
			if frame == 40:
				_shot("godot3d-v3-shot-1-title.png")
				battle.call("_begin_from_title", "glade")
				phase = 1
				frame = 0
		1:
			if frame == 150:
				_shot("godot3d-v3-shot-2-glade.png")
				battle.call("_on_action", "attack")
				phase = 2
				frame = 0
		2:
			if frame == 60:
				battle.call("_enter_area_variant", "caves")
				phase = 3
				frame = 0
		3:
			if frame == 170:
				_shot("godot3d-v3-shot-3-cavern.png")
				attacks = 0
				battle.set("speed_mult", 2.0)
				Engine.time_scale = 2.0
				phase = 4
				frame = 0
		4:
			if not battle.get("busy") and not battle.logic.battle_over() and attacks < 40:
				attacks += 1
				battle.call("_on_action", "attack")
			if battle.logic.battle_over():
				phase = 5
				frame = 0
		5:
			if frame == 70:
				_shot("godot3d-v3-shot-4-victory.png")
				battle.call("_build_stage_for_area", "glade")
				battle.call("_build_lineup")
				phase = 6
				frame = 0
		6:
			if frame == 110:
				_shot("godot3d-v3-shot-5-lineup.png")
				battle.call("_enter_area_variant", "glade_night")
				phase = 7
				frame = 0
		7:
			if frame == 170:
				_shot("godot3d-v3-shot-6-night.png")
				print("CAPTURE V3 DONE victory=", battle.logic.victory(), " attacks=", attacks)
				return true
	return false


# ---------------------------------------------------------------- perf run
## Scripted ~60s battle (frame-count based): cycles attacks/skills, records
## per-frame wall time after warmup, prints avg + worst frame + draw calls.
func _perf_process() -> bool:
	var now := Time.get_ticks_usec()
	if perf_last_usec > 0 and frame > 240:
		perf_frames.append(float(now - perf_last_usec) / 1000.0)
	perf_last_usec = now
	if frame == 30:
		battle.call("_begin_from_title", "glade")
	if frame > 60 and frame % 60 == 0:
		if battle.logic.battle_over():
			battle.call("_on_next")
		elif not battle.get("busy"):
			var acts := ["attack", "quick", "fireburst", "attack", "evade", "defend", "attack", "potion"]
			battle.call("_on_action", acts[perf_attacks % acts.size()])
			perf_attacks += 1
	if frame >= 1200:
		perf_frames.sort()
		var n := perf_frames.size()
		var sum := 0.0
		for v in perf_frames:
			sum += v
		var avg := sum / maxf(1.0, float(n))
		var p95: float = perf_frames[int(float(n) * 0.95)] if n > 0 else 0.0
		var worst: float = perf_frames[n - 1] if n > 0 else 0.0
		var dc := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var prims := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		print("PERF frames=", n, " avg_ms=%.2f" % avg, " p95_ms=%.2f" % p95, " worst_ms=%.2f" % worst, " draw_calls=", dc, " primitives=", prims, " actions=", perf_attacks)
		_shot("godot3d-v3-perf-final.png")
		return true
	return false
