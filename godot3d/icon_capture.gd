extends SceneTree
## Ember Quest v4 — app icon + boot splash renderer (Worker C).
##
## Renders the KayKit knight (assets/hero.glb, CC0) in a small ember-lit
## portrait stage and screenshots it, reusing capture.gd's headless pattern:
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 512x512  -s icon_capture.gd -- icon
##   xvfb-run godot --path . --rendering-driver opengl3 --resolution 1080x2400 -s icon_capture.gd -- splash
## Outputs: res://icon.png (512x512 knight bust on dark ember backdrop,
## readable at launcher size) and res://splash.png (1080x2400 title +
## full-body knight). The knight gets the v3 hero treatment (deep-red cape,
## sword x1.3, hidden spare variants) plus the v4 Accessibility fresnel
## outline in ember orange so the silhouette pops at small sizes.

var mode := "icon"
var frame := 0
var stage: Node3D
var knight: Node3D
var camera: Camera3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1 and (args[0] == "icon" or args[0] == "splash"):
		mode = args[0]
	stage = Node3D.new()
	root.add_child(stage)
	_build_environment()
	_build_backdrop()
	_build_lights()
	_build_knight()
	_build_embers()
	_build_camera()
	if mode == "splash":
		_build_title()


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 55:
		var fname := "icon.png" if mode == "icon" else "splash.png"
		var img := root.get_texture().get_image()
		var err := img.save_png("res://" + fname)
		print("ICON_CAPTURE ", fname, " err=", err, " size=", img.get_size())
		return true
	return false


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
	# Radial ember gradient: warm glow behind the knight fading to near-black.
	var w := 256
	var h := 256 if mode == "icon" else 512
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var center := Vector2(0.5, 0.42 if mode == "icon" else 0.55)
	var inner := Color(0.3, 0.1, 0.02)
	var outer := Color(0.03, 0.012, 0.008)
	for y in h:
		for x in w:
			var p := Vector2(float(x) / float(w), float(y) / float(h))
			var d := clampf(p.distance_to(center) * 2.2, 0.0, 1.0)
			img.set_pixel(x, y, inner.lerp(outer, pow(d, 1.4)))
	var tex := ImageTexture.create_from_image(img)
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(7, 7) if mode == "icon" else Vector2(9, 20)
	quad.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tex
	quad.material_override = mat
	quad.position = Vector3(0, 1.6, -2.4) if mode == "icon" else Vector3(0, 3.4, -3.2)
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
	rim.spot_range = 16.0
	rim.spot_angle = 40.0
	rim.position = Vector3(-2.2, 3.4, -3.0)
	stage.add_child(rim)
	rim.look_at(Vector3(0, 1.3, 0), Vector3.UP)
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.55, 0.7, 1.0)
	fill.light_energy = 0.5
	fill.omni_range = 6.0
	fill.position = Vector3(1.6, 1.4, 2.2)
	stage.add_child(fill)


func _build_knight() -> void:
	var scene: PackedScene = load("res://assets/hero.glb")
	knight = scene.instantiate() as Node3D
	stage.add_child(knight)
	# Hide spare equipment variants (same list as battle.gd _hide_hero_variants).
	var hide := ["2H_Sword", "1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Spike_Shield"]
	var stack: Array[Node] = [knight]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if hide.has(cur.name) and cur is Node3D:
			(cur as Node3D).visible = false
		for c in cur.get_children():
			stack.append(c)
	# v3 hero treatment: deep-red cape, sword x1.3.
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
	# Normalize to 2.0 m (battle.gd HERO_HEIGHT), ground the feet, recenter.
	var aabb := _combined_aabb(knight)
	if aabb.size.y > 0.01:
		var s := 2.0 / aabb.size.y
		knight.scale = Vector3.ONE * s
		knight.position.y = -aabb.position.y * s
	var aabb2 := _combined_aabb(knight)
	knight.position.x = -aabb2.get_center().x
	knight.position.z = -aabb2.get_center().z
	# Shield side toward camera (sword blade edge-on behind the shield).
	knight.rotation.y = deg_to_rad(-40.0)
	if mode == "splash":
		# Skinned idle pose sits above the bind-pose AABB floor; drop to disc.
		knight.position.y -= 0.45
	# v4 Lv3 faint sword glow for identity, then ember outline for readability.
	HeroTiers.apply_tier(knight, 3)
	var a11y := Accessibility.new(false)
	a11y.apply_outlines(knight, true, Color(1.0, 0.55, 0.15))
	# Heroic wind-up pose: sword raised mid-chop (idle points the blade at
	# the camera and crops). Falls back to Idle if the clip is missing.
	var ap := _find_anim_player(knight)
	if ap != null and ap.has_animation("1H_Melee_Attack_Chop"):
		ap.play("1H_Melee_Attack_Chop")
		ap.seek(0.28, true)
		ap.pause()
	elif ap != null and ap.has_animation("Idle"):
		ap.play("Idle")
		ap.seek(0.45, true)
		ap.pause()
	if mode == "splash":
		# Dark ground disc + soft blob shadow under the knight.
		var disc := MeshInstance3D.new()
		var cm2 := CylinderMesh.new()
		cm2.top_radius = 0.9
		cm2.bottom_radius = 1.0
		cm2.height = 0.06
		disc.mesh = cm2
		var dm := StandardMaterial3D.new()
		dm.albedo_color = Color(0.045, 0.028, 0.02)
		dm.roughness = 1.0
		disc.material_override = dm
		disc.position = Vector3(0, -0.03, 0)
		stage.add_child(disc)


func _build_embers() -> void:
	var particles := GPUParticles3D.new()
	particles.amount = 60 if mode == "icon" else 110
	particles.lifetime = 2.6
	particles.preprocess = 2.6
	particles.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 8, 8))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(1.4, 1.2, 0.6)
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
	spark.radius = 0.01
	spark.height = 0.02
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
	camera = Camera3D.new()
	stage.add_child(camera)
	if mode == "icon":
		camera.position = Vector3(0.05, 1.6, 2.85)
		camera.fov = 33.0
		camera.look_at(Vector3(-0.28, 1.36, 0), Vector3.UP)
	else:
		camera.position = Vector3(0.3, 1.3, 5.5)
		camera.fov = 42.0
		camera.look_at(Vector3(-0.25, 0.82, 0), Vector3.UP)


func _build_title() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var title := Label.new()
	title.text = "EMBER\nQUEST"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 196)
	title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.18))
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.02, 0.0))
	title.add_theme_constant_override("outline_size", 18)
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 210
	layer.add_child(title)
	var sub := Label.new()
	sub.text = "ASHEN GLADE"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 68)
	sub.add_theme_color_override("font_color", Color(0.95, 0.88, 0.75))
	sub.add_theme_color_override("font_outline_color", Color(0.08, 0.02, 0.0))
	sub.add_theme_constant_override("outline_size", 10)
	sub.set_anchors_preset(Control.PRESET_TOP_WIDE)
	sub.offset_top = 745
	layer.add_child(sub)
	var tag := Label.new()
	tag.text = "A tiny knight. A burning glade."
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 44)
	tag.add_theme_color_override("font_color", Color(0.8, 0.75, 0.68))
	tag.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tag.offset_top = -190
	layer.add_child(tag)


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
