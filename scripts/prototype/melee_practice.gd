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
	var area: Area3D = dummy.get_node("Hurtbox")
	area.set_meta(&"practice_target", _dummies.size())
	_dummies.append(target)


func show_hit(index: int, source: Vector3, heavy: bool) -> void:
	if index < 0 or index >= _dummies.size():
		return
	var target := _dummies[index]
	if target.feedback != null and target.feedback.is_running():
		target.feedback.kill()
	var away := target.root.to_local(source) * -1.0
	away.y = 0.0
	var outward := away.normalized()
	var recoil_direction := outward if not heavy else outward.rotated(Vector3.UP, deg_to_rad(24.0))
	var recoil := Vector3.UP.cross(recoil_direction) * (0.36 if heavy else 0.22)
	target.badge.albedo_color = Color("#ffd164")
	target.badge.emission_enabled = true
	target.badge.emission = Color("#da7c27")
	target.badge.emission_energy_multiplier = 0.9
	target.hit_label.position = Vector3.UP * 1.40 - outward * 0.24 + outward.cross(Vector3.UP) * 0.29
	target.hit_label.modulate.a = 1.0
	target.hit_label.show()
	target.feedback = create_tween().set_parallel(true)
	target.feedback.tween_property(target.torso, "rotation", target.rest_rotation + recoil, 0.07).set_trans(Tween.TRANS_QUAD)
	target.feedback.tween_property(target.hit_label, "position:y", 1.68, 0.42)
	target.feedback.tween_property(target.hit_label, "modulate:a", 0.0, 0.24).set_delay(0.18)
	var recover := target.feedback.tween_property(target.torso, "rotation", target.rest_rotation, 0.30)
	recover.set_delay(0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	target.feedback.tween_property(target.badge, "albedo_color", target.rest_color, 0.24).set_delay(0.09)
	target.feedback.tween_property(target.badge, "emission_energy_multiplier", 0.0, 0.26).set_delay(0.09)
	target.feedback.chain().tween_callback(target.hit_label.hide)


func update_display(occupied: int) -> void:
	for key in _displays:
		var item := Items.KEYS.find(key)
		_displays[key].visible = (occupied & (1 << item)) == 0
