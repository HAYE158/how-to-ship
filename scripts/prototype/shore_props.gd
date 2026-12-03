extends Node3D

const CrabSpit := preload("res://assets/营地/crab_spit.gd")
const Cast := preload("res://scripts/prototype/fishing_line.gd")
const Fishing := preload("res://scripts/prototype/fishing_phases.gd")
const MeleePractice := preload("res://scripts/prototype/melee_practice.gd")
const WaterZones := preload("res://scripts/prototype/shore_water_zones.gd")
const WaterZone := preload("res://assets/水/water_zone.gd")
const CAST_STEP := 1.0 / 60.0
const CAST_MAX_TIME := 2.5
const FLOAT_CLEARANCE := Vector3(0, 0.082, 0)

var targets: Dictionary[StringName, Node3D] = {}
var wave_time := 0.0
var _rods: Array[Node3D] = []
var _spit := CrabSpit.new()
var practice := MeleePractice.new()
var _casts: Array[Cast] = []
var _water_material: ShaderMaterial
var _water_zones := WaterZones.new()
var _water: MeshInstance3D
var _water_bounds: AABB
var _water_level := 0.0
var _wave_height := 0.12
var _wave_speed := 0.85


func build(space: PhysicsDirectSpaceState3D, water: MeshInstance3D, layout: Node3D) -> void:
	_water = water
	_water_bounds = water.mesh.get_aabb()
	_water_material = water.material_override.duplicate() as ShaderMaterial
	water.material_override = _water_material
	_water_level = water.global_position.y
	_water_zones.build(layout.get_node_or_null("WaterZones"), _water_material)
	var height: Variant = _water_material.get_shader_parameter("wave_height")
	var speed: Variant = _water_material.get_shader_parameter("wave_speed")
	if height != null:
		_wave_height = float(height)
	if speed != null:
		_wave_speed = float(speed)

	var rack: Node3D = layout.get_node("RodRack")
	var camp: Node3D = layout.get_node("Camp")
	targets[&"rack"] = rack
	targets[&"camp"] = camp
	for rod: Node3D in rack.get_node("Rods").get_children():
		_rods.append(rod)

	_spit.name = "CrabSpit"
	camp.add_child(_spit)
	_spit.build(space)

	practice.name = "MeleePractice"
	add_child(practice)
	for station: Node3D in layout.get_node("WeaponDisplays").get_children():
		var key: StringName = station.get_meta(&"weapon_key")
		targets[key] = station
		practice.register_display(key, station.get_node("Weapon"))
	for dummy: Node3D in layout.get_node("PracticeTargets").get_children():
		practice.register_target(dummy)

	for index in range(4):
		var cast := Cast.new()
		add_child(cast)
		_casts.append(cast)


func _process(delta: float) -> void:
	if _water_material == null:
		return
	wave_time += delta
	_water_material.set_shader_parameter("preview_wave_time", wave_time)
	for cast in _casts:
		cast.update_effect(delta, self)


func plan_cast(position: Vector3, aim: Vector3, yaw: float) -> Dictionary:
	var forward := Vector3(aim.x, 0, aim.z).normalized()
	if forward.is_zero_approx():
		forward = -Basis(Vector3.UP, yaw).z
	var right := forward.cross(Vector3.UP)
	var origin := position + Vector3.UP * 1.38 + forward * 0.66 + right * 0.26
	var elevation := clampf(0.33 + asin(clampf(aim.y, -1.0, 1.0)) * 0.9, -1.05, 0.97)
	var velocity := (forward * cos(elevation) + Vector3.UP * sin(elevation)) * 10.8
	var space := get_world_3d().direct_space_state
	# 每段比较地形射线与水面交点，较早的接触决定是否能钓鱼。
	var query := PhysicsRayQueryParameters3D.create(origin, origin, 1)
	var current := origin
	var water_distance := current.y - sample_wave(current, wave_time).x - 0.025
	var elapsed := 0.0
	while elapsed < CAST_MAX_TIME:
		var next_time := minf(elapsed + CAST_STEP, CAST_MAX_TIME)
		var next := Fishing.position_at(origin, velocity, next_time)
		query.from = current - FLOAT_CLEARANCE
		query.to = next - FLOAT_CLEARANCE
		var ground := space.intersect_ray(query)
		var next_water_distance := next.y - sample_wave(next, wave_time + next_time).x - 0.025
		var ground_fraction := 2.0
		if not ground.is_empty():
			ground_fraction = query.from.distance_to(ground.position) / current.distance_to(next)
		if water_distance >= 0.0 and next_water_distance < 0.0:
			var water_fraction := water_distance / (water_distance - next_water_distance)
			var contact := current.lerp(next, water_fraction)
			if water_fraction < ground_fraction and _contains_water(contact):
				return _cast_result(origin, velocity, lerpf(elapsed, next_time, water_fraction),
						contact, Vector3.UP, Fishing.HIT_WATER)
		if not ground.is_empty():
			return _cast_result(origin, velocity, lerpf(elapsed, next_time, ground_fraction),
					ground.position + FLOAT_CLEARANCE, ground.normal, Fishing.HIT_LAND)
		elapsed = next_time
		current = next
		water_distance = next_water_distance
	return _cast_result(origin, velocity, elapsed, current, Vector3.UP, Fishing.HIT_NONE)


func _cast_result(origin: Vector3, velocity: Vector3, seconds: float,
		landing: Vector3, normal: Vector3, impact: int) -> Dictionary:
	return {"origin": origin, "velocity": velocity, "seconds": seconds,
			"landing": landing, "normal": normal, "impact": impact}


func _contains_water(world_point: Vector3) -> bool:
	var p := _water.to_local(world_point)
	return p.x >= _water_bounds.position.x and p.x <= _water_bounds.end.x \
			and p.z >= _water_bounds.position.z and p.z <= _water_bounds.end.z


func sample_wave(site: Vector3, time: float) -> Vector3:
	# 与 coastal_water.gdshader 使用相同的世界坐标、波形和时钟。
	var a := Vector2(1.14, 0.81)
	var b := Vector2(-1.64, 1.32)
	var xz := Vector2(site.x, site.z)
	var phase_a := a.dot(xz) - time * _wave_speed
	var phase_b := b.dot(xz) - time * _wave_speed * 1.46
	var height := _water_level + _wave_height * (0.66 * sin(phase_a) + 0.34 * sin(phase_b))
	var slope := _wave_height * (0.66 * a * cos(phase_a) + 0.34 * b * cos(phase_b))
	return Vector3(height, slope.x, slope.y)


func is_underwater(point: Vector3) -> bool:
	return water_depth_at(point) > 0.0


func water_depth_at(point: Vector3) -> float:
	if not _contains_water(point):
		return -INF
	return sample_wave(point, wave_time).x - point.y


func is_deep_zone_at(point: Vector3) -> bool:
	return _water_zones.depth_at(point) == WaterZone.Depth.DEEP


func update_rack(rod_mask: int) -> void:
	for index in range(_rods.size()):
		_rods[index].visible = (rod_mask & (1 << index)) != 0


func update_weapons(occupied: int) -> void:
	practice.update_display(occupied)


func interaction_point(key: StringName) -> Vector3:
	var marker: Marker3D = targets[key].get_node("AimPoint")
	return marker.global_position


func update_roast(elapsed_ms: int) -> void:
	_spit.update_roast(elapsed_ms)


func show_interaction_signs(shown: bool) -> void:
	for station: Node3D in targets.values():
		station.get_node("Sign").visible = shown


func update_cast(index: int, actor: Player, state: Dictionary) -> void:
	_casts[index].set_phase(actor, state)


func clear_unused_casts(mask: int) -> void:
	for index in range(_casts.size()):
		if (mask & (1 << index)) == 0:
			_casts[index].set_phase(null, {})
