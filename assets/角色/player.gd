class_name Player
extends CharacterBody3D

## 徒步玩家控制器。一套相机骨架同时驱动两种视角：
## - 第一人称：世界角色只投影，由相机下的手臂和道具模型表现手持
## - 第三人称：弹簧臂拉长并自动避让地形，角色整体可见，身体朝移动方向转
## 移动方向始终相对相机水平朝向，所以两种视角手感一致。

signal view_changed(first_person: bool)

const Fishing := preload("res://scripts/prototype/fishing_phases.gd")
const Items := preload("res://scripts/prototype/shore_items.gd")
const WOOD_ROD := Items.ROD_SCENE
const FishingArms := preload("res://assets/角色/fishing_arms.gd")
const RowingPose := preload("res://assets/角色/rowing_pose.gd")
const FishingViewmodel := preload("res://assets/角色/fishing_viewmodel.gd")
const CrabAppearance := preload("res://assets/营地/roasting_crab.gd")
const HandKnife := preload("res://assets/道具/hand_knife.gd")
const MeleeAttack := preload("res://scripts/prototype/melee_attack.gd")
const Wildlife := preload("res://scripts/prototype/shore_wildlife.gd")
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const CARRY_PALM_BASIS := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
const CARRY_SIZE := 0.34
const SWIM_ENTRY_DEPTH := 0.08
const SWIM_FLOAT_DEPTH := 1.12
const SWIM_SPEED := 2.1
const WATER_JUMP_SPEED := 5.3
const WATER_JUMP_COOLDOWN := 0.3
const BRACE_LAYERS := Wildlife.BODY_LAYER | Canoe.HULL_LAYER
const BRACE_ENTITY_COOLDOWN := 0.5
const BRACE_GLOBAL_COOLDOWN := 0.25
const BRACE_JUMP_SPEED := 5.4
const BRACE_WATER_SPEED := 7.2
const BRACE_CONTACT_MARGIN := 0.065

@export_group("移动")
@export var walk_speed: float = 2.6
@export var sprint_speed: float = 5.2
@export var acceleration: float = 14.0
@export var jump_velocity: float = 4.6

@export_group("视角")
@export var first_person: bool = true
@export_range(0.0005, 0.01, 0.0001) var mouse_sensitivity: float = 0.0022
@export_range(-89.0, -1.0, 1.0) var pitch_min_degrees: float = -85.0
@export_range(1.0, 89.0, 1.0) var pitch_max_degrees: float = 85.0
@export var eye_height: float = 1.58
@export var third_person_distance: float = 3.2

@export_group("角色模型")
## 第三人称移动朝向的额外校正。
@export_range(-180.0, 180.0, 1.0) var avatar_yaw_offset: float = 0.0

@onready var avatar: DockhandAvatar = $Avatar
@onready var camera_rig: Node3D = $CameraRig
@onready var pitch_pivot: Node3D = $CameraRig/PitchPivot
@onready var spring_arm: SpringArm3D = $CameraRig/PitchPivot/SpringArm3D
@onready var camera: Camera3D = $CameraRig/PitchPivot/SpringArm3D/Camera3D
@onready var _body_shape: CollisionShape3D = $Collision

var _gravity: float = 9.8
var _playing_action: StringName = &""
var local_controlled := true
## A host scene can own the camera and movement step while retaining this rig and its poses.
var external_view: Camera3D
var controls_enabled := true
var pointer_captured := false
var water_depth_at: Callable
var swimming := false
var drowned := false
var _water_jump_remaining := 0.0
var _brace_probe: CapsuleShape3D
var _brace_clock := 0.0
var _brace_ready_at := 0.0
var _brace_entity_ready: Dictionary[RID, float] = {}
var _used_brace_entities: Array[RID] = []
var _remote_pose := Transform3D()
var _remote_platform: Node3D
var _remote_position := Vector3.ZERO
var _remote_speed := 0.0
var _remote_prev_y := 0.0
var _remote_vy := 0.0
var _remote_air_time := 0.0
var _has_remote_pose := false
var _airborne_time := 0.0
var _was_on_floor := true
var _pre_land_vy := 0.0
var _game_id_label: Label3D
var _view_item: Node3D
var _hand_item: Node3D
var _held_item := &""
var _requested_item := &""
var _melee_draw := 0.0
var _melee_grip := Vector3.ZERO
var _melee_basis := Basis.IDENTITY
var _melee_mount := Basis.IDENTITY
var _held_grip_frame := Transform3D.IDENTITY
var _carry_model_pose := Transform3D.IDENTITY
var _carry_lift := 0.0
var _carry_step := 0.0
var _eat_ratio := -1.0
var _folding_left_hand := 0.0
var claw_stream := false
var _claw_lift := 0.
var _claw_clock := 0.
var _attack_rate := 1.0
var _attack_elapsed := -1.0
var _attack_visual_elapsed := -1.0
var _attack_aim := Vector3.FORWARD
var _melee_hitstop := 0.0
var _melee_cam_kick := Vector3.ZERO
var _camera_shake := 0.0
var _shake_phase := 0.0
var _trail_node: MeshInstance3D
var _trail_mesh: ImmediateMesh
var _trail_samples: Array[Dictionary] = []
var _trail_color := Color(0.95, 0.98, 1.0, 0.42)
var _breath_phase := 0.0
var _bob_phase := 0.0
var _sway_input := Vector2.ZERO
var _sway_smooth := Vector2.ZERO
var _land_dip := 0.0
var _land_dip_vel := 0.0
var _view_motion_offset := Vector3.ZERO
var _view_motion_rot := Vector3.ZERO
var _body_shadow_modes: Dictionary[GeometryInstance3D, int] = {}
var _fishing_aim := Vector3.ZERO
# Offline scene inspection never attaches the skeleton modifiers.
@onready var _world_arms := FishingArms.new()
var _view_arms: FishingViewmodel
@onready var _rowing_pose := RowingPose.new()
var _rowing_seat: Marker3D
var _rowing_right: Marker3D
var _rowing_left: Marker3D
var _rowing_yaw := 0.0
var _base_fov := 75.0
var _firearm_ads_active := false
var _firearm_ads_zoom := 1.0
var _firearm_ads_blend := 0.0
var _firearm_hide_view := false
var _firearm_recoil_kick := 0.0
var _firearm_recoil_vel := 0.0
var _firearm_slide_kick := 0.0
var _firearm_draw_blend := 1.0
var _firearm_charge_glow := false
var _firearm_bolt_elapsed := -1.0
var _firearm_bolt_duration := 1.0
var _firearm_reload_ratio := 0.0
var _firearm_sway := 0.0


func _ready() -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	for part: GeometryInstance3D in avatar.find_children("*", "GeometryInstance3D", true, false):
		_body_shadow_modes[part] = part.cast_shadow
	_world_arms.active = false
	_world_arms.right_socket_corrected.connect(_adjust_held_model_mount)
	_rowing_pose.active = false
	avatar.skeleton.add_child(_rowing_pose)
	avatar.skeleton.add_child(_world_arms)
	camera.current = local_controlled
	_base_fov = camera.fov
	if not local_controlled:
		collision_layer = 0
		first_person = false
		return
	var capsule := _body_shape.shape as CapsuleShape3D
	_brace_probe = CapsuleShape3D.new()
	_brace_probe.height = capsule.height + 2.0 * BRACE_CONTACT_MARGIN
	_brace_probe.radius = capsule.radius + BRACE_CONTACT_MARGIN
	if external_view:
		camera.current = false
		camera = external_view
		camera.current = true
		_base_fov = camera.fov
		set_physics_process(false)
		set_process_unhandled_input(false)
	else:
		set_pointer_captured(true)
	apply_view_mode()


func _unhandled_input(event: InputEvent) -> void:
	if not local_controlled or not controls_enabled:
		return

	if event is InputEventMouseMotion:
		if pointer_captured:
			var motion := event as InputEventMouseMotion
			var dx := motion.relative.x * mouse_sensitivity
			var dy := motion.relative.y * mouse_sensitivity
			camera_rig.rotate_y(-dx)
			var pitch := pitch_pivot.rotation.x - dy
			pitch_pivot.rotation.x = clampf(
				pitch,
				deg_to_rad(pitch_min_degrees),
				deg_to_rad(pitch_max_degrees)
			)
			_sway_input.x = clampf(_sway_input.x + dx, -0.18, 0.18)
			_sway_input.y = clampf(_sway_input.y + dy, -0.14, 0.14)
		return

	if event.is_action_pressed(&"toggle_view"):
		first_person = not first_person
		apply_view_mode()
		return

	if event.is_action_pressed(&"ui_cancel"):
		set_pointer_captured(false)
		return

	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		if not pointer_captured:
			set_pointer_captured(true)


func _physics_process(delta: float) -> void:
	if _rowing_seat != null:
		global_position = _rowing_seat.global_position
		var forward := -_rowing_seat.global_basis.z
		var yaw := atan2(-forward.x, -forward.z)
		if local_controlled:
			camera_rig.rotation.y += angle_difference(_rowing_yaw, yaw)
		_rowing_yaw = yaw
		avatar.rotation.y = yaw
		velocity = Vector3.ZERO
		var boat := _rowing_seat.get_parent() as Canoe
		if boat != null:
			_rowing_pose.set_stroke(boat.rowing_motion())
		return
	if not local_controlled:
		if _has_remote_pose:
			var blend := 1.0 - exp(-16.0 * delta)
			_remote_position = _remote_position.lerp(_remote_pose.origin, blend)
			var next_pos := _remote_platform.to_global(_remote_position) if is_instance_valid(_remote_platform) else _remote_position
			var inst_vy := (next_pos.y - _remote_prev_y) / maxf(delta, 0.001)
			_remote_vy = lerpf(_remote_vy, inst_vy, 1.0 - exp(-12.0 * delta))
			_remote_prev_y = next_pos.y
			global_position = next_pos
			avatar.rotation.y = lerp_angle(avatar.rotation.y, _remote_pose.basis.get_euler().y, blend)
			swimming = not drowned and _remote_platform == null and water_depth_at.is_valid() \
					and float(water_depth_at.call(global_position)) > SWIM_ENTRY_DEPTH
			if not swimming and not drowned and _remote_platform == null and absf(_remote_vy) > 1.35:
				_remote_air_time += delta
			elif absf(_remote_vy) < 0.45 or swimming or drowned or _remote_platform != null:
				_remote_air_time = 0.0
			_update_locomotion_animation(_remote_speed, _remote_vy, _remote_air_time <= 0.10)
		return

	if drowned:
		velocity = Vector3.DOWN * 0.8
		move_and_slide()
		_update_locomotion_animation(0.0, velocity.y, false)
		return
	var accepts_input := controls_enabled and pointer_captured
	var jump_pressed := accepts_input and Input.is_action_just_pressed(&"jump")
	_update_vertical_movement(delta, jump_pressed)

	var input_dir := Vector2.ZERO
	if accepts_input:
		input_dir = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var yaw_basis := camera_rig.global_transform.basis
	var direction := yaw_basis.x * input_dir.x + yaw_basis.z * input_dir.y
	direction.y = 0.0
	if direction.length_squared() > 0.0001:
		direction = direction.normalized()

	var speed := sprint_speed if Input.is_action_pressed(&"sprint") else walk_speed
	if swimming:
		speed = SWIM_SPEED
	var blend := clampf(acceleration * delta, 0.0, 1.0)
	velocity.x = lerpf(velocity.x, direction.x * speed, blend)
	velocity.z = lerpf(velocity.z, direction.z * speed, blend)

	var vy_before_slide := velocity.y
	move_and_slide()

	var grounded := is_on_floor()
	if grounded and not _was_on_floor and not swimming and _pre_land_vy < -1.8:
		var impact := clampf(-_pre_land_vy * 0.015, 0.022, 0.088)
		_land_dip_vel = minf(_land_dip_vel - impact * 11.0, -impact * 9.0)
	if grounded or swimming:
		_airborne_time = 0.0
		_pre_land_vy = 0.0
	else:
		_airborne_time += delta
		_pre_land_vy = minf(_pre_land_vy, vy_before_slide)
	_was_on_floor = grounded

	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var anim_grounded := grounded or (not swimming and velocity.y <= 0.85 and _airborne_time < 0.12)
	_update_locomotion_animation(planar_speed, velocity.y, anim_grounded)
	_update_avatar_facing(direction, delta)


func _update_vertical_movement(delta: float, jump_pressed: bool) -> void:
	var depth: float = water_depth_at.call(global_position) if water_depth_at.is_valid() else -INF
	swimming = depth > SWIM_ENTRY_DEPTH
	_water_jump_remaining = move_toward(_water_jump_remaining, 0.0, delta)
	advance_braces(delta,is_on_floor() or (swimming and depth >= SWIM_FLOAT_DEPTH - 0.05 and velocity.y <= 0.0))
	if swimming:
		var buoyancy := _gravity * minf(depth / SWIM_FLOAT_DEPTH, 1.8)
		velocity.y += (buoyancy - _gravity - velocity.y * 1.8) * delta
	elif not is_on_floor():
		velocity.y -= _gravity * delta

	if not jump_pressed:
		return
	if not swimming and is_on_floor():
		velocity.y = jump_velocity
	elif _try_brace_jump(depth):
		return
	elif swimming and _water_jump_remaining <= 0.0001:
		velocity.y = WATER_JUMP_SPEED
		_water_jump_remaining = WATER_JUMP_COOLDOWN


# The island controller drives external players, so it also advances the same
# per-airtime and per-collider gates used in the networked shore scene.
func advance_braces(delta: float, supported: bool) -> void:
	_brace_clock += delta
	if supported:
		_used_brace_entities.clear()


func try_boat_brace(depth: float, boat: Canoe) -> bool:
	if boat.sunk or not boat.visible:
		return false
	return _try_brace_jump(depth,boat)


func _try_brace_jump(depth: float, boat: Canoe = null) -> bool:
	if _brace_probe == null or _brace_clock < _brace_ready_at - 0.0001:
		return false
	var excluded: Array[RID] = [get_rid()]
	# 同一次腾空中，每个实体只提供一次借力。落回水中或踩实地面后可再次借力。
	excluded.append_array(_used_brace_entities)
	for body in _brace_entity_ready.keys():
		if _brace_clock < _brace_entity_ready[body] - 0.0001:
			excluded.append(body)
		else:
			_brace_entity_ready.erase(body)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _brace_probe
	query.transform = _body_shape.global_transform
	query.collision_mask = Canoe.HULL_LAYER if boat else BRACE_LAYERS
	if boat:
		# 在没顶位置，手仍能向上够到水线边的船舷。沿用同一船体 RID 与腾空冷却。
		query.transform.origin.y += clampf(depth-1.02,0.,.94)
		query.margin = .25
	var space := get_world_3d().direct_space_state
	for attempt in range(8):
		query.exclude = excluded
		var contact := space.get_rest_info(query)
		if contact.is_empty():
			return false
		var body: RID = contact["rid"]
		if boat and body!=boat.get_rid():
			excluded.append(body)
			continue
		if contact["normal"].y < -0.82:
			# 顶到船底不能借力，也不能用它遮住旁边的其他实体。
			excluded.append(body)
			continue
		if boat:
			var from := global_position + Vector3.UP*clampf(depth+.15,.62,1.68)
			var to: Vector3 = contact["point"]
			var wall := PhysicsRayQueryParameters3D.create(from,to,1,[get_rid()])
			if not space.intersect_ray(wall).is_empty():
				return false
		_used_brace_entities.append(body)
		_brace_entity_ready[body] = _brace_clock + BRACE_ENTITY_COOLDOWN
		_brace_ready_at = _brace_clock + BRACE_GLOBAL_COOLDOWN
		var depth_fraction := clampf(depth / SWIM_FLOAT_DEPTH, 0.0, 1.0)
		velocity.y = lerpf(BRACE_JUMP_SPEED, BRACE_WATER_SPEED, depth_fraction)
		return true
	return false


func _process(delta: float) -> void:
	if _view_arms != null:
		_view_arms.set_palette(avatar.skin_color, avatar.outfit_color)
	if _held_item==&"tide_claw":
		_claw_lift = move_toward(_claw_lift,1. if claw_stream else 0.,delta*8.)
		_claw_clock += delta
	_update_view_feel(delta)
	_update_melee_trail(delta, false)
	if drowned:
		_apply_camera_feel(delta, Vector3.ZERO)
		return
	if _rowing_seat != null:
		_apply_camera_feel(delta, Vector3.ZERO)
		_world_arms.right_grip = _rowing_right.global_position
		_world_arms.left_grip = _rowing_left.global_position
		if local_controlled and first_person and _view_arms != null:
			var right := camera.to_local(_world_arms.right_grip)
			var left := camera.to_local(_world_arms.left_grip)
			_view_arms.visible = right.z < -0.06 and left.z < -0.06
			if _view_arms.visible:
				_view_arms.pose(right, left)
		return
	if not Items.MELEE_SCENES.has(_held_item):
		_apply_camera_feel(delta, Vector3.ZERO)
		if Items.is_firearm_key(_held_item):
			_pose_firearm(delta)
		elif _held_item != &"" and _held_item != &"rod":
			_pose_carried_item(delta)
		if local_controlled and not external_view and not Items.is_firearm_key(_held_item):
			camera.fov = lerpf(camera.fov, _base_fov, clampf(delta * 14.0, 0.0, 1.0))
		return
	if _attack_elapsed >= 0.0:
		var dur := MeleeAttack.duration(_held_item)/_attack_rate
		_attack_elapsed += delta
		# 视觉微顿帧（35-50ms）仅冻结武器/镜头表现相位，不改变攻击时长与网络/物理时钟。
		if _melee_hitstop > 0.0:
			_melee_hitstop = maxf(0.0, _melee_hitstop - delta)
		else:
			_attack_visual_elapsed = move_toward(_attack_visual_elapsed + delta, _attack_elapsed, delta * 0.85)
		var attack_progress := _attack_elapsed / dur
		var visual_progress := clampf(_attack_visual_elapsed / dur, 0.0, 1.0)
		if attack_progress < 1.0:
			_apply_camera_feel(delta, MeleeAttack.camera_kick(_held_item, visual_progress))
			_pose_melee_attack(visual_progress)
			var trail_window := Vector2(0.26, 0.72) if Items.is_long_weapon(_held_item) else Vector2(0.18, 0.56)
			if visual_progress >= trail_window.x and visual_progress <= trail_window.y and _melee_hitstop <= 0.0:
				_update_melee_trail(0.0, true)
			return
		_attack_elapsed = -1.0
		_attack_visual_elapsed = -1.0
		_melee_hitstop = 0.0
		_pose_melee()
	_apply_camera_feel(delta, Vector3.ZERO)
	var drawing := _held_item == _requested_item
	var target := 1.0 if drawing else 0.0
	var progress := move_toward(_melee_draw, target, delta / _melee_transition_seconds(drawing))
	if not drawing and progress <= 0.0:
		_replace_held_item(_requested_item)
		return
	_melee_draw = progress
	_pose_melee()
	_update_melee_grip()


## 切换第一人称/第三人称。外部也可以直接改 first_person 再调用这个。
func apply_view_mode() -> void:
	spring_arm.spring_length = 0.0 if first_person else third_person_distance
	camera_rig.position.y = eye_height - 0.265 if _rowing_seat != null else eye_height
	for part in _body_shadow_modes:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY \
				if first_person else _body_shadow_modes[part]
	_update_held_visibility()
	_clear_melee_trail()
	if not first_person and camera != null and not external_view:
		camera.rotation = Vector3.ZERO
		camera.position = Vector3.ZERO
	view_changed.emit(first_person)


func set_remote_pose(pos: Vector3, yaw: float, speed: float, platform: Node3D = null) -> void:
	if _remote_platform != platform:
		_remote_position = platform.to_local(global_position) if platform != null else global_position
		_remote_platform = platform
	_remote_pose = Transform3D(Basis(Vector3.UP, yaw), pos)
	_remote_speed = speed
	if not _has_remote_pose:
		_remote_position = pos
		var world_pos := platform.to_global(pos) if platform != null else pos
		global_position = world_pos
		_remote_prev_y = world_pos.y
		_remote_vy = 0.0
		_remote_air_time = 0.0
		avatar.rotation.y = yaw
		_has_remote_pose = true


func set_pointer_captured(captured: bool) -> void:
	pointer_captured = captured
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func show_game_id(game_id: String) -> void:
	if local_controlled:
		return
	if _game_id_label == null:
		_game_id_label = Label3D.new()
		_game_id_label.name = "GameID"
		_game_id_label.position.y = 0.42
		_game_id_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_game_id_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_game_id_label.font_size = 36
		_game_id_label.pixel_size = 0.004
		_game_id_label.outline_size = 8
		_game_id_label.modulate = Color("#eef9ed")
		avatar.skeleton.get_node("HeadwearAttachment").add_child(_game_id_label)
	if _game_id_label.text != game_id:
		_game_id_label.text = game_id


func set_rowing(seat: Marker3D, right: Marker3D = null, left: Marker3D = null) -> void:
	if _rowing_seat == seat:
		return
	_rowing_seat = seat
	_rowing_right = right
	_rowing_left = left
	_rowing_pose.active = seat != null
	if seat != null:
		_update_locomotion_animation(0.0)
		_attack_elapsed = -1.0
		_attack_visual_elapsed = -1.0
		_melee_hitstop = 0.0
		_clear_melee_trail()
		_world_arms.use_left_hand = true
		_world_arms.use_right_socket = false
		_world_arms.active = true
		var forward := -seat.global_basis.z
		_rowing_yaw = atan2(-forward.x, -forward.z)
		if local_controlled:
			camera_rig.rotation.y = _rowing_yaw
			_ensure_view_arms()
	else:
		_rowing_pose.reset_stroke()
		_replace_held_item(_requested_item)
	apply_view_mode()


func place_on_foot(point: Vector3) -> void:
	global_position = point
	velocity = Vector3.ZERO
	swimming = false
	_water_jump_remaining = 0.0
	_used_brace_entities.clear()
	if not local_controlled:
		_remote_position = point
		set_remote_pose(point, avatar.rotation.y, 0.0)


func set_drowned(value: bool) -> void:
	if drowned == value:
		return
	drowned = value
	if value:
		swimming = false
		if _attack_elapsed >= 0.0:
			_attack_elapsed = -1.0
			_attack_visual_elapsed = -1.0
			_melee_hitstop = 0.0
			_pose_melee()
		_clear_melee_trail()
		_fishing_aim = Vector3.ZERO
		_update_locomotion_animation(0.0, 0.0, false)
	else:
		_update_locomotion_animation(0.0, 0.0, true)


func is_holding(item: StringName) -> bool:
	return _held_item == item and _requested_item == item


func show_held_item(item: StringName, release_now := false) -> void:
	if release_now:
		_requested_item = item
		_attack_elapsed = -1.0
		_attack_visual_elapsed = -1.0
		_melee_hitstop = 0.0
		_clear_melee_trail()
		_replace_held_item(item)
		return
	if _requested_item == item:
		return
	_requested_item = item
	if _attack_elapsed >= 0.0:
		_attack_elapsed = -1.0
		_attack_visual_elapsed = -1.0
		_melee_hitstop = 0.0
		_clear_melee_trail()
		_pose_melee()
	if not Items.MELEE_SCENES.has(_held_item):
		_replace_held_item(item)


func _replace_held_item(item: StringName) -> void:
	_held_item = item
	_eat_ratio = -1.0
	_melee_draw = 0.0
	_melee_hitstop = 0.0
	_clear_melee_trail()
	_fishing_aim = Vector3.ZERO
	_world_arms.active = false
	_world_arms.use_right_socket = false
	_world_arms.palm_up = false
	for model in [_view_item, _hand_item]:
		if is_instance_valid(model):
			model.hide()
			model.queue_free()
	_view_item = null
	_hand_item = null
	if _view_arms != null:
		_view_arms.hide()
	if item == &"":
		_update_held_visibility()
		return
	var melee_scene: PackedScene = Items.MELEE_SCENES.get(item)
	if melee_scene != null:
		_equip_melee(melee_scene)
		_update_held_visibility()
		return
	var firearm_scene: PackedScene = Items.FIREARM_SCENES.get(item)
	if firearm_scene != null:
		_equip_firearm(firearm_scene)
		_update_held_visibility()
		return

	if item == &"rod":
		_hand_item = WOOD_ROD.instantiate() as Node3D
		avatar.add_child(_hand_item)
		_create_held_view(WOOD_ROD)
		_world_arms.use_left_hand = true
		_set_rod_pose(Fishing.IDLE, 0.0, Vector3.ZERO, 0.0)
	else:
		var item_id := Items.KEYS.find(item)
		_equip_carried_item(Items.scene_for(item_id))
		Items.tint_fish(_hand_item, item_id)
		Items.tint_fish(_view_item, item_id)
		Items.tint_cooked(_hand_item, item_id)
		Items.tint_cooked(_view_item, item_id)
	if item == &"good_crab" or item == &"ordinary_crab":
		var charred := 1.0 if item == &"ordinary_crab" else 0.0
		CrabAppearance.set_doneness(CrabAppearance.apply_to(_hand_item), 1.0, charred)
		if _view_item != null:
			CrabAppearance.set_doneness(CrabAppearance.apply_to(_view_item), 1.0, charred)
	_update_held_visibility()


func _create_held_view(scene: PackedScene) -> void:
	if not local_controlled:
		return
	_view_item = scene.instantiate() as Node3D
	camera.add_child(_view_item)
	if _view_item is GeometryInstance3D:
		_view_item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part: GeometryInstance3D in _view_item.find_children("*", "GeometryInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ensure_view_arms()


func _ensure_view_arms() -> void:
	if _view_arms == null:
		_view_arms = FishingViewmodel.new()
		camera.add_child(_view_arms)
		_view_arms.build(avatar.skin_color, avatar.outfit_color)


func _equip_right_hand(scene: PackedScene) -> Marker3D:
	var socket := avatar.skeleton.get_node("RightHandAttachment/Socket") as Marker3D
	_hand_item = scene.instantiate() as Node3D
	socket.add_child(_hand_item)
	_world_arms.use_right_socket = true
	_world_arms.right_socket_offset = socket.position
	_world_arms.use_left_hand = false
	_world_arms.active = true
	return socket


func _equip_carried_item(scene: PackedScene) -> void:
	var socket := _equip_right_hand(scene)
	_world_arms.palm_up = true
	var bounds := Items.model_bounds(_hand_item, socket)
	var fit := minf(1.0, CARRY_SIZE / maxf(bounds.get_longest_axis_size(), 0.001))
	var base := bounds.get_center()
	base.y = bounds.position.y
	_carry_model_pose = Transform3D(_hand_item.basis.scaled(Vector3.ONE * fit),
			(_hand_item.position - base) * fit + Vector3.UP * 0.024)
	_held_grip_frame = Transform3D(CARRY_PALM_BASIS.inverse(), Vector3.ZERO) * _carry_model_pose
	_hand_item.transform = _held_grip_frame
	_carry_lift = 0.0
	_carry_step = 0.0
	_create_held_view(scene)
	_pose_carried_item(0.0)


func set_eat_progress(ratio: float) -> void:
	_eat_ratio = -1.0 if ratio < 0.0 else clampf(ratio, 0.0, 1.0)


func _pose_carried_item(delta: float) -> void:
	_carry_lift = move_toward(_carry_lift, 1.0, delta * 4.5)
	var lift := smoothstep(0.0, 1.0, _carry_lift)
	var speed := Vector2(velocity.x, velocity.z).length() if local_controlled else _remote_speed
	var walk := clampf(speed / walk_speed, 0.0, 1.0)
	_carry_step = fposmod(_carry_step + delta * 9.0 * walk, TAU)
	var sway := Vector3(0.012 * sin(_carry_step), 0.018 * cos(_carry_step), 0.0) * walk
	var hold := Vector3(0.37, 0.74, -0.13).lerp(Vector3(0.37, 1.03, -0.48), lift)
	var eat_raise := 0.0
	var eat_bob := 0.0
	var eat_scale := 1.0
	if _eat_ratio >= 0.0:
		eat_raise = smoothstep(0.0, 0.36, _eat_ratio)
		var chew := smoothstep(0.28, 0.42, _eat_ratio) * (1.0 - smoothstep(0.92, 1.0, _eat_ratio))
		eat_bob = sin((_eat_ratio - 0.28) * TAU * 2.8) * 0.026 * chew
		eat_scale = 1.0 - 0.22 * smoothstep(0.55, 1.0, _eat_ratio)
	var world_target := (hold + sway).lerp(Vector3(0.06, 1.38 + eat_bob, -0.34), eat_raise)
	_world_arms.right_grip = avatar.to_global(world_target)
	_world_arms.right_socket_basis = avatar.global_basis * Basis.from_euler(Vector3(-0.46 * eat_raise, 0.0, 0.20 * eat_raise)) * CARRY_PALM_BASIS
	if _view_item != null:
		var rest_palm := Vector3(0.56, -0.89, -0.57).lerp(Vector3(0.38, -0.32, -0.78), lift) + sway + _view_motion_offset * (0.9 * (1.0 - eat_raise * 0.7))
		var mouth_palm := Vector3(0.02, -0.15 + eat_bob, -0.34)
		var palm := rest_palm.lerp(mouth_palm, eat_raise)
		var eat_rot := Basis.from_euler(Vector3(-0.52 * eat_raise, -0.22 * eat_raise, 0.24 * eat_raise))
		var view_rot := Basis.from_euler(_view_motion_rot * (0.85 * (1.0 - eat_raise * 0.7))) * eat_rot
		_view_item.transform = Transform3D(view_rot * _carry_model_pose.basis.scaled(Vector3.ONE * eat_scale), palm + view_rot * (_carry_model_pose.origin * eat_scale))
		_view_arms.pose_carry(palm)


func _equip_melee(scene: PackedScene) -> void:
	_equip_right_hand(scene)
	var long_weapon := Items.is_long_weapon(_held_item)
	var mount_angles := Vector3(-8, 6, -106) if long_weapon else Vector3(5, -2, -98)
	_melee_mount = Basis.from_euler(mount_angles * (PI / 180.0))
	if not long_weapon:
		_melee_mount *= Basis(Vector3.UP, PI)
	_create_held_view(scene)
	_pose_melee()
	_update_melee_grip()


func _melee_transition_seconds(drawing: bool) -> float:
	match _held_item:
		&"butterfly_knife": return 0.64 if drawing else 0.42
		&"folding_knife": return 0.72 if drawing else 0.50
		_: return 0.26 if drawing else 0.19


func _pose_melee() -> void:
	var butterfly := _held_item == &"butterfly_knife"
	var folding := _held_item == &"folding_knife"
	var long_weapon := Items.is_long_weapon(_held_item)
	var lift := smoothstep(0.0, 0.46 if butterfly or folding else 1.0, _melee_draw)
	var deploy := smoothstep(0.22 if butterfly else 0.36, 0.83 if folding else 0.91, _melee_draw)
	var wrist := Vector3(-24, 12, -29) * (1.0 - lift)
	var hand_swing := Vector3.ZERO
	if butterfly:
		var flick := sin(deploy * TAU)
		wrist += Vector3(17, -29, 43) * flick
		hand_swing = Vector3(0.075, 0.050, -0.075) * flick
	elif folding:
		var turn := sin(PI * smoothstep(0.19, 0.96, _melee_draw))
		wrist += Vector3(13, 22, -27) * turn
		hand_swing = Vector3(-0.09, 0.10, -0.06) * turn
	_folding_left_hand = 0.0
	if folding:
		_folding_left_hand = smoothstep(0.13, 0.36, _melee_draw) * (1.0 - smoothstep(0.83, 0.98, _melee_draw))

	_melee_grip = Vector3(0.39, 0.69, -0.055).lerp(Vector3(0.39, 1.04, -0.48), lift)
	_melee_grip += hand_swing * 0.7
	var ready_basis := MeleeAttack.ready_basis(long_weapon)
	if _held_item==&"tide_claw":
		var extend := smoothstep(0.,1.,_claw_lift)
		var squeeze := (.5+.31*sin(_claw_clock*22.))*extend
		_hand_item.pinch(squeeze)
		if _view_item:
			_view_item.pinch(squeeze)
		var upright := Vector3(.16,.88,-.42)
		ready_basis = MeleeAttack.weapon_basis(upright.lerp(Vector3(-.18,.14,-1.),extend))
		_melee_grip = _melee_grip.lerp(Vector3(.34,1.28,-.56),extend)
	var mount := _melee_mount
	if folding:
		# 左手松开后再将刃口转到内侧，展开时双手不会挡住刀片。
		var roll := PI * (1.0 - smoothstep(0.88, 1.0, _melee_draw))
		ready_basis = ready_basis.rotated(ready_basis.y, roll)
		mount = mount.rotated(mount.y, roll)
	_melee_basis = Basis.from_euler(wrist * (PI / 180.0 * 0.68)) * ready_basis
	_pose_melee_model(_hand_item, Transform3D(mount, Vector3.ZERO), deploy)
	_held_grip_frame = _hand_item.transform
	if _view_item == null:
		return
	var lowered := Vector3(0.62, -1.37 if long_weapon else -1.03, -0.55)
	var grip := lowered.lerp(_melee_ready_view_grip(long_weapon), lift) + hand_swing + _view_motion_offset
	if butterfly or folding:
		# 展开时把刀提到快捷栏上方，让转轴和刀柄在第一人称里看得清。
		var presentation := sin(PI * smoothstep(0.15, 1.0, _melee_draw))
		grip += Vector3(-0.16, 0.25, 0.025) * presentation
	var view_basis := Basis.from_euler(wrist * (PI / 180.0) + _view_motion_rot) * ready_basis
	_pose_melee_model(_view_item, Transform3D(view_basis, grip), deploy)
	_view_arms.pose_right(grip, view_basis.y)
	if _folding_left_hand > 0.0:
		var pinch := _view_item.transform * (_view_item as HandKnife).blade_grip_point()
		_view_arms.pose_left_grip(Vector3(-0.60, -0.94, -0.46).lerp(pinch, _folding_left_hand))


func _pose_melee_model(model: Node3D, grip: Transform3D, deploy: float) -> void:
	if model is HandKnife:
		model.pose_deployment(deploy)
	if _held_item == &"butterfly_knife":
		# 固定掌中的半边刀柄，刀身和另一半刀柄随关节翻转。
		var handle := model.get_node(^"LeftGrip") as Node3D
		var anchor := handle.transform * Vector3(0, -0.056, 0)
		grip.basis *= handle.basis.inverse()
		grip.origin -= grip.basis * anchor
	model.transform = grip


func claw_tip() -> Vector3:
	var model := _view_item if first_person else _hand_item
	if _held_item==&"tide_claw" and model:
		return model.to_global(Vector3(.0,.56,0.))
	return global_position+Vector3.UP*1.27


func _melee_ready_view_grip(long_weapon: bool) -> Vector3:
	if _held_item==&"tide_claw":
		return Vector3(.37,-.34,-.82).lerp(Vector3(.34,-.29,-.61),smoothstep(0.,1.,_claw_lift))
	return Vector3(0.46, -0.34, -0.83) if long_weapon else Vector3(0.40, -0.27, -0.65)


func _update_melee_grip() -> void:
	_world_arms.right_grip = avatar.to_global(_melee_grip)
	var mount := _held_grip_frame.basis if _held_item == &"folding_knife" else _melee_mount
	_world_arms.right_socket_basis = avatar.global_basis * _melee_basis * mount.inverse()
	_world_arms.use_left_hand = _folding_left_hand > 0.0
	if _world_arms.use_left_hand:
		var pinch := _held_grip_frame * (_hand_item as HandKnife).blade_grip_point()
		var target := _world_arms.right_grip + _world_arms.right_socket_basis * pinch
		_world_arms.left_grip = avatar.to_global(Vector3(-0.39, 0.73, -0.04)).lerp(target, _folding_left_hand)


func _adjust_held_model_mount(correction: Basis) -> void:
	# 补偿骨骼的屈腕，物品和武器保持各自的握持朝向。
	_hand_item.transform = Transform3D(correction, Vector3.ZERO) * _held_grip_frame


func can_melee_attack() -> bool:
	return Items.MELEE_SCENES.has(_held_item) and _held_item == _requested_item \
			and _melee_draw >= 1.0 and _attack_elapsed < 0.0


func play_melee_attack(item: StringName, aim: Vector3, rate := 1.0) -> void:
	if _requested_item != item:
		return
	if _held_item != item:
		_replace_held_item(item)
	_melee_draw = 1.0
	_pose_melee()
	_attack_rate = maxf(rate,.01)
	_attack_aim = aim
	_attack_elapsed = 0.0
	_attack_visual_elapsed = 0.0
	_melee_hitstop = 0.0
	_trail_color = Color(1.0, 0.93, 0.78, 0.36) if Items.is_long_weapon(item) else Color(0.94, 0.98, 1.0, 0.44)
	_clear_melee_trail()
	_pose_melee_attack(0.0)


## 近战命中时触发 35-50ms 纯视觉微顿帧与轻度镜头微震（不阻塞物理或网络同步）。
func trigger_melee_hitstop(heavy: bool = false) -> void:
	if not local_controlled or drowned or _rowing_seat != null:
		return
	_melee_hitstop = maxf(_melee_hitstop, 0.046 if heavy else 0.038)
	_camera_shake = maxf(_camera_shake, 1.0 if heavy else 0.62)


func _pose_melee_attack(progress: float) -> void:
	var attack_pose := MeleeAttack.world_pose(_held_item, global_position, _attack_aim, progress)
	var blend := smoothstep(0.0, 0.24, progress) * (1.0 - smoothstep(0.68, 1.0, progress))
	var hold_basis := (avatar.global_basis * _melee_basis).slerp(attack_pose.basis, blend)
	_world_arms.right_grip = avatar.to_global(_melee_grip).lerp(attack_pose.origin, blend)
	_world_arms.right_socket_basis = hold_basis * _melee_mount.inverse()
	_world_arms.use_left_hand = false
	# 蝴蝶刀平时握住一侧刀柄，攻击时再把模型原点对齐到命中轨迹。
	_held_grip_frame = Transform3D(_melee_mount, Vector3.ZERO)
	if _view_item == null:
		return
	var long_weapon := Items.is_long_weapon(_held_item)
	var ready := Transform3D(MeleeAttack.ready_basis(long_weapon), _melee_ready_view_grip(long_weapon))
	if _held_item==&"tide_claw":
		ready.basis = MeleeAttack.weapon_basis(Vector3(.16,.88,-.42))
	var pose := camera.global_transform.affine_inverse() * attack_pose
	if _held_item==&"tide_claw":
		pose = MeleeAttack.world_pose(_held_item,Vector3.DOWN*1.62,Vector3.FORWARD,progress)
	elif long_weapon:
		var peak := MeleeAttack.SWING_WINDUP_END
		var contact_window := MeleeAttack.hit_window(_held_item)
		var shoulder := smoothstep(0.08, peak, progress) * (1.0 - smoothstep(peak, contact_window.x, progress))
		pose.origin += Vector3(-0.12, -0.04, -0.29) * shoulder
	pose = ready.interpolate_with(pose, blend)
	_view_item.transform = pose
	_view_arms.pose_right(pose.origin, pose.basis.y)


func _update_held_visibility() -> void:
	var hide_for_scope := _firearm_hide_view and Items.is_firearm_key(_held_item)
	if _view_item != null:
		_view_item.visible = first_person and _rowing_seat == null and not hide_for_scope
	if _view_arms != null:
		_view_arms.visible = first_person and not hide_for_scope and (_held_item != &"" or _rowing_seat != null)
	if _hand_item != null:
		_hand_item.visible = _rowing_seat == null
		var geometry := _hand_item.find_children("*", "GeometryInstance3D", true, false)
		if _hand_item is GeometryInstance3D:
			geometry.append(_hand_item)
		for part: GeometryInstance3D in geometry:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY \
					if local_controlled and first_person else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _equip_firearm(scene: PackedScene) -> void:
	_firearm_ads_active = false
	_firearm_ads_zoom = 1.0
	_firearm_ads_blend = 0.0
	_firearm_hide_view = false
	_firearm_recoil_kick = 0.0
	_firearm_recoil_vel = 0.0
	_firearm_slide_kick = 0.0
	_firearm_draw_blend = 0.0
	_firearm_bolt_elapsed = -1.0
	_firearm_reload_ratio = 0.0
	_equip_right_hand(scene)
	_world_arms.use_left_hand = Items.is_long_firearm(_held_item)
	_held_grip_frame = Transform3D.IDENTITY
	_hand_item.transform = Transform3D.IDENTITY
	_create_held_view(scene)
	_apply_firearm_charge_visuals()
	_pose_firearm(0.0)


func set_firearm_charge_glow(active: bool) -> void:
	if _firearm_charge_glow == active:
		return
	_firearm_charge_glow = active
	_apply_firearm_charge_visuals()


func _apply_firearm_charge_visuals() -> void:
	for model: Node3D in [_view_item, _hand_item]:
		if model == null or not is_instance_valid(model):
			continue
		var orb := model.get_node_or_null("TideChargeOrb") as MeshInstance3D
		if _firearm_charge_glow:
			if orb == null:
				orb = MeshInstance3D.new()
				orb.name = "TideChargeOrb"
				var sm := SphereMesh.new()
				sm.radius = 0.016
				sm.height = 0.032
				sm.radial_segments = 8
				sm.rings = 4
				var mat := StandardMaterial3D.new()
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.albedo_color = Color("#6cfaff")
				sm.material = mat
				orb.mesh = sm
				orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var anchor := model.get_node_or_null("AttachMuzzle") as Node3D
				orb.position = (anchor.position + Vector3(0.0, 0.018, 0.03)) if anchor != null else Vector3(0.0, 0.11, -0.14)
				model.add_child(orb)
			orb.visible = true
		elif orb != null:
			orb.visible = false


func set_firearm_ads(active: bool, zoom_mult: float, hide_view_model: bool) -> void:
	_firearm_ads_active = active and Items.is_firearm_key(_held_item) and _rowing_seat == null
	_firearm_ads_zoom = maxf(zoom_mult, 1.0) if _firearm_ads_active else 1.0
	var next_hide := _firearm_ads_active and hide_view_model and first_person
	if next_hide != _firearm_hide_view:
		_firearm_hide_view = next_hide
		_update_held_visibility()


func set_firearm_reload_progress(ratio: float) -> void:
	_firearm_reload_ratio = clampf(ratio, 0.0, 1.0)


func play_firearm_recoil(pitch_deg: float, yaw_deg: float, bolt_duration := 0.0) -> void:
	_firearm_recoil_kick = clampf(_firearm_recoil_kick + 0.55 + pitch_deg * 0.16, 0.0, 1.45)
	_firearm_recoil_vel = clampf(_firearm_recoil_vel + 3.2 + pitch_deg * 0.75, -2.0, 7.5)
	_firearm_slide_kick = 1.0
	if bolt_duration > 0.0:
		_firearm_bolt_elapsed = 0.0
		_firearm_bolt_duration = bolt_duration
	if local_controlled and not drowned and _rowing_seat == null:
		var pitch := pitch_pivot.rotation.x + deg_to_rad(pitch_deg * 0.52)
		pitch_pivot.rotation.x = clampf(pitch, deg_to_rad(pitch_min_degrees), deg_to_rad(pitch_max_degrees))
		camera_rig.rotate_y(-deg_to_rad(yaw_deg * 0.45))


func firearm_muzzle_world_position() -> Vector3:
	var shown := _view_item if (first_person and _view_item != null and _view_item.visible) else _hand_item
	if shown != null:
		var socket := shown.get_node_or_null("MuzzleSocket") as Node3D
		if socket != null:
			return socket.global_position
	return camera.global_position - camera.global_basis.z * 0.55


func firearm_eject_world_pose() -> Dictionary:
	var shown := _view_item if (first_person and _view_item != null and _view_item.visible) else _hand_item
	if shown != null:
		var origin := shown.to_global(Vector3(0.025, 0.105, -0.02))
		return {"pos": origin, "right": shown.global_basis.x}
	return {"pos": camera.global_position + camera.global_basis.x * 0.24 - camera.global_basis.z * 0.35, "right": camera.global_basis.x}


func _pose_firearm(delta: float) -> void:
	var long_gun := Items.is_long_firearm(_held_item)
	var speed := Vector2(velocity.x, velocity.z).length() if local_controlled else _remote_speed
	var walk := clampf(speed / walk_speed, 0.0, 1.0)
	_firearm_sway = fposmod(_firearm_sway + delta * 9.5 * walk, TAU)
	# Spring-damper recoil for snappy upward snap and elastic return
	if delta > 0.0:
		var dt_s := minf(delta, 0.05)
		var spring_acc := -135.0 * _firearm_recoil_kick - 18.5 * _firearm_recoil_vel
		_firearm_recoil_vel += spring_acc * dt_s
		_firearm_recoil_kick = clampf(_firearm_recoil_kick + _firearm_recoil_vel * dt_s, -0.14, 1.45)
		if absf(_firearm_recoil_kick) < 0.002 and absf(_firearm_recoil_vel) < 0.02:
			_firearm_recoil_kick = 0.0
			_firearm_recoil_vel = 0.0
	_firearm_slide_kick = move_toward(_firearm_slide_kick, 0.0, delta * 13.5)
	_firearm_draw_blend = move_toward(_firearm_draw_blend, 1.0, delta * 6.2)
	_firearm_ads_blend = move_toward(_firearm_ads_blend, 1.0 if _firearm_ads_active else 0.0, delta * 12.0)

	var bolt_phase := 0.0
	if _firearm_bolt_elapsed >= 0.0:
		_firearm_bolt_elapsed += delta
		if _firearm_bolt_elapsed >= _firearm_bolt_duration:
			_firearm_bolt_elapsed = -1.0
		else:
			bolt_phase = _firearm_bolt_elapsed / maxf(_firearm_bolt_duration, 0.01)

	if local_controlled and not external_view:
		var target_fov := _base_fov / _firearm_ads_zoom if _firearm_ads_active else _base_fov
		camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 16.0, 0.0, 1.0))

	var reload_dip := sin(_firearm_reload_ratio * PI)
	var sway_scale := lerpf(1.0, 0.25, _firearm_ads_blend)
	var sway := Vector3(0.008 * sin(_firearm_sway), 0.011 * cos(_firearm_sway * 2.0), 0.0) * walk * sway_scale

	# 第三人称队友可见持姿：手枪单手平举，步枪/狙击双臂托握
	var world_hold := Vector3(0.24, 1.12, -0.34) if long_gun else Vector3(0.30, 1.14, -0.42)
	world_hold += Vector3(0.0, -0.09 * reload_dip, 0.04 * _firearm_recoil_kick)
	_world_arms.active = true
	_world_arms.use_right_socket = true
	_world_arms.use_left_hand = long_gun
	_world_arms.right_grip = avatar.to_global(world_hold)
	var world_rot := Basis.from_euler(Vector3(0.14 * _firearm_recoil_kick - 0.35 * reload_dip, 0.0, 0.28 * reload_dip))
	_world_arms.right_socket_basis = avatar.global_basis * world_rot
	if long_gun and _hand_item != null:
		var offhand := _hand_item.get_node_or_null("OffhandSocket") as Node3D
		if offhand != null:
			_world_arms.left_grip = offhand.global_position
	_animate_firearm_parts(_hand_item, bolt_phase)

	if _view_item == null:
		return
	var hip_pos := Vector3(0.23, -0.22, -0.48) if long_gun else Vector3(0.24, -0.21, -0.44)
	var ads_pos := Vector3(0.0, -0.145, -0.42) if long_gun else Vector3(0.0, -0.135, -0.38)
	var draw_drop := (1.0 - smoothstep(0.0, 1.0, _firearm_draw_blend))
	var feel_weight := 1.0 - _firearm_ads_blend
	var pos := hip_pos.lerp(ads_pos, _firearm_ads_blend) + sway + _view_motion_offset * (0.55 * feel_weight)
	pos += Vector3(0.0, -0.11 * reload_dip - 0.14 * draw_drop + 0.018 * _firearm_recoil_kick, 0.062 * _firearm_recoil_kick + 0.05 * draw_drop)
	var rot := Vector3(
		0.14 * _firearm_recoil_kick - 0.38 * reload_dip - 0.42 * draw_drop,
		0.0,
		0.42 * reload_dip + 0.18 * draw_drop
	) + _view_motion_rot * (0.55 * feel_weight)
	_view_item.transform = Transform3D(Basis.from_euler(rot), pos)
	_animate_firearm_parts(_view_item, bolt_phase)

	var grip_node := _view_item.get_node_or_null("GripSocket") as Node3D
	var right_pt := _view_item.transform * (grip_node.position if grip_node != null else Vector3.ZERO)
	if long_gun:
		var off_node := _view_item.get_node_or_null("OffhandSocket") as Node3D
		var left_pt := _view_item.transform * (off_node.position if off_node != null else Vector3(0.0, 0.04, -0.30))
		_view_arms.pose(right_pt, left_pt)
	else:
		_view_arms.pose_right(right_pt, _view_item.basis.y)


func _animate_firearm_parts(model: Node3D, bolt_phase: float) -> void:
	if model == null:
		return
	var slide := model.get_node_or_null("Slide") as Node3D
	if slide != null:
		slide.position.z = 0.036 * _firearm_slide_kick
	var bolt := model.get_node_or_null("BoltHandle") as Node3D
	if bolt != null:
		var lift := 0.0
		var pull := 0.0
		if bolt_phase > 0.15 and bolt_phase < 0.85:
			var t := (bolt_phase - 0.15) / 0.70
			lift = sin(t * PI) * deg_to_rad(55.0)
			pull = sin(t * PI) * 0.068
		bolt.rotation.z = lift
		bolt.position.z = -0.048 + pull


func fishing_pose(phase: int, progress: float, target: Vector3, pull: float) -> Vector3:
	if _held_item != &"rod":
		if _requested_item != &"rod" or phase == Fishing.IDLE:
			return global_position + Vector3.UP
		# 快速换竿后马上抛竿，甩线阶段必须使用已就位的钓竿模型。
		_replace_held_item(&"rod")
	_set_rod_pose(phase, progress, target, pull)
	var shown := _view_item if local_controlled and first_person else _hand_item
	return shown.get_node("Flex/Tip").global_position


func fishing_release_point() -> Vector3:
	var shown := _view_item if local_controlled and first_person else _hand_item
	return shown.get_node("Flex/Float").global_position


func _set_rod_pose(phase: int, progress: float, target: Vector3, pull: float) -> void:
	var ready_pitch := -0.78
	var pitch := ready_pitch
	var lift := 0.0
	var reach := 0.0
	var roll := -0.17
	var flex := 0.0
	match phase:
		Fishing.WINDUP:
			var wind := smoothstep(0.0, 0.72, progress)
			var throw_forward := smoothstep(0.70, 1.0, progress)
			pitch = lerpf(lerpf(ready_pitch, 0.63, wind), -1.66, throw_forward)
			lift = lerpf(0.18 * wind, 0.12, throw_forward)
			reach = -0.19 * wind * (1.0 - throw_forward)
			roll -= lerpf(0.23, 0.16, throw_forward) * wind
		Fishing.FLIGHT:
			var swing := smoothstep(0.0, 0.22, progress)
			pitch = lerpf(-1.66, -1.12, smoothstep(0.22, 1.0, progress))
			pitch -= 0.12 * sin(progress * TAU * 2.0) * (1.0 - progress)
			lift = 0.12 * (1.0 - progress)
			reach = 0.20 * swing * (1.0 - 0.72 * progress)
			roll = lerpf(-0.33, -0.17, swing)
			flex = -0.17 * sin(PI * progress)
		Fishing.WAITING:
			pitch = -1.12 + 0.025 * sin(progress * TAU)
			reach = 0.056
		Fishing.ON_GROUND:
			pitch = -1.12
			reach = 0.056
		Fishing.BITE:
			pitch = -1.12 - 0.39 * pull
			reach = 0.056 + 0.1 * pull
			flex = -0.62 * pull
		Fishing.REELING, Fishing.MISSED:
			var strike := smoothstep(0.0, 0.21, progress)
			var recover := smoothstep(0.62, 1.0, progress)
			var jerk := 0.98 if phase == Fishing.REELING else 0.49
			pitch = lerpf(-1.35 + jerk * strike, ready_pitch, recover)
			lift = 0.18 * strike * (1.0 - recover)
			reach = -0.11 * strike * (1.0 - recover)
			flex = -0.25 * strike * (1.0 - recover)

	var angles := Vector3(pitch, 0.0, roll)
	var active := phase != Fishing.IDLE
	var facing := -avatar.global_basis.z
	_fishing_aim = Vector3.ZERO
	if active:
		var shoreward := target - global_position
		shoreward.y = 0.0
		if shoreward.length_squared() > 0.01:
			facing = shoreward.normalized()
			_fishing_aim = facing
	var frame := Basis.looking_at(facing, Vector3.UP)
	_hand_item.global_transform = Transform3D(frame * Basis.from_euler(angles),
			global_position + frame * Vector3(0.26, 1.11 + lift, -0.36 - reach))
	var line_cast := active and phase != Fishing.WINDUP
	_set_rod_flex(_hand_item, line_cast, flex)
	_world_arms.right_grip = _hand_item.to_global(Vector3(0.027, 0.015, 0.045))
	_world_arms.left_grip = _hand_item.to_global(Vector3(-0.061, -0.14, 0.036))
	_world_arms.active = true
	if _view_item != null:
		var rod_feel := 1.0 if phase == Fishing.IDLE or phase == Fishing.WAITING else 0.38
		_view_item.position = Vector3(0.30, -0.51 + lift, -0.69 - reach) + _view_motion_offset * rod_feel
		_view_item.rotation = angles + _view_motion_rot * (0.75 * rod_feel)
		_set_rod_flex(_view_item, line_cast, flex)
		_view_arms.pose(_view_item.transform * Vector3(0.027, 0.015, 0.045),
				_view_item.transform * Vector3(-0.061, -0.14, 0.036))


func _set_rod_flex(rod: Node3D, active: bool, bend: float) -> void:
	var tip := rod.get_node("Flex") as Node3D
	tip.rotation.x = bend
	tip.get_node("Line").visible = not active
	tip.get_node("Float").visible = not active


func _update_locomotion_animation(planar_speed: float, vertical_speed: float = 0.0,
		on_floor: bool = true) -> void:
	var target: StringName = &"idle"
	var blend := 0.16
	var speed_scale := 1.0
	if _rowing_seat != null:
		target = &"idle"
		blend = 0.14
	elif drowned:
		target = &"drown"
		blend = 0.12
	elif swimming:
		target = &"swim"
		blend = 0.22
		speed_scale = clampf(0.58 + (planar_speed / SWIM_SPEED) * 0.72, 0.58, 1.40)
	elif not on_floor:
		if vertical_speed > 0.65:
			target = &"jump"
			blend = 0.08
		else:
			target = &"fall"
			blend = 0.16
	elif planar_speed > walk_speed * 1.28:
		target = &"sprint"
		blend = 0.14
		speed_scale = clampf(planar_speed / sprint_speed, 0.80, 1.35)
	elif planar_speed > 0.15:
		target = &"walk"
		blend = 0.16
		speed_scale = clampf(planar_speed / walk_speed, 0.60, 1.45)
	else:
		target = &"idle"
		blend = 0.18
	if target != _playing_action:
		if not avatar.play_action(target, blend):
			return
		_playing_action = target
	avatar.animations.speed_scale = speed_scale


func _update_view_feel(delta: float) -> void:
	if not local_controlled or not first_person or _rowing_seat != null or drowned:
		_view_motion_offset = Vector3.ZERO
		_view_motion_rot = Vector3.ZERO
		_sway_input = Vector2.ZERO
		_sway_smooth = Vector2.ZERO
		_land_dip = 0.0
		_land_dip_vel = 0.0
		return
	var dt := minf(delta, 0.05)
	_breath_phase = fposmod(_breath_phase + dt * 2.1, TAU)
	var planar := Vector2(velocity.x, velocity.z).length()
	var grounded_or_swim := is_on_floor() or swimming
	var move_ratio := clampf(planar / sprint_speed, 0.0, 1.0) if grounded_or_swim else 0.0
	var bob_freq := lerpf(6.8, 11.2, move_ratio)
	_bob_phase = fposmod(_bob_phase + dt * bob_freq * maxf(move_ratio, 0.15), TAU)

	# 转向惯性 sway（低幅度、快收敛，防 3D 眩晕）
	var sway_target := Vector2(
		clampf(-_sway_input.x * 0.42, -0.022, 0.022),
		clampf(_sway_input.y * 0.34, -0.016, 0.016)
	)
	_sway_input = _sway_input.lerp(Vector2.ZERO, 1.0 - exp(-18.0 * dt))
	_sway_smooth = _sway_smooth.lerp(sway_target, 1.0 - exp(-11.0 * dt))

	# 落地轻度下沉与临界阻尼回弹
	var spring_acc := -110.0 * _land_dip - 19.0 * _land_dip_vel
	_land_dip_vel += spring_acc * dt
	_land_dip = clampf(_land_dip + _land_dip_vel * dt, -0.068, 0.022)

	var breath_y := 0.0042 * sin(_breath_phase)
	var breath_x := 0.0018 * cos(_breath_phase * 0.5)
	var bob_x := 0.010 * sin(_bob_phase) * move_ratio
	var bob_y := 0.012 * absf(cos(_bob_phase)) * move_ratio - 0.006 * move_ratio
	_view_motion_offset = Vector3(
		breath_x + bob_x + _sway_smooth.x,
		breath_y + bob_y + _sway_smooth.y + _land_dip,
		0.004 * sin(_bob_phase) * move_ratio
	)
	_view_motion_rot = Vector3(
		0.006 * sin(_breath_phase) - _sway_smooth.y * 1.15 + _land_dip * 0.65,
		_sway_smooth.x * 1.05,
		-0.011 * sin(_bob_phase) * move_ratio - _sway_smooth.x * 0.90
	)


func _apply_camera_feel(delta: float, target_kick: Vector3) -> void:
	if external_view:
		return
	if not local_controlled or camera == null:
		return
	var dt := minf(delta, 0.05)
	if not first_person or drowned or _rowing_seat != null:
		_melee_cam_kick = Vector3.ZERO
		_camera_shake = 0.0
		camera.rotation = Vector3.ZERO
		camera.position = Vector3.ZERO
		return
	_melee_cam_kick = _melee_cam_kick.lerp(target_kick, 1.0 - exp(-22.0 * dt))
	_camera_shake = maxf(0.0, _camera_shake - dt * 7.5)
	var shake_rot := Vector3.ZERO
	var shake_pos := Vector3.ZERO
	if _camera_shake > 0.001:
		_shake_phase += dt * 78.0
		var amp := _camera_shake * _camera_shake
		shake_rot = Vector3(
			sin(_shake_phase * 1.13) * 0.011 * amp,
			cos(_shake_phase * 0.89) * 0.008 * amp,
			sin(_shake_phase * 1.47) * 0.013 * amp
		)
		shake_pos = Vector3(
			cos(_shake_phase * 1.31) * 0.008 * amp,
			sin(_shake_phase * 1.71) * 0.007 * amp,
			0.0
		)
	camera.rotation = _melee_cam_kick + shake_rot
	camera.position = shake_pos


func _ensure_melee_trail() -> void:
	if _trail_node != null:
		return
	_trail_mesh = ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_trail_node = MeshInstance3D.new()
	_trail_node.name = "MeleeArcTrail"
	_trail_node.top_level = true
	_trail_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_node.mesh = _trail_mesh
	_trail_node.material_override = mat
	add_child(_trail_node)


func _clear_melee_trail() -> void:
	_trail_samples.clear()
	if _trail_mesh != null:
		_trail_mesh.clear_surfaces()


func _update_melee_trail(delta: float, emit_sample: bool) -> void:
	var max_life := 0.17 if Items.is_long_weapon(_held_item) else 0.13
	if delta > 0.0 and not _trail_samples.is_empty():
		var kept: Array[Dictionary] = []
		for sample: Dictionary in _trail_samples:
			var age: float = float(sample["age"]) + delta
			if age < max_life:
				sample["age"] = age
				kept.append(sample)
		_trail_samples = kept
	if emit_sample:
		var shown := _view_item if (local_controlled and first_person and _view_item != null and _view_item.visible) else _hand_item
		if shown != null and shown.is_inside_tree():
			var inner := Vector3.ZERO
			var outer := Vector3.ZERO
			var edge_start := shown.get_node_or_null(^"BladePivot/EdgeStart") as Node3D
			var edge_tip := shown.get_node_or_null(^"BladePivot/EdgeTip") as Node3D
			if edge_start != null and edge_tip != null:
				inner = edge_start.global_position
				outer = edge_tip.global_position
			else:
				var span := MeleeAttack.damage_span(_held_item)
				if span.y > span.x:
					inner = shown.to_global(Vector3(0.0, span.x, 0.0))
					outer = shown.to_global(Vector3(0.0, span.y, 0.0))
			if outer.distance_squared_to(inner) > 0.0004:
				var should_add := _trail_samples.is_empty()
				if not should_add:
					var last_outer: Vector3 = _trail_samples[_trail_samples.size() - 1]["outer"]
					should_add = last_outer.distance_squared_to(outer) > 0.00025
				if should_add:
					_ensure_melee_trail()
					_trail_samples.append({"inner": inner, "outer": outer, "age": 0.0})
					if _trail_samples.size() > 18:
						_trail_samples.remove_at(0)
	if _trail_mesh == null:
		return
	_trail_mesh.clear_surfaces()
	var count := _trail_samples.size()
	if count < 2:
		return
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(count):
		var sample := _trail_samples[i]
		var age: float = float(sample["age"])
		var life := clampf(1.0 - age / max_life, 0.0, 1.0)
		var u := float(i) / float(count - 1)
		var alpha := _trail_color.a * life * life * smoothstep(0.0, 0.28, u)
		var inner_pt: Vector3 = sample["inner"]
		var outer_pt: Vector3 = sample["outer"]
		var pinch := outer_pt.lerp(inner_pt, 0.35 + 0.65 * life)
		var c_inner := Color(_trail_color.r, _trail_color.g, _trail_color.b, alpha * 0.12)
		var c_outer := Color(_trail_color.r, _trail_color.g, _trail_color.b, alpha)
		_trail_mesh.surface_set_color(c_inner)
		_trail_mesh.surface_add_vertex(pinch)
		_trail_mesh.surface_set_color(c_outer)
		_trail_mesh.surface_add_vertex(outer_pt)
	_trail_mesh.surface_end()


func _update_avatar_facing(direction: Vector3, delta: float) -> void:
	var target_yaw: float
	if not _fishing_aim.is_zero_approx():
		target_yaw = atan2(-_fishing_aim.x, -_fishing_aim.z)
	elif _attack_elapsed >= 0.0:
		target_yaw = atan2(-_attack_aim.x, -_attack_aim.z)
	elif first_person:
		target_yaw = camera_rig.rotation.y
	elif direction.length_squared() > 0.0001:
		# 笑脸和脚尖都朝 -Z，各种持物状态共用同一移动朝向。
		target_yaw = atan2(-direction.x, -direction.z) + deg_to_rad(avatar_yaw_offset)
	else:
		return
	avatar.rotation.y = lerp_angle(avatar.rotation.y, target_yaw, clampf(delta * 25.0, 0.0, 1.0))
