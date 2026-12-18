extends RefCounted
## Shared, short-lived visual feedback for the shore scene and the campaign.
## Backward-compatible 4-arg play() plus optional 5th `options` dict for
## tide-charge visuals, brass shell ejection, and surface impact FX.

static func play(
	parent: Node3D,
	muzzle: Vector3,
	hit_pos: Vector3,
	is_headshot: bool,
	options: Dictionary = {}
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var tide_charged: bool = bool(options.get("tide_charged", false))
	var impact_kind: String = str(options.get("impact_kind", ""))
	var impact_normal: Vector3 = options.get("impact_normal", Vector3.UP)
	if impact_normal.length_squared() < 0.001:
		impact_normal = Vector3.UP
	var dir := (hit_pos - muzzle).normalized() if muzzle.distance_squared_to(hit_pos) > 0.0001 else Vector3.FORWARD
	var dist := muzzle.distance_to(hit_pos)

	_spawn_muzzle_flash(parent, muzzle, dir, tide_charged)
	_spawn_muzzle_smoke(parent, muzzle, dir)
	if options.has("eject_pos") and options.has("eject_right"):
		_spawn_shell_casing(parent, options.eject_pos as Vector3, options.eject_right as Vector3, dir)
	if dist >= 0.25:
		_spawn_tracer(parent, muzzle, hit_pos, dir, dist, is_headshot, tide_charged)
	if impact_kind != "" and impact_kind != "none":
		_spawn_impact(parent, hit_pos, impact_normal.normalized(), impact_kind, tide_charged)


static func _spawn_muzzle_flash(parent: Node3D, muzzle: Vector3, dir: Vector3, tide_charged: bool) -> void:
	var core_col := Color("#9cfaff") if tide_charged else Color("#fff4c4")
	var flame_col := Color("#4ce8ff") if tide_charged else Color("#ffbe55")

	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = muzzle
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	root.global_basis = Basis.looking_at(dir, up_ref)
	root.rotate_object_local(Vector3.FORWARD, randf_range(0.0, TAU))

	# Bright central core
	var core := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.052 if tide_charged else 0.042
	sphere.height = sphere.radius * 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = core_col
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere.material = core_mat
	core.mesh = sphere
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)

	# Crossed star-fin flame petals extending forward
	var fin_mat := StandardMaterial3D.new()
	fin_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fin_mat.albedo_color = flame_col
	fin_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fin_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 3:
		var fin := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.002
		cone.bottom_radius = 0.046 if tide_charged else 0.036
		cone.height = 0.24 if tide_charged else 0.17
		cone.radial_segments = 5
		cone.material = fin_mat
		fin.mesh = cone
		fin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i == 0:
			fin.rotation.x = -PI * 0.5
			fin.position = Vector3(0.0, 0.0, -cone.height * 0.45)
		else:
			fin.rotation.z = PI * 0.5 * (1.0 if i == 1 else -1.0)
			fin.rotation.y = randf_range(-0.2, 0.2)
			fin.scale = Vector3(0.65, 0.55, 0.65)
		root.add_child(fin)

	# Brief dynamic muzzle light (illuminates nearby boat planks / water at night)
	var light := OmniLight3D.new()
	light.light_color = flame_col
	light.light_energy = 2.8 if tide_charged else 1.85
	light.omni_range = 5.6 if tide_charged else 4.2
	light.light_specular = 0.35
	root.add_child(light)

	var ft := parent.create_tween()
	ft.tween_property(core_mat, "albedo_color:a", 0.0, 0.055)
	ft.parallel().tween_property(fin_mat, "albedo_color:a", 0.0, 0.065)
	ft.parallel().tween_property(root, "scale", Vector3.ONE * 1.35, 0.06)
	ft.parallel().tween_property(light, "light_energy", 0.0, 0.065)
	ft.tween_callback(root.queue_free)


static func _spawn_muzzle_smoke(parent: Node3D, muzzle: Vector3, dir: Vector3) -> void:
	var smoke := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.038
	sm.height = 0.076
	sm.radial_segments = 6
	sm.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.86, 0.90, 0.92, 0.34)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = mat
	smoke.mesh = sm
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(smoke)
	smoke.global_position = muzzle + dir * 0.08
	var end_pos := smoke.global_position + dir * 0.16 + Vector3.UP * 0.24
	var st := parent.create_tween()
	st.tween_property(smoke, "global_position", end_pos, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	st.parallel().tween_property(smoke, "scale", Vector3.ONE * 2.4, 0.26)
	st.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.26)
	st.tween_callback(smoke.queue_free)


static func _spawn_shell_casing(parent: Node3D, pos: Vector3, right: Vector3, forward: Vector3) -> void:
	var shell := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.0055
	cyl.bottom_radius = 0.0055
	cyl.height = 0.022
	cyl.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#e8be62")
	mat.metallic = 0.65
	mat.roughness = 0.35
	cyl.material = mat
	shell.mesh = cyl
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	muzzle: Vector3,
	hit_pos: Vector3,
	dir: Vector3,
	dist: float,
	is_headshot: bool,
	tide_charged: bool
) -> void:
	var bolt_len := clampf(dist * 0.42, 0.35, 6.0 if tide_charged else 4.2)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	var rad := 0.011 if tide_charged else (0.009 if is_headshot else 0.0065)
	cyl.top_radius = rad * 0.45
	cyl.bottom_radius = rad
	cyl.height = bolt_len
	cyl.radial_segments = 6
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.albedo_color = Color("#6cfaff") if tide_charged else (Color("#ffe25c") if is_headshot else Color("#ffdc96"))
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cyl.material = beam_mat
	beam.mesh = cyl
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(beam)
	beam.global_basis = Basis(Quaternion(Vector3.UP, dir))
	var start_mid := muzzle + dir * minf(bolt_len * 0.5, dist * 0.5)
	var end_mid := hit_pos - dir * minf(bolt_len * 0.45, dist * 0.45)
	beam.global_position = start_mid
	var flight := clampf(dist / 220.0, 0.045, 0.095)
	var bt := parent.create_tween()
	bt.tween_property(beam, "global_position", end_mid, flight).set_trans(Tween.TRANS_LINEAR)
	bt.parallel().tween_property(beam_mat, "albedo_color:a", 0.0, flight + 0.03)
	bt.tween_callback(beam.queue_free)


static func _spawn_impact(parent: Node3D, pos: Vector3, normal: Vector3, kind: String, tide_charged: bool) -> void:
	match kind:
		"water":
			# Vertical splash column + expanding surface ring
			var col := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.05
			cone.bottom_radius = 0.18
			cone.height = 0.65 if tide_charged else 0.48
			cone.radial_segments = 8
			var cm := StandardMaterial3D.new()
			cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			cm.albedo_color = Color("#b8ffff") if tide_charged else Color("#dcf9ff")
			cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			cone.material = cm
			col.mesh = cone
			col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(col)
			col.global_position = pos + Vector3.UP * 0.12
			var ct := parent.create_tween()
			ct.tween_property(col, "scale", Vector3(1.4, 1.85, 1.4), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			ct.parallel().tween_property(col, "global_position", pos + Vector3.UP * 0.36, 0.14)
			ct.chain().tween_property(col, "scale", Vector3(1.8, 0.25, 1.8), 0.20)
			ct.parallel().tween_property(cm, "albedo_color:a", 0.0, 0.22)
			ct.tween_callback(col.queue_free)

			var ring := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.16
			torus.outer_radius = 0.22
			torus.rings = 14
			torus.ring_segments = 6
			var rm := StandardMaterial3D.new()
			rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rm.albedo_color = Color("#a8f4f8")
			rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			torus.material = rm
			ring.mesh = torus
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(ring)
			ring.global_position = pos + Vector3.UP * 0.04
			ring.scale = Vector3(0.6, 0.25, 0.6)
			var rt := parent.create_tween()
			rt.tween_property(ring, "scale", Vector3(4.2, 0.2, 4.2), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			rt.parallel().tween_property(rm, "albedo_color:a", 0.0, 0.42)
			rt.tween_callback(ring.queue_free)

		"spark", "crit":
			var tint := Color("#6ef8ff") if tide_charged else (Color("#ffe261") if kind == "crit" else Color("#ffbe5c"))
			var count := 6 if kind == "crit" else 4
			for i in count:
				var sp := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.018, 0.018, 0.14 if kind == "crit" else 0.10)
				var sm := StandardMaterial3D.new()
				sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				sm.albedo_color = tint
				sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				bm.material = sm
				sp.mesh = bm
				sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				parent.add_child(sp)
				sp.global_position = pos
				var burst := (normal + Vector3(randf_range(-0.9, 0.9), randf_range(-0.4, 0.9), randf_range(-0.9, 0.9))).normalized()
				var up_r := Vector3.UP if absf(burst.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
				sp.global_basis = Basis.looking_at(burst, up_r)
				var st := parent.create_tween()
				st.tween_property(sp, "global_position", pos + burst * randf_range(0.35, 0.72), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				st.parallel().tween_property(sm, "albedo_color:a", 0.0, 0.18)
				st.tween_callback(sp.queue_free)

		"foliage":
			for i in 5:
				var leaf := MeshInstance3D.new()
				var lm := BoxMesh.new()
				lm.size = Vector3(0.06, 0.015, 0.09)
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color("#5bb360") if i % 2 == 0 else Color("#d9c25b")
				mat.roughness = 0.85
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				lm.material = mat
				leaf.mesh = lm
				leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				parent.add_child(leaf)
				leaf.global_position = pos
				var v := Vector3(randf_range(-0.6, 0.6), randf_range(0.1, 0.55), randf_range(-0.6, 0.6))
				var lt := parent.create_tween()
				lt.tween_property(leaf, "global_position", pos + v + Vector3.DOWN * 0.45, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				lt.parallel().tween_property(leaf, "rotation", Vector3(randf_range(1.5, 4.0), randf_range(1.5, 4.0), randf_range(1.5, 4.0)), 0.34)
				lt.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.34)
				lt.tween_callback(leaf.queue_free)

		_:
			# Sand / terrain / wood dust puff
			var puff := MeshInstance3D.new()
			var pm := SphereMesh.new()
			pm.radius = 0.075
			pm.height = 0.15
			pm.radial_segments = 6
			pm.rings = 3
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#d9cca8")
			mat.roughness = 0.92
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pm.material = mat
			puff.mesh = pm
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(puff)
			puff.global_position = pos + normal * 0.05
			var dt := parent.create_tween()
			dt.tween_property(puff, "global_position", pos + normal * 0.28 + Vector3.UP * 0.15, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			dt.parallel().tween_property(puff, "scale", Vector3.ONE * 2.2, 0.26)
			dt.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.26)
			dt.tween_callback(puff.queue_free)
