class_name HeroTiers
extends RefCounted
## Ember Quest v4 — hero level visual tiers (Worker C).
##
## Coordinator call (after _style_character("hero") has run, and again on
## level-up):
##   var info := HeroTiers.apply_tier(hero_node, logic.hero_level())
##   print("hero tier: ", info)
##
## v5 customization: pass the player's chosen cape color as the optional
## third argument — a custom color (alpha > 0) wins over the tier cape
## color at every level; Color(0,0,0,0) keeps pure tier behavior:
##   HeroTiers.apply_tier(hero_node, level, CustomizationV5.cape_color(i))
## The Lv10+ gold trim still applies on top of a custom cape.
##
## Node-name contract, read from battle.gd v3 _style_character("hero"):
##   - "1H_Sword"   Node3D — the kept sword variant (scaled x1.3 by v3).
##                  Glow is applied to its MeshInstance3D descendants.
##                  Fallback: any visible node whose name contains "Sword".
##   - "Knight_Cape" MeshInstance3D — skinned cape, material_override deep
##                  red Color(0.55, 0.07, 0.1) in v3.
##   - cape cloth   unnamed MeshInstance3D with a BoxMesh of size
##                  Vector3(0.52, 0.95, 0.03) parented to the chest
##                  BoneAttachment3D (battle.gd hero_cape_cloth). Found
##                  defensively by that BoxMesh size under a
##                  BoneAttachment3D; gold trim strips are added to it.
## Every lookup is defensive: a missing node is skipped silently and
## reported as false in the returned Dictionary. apply_tier is idempotent —
## re-applying at any level first removes the previous tier's light /
## particles / trim, then applies the new tier from scratch.
##
## Tiers:
##   Sword:  Lv1-2 none · Lv3-4 faint emissive · Lv5-7 blue glow + point
##           light · Lv8-9 gold glow · Lv10+ gold glow + ember flame
##           particles rising off the blade.
##   Cape:   Lv1-4 deep red (v3) · Lv5-9 royal blue · Lv10+ black with
##           gold trim (gold emission + trim strips on the cloth panel).

const SWORD_NODE := "1H_Sword"
const CAPE_NODE := "Knight_Cape"
const CLOTH_BOX_SIZE := Vector3(0.52, 0.95, 0.03)
const LIGHT_NAME := "TierGlowLight"
const PARTICLES_NAME := "TierEmberFlames"
const TRIM_NAME := "TierCapeTrim"

const CAPE_RED := Color(0.55, 0.07, 0.1)
const CAPE_RED_EMISSION := Color(0.5, 0.05, 0.06)
const CAPE_BLUE := Color(0.1, 0.18, 0.62)
const CAPE_BLUE_EMISSION := Color(0.08, 0.15, 0.55)
const CAPE_BLACK := Color(0.05, 0.05, 0.07)
const CAPE_GOLD_EMISSION := Color(1.0, 0.72, 0.2)


## Pure tier lookup (no scene access) — safe for UI text.
static func tier_for_level(level: int) -> Dictionary:
	var sword_tier := 0
	var sword_glow := "none"
	if level >= 10:
		sword_tier = 4
		sword_glow = "ember_flames"
	elif level >= 8:
		sword_tier = 3
		sword_glow = "gold"
	elif level >= 5:
		sword_tier = 2
		sword_glow = "blue"
	elif level >= 3:
		sword_tier = 1
		sword_glow = "faint"
	var cape_tier := 0
	var cape_name := "deep_red"
	if level >= 10:
		cape_tier = 2
		cape_name = "gold_trimmed_black"
	elif level >= 5:
		cape_tier = 1
		cape_name = "royal_blue"
	return {
		"level": level,
		"sword_tier": sword_tier,
		"sword_glow": sword_glow,
		"cape_tier": cape_tier,
		"cape": cape_name,
	}


## Cape albedo for `level`: the custom color wins when one is set
## (alpha > 0); otherwise the level-tier color. Pure lookup, safe for
## UI text and tests. Color(0,0,0,0) is the "no customization" sentinel.
static func cape_color_for(level: int, custom_color: Color = Color(0, 0, 0, 0)) -> Color:
	if custom_color.a > 0.0:
		return custom_color
	return _cape_albedo_for_tier(int(tier_for_level(level)["cape_tier"]), Color(0, 0, 0, 0))


## Cape emission companion of cape_color_for(): custom colors emit
## their own deepened hue; tier colors keep their shipped emissions
## (incl. the Lv10+ gold emission).
static func cape_emission_for(level: int, custom_color: Color = Color(0, 0, 0, 0)) -> Color:
	if custom_color.a > 0.0:
		return Color(custom_color.r * 0.85, custom_color.g * 0.85, custom_color.b * 0.85)
	return _cape_emission_for_tier(int(tier_for_level(level)["cape_tier"]), Color(0, 0, 0, 0))


static func describe(level: int, custom_cape_name: String = "") -> String:
	var t := tier_for_level(level)
	var sword_txt: String = str({
		"none": "plain blade", "faint": "faint-glowing blade",
		"blue": "azure blade", "gold": "golden blade",
		"ember_flames": "ember-flame blade",
	}.get(t["sword_glow"], "plain blade"))
	var cape_txt: String = str({
		"deep_red": "crimson cape", "royal_blue": "royal cape",
		"gold_trimmed_black": "gold-trimmed black cape",
	}.get(t["cape"], "crimson cape"))
	if custom_cape_name != "":
		cape_txt = "%s cape" % custom_cape_name.to_lower()
	return "Lv %d · %s · %s" % [level, sword_txt, cape_txt]


## Applies the visual tier for `level` to the hero instance under
## `hero_root` (battle.gd's hero_node holder or hero_inst both work).
## `custom_cape_color` (v5 customization) overrides the tier cape color
## when its alpha > 0; the default keeps exact v4 behavior.
## Returns a Dictionary describing what was applied, for coordinator
## logging (v5 adds "cape_custom": bool and "cape_color": Color).
static func apply_tier(hero_root: Node3D, level: int, custom_cape_color: Color = Color(0, 0, 0, 0)) -> Dictionary:
	var info := tier_for_level(level)
	info["sword_found"] = false
	info["cape_found"] = false
	info["cape_cloth_found"] = false
	info["light_added"] = false
	info["particles_added"] = false
	info["trim_added"] = false
	info["cape_custom"] = custom_cape_color.a > 0.0
	info["cape_color"] = cape_color_for(level, custom_cape_color)
	if hero_root == null:
		return info

	var sword := _find_sword(hero_root)
	if sword != null:
		info["sword_found"] = true
		_clear_tier_children(sword)
		_apply_sword_glow(sword, int(info["sword_tier"]))
		if int(info["sword_tier"]) >= 2:
			info["light_added"] = _add_glow_light(sword, int(info["sword_tier"]))
		if int(info["sword_tier"]) >= 4:
			info["particles_added"] = _add_ember_flames(sword)

	var cape := _find_named(hero_root, CAPE_NODE) as MeshInstance3D
	if cape != null:
		info["cape_found"] = true
		_apply_cape_color(cape, int(info["cape_tier"]), custom_cape_color)

	var cloth := _find_cape_cloth(hero_root)
	if cloth != null:
		info["cape_cloth_found"] = true
		_apply_cape_color(cloth, int(info["cape_tier"]), custom_cape_color)
		if int(info["cape_tier"]) >= 2:
			info["trim_added"] = _add_cape_trim(cloth)
	return info


# ------------------------------------------------------------------- sword
static func _apply_sword_glow(sword: Node3D, tier: int) -> void:
	var emission := Color(0, 0, 0)
	var energy := 0.0
	match tier:
		1:
			emission = Color(0.65, 0.78, 1.0)
			energy = 0.35
		2:
			emission = Color(0.25, 0.5, 1.0)
			energy = 1.6
		3, 4:
			emission = Color(1.0, 0.72, 0.2)
			energy = 2.0 if tier == 3 else 2.4
	for mi in _each_mesh(sword):
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_surface_override_material(i)
			if mat == null:
				var mesh_mat := mi.mesh.surface_get_material(i)
				if mesh_mat == null:
					continue
				mat = mesh_mat.duplicate()
				mi.set_surface_override_material(i, mat)
			var sm := mat as StandardMaterial3D
			if sm == null:
				continue
			if tier == 0:
				sm.emission_enabled = false
			else:
				sm.emission_enabled = true
				sm.emission = emission
				sm.emission_energy_multiplier = energy


static func _add_glow_light(sword: Node3D, tier: int) -> bool:
	var light := OmniLight3D.new()
	light.name = LIGHT_NAME
	light.light_color = Color(0.3, 0.55, 1.0) if tier == 2 else Color(1.0, 0.72, 0.25)
	light.light_energy = 0.6
	light.omni_range = 1.6
	light.omni_attenuation = 1.2
	light.shadow_enabled = false
	light.position = _blade_center(sword)
	sword.add_child(light)
	return true


static func _add_ember_flames(sword: Node3D) -> bool:
	var aabb := _sword_aabb(sword)
	var center := _blade_center(sword)
	var particles := GPUParticles3D.new()
	particles.name = PARTICLES_NAME
	particles.amount = 28
	particles.lifetime = 0.55
	particles.preprocess = 0.55
	particles.visibility_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.03, maxf(0.1, aabb.size.y * 0.3), 0.03)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 18.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.55
	pm.gravity = Vector3(0, 0.35, 0)  # flames lick upward
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.75, 0.25, 1.0))
	ramp.set_color(1, Color(0.85, 0.25, 0.05, 0.0))
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	pm.color_ramp = ramp_tex
	particles.process_material = pm
	var spark := SphereMesh.new()
	spark.radius = 0.02
	spark.height = 0.04
	spark.radial_segments = 6
	spark.rings = 3
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1.0, 0.6, 0.15)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.vertex_color_use_as_albedo = true
	spark.material = smat
	particles.draw_pass_1 = spark
	particles.position = center
	sword.add_child(particles)
	return true


static func _clear_tier_children(sword: Node3D) -> void:
	for child_name in [LIGHT_NAME, PARTICLES_NAME]:
		var n := sword.get_node_or_null(child_name)
		if n != null:
			sword.remove_child(n)
			n.queue_free()


static func _sword_aabb(sword: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in _each_mesh(sword):
		var local: AABB = mi.transform * mi.get_aabb()
		if first:
			out = local
			first = false
		else:
			out = out.merge(local)
	return out


static func _blade_center(sword: Node3D) -> Vector3:
	var aabb := _sword_aabb(sword)
	if aabb.size == Vector3.ZERO:
		return Vector3(0, 0.35, 0)
	# Upper-middle of the blade, above the grip.
	return aabb.get_center() + Vector3(0, aabb.size.y * 0.22, 0)


# -------------------------------------------------------------------- cape
## Tier albedo, with a custom color (alpha > 0) taking precedence.
static func _cape_albedo_for_tier(tier: int, custom_color: Color) -> Color:
	if custom_color.a > 0.0:
		return custom_color
	match tier:
		1:
			return CAPE_BLUE
		2:
			return CAPE_BLACK
	return CAPE_RED


## Tier emission, with a custom color emitting its own deepened hue.
static func _cape_emission_for_tier(tier: int, custom_color: Color) -> Color:
	if custom_color.a > 0.0:
		return Color(custom_color.r * 0.85, custom_color.g * 0.85, custom_color.b * 0.85)
	match tier:
		1:
			return CAPE_BLUE_EMISSION
		2:
			return CAPE_GOLD_EMISSION
	return CAPE_RED_EMISSION


static func _apply_cape_color(mi: MeshInstance3D, tier: int, custom_color: Color = Color(0, 0, 0, 0)) -> void:
	var albedo := _cape_albedo_for_tier(tier, custom_color)
	var emission := _cape_emission_for_tier(tier, custom_color)
	var energy := 0.45
	if custom_color.a <= 0.0:
		match tier:
			1:
				energy = 0.5
			2:
				energy = 0.35
	var mat := mi.material_override as StandardMaterial3D
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.roughness = 0.9
		mi.material_override = mat
	mat.albedo_color = albedo
	mat.emission_enabled = true
	mat.emission = emission
	mat.emission_energy_multiplier = energy


## Gold edge strips on the flat cloth panel (local space: the cloth BoxMesh
## is centered, 0.52 wide x 0.95 tall). The skinned Knight_Cape gets gold
## emission only — rigid strips would not follow its skinning.
static func _add_cape_trim(cloth: MeshInstance3D) -> bool:
	var old := cloth.get_node_or_null(TRIM_NAME)
	if old != null:
		cloth.remove_child(old)
		old.queue_free()
	var trim := Node3D.new()
	trim.name = TRIM_NAME
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.85, 0.6, 0.15)
	gold.metallic = 0.65
	gold.metallic_specular = 0.5
	gold.roughness = 0.35
	gold.emission_enabled = true
	gold.emission = CAPE_GOLD_EMISSION
	gold.emission_energy_multiplier = 0.7
	var half_w := CLOTH_BOX_SIZE.x * 0.5
	var half_h := CLOTH_BOX_SIZE.y * 0.5
	var strips: Array = [
		[Vector3(-half_w, 0, 0), Vector3(0.035, CLOTH_BOX_SIZE.y, 0.04)],
		[Vector3(half_w, 0, 0), Vector3(0.035, CLOTH_BOX_SIZE.y, 0.04)],
		[Vector3(0, -half_h, 0), Vector3(CLOTH_BOX_SIZE.x, 0.035, 0.04)],
	]
	for s in strips:
		var strip := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = s[1]
		strip.mesh = bm
		strip.material_override = gold
		strip.position = s[0]
		trim.add_child(strip)
	cloth.add_child(trim)
	return true


# ------------------------------------------------------------------ lookup
static func _find_named(root: Node, want: String) -> Node:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur.name == want:
			return cur
		for c in cur.get_children():
			stack.append(c)
	return null


static func _find_sword(root: Node) -> Node3D:
	var exact := _find_named(root, SWORD_NODE)
	if exact is Node3D:
		return exact
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Node3D and (cur as Node3D).visible and cur.name.contains("Sword"):
			return cur as Node3D
		for c in cur.get_children():
			stack.append(c)
	return null


static func _find_cape_cloth(root: Node) -> MeshInstance3D:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and cur.get_parent() is BoneAttachment3D:
			var bm := (cur as MeshInstance3D).mesh as BoxMesh
			if bm != null and bm.size.distance_to(CLOTH_BOX_SIZE) < 0.05:
				return cur as MeshInstance3D
		for c in cur.get_children():
			stack.append(c)
	return null


static func _each_mesh(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			out.append(cur as MeshInstance3D)
		for c in cur.get_children():
			stack.append(c)
	return out
