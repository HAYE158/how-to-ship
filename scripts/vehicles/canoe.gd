extends RigidBody3D

const HULL_LAYER := 1 << 7
const SEAT_LAYER := 1 << 6
const DECK_HEIGHT := 0.227
const BOARD_RANGE := 3.3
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

var rower_id := 0
var drive := Vector2.ZERO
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


func is_over_deck(feet: Vector3) -> bool:
	var point := to_local(feet)
	return (
		absf(point.x) <= 1.12 and point.z >= -2.40 and point.z <= 2.25
		and point.y >= DECK_HEIGHT - 0.13 and point.y <= DECK_HEIGHT + 0.60
	)


func _physics_process(delta: float) -> void:
	if freeze:
		global_transform = global_transform.interpolate_with(_replica_pose, 1.0 - exp(-14.0 * delta))
	_update_oars(delta)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not _sample_wave.is_valid():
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
	var lift := maxf(0.05, 0.30 + 0.36 * cos(_phase) * absf(stroke))
	var sweep := -0.37 * sin(_phase) * stroke
	var shaft_up := Vector3(-side * 0.64, lift, sweep).normalized()
	var shaft_right := shaft_up.cross(Vector3.BACK).normalized()
	oar.transform = Transform3D(Basis(shaft_right, shaft_up, shaft_right.cross(shaft_up)), pivot)
