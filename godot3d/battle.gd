extends Node3D
## Ember Quest Godot 3D prototype — battle scene built entirely in code.
## Stage: Ashen Glade diorama. Logic: GameLogic (game_logic.gd, ported from Kotlin BattleEngine).

const ASSET_HERO := "res://assets/hero.glb"
const ENEMY_ASSETS := {
	"Moss Slime": "res://assets/slime.glb",
	"Cave Goblin": "res://assets/goblin.glb",
	"Ember Wolf": "res://assets/wolf.glb",
	"Obsidian Warden": "res://assets/spider.glb",
}
const ENEMY_HEIGHTS := {
	"Moss Slime": 0.95,
	"Cave Goblin": 1.45,
	"Ember Wolf": 1.15,
	"Obsidian Warden": 2.3,
}
const HERO_HEIGHT := 1.85
const HERO_POS := Vector3(-1.35, 0.0, 0.0)
const ENEMY_POS := Vector3(1.35, 0.0, 0.0)

var logic: GameLogic
var hero_node: Node3D
var enemy_node: Node3D
var hero_anim: AnimationPlayer
var enemy_anim: AnimationPlayer
var hero_home := HERO_POS
var enemy_home := ENEMY_POS
var camera: Camera3D
var cam_base_pos := Vector3(0.0, 2.7, 10.6)
var cam_look := Vector3(0.0, 1.15, 0.0)
var busy := false
var rng := RandomNumberGenerator.new()
var idle_tweens: Array[Tween] = []
var hit_particles: GPUParticles3D
var heal_particles: GPUParticles3D
var burst_particles: GPUParticles3D

# UI refs
var ui_layer: CanvasLayer
var enemy_name_label: Label
var enemy_hp_bar: ProgressBar
var enemy_hp_text: Label
var hero_hp_bar: ProgressBar
var hero_hp_text: Label
var log_label: Label
var gold_label: Label
var banner_label: Label
var buttons: Dictionary = {}
var next_button: Button
var title_panel: PanelContainer

func _ready() -> void:
	rng.randomize()
	logic = GameLogic.new()
	_build_environment()
	_build_stage()
	hero_node = _spawn_character(ASSET_HERO, HERO_POS, HERO_HEIGHT, true)
	hero_anim = _find_anim_player(hero_node)
	_build_particles()
	_build_ui()
	_start_idle(hero_node, hero_anim, true)
	_show_title()

# ---------------------------------------------------------------- environment
func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.07, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.45, 0.4)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.1, 0.07)
	env.fog_density = 0.012
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	sun.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	add_child(sun)

	var rim := SpotLight3D.new()
	rim.light_color = Color(0.55, 0.8, 1.0)
	rim.light_energy = 2.2
	rim.spot_range = 18.0
	rim.spot_angle = 40.0
	rim.position = Vector3(0.0, 4.5, -6.0)
	add_child(rim)
	rim.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)

	var warm_fill := OmniLight3D.new()
	warm_fill.light_color = Color(1.0, 0.6, 0.3)
	warm_fill.light_energy = 0.5
	warm_fill.omni_range = 9.0
	warm_fill.position = Vector3(-3.5, 2.0, 3.0)
	add_child(warm_fill)

	camera = Camera3D.new()
	camera.position = cam_base_pos
	camera.fov = 50.0
	add_child(camera)
	camera.look_at(cam_look, Vector3.UP)

func _process(delta: float) -> void:
	if camera:
		var t := Time.get_ticks_msec() / 1000.0
		camera.position = cam_base_pos + Vector3(sin(t * 0.24) * 0.14, sin(t * 0.37) * 0.07, 0.0)
		camera.look_at(cam_look, Vector3.UP)

# ---------------------------------------------------------------- stage
func _mat(color: Color, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

func _build_stage() -> void:
	var ground := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 7.5
	cyl.bottom_radius = 8.2
	cyl.height = 0.5
	cyl.radial_segments = 40
	ground.mesh = cyl
	ground.material_override = _mat(Color(0.06, 0.14, 0.08))
	ground.position = Vector3(0.0, -0.25, 0.0)
	add_child(ground)

	var disc := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 3.4
	disc_mesh.bottom_radius = 3.4
	disc_mesh.height = 0.06
	disc_mesh.radial_segments = 40
	disc.mesh = disc_mesh
	disc.material_override = _mat(Color(0.09, 0.19, 0.1))
	disc.position = Vector3(0.0, 0.03, 0.0)
	add_child(disc)

	# Backdrop tree line + props from assets/props (Kenney Nature), fallback cones.
	var placed := 0
	var trees := ["tree_oak.glb", "tree_oak_dark.glb", "tree_pineRoundC.glb", "tree_default_dark.glb", "tree_tall_dark.glb", "tree_oak_dark.glb", "tree_pineRoundC.glb", "tree_oak.glb", "tree_tall_dark.glb"]
	for i in trees.size():
		var scene: PackedScene = load("res://assets/props/" + trees[i])
		if scene == null:
			continue
		var inst: Node3D = scene.instantiate()
		var ang := -2.3 + float(i) * 0.57
		var rad := 6.2 + float(i % 3) * 0.8
		inst.position = Vector3(sin(ang) * rad, 0.0, -abs(cos(ang)) * rad - 1.4)
		inst.rotation.y = rng.randf_range(0.0, TAU)
		var h := _node_height(inst)
		if h > 0.01:
			inst.scale = Vector3.ONE * ((3.4 + float(i % 4) * 0.6) / h)
		add_child(inst)
		placed += 1
	var scatter := {
		"stone_largeA.glb": [Vector3(-3.6, 0, -2.2), 1.1], "rock_largeB.glb": [Vector3(3.9, 0, -2.6), 1.3],
		"rock_smallA.glb": [Vector3(2.8, 0, 1.8), 0.5], "stump_old.glb": [Vector3(-4.2, 0, 0.6), 0.7],
		"log.glb": [Vector3(4.4, 0, 0.9), 0.6], "mushroom_redGroup.glb": [Vector3(-2.9, 0, -3.1), 0.55],
		"plant_bush.glb": [Vector3(-3.2, 0, 2.4), 0.9], "plant_bushSmall.glb": [Vector3(3.3, 0, 2.8), 0.6],
		"grass_large.glb": [Vector3(-1.2, 0, -3.4), 0.8], "grass.glb": [Vector3(1.4, 0, -3.6), 0.6],
		"flower_purpleA.glb": [Vector3(0.2, 0, -3.2), 0.45],
	}
	for fname in scatter:
		var scene2: PackedScene = load("res://assets/props/" + fname)
		if scene2 == null:
			continue
		var inst2: Node3D = scene2.instantiate()
		var spec: Array = scatter[fname]
		inst2.position = spec[0]
		inst2.rotation.y = rng.randf_range(0.0, TAU)
		var h2 := _node_height(inst2)
		if h2 > 0.01:
			inst2.scale = Vector3.ONE * (float(spec[1]) / h2)
		add_child(inst2)
		placed += 1
	if placed == 0:
		for i in 9:
			var tree := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.05
			cone.bottom_radius = 0.7
			cone.height = 3.0
			tree.mesh = cone
			tree.material_override = _mat(Color(0.05, 0.16, 0.08))
			var ang2 := -2.2 + float(i) * 0.55
			tree.position = Vector3(sin(ang2) * 6.0, 1.5, -5.4 - float(i % 3))
			add_child(tree)

	# Fireflies / ambient motes
	var motes := GPUParticles3D.new()
	motes.amount = 40
	motes.lifetime = 6.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 30.0
	pm.initial_velocity_min = 0.08
	pm.initial_velocity_max = 0.25
	pm.gravity = Vector3.ZERO
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(4.5, 1.6, 3.0)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	motes.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.035, 0.035)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.albedo_color = Color(1.0, 0.85, 0.4, 0.55)
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = qm
	motes.draw_pass_1 = quad
	motes.position = Vector3(0.0, 1.4, -0.5)
	add_child(motes)

# ---------------------------------------------------------------- characters
func _node_height(n: Node) -> float:
	var aabb := AABB()
	var first := true
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var local: AABB = mi.get_aabb()
			var xf: Transform3D = mi.global_transform if mi.is_inside_tree() else Transform3D.IDENTITY
			var world := xf * local
			if first:
				aabb = world
				first = false
			else:
				aabb = aabb.merge(world)
		for c in cur.get_children():
			stack.append(c)
	return aabb.size.y if not first else 0.0

func _spawn_character(path: String, pos: Vector3, target_h: float, is_hero: bool) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	var scene: PackedScene = load(path)
	if scene == null:
		# Fallback capsule so the slice still runs if an asset is missing.
		var cap := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.height = target_h
		cm.radius = target_h * 0.28
		cap.mesh = cm
		cap.material_override = _mat(Color(0.8, 0.5, 0.2) if is_hero else Color(0.4, 0.8, 0.4))
		cap.position.y = target_h * 0.5
		holder.add_child(cap)
		return holder
	var inst: Node3D = scene.instantiate()
	holder.add_child(inst)
	if is_hero:
		_hide_hero_variants(inst)
	var h := _node_height(inst)
	if h > 0.01:
		inst.scale = Vector3.ONE * (target_h / h)
	inst.rotation.y = deg_to_rad(90.0) if is_hero else deg_to_rad(-90.0)
	# Blob contact shadow (in addition to real shadows) for grounding.
	var blob := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = target_h * 0.34
	bm.bottom_radius = target_h * 0.34
	bm.height = 0.02
	blob.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0, 0, 0, 0.35)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blob.material_override = bmat
	blob.position.y = 0.045
	holder.add_child(blob)
	return holder

func _hide_hero_variants(root: Node) -> void:
	# KayKit Knight ships all weapon/shield variants visible; keep 1H_Sword + Round_Shield + helmet + cape.
	var hide := ["2H_Sword", "1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Spike_Shield"]
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Node3D and hide.has(cur.name):
			(cur as Node3D).visible = false
		for c in cur.get_children():
			stack.append(c)

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim_player(c)
		if r:
			return r
	return null

func _play_anim(ap: AnimationPlayer, names: Array[String]) -> bool:
	if ap == null:
		return false
	for want in names:
		for have in ap.get_animation_list():
			if have.to_lower().contains(want):
				ap.play(have)
				return true
	return false

func _start_idle(node: Node3D, ap: AnimationPlayer, is_hero: bool) -> void:
	if _play_anim(ap, ["idle", "breath", "stand"]):
		return
	# Procedural idle: gentle bob + breathing scale, feet planted via counter-scale on Y only at base.
	var tw := create_tween().set_loops()
	var amp := 0.05 if is_hero else 0.07
	tw.tween_property(node, "position:y", amp, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "position:y", 0.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	idle_tweens.append(tw)

func _kill_idles() -> void:
	for tw in idle_tweens:
		if tw and tw.is_valid():
			tw.kill()
	idle_tweens.clear()

# ---------------------------------------------------------------- particles
func _make_burst(color: Color, amount: int, speed: float, size: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.55
	p.one_shot = true
	p.explosiveness = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 70.0
	pm.initial_velocity_min = speed * 0.5
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -4.5, 0)
	pm.scale_min = size * 0.6
	pm.scale_max = size
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(size * 2.2, size * 2.2)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.albedo_color = color
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = qm
	p.draw_pass_1 = quad
	p.emitting = false
	add_child(p)
	return p

func _build_particles() -> void:
	hit_particles = _make_burst(Color(1.0, 0.75, 0.3), 26, 3.2, 0.05)
	heal_particles = _make_burst(Color(0.45, 1.0, 0.55), 30, 1.6, 0.045)
	burst_particles = _make_burst(Color(1.0, 0.45, 0.15), 46, 4.2, 0.07)

func _burst_at(p: GPUParticles3D, pos: Vector3) -> void:
	p.position = pos
	p.restart()
	p.emitting = true

func _float_text(text: String, pos: Vector3, color: Color, big: bool = false) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 128 if big else 96
	l.modulate = color
	l.outline_size = 16
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos
	add_child(l)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", pos.y + 1.1, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.15)
	tw.chain().tween_callback(l.queue_free)

func _flash(node: Node3D, color: Color) -> void:
	var mats: Array[StandardMaterial3D] = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			for i in mi.get_surface_override_material_count():
				pass
			var m := mi.material_override as StandardMaterial3D
			if m == null and mi.mesh:
				m = mi.mesh.surface_get_material(0) as StandardMaterial3D
			if m:
				var dup := m.duplicate() as StandardMaterial3D
				dup.emission_enabled = true
				dup.emission = color
				dup.emission_energy_multiplier = 2.2
				mi.material_override = dup
				mats.append(dup)
		for c in cur.get_children():
			stack.append(c)
	if mats.is_empty():
		return
	var tw := create_tween()
	tw.tween_interval(0.14)
	tw.tween_callback(func() -> void:
		for m in mats:
			m.emission_energy_multiplier = 0.0)

func _hit_stop(duration: float = 0.07) -> void:
	Engine.time_scale = 0.06
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0

func _camera_punch() -> void:
	var tw := create_tween()
	tw.tween_property(camera, "fov", 38.0, 0.09)
	tw.tween_property(camera, "fov", 50.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# ---------------------------------------------------------------- UI
func _style_btn(b: Button, bg: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = 14
	sb.corner_radius_top_right = 14
	sb.corner_radius_bottom_left = 14
	sb.corner_radius_bottom_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	b.add_theme_stylebox_override("normal", sb)
	var sb2 := sb.duplicate() as StyleBoxFlat
	sb2.bg_color = bg.lightened(0.15)
	b.add_theme_stylebox_override("hover", sb2)
	b.add_theme_stylebox_override("pressed", sb2)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_font_size_override("font_size", 30)

func _hp_bar(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 100
	bar.custom_minimum_size = Vector2(0, 26)
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.08, 0.1, 0.85)
	bg.corner_radius_top_left = 8
	bg.corner_radius_top_right = 8
	bg.corner_radius_bottom_left = 8
	bg.corner_radius_bottom_right = 8
	var fg := StyleBoxFlat.new()
	fg.bg_color = color
	fg.corner_radius_top_left = 8
	fg.corner_radius_top_right = 8
	fg.corner_radius_bottom_left = 8
	fg.corner_radius_bottom_right = 8
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	ui_layer.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var top := HBoxContainer.new()
	var title := Label.new()
	title.text = "EMBER QUEST"
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color(1.0, 0.62, 0.1))
	top.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	gold_label = Label.new()
	gold_label.add_theme_font_size_override("font_size", 30)
	gold_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	top.add_child(gold_label)
	root.add_child(top)

	enemy_name_label = Label.new()
	enemy_name_label.add_theme_font_size_override("font_size", 36)
	enemy_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(enemy_name_label)
	enemy_hp_bar = _hp_bar(Color(0.92, 0.3, 0.3))
	root.add_child(enemy_hp_bar)
	enemy_hp_text = Label.new()
	enemy_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_hp_text.add_theme_font_size_override("font_size", 24)
	root.add_child(enemy_hp_text)

	banner_label = Label.new()
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.add_theme_font_size_override("font_size", 40)
	banner_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.25))
	root.add_child(banner_label)

	var mid_spacer := Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(mid_spacer)

	log_label = Label.new()
	log_label.add_theme_font_size_override("font_size", 24)
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_label.custom_minimum_size = Vector2(0, 110)
	root.add_child(log_label)

	hero_hp_bar = _hp_bar(Color(0.3, 0.85, 0.4))
	root.add_child(hero_hp_bar)
	hero_hp_text = Label.new()
	hero_hp_text.add_theme_font_size_override("font_size", 24)
	root.add_child(hero_hp_text)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	root.add_child(grid)
	var defs := [
		["attack", "Attack", Color(0.85, 0.45, 0.08)],
		["quick", "Quick Strike", Color(0.3, 0.45, 0.75)],
		["fireburst", "Fireburst", Color(0.8, 0.25, 0.12)],
		["evade", "Evasive Roll", Color(0.35, 0.6, 0.45)],
		["defend", "Defend", Color(0.4, 0.42, 0.55)],
		["potion", "Potion", Color(0.55, 0.3, 0.6)],
	]
	for d in defs:
		var b := Button.new()
		b.text = d[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_btn(b, d[2])
		var key: String = d[0]
		b.pressed.connect(func() -> void: _on_action(key))
		grid.add_child(b)
		buttons[key] = b

	next_button = Button.new()
	next_button.text = "Next foe"
	_style_btn(next_button, Color(0.85, 0.55, 0.08))
	next_button.visible = false
	next_button.pressed.connect(_on_next)
	root.add_child(next_button)

func _show_title() -> void:
	title_panel = PanelContainer.new()
	title_panel.anchor_left = 0.5
	title_panel.anchor_right = 0.5
	title_panel.anchor_top = 0.42
	title_panel.anchor_bottom = 0.42
	title_panel.offset_left = -320
	title_panel.offset_right = 320
	title_panel.offset_top = -150
	title_panel.offset_bottom = 150
	var vb := VBoxContainer.new()
	var t := Label.new()
	t.text = "EMBER QUEST"
	t.add_theme_font_size_override("font_size", 64)
	t.add_theme_color_override("font_color", Color(1.0, 0.62, 0.1))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var s := Label.new()
	s.text = "Godot 3D prototype — Ashen Glade"
	s.add_theme_font_size_override("font_size", 26)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(s)
	var begin := Button.new()
	begin.text = "Begin adventure"
	_style_btn(begin, Color(0.85, 0.5, 0.08))
	begin.pressed.connect(func() -> void:
		title_panel.queue_free()
		_new_battle())
	vb.add_child(begin)
	title_panel.add_child(vb)
	ui_layer.add_child(title_panel)
	_set_buttons_enabled(false)

func _set_buttons_enabled(on: bool) -> void:
	for k in buttons:
		(buttons[k] as Button).disabled = not on

# ---------------------------------------------------------------- battle flow
func _new_battle() -> void:
	_kill_idles()
	if enemy_node:
		enemy_node.queue_free()
	hero_node.position = hero_home
	hero_node.rotation = Vector3.ZERO
	hero_node.scale = Vector3.ONE
	logic.start_battle()
	var ename: String = logic.enemy_name()
	var path: String = ENEMY_ASSETS.get(ename, "res://assets/slime.glb")
	var h: float = ENEMY_HEIGHTS.get(ename, 1.2)
	enemy_node = _spawn_character(path, ENEMY_POS, h, false)
	enemy_anim = _find_anim_player(enemy_node)
	_start_idle(hero_node, hero_anim, true)
	_start_idle(enemy_node, enemy_anim, false)
	banner_label.text = ""
	next_button.visible = false
	_refresh_ui()
	_set_buttons_enabled(true)

func _refresh_ui() -> void:
	enemy_name_label.text = logic.enemy_name()
	enemy_hp_bar.max_value = logic.enemy_max_hp()
	enemy_hp_bar.value = logic.enemy_hp()
	enemy_hp_text.text = "Enemy HP  %d / %d" % [logic.enemy_hp(), logic.enemy_max_hp()]
	hero_hp_bar.max_value = logic.hero_max_hp()
	hero_hp_bar.value = logic.hero_hp()
	hero_hp_text.text = "Ash the Wanderer  Lv %d   HP %d / %d   Potions %d" % [logic.hero_level(), logic.hero_hp(), logic.hero_max_hp(), logic.hero_potions()]
	gold_label.text = "Gold %d   Gems %d" % [logic.hero_gold(), logic.hero_gems()]
	var lines := logic.battle_log()
	log_label.text = "\n".join(lines.slice(maxi(0, lines.size() - 3)))
	(buttons["quick"] as Button).text = "Quick Strike" + _cd_suffix(logic.quick_cooldown())
	(buttons["fireburst"] as Button).text = "Fireburst" + _cd_suffix(logic.fireburst_cooldown())
	(buttons["evade"] as Button).text = "Evasive Roll" + _cd_suffix(logic.evade_cooldown())
	(buttons["potion"] as Button).text = "Potion (%d)" % logic.hero_potions()

func _cd_suffix(cd: int) -> String:
	return " (%d)" % (cd - 1) if cd > 1 else ""

func _on_next() -> void:
	logic.start_next()
	_new_battle()

func _on_action(key: String) -> void:
	if busy:
		return
	busy = true
	_set_buttons_enabled(false)
	var events: Array = logic.act(key)
	await _play_events(events)
	_refresh_ui()
	if logic.battle_over():
		next_button.text = "Next foe" if logic.victory() else "Rest and retry"
		next_button.visible = true
	else:
		_set_buttons_enabled(true)
	busy = false

func _play_events(events: Array) -> void:
	for ev in events:
		var kind: String = ev.get("kind", "")
		match kind:
			"hero_strike":
				await _anim_strike(hero_node, enemy_node, enemy_home, ev)
			"hero_fireburst":
				await _anim_fireburst(ev)
			"hero_evade":
				await _anim_evade()
			"hero_defend":
				await _anim_defend()
			"hero_potion":
				_burst_at(heal_particles, hero_home + Vector3(0, 1.2, 0))
				_float_text("+%d" % int(ev.get("healed", 0)), hero_home + Vector3(0, 2.2, 0), Color(0.5, 1.0, 0.6))
				await get_tree().create_timer(0.55).timeout
			"enemy_strike":
				await _anim_strike(enemy_node, hero_node, hero_home, ev)
			"enemy_miss":
				_float_text("MISS", hero_home + Vector3(0, 2.2, 0), Color(0.85, 0.9, 1.0))
				await get_tree().create_timer(0.45).timeout
			"burn_tick":
				_burst_at(burst_particles, enemy_home + Vector3(0, 1.0, 0))
				_float_text("-%d burn" % int(ev.get("damage", 0)), enemy_home + Vector3(0, 2.0, 0), Color(1.0, 0.55, 0.2))
				await get_tree().create_timer(0.5).timeout
			"enemy_died":
				await _anim_death(enemy_node, enemy_anim)
				banner_label.text = "VICTORY!"
				_burst_at(heal_particles, enemy_home + Vector3(0, 1.4, 0))
			"hero_died":
				await _anim_death(hero_node, hero_anim)
				banner_label.text = "DEFEATED"
			"level_up":
				_float_text("LEVEL UP!", hero_home + Vector3(0, 2.6, 0), Color(1.0, 0.85, 0.3), true)
				_burst_at(heal_particles, hero_home + Vector3(0, 1.4, 0))
				await get_tree().create_timer(0.7).timeout
			_:
				await get_tree().create_timer(0.25).timeout

func _anim_strike(attacker: Node3D, defender: Node3D, defender_home: Vector3, ev: Dictionary) -> void:
	var crit: bool = ev.get("critical", false)
	var dmg: int = int(ev.get("damage", 0))
	var a_home := attacker.position
	var dir := signf(defender_home.x - a_home.x)
	# Anticipation pull-back
	var tw := create_tween()
	tw.tween_property(attacker, "position:x", a_home.x - dir * 0.35, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(attacker, "position:x", defender_home.x - dir * 0.85, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	_play_anim(hero_anim if attacker == hero_node else enemy_anim, ["attack", "bite_front", "weapon", "punch", "bite", "slash", "strike"])
	_burst_at(hit_particles, defender_home + Vector3(0, 1.1, 0))
	_flash(defender, Color(1.0, 0.5, 0.3))
	_play_anim(enemy_anim if defender == enemy_node else hero_anim, ["hitrecieve", "hitreact", "hit_a", "hit"])
	if crit:
		_camera_punch()
		_float_text("CRITICAL %d" % dmg, defender_home + Vector3(0, 2.3, 0), Color(1.0, 0.8, 0.2), true)
	else:
		_float_text("%d" % dmg, defender_home + Vector3(0, 2.1, 0), Color.WHITE)
	await _hit_stop(0.09 if crit else 0.06)
	# Defender knockback + squash
	var kb := create_tween()
	kb.tween_property(defender, "position:x", defender_home.x + dir * 0.4, 0.1)
	kb.parallel().tween_property(defender, "scale", Vector3(1.12, 0.82, 1.12), 0.1)
	kb.tween_property(defender, "position:x", defender_home.x, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	kb.parallel().tween_property(defender, "scale", Vector3.ONE, 0.22)
	var back := create_tween()
	back.tween_property(attacker, "position:x", a_home.x, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await kb.finished
	await get_tree().create_timer(0.12).timeout

func _anim_fireburst(ev: Dictionary) -> void:
	var tw := create_tween()
	tw.tween_property(hero_node, "position:y", 0.35, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(hero_node, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	_burst_at(burst_particles, enemy_home + Vector3(0, 1.1, 0))
	_flash(enemy_node, Color(1.0, 0.45, 0.1))
	var crit: bool = ev.get("critical", false)
	_float_text(("CRITICAL " if crit else "") + "%d" % int(ev.get("damage", 0)), enemy_home + Vector3(0, 2.2, 0), Color(1.0, 0.6, 0.2), crit)
	if crit:
		_camera_punch()
	await _hit_stop(0.07)
	await get_tree().create_timer(0.3).timeout

func _anim_evade() -> void:
	var tw := create_tween()
	tw.tween_property(hero_node, "rotation:z", TAU, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(hero_node, "position:x", hero_home.x - 0.7, 0.22)
	tw.tween_property(hero_node, "position:x", hero_home.x, 0.23)
	await tw.finished
	hero_node.rotation.z = 0.0

func _anim_defend() -> void:
	_play_anim(hero_anim, ["blocking", "block"])
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 0.95
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.5, 0.8, 1.0, 0.75)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = m
	ring.position = hero_home + Vector3(0, 1.0, 0)
	ring.rotation.x = deg_to_rad(90.0)
	add_child(ring)
	var tw := create_tween()
	tw.tween_property(ring, "scale", Vector3.ONE * 1.25, 0.4)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.4)
	tw.tween_callback(ring.queue_free)
	await get_tree().create_timer(0.45).timeout

func _anim_death(node: Node3D, ap: AnimationPlayer) -> void:
	if _play_anim(ap, ["death", "die", "defeat"]):
		await get_tree().create_timer(1.0).timeout
		return
	var tw := create_tween()
	tw.tween_property(node, "rotation:x", deg_to_rad(-88.0), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(node, "position:y", 0.25, 0.5)
	await tw.finished
	await get_tree().create_timer(0.3).timeout
