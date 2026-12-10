extends SceneTree
## Ember Quest v4 — Play Store feature graphic renderer (Worker D).
##
## Renders a 1024x500 landscape diorama: the Knight (assets/hero.glb) in a
## sword-raised wind-up facing the Obsidian Warden (assets/warden_mage.glb,
## dark-tinted with a cyan staff glow) on an ember-lit stage, with the
## EMBER QUEST title. Standalone stage (icon_capture.gd pattern) — does not
## depend on battle.gd integration state, so the coordinator can re-run it
## after integration and get the same composition.
##
## Run:
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 1024x500 -s play/render_feature_graphic.gd
## Output: res://play/feature_graphic_1024x500.png (exactly 1024x500;
## rendered into a dedicated SubViewport so project stretch settings
## cannot change the pixel size).
##
## Play guidance honored: title kept in the central safe area (feature
## graphics can be cropped at the edges on some surfaces), no pricing or
## "free" claims in the artwork, no device frames.

const OUT_PATH := "res://play/feature_graphic_1024x500.png"
const SIZE := Vector2i(1024, 500)

var frame := 0
var built := false
var viewport: SubViewport
var stage: Node3D


func _initialize() -> void:
	viewport = SubViewport.new()
	viewport.size = SIZE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)


func _build_all() -> void:
	# Runs on frame 1 (everything inside the tree) so global_transform-based
	# AABB grounding and camera look_at are valid.
	stage = Node3D.new()
	viewport.add_child(stage)
	_build_environment()
	_build_backdrop()
	_build_lights()
	_build_ground()
	_build_knight()
	_build_warden()
	_build_embers()
	_build_camera()
	_build_title()


func _process(_delta: float) -> bool:
	frame += 1
	if not built:
		built = true
		_build_all()
		return false
	if frame == 75:
		var img := viewport.get_texture().get_image()
		var err := img.save_png(OUT_PATH)
		print("FEATURE_GRAPHIC ", OUT_PATH, " err=", err, " size=", img.get_size())
		return true
	return false


# ---------------------------------------------------------------- stage

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.012, 0.008)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.22, 0.16)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	stage.add_child(we)


func _build_backdrop() -> void:
	# Wide radial ember gradient, warm center fading to near-black.
	var w := 512
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var center := Vector2(0.5, 0.45)
	var inner := Color(0.32, 0.11, 0.02)
	var outer := Color(0.03, 0.012, 0.008)
	for y in h:
		for x in w:
			var p := Vector2(float(x) / float(w), float(y) / float(h))
			var d := clampf(p.distance_to(center) * 2.0, 0.0, 1.0)
			img.set_pixel(x, y, inner.lerp(outer, pow(d, 1.4)))
	var tex := ImageTexture.create_from_image(img)
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(18, 9)
	quad.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tex
	quad.material_override = mat
	quad.position = Vector3(0, 2.2, -3.4)
	stage.add_child(quad)


func _build_lights() -> void:
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.85, 0.65)
	key.light_energy = 2.2
	key.rotation_degrees = Vector3(-38, 28, 0)
	stage.add_child(key)
	var rim := SpotLight3D.new()
	rim.light_color = Color(1.0, 0.45, 0.12)
	rim.light_energy = 4.5
	rim.spot_range = 18.0
	rim.spot_angle = 45.0
	rim.position = Vector3(-3.0, 3.6, -3.0)
	stage.add_child(rim)
	rim.look_at(Vector3(0, 1.2, 0), Vector3.UP)
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.55, 0.7, 1.0)
	fill.light_energy = 0.5
	fill.omni_range = 8.0
	fill.position = Vector3(0.5, 1.6, 3.0)
	stage.add_child(fill)


func _build_ground() -> void:
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.0
	cm.bottom_radius = 3.3
	cm.height = 0.08
	disc.mesh = cm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.04, 0.026, 0.018)
	dm.roughness = 1.0
	disc.material_override = dm
	disc.position = Vector3(0, -0.04, 0)
	stage.add_child(disc)


func _build_embers() -> void:
	var particles := GPUParticles3D.new()
	particles.amount = 130
	particles.lifetime = 2.6
	particles.preprocess = 2.6
	particles.visibility_aabb = AABB(Vector3(-5, -1, -4), Vector3(10, 8, 8))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(2.6, 1.4, 0.8)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 24.0
	pm.initial_velocity_min = 0.12
	pm.initial_velocity_max = 0.4
	pm.gravity = Vector3(0, 0.08, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.4
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.7, 0.25, 0.9))
	ramp.set_color(1, Color(0.8, 0.2, 0.04, 0.0))
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	pm.color_ramp = ramp_tex
	particles.process_material = pm
	var spark := SphereMesh.new()
	spark.radius = 0.012
	spark.height = 0.024
	spark.radial_segments = 6
	spark.rings = 3
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1.0, 0.6, 0.15)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.vertex_color_use_as_albedo = true
	spark.material = smat
	particles.draw_pass_1 = spark
	particles.position = Vector3(0, 0.9, 0.2)
	stage.add_child(particles)


func _build_camera() -> void:
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.fov = 40.0
	camera.look_at_from_position(Vector3(0.0, 1.25, 4.8), Vector3(0, 1.0, 0), Vector3.UP)
	camera.current = true


# ---------------------------------------------------------------- characters

func _build_knight() -> void:
	var scene: PackedScene = load("res://assets/hero.glb")
	var knight := scene.instantiate() as Node3D
	stage.add_child(knight)
	# Hide spare equipment variants (same list as battle.gd/icon_capture.gd).
	var hide := ["2H_Sword", "1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Spike_Shield"]
	var stack: Array[Node] = [knight]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if hide.has(cur.name) and cur is Node3D:
			(cur as Node3D).visible = false
		for c in cur.get_children():
			stack.append(c)
	# v3 hero treatment: deep-red cape, sword x1.3, Lv5 blue sword glow.
	var cape := _find_named(knight, "Knight_Cape") as MeshInstance3D
	if cape != null:
		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color(0.55, 0.07, 0.1)
		cm.roughness = 0.9
		cm.emission_enabled = true
		cm.emission = Color(0.5, 0.05, 0.06)
		cm.emission_energy_multiplier = 0.45
		cape.material_override = cm
	var sword := _find_named(knight, "1H_Sword") as Node3D
	if sword != null:
		sword.scale = sword.scale * 1.3
	_ground_character(knight, 2.0)
	HeroTiers.apply_tier(knight, 5)
	var a11y := Accessibility.new(false)
	a11y.apply_outlines(knight, true, Color(1.0, 0.55, 0.15))
	# Stage left, turned 3/4 toward the Warden and camera. Skinned pose sits
	# above the bind-pose AABB floor, so drop onto the disc (cf. splash).
	knight.position.x += -1.8
	knight.position.y -= 0.42
	knight.rotation.y = deg_to_rad(62.0)
	_pose(knight, ["1H_Melee_Attack_Chop", "Idle"], 0.3)


func _build_warden() -> void:
	var scene: PackedScene = load("res://assets/warden_mage.glb")
	var warden := scene.instantiate() as Node3D
	stage.add_child(warden)
	# Hide spellbook/wand variants (battle.gd keeps the 2H staff only).
	var wstack: Array[Node] = [warden]
	while not wstack.is_empty():
		var cur: Node = wstack.pop_back()
		if (cur.name.contains("Spellbook") or cur.name.contains("Wand")) and cur is Node3D:
			(cur as Node3D).visible = false
		for c in cur.get_children():
			wstack.append(c)
	# Obsidian restyle (light version of battle.gd _style_warden): dark
	# blue-black multiply over every surface, cyan staff glow light.
	_tint_all(warden, Color(0.16, 0.18, 0.3))
	_ground_character(warden, 2.45)
	var a11y := Accessibility.new(false)
	a11y.apply_outlines(warden, true, Color(0.3, 0.85, 1.0))
	# Stage right, turned 3/4 toward the Knight and camera.
	warden.position.x += 1.85
	warden.position.y -= 0.36
	warden.rotation.y = deg_to_rad(-62.0)
	_pose(warden, ["Spellcast_Raise", "Spellcasting", "Idle"], 0.5)
	# Cyan glow at staff height beside the Warden + emissive orb.
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.3, 0.85, 1.0)
	glow.light_energy = 2.2
	glow.omni_range = 3.2
	glow.position = Vector3(1.45, 2.15, 0.35)
	stage.add_child(glow)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	orb.mesh = sm
	var om := StandardMaterial3D.new()
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.albedo_color = Color(0.45, 0.9, 1.0)
	orb.material_override = om
	orb.position = glow.position
	stage.add_child(orb)


# ---------------------------------------------------------------- title

func _build_title() -> void:
	var layer := CanvasLayer.new()
	viewport.add_child(layer)
	var title := Label.new()
	title.text = "EMBER QUEST"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 84)
	title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.18))
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.02, 0.0))
	title.add_theme_constant_override("outline_size", 14)
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 16
	layer.add_child(title)
	var sub := Label.new()
	sub.text = "Turn-based 3D RPG battles"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 34)
	sub.add_theme_color_override("font_color", Color(0.95, 0.88, 0.75))
	sub.add_theme_color_override("font_outline_color", Color(0.08, 0.02, 0.0))
	sub.add_theme_constant_override("outline_size", 8)
	sub.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	sub.offset_top = -64
	layer.add_child(sub)


# ---------------------------------------------------------------- helpers

func _pose(node: Node3D, clips: Array, seek: float) -> void:
	var ap := _find_anim_player(node)
	if ap == null:
		return
	for clip in clips:
		if ap.has_animation(clip):
			ap.play(clip)
			ap.seek(seek, true)
			ap.pause()
			return


func _ground_character(node: Node3D, target_h: float) -> void:
	# Normalize to target height, feet on y=0, centered on its own origin.
	var aabb := _combined_aabb(node)
	if aabb.size.y > 0.01:
		var s := target_h / aabb.size.y
		node.scale = Vector3.ONE * s
		node.position.y = -aabb.position.y * s
	var aabb2 := _combined_aabb(node)
	node.position.x = -aabb2.get_center().x
	node.position.z = -aabb2.get_center().z


func _tint_all(root_node: Node, mult: Color) -> void:
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			for i in mi.get_surface_override_material_count():
				var m := mi.get_surface_override_material(i)
				if m == null and mi.mesh != null:
					m = mi.mesh.surface_get_material(i)
				if m is StandardMaterial3D:
					var dup := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.albedo_color = dup.albedo_color * mult
					mi.set_surface_override_material(i, dup)
		for c in cur.get_children():
			stack.append(c)


func _find_named(root_node: Node, want: String) -> Node:
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur.name == want:
			return cur
		for c in cur.get_children():
			stack.append(c)
	return null


func _find_anim_player(root_node: Node) -> AnimationPlayer:
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is AnimationPlayer:
			return cur as AnimationPlayer
		for c in cur.get_children():
			stack.append(c)
	return null


func _combined_aabb(root_node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).visible:
			var mi := cur as MeshInstance3D
			var world: AABB = mi.global_transform * mi.get_aabb()
			if first:
				out = world
				first = false
			else:
				out = out.merge(world)
		for c in cur.get_children():
			stack.append(c)
	return out
