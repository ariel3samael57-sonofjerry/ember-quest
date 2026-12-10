extends SceneTree
## Ember Quest v7 — performance A/B (software GL, relative numbers only).
## Run: xvfb-run godot --path . --rendering-driver opengl3 --resolution 540x1200 -s perf_bench_v7.gd
## Phase A (20 s): Glade battle, no companion — v6-equivalent content.
## Phase B (20 s): Sunken Harbor battle + Ember Fox companion spawned —
## v7 new content loaded. Target: phase B avg frame time within +5% of A.
## Also measures scene load -> first battle-ready time and asset sizes.

const WARMUP_FRAMES := 240
const PHASE_SEC := 20.0
const MAX_FRAMES := 20000

var battle: Node
var frame := 0
var last_usec := 0
var phase := 0
var phase_start_usec := 0
var actions := 0
var boot_usec := 0
var battle_ready_usec := 0
var times_a: Array[float] = []
var times_b: Array[float] = []
var draws_a: Array[float] = []
var draws_b: Array[float] = []
var prims_a: Array[float] = []
var prims_b: Array[float] = []
var tex_mem_max := 0.0
var report: Array[String] = []


func _initialize() -> void:
	boot_usec = Time.get_ticks_usec()
	var scene: PackedScene = load("res://main.tscn")
	battle = scene.instantiate()
	root.add_child(battle)


func _process(_delta: float) -> bool:
	frame += 1
	var now := Time.get_ticks_usec()
	if frame == 30:
		battle.call("_skip_story")
		battle.call("_begin_from_title")
		battle_ready_usec = Time.get_ticks_usec()
		_log("PERF_V7 load_to_battle_ms=%.0f" % (float(battle_ready_usec - boot_usec) / 1000.0))
	if frame == WARMUP_FRAMES:
		phase = 1
		phase_start_usec = now
		_log("PERF_V7 phase A (glade, v6 content) started")
	if phase == 1 or phase == 2:
		if last_usec > 0:
			var ms := float(now - last_usec) / 1000.0
			var dc := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			var pr := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			tex_mem_max = maxf(tex_mem_max, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
			if phase == 1:
				times_a.append(ms)
				draws_a.append(dc)
				prims_a.append(pr)
			else:
				times_b.append(ms)
				draws_b.append(dc)
				prims_b.append(pr)
		_drive_battle()
		var elapsed := float(now - phase_start_usec) / 1000000.0
		if phase == 1 and elapsed >= PHASE_SEC:
			phase = 2
			phase_start_usec = now
			_enable_v7()
			_log("PERF_V7 phase B (harbor + companion, v7 content) started")
		elif phase == 2 and elapsed >= PHASE_SEC:
			_finish()
			return true
	last_usec = now
	if frame >= MAX_FRAMES:
		_finish()
		return true
	return false


var _last_action_usec := 0


func _drive_battle() -> void:
	var now := Time.get_ticks_usec()
	if now - _last_action_usec < 1500000:
		return
	_last_action_usec = now
	var logic: Variant = battle.get("logic")
	if logic.battle_over():
		battle.call("_on_next")
	elif not battle.get("busy"):
		var acts := ["attack", "quick", "fireburst", "attack", "evade", "defend", "attack", "potion"]
		battle.call("_on_action", acts[actions % acts.size()])
		actions += 1


func _enable_v7() -> void:
	var prog: Variant = battle.get("prog")
	for a in ["glade", "caves", "frost", "peak", "citadel"]:
		prog.unlock_next(a)
	var comp: Dictionary = battle.get("companion_state")
	comp["unlocked"] = true
	battle.set("companion_state", comp)
	battle.call("_spawn_companion")
	battle.call("_enter_area_variant", "harbor")


func _finish() -> void:
	phase = 3
	_log("PERF_V7 actions=%d" % actions)
	var a := _report_phase("A glade-v6", times_a, draws_a, prims_a)
	var b := _report_phase("B harbor-v7", times_b, draws_b, prims_b)
	if a > 0.0:
		_log("PERF_V7 frame_time_delta_pct=%+.2f (target <= +5.00)" % ((b - a) / a * 100.0))
	_log("PERF_V7 texture_mem_max_bytes=%d" % int(tex_mem_max))
	_size_audit()
	var f := FileAccess.open("res://perf_bench_v7.txt", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(report) + "\n")
		f.close()
	_log("PERF_V7 DONE (report: res://perf_bench_v7.txt)")


func _report_phase(name: String, times: Array[float], draws: Array[float], prims: Array[float]) -> float:
	if times.is_empty():
		_log("PERF_V7 phase %s: no frames" % name)
		return 0.0
	var sorted := times.duplicate()
	sorted.sort()
	var n := sorted.size()
	var sum := 0.0
	for v in sorted:
		sum += v
	var avg := sum / float(n)
	var p95: float = sorted[mini(n - 1, int(float(n) * 0.95))]
	var dsum := 0.0
	var dmax := 0.0
	for v in draws:
		dsum += v
		dmax = maxf(dmax, v)
	var psum := 0.0
	var pmax := 0.0
	for v in prims:
		psum += v
		pmax = maxf(pmax, v)
	_log("PERF_V7 phase %s frames=%d avg_ms=%.2f p95_ms=%.2f worst_ms=%.2f fps=%.1f draw_calls_avg=%.0f draw_calls_max=%.0f primitives_avg=%.0f primitives_max=%.0f" % [
		name, n, avg, p95, sorted[n - 1], 1000.0 / maxf(avg, 0.001),
		dsum / float(maxi(1, draws.size())), dmax,
		psum / float(maxi(1, prims.size())), pmax])
	return avg


func _size_audit() -> void:
	var totals := {"assets_total": 0, "textures": 0, "glb": 0, "audio": 0}
	_walk("res://assets", totals)
	_log("PERF_V7 sizes assets_total=%d textures=%d glb=%d audio=%d" % [
		totals["assets_total"], totals["textures"], totals["glb"], totals["audio"]])


func _walk(path: String, totals: Dictionary) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for fname in d.get_files():
		if fname.ends_with(".import"):
			continue
		var size := FileAccess.get_size(path + "/" + fname)
		totals["assets_total"] += size
		if fname.ends_with(".png") or fname.ends_with(".jpg") or fname.ends_with(".jpeg"):
			totals["textures"] += size
		elif fname.ends_with(".glb"):
			totals["glb"] += size
		elif fname.ends_with(".ogg"):
			totals["audio"] += size
	for sub in d.get_directories():
		_walk(path + "/" + sub, totals)


func _log(line: String) -> void:
	report.append(line)
	print(line)
