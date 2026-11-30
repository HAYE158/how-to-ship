extends Node3D

const Items := preload("res://scripts/prototype/shore_items.gd")
const HIT_LAYER := 1 << 3
const DISPLAY_SITES: Array[Vector3] = [
	Vector3(23.0, 0, -2.6), Vector3(23.0, 0, -1.3), Vector3(23.0, 0, 0),
	Vector3(23.0, 0, 1.3), Vector3(23.0, 0, 2.6),
]
const DISPLAY_HEIGHT := 1.06

class StrawTarget:
	var root: Node3D
	var torso: Node3D
	var badge: StandardMaterial3D
	var feedback: Tween
	var hit_label: Label3D

var _displays: Dictionary[StringName, Node3D] = {}
var _dummies: Array[StrawTarget] = []
var _timber := _material(Color("#6a4c36"))
var _plank := _material(Color("#a77850"))
var _paint := _material(Color("#254b43"))
var _canvas := _material(Color("#64796a"))
var _straw := _material(Color("#bba064"))


func add_display(station: Node3D, key: StringName) -> void:
	_box(station, "Counter", Vector3(0.68, 0.14, 1.07), Vector3(0, 0.78, 0), _plank, true)
	for side: float in [-1.0, 1.0]:
		_box(station, "Trestle", Vector3(0.46, 0.75, 0.11), Vector3(0, 0.38, side * 0.42), _timber)
	_box(station, "DisplayMat", Vector3(0.58, 0.03, 0.94), Vector3(0, 0.86, 0), _canvas)
	_box(station, "Nameplate", Vector3(0.04, 0.17, 0.68), Vector3(0.347, 0.716, 0), _paint)
	var model := Items.MELEE_SCENES[key].instantiate() as Node3D
	station.add_child(model)
	model.position = Vector3(0.04, 0.94, -0.19 if Items.is_long_weapon(key) else -0.04)
	model.rotation_degrees = Vector3(-20.0, 90.0, 61.0)
	_displays[key] = model


func build_ground_props(space: PhysicsDirectSpaceState3D) -> void:
	_add_sign(space, Vector3(29.0, 0, -0.75), "近战练习区 ↑", 1.27)
	_add_sign(space, Vector3(22.1, 0, -3.45), "近战练习区", 1.62)
	for z: float in [-1.55, 1.55]:
		var dummy := Node3D.new()
		dummy.name = "StrawDummy"
		_place_on_ground(dummy, space, Vector3(18.8, 0, z))
		var target := StrawTarget.new()
		target.root = dummy
		target.torso = Node3D.new()
		target.torso.name = "Torso"
		dummy.add_child(target.torso)
		target.torso.position.y = 0.66
		var torso := target.torso
		_box(dummy, "Foot", Vector3(0.63, 0.12, 0.63), Vector3(0, 0.05, 0), _plank)
		_box(dummy, "Post", Vector3(0.13, 1.10, 0.13), Vector3(0, 0.55, 0), _timber, true)
		_box(torso, "Crossbar", Vector3(0.12, 0.11, 0.84), Vector3(0, 0.47, 0), _timber)
		var body := CapsuleMesh.new()
		body.radius = 0.22
		body.height = 0.75
		_mesh(torso, "StrawBody", body, Vector3(0, 0.46, 0), _straw)
		var head := SphereMesh.new()
		head.radius = 0.18
		head.height = 0.31
		_mesh(torso, "StrawHead", head, Vector3(0, 0.90, 0), _straw)
		for height: float in [0.27, 0.61]:
			var band := CylinderMesh.new()
			band.top_radius = 0.226
			band.bottom_radius = 0.226
			band.height = 0.042
			_mesh(torso, "Binding", band, Vector3(0, height, 0), _paint)
		var badge := CylinderMesh.new()
		badge.top_radius = 0.112
		badge.bottom_radius = 0.112
		badge.height = 0.018
		target.badge = _paint.duplicate() as StandardMaterial3D
		_mesh(torso, "Target", badge, Vector3(0.219, 0.46, 0), target.badge).rotation_degrees.z = 90
		var area := Area3D.new()
		area.collision_layer = HIT_LAYER
		area.collision_mask = 0
		area.monitoring = false
		area.set_meta(&"practice_target", _dummies.size())
		dummy.add_child(area)
		area.position.y = 1.18
		var volume := CapsuleShape3D.new()
		volume.radius = 0.245
		volume.height = 1.02
		var collider := CollisionShape3D.new()
		collider.shape = volume
		area.add_child(collider)
		target.hit_label = Label3D.new()
		target.hit_label.text = "命中"
		target.hit_label.position.y = 1.91
		target.hit_label.modulate = Color("#ffe394")
		target.hit_label.font_size = 42
		target.hit_label.outline_size = 8
		target.hit_label.pixel_size = 0.0035
		target.hit_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		dummy.add_child(target.hit_label)
		target.hit_label.hide()
		_dummies.append(target)


func show_hit(index: int, source: Vector3, heavy: bool) -> void:
	if index < 0 or index >= _dummies.size():
		return
	var target := _dummies[index]
	if target.feedback != null and target.feedback.is_running():
		target.feedback.kill()
	var away := target.root.global_position - source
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
	target.feedback.tween_property(target.torso, "rotation", recoil, 0.07).set_trans(Tween.TRANS_QUAD)
	target.feedback.tween_property(target.hit_label, "position:y", 1.68, 0.42)
	target.feedback.tween_property(target.hit_label, "modulate:a", 0.0, 0.24).set_delay(0.18)
	var recover := target.feedback.tween_property(target.torso, "rotation", Vector3.ZERO, 0.30)
	recover.set_delay(0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	target.feedback.tween_property(target.badge, "albedo_color", _paint.albedo_color, 0.24).set_delay(0.09)
	target.feedback.tween_property(target.badge, "emission_energy_multiplier", 0.0, 0.26).set_delay(0.09)
	target.feedback.chain().tween_callback(target.hit_label.hide)


func update_display(occupied: int) -> void:
	for key in _displays:
		var item := Items.KEYS.find(key)
		_displays[key].visible = (occupied & (1 << item)) == 0


func _add_sign(space: PhysicsDirectSpaceState3D, site: Vector3, title: String, height: float) -> void:
	var stand := Node3D.new()
	stand.name = "PracticeSign"
	_place_on_ground(stand, space, site)
	for side: float in [-1.0, 1.0]:
		_box(stand, "Post", Vector3(0.10, height, 0.10), Vector3(0, height * 0.5, side * 0.51), _timber, true)
	_box(stand, "Board", Vector3(0.105, 0.32, 1.27), Vector3(0, height, 0), _paint)
	var label := Label3D.new()
	label.text = title
	label.font_size = 44
	label.pixel_size = 0.0036
	label.modulate = Color("#f4e6be")
	label.rotation_degrees.y = 90.0
	label.position = Vector3(0.057, height, 0)
	stand.add_child(label)


func _place_on_ground(node: Node3D, space: PhysicsDirectSpaceState3D, site: Vector3) -> void:
	add_child(node)
	var ray := PhysicsRayQueryParameters3D.create(site + Vector3.UP * 25, site - Vector3.UP * 25, 1)
	node.global_position = space.intersect_ray(ray).get("position", site)


func _box(parent: Node3D, label: String, size: Vector3, offset: Vector3, material: Material,
		collidable := false) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	var visual := _mesh(parent, label, shape, offset, material)
	if collidable:
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		collision.shape = box
		visual.add_child(body)
		body.add_child(collision)


func _mesh(parent: Node3D, label: String, shape: Mesh, offset: Vector3, material: Material) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = label
	visual.mesh = shape
	visual.material_override = material
	visual.position = offset
	parent.add_child(visual)
	return visual


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.86
	return material
