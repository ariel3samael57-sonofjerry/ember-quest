extends Node3D
## Ember Quest Godot 3D prototype — battle scene built entirely in code.
## Improvement pass (2026-12-10): characters first — unified materials/palette,
## 3/4 heroic facing, feet planted, per-character identity accents (knight plume
## + cape + bigger sword, goblin ears/dagger, glossy slime + core, ember wolf,
## obsidian warden mage), layered stage, ghost HP bars, turn banners, juice.
## Logic: GameLogic (game_logic.gd, ported from Kotlin BattleEngine).

const ASSET_HERO := "res://assets/hero.glb"
const ENEMY_ASSETS := {
	"Moss Slime": "res://assets/slime.glb",
	"Cave Goblin": "res://assets/goblin.glb",
	"Ember Wolf": "res://assets/wolf.glb",
	"Obsidian Warden": "res://assets/warden_mage.glb",
}
const ENEMY_HEIGHTS := {
	"Moss Slime": 1.02,
	"Cave Goblin": 1.38,
	"Ember Wolf": 1.2,
	"Obsidian Warden": 2.45,
}
const HERO_HEIGHT := 2.0
const HERO_POS := Vector3(-1.2, 0.0, 0.0)
const ENEMY_POS := Vector3(1.2, 0.0, 0.0)
const HERO_FACE_DEG := 66.0
const ENEMY_FACE_DEG := -66.0

var logic: GameLogic
var hero_node: Node3D
var enemy_node: Node3D
var hero_inst: Node3D
var enemy_inst: Node3D
var hero_anim: AnimationPlayer
var enemy_anim: AnimationPlayer
var hero_home := HERO_POS
var enemy_home := ENEMY_POS
var hero_blob: MeshInstance3D
var enemy_blob: MeshInstance3D
var camera: Camera3D
var cam_base_pos := Vector3(0.0, 2.1, 8.3)
var cam_look := Vector3(0.0, 0.92, 0.0)
var shake_amp := 0.0
var wolf_skel: Skeleton3D
var wolf_tail_bones: Array[int] = []
var hero_cape: Node3D
var hero_sword: Node3D
var cd_overlays: Dictionary = {}
var confetti_particles: GPUParticles3D
var dust_particles: GPUParticles3D
var busy := false
var buttons_locked := true
var rng := RandomNumberGenerator.new()
var idle_tweens: Array[Tween] = []
var hit_particles: GPUParticles3D
var heal_particles: GPUParticles3D
var burst_particles: GPUParticles3D
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var rim_light: SpotLight3D
var lineup_nodes: Array[Node3D] = []
var warden_rune: MeshInstance3D
var elapsed := 0.0

# UI refs
var ui_layer: CanvasLayer
var enemy_name_label: Label
var medallion_label: Label
var enemy_hp_bar: ProgressBar
var enemy_hp_ghost: ProgressBar
var enemy_hp_text: Label
var hero_hp_bar: ProgressBar
var hero_hp_ghost: ProgressBar
var hero_hp_text: Label
var log_label: RichTextLabel
var gold_label: Label
var banner_label: Label
var turn_label: Label
var vignette: TextureRect
var buttons: Dictionary = {}
var next_button: Button
var title_panel: PanelContainer
var title_glow_tween: Tween
var ghost_tweens: Array[Tween] = []

func _ready() -> void:
	rng.randomize()
	logic = GameLogic.new()
	_build_environment()
	_build_stage()
	hero_node = _spawn_character(ASSET_HERO, HERO_POS, HERO_HEIGHT, true, "hero")
	hero_inst = hero_node.get_child(0) as Node3D
	hero_anim = _find_anim_player(hero_node)
	_build_particles()
	_build_ui()
	_start_idle(hero_node, hero_anim, true)
	_show_title()

func _process(delta: float) -> void:
	elapsed += delta
	if camera:
		var t := elapsed
		var shake := Vector3.ZERO
		if shake_amp > 0.001:
			shake = Vector3(randf_range(-shake_amp, shake_amp), randf_range(-shake_amp, shake_amp), 0.0)
			shake_amp = move_toward(shake_amp, 0.0, delta * 0.55)
		camera.position = cam_base_pos + Vector3(sin(t * 0.22) * 0.1, sin(t * 0.33) * 0.045, 0.0) + shake
		camera.look_at(cam_look, Vector3.UP)
	# Wolf tail/ear micro-motion.
	if wolf_skel and is_instance_valid(wolf_skel):
		for i in wolf_tail_bones.size():
			var idx := wolf_tail_bones[i]
			var rest := wolf_skel.get_bone_rest(idx)
			var q := Quaternion(Vector3.RIGHT, sin(elapsed * 2.6 + float(i) * 0.7) * 0.16)
			wolf_skel.set_bone_pose_rotation(idx, rest.basis.get_rotation_quaternion() * q)
	# Cape secondary lag + weapon sway.
	if hero_cape and is_instance_valid(hero_cape):
		hero_cape.rotation.x = sin(elapsed * 1.4 - 0.6) * 0.07
	if hero_sword and is_instance_valid(hero_sword):
		hero_sword.rotation.z = sin(elapsed * 1.15) * 0.045
	# Blob shadows tighten/shrink as characters rise.
	_update_blob(hero_node, hero_blob)
	_update_blob(enemy_node, enemy_blob)
	if warden_rune and is_instance_valid(warden_rune):
		warden_rune.rotation.y += delta * 0.9
	# Low-HP heartbeat vignette.
	if vignette and logic:
		var frac := float(logic.hero_hp()) / maxf(1.0, float(logic.hero_max_hp()))
		if frac < 0.3 and not logic.battle_over():
			vignette.modulate.a = 0.35 + 0.3 * (0.5 + 0.5 * sin(elapsed * 5.2))
		else:
			vignette.modulate.a = 0.0

func _update_blob(node: Node3D, blob: MeshInstance3D) -> void:
	if node == null or blob == null or not is_instance_valid(blob):
		return
	var lift := clampf(node.position.y, 0.0, 1.2)
	var s := 1.0 - lift * 0.28
	blob.scale = Vector3(s, 1.0, s)
	var m := blob.material_override as StandardMaterial3D
	if m:
		m.albedo_color.a = 0.4 - lift * 0.18

# ---------------------------------------------------------------- environment
func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.015, 0.03, 0.025)
	sky_mat.sky_horizon_color = Color(0.07, 0.13, 0.09)
	sky_mat.ground_bottom_color = Color(0.01, 0.02, 0.015)
	sky_mat.ground_horizon_color = Color(0.06, 0.11, 0.07)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.42, 0.38)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.1, 0.07)
	env.fog_density = 0.014
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color(1.0, 0.88, 0.7)
	sun_light.light_energy = 1.55
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 1.6
	sun_light.directional_shadow_max_distance = 22.0
	sun_light.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	add_child(sun_light)

	rim_light = SpotLight3D.new()
	rim_light.light_color = Color(0.5, 0.78, 1.0)
	rim_light.light_energy = 3.4
	rim_light.spot_range = 20.0
	rim_light.spot_angle = 42.0
	rim_light.position = Vector3(0.0, 4.8, -6.5)
	add_child(rim_light)
	rim_light.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)

	var warm_fill := OmniLight3D.new()
	warm_fill.light_color = Color(1.0, 0.62, 0.32)
	warm_fill.light_energy = 0.55
	warm_fill.omni_range = 9.0
	warm_fill.position = Vector3(-3.5, 2.0, 3.2)
	add_child(warm_fill)

	camera = Camera3D.new()
	camera.position = cam_base_pos
	camera.fov = 48.0
	add_child(camera)
	camera.look_at(cam_look, Vector3.UP)

# ---------------------------------------------------------------- stage
func _mat(color: Color, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

func _unshaded(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _place_prop(fname: String, pos: Vector3, target_h: float, dark: float = 1.0) -> void:
	var scene: PackedScene = load("res://assets/props/" + fname)
	if scene == null:
		return
	var inst: Node3D = scene.instantiate()
	inst.position = pos
	inst.rotation.y = rng.randf_range(0.0, TAU)
	add_child(inst)
	var h := _node_height(inst)
	if h > 0.01:
		inst.scale = Vector3.ONE * (target_h / h)
	if dark < 1.0:
		_tint_all(inst, Color(dark, dark, dark))

func _tint_all(root: Node, mult: Color) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh:
				for i in mi.mesh.get_surface_count():
					var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
					if m:
						var dup := m.duplicate() as StandardMaterial3D
						dup.albedo_color = dup.albedo_color * mult
						mi.set_surface_override_material(i, dup)
		for c in cur.get_children():
			stack.append(c)

func _build_stage() -> void:
	var ground := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 8.5
	cyl.bottom_radius = 9.4
	cyl.height = 0.5
	cyl.radial_segments = 40
	ground.mesh = cyl
	ground.material_override = _mat(Color(0.045, 0.105, 0.06))
	ground.position = Vector3(0.0, -0.25, 0.0)
	add_child(ground)

	var disc := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 3.4
	disc_mesh.bottom_radius = 3.4
	disc_mesh.height = 0.06
	disc_mesh.radial_segments = 40
	disc.mesh = disc_mesh
	disc.material_override = _mat(Color(0.07, 0.155, 0.085))
	disc.position = Vector3(0.0, 0.03, 0.0)
	add_child(disc)

	# Ground texture variation: flattened patches in varied dark greens.
	var patch_colors := [Color(0.06, 0.13, 0.07), Color(0.09, 0.16, 0.08), Color(0.05, 0.11, 0.06), Color(0.1, 0.15, 0.07)]
	for i in 14:
		var p := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var r := rng.randf_range(0.5, 1.3)
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.02
		cm.radial_segments = 18
		p.mesh = cm
		p.material_override = _mat(patch_colors[i % patch_colors.size()])
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(1.2, 6.8)
		p.position = Vector3(cos(ang) * rad, 0.012, sin(ang) * rad * 0.7 - 0.6)
		add_child(p)

	# Far silhouette tree line (dark, value-separated backdrop).
	var far_trees := ["tree_tall_dark.glb", "tree_default_dark.glb", "tree_tall_dark.glb", "tree_oak_dark.glb", "tree_tall_dark.glb", "tree_default_dark.glb", "tree_tall_dark.glb", "tree_oak_dark.glb", "tree_tall_dark.glb", "tree_default_dark.glb", "tree_tall_dark.glb"]
	for i in far_trees.size():
		var x := -9.0 + float(i) * 1.8
		_place_prop(far_trees[i], Vector3(x, 0.0, -9.5 - float(i % 3) * 0.9), 5.2 + float(i % 4) * 0.7, 0.35)

	# Midground trees, varied scale/rotation.
	var trees := ["tree_oak.glb", "tree_oak_dark.glb", "tree_pineRoundC.glb", "tree_default_dark.glb", "tree_tall_dark.glb", "tree_oak_dark.glb", "tree_pineRoundC.glb", "tree_oak.glb", "tree_tall_dark.glb"]
	for i in trees.size():
		var ang := -2.3 + float(i) * 0.57
		var rad := 6.2 + float(i % 3) * 0.8
		_place_prop(trees[i], Vector3(sin(ang) * rad, 0.0, -abs(cos(ang)) * rad - 1.4), 3.4 + float(i % 4) * 0.6, 0.8)

	# Scatter: rocks, stump, mushrooms, bushes, flowers.
	var scatter := {
		"stone_largeA.glb": [Vector3(-3.6, 0, -2.2), 1.1], "rock_largeB.glb": [Vector3(3.9, 0, -2.6), 1.3],
		"rock_smallA.glb": [Vector3(2.8, 0, 1.8), 0.5], "stump_old.glb": [Vector3(-4.2, 0, 0.6), 0.7],
		"log.glb": [Vector3(4.4, 0, 0.9), 0.6], "mushroom_redGroup.glb": [Vector3(-2.9, 0, -3.1), 0.55],
		"plant_bush.glb": [Vector3(-3.2, 0, 2.4), 0.9], "plant_bushSmall.glb": [Vector3(3.3, 0, 2.8), 0.6],
		"grass_large.glb": [Vector3(-1.2, 0, -3.4), 0.8], "grass.glb": [Vector3(1.4, 0, -3.6), 0.6],
		"flower_purpleA.glb": [Vector3(0.2, 0, -3.2), 0.45],
	}
	for fname in scatter:
		var spec: Array = scatter[fname]
		_place_prop(fname, spec[0], float(spec[1]))

	# Extra flowers + mushrooms sprinkled on the disc edge.
	for i in 8:
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(2.6, 3.3)
		var f := "flower_purpleA.glb" if i % 2 == 0 else "mushroom_redGroup.glb"
		_place_prop(f, Vector3(cos(ang) * rad, 0.0, sin(ang) * rad * 0.75), rng.randf_range(0.3, 0.5))

	# Foreground framing: grass tufts + rocks at frame corners.
	_place_prop("grass_large.glb", Vector3(-3.9, 0, 3.4), 1.1)
	_place_prop("grass_large.glb", Vector3(4.1, 0, 3.2), 1.0)
	_place_prop("grass.glb", Vector3(-3.1, 0, 3.9), 0.7)
	_place_prop("grass.glb", Vector3(3.2, 0, 4.0), 0.65)
	_place_prop("rock_smallA.glb", Vector3(-4.5, 0, 2.6), 0.7)
	_place_prop("rock_smallA.glb", Vector3(4.6, 0, 2.4), 0.6)

	# Light shafts: cheap transparent cones.
	for i in 3:
		var shaft := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.35
		cm.bottom_radius = 1.15
		cm.height = 7.0
		cm.radial_segments = 12
		shaft.mesh = cm
		shaft.material_override = _unshaded(Color(1.0, 0.9, 0.6, 0.045))
		shaft.position = Vector3(-2.6 + float(i) * 2.6, 3.4, -3.4)
		shaft.rotation.z = deg_to_rad(14.0)
		add_child(shaft)

	# Worn dirt patch center stage.
	var dirt := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 2.1
	dm.bottom_radius = 2.3
	dm.height = 0.025
	dm.radial_segments = 26
	dirt.mesh = dm
	dirt.material_override = _mat(Color(0.16, 0.12, 0.07))
	dirt.position = Vector3(0.0, 0.055, 0.1)
	dirt.scale = Vector3(1.25, 1.0, 0.8)
	add_child(dirt)
	# Pebbles.
	for i in 7:
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(2.2, 5.6)
		_place_prop("rock_smallA.glb", Vector3(cos(ang) * rad, 0.0, sin(ang) * rad * 0.7), rng.randf_range(0.18, 0.34))
	# Distant hills.
	for i in 3:
		var hill := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 5.5 - float(i) * 0.8
		hm.height = (5.5 - float(i) * 0.8) * 2.0
		hill.mesh = hm
		hill.material_override = _mat(Color(0.03, 0.07, 0.045))
		hill.position = Vector3(-7.0 + float(i) * 7.0, -2.6, -15.0)
		hill.scale = Vector3(1.3, 0.55, 1.0)
		add_child(hill)
	# Moon.
	var moon := MeshInstance3D.new()
	var mm := SphereMesh.new()
	mm.radius = 0.85
	mm.height = 1.7
	moon.mesh = mm
	moon.material_override = _unshaded(Color(0.92, 0.95, 0.88))
	moon.position = Vector3(5.5, 7.5, -16.0)
	add_child(moon)
	# Stars (static particle field).
	var stars := GPUParticles3D.new()
	stars.amount = 90
	stars.lifetime = 30.0
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3.ZERO
	spm.initial_velocity_min = 0.0
	spm.initial_velocity_max = 0.0
	spm.gravity = Vector3.ZERO
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(11.0, 3.5, 0.5)
	spm.scale_min = 0.6
	spm.scale_max = 1.3
	stars.process_material = spm
	var sq := QuadMesh.new()
	sq.size = Vector2(0.05, 0.05)
	var sqm := _unshaded(Color(0.9, 0.95, 1.0, 0.8))
	sqm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sq.material = sqm
	stars.draw_pass_1 = sq
	stars.position = Vector3(0.0, 7.0, -15.5)
	add_child(stars)
	# Ground mist layers.
	for i in 2:
		var mist := MeshInstance3D.new()
		var pm2 := PlaneMesh.new()
		pm2.size = Vector2(13.0, 7.0)
		mist.mesh = pm2
		mist.material_override = _unshaded(Color(0.75, 0.85, 0.78, 0.05 + float(i) * 0.02))
		mist.position = Vector3(0.0, 0.22 + float(i) * 0.3, -1.5)
		add_child(mist)
	# Falling leaves.
	var leaves := GPUParticles3D.new()
	leaves.amount = 22
	leaves.lifetime = 7.0
	var lpm := ParticleProcessMaterial.new()
	lpm.direction = Vector3(0.25, -1, 0)
	lpm.spread = 18.0
	lpm.initial_velocity_min = 0.35
	lpm.initial_velocity_max = 0.7
	lpm.gravity = Vector3(0, -0.25, 0)
	lpm.orbit_velocity_min = 0.15
	lpm.orbit_velocity_max = 0.4
	lpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	lpm.emission_box_extents = Vector3(5.0, 0.4, 3.0)
	lpm.scale_min = 0.7
	lpm.scale_max = 1.2
	leaves.process_material = lpm
	var lq := QuadMesh.new()
	lq.size = Vector2(0.09, 0.07)
	var lqm := _unshaded(Color(0.45, 0.62, 0.25, 0.85))
	lqm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	lq.material = lqm
	leaves.draw_pass_1 = lq
	leaves.position = Vector3(0.0, 4.6, -0.8)
	add_child(leaves)
	# Stage pool of light.
	var pool := SpotLight3D.new()
	pool.light_color = Color(1.0, 0.9, 0.72)
	pool.light_energy = 1.15
	pool.spot_range = 14.0
	pool.spot_angle = 34.0
	pool.position = Vector3(0.0, 7.5, 1.2)
	add_child(pool)
	pool.look_at(Vector3(0.0, 0.0, 0.0), Vector3.UP)

	# Fireflies with varied motion.
	var motes := GPUParticles3D.new()
	motes.amount = 48
	motes.lifetime = 6.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.06
	pm.initial_velocity_max = 0.3
	pm.gravity = Vector3.ZERO
	pm.orbit_velocity_min = 0.05
	pm.orbit_velocity_max = 0.22
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(4.5, 1.6, 3.0)
	pm.scale_min = 0.5
	pm.scale_max = 1.1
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
func _node_aabb(n: Node) -> AABB:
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
	return aabb if not first else AABB()

func _node_height(n: Node) -> float:
	return _node_aabb(n).size.y

func _find_node_named(root: Node, want: String) -> Node:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur.name == want:
			return cur
		for c in cur.get_children():
			stack.append(c)
	return null

func _find_skeleton(root: Node) -> Skeleton3D:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Skeleton3D:
			return cur
		for c in cur.get_children():
			stack.append(c)
	return null

func _bone_attach(inst: Node3D, bone_candidates: Array[String]) -> BoneAttachment3D:
	var skel := _find_skeleton(inst)
	if skel == null:
		return null
	for want in bone_candidates:
		for i in skel.get_bone_count():
			if skel.get_bone_name(i).to_lower() == want.to_lower():
				var att := BoneAttachment3D.new()
				att.bone_name = skel.get_bone_name(i)
				skel.add_child(att)
				return att
	return null

func _each_mesh(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			out.append(cur as MeshInstance3D)
		for c in cur.get_children():
			stack.append(c)
	return out

## Unified material treatment: every character gets the same roughness/specular
## language; per-character palette tweaks come from `tweaks` (material name ->
## dict with optional albedo (multiply), set_albedo, roughness, emission, alpha).
func _apply_style(inst: Node3D, tweaks: Dictionary) -> void:
	for mi in _each_mesh(inst):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m == null:
				continue
			var dup := m.duplicate() as StandardMaterial3D
			dup.roughness = 0.82
			dup.metallic = 0.0
			dup.metallic_specular = 0.35
			var tw: Dictionary = tweaks.get(m.resource_name, {})
			if tw.is_empty():
				tw = tweaks.get("*", {})
			if tw.has("set_albedo"):
				dup.albedo_color = tw["set_albedo"]
			elif tw.has("albedo"):
				dup.albedo_color = dup.albedo_color * (tw["albedo"] as Color)
			if tw.has("roughness"):
				dup.roughness = float(tw["roughness"])
			if tw.has("emission"):
				dup.emission_enabled = true
				dup.emission = tw["emission"]
				dup.emission_energy_multiplier = float(tw.get("emission_energy", 1.2))
			if tw.has("alpha"):
				dup.albedo_color.a = float(tw["alpha"])
				dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			if tw.has("clearcoat"):
				dup.clearcoat_enabled = true
				dup.clearcoat = float(tw["clearcoat"])
			mi.set_surface_override_material(i, dup)

func _spawn_character(path: String, pos: Vector3, target_h: float, is_hero: bool, kind: String) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	var scene: PackedScene = load(path)
	if scene == null:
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
	_style_character(inst, kind)
	var h := _node_height(inst)
	if h > 0.01:
		inst.scale = Vector3.ONE * (target_h / h)
	inst.rotation.y = deg_to_rad(HERO_FACE_DEG if is_hero else ENEMY_FACE_DEG)
	# Feet planted: shift so the lowest point sits on the ground plane.
	var aabb := _node_aabb(inst)
	inst.position.y -= (aabb.position.y - pos.y)
	# Blob contact shadow (in addition to real shadows) for grounding.
	var blob := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = target_h * 0.36
	bm.bottom_radius = target_h * 0.36
	bm.height = 0.02
	blob.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0, 0, 0, 0.4)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blob.material_override = bmat
	blob.position.y = 0.045
	holder.add_child(blob)
	if is_hero:
		hero_blob = blob
	else:
		enemy_blob = blob
	return holder

func _style_character(inst: Node3D, kind: String) -> void:
	match kind:
		"hero":
			_hide_hero_variants(inst)
			_apply_style(inst, {"*": {"albedo": Color(1.06, 1.0, 0.94)}})
			# Cape: deep red with a hint of emissive trim so it reads against dark stage.
			var cape := _find_node_named(inst, "Knight_Cape") as MeshInstance3D
			hero_cape = cape
			if cape:
				var cm := _mat(Color(0.5, 0.06, 0.09), 0.9)
				cm.emission_enabled = true
				cm.emission = Color(0.45, 0.04, 0.05)
				cm.emission_energy_multiplier = 0.35
				cape.material_override = cm
			# Bigger sword so it reads at idle.
			var sword := _find_node_named(inst, "1H_Sword") as Node3D
			hero_sword = sword
			if sword:
				sword.scale = sword.scale * 1.25
			# Helmet plume + glowing visor slit for face readability.
			var head_att := _bone_attach(inst, ["head"])
			if head_att:
				var plume := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.11
				sm.height = 0.18
				plume.mesh = sm
				plume.material_override = _mat(Color(0.75, 0.1, 0.12), 0.85)
				plume.scale = Vector3(0.6, 1.7, 2.6)
				plume.position = Vector3(0.0, 0.5, -0.02)
				plume.rotation.x = deg_to_rad(-18.0)
				head_att.add_child(plume)
				var visor := MeshInstance3D.new()
				var vm := BoxMesh.new()
				vm.size = Vector3(0.18, 0.03, 0.02)
				visor.mesh = vm
				var vmat := _mat(Color(0.1, 0.05, 0.0), 0.4)
				vmat.emission_enabled = true
				vmat.emission = Color(1.0, 0.62, 0.15)
				vmat.emission_energy_multiplier = 2.4
				visor.material_override = vmat
				visor.position = Vector3(0.0, 0.13, 0.21)
				head_att.add_child(visor)
		"Moss Slime":
			_apply_style(inst, {
				"Main": {"set_albedo": Color(0.32, 0.78, 0.3, 0.9), "roughness": 0.16, "clearcoat": 0.7, "alpha": 0.9},
				"Main_Dark": {"set_albedo": Color(0.16, 0.45, 0.18), "roughness": 0.3},
				"Horns": {"set_albedo": Color(0.72, 0.55, 0.3)},
				"Eyes": {"set_albedo": Color(0.05, 0.05, 0.08), "roughness": 0.2},
			})
			# Inner core visible through the glossy translucent body.
			var core := MeshInstance3D.new()
			var csm := SphereMesh.new()
			csm.radius = 0.16
			csm.height = 0.32
			core.mesh = csm
			var cmat := _mat(Color(0.4, 0.9, 0.35), 0.3)
			cmat.emission_enabled = true
			cmat.emission = Color(0.45, 1.0, 0.35)
			cmat.emission_energy_multiplier = 1.6
			core.material_override = cmat
			core.position = Vector3(0.0, 0.34, 0.0)
			inst.add_child(core)
		"Cave Goblin":
			# Orc restyled into a goblin: saturated green skin, darker gear, gold accent.
			_apply_style(inst, {
				"Orc_Main": {"set_albedo": Color(0.36, 0.66, 0.24)},
				"Orc_Secondary": {"set_albedo": Color(0.2, 0.42, 0.16)},
				"Orc_Mouth": {"set_albedo": Color(0.4, 0.14, 0.14)},
				"Belt": {"set_albedo": Color(0.35, 0.22, 0.12)},
				"Orc_Hair": {"set_albedo": Color(0.12, 0.09, 0.06)},
				"Gold": {"set_albedo": Color(0.95, 0.75, 0.25), "roughness": 0.35},
				"Eye_White": {"set_albedo": Color(0.95, 0.95, 0.9), "roughness": 0.25},
				"Eye_Black": {"set_albedo": Color(0.04, 0.04, 0.05), "roughness": 0.2},
				"Metal": {"set_albedo": Color(0.65, 0.68, 0.72), "roughness": 0.35},
				"Wood": {"set_albedo": Color(0.4, 0.27, 0.15)},
			})
			# Long goblin ears on the head bone.
			var head_att := _bone_attach(inst, ["Head"])
			if head_att:
				var bs := head_att.global_transform.basis.x.length()
				var inv := 1.0 / bs if bs > 0.001 else 1.0
				for side in [-1.0, 1.0]:
					var ear := MeshInstance3D.new()
					var em := CylinderMesh.new()
					em.top_radius = 0.005
					em.bottom_radius = 0.05
					em.height = 0.34
					ear.mesh = em
					ear.material_override = _mat(Color(0.36, 0.66, 0.24), 0.8)
					ear.position = Vector3(side * 0.17, 0.16, 0.0) * inv
					ear.scale = Vector3.ONE * inv
					ear.rotation.z = deg_to_rad(side * -62.0)
					head_att.add_child(ear)
			# Dagger in the right hand.
			var hand_att := _bone_attach(inst, ["Hand.R", "LowerArm.R"])
			if hand_att:
				var bs2 := hand_att.global_transform.basis.x.length()
				var inv2 := 1.0 / bs2 if bs2 > 0.001 else 1.0
				var blade := MeshInstance3D.new()
				var bmesh := BoxMesh.new()
				bmesh.size = Vector3(0.03, 0.3, 0.07)
				blade.mesh = bmesh
				blade.material_override = _mat(Color(0.78, 0.8, 0.85), 0.3)
				blade.position = Vector3(0.0, 0.16, 0.0) * inv2
				blade.scale = Vector3.ONE * inv2
				hand_att.add_child(blade)
				var grip := MeshInstance3D.new()
				var gmesh := CylinderMesh.new()
				gmesh.top_radius = 0.025
				gmesh.bottom_radius = 0.025
				gmesh.height = 0.12
				grip.mesh = gmesh
				grip.material_override = _mat(Color(0.35, 0.22, 0.12), 0.85)
				grip.scale = Vector3.ONE * inv2
				hand_att.add_child(grip)
		"Ember Wolf":
			wolf_skel = _find_skeleton(inst)
			wolf_tail_bones.clear()
			if wolf_skel:
				for i in wolf_skel.get_bone_count():
					var bn := wolf_skel.get_bone_name(i).to_lower()
					if bn.contains("tail") or bn.contains("ear"):
						wolf_tail_bones.append(i)
			_apply_style(inst, {
				"Main": {"set_albedo": Color(0.17, 0.14, 0.13)},
				"Main_Light": {"set_albedo": Color(0.45, 0.3, 0.2)},
				"Eyes_Black": {"set_albedo": Color(0.2, 0.08, 0.0), "emission": Color(1.0, 0.45, 0.08), "emission_energy": 2.2},
				"Nose": {"set_albedo": Color(0.08, 0.07, 0.07), "roughness": 0.3},
			})
			# Ember mane: glowing cones along the spine (inst-local space).
			var aabb := _node_aabb(inst)
			var along_x := aabb.size.x >= aabb.size.z
			var span := (aabb.size.x if along_x else aabb.size.z) * 0.42
			for i in 5:
				var spike := MeshInstance3D.new()
				var sm := CylinderMesh.new()
				sm.top_radius = 0.004
				sm.bottom_radius = 0.045
				sm.height = 0.16
				spike.mesh = sm
				var smat := _mat(Color(0.85, 0.35, 0.08), 0.6)
				smat.emission_enabled = true
				smat.emission = Color(1.0, 0.42, 0.08)
				smat.emission_energy_multiplier = 1.8
				spike.material_override = smat
				var t := -span + (2.0 * span) * float(i) / 4.0
				var center := aabb.get_center()
				if along_x:
					spike.position = Vector3(center.x + t, aabb.position.y + aabb.size.y * 0.94, center.z)
				else:
					spike.position = Vector3(center.x, aabb.position.y + aabb.size.y * 0.94, center.z + t)
				spike.rotation.z = deg_to_rad(-12.0)
				inst.add_child(spike)
			# Drifting ember motes around the wolf.
			var embers := GPUParticles3D.new()
			embers.amount = 14
			embers.lifetime = 1.6
			var epm := ParticleProcessMaterial.new()
			epm.direction = Vector3(0, 1, 0)
			epm.spread = 25.0
			epm.initial_velocity_min = 0.15
			epm.initial_velocity_max = 0.4
			epm.gravity = Vector3.ZERO
			epm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			epm.emission_box_extents = Vector3(0.35, 0.15, 0.35)
			embers.process_material = epm
			var eq := QuadMesh.new()
			eq.size = Vector2(0.03, 0.03)
			var eqm := _unshaded(Color(1.0, 0.5, 0.12, 0.85))
			eqm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			eq.material = eqm
			embers.draw_pass_1 = eq
			embers.position = Vector3(0.0, 0.75, 0.0)
			inst.add_child(embers)
		"Obsidian Warden":
			# KayKit Mage restyled as an obsidian construct: dark blue-black
			# multiply over the texture, emissive cyan core + staff orb + rune ring.
			for hide_name in ["Spellbook", "Spellbook_open", "1H_Wand"]:
				var hn := _find_node_named(inst, hide_name) as Node3D
				if hn:
					hn.visible = false
			_apply_style(inst, {"*": {"albedo": Color(0.3, 0.34, 0.52), "roughness": 0.55}})
			var chest_att := _bone_attach(inst, ["chest"])
			if chest_att:
				var core := MeshInstance3D.new()
				var csm := SphereMesh.new()
				csm.radius = 0.07
				csm.height = 0.14
				core.mesh = csm
				var cmat := _mat(Color(0.1, 0.3, 0.4), 0.3)
				cmat.emission_enabled = true
				cmat.emission = Color(0.25, 0.85, 1.0)
				cmat.emission_energy_multiplier = 2.6
				core.material_override = cmat
				core.position = Vector3(0.0, 0.05, 0.16)
				chest_att.add_child(core)
			var hand_att := _bone_attach(inst, ["hand.r", "handslot.r"])
			if hand_att:
				var orb := MeshInstance3D.new()
				var osm := SphereMesh.new()
				osm.radius = 0.08
				osm.height = 0.16
				orb.mesh = osm
				var omat := _mat(Color(0.1, 0.3, 0.4), 0.25)
				omat.emission_enabled = true
				omat.emission = Color(0.3, 0.9, 1.0)
				omat.emission_energy_multiplier = 3.0
				orb.material_override = omat
				orb.position = Vector3(0.0, 0.95, 0.0)
				hand_att.add_child(orb)
				var glow := OmniLight3D.new()
				glow.light_color = Color(0.3, 0.85, 1.0)
				glow.light_energy = 0.9
				glow.omni_range = 3.2
				glow.position = orb.position
				hand_att.add_child(glow)
			# Rune ring at the feet (rotates in _process).
			warden_rune = MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.62
			tm.outer_radius = 0.72
			warden_rune.mesh = tm
			var rmat := _mat(Color(0.1, 0.3, 0.4), 0.4)
			rmat.emission_enabled = true
			rmat.emission = Color(0.25, 0.8, 1.0)
			rmat.emission_energy_multiplier = 1.8
			warden_rune.material_override = rmat
			warden_rune.position = Vector3(0.0, 0.06, 0.0)
			warden_rune.rotation.x = deg_to_rad(90.0)
			inst.add_child(warden_rune)

func _hide_hero_variants(root: Node) -> void:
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
				ap.play(have, 0.15)
				return true
	return false

func _start_idle(node: Node3D, ap: AnimationPlayer, is_hero: bool) -> void:
	_play_anim(ap, ["idle", "breath", "stand"])
	# Breathing + weight shift layered over the skeletal idle (feet stay planted:
	# micro scale on the inner model, tiny holder sway).
	var inst := node.get_child(0) as Node3D if node.get_child_count() > 0 else node
	var tw := create_tween().bind_node(node).set_loops()
	var amp := 0.02 if is_hero else 0.03
	tw.tween_property(node, "position:y", amp, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "position:y", 0.0, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	idle_tweens.append(tw)
	if inst:
		var base_sy := inst.scale.y
		var tw2 := create_tween().bind_node(inst).set_loops()
		tw2.tween_property(inst, "scale:y", base_sy * 1.018, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw2.tween_property(inst, "scale:y", base_sy, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		idle_tweens.append(tw2)

func _start_slime_squash() -> void:
	if enemy_inst == null:
		return
	var base := enemy_inst.scale
	var tw := create_tween().bind_node(enemy_inst).set_loops()
	tw.tween_property(enemy_inst, "scale", Vector3(base.x * 1.07, base.y * 0.9, base.z * 1.07), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(enemy_inst, "scale", Vector3(base.x * 0.96, base.y * 1.06, base.z * 0.96), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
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
	hit_particles = _make_burst(Color(1.0, 0.75, 0.3), 22, 3.2, 0.05)
	heal_particles = _make_burst(Color(0.45, 1.0, 0.55), 26, 1.6, 0.045)
	burst_particles = _make_burst(Color(1.0, 0.45, 0.15), 36, 4.2, 0.07)
	dust_particles = _make_burst(Color(0.62, 0.55, 0.42, 0.7), 20, 1.3, 0.06)
	confetti_particles = _make_burst(Color(1.0, 0.8, 0.25), 40, 3.4, 0.055)
	var cpm := confetti_particles.process_material as ParticleProcessMaterial
	cpm.color_ramp = _confetti_ramp()

func _confetti_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	g.colors = PackedColorArray([Color(1, 0.6, 0.15), Color(0.4, 0.85, 1), Color(0.55, 1, 0.5), Color(1, 0.45, 0.75)])
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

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
	l.scale = Vector3.ONE * 0.55
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector3.ONE * 1.18, 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector3.ONE, 0.1)
	var tw2 := create_tween().set_parallel(true)
	tw2.tween_property(l, "position:y", pos.y + 1.1, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw2.tween_property(l, "modulate:a", 0.0, 0.95).set_delay(0.2)
	tw2.chain().tween_callback(l.queue_free)

func _flash(node: Node3D, color: Color) -> void:
	var mats: Array[StandardMaterial3D] = []
	for mi in _each_mesh(node):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i) as StandardMaterial3D
			if m == null:
				m = mi.mesh.surface_get_material(i) as StandardMaterial3D
			if m:
				var dup := m.duplicate() as StandardMaterial3D
				dup.emission_enabled = true
				dup.emission = color
				dup.emission_energy_multiplier = 2.2
				mi.set_surface_override_material(i, dup)
				mats.append(dup)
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
	tw.tween_property(camera, "fov", 34.0, 0.09)
	tw.tween_property(camera, "fov", 48.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# ---------------------------------------------------------------- UI
func _style_btn(b: Button, bg: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = 14
	sb.corner_radius_top_right = 14
	sb.corner_radius_bottom_left = 14
	sb.corner_radius_bottom_right = 14
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	sb.shadow_size = 6
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_offset = Vector2(0, 3)
	b.custom_minimum_size = Vector2(0, 178)
	b.add_theme_stylebox_override("normal", sb)
	var sb2 := sb.duplicate() as StyleBoxFlat
	sb2.bg_color = bg.lightened(0.15)
	b.add_theme_stylebox_override("hover", sb2)
	b.add_theme_stylebox_override("pressed", sb2)
	var sbd := sb.duplicate() as StyleBoxFlat
	sbd.bg_color = bg.darkened(0.45)
	b.add_theme_stylebox_override("disabled", sbd)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.55))
	b.add_theme_font_size_override("font_size", 46)
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)

func _hp_bar(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 100
	bar.custom_minimum_size = Vector2(0, 46)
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

func _hp_stack(color: Color) -> Array:
	# Ghost (white trailing) bar behind the real bar.
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 46)
	var ghost := _hp_bar(Color(0.95, 0.95, 0.95, 0.9))
	ghost.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(ghost)
	var bar := _hp_bar(color)
	bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(bar)
	return [holder, bar, ghost]

func _set_hp(bar: ProgressBar, ghost: ProgressBar, value: int, maxv: int) -> void:
	bar.max_value = maxv
	ghost.max_value = maxv
	var old := bar.value
	bar.value = value
	if value < old:
		var tw := create_tween()
		tw.tween_interval(0.45)
		tw.tween_property(ghost, "value", float(value), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ghost_tweens.append(tw)
	else:
		ghost.value = value

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	# Low-HP vignette (radial red edges).
	vignette = TextureRect.new()
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.55, 1.0])
	grad.colors = PackedColorArray([Color(0.6, 0.0, 0.0, 0.0), Color(0.6, 0.0, 0.0, 0.85)])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	gtex.width = 256
	gtex.height = 256
	vignette.texture = gtex
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.modulate.a = 0.0
	ui_layer.add_child(vignette)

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
	gold_label.add_theme_font_size_override("font_size", 34)
	gold_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	top.add_child(gold_label)
	root.add_child(top)

	# Enemy plate: medallion (initial) + name/level.
	var plate := HBoxContainer.new()
	plate.alignment = BoxContainer.ALIGNMENT_CENTER
	plate.add_theme_constant_override("separation", 14)
	var medallion := Panel.new()
	medallion.custom_minimum_size = Vector2(84, 84)
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0.16, 0.3, 0.18)
	msb.border_color = Color(1.0, 0.75, 0.3)
	msb.set_border_width_all(4)
	msb.set_corner_radius_all(42)
	msb.shadow_size = 5
	msb.shadow_color = Color(0, 0, 0, 0.45)
	medallion.add_theme_stylebox_override("panel", msb)
	medallion_label = Label.new()
	medallion_label.text = "S"
	medallion_label.add_theme_font_size_override("font_size", 48)
	medallion_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	medallion_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	medallion_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	medallion.add_child(medallion_label)
	plate.add_child(medallion)
	enemy_name_label = Label.new()
	enemy_name_label.add_theme_font_size_override("font_size", 46)
	enemy_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plate.add_child(enemy_name_label)
	root.add_child(plate)
	var estack := _hp_stack(Color(0.92, 0.3, 0.3))
	root.add_child(estack[0])
	enemy_hp_bar = estack[1]
	enemy_hp_ghost = estack[2]
	enemy_hp_text = Label.new()
	enemy_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_hp_text.add_theme_font_size_override("font_size", 32)
	root.add_child(enemy_hp_text)

	banner_label = Label.new()
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.add_theme_font_size_override("font_size", 54)
	banner_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.25))
	root.add_child(banner_label)

	turn_label = Label.new()
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn_label.add_theme_font_size_override("font_size", 36)
	turn_label.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0))
	turn_label.modulate.a = 0.0
	root.add_child(turn_label)

	var mid_spacer := Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(mid_spacer)

	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.fit_content = true
	log_label.scroll_active = false
	log_label.add_theme_font_size_override("normal_font_size", 32)
	log_label.custom_minimum_size = Vector2(0, 150)
	root.add_child(log_label)

	var hstack := _hp_stack(Color(0.3, 0.85, 0.4))
	root.add_child(hstack[0])
	hero_hp_bar = hstack[1]
	hero_hp_ghost = hstack[2]
	hero_hp_text = Label.new()
	hero_hp_text.add_theme_font_size_override("font_size", 32)
	root.add_child(hero_hp_text)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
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
		b.pressed.connect(func() -> void:
			_pop_button(b)
			_on_action(key))
		# Cooldown sweep overlay (dark veil shrinking as cooldown drains).
		var veil := ColorRect.new()
		veil.color = Color(0, 0, 0, 0.34)
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		veil.anchor_left = 0.0
		veil.anchor_right = 1.0
		veil.anchor_top = 1.0
		veil.anchor_bottom = 1.0
		veil.offset_top = 0.0
		veil.offset_bottom = 0.0
		b.add_child(veil)
		cd_overlays[key] = veil
		grid.add_child(b)
		buttons[key] = b

	next_button = Button.new()
	next_button.text = "Next foe"
	_style_btn(next_button, Color(0.85, 0.55, 0.08))
	next_button.visible = false
	next_button.pressed.connect(_on_next)
	root.add_child(next_button)

func _pop_button(b: Button) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2.ONE * 0.92, 0.06)
	tw.tween_property(b, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _show_turn(text: String) -> void:
	turn_label.text = text
	var tw := create_tween()
	tw.tween_property(turn_label, "modulate:a", 1.0, 0.18)
	tw.tween_interval(0.85)
	tw.tween_property(turn_label, "modulate:a", 0.0, 0.35)

func _show_title() -> void:
	title_panel = PanelContainer.new()
	title_panel.anchor_left = 0.5
	title_panel.anchor_right = 0.5
	title_panel.anchor_top = 0.4
	title_panel.anchor_bottom = 0.4
	title_panel.offset_left = -340
	title_panel.offset_right = 340
	title_panel.offset_top = -170
	title_panel.offset_bottom = 170
	var vb := VBoxContainer.new()
	var t := Label.new()
	t.text = "EMBER QUEST"
	t.add_theme_font_size_override("font_size", 68)
	t.add_theme_color_override("font_color", Color(1.0, 0.62, 0.1))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	# Animated logo glow.
	title_glow_tween = create_tween().bind_node(t).set_loops()
	title_glow_tween.tween_property(t, "modulate", Color(1.25, 1.15, 0.85), 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	title_glow_tween.tween_property(t, "modulate", Color(1.0, 0.82, 0.6), 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var s := Label.new()
	s.text = "Godot 3D prototype — Ashen Glade"
	s.add_theme_font_size_override("font_size", 26)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(s)
	var tap := Label.new()
	tap.text = "Tap to start"
	tap.add_theme_font_size_override("font_size", 30)
	tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(tap)
	var blink := create_tween().bind_node(tap).set_loops()
	blink.tween_property(tap, "modulate:a", 0.25, 0.7)
	blink.tween_property(tap, "modulate:a", 1.0, 0.7)
	var ver := Label.new()
	ver.text = "Prototype v2 — Godot 3D"
	ver.add_theme_font_size_override("font_size", 22)
	ver.add_theme_color_override("font_color", Color(0.75, 0.78, 0.8))
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(ver)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.05, 0.09, 0.07, 0.92)
	psb.set_corner_radius_all(20)
	psb.shadow_size = 10
	psb.shadow_color = Color(0, 0, 0, 0.55)
	psb.shadow_offset = Vector2(0, 4)
	title_panel.add_theme_stylebox_override("panel", psb)
	title_panel.add_child(vb)
	title_panel.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			_begin_from_title())
	ui_layer.add_child(title_panel)
	_set_buttons_enabled(false)

func _begin_from_title() -> void:
	if title_panel and is_instance_valid(title_panel):
		title_panel.queue_free()
		title_panel = null
	if title_glow_tween:
		title_glow_tween.kill()
	_new_battle()

func _set_buttons_enabled(on: bool) -> void:
	buttons_locked = not on
	for k in buttons:
		(buttons[k] as Button).disabled = not on
	if on and logic:
		_update_cooldown_ui("quick", logic.quick_cooldown(), 2, logic.can_use_quick_strike())
		_update_cooldown_ui("fireburst", logic.fireburst_cooldown(), 3, logic.can_use_fireburst())
		_update_cooldown_ui("evade", logic.evade_cooldown(), 3, logic.can_use_evade())
		_update_cooldown_ui("potion", 0 if logic.can_use_potion() else 1, 1, logic.can_use_potion())

# ---------------------------------------------------------------- battle flow
func _new_battle() -> void:
	_kill_idles()
	warden_rune = null
	if enemy_node:
		enemy_node.queue_free()
	hero_node.position = hero_home
	hero_node.rotation = Vector3.ZERO
	hero_node.scale = Vector3.ONE
	logic.start_battle()
	var ename: String = logic.enemy_name()
	var path: String = ENEMY_ASSETS.get(ename, "res://assets/slime.glb")
	var h: float = ENEMY_HEIGHTS.get(ename, 1.2)
	enemy_node = _spawn_character(path, ENEMY_POS + Vector3(3.2, 0, 0), h, false, ename)
	enemy_inst = enemy_node.get_child(0) as Node3D
	enemy_anim = _find_anim_player(enemy_node)
	_start_idle(hero_node, hero_anim, true)
	_start_idle(enemy_node, enemy_anim, false)
	if ename == "Moss Slime":
		_start_slime_squash()
	banner_label.text = ""
	next_button.visible = false
	_refresh_ui(true)
	_set_buttons_enabled(false)
	# Enemy intro: hop/slide in + name banner.
	_show_turn("%s  Lv %d" % [ename, _enemy_level()])
	var tw := create_tween()
	tw.tween_property(enemy_node, "position:x", ENEMY_POS.x, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(enemy_node, "position:y", 0.55, 0.27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(enemy_node, "position:y", 0.0, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await tw.finished
	_burst_at(dust_particles, ENEMY_POS + Vector3(0, 0.12, 0))
	shake_amp = 0.03
	_show_turn("Your turn")
	_set_buttons_enabled(true)

func _enemy_level() -> int:
	if logic.enemy.has("level"):
		return int(logic.enemy["level"])
	return logic.hero_level()

func _refresh_ui(reset_ghost: bool = false) -> void:
	enemy_name_label.text = "%s   Lv %d" % [logic.enemy_name(), _enemy_level()]
	if medallion_label:
		medallion_label.text = logic.enemy_name().substr(0, 1)
	if reset_ghost:
		enemy_hp_ghost.value = logic.enemy_hp()
		hero_hp_ghost.value = logic.hero_hp()
	_set_hp(enemy_hp_bar, enemy_hp_ghost, logic.enemy_hp(), logic.enemy_max_hp())
	enemy_hp_text.text = "Enemy HP  %d / %d" % [logic.enemy_hp(), logic.enemy_max_hp()]
	_set_hp(hero_hp_bar, hero_hp_ghost, logic.hero_hp(), logic.hero_max_hp())
	hero_hp_text.text = "Ash the Wanderer  Lv %d   HP %d / %d   Potions %d" % [logic.hero_level(), logic.hero_hp(), logic.hero_max_hp(), logic.hero_potions()]
	gold_label.text = "● Gold %d    ◆ Gems %d" % [logic.hero_gold(), logic.hero_gems()]
	var lines := logic.battle_log()
	var tail: Array = lines.slice(maxi(0, lines.size() - 3))
	var bb := ""
	var num_re := RegEx.new()
	num_re.compile("(\\d+)")
	for i in tail.size():
		var a := 0.45 + 0.55 * float(i + 1) / float(maxi(1, tail.size()))
		var line := String(tail[i])
		var newest := i == tail.size() - 1
		if newest:
			var num_color := "#ffb347" if not line.contains("heal") and not line.contains("restore") else "#7dff8a"
			line = num_re.sub(line, "[color=%s]$1[/color]" % num_color, true)
		bb += "[color=#ffffff%02x]%s[/color]\n" % [int(a * 255.0), line]
	log_label.text = bb
	(buttons["quick"] as Button).text = "Quick Strike" + _cd_suffix(logic.quick_cooldown())
	(buttons["fireburst"] as Button).text = "Fireburst" + _cd_suffix(logic.fireburst_cooldown())
	(buttons["evade"] as Button).text = "Evasive Roll" + _cd_suffix(logic.evade_cooldown())
	(buttons["potion"] as Button).text = "Potion (%d)" % logic.hero_potions()
	_update_cooldown_ui("quick", logic.quick_cooldown(), 2, logic.can_use_quick_strike())
	_update_cooldown_ui("fireburst", logic.fireburst_cooldown(), 3, logic.can_use_fireburst())
	_update_cooldown_ui("evade", logic.evade_cooldown(), 3, logic.can_use_evade())
	_update_cooldown_ui("potion", 0 if logic.can_use_potion() else 1, 1, logic.can_use_potion())

func _update_cooldown_ui(key: String, cd: int, cd_max: int, usable: bool) -> void:
	var b := buttons.get(key) as Button
	var veil := cd_overlays.get(key) as ColorRect
	if b == null or veil == null:
		return
	if not buttons_locked:
		b.disabled = not usable
	var frac := clampf(float(cd - 1) / float(maxi(1, cd_max - 1)), 0.0, 1.0) if cd > 1 else (0.0 if usable else 1.0)
	veil.offset_top = -frac * b.size.y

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
	var saw_enemy := false
	for ev in events:
		var kind: String = ev.get("kind", "")
		if kind.begins_with("enemy") and not saw_enemy:
			saw_enemy = true
			_show_turn("Enemy turn")
		await _play_event(ev)
		_refresh_ui()
	if logic.battle_over():
		next_button.text = "Next foe" if logic.victory() else "Rest and retry"
		next_button.visible = true
	else:
		_show_turn("Your turn")
		_set_buttons_enabled(true)
	busy = false

func _play_event(ev: Dictionary) -> void:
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
			_play_anim(hero_anim, ["use_item", "interact", "pickup"])
			var ptw := create_tween()
			ptw.tween_property(hero_node, "position:y", 0.22, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			ptw.tween_property(hero_node, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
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
			await _anim_death(enemy_node, enemy_anim, logic.enemy_name())
			banner_label.text = "VICTORY!"
			_burst_at(confetti_particles, hero_home + Vector3(0, 2.4, 0))
			_burst_at(heal_particles, enemy_home + Vector3(0, 1.4, 0))
			_play_anim(hero_anim, ["cheer", "jump_full_short", "jump"])
			var tw := create_tween()
			tw.tween_property(hero_node, "position:y", 0.4, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(hero_node, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		"hero_died":
			await _anim_death(hero_node, hero_anim, "hero")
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
	# Anticipation: pull back + lean, then lunge.
	var tw := create_tween()
	tw.tween_property(attacker, "position:x", a_home.x - dir * 0.38, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(attacker, "rotation:z", dir * 0.1, 0.14)
	tw.tween_property(attacker, "position:x", defender_home.x - dir * 0.85, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(attacker, "rotation:z", -dir * 0.14, 0.15)
	await tw.finished
	_play_anim(hero_anim if attacker == hero_node else enemy_anim, ["attack", "bite_front", "weapon", "punch", "bite", "slash", "strike", "spellcast_shoot", "melee_attack"])
	_burst_at(hit_particles, defender_home + Vector3(0, 1.1, 0))
	shake_amp = 0.09 if crit else 0.05
	_flash(defender, Color(1.0, 0.5, 0.3))
	_play_anim(enemy_anim if defender == enemy_node else hero_anim, ["hitrecieve", "hitreact", "hit_a", "hit"])
	if crit:
		_camera_punch()
		_float_text("CRITICAL %d" % dmg, defender_home + Vector3(0, 2.3, 0), Color(1.0, 0.8, 0.2), true)
	else:
		_float_text("%d" % dmg, defender_home + Vector3(0, 2.1, 0), Color.WHITE)
	await _hit_stop(0.09 if crit else 0.06)
	# Defender knockback + squash + recoil tilt (facial squash via head scale pop).
	var kb := create_tween()
	kb.tween_property(defender, "position:x", defender_home.x + dir * 0.42, 0.1)
	kb.parallel().tween_property(defender, "scale", Vector3(1.13, 0.8, 1.13), 0.1)
	kb.parallel().tween_property(defender, "rotation:z", dir * 0.16, 0.1)
	kb.tween_property(defender, "position:x", defender_home.x, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	kb.parallel().tween_property(defender, "scale", Vector3.ONE, 0.24)
	kb.parallel().tween_property(defender, "rotation:z", 0.0, 0.24)
	var back := create_tween()
	back.tween_property(attacker, "position:x", a_home.x, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	back.parallel().tween_property(attacker, "rotation:z", 0.0, 0.26)
	await kb.finished
	await get_tree().create_timer(0.12).timeout

func _anim_fireburst(ev: Dictionary) -> void:
	_play_anim(hero_anim, ["spellcast_shoot", "spellcast_raise", "throw"])
	var wind := create_tween()
	wind.tween_property(hero_node, "position:y", 0.3, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	wind.tween_property(hero_node, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await wind.finished
	# Projectile: glowing orb with trail + light, arcs to the enemy.
	var orb := MeshInstance3D.new()
	var osm := SphereMesh.new()
	osm.radius = 0.14
	osm.height = 0.28
	orb.mesh = osm
	var omat := _mat(Color(1.0, 0.5, 0.12), 0.3)
	omat.emission_enabled = true
	omat.emission = Color(1.0, 0.45, 0.1)
	omat.emission_energy_multiplier = 3.2
	orb.material_override = omat
	orb.position = hero_home + Vector3(0.5, 1.35, 0)
	add_child(orb)
	var trail := _make_burst(Color(1.0, 0.55, 0.15, 0.8), 18, 0.4, 0.05)
	trail.one_shot = false
	trail.emitting = true
	trail.position = orb.position
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.15)
	light.light_energy = 1.6
	light.omni_range = 4.5
	orb.add_child(light)
	var target := enemy_home + Vector3(0, 1.1, 0)
	var tw := create_tween()
	tw.tween_property(orb, "position", target, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_callback(func() -> void: trail.position = orb.position)
	await tw.finished
	orb.queue_free()
	trail.queue_free()
	_burst_at(burst_particles, target)
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.55, 0.18)
	flash.light_energy = 3.2
	flash.omni_range = 6.0
	flash.position = target
	add_child(flash)
	var ftw := create_tween()
	ftw.tween_property(flash, "light_energy", 0.0, 0.35)
	ftw.tween_callback(flash.queue_free)
	_flash(enemy_node, Color(1.0, 0.45, 0.1))
	var crit: bool = ev.get("critical", false)
	_float_text(("CRITICAL " if crit else "") + "%d" % int(ev.get("damage", 0)), enemy_home + Vector3(0, 2.2, 0), Color(1.0, 0.6, 0.2), crit)
	if crit:
		_camera_punch()
	await _hit_stop(0.07)
	await get_tree().create_timer(0.3).timeout

func _anim_evade() -> void:
	_play_anim(hero_anim, ["dodge_backward", "dodge", "jump"])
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

func _anim_death(node: Node3D, ap: AnimationPlayer, kind: String) -> void:
	_kill_idles()
	match kind:
		"Moss Slime":
			# Melt: squash flat and fade.
			_play_anim(ap, ["death"])
			var tw := create_tween()
			tw.tween_property(node, "scale", Vector3(1.35, 0.12, 1.35), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			await tw.finished
		"Obsidian Warden":
			# Construct shatter: flash, sink, dissolve into particles.
			_play_anim(ap, ["death"])
			_flash(node, Color(0.3, 0.9, 1.0))
			_burst_at(burst_particles, node.position + Vector3(0, 1.2, 0))
			var tw := create_tween()
			tw.tween_property(node, "position:y", -0.9, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(node, "rotation:x", deg_to_rad(-24.0), 0.8)
			await tw.finished
		"Ember Wolf":
			_play_anim(ap, ["death"])
			var tw := create_tween()
			tw.tween_property(node, "rotation:z", deg_to_rad(84.0), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(node, "position:y", 0.18, 0.55)
			await tw.finished
		_:
			if _play_anim(ap, ["death", "die", "defeat"]):
				await get_tree().create_timer(1.0).timeout
			else:
				var tw := create_tween()
				tw.tween_property(node, "rotation:x", deg_to_rad(-88.0), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.parallel().tween_property(node, "position:y", 0.25, 0.5)
				await tw.finished
	await get_tree().create_timer(0.3).timeout

# ---------------------------------------------------------------- lineup (capture)
func _build_lineup() -> void:
	_kill_idles()
	if title_panel and is_instance_valid(title_panel):
		title_panel.queue_free()
		title_panel = null
	if ui_layer:
		ui_layer.visible = false
	if enemy_node:
		enemy_node.queue_free()
		enemy_node = null
	hero_node.position = Vector3(-2.9, 0, 0)
	lineup_nodes = [hero_node]
	var kinds := ["Moss Slime", "Cave Goblin", "Ember Wolf", "Obsidian Warden"]
	for i in kinds.size():
		var k: String = kinds[i]
		var n := _spawn_character(ENEMY_ASSETS[k], Vector3(-1.45 + float(i) * 1.45, 0, 0), ENEMY_HEIGHTS[k], false, k)
		var inst := n.get_child(0) as Node3D
		if inst:
			inst.rotation.y = deg_to_rad(24.0)
		_start_idle(n, _find_anim_player(n), false)
		if k == "Moss Slime":
			enemy_inst = inst
			_start_slime_squash()
		lineup_nodes.append(n)
	if hero_inst:
		hero_inst.rotation.y = deg_to_rad(-24.0)
	_start_idle(hero_node, hero_anim, true)
	cam_base_pos = Vector3(0.0, 1.8, 19.5)
	cam_look = Vector3(0.0, 1.0, 0.0)
	camera.fov = 50.0

func _set_silhouette(on: bool, char_color: Color, bg_color: Color) -> void:
	var env := world_env.environment
	if on:
		env.background_mode = Environment.BG_COLOR
		env.background_color = bg_color
		env.fog_enabled = false
		sun_light.visible = false
		rim_light.visible = false
		for n in lineup_nodes:
			for mi in _each_mesh(n):
				mi.material_override = _unshaded(char_color)
				if mi.mesh:
					for i in mi.mesh.get_surface_count():
						mi.set_surface_override_material(i, _unshaded(char_color))
	else:
		env.background_mode = Environment.BG_SKY
		env.fog_enabled = true
		sun_light.visible = true
		rim_light.visible = true
