extends RefCounted
## Shared, short-lived visual feedback for the shore scene and the campaign.
## Backward-compatible 4-arg play() plus optional 5th `options` dict for
## tide-charge visuals, brass shell ejection, and surface impact FX.
## Uses cached shared meshes/materials and per-instance `transparency` fades
## to eliminate per-shot mesh/material allocation and shader churn.

static var _cache: Dictionary = {}


static func _get_cache() -> Dictionary:
	if not _cache.is_empty():
		return _cache

	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.042
	core_mesh.height = 0.084
	core_mesh.radial_segments = 8
	core_mesh.rings = 4

	var fin_mesh := CylinderMesh.new()
	fin_mesh.top_radius = 0.002
	fin_mesh.bottom_radius = 0.036
	fin_mesh.height = 0.17
	fin_mesh.radial_segments = 5

	var smoke_mesh := SphereMesh.new()
	smoke_mesh.radius = 0.038
	smoke_mesh.height = 0.076
	smoke_mesh.radial_segments = 6
	smoke_mesh.rings = 3

	var shell_mesh := CylinderMesh.new()
	shell_mesh.top_radius = 0.0055
	shell_mesh.bottom_radius = 0.0055
	shell_mesh.height = 0.022
	shell_mesh.radial_segments = 6

	var tracer_mesh := CylinderMesh.new()
	tracer_mesh.top_radius = 0.45
	tracer_mesh.bottom_radius = 1.0
	tracer_mesh.height = 1.0
	tracer_mesh.radial_segments = 6

	var water_cone := CylinderMesh.new()
	water_cone.top_radius = 0.05
	water_cone.bottom_radius = 0.18
	water_cone.height = 0.48
	water_cone.radial_segments = 8

	var water_ring := TorusMesh.new()
	water_ring.inner_radius = 0.16
	water_ring.outer_radius = 0.22
	water_ring.rings = 14
	water_ring.ring_segments = 6

	var spark_box := BoxMesh.new()
	spark_box.size = Vector3(0.018, 0.018, 0.10)

	var leaf_box := BoxMesh.new()
	leaf_box.size = Vector3(0.06, 0.015, 0.09)

	var dust_mesh := SphereMesh.new()
	dust_mesh.radius = 0.075
	dust_mesh.height = 0.15
	dust_mesh.radial_segments = 6
	dust_mesh.rings = 3

	var shell_mat := StandardMaterial3D.new()
	shell_mat.albedo_color = Color("#e8be62")
	shell_mat.metallic = 0.65
	shell_mat.roughness = 0.35

	_cache = {
		"core_mesh": core_mesh,
		"fin_mesh": fin_mesh,
		"smoke_mesh": smoke_mesh,
		"shell_mesh": shell_mesh,
		"tracer_mesh": tracer_mesh,
		"water_cone": water_cone,
		"water_ring": water_ring,
		"spark_box": spark_box,
		"leaf_box": leaf_box,
		"dust_mesh": dust_mesh,
		"core_mat_normal": _unshaded_alpha(Color("#fff4c4")),
		"core_mat_tide": _unshaded_alpha(Color("#9cfaff")),
		"fin_mat_normal": _unshaded_alpha(Color("#ffbe55"), true),
		"fin_mat_tide": _unshaded_alpha(Color("#4ce8ff"), true),
		"smoke_mat": _unshaded_alpha(Color(0.86, 0.90, 0.92, 0.34)),
		"shell_mat": shell_mat,
		"tracer_mat_normal": _unshaded_alpha(Color("#ffdc96")),
		"tracer_mat_crit": _unshaded_alpha(Color("#ffe25c")),
		"tracer_mat_tide": _unshaded_alpha(Color("#6cfaff")),
		"water_mat_normal": _unshaded_alpha(Color("#dcf9ff")),
		"water_mat_tide": _unshaded_alpha(Color("#b8ffff")),
		"water_ring_mat": _unshaded_alpha(Color("#a8f4f8")),
		"spark_mat_normal": _unshaded_alpha(Color("#ffbe5c")),
		"spark_mat_crit": _unshaded_alpha(Color("#ffe261")),
		"spark_mat_tide": _unshaded_alpha(Color("#6ef8ff")),
		"leaf_mat_0": _matte_alpha(Color("#5bb360"), 0.85),
		"leaf_mat_1": _matte_alpha(Color("#d9c25b"), 0.85),
		"dust_mat": _matte_alpha(Color("#d9cca8"), 0.92),
	}
	return _cache


static func _unshaded_alpha(color: Color, double_sided := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _matte_alpha(color: Color, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


static func _make_fx_mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func play(
	parent: Node3D,
	muzzle: Vector3,
	hit_pos: Vector3,
	is_headshot: bool,
	options: Dictionary = {}
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var cache := _get_cache()
	var tide_charged: bool = bool(options.get("tide_charged", false))
	var impact_kind: String = str(options.get("impact_kind", ""))
	var impact_normal: Vector3 = options.get("impact_normal", Vector3.UP)
	if impact_normal.length_squared() < 0.001:
		impact_normal = Vector3.UP
	var dir := (hit_pos - muzzle).normalized() if muzzle.distance_squared_to(hit_pos) > 0.0001 else Vector3.FORWARD
	var dist := muzzle.distance_to(hit_pos)

	_spawn_muzzle_flash(parent, cache, muzzle, dir, tide_charged)
	_spawn_muzzle_smoke(parent, cache, muzzle, dir)
	if options.has("eject_pos") and options.has("eject_right"):
		_spawn_shell_casing(parent, cache, options.eject_pos as Vector3, options.eject_right as Vector3, dir)
	if dist >= 0.25:
		_spawn_tracer(parent, cache, muzzle, hit_pos, dir, dist, is_headshot, tide_charged)
	if impact_kind != "" and impact_kind != "none":
		_spawn_impact(parent, cache, hit_pos, impact_normal.normalized(), impact_kind, tide_charged)


static func _spawn_muzzle_flash(parent: Node3D, cache: Dictionary, muzzle: Vector3, dir: Vector3, tide_charged: bool) -> void:
	var flame_col := Color("#4ce8ff") if tide_charged else Color("#ffbe55")

	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = muzzle
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	root.global_basis = Basis.looking_at(dir, up_ref)
	root.rotate_object_local(Vector3.FORWARD, randf_range(0.0, TAU))

	var core := _make_fx_mesh(cache.core_mesh, cache.core_mat_tide if tide_charged else cache.core_mat_normal)
	if tide_charged:
		core.scale = Vector3.ONE * (0.052 / 0.042)
	root.add_child(core)

	var fin_mat: Material = cache.fin_mat_tide if tide_charged else cache.fin_mat_normal
	var fin_mesh: Mesh = cache.fin_mesh
	var fin_scale := 1.4 if tide_charged else 1.0
	var fins: Array[MeshInstance3D] = []
	for i in 3:
		var fin := _make_fx_mesh(fin_mesh, fin_mat)
		if i == 0:
			fin.rotation.x = -PI * 0.5
			fin.position = Vector3(0.0, 0.0, -0.17 * fin_scale * 0.45)
			fin.scale = Vector3.ONE * fin_scale
		else:
			fin.rotation.z = PI * 0.5 * (1.0 if i == 1 else -1.0)
			fin.rotation.y = randf_range(-0.2, 0.2)
			fin.scale = Vector3(0.65, 0.55, 0.65) * fin_scale
		root.add_child(fin)
		fins.append(fin)

	var light := OmniLight3D.new()
	light.light_color = flame_col
	light.light_energy = 2.8 if tide_charged else 1.85
	light.omni_range = 5.6 if tide_charged else 4.2
	light.light_specular = 0.35
	root.add_child(light)

	var ft := parent.create_tween()
	ft.set_parallel(true)
	ft.tween_property(core, "transparency", 1.0, 0.055)
	for fin in fins:
		ft.tween_property(fin, "transparency", 1.0, 0.065)
	ft.tween_property(root, "scale", Vector3.ONE * 1.35, 0.06)
	ft.tween_property(light, "light_energy", 0.0, 0.065)
	ft.chain().tween_callback(root.queue_free)


static func _spawn_muzzle_smoke(parent: Node3D, cache: Dictionary, muzzle: Vector3, dir: Vector3) -> void:
	var smoke := _make_fx_mesh(cache.smoke_mesh, cache.smoke_mat)
	parent.add_child(smoke)
	smoke.global_position = muzzle + dir * 0.08
	var end_pos := smoke.global_position + dir * 0.16 + Vector3.UP * 0.24
	var st := parent.create_tween()
	st.set_parallel(true)
	st.tween_property(smoke, "global_position", end_pos, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	st.tween_property(smoke, "scale", Vector3.ONE * 2.4, 0.26)
	st.tween_property(smoke, "transparency", 1.0, 0.26)
	st.chain().tween_callback(smoke.queue_free)


static func _spawn_shell_casing(parent: Node3D, cache: Dictionary, pos: Vector3, right: Vector3, forward: Vector3) -> void:
	var shell := _make_fx_mesh(cache.shell_mesh, cache.shell_mat)
	parent.add_child(shell)
	shell.global_position = pos
	var side := right.normalized()
	var apex := pos + side * randf_range(0.22, 0.34) + Vector3.UP * randf_range(0.14, 0.22) - forward * 0.08
	var drop := apex + side * 0.22 + Vector3.DOWN * 0.58
	var ct := parent.create_tween()
	ct.tween_property(shell, "global_position", apex, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ct.parallel().tween_property(shell, "rotation", Vector3(randf_range(3.0, 6.0), randf_range(2.0, 5.0), randf_range(4.0, 8.0)), 0.34)
	ct.chain().tween_property(shell, "global_position", drop, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	ct.tween_callback(shell.queue_free)


static func _spawn_tracer(
	parent: Node3D,
	cache: Dictionary,
	muzzle: Vector3,
	hit_pos: Vector3,
	dir: Vector3,
	dist: float,
	is_headshot: bool,
	tide_charged: bool
) -> void:
	var bolt_len := clampf(dist * 0.42, 0.35, 6.0 if tide_charged else 4.2)
	var rad := 0.011 if tide_charged else (0.009 if is_headshot else 0.0065)
	var mat: Material = cache.tracer_mat_tide if tide_charged else (cache.tracer_mat_crit if is_headshot else cache.tracer_mat_normal)
	var beam := _make_fx_mesh(cache.tracer_mesh, mat)
	parent.add_child(beam)
	beam.global_basis = Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3(rad, bolt_len, rad))
	var start_mid := muzzle + dir * minf(bolt_len * 0.5, dist * 0.5)
	var end_mid := hit_pos - dir * minf(bolt_len * 0.45, dist * 0.45)
	beam.global_position = start_mid
	var flight := clampf(dist / 220.0, 0.045, 0.095)
	var bt := parent.create_tween()
	bt.set_parallel(true)
	bt.tween_property(beam, "global_position", end_mid, flight).set_trans(Tween.TRANS_LINEAR)
	bt.tween_property(beam, "transparency", 1.0, flight + 0.03)
	bt.chain().tween_callback(beam.queue_free)


static func _spawn_impact(parent: Node3D, cache: Dictionary, pos: Vector3, normal: Vector3, kind: String, tide_charged: bool) -> void:
	match kind:
		"water":
			var col := _make_fx_mesh(cache.water_cone, cache.water_mat_tide if tide_charged else cache.water_mat_normal)
			var h_scale := (0.65 / 0.48) if tide_charged else 1.0
			col.scale = Vector3(1.0, h_scale, 1.0)
			parent.add_child(col)
			col.global_position = pos + Vector3.UP * 0.12
			var ct := parent.create_tween()
			ct.tween_property(col, "scale", Vector3(1.4, 1.85 * h_scale, 1.4), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			ct.parallel().tween_property(col, "global_position", pos + Vector3.UP * 0.36, 0.14)
			ct.chain().tween_property(col, "scale", Vector3(1.8, 0.25 * h_scale, 1.8), 0.20)
			ct.parallel().tween_property(col, "transparency", 1.0, 0.22)
			ct.tween_callback(col.queue_free)

			var ring := _make_fx_mesh(cache.water_ring, cache.water_ring_mat)
			parent.add_child(ring)
			ring.global_position = pos + Vector3.UP * 0.04
			ring.scale = Vector3(0.6, 0.25, 0.6)
			var rt := parent.create_tween()
			rt.set_parallel(true)
			rt.tween_property(ring, "scale", Vector3(4.2, 0.2, 4.2), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			rt.tween_property(ring, "transparency", 1.0, 0.42)
			rt.chain().tween_callback(ring.queue_free)

		"spark", "crit":
			var mat: Material = cache.spark_mat_tide if tide_charged else (cache.spark_mat_crit if kind == "crit" else cache.spark_mat_normal)
			var count := 6 if kind == "crit" else 4
			var z_scale := 1.4 if kind == "crit" else 1.0
			var group := Node3D.new()
			parent.add_child(group)
			group.global_position = pos
			var st := parent.create_tween()
			st.set_parallel(true)
			for i in count:
				var sp := _make_fx_mesh(cache.spark_box, mat)
				group.add_child(sp)
				var burst := (normal + Vector3(randf_range(-0.9, 0.9), randf_range(-0.4, 0.9), randf_range(-0.9, 0.9))).normalized()
				var up_r := Vector3.UP if absf(burst.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
				sp.global_basis = Basis.looking_at(burst, up_r) * Basis.from_scale(Vector3(1.0, 1.0, z_scale))
				st.tween_property(sp, "position", burst * randf_range(0.35, 0.72), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				st.tween_property(sp, "transparency", 1.0, 0.18)
			st.chain().tween_callback(group.queue_free)

		"foliage":
			var group := Node3D.new()
			parent.add_child(group)
			group.global_position = pos
			var lt := parent.create_tween()
			lt.set_parallel(true)
			for i in 5:
				var leaf := _make_fx_mesh(cache.leaf_box, cache.leaf_mat_0 if i % 2 == 0 else cache.leaf_mat_1)
				group.add_child(leaf)
				var v := Vector3(randf_range(-0.6, 0.6), randf_range(0.1, 0.55), randf_range(-0.6, 0.6))
				lt.tween_property(leaf, "position", v + Vector3.DOWN * 0.45, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				lt.tween_property(leaf, "rotation", Vector3(randf_range(1.5, 4.0), randf_range(1.5, 4.0), randf_range(1.5, 4.0)), 0.34)
				lt.tween_property(leaf, "transparency", 1.0, 0.34)
			lt.chain().tween_callback(group.queue_free)

		_:
			var puff := _make_fx_mesh(cache.dust_mesh, cache.dust_mat)
			parent.add_child(puff)
			puff.global_position = pos + normal * 0.05
			var dt := parent.create_tween()
			dt.set_parallel(true)
			dt.tween_property(puff, "global_position", pos + normal * 0.28 + Vector3.UP * 0.15, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			dt.tween_property(puff, "scale", Vector3.ONE * 2.2, 0.26)
			dt.tween_property(puff, "transparency", 1.0, 0.26)
			dt.chain().tween_callback(puff.queue_free)
