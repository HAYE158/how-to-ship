extends Node3D

const Items := preload("res://scripts/prototype/shore_items.gd")
const HIT_LAYER := 1 << 3


class StrawTarget:
	var root: Node3D
	var torso: Node3D
	var badge: StandardMaterial3D
	var rest_rotation: Vector3
	var rest_color: Color
	var feedback: Tween
	var hit_label: Label3D


var _displays: Dictionary[StringName, Node3D] = {}
var _dummies: Array[StrawTarget] = []


func register_display(key: StringName, weapon: Node3D) -> void:
	_displays[key] = weapon


func register_target(dummy: Node3D) -> void:
	var target := StrawTarget.new()
	target.root = dummy
	target.torso = dummy.get_node("Torso")
	target.rest_rotation = target.torso.rotation
	target.hit_label = dummy.get_node("HitLabel")
	var mesh: MeshInstance3D = target.torso.get_node("Target")
	target.badge = mesh.material_override.duplicate() as StandardMaterial3D
	mesh.material_override = target.badge
	target.rest_color = target.badge.albedo_color
	var idx := _dummies.size()
	var area: Area3D = dummy.get_node("Hurtbox")
	area.set_meta(&"practice_target", idx)
	area.set_meta(&"headshot", false)
	var head_area := dummy.get_node_or_null("HeadHurtbox") as Area3D
	if head_area == null:
		head_area = Area3D.new()
		head_area.name = "HeadHurtbox"
		head_area.collision_layer = HIT_LAYER
		head_area.collision_mask = 0
		head_area.monitoring = false
		var head_node := target.torso.get_node_or_null("Head") as Node3D
		head_area.position = target.torso.position + (head_node.position if head_node != null else Vector3(0.0, 0.9, 0.0))
		var shape_node := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.23
		shape_node.shape = sphere
		head_area.add_child(shape_node)
		dummy.add_child(head_area)
	head_area.set_meta(&"practice_target", idx)
	head_area.set_meta(&"headshot", true)
	_dummies.append(target)


func show_hit(index: int, source: Vector3, heavy: bool, label_text := "", is_headshot := false) -> void:
	if index < 0 or index >= _dummies.size():
		return
	var target := _dummies[index]
	if target.feedback != null and target.feedback.is_running():
		target.feedback.kill()
	var away := target.root.to_local(source) * -1.0
	away.y = 0.0
	var outward := away.normalized() if away.length_squared() > 0.0001 else Vector3.BACK
	var recoil_direction := outward if not heavy else outward.rotated(Vector3.UP, deg_to_rad(24.0))
	var recoil := Vector3.UP.cross(recoil_direction) * (0.36 if heavy else 0.22)
	target.badge.albedo_color = Color("#ffe066") if is_headshot else Color("#ffd164")
	target.badge.emission_enabled = true
	target.badge.emission = Color("#ffae34") if is_headshot else Color("#da7c27")
	target.badge.emission_energy_multiplier = 1.35 if is_headshot else 0.9
	target.hit_label.text = label_text if not label_text.is_empty() else "命中"
	target.hit_label.modulate = Color("#ffe58a") if is_headshot else Color("#eef9ed")
	target.hit_label.position = Vector3.UP * 1.40 - outward * 0.24 + outward.cross(Vector3.UP) * 0.29
	target.hit_label.modulate.a = 1.0
	target.hit_label.show()
	target.feedback = create_tween().set_parallel(true)
	target.feedback.tween_property(target.torso, "rotation", target.rest_rotation + recoil, 0.07).set_trans(Tween.TRANS_QUAD)
	target.feedback.tween_property(target.hit_label, "position:y", 1.72, 0.48)
	target.feedback.tween_property(target.hit_label, "modulate:a", 0.0, 0.24).set_delay(0.24)
	var recover := target.feedback.tween_property(target.torso, "rotation", target.rest_rotation, 0.30)
	recover.set_delay(0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	target.feedback.tween_property(target.badge, "albedo_color", target.rest_color, 0.24).set_delay(0.09)
	target.feedback.tween_property(target.badge, "emission_energy_multiplier", 0.0, 0.26).set_delay(0.09)
	target.feedback.chain().tween_callback(target.hit_label.hide)


func show_bullet_impact(world_pos: Vector3, normal: Vector3, is_headshot: bool) -> void:
	var mark := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.036 if is_headshot else 0.026
	sphere.height = sphere.radius * 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#ffe066") if is_headshot else Color("#ff7043")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere.material = mat
	mark.mesh = sphere
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)
	mark.global_position = world_pos + normal.normalized() * 0.015
	var tween := create_tween()
	tween.tween_interval(2.4)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.6)
	tween.tween_callback(mark.queue_free)


func update_display(occupied: int) -> void:
	for key in _displays:
		var item := Items.KEYS.find(key)
		_displays[key].visible = (occupied & (1 << item)) == 0
