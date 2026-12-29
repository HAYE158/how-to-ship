extends RigidBody3D

const HULL_LAYER := 1 << 7
const SEAT_LAYER := 1 << 6
const DECK_HEIGHT := 0.227
const BOARD_RANGE := 3.3
const SEAT_INTERACT_RANGE := 1.65
const CLIMB_HALF_WIDTH := 2.9
const CLIMB_BOW_Z := -3.9
const CLIMB_STERN_Z := 3.9
const CLIMB_MIN_Y := -2.2
const CLIMB_MAX_Y := 1.4
const DEFAULT_HULL_MAX := 100.0
const BITE_LIGHT_DAMAGE := 25.0
const BITE_HEAVY_DAMAGE := 30.0
const JET_HULL_DAMAGE := 10.0
const CRITICAL_HULL_RATIO := 0.25
const STATIONS := [
	Vector3(-0.37, -0.32, -1.44), Vector3(0.37, -0.32, -1.44),
	Vector3(-0.56, -0.32, 0.0), Vector3(0.56, -0.32, 0.0),
	Vector3(-0.43, -0.32, 1.34), Vector3(0.43, -0.32, 1.34),
]

@export var cruise_speed := 2.7
@export var shore_range := 26.0
@onready var seat: Marker3D = $Seat
@onready var boarding: Marker3D = $Boarding
@onready var seat_exits: Node3D = $SeatExits
@onready var left_oar: Node3D = $LeftOar
@onready var right_oar: Node3D = $RightOar
@onready var left_grip: Marker3D = $LeftOar/Grip
@onready var right_grip: Marker3D = $RightOar/Grip
@onready var seat_blocker: AnimatableBody3D = $SeatBlocker
@onready var _left_lock: Node3D = $LeftOarlock
@onready var _right_lock: Node3D = $RightOarlock
@onready var _left_stowed := left_oar.transform
@onready var _right_stowed := right_oar.transform

signal hull_changed(current: float, maximum: float, delta: float, source: String)
signal boat_sunk(source: String)
signal boat_restored()

var rower_id := 0
var drive := Vector2.ZERO
var max_hull := DEFAULT_HULL_MAX
var hull := DEFAULT_HULL_MAX
var sunk := false
var _sample_wave: Callable
var _launch: Transform3D
var _replica_pose: Transform3D
var _replica_velocity := Vector3.ZERO
var _phase := 0.0
var _left_stroke := 0.0
var _right_stroke := 0.0


func _ready() -> void:
	_launch = global_transform
	_replica_pose = _launch


func configure(wave_sampler: Callable) -> void:
	_sample_wave = wave_sampler


func reset() -> void:
	set_rower(0)
	global_transform = _launch
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_replica_pose = _launch
	_replica_velocity = Vector3.ZERO
	if is_inside_tree():
		var rid := get_rid()
		PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM, _launch)
		PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
		PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)


func set_saved_pose(world_pos: Vector3, yaw: float) -> void:
	set_rower(0)
	var xform := Transform3D(Basis(Vector3.UP, yaw), world_pos)
	global_transform = xform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_replica_pose = xform
	_replica_velocity = Vector3.ZERO
	if is_inside_tree():
		var rid := get_rid()
		PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM, xform)
		PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
		PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)


func set_rower(id: int) -> void:
	if rower_id == id:
		return
	rower_id = id
	drive = Vector2.ZERO
	seat_blocker.collision_layer = SEAT_LAYER if id != 0 else 0


func set_replica(enabled: bool) -> void:
	freeze = enabled
	_replica_pose = global_transform
	_replica_velocity = Vector3.ZERO


func snapshot() -> Array:
	return [global_transform, linear_velocity, rower_id, drive]


func apply_snapshot(state: Array, snap := false) -> void:
	set_rower(state[2])
	_replica_pose = state[0]
	_replica_velocity = state[1]
	drive = state[3]
	if snap:
		global_transform = _replica_pose


func is_stopped() -> bool:
	var motion := _replica_velocity if freeze else linear_velocity
	return Vector2(motion.x, motion.z).length_squared() < 0.49 and absf(drive.x) < 0.15


func rowing_motion() -> Vector3:
	return Vector3(_phase, _left_stroke, _right_stroke)


func hull_ratio() -> float:
	return clampf(hull / maxf(max_hull, 1.0), 0.0, 1.0)


func is_critical_hull() -> bool:
	return not sunk and hull_ratio() <= CRITICAL_HULL_RATIO


func damage_hull(amount: float, source := "") -> bool:
	if sunk or amount <= 0.0:
		return false
	var prev := hull
	hull = maxf(0.0, hull - amount)
	var applied := prev - hull
	if applied <= 0.0:
		return false
	hull_changed.emit(hull, max_hull, -applied, source)
	if hull <= 0.0001:
		hull = 0.0
		sunk = true
		set_rower(0)
		collision_layer = 0
		freeze = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		visible = false
		boat_sunk.emit(source)
		return true
	return false


# Incremental repairs must never re-enable a wreck, move the hull or unseat a rower.
func repair_hull(amount: float) -> float:
	if sunk or hull<=0. or hull>=max_hull or not is_finite(amount) or amount<=0.:
		return 0.
	var previous := hull
	hull = minf(max_hull,hull+amount)
	if hull>previous:
		hull_changed.emit(hull,max_hull,hull-previous,"repair")
	return hull-previous


func restore_hull(reset_pose := false, replica := false) -> void:
	var was_sunk := sunk
	var prev := hull
	sunk = false
	hull = max_hull
	collision_layer = HULL_LAYER
	visible = true
	freeze = replica
	if reset_pose:
		reset()
	else:
		set_rower(0)
	if was_sunk or not is_equal_approx(prev, hull):
		hull_changed.emit(hull, max_hull, hull - prev, "restore")
	if was_sunk:
		boat_restored.emit()


func set_hull_state(current: float, is_sunk: bool, replica := false) -> void:
	hull = 0.0 if is_sunk else clampf(current, 0.0, max_hull)
	sunk = is_sunk or hull <= 0.0001
	if sunk:
		hull = 0.0
		set_rower(0)
		collision_layer = 0
		freeze = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		visible = false
	else:
		collision_layer = HULL_LAYER
		visible = true
		freeze = replica


func is_over_deck(feet: Vector3) -> bool:
	if sunk or not visible:
		return false
	var point := to_local(feet)
	return (
		absf(point.x) <= 1.12 and point.z >= -2.40 and point.z <= 2.25
		and point.y >= DECK_HEIGHT - 0.13 and point.y <= DECK_HEIGHT + 0.60
	)


func is_near_deck_surface(feet: Vector3) -> bool:
	if sunk or not visible:
		return false
	var point := to_local(feet)
	return (
		absf(point.x) <= 1.18 and point.z >= -2.48 and point.z <= 2.32
		and point.y >= DECK_HEIGHT - 0.25 and point.y <= DECK_HEIGHT + 1.15
	)


func can_climb_from_water(feet: Vector3, in_water: bool) -> bool:
	if sunk or not visible or not in_water or is_over_deck(feet):
		return false
	var point := to_local(feet)
	return (
		absf(point.x) <= CLIMB_HALF_WIDTH and point.z >= CLIMB_BOW_Z and point.z <= CLIMB_STERN_Z
		and point.y >= CLIMB_MIN_Y and point.y <= CLIMB_MAX_Y
	)


func can_sit_rower(feet: Vector3) -> bool:
	return not sunk and visible and is_over_deck(feet) and feet.distance_to(seat.global_position) <= SEAT_INTERACT_RANGE


func board_entry_position(from_feet: Vector3) -> Vector3:
	var local_from := to_local(from_feet)
	var entry := boarding.position
	if local_from.z < -1.1:
		entry = Vector3(clampf(local_from.x * 0.35, -0.35, 0.35), boarding.position.y, -1.05)
	elif local_from.x < 0.0:
		entry.x = -absf(entry.x)
	return to_global(entry)


func seat_exit_position(clear_check := Callable()) -> Vector3:
	for exit: Marker3D in seat_exits.get_children():
		if not clear_check.is_valid() or bool(clear_check.call(exit.global_position)):
			return exit.global_position
	return Vector3.INF


func is_moored_near(anchor: Vector3, max_dist := BOARD_RANGE) -> bool:
	if sunk or not visible:
		return false
	return (
		boarding.global_position.distance_to(anchor) <= max_dist
		or global_position.distance_to(anchor) <= max_dist
	)


func clamp_deck_point(world_point: Vector3, y_offset := 0.08) -> Vector3:
	var local := to_local(world_point)
	local.x = clampf(local.x, -0.62, 0.62)
	local.z = clampf(local.z, -1.65, 0.72)
	local.y = DECK_HEIGHT + y_offset
	return to_global(local)


func _physics_process(delta: float) -> void:
	if sunk:
		return
	if freeze:
		global_transform = global_transform.interpolate_with(_replica_pose, 1.0 - exp(-14.0 * delta))
	_update_oars(delta)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if sunk or not _sample_wave.is_valid():
		return
	var center := state.transform.origin
	var strength := mass * absf(state.total_gravity.y) / (STATIONS.size() * 0.19)
	var point_damping := mass * 3.6 / STATIONS.size()
	for probe: Vector3 in STATIONS:
		var offset := state.transform.basis * probe
		var position := center + offset
		var surface: float = _sample_wave.call(position)
		var depth := surface - position.y
		if depth > 0.0:
			var vertical_speed := (state.linear_velocity + state.angular_velocity.cross(offset)).y
			var force := maxf(0.0, strength * minf(depth, 0.65) - point_damping * vertical_speed)
			state.apply_force(Vector3.UP * force, offset)

	var up := state.transform.basis.y
	var forward := -state.transform.basis.z.slide(Vector3.UP).normalized()
	var flat_velocity := state.linear_velocity.slide(Vector3.UP)
	var lateral := flat_velocity.slide(forward)
	var target := forward * drive.y * cruise_speed
	var from_launch := (center - _launch.origin).slide(Vector3.UP)
	var distance := from_launch.length()
	if distance > shore_range - 2.0:
		var outward := from_launch / distance
		target -= outward * maxf(target.dot(outward), 0.0) * smoothstep(shore_range - 2.0, shore_range, distance)
		target -= outward * maxf(distance - shore_range, 0.0)
	state.apply_central_force(mass * ((target - flat_velocity) * 2.45 - lateral * 3.0))
	var yaw_speed := -drive.x * (0.67 + 0.32 * absf(drive.y))
	var spin := state.angular_velocity
	state.apply_torque(up.cross(Vector3.UP) * mass * 12.5 - spin.slide(Vector3.UP) * mass * 2.5
			+ Vector3.UP * (yaw_speed - spin.y) * mass * 3.5)


func _update_oars(delta: float) -> void:
	if rower_id == 0:
		left_oar.transform = _left_stowed
		right_oar.transform = _right_stowed
		_left_stroke = 0.0
		_right_stroke = 0.0
		return
	var steering := drive.x * 0.65
	var stroke_direction := -1.0 if drive.y < 0.0 else 1.0
	var left_target := stroke_direction * clampf((drive.y + steering) * stroke_direction, 0.0, 1.0)
	var right_target := stroke_direction * clampf((drive.y - steering) * stroke_direction, 0.0, 1.0)
	_left_stroke = move_toward(_left_stroke, left_target, delta * 4.0)
	_right_stroke = move_toward(_right_stroke, right_target, delta * 4.0)
	_phase = fposmod(_phase + delta * 5.5 * maxf(absf(_left_stroke), absf(_right_stroke)), TAU)
	_pose_oar(left_oar, _left_lock.position, -1.0, _left_stroke)
	_pose_oar(right_oar, _right_lock.position, 1.0, _right_stroke)


func _pose_oar(oar: Node3D, pivot: Vector3, side: float, stroke: float) -> void:
	# 前后划都在同一阶段让桨叶入水，负行程反转拨水方向。
	# Keep the handles inside the seated arm span. The locks and drive stay fixed.
	var lift := 0.43 + 0.19 * cos(_phase) * absf(stroke)
	var sweep := -0.22 * sin(_phase) * stroke
	var shaft_up := Vector3(-side * 0.64, lift, sweep).normalized()
	var shaft_right := shaft_up.cross(Vector3.BACK).normalized()
	oar.transform = Transform3D(Basis(shaft_right, shaft_up, shaft_right.cross(shaft_up)), pivot)
