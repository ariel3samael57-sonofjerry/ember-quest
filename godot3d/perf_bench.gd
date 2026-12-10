extends SceneTree
## Ember Quest v4 — scripted performance benchmark (Worker C).
##
## Run (same pattern as capture.gd):
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 540x1200 -s perf_bench.gd
##
## What it does:
##   1. Loads the main scene and plays a scripted battle (auto action cycle,
##      next-battle on victory/defeat) for ~60 s of measured time.
##   2. Phase A (first 15 s): v3 vanilla rendering.
##      Phase B (next 45 s): v4 features ON — Accessibility high-contrast
##      outlines on hero+enemy, HeroTiers Lv10 (gold sword, glow light,
##      ember particles, gold-trimmed cape), BattleFx count-up label.
##      Phase A is the in-run baseline; the v3 perf evidence
##      (godot3d-v3-perf-final.png) is screenshot-only, so no numeric v3
##      baseline exists in the repo — capture.gd's perf mode was run
##      separately for a v3-code number (see ASSETS.md v4 section).
##   3. Records per-frame wall time (avg / p95 / worst), draw calls and
##      primitives (avg / max), texture memory, plus a pure-logic
##      microbenchmark (GameLogic act() loop, no rendering).
##   4. Self-tests the v4 APIs (Accessibility save/load roundtrip,
##      HeroTiers at Lv1/5/10, BattleFx count-up + fade) and prints
##      SELFTEST lines.
##   5. Audits shipped sizes: assets/ total, texture bytes, GLB bytes,
##      audio bytes, and project-root PNG bytes (screenshots ship in the
##      APK under the current all_resources export filter).
## Results print as PERF_BENCH lines and are written to
## res://perf_bench_v4.txt.
##
## Caveat: xvfb + opengl3 here is software GL (llvmpipe) on a shared VM —
## absolute frame times do NOT predict phone performance. Use the numbers
## for relative A/B cost and draw-call/primitive budgets.

const WARMUP_FRAMES := 240
const PHASE_A_SEC := 15.0
const PHASE_B_SEC := 45.0
const MAX_FRAMES := 20000

var battle: Node
var frame := 0
var last_usec := 0
var phase := 0  # 0 warmup, 1 = A vanilla, 2 = B v4, 3 = done
var phase_start_usec := 0
var actions := 0
var a11y: Accessibility

var times_a: Array[float] = []
var times_b: Array[float] = []
var draws_a: Array[float] = []
var draws_b: Array[float] = []
var prims_a: Array[float] = []
var prims_b: Array[float] = []
var tex_mem_max := 0.0
var report: Array[String] = []


func _initialize() -> void:
	var scene: PackedScene = load("res://main.tscn")
	battle = scene.instantiate()
	root.add_child(battle)
	a11y = Accessibility.new(false)


func _process(_delta: float) -> bool:
	frame += 1
	var now := Time.get_ticks_usec()
	if frame == 30:
		battle.call("_begin_from_title", "glade")
		_selftest()
	if frame == WARMUP_FRAMES:
		phase = 1
		phase_start_usec = now
		_log("PERF_BENCH phase A (v3 vanilla) started")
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
		if phase == 1 and elapsed >= PHASE_A_SEC:
			phase = 2
			phase_start_usec = now
			_enable_v4()
			_log("PERF_BENCH phase B (v4 features on) started")
		elif phase == 2 and elapsed >= PHASE_B_SEC:
			_finish()
			return true
	last_usec = now
	if frame >= MAX_FRAMES:
		_log("PERF_BENCH frame cap hit, finishing early")
		_finish()
		return true
	return false


var _last_action_usec := 0


func _drive_battle() -> void:
	# Time-based cadence (frame counts are meaningless at software-GL fps).
	var now := Time.get_ticks_usec()
	if now - _last_action_usec < 1500000:
		return
	_last_action_usec = now
	if battle.logic.battle_over():
		battle.call("_on_next")
		if phase == 2:
			_enable_v4()  # new enemy needs outlines; hero tier persists
	elif not battle.get("busy"):
		var acts := ["attack", "quick", "fireburst", "attack", "evade", "defend", "attack", "potion"]
		battle.call("_on_action", acts[actions % acts.size()])
		actions += 1


func _enable_v4() -> void:
	a11y.high_contrast = true
	var hero: Node3D = battle.get("hero_node")
	var enemy: Node3D = battle.get("enemy_node")
	var n := 0
	if hero != null:
		n += a11y.apply_outlines(hero, true)
		var info := HeroTiers.apply_tier(hero, 10)
		_log("PERF_BENCH hero tier Lv10: " + str(info))
	if enemy != null:
		n += a11y.apply_outlines(enemy, true)
	_log("PERF_BENCH outlines applied to %d surfaces" % n)
	var gold_label: Label = battle.get("gold_label")
	if gold_label != null:
		BattleFx.count_up_label(gold_label, 0, 12345, 1.2, "● Gold ")


func _selftest() -> void:
	# Accessibility save/load roundtrip.
	var a := Accessibility.new(false)
	a.high_contrast = true
	a.text_size = "large"
	a.reduce_flash = true
	var saved := a.save_settings()
	var b := Accessibility.new(true)
	var ok := saved and b.high_contrast and b.text_size == "large" and b.reduce_flash \
		and b.text_scale() == 1.25 and not b.flash_enabled() and b.shake_scale() == 0.25
	_log("SELFTEST accessibility roundtrip: " + ("PASS" if ok else "FAIL"))
	b.high_contrast = false
	b.text_size = "normal"
	b.reduce_flash = false
	b.save_settings()
	# Theme apply.
	var theme := Theme.new()
	b.apply_to_theme(theme)
	_log("SELFTEST apply_to_theme default_font_size=%d (expect 32)" % theme.default_font_size)
	# Hero tiers (pure lookup + describe).
	for lv in [1, 3, 5, 8, 10, 12]:
		_log("SELFTEST tier Lv%d: %s" % [lv, HeroTiers.describe(lv)])
	# BattleFx on a scratch label.
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var label := Label.new()
	layer.add_child(label)
	var tw := BattleFx.count_up_label(label, 0, 2500, 0.05, "Gold ")
	_log("SELFTEST count_up tween created: " + ("PASS" if tw != null else "FAIL"))
	var tw2 := BattleFx.fade_transition(label, false, 0.05)
	_log("SELFTEST fade tween created: " + ("PASS" if tw2 != null else "FAIL"))


func _finish() -> void:
	phase = 3
	_log("PERF_BENCH actions=%d" % actions)
	_report_phase("A vanilla", times_a, draws_a, prims_a)
	_report_phase("B v4-on", times_b, draws_b, prims_b)
	_log("PERF_BENCH texture_mem_max_bytes=%d" % int(tex_mem_max))
	_logic_microbench()
	_size_audit()
	var f := FileAccess.open("res://perf_bench_v4.txt", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(report) + "\n")
		f.close()
	_log("PERF_BENCH DONE (report: res://perf_bench_v4.txt)")


func _report_phase(name: String, times: Array[float], draws: Array[float], prims: Array[float]) -> void:
	if times.is_empty():
		_log("PERF_BENCH phase %s: no frames recorded" % name)
		return
	var sorted := times.duplicate()
	sorted.sort()
	var n := sorted.size()
	var sum := 0.0
	for v in sorted:
		sum += v
	var avg := sum / float(n)
	var p95: float = sorted[mini(n - 1, int(float(n) * 0.95))]
	var worst: float = sorted[n - 1]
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
	_log("PERF_BENCH phase %s frames=%d avg_ms=%.2f p95_ms=%.2f worst_ms=%.2f fps=%.1f draw_calls_avg=%.0f draw_calls_max=%.0f primitives_avg=%.0f primitives_max=%.0f" % [
		name, n, avg, p95, worst, 1000.0 / maxf(avg, 0.001),
		dsum / float(maxi(1, draws.size())), dmax,
		psum / float(maxi(1, prims.size())), pmax])


func _logic_microbench() -> void:
	var logic := GameLogic.new()
	logic.seed_rng(20261210)
	logic.new_game()
	var battles := 300
	var rounds := 0
	var acts := ["attack", "quick", "fireburst", "attack", "evade", "defend"]
	var t0 := Time.get_ticks_usec()
	for i in battles:
		logic.start_battle("", "glade")
		var guard := 0
		while not logic.battle_over() and guard < 300:
			logic.act(acts[rounds % acts.size()])
			rounds += 1
			guard += 1
	var dt := float(Time.get_ticks_usec() - t0) / 1000.0
	_log("PERF_BENCH logic battles=%d rounds=%d total_ms=%.1f ms_per_round=%.3f ms_per_battle=%.2f" % [
		battles, rounds, dt, dt / float(maxi(1, rounds)), dt / float(battles)])


func _size_audit() -> void:
	var totals := {"assets_total": 0, "textures": 0, "glb": 0, "audio": 0, "root_png": 0}
	_walk("res://assets", totals)
	var d := DirAccess.open("res://")
	if d != null:
		for fname in d.get_files():
			if fname.ends_with(".png"):
				totals["root_png"] += FileAccess.get_size("res://" + fname)
	_log("PERF_BENCH sizes assets_total=%d textures=%d glb=%d audio=%d root_png=%d" % [
		totals["assets_total"], totals["textures"], totals["glb"], totals["audio"], totals["root_png"]])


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
