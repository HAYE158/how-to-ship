extends RefCounted
## Shared, short-lived visual feedback for the shore scene and the campaign.

static func play(parent: Node3D, muzzle: Vector3, hit_pos: Vector3, is_headshot: bool) -> void:
	# 短暂枪口火光
	var flash := MeshInstance3D.new()
	var flash_sphere := SphereMesh.new()
	flash_sphere.radius = 0.055
	flash_sphere.height = 0.11
	flash_sphere.radial_segments = 8
	flash_sphere.rings = 4
	var flash_mat := StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.albedo_color = Color("#ffe599")
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_sphere.material = flash_mat
	flash.mesh = flash_sphere
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(flash)
	flash.global_position = muzzle
	var ft := parent.create_tween()
	ft.tween_property(flash_mat, "albedo_color:a", 0.0, 0.06)
	ft.tween_callback(flash.queue_free)

	# 0.08s 淡出细曳光弹道线
	var dist := muzzle.distance_to(hit_pos)
	if dist < 0.25:
		return
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.006
	cyl.bottom_radius = 0.006
	cyl.height = dist
	cyl.radial_segments = 6
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.albedo_color = Color("#ffe066") if is_headshot else Color("#ffd58c")
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cyl.material = beam_mat
	beam.mesh = cyl
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(beam)
	var dir := (hit_pos - muzzle).normalized()
	beam.global_position = muzzle.lerp(hit_pos, 0.5)
	beam.global_basis = Basis(Quaternion(Vector3.UP, dir))
	var bt := parent.create_tween()
	bt.tween_property(beam_mat, "albedo_color:a", 0.0, 0.08)
	bt.tween_callback(beam.queue_free)
