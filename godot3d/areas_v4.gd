extends RefCounted
class_name AreasV4

## Ember Quest v4 — stage builders for the three new areas (Frost Hollow,
## Ember Peak, Obsidian Citadel). Built in the same style as battle.gd's
## _build_stage_glade() / _build_stage_cavern(): a code-built Node3D tree of
## primitive meshes + Kenney props (res://assets/props/*.glb), GPUParticles3D
## weather, and a stage pool SpotLight. No scenes, no .tscn.
##
## ---------------------------------------------------------------------------
## COORDINATOR API
## ---------------------------------------------------------------------------
##   var stage: Dictionary = AreasV4.build_for_area("frost", rng)
##   stage_root.add_child(stage["root"])   # or swap stage_root's children
##
## build_for_area(area_id, rng) dispatches on GameLogic area ids:
##   "frost"   -> build_frost_hollow(rng)
##   "ridge"   -> build_ember_peak(rng)    (display name "Ember Peak")
##   "citadel" -> build_citadel(rng)
##   anything else (glade/caves/unknown) -> {} — keep battle.gd's existing
##   glade/cavern builders for those.
##
## Each builder returns a Dictionary:
##   "root":              Node3D — the whole stage; add it to the scene.
##   "area_id":           String — "frost" | "ridge" | "citadel".
##   "display_name":      String — "Frost Hollow" | "Ember Peak" | "Obsidian Citadel".
##   "sky_top_color", "sky_horizon_color", "ground_bottom_color",
##   "ground_horizon_color": Color — feed to ProceduralSkyMaterial.
##   "ambient_color": Color, "ambient_energy": float — Environment ambient.
##   "fog_color": Color, "fog_density": float — Environment fog.
##   "sun_color": Color, "sun_energy": float — DirectionalLight3D key light.
##   "rim_color": Color, "rim_energy": float — rim SpotLight3D.
##   "lava_lights":       Array[OmniLight3D] — flicker these in _process
##                        (ember peak lava pools + vents; empty elsewhere).
##   "floating_shards":   Array[MeshInstance3D] — bob these in _process;
##                        each carries meta "base_y" (float) and "phase"
##                        (float). Citadel only; empty elsewhere.
##   "aurora_bands":      Array[MeshInstance3D] — pulse material alpha in
##                        _process. Frost only; empty elsewhere.
##
## The environment keys mirror battle.gd's _apply_area_environment() fields
## one-to-one, so the coordinator can add three match arms that copy them.
## Builders are pure: they never touch the scene tree, the WorldEnvironment,
## or GameLogic. `rng` may be null (a fixed-seed RNG is used instead).
## Prop loads are null-guarded: a missing/unimported prop GLB is skipped,
## never fatal. All particle systems use preprocess so weather is already
## in flight on the first frame.

const PROP_DIR := "res://assets/props/"


static func build_for_area(area_id: String, rng: RandomNumberGenerator = null) -> Dictionary:
	match area_id:
		"frost":
			return build_frost_hollow(rng)
		"ridge":
			return build_ember_peak(rng)
		"citadel":
			return build_citadel(rng)
	return {}


# ---------------------------------------------------------------------------
# Frost Hollow — snowfield under an aurora
# ---------------------------------------------------------------------------
static func build_frost_hollow(rng: RandomNumberGenerator = null) -> Dictionary:
	rng = _rng_or_default(rng)
	var root := Node3D.new()
	root.name = "FrostHollowStage"

	_ground(root, rng, Color(0.55, 0.62, 0.72), Color(0.45, 0.62, 0.72), 0.25,
		[Color(0.6, 0.68, 0.78), Color(0.5, 0.58, 0.7), Color(0.66, 0.72, 0.8), Color(0.52, 0.62, 0.74)])
	# Frozen cracks on the ice disc.
	for i in 6:
		var crack := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(rng.randf_range(0.9, 1.9), 0.012, 0.045)
		crack.mesh = bm
		crack.material_override = _mat(Color(0.75, 0.88, 0.95), 0.3)
		var ang := rng.randf_range(0.0, TAU)
		crack.position = Vector3(cos(ang) * 1.8, 0.045, sin(ang) * 1.3)
		crack.rotation.y = -ang + rng.randf_range(-0.3, 0.3)
		root.add_child(crack)

	# Far silhouette pines (snow-dusted, darkened).
	for i in 11:
		var x := -9.5 + float(i) * 1.9
		_place_prop(root, rng, "tree_pineRoundC.glb", Vector3(x, 0.0, -9.8 - float(i % 3) * 0.9), 5.4 + float(i % 4) * 0.7, Color(0.45, 0.52, 0.62))
	# Midground snow-capped pines.
	var pine_spots := [Vector3(-6.4, 0, -4.6), Vector3(6.6, 0, -4.2), Vector3(-5.2, 0, -6.4), Vector3(5.4, 0, -6.8), Vector3(-7.2, 0, -1.8), Vector3(7.4, 0, -1.4)]
	for i in pine_spots.size():
		var h := 3.6 + float(i % 3) * 0.7
		_place_prop(root, rng, "tree_pineRoundC.glb", pine_spots[i], h, Color(0.7, 0.78, 0.88))
		_snow_cap(root, pine_spots[i] + Vector3(0.0, h * 0.94, 0.0), h * 0.17)
		_snow_cap(root, pine_spots[i] + Vector3(0.12, h * 0.66, 0.05), h * 0.24)
	# Snowy rocks + foreground framing.
	_place_prop(root, rng, "rock_largeB.glb", Vector3(-3.9, 0, -2.4), 1.2, Color(0.75, 0.82, 0.92))
	_place_prop(root, rng, "stone_largeA.glb", Vector3(4.0, 0, -2.7), 1.0, Color(0.75, 0.82, 0.92))
	_place_prop(root, rng, "rock_smallA.glb", Vector3(-4.3, 0, 2.9), 0.65, Color(0.8, 0.86, 0.94))
	_place_prop(root, rng, "rock_smallA.glb", Vector3(4.4, 0, 2.7), 0.6, Color(0.8, 0.86, 0.94))
	for i in 6:
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(2.6, 5.6)
		_place_prop(root, rng, "rock_smallA.glb", Vector3(cos(ang) * rad, 0.0, sin(ang) * rad * 0.7), rng.randf_range(0.18, 0.34), Color(0.82, 0.88, 0.96))
	# Snow drifts (flattened white mounds).
	for i in 7:
		var drift := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(0.6, 1.2)
		sm.height = sm.radius * 2.0
		drift.mesh = sm
		drift.material_override = _mat(Color(0.68, 0.74, 0.84), 0.95)
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(3.2, 6.6)
		drift.position = Vector3(cos(ang) * rad, -sm.radius * 0.72, sin(ang) * rad * 0.7 - 0.8)
		drift.scale = Vector3(1.4, 0.5, 1.0)
		root.add_child(drift)

	# Ice crystal clusters (prisms + shards) with a cyan light.
	var crystal_spots := [Vector3(-2.7, 0, -2.0), Vector3(2.8, 0, -1.9), Vector3(-3.6, 0, 1.1), Vector3(3.7, 0, 1.3)]
	for ci in crystal_spots.size():
		_crystal_cluster(root, rng, crystal_spots[ci], Color(0.45, 0.85, 1.0))
		if ci == 0:
			var cl := OmniLight3D.new()
			cl.light_color = Color(0.4, 0.85, 1.0)
			cl.light_energy = 0.9
			cl.omni_range = 5.0
			cl.position = crystal_spots[ci] + Vector3(0, 0.9, 0)
			root.add_child(cl)

	# Aurora: stacked additive bands high behind the tree line.
	var aurora_bands: Array = []
	var band_specs := [
		[Color(0.2, 1.0, 0.55, 0.16), Vector2(27.0, 2.7), Vector3(0.0, 8.8, -17.5), -0.05],
		[Color(0.2, 0.85, 0.95, 0.13), Vector2(23.0, 1.9), Vector3(-0.8, 7.7, -16.8), 0.04],
		[Color(0.55, 0.35, 1.0, 0.10), Vector2(19.0, 1.4), Vector3(0.6, 6.9, -16.2), -0.03],
		[Color(0.35, 1.0, 0.7, 0.20), Vector2(25.0, 0.7), Vector3(0.0, 8.1, -17.1), -0.045],
	]
	for spec in band_specs:
		var band := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = spec[1]
		band.mesh = qm
		var bmat := _unshaded(spec[0])
		bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		band.material_override = bmat
		band.position = spec[2]
		band.rotation.z = float(spec[3])
		root.add_child(band)
		aurora_bands.append(band)
	# Moon + stars.
	var moon := MeshInstance3D.new()
	var mm := SphereMesh.new()
	mm.radius = 0.8
	mm.height = 1.6
	moon.mesh = mm
	moon.material_override = _unshaded(Color(0.9, 0.94, 1.0))
	moon.position = Vector3(-5.8, 7.6, -16.0)
	root.add_child(moon)
	root.add_child(_stars(rng, 110))
	# Distant snowy hills.
	for i in 3:
		var hill := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 5.5 - float(i) * 0.8
		hm.height = hm.radius * 2.0
		hill.mesh = hm
		hill.material_override = _mat(Color(0.3, 0.38, 0.5))
		hill.position = Vector3(-7.5 + float(i) * 7.5, -2.8, -15.5)
		hill.scale = Vector3(1.3, 0.55, 1.0)
		root.add_child(hill)

	# Snowfall.
	root.add_child(_falling_weather(240, 6.0, Vector3(0.15, -1, 0), 0.5, 1.1, Vector3(0, -0.35, 0), 0.05, Color(0.95, 0.97, 1.0, 0.9), Vector3(0.0, 5.4, -0.6), Vector3(6.5, 0.4, 4.2)))
	_pool_light(root, Color(0.8, 0.9, 1.0), 1.2)

	return {
		"root": root, "area_id": "frost", "display_name": "Frost Hollow",
		"sky_top_color": Color(0.01, 0.02, 0.05), "sky_horizon_color": Color(0.10, 0.20, 0.26),
		"ground_bottom_color": Color(0.02, 0.03, 0.05), "ground_horizon_color": Color(0.12, 0.18, 0.22),
		"ambient_color": Color(0.45, 0.58, 0.72), "ambient_energy": 0.55,
		"fog_color": Color(0.10, 0.16, 0.22), "fog_density": 0.016,
		"sun_color": Color(0.75, 0.85, 1.0), "sun_energy": 1.1,
		"rim_color": Color(0.4, 0.9, 0.8), "rim_energy": 3.2,
		"lava_lights": [], "floating_shards": [], "aurora_bands": aurora_bands,
	}


# ---------------------------------------------------------------------------
# Ember Peak — basalt caldera, lava pools, ashfall
# ---------------------------------------------------------------------------
static func build_ember_peak(rng: RandomNumberGenerator = null) -> Dictionary:
	rng = _rng_or_default(rng)
	var root := Node3D.new()
	root.name = "EmberPeakStage"
	var lava_lights: Array = []

	_ground(root, rng, Color(0.05, 0.04, 0.035), Color(0.085, 0.06, 0.05), 0.95,
		[Color(0.07, 0.055, 0.045), Color(0.06, 0.05, 0.04), Color(0.09, 0.065, 0.05), Color(0.055, 0.045, 0.04)])
	# Glowing lava cracks radiating across the disc.
	for i in 7:
		var crack := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(rng.randf_range(1.1, 2.3), 0.015, 0.07)
		crack.mesh = bm
		crack.material_override = _emissive(Color(0.5, 0.15, 0.02), Color(1.0, 0.38, 0.05), 2.4)
		var ang := rng.randf_range(0.0, TAU)
		crack.position = Vector3(cos(ang) * 2.4, 0.045, sin(ang) * 1.7)
		crack.rotation.y = -ang
		root.add_child(crack)
	# Lava pools with flicker lights.
	var pool_spots := [Vector3(-4.0, 0.02, -2.2), Vector3(4.4, 0.02, -2.4), Vector3(-1.7, 0.02, -4.6), Vector3(2.2, 0.02, 3.1)]
	for spot in pool_spots:
		_lava_pool(root, rng, spot, lava_lights)
	# Ember vents: rock cones breathing ember columns.
	var vent_spots := [Vector3(-3.1, 0, -3.4), Vector3(3.3, 0, -3.6), Vector3(-4.6, 0, 0.8), Vector3(4.7, 0, 0.6)]
	for spot in vent_spots:
		var vent := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.14
		cm.bottom_radius = 0.55
		cm.height = 0.75
		cm.radial_segments = 9
		vent.mesh = cm
		vent.material_override = _mat(Color(0.09, 0.07, 0.06), 1.0)
		vent.position = spot + Vector3(0, 0.37, 0)
		root.add_child(vent)
		var mouth := MeshInstance3D.new()
		var mm2 := CylinderMesh.new()
		mm2.top_radius = 0.13
		mm2.bottom_radius = 0.13
		mm2.height = 0.03
		mm2.radial_segments = 10
		mouth.mesh = mm2
		mouth.material_override = _emissive(Color(0.55, 0.16, 0.02), Color(1.0, 0.42, 0.06), 3.0)
		mouth.position = spot + Vector3(0, 0.76, 0)
		root.add_child(mouth)
		var vl := OmniLight3D.new()
		vl.light_color = Color(1.0, 0.45, 0.12)
		vl.light_energy = 0.7
		vl.omni_range = 3.2
		vl.position = spot + Vector3(0, 1.0, 0)
		root.add_child(vl)
		lava_lights.append(vl)
		root.add_child(_rising_motes(16, 2.4, Color(1.0, 0.52, 0.14, 0.85), 0.03, spot + Vector3(0, 0.8, 0), Vector3(0.18, 0.1, 0.18), 0.5, 1.0))

	# Basalt backdrop: rock ring + dead trees + volcano cone.
	for i in 11:
		var x := -10.5 + float(i) * 2.1
		_place_prop(root, rng, "rock_largeB.glb", Vector3(x, 0.0, -10.6 - float(i % 3) * 0.9), 3.4 + float(i % 4) * 0.6, Color(0.3, 0.28, 0.3))
	for i in 5:
		var ang := -1.1 + float(i) * 0.55
		_place_prop(root, rng, "tree_tall_dark.glb", Vector3(sin(ang) * 7.6, 0.0, -abs(cos(ang)) * 7.6 - 1.8), 3.8 + float(i % 3) * 0.6, Color(0.32, 0.3, 0.3))
	var volcano := MeshInstance3D.new()
	var vm := CylinderMesh.new()
	vm.top_radius = 1.3
	vm.bottom_radius = 6.2
	vm.height = 7.5
	vm.radial_segments = 24
	volcano.mesh = vm
	volcano.material_override = _mat(Color(0.07, 0.055, 0.05), 1.0)
	volcano.position = Vector3(1.5, 3.2, -17.5)
	root.add_child(volcano)
	var crater := MeshInstance3D.new()
	var crm := CylinderMesh.new()
	crm.top_radius = 1.15
	crm.bottom_radius = 1.15
	crm.height = 0.12
	crm.radial_segments = 20
	crater.mesh = crm
	crater.material_override = _emissive(Color(0.55, 0.16, 0.02), Color(1.0, 0.4, 0.06), 2.6)
	crater.position = Vector3(1.5, 6.95, -17.5)
	root.add_child(crater)
	for i in 3: # lava streaks down the cone
		var streak := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.22, 4.6, 0.06)
		streak.mesh = sb
		streak.material_override = _emissive(Color(0.5, 0.15, 0.02), Color(1.0, 0.38, 0.05), 2.0)
		streak.position = Vector3(0.4 + float(i) * 1.1, 4.4, -14.6 + float(i) * 0.4)
		streak.rotation.x = deg_to_rad(32.0)
		root.add_child(streak)
	# Scattered basalt + foreground framing.
	_place_prop(root, rng, "rock_smallA.glb", Vector3(-4.2, 0, 3.1), 0.75, Color(0.6, 0.55, 0.55))
	_place_prop(root, rng, "rock_smallA.glb", Vector3(4.3, 0, 2.9), 0.7, Color(0.6, 0.55, 0.55))
	_place_prop(root, rng, "stone_largeA.glb", Vector3(-3.8, 0, -1.7), 1.0, Color(0.55, 0.5, 0.5))
	_place_prop(root, rng, "rock_largeB.glb", Vector3(3.9, 0, -1.9), 1.1, Color(0.55, 0.5, 0.5))
	for i in 6:
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(2.4, 5.6)
		_place_prop(root, rng, "rock_smallA.glb", Vector3(cos(ang) * rad, 0.0, sin(ang) * rad * 0.7), rng.randf_range(0.18, 0.34), Color(0.65, 0.6, 0.6))

	# Ashfall + ambient rising embers.
	root.add_child(_falling_weather(170, 8.0, Vector3(0.2, -1, 0), 0.3, 0.7, Vector3(0, -0.2, 0), 0.045, Color(0.58, 0.55, 0.52, 0.8), Vector3(0.0, 5.6, -0.6), Vector3(6.5, 0.4, 4.2)))
	root.add_child(_rising_motes(36, 3.2, Color(1.0, 0.52, 0.14, 0.8), 0.035, Vector3(0.0, 0.3, -0.8), Vector3(4.5, 0.3, 3.0), 0.25, 0.7))
	_pool_light(root, Color(1.0, 0.82, 0.6), 1.1)

	return {
		"root": root, "area_id": "ridge", "display_name": "Ember Peak",
		"sky_top_color": Color(0.03, 0.015, 0.01), "sky_horizon_color": Color(0.16, 0.07, 0.03),
		"ground_bottom_color": Color(0.02, 0.01, 0.008), "ground_horizon_color": Color(0.10, 0.05, 0.02),
		"ambient_color": Color(0.42, 0.30, 0.22), "ambient_energy": 0.45,
		"fog_color": Color(0.09, 0.045, 0.02), "fog_density": 0.02,
		"sun_color": Color(1.0, 0.72, 0.45), "sun_energy": 1.2,
		"rim_color": Color(1.0, 0.5, 0.18), "rim_energy": 2.6,
		"lava_lights": lava_lights, "floating_shards": [], "aurora_bands": [],
	}


# ---------------------------------------------------------------------------
# Obsidian Citadel — shattered fortress, rune ring, floating shards
# ---------------------------------------------------------------------------
static func build_citadel(rng: RandomNumberGenerator = null) -> Dictionary:
	rng = _rng_or_default(rng)
	var root := Node3D.new()
	root.name = "CitadelStage"
	var floating_shards: Array = []

	_ground(root, rng, Color(0.03, 0.025, 0.045), Color(0.05, 0.04, 0.07), 0.6,
		[Color(0.04, 0.035, 0.06), Color(0.045, 0.04, 0.065), Color(0.035, 0.03, 0.05), Color(0.05, 0.045, 0.075)])
	var obsidian := _mat(Color(0.035, 0.03, 0.055), 0.35)
	obsidian.metallic = 0.25
	obsidian.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

	# Rune ring: emissive torus + orbiting rune blocks.
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.85
	tm.outer_radius = 3.1
	tm.rings = 48
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = _emissive(Color(0.2, 0.08, 0.4), Color(0.62, 0.3, 1.0), 2.6)
	ring.position = Vector3(0.0, 0.06, 0.0)
	ring.scale = Vector3(1.0, 0.25, 1.0)
	root.add_child(ring)
	for i in 12:
		var rune := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.3, 0.03, 0.12)
		rune.mesh = rb
		rune.material_override = _emissive(Color(0.2, 0.08, 0.4), Color(0.7, 0.4, 1.0), 2.2)
		var ang := TAU * float(i) / 12.0
		rune.position = Vector3(cos(ang) * 3.45, 0.05, sin(ang) * 3.45)
		rune.rotation.y = -ang + PI * 0.5
		root.add_child(rune)
	var ring_light := OmniLight3D.new()
	ring_light.light_color = Color(0.62, 0.3, 1.0)
	ring_light.light_energy = 0.85
	ring_light.omni_range = 6.0
	ring_light.position = Vector3(0, 0.7, 0)
	root.add_child(ring_light)

	# Obsidian pillars: arc of six behind, two broken at the flanks.
	var pillar_angles := [-1.15, -0.7, -0.25, 0.25, 0.7, 1.15]
	for i in pillar_angles.size():
		var ang: float = pillar_angles[i]
		var pos := Vector3(sin(ang) * 7.6, 0.0, -abs(cos(ang)) * 7.6 - 1.6)
		_pillar(root, rng, pos, 4.6 + float(i % 3) * 0.9, obsidian, 0.0)
	_pillar(root, rng, Vector3(-4.9, 0, 1.6), 2.1, obsidian, 7.0)
	_pillar(root, rng, Vector3(5.0, 0, 1.3), 1.6, obsidian, -9.0)
	# Shattered back wall.
	for i in 7:
		var wall := MeshInstance3D.new()
		var wb := BoxMesh.new()
		wb.size = Vector3(2.4, 2.2 + float(i % 3) * 1.1, 0.5)
		wall.mesh = wb
		wall.material_override = obsidian
		wall.position = Vector3(-7.2 + float(i) * 2.4, wb.size.y * 0.5 - 0.15, -11.2 - float(i % 2) * 0.7)
		wall.rotation.y = rng.randf_range(-0.08, 0.08)
		wall.rotation.z = rng.randf_range(-0.03, 0.03)
		root.add_child(wall)
	# Rubble + foreground framing.
	_place_prop(root, rng, "rock_smallA.glb", Vector3(-4.2, 0, 3.0), 0.7, Color(0.4, 0.38, 0.5))
	_place_prop(root, rng, "rock_smallA.glb", Vector3(4.3, 0, 2.8), 0.65, Color(0.4, 0.38, 0.5))
	_place_prop(root, rng, "stone_largeA.glb", Vector3(-3.7, 0, -1.9), 1.0, Color(0.38, 0.36, 0.48))
	_place_prop(root, rng, "rock_largeB.glb", Vector3(3.8, 0, -2.1), 1.1, Color(0.38, 0.36, 0.48))
	for i in 8:
		var rubble := MeshInstance3D.new()
		var rbm := BoxMesh.new()
		rbm.size = Vector3(rng.randf_range(0.25, 0.6), rng.randf_range(0.15, 0.35), rng.randf_range(0.25, 0.5))
		rubble.mesh = rbm
		rubble.material_override = obsidian
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(2.8, 6.2)
		rubble.position = Vector3(cos(ang) * rad, rbm.size.y * 0.4, sin(ang) * rad * 0.7 - 0.6)
		rubble.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.0, TAU), rng.randf_range(-0.2, 0.2))
		root.add_child(rubble)

	# Floating shards (coordinator bobs them via base_y/phase meta).
	for i in 8:
		var shard := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(rng.randf_range(0.22, 0.4), rng.randf_range(0.7, 1.4), rng.randf_range(0.22, 0.4))
		shard.mesh = pm
		var smat := _mat(Color(0.08, 0.05, 0.14), 0.3)
		smat.emission_enabled = true
		smat.emission = Color(0.55, 0.3, 1.0)
		smat.emission_energy_multiplier = 0.9
		shard.material_override = smat
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(3.8, 5.6)
		var base_y := rng.randf_range(1.6, 3.4)
		shard.position = Vector3(cos(ang) * rad, base_y, sin(ang) * rad * 0.75 - 0.8)
		shard.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.0, TAU), rng.randf_range(-0.4, 0.4))
		shard.set_meta("base_y", base_y)
		shard.set_meta("phase", rng.randf_range(0.0, TAU))
		root.add_child(shard)
		floating_shards.append(shard)

	# Purple rim spot from behind + slow void motes + stars.
	var rim := SpotLight3D.new()
	rim.light_color = Color(0.62, 0.3, 1.0)
	rim.light_energy = 3.4
	rim.spot_range = 22.0
	rim.spot_angle = 40.0
	rim.transform = Transform3D(Basis.looking_at((Vector3(0, 1.0, 0) - Vector3(0, 5.2, -7.5)).normalized(), Vector3.UP), Vector3(0, 5.2, -7.5))
	root.add_child(rim)
	root.add_child(_rising_motes(60, 7.0, Color(0.7, 0.45, 1.0, 0.7), 0.04, Vector3(0.0, 1.2, -0.6), Vector3(4.8, 1.6, 3.2), 0.05, 0.22))
	root.add_child(_stars(rng, 70))
	_pool_light(root, Color(0.78, 0.7, 1.0), 1.05)

	return {
		"root": root, "area_id": "citadel", "display_name": "Obsidian Citadel",
		"sky_top_color": Color(0.015, 0.008, 0.03), "sky_horizon_color": Color(0.07, 0.04, 0.12),
		"ground_bottom_color": Color(0.008, 0.005, 0.015), "ground_horizon_color": Color(0.05, 0.03, 0.09),
		"ambient_color": Color(0.34, 0.28, 0.48), "ambient_energy": 0.45,
		"fog_color": Color(0.05, 0.03, 0.09), "fog_density": 0.02,
		"sun_color": Color(0.7, 0.6, 1.0), "sun_energy": 0.9,
		"rim_color": Color(0.62, 0.3, 1.0), "rim_energy": 3.6,
		"lava_lights": [], "floating_shards": floating_shards, "aurora_bands": [],
	}


# ---------------------------------------------------------------------------
# Shared builders (mirroring battle.gd's _mat/_unshaded/_place_prop style)
# ---------------------------------------------------------------------------
static func _rng_or_default(rng: RandomNumberGenerator) -> RandomNumberGenerator:
	if rng != null:
		return rng
	var fallback := RandomNumberGenerator.new()
	fallback.seed = 20261210
	return fallback


static func _mat(color: Color, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


static func _unshaded(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func _emissive(albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var m := _mat(albedo, 0.5)
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	return m


## Stage base: ground cylinder + battle disc + flattened color patches,
## same dimensions as battle.gd's glade/cavern stages.
static func _ground(root: Node3D, rng: RandomNumberGenerator, ground_color: Color, disc_color: Color, disc_rough: float, patch_colors: Array) -> void:
	var ground := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 8.5
	cyl.bottom_radius = 9.4
	cyl.height = 0.5
	cyl.radial_segments = 40
	ground.mesh = cyl
	ground.material_override = _mat(ground_color)
	ground.position = Vector3(0.0, -0.25, 0.0)
	root.add_child(ground)
	var disc := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 3.4
	disc_mesh.bottom_radius = 3.4
	disc_mesh.height = 0.06
	disc_mesh.radial_segments = 40
	disc.mesh = disc_mesh
	disc.material_override = _mat(disc_color, disc_rough)
	disc.position = Vector3(0.0, 0.03, 0.0)
	root.add_child(disc)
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
		root.add_child(p)


static func _pool_light(root: Node3D, color: Color, energy: float) -> void:
	var pool := SpotLight3D.new()
	pool.light_color = color
	pool.light_energy = energy
	pool.spot_range = 14.0
	pool.spot_angle = 34.0
	var pos := Vector3(0.0, 7.5, 1.2)
	pool.transform = Transform3D(Basis.looking_at((Vector3.ZERO - pos).normalized(), Vector3.UP), pos)
	root.add_child(pool)


static func _snow_cap(root: Node3D, pos: Vector3, radius: float) -> void:
	var cap := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	cap.mesh = sm
	cap.material_override = _mat(Color(0.78, 0.84, 0.92), 0.95)
	cap.position = pos
	cap.scale = Vector3(1.0, 0.38, 1.0)
	root.add_child(cap)


static func _crystal_cluster(root: Node3D, rng: RandomNumberGenerator, spot: Vector3, col: Color) -> void:
	for j in 4:
		var shard := MeshInstance3D.new()
		if j == 0:
			var pm := PrismMesh.new()
			pm.size = Vector3(0.34, rng.randf_range(1.2, 1.8), 0.34)
			shard.mesh = pm
			shard.position = spot + Vector3(0.0, pm.size.y * 0.5, 0.0)
			shard.rotation = Vector3(deg_to_rad(rng.randf_range(-8.0, 8.0)), rng.randf_range(0.0, TAU), deg_to_rad(rng.randf_range(-8.0, 8.0)))
		else:
			var bm := BoxMesh.new()
			bm.size = Vector3(0.18, rng.randf_range(0.7, 1.3), 0.18)
			shard.mesh = bm
			shard.position = spot + Vector3(rng.randf_range(-0.3, 0.3), bm.size.y * 0.42, rng.randf_range(-0.25, 0.25))
			shard.rotation = Vector3(deg_to_rad(rng.randf_range(-18.0, 18.0)), rng.randf_range(0.0, TAU), deg_to_rad(45.0))
		var smat := _mat(col.darkened(0.35), 0.2)
		smat.emission_enabled = true
		smat.emission = col
		smat.emission_energy_multiplier = 1.8
		shard.material_override = smat
		root.add_child(shard)


static func _lava_pool(root: Node3D, rng: RandomNumberGenerator, spot: Vector3, lava_lights: Array) -> void:
	var pool := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = rng.randf_range(0.9, 1.3)
	pm.bottom_radius = pm.top_radius
	pm.height = 0.04
	pm.radial_segments = 20
	pool.mesh = pm
	pool.material_override = _emissive(Color(0.55, 0.16, 0.02), Color(1.0, 0.4, 0.06), 2.8)
	pool.position = spot
	root.add_child(pool)
	var ll := OmniLight3D.new()
	ll.light_color = Color(1.0, 0.45, 0.12)
	ll.light_energy = 1.15
	ll.omni_range = 5.5
	ll.position = spot + Vector3(0, 0.7, 0)
	root.add_child(ll)
	lava_lights.append(ll)


static func _pillar(root: Node3D, rng: RandomNumberGenerator, pos: Vector3, height: float, material: Material, tilt_deg: float) -> void:
	var pillar := Node3D.new()
	pillar.position = pos
	pillar.rotation.z = deg_to_rad(tilt_deg)
	pillar.rotation.y = rng.randf_range(0.0, TAU)
	root.add_child(pillar)
	var shaft := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.72, height, 0.72)
	shaft.mesh = bm
	shaft.material_override = material
	shaft.position = Vector3(0, height * 0.5, 0)
	pillar.add_child(shaft)
	var cap := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(1.0, 0.22, 1.0)
	cap.mesh = cb
	cap.material_override = material
	cap.position = Vector3(0, height + 0.11, 0)
	pillar.add_child(cap)
	var base := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(1.05, 0.3, 1.05)
	base.mesh = bb
	base.material_override = material
	base.position = Vector3(0, 0.15, 0)
	pillar.add_child(base)
	# Emissive rune strip down the front face.
	var strip := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.09, height * 0.72, 0.03)
	strip.mesh = sb
	strip.material_override = _emissive(Color(0.2, 0.08, 0.4), Color(0.62, 0.3, 1.0), 2.0)
	strip.position = Vector3(0, height * 0.52, 0.375)
	pillar.add_child(strip)


static func _stars(rng: RandomNumberGenerator, amount: int) -> GPUParticles3D:
	var stars := GPUParticles3D.new()
	stars.amount = amount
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
	return stars


static func _falling_weather(amount: int, lifetime: float, direction: Vector3, vel_min: float, vel_max: float, gravity: Vector3, quad_size: float, color: Color, pos: Vector3, extents: Vector3) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = lifetime
	particles.preprocess = lifetime
	var pm := ParticleProcessMaterial.new()
	pm.direction = direction
	pm.spread = 14.0
	pm.initial_velocity_min = vel_min
	pm.initial_velocity_max = vel_max
	pm.gravity = gravity
	pm.orbit_velocity_min = 0.08
	pm.orbit_velocity_max = 0.28
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	particles.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(quad_size, quad_size)
	var qm := _unshaded(color)
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = qm
	particles.draw_pass_1 = quad
	particles.position = pos
	return particles


static func _rising_motes(amount: int, lifetime: float, color: Color, quad_size: float, pos: Vector3, extents: Vector3, vel_min: float, vel_max: float) -> GPUParticles3D:
	var motes := GPUParticles3D.new()
	motes.amount = amount
	motes.lifetime = lifetime
	motes.preprocess = lifetime
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 24.0
	pm.initial_velocity_min = vel_min
	pm.initial_velocity_max = vel_max
	pm.gravity = Vector3.ZERO
	pm.orbit_velocity_min = 0.04
	pm.orbit_velocity_max = 0.16
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.scale_min = 0.5
	pm.scale_max = 1.1
	motes.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(quad_size, quad_size)
	var qm := _unshaded(color)
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = qm
	motes.draw_pass_1 = quad
	motes.position = pos
	return motes


# ---------------------------------------------------------------------------
# Prop placement (battle.gd _place_prop pattern, adapted for a root that is
# not yet inside the tree: heights come from local-transform AABB math
# instead of global_transform).
# ---------------------------------------------------------------------------
static func _place_prop(root: Node3D, rng: RandomNumberGenerator, fname: String, pos: Vector3, target_h: float, tint: Color = Color.WHITE) -> void:
	var scene: PackedScene = load(PROP_DIR + fname)
	if scene == null:
		return
	var inst: Node3D = scene.instantiate()
	inst.position = pos
	inst.rotation.y = rng.randf_range(0.0, TAU)
	root.add_child(inst)
	var h := _node_height(inst)
	if h > 0.01:
		inst.scale = Vector3.ONE * (target_h / h)
	if tint != Color.WHITE:
		_tint_all(inst, tint)


static func _tint_all(node: Node, mult: Color) -> void:
	var stack: Array[Node] = [node]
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


static func _node_height(n: Node) -> float:
	var aabbs: Array = []
	_collect_aabbs(n, Transform3D.IDENTITY, aabbs)
	if aabbs.is_empty():
		return 0.0
	var merged: AABB = aabbs[0]
	for i in range(1, aabbs.size()):
		merged = merged.merge(aabbs[i])
	return merged.size.y


static func _collect_aabbs(n: Node, parent_xf: Transform3D, out: Array) -> void:
	var xf := parent_xf
	if n is Node3D:
		xf = parent_xf * (n as Node3D).transform
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh:
			out.append(xf * mi.get_aabb())
	for c in n.get_children():
		_collect_aabbs(c, xf, out)
