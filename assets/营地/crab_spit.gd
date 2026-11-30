extends Node3D

const CRAB := preload("res://assets/beach_crab/beach_crab.glb")
const WOOD := preload("res://assets/营地/campfire_surface.gdshader")
const Cooking := preload("res://scripts/prototype/crab_cooking.gd")
const Appearance := preload("res://assets/营地/roasting_crab.gd")

const SPIT_HEIGHT := 0.82
const FIRE_EDGE := -0.32

var _shaft := Node3D.new()
var _crab: Node3D
var _finish: Array[ShaderMaterial]


func build(space: PhysicsDirectSpaceState3D) -> void:
	var wood := ShaderMaterial.new()
	wood.shader = WOOD
	wood.set_shader_parameter("surface_type", 1)
	wood.set_shader_parameter("base_color", Color("#9a6b43"))

	for side: float in [-1.0, 1.0]:
		var fork := Vector3(0.92 * side, SPIT_HEIGHT - 0.10, FIRE_EDGE)
		var foot := Vector3(1.08 * side, 0.02, FIRE_EDGE + 0.09)
		var world_foot := to_global(foot)
		var ray := PhysicsRayQueryParameters3D.create(world_foot + Vector3.UP * 2.0,
				world_foot - Vector3.UP * 2.0, 1)
		var ground := space.intersect_ray(ray)
		if not ground.is_empty():
			foot = to_local(ground["position"]) - Vector3.UP * 0.02
		_stick(self, foot, fork, 0.045, 0.031, wood)
		_stick(self, fork, fork + Vector3(-0.06 * side, 0.22, -0.13),
				0.031, 0.018, wood)
		_stick(self, fork, fork + Vector3(0.06 * side, 0.22, 0.13),
				0.031, 0.018, wood)

	_shaft.name = "SpitAxis"
	add_child(_shaft)
	_shaft.position = Vector3(0.0, SPIT_HEIGHT, FIRE_EDGE)
	_stick(_shaft, Vector3(-1.22, 0, 0), Vector3(1.12, 0, 0), 0.032, 0.014, wood)
	_stick(_shaft, Vector3(-1.22, 0, 0), Vector3(-1.26, -0.095, 0.12), 0.030, 0.026, wood)

	_crab = CRAB.instantiate() as Node3D
	_crab.name = "RoastingCrab"
	_shaft.add_child(_crab)
	_crab.scale = Vector3.ONE * 0.30
	_crab.position.y = -0.075
	_crab.rotation.y = 0.37
	_finish = Appearance.apply_to(_crab)
	_crab.hide()


func update_roast(elapsed_ms: int) -> void:
	_crab.visible = elapsed_ms >= 0
	if elapsed_ms < 0:
		_shaft.rotation.x = 0
		return
	var seconds := elapsed_ms * 0.001
	var threaded := smoothstep(0.0, 0.50, seconds)
	_crab.position.x = lerpf(0.81, 0.0, threaded)
	_shaft.rotation.x = maxf(seconds - 0.40, 0.0) * 0.79 + 0.06 * sin(seconds * 1.8) * threaded
	var browning := smoothstep(0.0, float(Cooking.READY_MS), elapsed_ms)
	var charred := smoothstep(float(Cooking.GOOD_UNTIL_MS),
			float(Cooking.GOOD_UNTIL_MS + 12000), elapsed_ms)
	Appearance.set_doneness(_finish, browning, charred)


func _stick(parent: Node3D, start: Vector3, end: Vector3, base_radius: float,
		tip_radius: float, wood: Material) -> void:
	var stick := CylinderMesh.new()
	stick.height = start.distance_to(end)
	stick.bottom_radius = base_radius
	stick.top_radius = tip_radius
	stick.radial_segments = 7
	var piece := MeshInstance3D.new()
	piece.mesh = stick
	piece.material_override = wood
	piece.position = start.lerp(end, 0.5)
	piece.quaternion = Quaternion(Vector3.UP, start.direction_to(end))
	parent.add_child(piece)
