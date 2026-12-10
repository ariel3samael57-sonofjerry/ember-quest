extends RefCounted
class_name AreasCh2V7

## Ember Quest v7 — CHAPTER 2 stage builders (Sunken Harbor, Ashen Library,
## Starfall Summit). Built in the same style as areas_v4.gd: a code-built
## Node3D tree of primitive meshes + Kenney props (res://assets/props/*.glb),
## GPUParticles3D weather, and a stage pool SpotLight. No scenes, no .tscn.
##
## ---------------------------------------------------------------------------
## COORDINATOR API
## ---------------------------------------------------------------------------
##   var stage: Dictionary = AreasCh2V7.build_for_area("harbor", stage_root)
##   # stage["root"] is already added under stage_root when a parent is
##   # passed; pass no parent to receive a detached root instead:
##   var stage2: Dictionary = AreasCh2V7.build_harbor()  # detached
##   stage_root.add_child(stage2["root"])
##
## build_for_area(area_id, parent, rng) dispatches on Chapter2V7 area ids:
##   "harbor"  -> build_harbor(parent, rng)
##   "library" -> build_library(parent, rng)
##   "summit"  -> build_summit(parent, rng)
##   anything else -> {} — keep areas_v4.gd / battle.gd builders for Ch.1.
##
## Each builder returns a Dictionary in the exact areas_v4.gd shape:
##   "root":              Node3D — the whole stage.
##   "area_id":           String — "harbor" | "library" | "summit".
##   "display_name":      String — "Sunken Harbor" | "Ashen Library" |
##                        "Starfall Summit".
##   "sky_top_color", "sky_horizon_color", "ground_bottom_color",
##   "ground_horizon_color": Color — feed to ProceduralSkyMaterial.
##   "ambient_color": Color, "ambient_energy": float — Environment ambient.
##   "fog_color": Color, "fog_density": float — Environment fog.
##   "sun_color": Color, "sun_energy": float — DirectionalLight3D key light.
##   "rim_color": Color, "rim_energy": float — rim SpotLight3D.
##   "lava_lights":       Array[OmniLight3D] — flicker these in _process
##                        (harbor water-glow lights, library candle lights;
##                        empty on the summit).
##   "floating_shards":   Array[MeshInstance3D] — bob these in _process;
##                        each carries meta "base_y" (float) and "phase"
##                        (float). Harbor glow-orbs, library floating books,
##                        summit star shards.
##   "aurora_bands":      Array[MeshInstance3D] — pulse material alpha in
##                        _process. Summit nebula bands; empty elsewhere.
##
## Builders never touch GameLogic or the WorldEnvironment. `parent` may be
## null (detached root); `rng` may be null (a fixed-seed RNG is used).
## Prop loads are null-guarded: a missing/unimported prop GLB is skipped,
## never fatal. All particle systems use preprocess so weather is already
## in flight on the first frame. Prop counts are kept modest for perf.

const PROP_DIR := "res://assets/props/"


static func build_for_area(area_id: String, parent: Node3D = null, rng: RandomNumberGenerator = null) -> Dictionary:
	match area_id:
		"harbor":
			return build_harbor(parent, rng)
		"library":
			return build_library(parent, rng)
		"summit":
			return build_summit(parent, rng)
	return {}


# ---------------------------------------------------------------------------
# Sunken Harbor — drowned docks, teal water glow, drifting mist
# ---------------------------------------------------------------------------
static func build_harbor(parent: Node3D = null, rng: RandomNumberGenerator = null) -> Dictionary:
	rng = _rng_or_default(rng)
	var root := Node3D.new()
	root.name = "SunkenHarborStage"
	var glow_lights: Array = []
	var floating_orbs: Array = []

	_ground(root, rng, Color(0.05, 0.09, 0.10), Color(0.10, 0.16, 0.16), 0.55,
		[Color(0.07, 0.12, 0.12), Color(0.06, 0.10, 0.11), Color(0.09, 0.14, 0.13), Color(0.05, 0.09, 0.10)])
	# Teal water ring around the battle disc, with a glowing rim.
	var water := MeshInstance3D.new()
	var wm := TorusMesh.new()
	wm.inner_radius = 3.55
	wm.outer_radius = 5.6
	wm.rings = 40
	wm.ring_segments = 6
	water.mesh = wm
	water.material_override = _emissive(Color(0.02, 0.10, 0.11), Color(0.10, 0.55, 0.55), 1.1)
	water.position = Vector3(0.0, 0.02, 0.0)
	water.scale = Vector3(1.0, 0.18, 1.0)
	root.add_child(water)
	var water_light := OmniLight3D.new()
	water_light.light_color = Color(0.15, 0.7, 0.7)
	water_light.light_energy = 0.8
	water_light.omni_range = 7.0
	water_light.position = Vector3(0.0, 0.8, -1.0)
	root.add_child(water_light)
	glow_lights.append(water_light)

	# Dock planks + posts (two short piers flanking the disc).
	var plank_mat := _mat(Color(0.16, 0.11, 0.07), 0.95)
	for side in [-1.0, 1.0]:
		for i in 5:
			var plank := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.7, 0.07, 0.42)
			plank.mesh = bm
			plank.material_override = plank_mat
			plank.position = Vector3(side * 4.6, 0.10, -2.2 + float(i) * 0.48)
			plank.rotation.y = rng.randf_range(-0.03, 0.03)
			root.add_child(plank)
		for i in 3:
			var post := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.09
			cm.bottom_radius = 0.11
			cm.height = 0.9
			cm.radial_segments = 8
			post.mesh = cm
			post.material_override = _mat(Color(0.10, 0.07, 0.045), 1.0)
			post.position = Vector3(side * 5.35, 0.35, -2.2 + float(i) * 1.0)
			root.add_child(post)
	# Sunken bell tower silhouette behind the stage.
	var tower := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(1.6, 5.2, 1.6)
	tower.mesh = tm
	tower.material_override = _mat(Color(0.06, 0.10, 0.11), 0.8)
	tower.position = Vector3(3.4, 2.2, -11.5)
	tower.rotation.z = deg_to_rad(4.0)
	root.add_child(tower)
	var bell := MeshInstance3D.new()
	var blm := SphereMesh.new()
	blm.radius = 0.42
	blm.height = 0.84
	bell.mesh = blm
	bell.material_override = _emissive(Color(0.25, 0.20, 0.06), Color(0.85, 0.65, 0.2), 0.7)
	bell.position = Vector3(3.15, 4.35, -11.5)
	bell.scale = Vector3(1.0, 0.85, 1.0)
	root.add_child(bell)

	# Driftwood, rocks and seaweed-tinted bushes (modest prop count).
	_place_prop(root, rng, "log.glb", Vector3(-3.4, 0, -2.6), 0.8, Color(0.55, 0.7, 0.68))
	_place_prop(root, rng, "log.glb", Vector3(3.6, 0, 2.4), 0.7, Color(0.55, 0.7, 0.68))
	_place_prop(root, rng, "stump_old.glb", Vector3(-4.4, 0, 1.2), 0.9, Color(0.5, 0.65, 0.62))
	_place_prop(root, rng, "rock_largeB.glb", Vector3(-5.2, 0, -3.4), 1.6, Color(0.5, 0.68, 0.68))
	_place_prop(root, rng, "rock_largeB.glb", Vector3(5.4, 0, -3.0), 1.4, Color(0.5, 0.68, 0.68))
	_place_prop(root, rng, "stone_largeA.glb", Vector3(4.2, 0, -1.8), 1.0, Color(0.55, 0.7, 0.7))
	_place_prop(root, rng, "rock_smallA.glb", Vector3(-4.3, 0, 3.0), 0.6, Color(0.6, 0.75, 0.75))
	_place_prop(root, rng, "rock_smallA.glb", Vector3(4.4, 0, 3.1), 0.55, Color(0.6, 0.75, 0.75))
	_place_prop(root, rng, "plant_bushSmall.glb", Vector3(-2.9, 0, -3.2), 0.7, Color(0.35, 0.75, 0.6))
	_place_prop(root, rng, "plant_bushSmall.glb", Vector3(2.8, 0, -3.4), 0.65, Color(0.35, 0.75, 0.6))
	for i in 8: # far silhouette rocks in the mist
		var x := -9.0 + float(i) * 2.6
		_place_prop(root, rng, "rock_largeB.glb", Vector3(x, 0.0, -10.5 - float(i % 3) * 0.8), 2.6 + float(i % 3) * 0.7, Color(0.3, 0.45, 0.47))

	# Harbor lanterns on posts (flicker lights for the coordinator).
	for spot in [Vector3(-4.9, 0, -0.6), Vector3(4.9, 0, -0.6)]:
		var post := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.06
		cm.bottom_radius = 0.08
		cm.height = 1.9
		cm.radial_segments = 8
		post.mesh = cm
		post.material_override = _mat(Color(0.08, 0.06, 0.04), 1.0)
		post.position = spot + Vector3(0, 0.95, 0)
		root.add_child(post)
		var lamp := MeshInstance3D.new()
		var lm := SphereMesh.new()
		lm.radius = 0.16
		lm.height = 0.32
		lamp.mesh = lm
		lamp.material_override = _emissive(Color(0.3, 0.22, 0.05), Color(1.0, 0.75, 0.3), 2.2)
		lamp.position = spot + Vector3(0, 2.0, 0)
		root.add_child(lamp)
		var ll := OmniLight3D.new()
		ll.light_color = Color(1.0, 0.75, 0.35)
		ll.light_energy = 0.9
		ll.omni_range = 4.5
		ll.position = spot + Vector3(0, 2.0, 0)
		root.add_child(ll)
		glow_lights.append(ll)

	# Floating glow-orbs over the water (coordinator bobs via base_y/phase).
	for i in 6:
		var orb := MeshInstance3D.new()
		var om := SphereMesh.new()
		om.radius = rng.randf_range(0.09, 0.16)
		om.height = om.radius * 2.0
		orb.mesh = om
		orb.material_override = _emissive(Color(0.05, 0.25, 0.25), Color(0.3, 0.95, 0.9), 2.4)
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(4.0, 5.2)
		var base_y := rng.randf_range(0.5, 1.3)
		orb.position = Vector3(cos(ang) * rad, base_y, sin(ang) * rad * 0.75)
		orb.set_meta("base_y", base_y)
		orb.set_meta("phase", rng.randf_range(0.0, TAU))
		root.add_child(orb)
		floating_orbs.append(orb)

	# Mist: slow rising motes + fine drizzle; moon + sparse stars.
	root.add_child(_rising_motes(70, 9.0, Color(0.75, 0.92, 0.92, 0.45), 0.09, Vector3(0.0, 0.4, -0.8), Vector3(5.5, 1.2, 3.6), 0.03, 0.12))
	root.add_child(_falling_weather(90, 3.5, Vector3(0.05, -1, 0), 1.2, 2.0, Vector3(0, -0.6, 0), 0.03, Color(0.8, 0.95, 0.95, 0.55), Vector3(0.0, 5.2, -0.6), Vector3(6.0, 0.4, 4.0)))
	var moon := MeshInstance3D.new()
	var mm := SphereMesh.new()
	mm.radius = 0.7
	mm.height = 1.4
	moon.mesh = mm
	moon.material_override = _unshaded(Color(0.85, 0.95, 0.95))
	moon.position = Vector3(5.6, 7.4, -16.0)
	root.add_child(moon)
	root.add_child(_stars(rng, 50))
	_pool_light(root, Color(0.75, 0.95, 0.92), 1.15)

	if parent != null:
		parent.add_child(root)
	return {
		"root": root, "area_id": "harbor", "display_name": "Sunken Harbor",
		"sky_top_color": Color(0.01, 0.03, 0.04), "sky_horizon_color": Color(0.05, 0.16, 0.17),
		"ground_bottom_color": Color(0.005, 0.015, 0.02), "ground_horizon_color": Color(0.04, 0.11, 0.11),
		"ambient_color": Color(0.32, 0.52, 0.52), "ambient_energy": 0.5,
		"fog_color": Color(0.06, 0.15, 0.16), "fog_density": 0.026,
		"sun_color": Color(0.65, 0.9, 0.88), "sun_energy": 1.0,
		"rim_color": Color(0.2, 0.85, 0.8), "rim_energy": 3.0,
		"lava_lights": glow_lights, "floating_shards": floating_orbs, "aurora_bands": [],
	}


# ---------------------------------------------------------------------------
# Ashen Library — towering shelves, warm amber candlelight, dust motes
# ---------------------------------------------------------------------------
static func build_library(parent: Node3D = null, rng: RandomNumberGenerator = null) -> Dictionary:
	rng = _rng_or_default(rng)
	var root := Node3D.new()
	root.name = "AshenLibraryStage"
	var candle_lights: Array = []
	var floating_books: Array = []

	_ground(root, rng, Color(0.10, 0.07, 0.045), Color(0.14, 0.10, 0.06), 0.8,
		[Color(0.12, 0.09, 0.055), Color(0.11, 0.075, 0.05), Color(0.13, 0.095, 0.06), Color(0.10, 0.07, 0.045)])
	# Worn rug ring under the battle disc.
	var rug := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 3.5
	rm.outer_radius = 4.3
	rm.rings = 36
	rm.ring_segments = 6
	rug.mesh = rm
	rug.material_override = _mat(Color(0.28, 0.10, 0.09), 1.0)
	rug.position = Vector3(0.0, 0.015, 0.0)
	rug.scale = Vector3(1.0, 0.12, 1.0)
	root.add_child(rug)

	# Bookshelf walls: frame boxes + colorful book-spine rows.
	var shelf_mat := _mat(Color(0.13, 0.08, 0.045), 0.95)
	var spine_colors := [Color(0.45, 0.16, 0.12), Color(0.16, 0.28, 0.4), Color(0.2, 0.38, 0.2), Color(0.5, 0.36, 0.14), Color(0.35, 0.2, 0.4), Color(0.55, 0.45, 0.3)]
	for s in 5:
		var shelf := Node3D.new()
		shelf.position = Vector3(-8.4 + float(s) * 4.2, 0.0, -8.6 - float(s % 2) * 0.7)
		shelf.rotation.y = rng.randf_range(-0.04, 0.04)
		root.add_child(shelf)
		var frame := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(3.6, 5.4, 0.5)
		frame.mesh = fb
		frame.material_override = shelf_mat
		frame.position = Vector3(0, 2.7, 0)
		shelf.add_child(frame)
		for row in 4:
			var x := -1.55
			while x < 1.45:
				var w := rng.randf_range(0.14, 0.3)
				var book := MeshInstance3D.new()
				var bb := BoxMesh.new()
				bb.size = Vector3(w, rng.randf_range(0.7, 0.95), 0.34)
				book.mesh = bb
				book.material_override = _mat(spine_colors[rng.randi_range(0, spine_colors.size() - 1)], 0.85)
				book.position = Vector3(x + w * 0.5, 0.75 + float(row) * 1.25, 0.22)
				book.rotation.z = rng.randf_range(-0.03, 0.03)
				shelf.add_child(book)
				x += w + rng.randf_range(0.01, 0.09)
	# Side shelves framing the stage.
	for side in [-1.0, 1.0]:
		var shelf := Node3D.new()
		shelf.position = Vector3(side * 7.4, 0.0, -3.2)
		shelf.rotation.y = side * deg_to_rad(28.0)
		root.add_child(shelf)
		var frame := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(3.0, 4.4, 0.5)
		frame.mesh = fb
		frame.material_override = shelf_mat
		frame.position = Vector3(0, 2.2, 0)
		shelf.add_child(frame)
		for row in 3:
			var x := -1.3
			while x < 1.2:
				var w := rng.randf_range(0.14, 0.28)
				var book := MeshInstance3D.new()
				var bb := BoxMesh.new()
				bb.size = Vector3(w, rng.randf_range(0.65, 0.9), 0.34)
				book.mesh = bb
				book.material_override = _mat(spine_colors[rng.randi_range(0, spine_colors.size() - 1)], 0.85)
				book.position = Vector3(x + w * 0.5, 0.7 + float(row) * 1.2, 0.22)
				shelf.add_child(book)
				x += w + rng.randf_range(0.01, 0.08)

	# Reading stools + fallen books + a potted plant (modest prop count).
	_place_prop(root, rng, "stump_old.glb", Vector3(-3.6, 0, -2.2), 0.7, Color(0.75, 0.6, 0.45))
	_place_prop(root, rng, "stump_old.glb", Vector3(3.7, 0, -2.4), 0.65, Color(0.75, 0.6, 0.45))
	_place_prop(root, rng, "log.glb", Vector3(-4.4, 0, 2.2), 0.6, Color(0.7, 0.55, 0.4))
	_place_prop(root, rng, "plant_bushSmall.glb", Vector3(4.5, 0, 2.3), 0.8, Color(0.55, 0.7, 0.4))
	_place_prop(root, rng, "stone_largeA.glb", Vector3(-5.0, 0, -0.6), 0.9, Color(0.6, 0.5, 0.42))
	_place_prop(root, rng, "rock_smallA.glb", Vector3(4.9, 0, -0.4), 0.5, Color(0.6, 0.5, 0.42))
	for i in 6:
		var book := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(rng.randf_range(0.3, 0.45), 0.06, rng.randf_range(0.22, 0.32))
		book.mesh = bb
		book.material_override = _mat(spine_colors[i % spine_colors.size()], 0.9)
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(3.9, 5.4)
		book.position = Vector3(cos(ang) * rad, 0.05, sin(ang) * rad * 0.7)
		book.rotation.y = rng.randf_range(0.0, TAU)
		root.add_child(book)

	# Candle clusters (flicker lights for the coordinator).
	for spot in [Vector3(-2.8, 0, -2.6), Vector3(2.9, 0, -2.5), Vector3(0.0, 0, -4.4)]:
		for j in 3:
			var candle := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.045
			cm.bottom_radius = 0.055
			cm.height = rng.randf_range(0.25, 0.5)
			cm.radial_segments = 8
			candle.mesh = cm
			candle.material_override = _mat(Color(0.85, 0.78, 0.62), 0.6)
			candle.position = spot + Vector3(rng.randf_range(-0.14, 0.14), cm.height * 0.5, rng.randf_range(-0.14, 0.14))
			root.add_child(candle)
			var flame := MeshInstance3D.new()
			var fm := SphereMesh.new()
			fm.radius = 0.045
			fm.height = 0.09
			flame.mesh = fm
			flame.material_override = _emissive(Color(0.4, 0.2, 0.02), Color(1.0, 0.65, 0.2), 3.0)
			flame.position = candle.position + Vector3(0, cm.height * 0.5 + 0.07, 0)
			flame.scale = Vector3(0.8, 1.4, 0.8)
			root.add_child(flame)
		var cl := OmniLight3D.new()
		cl.light_color = Color(1.0, 0.68, 0.3)
		cl.light_energy = 1.0
		cl.omni_range = 5.0
		cl.position = spot + Vector3(0, 0.7, 0)
		root.add_child(cl)
		candle_lights.append(cl)

	# Floating books drifting overhead (coordinator bobs via base_y/phase).
	for i in 5:
		var book := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(0.42, 0.07, 0.3)
		book.mesh = bb
		book.material_override = _mat(spine_colors[i % spine_colors.size()], 0.85)
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(2.6, 4.4)
		var base_y := rng.randf_range(1.8, 3.0)
		book.position = Vector3(cos(ang) * rad, base_y, sin(ang) * rad * 0.7 - 0.6)
		book.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, TAU), rng.randf_range(-0.3, 0.3))
		book.set_meta("base_y", base_y)
		book.set_meta("phase", rng.randf_range(0.0, TAU))
		root.add_child(book)
		floating_books.append(book)

	# Warm amber dust motes drifting in the candlelight.
	root.add_child(_rising_motes(80, 10.0, Color(1.0, 0.8, 0.45, 0.55), 0.035, Vector3(0.0, 1.0, -0.8), Vector3(4.8, 1.8, 3.2), 0.02, 0.09))
	_pool_light(root, Color(1.0, 0.85, 0.6), 1.15)

	if parent != null:
		parent.add_child(root)
	return {
		"root": root, "area_id": "library", "display_name": "Ashen Library",
		"sky_top_color": Color(0.03, 0.02, 0.01), "sky_horizon_color": Color(0.10, 0.06, 0.025),
		"ground_bottom_color": Color(0.015, 0.01, 0.005), "ground_horizon_color": Color(0.07, 0.045, 0.02),
		"ambient_color": Color(0.52, 0.40, 0.26), "ambient_energy": 0.5,
		"fog_color": Color(0.08, 0.05, 0.02), "fog_density": 0.018,
		"sun_color": Color(1.0, 0.8, 0.55), "sun_energy": 1.05,
		"rim_color": Color(1.0, 0.62, 0.25), "rim_energy": 2.8,
		"lava_lights": candle_lights, "floating_shards": floating_books, "aurora_bands": [],
	}


# ---------------------------------------------------------------------------
# Starfall Summit — deep blue night peak, falling stars, nebula bands
# ---------------------------------------------------------------------------
static func build_summit(parent: Node3D = null, rng: RandomNumberGenerator = null) -> Dictionary:
	rng = _rng_or_default(rng)
	var root := Node3D.new()
	root.name = "StarfallSummitStage"
	var floating_shards: Array = []

	_ground(root, rng, Color(0.05, 0.06, 0.11), Color(0.09, 0.11, 0.19), 0.4,
		[Color(0.07, 0.09, 0.16), Color(0.06, 0.08, 0.14), Color(0.08, 0.10, 0.18), Color(0.055, 0.07, 0.13)])
	# Fallen-star craters: small glowing discs scattered on the disc.
	for i in 6:
		var crater := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var r := rng.randf_range(0.18, 0.34)
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.02
		cm.radial_segments = 14
		crater.mesh = cm
		crater.material_override = _emissive(Color(0.08, 0.10, 0.25), Color(0.45, 0.6, 1.0), 1.8)
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(1.4, 3.0)
		crater.position = Vector3(cos(ang) * rad, 0.05, sin(ang) * rad * 0.75)
		root.add_child(crater)

	# Star-crystal clusters with a blue light.
	var crystal_spots := [Vector3(-2.8, 0, -2.1), Vector3(2.9, 0, -2.0), Vector3(-3.7, 0, 1.2), Vector3(3.8, 0, 1.4)]
	for ci in crystal_spots.size():
		_crystal_cluster(root, rng, crystal_spots[ci], Color(0.5, 0.65, 1.0))
		if ci == 0:
			var cl := OmniLight3D.new()
			cl.light_color = Color(0.45, 0.6, 1.0)
			cl.light_energy = 0.9
			cl.omni_range = 5.5
			cl.position = crystal_spots[ci] + Vector3(0, 0.9, 0)
			root.add_child(cl)

	# Summit cairns: stacked stones marking the trail.
	for spot in [Vector3(-4.6, 0, -1.4), Vector3(4.7, 0, -1.2), Vector3(0.0, 0, -4.8)]:
		var y := 0.0
		for j in 4:
			var stone := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.34 - float(j) * 0.055
			sm.height = sm.radius * 2.0
			stone.mesh = sm
			stone.material_override = _mat(Color(0.16, 0.19, 0.28), 0.9)
			stone.position = spot + Vector3(rng.randf_range(-0.04, 0.04), y + sm.radius * 0.55, rng.randf_range(-0.04, 0.04))
			stone.scale = Vector3(1.1, 0.62, 1.0)
			root.add_child(stone)
			y += sm.radius * 0.95
		var top_star := MeshInstance3D.new()
		var tm := SphereMesh.new()
		tm.radius = 0.09
		tm.height = 0.18
		top_star.mesh = tm
		top_star.material_override = _emissive(Color(0.2, 0.25, 0.5), Color(0.7, 0.8, 1.0), 2.6)
		top_star.position = spot + Vector3(0, y + 0.12, 0)
		root.add_child(top_star)

	# Snow-dusted pines, rocks and the far ridge (modest prop count).
	var pine_spots := [Vector3(-6.2, 0, -4.4), Vector3(6.4, 0, -4.0), Vector3(-5.4, 0, -6.2), Vector3(5.6, 0, -6.6)]
	for i in pine_spots.size():
		_place_prop(root, rng, "tree_pineRoundC.glb", pine_spots[i], 3.4 + float(i % 3) * 0.6, Color(0.5, 0.6, 0.85))
	_place_prop(root, rng, "tree_tall_dark.glb", Vector3(-7.2, 0, -2.0), 4.2, Color(0.4, 0.48, 0.7))
	_place_prop(root, rng, "tree_tall_dark.glb", Vector3(7.3, 0, -1.8), 4.0, Color(0.4, 0.48, 0.7))
	_place_prop(root, rng, "rock_largeB.glb", Vector3(-4.0, 0, -2.5), 1.3, Color(0.55, 0.62, 0.85))
	_place_prop(root, rng, "stone_largeA.glb", Vector3(4.1, 0, -2.7), 1.1, Color(0.55, 0.62, 0.85))
	_place_prop(root, rng, "rock_smallA.glb", Vector3(-4.3, 0, 2.9), 0.6, Color(0.62, 0.7, 0.9))
	_place_prop(root, rng, "rock_smallA.glb", Vector3(4.4, 0, 2.8), 0.55, Color(0.62, 0.7, 0.9))
	for i in 9:
		var x := -10.0 + float(i) * 2.5
		_place_prop(root, rng, "rock_largeB.glb", Vector3(x, 0.0, -11.0 - float(i % 3) * 0.9), 3.0 + float(i % 4) * 0.7, Color(0.28, 0.34, 0.55))

	# Floating star shards (coordinator bobs via base_y/phase meta).
	for i in 7:
		var shard := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(rng.randf_range(0.18, 0.3), rng.randf_range(0.6, 1.1), rng.randf_range(0.18, 0.3))
		shard.mesh = pm
		var smat := _mat(Color(0.10, 0.14, 0.30), 0.25)
		smat.emission_enabled = true
		smat.emission = Color(0.55, 0.7, 1.0)
		smat.emission_energy_multiplier = 1.6
		shard.material_override = smat
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(3.6, 5.4)
		var base_y := rng.randf_range(1.7, 3.3)
		shard.position = Vector3(cos(ang) * rad, base_y, sin(ang) * rad * 0.75 - 0.8)
		shard.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.0, TAU), rng.randf_range(-0.4, 0.4))
		shard.set_meta("base_y", base_y)
		shard.set_meta("phase", rng.randf_range(0.0, TAU))
		root.add_child(shard)
		floating_shards.append(shard)

	# Nebula bands (aurora_bands slot: coordinator pulses their alpha).
	var nebula_bands: Array = []
	var band_specs := [
		[Color(0.25, 0.35, 1.0, 0.14), Vector2(26.0, 2.4), Vector3(0.0, 8.6, -17.5), -0.04],
		[Color(0.5, 0.3, 1.0, 0.11), Vector2(21.0, 1.7), Vector3(-0.7, 7.6, -16.8), 0.03],
		[Color(0.3, 0.7, 1.0, 0.16), Vector2(24.0, 0.7), Vector3(0.3, 8.0, -17.1), -0.05],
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
		nebula_bands.append(band)
	# Big moon + dense starfield.
	var moon := MeshInstance3D.new()
	var mm := SphereMesh.new()
	mm.radius = 1.0
	mm.height = 2.0
	moon.mesh = mm
	moon.material_override = _unshaded(Color(0.9, 0.94, 1.0))
	moon.position = Vector3(-5.4, 7.8, -16.0)
	root.add_child(moon)
	root.add_child(_stars(rng, 150))

	# Falling stars: fast diagonal streaks + gentle snow sparkle.
	root.add_child(_falling_weather(46, 2.2, Vector3(-0.55, -1, 0), 3.2, 5.0, Vector3(0, -1.2, 0), 0.09, Color(0.85, 0.9, 1.0, 0.95), Vector3(1.5, 6.4, -1.2), Vector3(7.0, 0.5, 4.4)))
	root.add_child(_falling_weather(120, 7.0, Vector3(0.1, -1, 0), 0.4, 0.9, Vector3(0, -0.3, 0), 0.04, Color(0.85, 0.9, 1.0, 0.8), Vector3(0.0, 5.4, -0.6), Vector3(6.5, 0.4, 4.2)))
	_pool_light(root, Color(0.8, 0.87, 1.0), 1.2)

	if parent != null:
		parent.add_child(root)
	return {
		"root": root, "area_id": "summit", "display_name": "Starfall Summit",
		"sky_top_color": Color(0.005, 0.008, 0.03), "sky_horizon_color": Color(0.04, 0.07, 0.16),
		"ground_bottom_color": Color(0.004, 0.006, 0.015), "ground_horizon_color": Color(0.03, 0.05, 0.11),
		"ambient_color": Color(0.30, 0.38, 0.60), "ambient_energy": 0.5,
		"fog_color": Color(0.03, 0.05, 0.11), "fog_density": 0.015,
		"sun_color": Color(0.75, 0.83, 1.0), "sun_energy": 1.1,
		"rim_color": Color(0.45, 0.6, 1.0), "rim_energy": 3.4,
		"lava_lights": [], "floating_shards": floating_shards, "aurora_bands": nebula_bands,
	}


# ---------------------------------------------------------------------------
# Shared builders (copied from areas_v4.gd's helpers, same behavior)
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
## same dimensions as areas_v4.gd / battle.gd stages.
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
# Prop placement (areas_v4.gd _place_prop pattern: heights come from
# local-transform AABB math, so props scale correctly before the root
# enters the tree).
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
