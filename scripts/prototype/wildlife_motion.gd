extends RefCounted

const Items := preload("res://scripts/prototype/shore_items.gd")
const Item := Items.Id

enum State { IDLE, WANDER, FLEE, CHASE, STALK, POUNCE, CARRY, BITE }

## 停步收步落定时长（秒），严格落在 L-21/L-22 规定的 0.15–0.25s 区间内。
const SETTLE_DURATION := 0.20
## 专用动作与速度分档混合速率（1 / 0.16s ≈ 6.25）。
const BLEND_RATE := 6.25
## 转身躯干内侧最大 roll（rad，≤ 0.12 rad）。
const MAX_TURN_ROLL := 0.11
## 头部转向预转幅度（rad，0.1–0.2 rad）。
const HEAD_PRETURN_YAW := 0.16

var item := Item.EMPTY
var is_boss := false
var phase := 0.0
var stride := 0.0
var run_blend := 0.0
var stalk_blend := 0.0
var turn_blend := 0.0
var settling := false
var hop_active := false
var seed := 0.0
var model_root: Node3D
var species_root: Node3D
var mouth_socket: Node3D
var carried_visual: Node3D
var _rest_pos: Dictionary[Node3D, Vector3] = {}
var _rest_rot: Dictionary[Node3D, Vector3] = {}
var _rest_scale: Dictionary[Node3D, Vector3] = {}

var _body: Node3D
var _tail: Node3D
var _left_legs: Array[Node3D] = []
var _right_legs: Array[Node3D] = []
var _rabbit_sculpt: Node3D
var _rabbit_parts: Dictionary[StringName, Node3D] = {}

# 蜜獾专属节点引用（L-22 髋枢轴重组）
var _badger_form: Node3D
var _badger_body: Node3D
var _badger_shoulders: Node3D
var _badger_head: Node3D
var _badger_tail: Node3D
var _badger_hips: Dictionary[StringName, Node3D] = {}


func bind(container: Node3D, item_id: int, random_seed := 0.0, boss_flag := false) -> void:
	model_root = container
	item = item_id
	is_boss = boss_flag
	seed = random_seed
	phase = fposmod(random_seed, 1.0)
	stride = 0.0
	run_blend = 0.0
	stalk_blend = 0.0
	turn_blend = 0.0
	settling = false
	hop_active = false
	_rest_pos.clear()
	_rest_rot.clear()
	_rest_scale.clear()
	_left_legs.clear()
	_right_legs.clear()
	_rabbit_parts.clear()
	_badger_hips.clear()
	_body = null
	_tail = null
	_rabbit_sculpt = null
	_badger_form = null
	_badger_body = null
	_badger_shoulders = null
	_badger_head = null
	_badger_tail = null
	mouth_socket = null
	if container == null or container.get_child_count() == 0:
		return
	species_root = container.get_child(0) as Node3D
	if species_root == null:
		return
	_remember(container)
	_remember(species_root)
	for node: Node in species_root.find_children("*", "Node3D", true, false):
		var n3 := node as Node3D
		if n3 != null:
			_remember(n3)
	mouth_socket = species_root.find_child("MouthSocket", true, false) as Node3D
	_body = species_root.get_node_or_null("Body") as Node3D
	if _body != null:
		_tail = _body.get_node_or_null("Tail") as Node3D
	match item:
		Item.LOBSTER:
			for i in range(1, 5):
				_append_if_valid(_left_legs, species_root.find_child("LeftLeg%d" % i, true, false))
				_append_if_valid(_right_legs, species_root.find_child("RightLeg%d" % i, true, false))
		Item.CRAB:
			for i in range(1, 4):
				_append_if_valid(_left_legs, species_root.find_child("LeftLeg%d" % i, true, false))
				_append_if_valid(_right_legs, species_root.find_child("RightLeg%d" % i, true, false))
		Item.FOX_MEAT:
			_append_if_valid(_left_legs, species_root.get_node_or_null("FrontLeftLeg"))
			_append_if_valid(_left_legs, species_root.get_node_or_null("HindLeftLeg"))
			_append_if_valid(_right_legs, species_root.get_node_or_null("FrontRightLeg"))
			_append_if_valid(_right_legs, species_root.get_node_or_null("HindRightLeg"))
		Item.BADGER_MEAT:
			_badger_form = species_root.get_node_or_null("Form") as Node3D
			var search_root := _badger_form if _badger_form != null else species_root
			_badger_body = search_root.get_node_or_null("LongBody") as Node3D
			_badger_shoulders = search_root.get_node_or_null("Shoulders") as Node3D
			_badger_head = search_root.get_node_or_null("HeadGroup") as Node3D
			if _badger_head == null:
				_badger_head = search_root.get_node_or_null("Head") as Node3D
			_badger_tail = search_root.get_node_or_null("ShortTail") as Node3D
			for hip_key: StringName in [&"FrontLeftHip", &"FrontRightHip", &"HindLeftHip", &"HindRightHip"]:
				var hip := search_root.find_child(String(hip_key), true, false) as Node3D
				if hip != null:
					_badger_hips[hip_key] = hip
			_append_if_valid(_left_legs, _badger_hips.get(&"FrontLeftHip"))
			_append_if_valid(_left_legs, _badger_hips.get(&"HindLeftHip"))
			_append_if_valid(_right_legs, _badger_hips.get(&"FrontRightHip"))
			_append_if_valid(_right_legs, _badger_hips.get(&"HindRightHip"))
		Item.RABBIT:
			_rabbit_sculpt = species_root.get_node_or_null("Sculpt") as Node3D
			if _rabbit_sculpt != null:
				for key in [
					&"SeatedBody", &"Chest", &"Head", &"Tail",
					&"LeftHaunch", &"RightHaunch", &"LeftHindFoot", &"RightHindFoot",
					&"LeftForeleg", &"RightForeleg", &"LeftFrontFoot", &"RightFrontFoot",
					&"LeaningEar", &"UprightEar",
				]:
					var part := _rabbit_sculpt.get_node_or_null(NodePath(key)) as Node3D
					if part != null:
						_rabbit_parts[key] = part


func set_carried_rabbit(has_rabbit: bool) -> void:
	if mouth_socket == null:
		return
	if has_rabbit and carried_visual == null:
		var holder := Node3D.new()
		holder.name = "CarriedRabbit"
		mouth_socket.add_child(holder)
		var scene := Items.PICKUP_SCENES[Item.RABBIT]
		var rab := scene.instantiate() as Node3D
		holder.add_child(rab)
		rab.scale *= 0.68
		rab.rotation = Vector3(0.0, 0.0, PI * 0.5)
		rab.position = Vector3(0.10, -0.03, -0.04)
		carried_visual = holder
	elif not has_rabbit and carried_visual != null:
		carried_visual.hide()
		carried_visual.queue_free()
		carried_visual = null


func reset_pose() -> void:
	stride = 0.0
	run_blend = 0.0
	stalk_blend = 0.0
	turn_blend = 0.0
	settling = false
	hop_active = false
	for node: Node3D in _rest_pos:
		if is_instance_valid(node):
			node.position = _rest_pos[node]
			node.rotation = _rest_rot[node]
			node.scale = _rest_scale[node]


func has_badger_hips() -> bool:
	return _badger_hips.size() == 4


## 驱动物种移动动画。
## turn_rate: 归一化角速度 [-1, 1]（+1 左转 / -1 右转）。
## alignment: 当前朝向与期望位移方向夹角（rad）。
func step(delta: float, state: int, speed: float, pounce_progress := 0.0, clock_sec := 0.0,
		turn_rate := 0.0, alignment := 0.0) -> void:
	if species_root == null or not is_instance_valid(species_root):
		return
	var clamped_turn := clampf(turn_rate, -1.0, 1.0)
	turn_blend = move_toward(turn_blend, clamped_turn, delta * 10.0)

	var lock_pose := state in [State.STALK, State.POUNCE]
	var moving := speed > 0.04 and not lock_pose
	var turning_in_place := not moving and absf(turn_blend) > 0.16 and not lock_pose
	var target_stride := 0.0
	if moving:
		target_stride = clampf(speed / _ref_speed(), 0.25, 1.35)
		settling = false
	elif turning_in_place:
		target_stride = clampf(absf(turn_blend) * 0.52, 0.18, 0.48)
		settling = false
	elif stride > 0.001:
		settling = true
	else:
		settling = false

	var stride_rate := BLEND_RATE if target_stride >= stride else (1.0 / SETTLE_DURATION)
	stride = move_toward(stride, target_stride, delta * stride_rate)
	var target_run := clampf((speed - 1.0) / 0.85, 0.0, 1.0) if moving else 0.0
	run_blend = move_toward(run_blend, target_run, delta * BLEND_RATE)
	stalk_blend = move_toward(stalk_blend, 1.0 if state == State.STALK else 0.0, delta * BLEND_RATE)

	var active := moving or turning_in_place
	var align_factor := clampf(cos(alignment), 0.35, 1.0)
	var rate_scale := _playback_rate(speed, turning_in_place)

	match item:
		Item.LOBSTER:
			_animate_lobster(delta, active, rate_scale, clock_sec)
		Item.CRAB:
			_animate_crab(delta, active, rate_scale, clock_sec)
		Item.RABBIT:
			_animate_rabbit(delta, moving, turning_in_place, state, speed, clock_sec)
		Item.FOX_MEAT:
			_animate_fox(delta, active, state, rate_scale, pounce_progress, clock_sec, align_factor)
		Item.BADGER_MEAT:
			_animate_badger(delta, active, state, rate_scale, clock_sec, pounce_progress)
		Item.JELLYFISH:
			_animate_jellyfish(clock_sec)
		_:
			if Items.fish_tier(item) > 0:
				_animate_fish(clock_sec)
			else:
				_animate_generic_land(delta, active, rate_scale, clock_sec)


func _ref_speed() -> float:
	match item:
		Item.RABBIT: return 1.65
		Item.SQUIRREL: return 1.55
		Item.FOX_MEAT: return 1.75
		Item.RACCOON_MEAT: return 1.45
		Item.BADGER_MEAT: return 1.15 if is_boss else 1.25
		Item.LOBSTER: return 1.05
		Item.CRAB: return 0.85
		_: return 1.5


func _playback_rate(speed: float, turning_in_place: bool) -> float:
	if turning_in_place:
		return clampf(0.65 + absf(turn_blend) * 0.45, 0.6, 1.2)
	return clampf(speed / _ref_speed(), 0.6, 1.6)


## 推进周期相位；停步时不冻结在半步，而是平滑收步至最近的落足零点（0 / PI / TAU）。
func _advance_cyclic_phase(delta: float, active: bool, base_omega: float) -> void:
	if active:
		phase = fposmod(phase + delta * base_omega, TAU)
		return
	if stride <= 0.0005:
		phase = 0.0 if fposmod(phase, TAU) < PI * 0.5 or fposmod(phase, TAU) > PI * 1.5 else PI
		return
	var wrapped := fposmod(phase, TAU)
	var target := 0.0
	if wrapped > PI * 0.5 and wrapped <= PI * 1.5:
		target = PI
	elif wrapped > PI * 1.5:
		target = TAU
	var settle_omega := PI / SETTLE_DURATION
	phase = fposmod(move_toward(wrapped, target, delta * settle_omega), TAU)


func _animate_lobster(delta: float, active: bool, rate_scale: float, clock_sec: float) -> void:
	_advance_cyclic_phase(delta, active, 10.5 * rate_scale)
	for i in range(_left_legs.size()):
		var l_leg := _left_legs[i]
		var l_phase := phase + i * 1.25
		l_leg.rotation = _rest_rot[l_leg] + Vector3(
			0.0,
			sin(l_phase) * 0.36 * stride,
			maxf(0.0, cos(l_phase)) * 0.24 * stride
		)
	for i in range(_right_legs.size()):
		var r_leg := _right_legs[i]
		var r_phase := phase + i * 1.25 + PI
		r_leg.rotation = _rest_rot[r_leg] + Vector3(
			0.0,
			-sin(r_phase) * 0.36 * stride,
			-maxf(0.0, cos(r_phase)) * 0.24 * stride
		)
	if _body != null:
		var breathe := sin(clock_sec * 2.6 + seed) * 0.003
		var turn_roll := turn_blend * 0.075
		_body.position = _rest_pos[_body] + Vector3(0.0, breathe + absf(sin(phase)) * 0.005 * stride, 0.0)
		_body.rotation = _rest_rot[_body] + Vector3(sin(phase * 2.0) * 0.04 * stride, turn_blend * 0.10, turn_roll)


func _animate_crab(delta: float, active: bool, rate_scale: float, clock_sec: float) -> void:
	_advance_cyclic_phase(delta, active, 11.5 * rate_scale)
	for i in range(_left_legs.size()):
		var l_leg := _left_legs[i]
		var l_phase := phase + i * 1.55
		l_leg.rotation = _rest_rot[l_leg] + Vector3(
			sin(l_phase) * 0.10 * stride,
			cos(l_phase) * 0.18 * stride,
			sin(l_phase) * 0.34 * stride
		)
	for i in range(_right_legs.size()):
		var r_leg := _right_legs[i]
		var r_phase := phase + i * 1.55 + PI
		r_leg.rotation = _rest_rot[r_leg] + Vector3(
			sin(r_phase) * 0.10 * stride,
			-cos(r_phase) * 0.18 * stride,
			-sin(r_phase) * 0.34 * stride
		)
	if _body != null:
		var breathe := sin(clock_sec * 2.8 + seed) * 0.008
		_body.position = _rest_pos[_body] + Vector3(0.0, breathe + absf(sin(phase)) * 0.035 * stride, 0.0)
		_body.rotation = _rest_rot[_body] + Vector3(turn_blend * 0.06, 0.0, sin(phase) * 0.075 * stride)


func _animate_rabbit(delta: float, moving: bool, turning_in_place: bool, state: int,
		speed: float, clock_sec: float) -> void:
	var base_root_pos := _rest_pos[species_root]
	var base_root_rot := _rest_rot[species_root]
	var wants_hop := moving or turning_in_place
	if wants_hop or hop_active:
		var freq := 3.5 if state == State.FLEE else clampf(1.4 + speed * 0.85, 1.85, 3.6)
		if turning_in_place and not moving:
			freq = 2.6
		var next_phase := phase + delta * freq
		if not wants_hop and next_phase >= 1.0:
			phase = 0.0
			hop_active = false
		else:
			hop_active = true
			phase = fposmod(next_phase, 1.0)
	var u := phase if hop_active else 0.0
	var hop_height := 0.0
	var body_pitch := 0.0
	var hind_kick := 0.0
	var fore_reach := 0.0
	var ear_flap := 0.0
	var hop_scale := 0.38 if (turning_in_place and not moving) else 1.0
	if hop_active:
		if u < 0.20:
			var c := sin((u / 0.20) * PI) * hop_scale
			body_pitch = 0.10 * c
			hind_kick = 0.22 * c
			fore_reach = -0.16 * c
		elif u < 0.82:
			var air := (u - 0.20) / 0.62
			var arc := 4.0 * air * (1.0 - air)
			var peak := (0.155 if state == State.FLEE else 0.095) * hop_scale
			hop_height = arc * peak
			body_pitch = lerpf(-0.30, 0.26, air) * hop_scale
			hind_kick = sin(air * PI * 1.15 - 0.2) * -0.78 * hop_scale
			fore_reach = sin(air * PI) * 0.68 * hop_scale
			ear_flap = -arc * 0.22 * hop_scale
		else:
			var land := sin(((u - 0.82) / 0.18) * PI) * hop_scale
			body_pitch = 0.08 * land
			hind_kick = 0.16 * land
	var look_yaw := sin(clock_sec * 1.35 + seed) * 0.14 * (1.0 - stride) if not hop_active else 0.0
	var turn_roll := turn_blend * 0.095
	var head_preturn := turn_blend * HEAD_PRETURN_YAW
	species_root.position = base_root_pos + Vector3(0.0, hop_height, 0.0)
	species_root.rotation = base_root_rot + Vector3(body_pitch, look_yaw * 0.30, turn_roll)

	_pose_rabbit_part(&"Head", Vector3(sin(clock_sec * 3.1 + seed) * 0.04, look_yaw * 0.65 + head_preturn, -turn_roll * 0.3))
	_pose_rabbit_part(&"LeaningEar", Vector3(ear_flap, 0.0, turn_roll * 0.45))
	_pose_rabbit_part(&"UprightEar", Vector3(ear_flap * 0.85, 0.0, turn_roll * 0.45))
	_pose_rabbit_part(&"LeftHaunch", Vector3(hind_kick * 0.72, 0.0, 0.0))
	_pose_rabbit_part(&"RightHaunch", Vector3(hind_kick * 0.72, 0.0, 0.0))
	_pose_rabbit_part(&"LeftHindFoot", Vector3(hind_kick * 0.95, 0.0, 0.0))
	_pose_rabbit_part(&"RightHindFoot", Vector3(hind_kick * 0.95, 0.0, 0.0))
	_pose_rabbit_part(&"LeftForeleg", Vector3(fore_reach * 0.85, 0.0, 0.0))
	_pose_rabbit_part(&"RightForeleg", Vector3(fore_reach * 0.85, 0.0, 0.0))
	_pose_rabbit_part(&"LeftFrontFoot", Vector3(fore_reach * 0.65, 0.0, 0.0))
	_pose_rabbit_part(&"RightFrontFoot", Vector3(fore_reach * 0.65, 0.0, 0.0))


func _pose_rabbit_part(key: StringName, rot_offset: Vector3) -> void:
	var part: Node3D = _rabbit_parts.get(key)
	if part != null:
		part.rotation = _rest_rot[part] + rot_offset


func _animate_fox(delta: float, active: bool, state: int, rate_scale: float,
		pounce_progress: float, clock_sec: float, align_factor: float) -> void:
	var root_pos := _rest_pos[species_root]
	var root_rot := _rest_rot[species_root]
	if state == State.POUNCE:
		var p := clampf(pounce_progress, 0.0, 1.0)
		var pitch := 0.0
		var body_drop := 0.0
		var fl_angle := 0.0
		var hl_angle := 0.0
		var tail_pitch := 0.0
		if p < 0.24:
			var w := sin((p / 0.24) * PI * 0.5)
			body_drop = -0.12 * w
			pitch = -0.18 * w
			fl_angle = 0.35 * w
			hl_angle = -0.42 * w
			tail_pitch = 0.28 * w
		else:
			var t := (p - 0.24) / 0.76
			var kick := smoothstep(0.,.11,t)
			pitch = lerpf(-.18,lerpf(.54,-.63,smoothstep(.12,.82,t)),kick)*(1.-smoothstep(.9,1.,t))
			body_drop = -.12*(1.-kick)
			fl_angle = lerpf(0.55, 0.78, t)
			hl_angle = lerpf(-0.72, -0.45, t)
			tail_pitch = lerpf(-0.18, 0.35, t)
		species_root.position = root_pos
		species_root.rotation = root_rot + Vector3(pitch, 0.0, 0.0)
		if _body != null:
			_body.position = _rest_pos[_body] + Vector3(0.0, body_drop, 0.0)
			_body.rotation = _rest_rot[_body]
		if _tail != null:
			_tail.rotation = _rest_rot[_tail] + Vector3(tail_pitch, 0.0, 0.0)
		_set_fox_legs(fl_angle, fl_angle, hl_angle, hl_angle, 0.0)
		return

	_advance_cyclic_phase(delta, active, 10.2 * rate_scale)
	var amp := lerpf(0.48, 0.62, run_blend) * stride * lerpf(0.72, 1.0, align_factor)
	var diag_a := sin(phase) * amp
	var diag_b := sin(phase + PI) * amp
	var bite := sin(PI*clampf(pounce_progress,0.,1.)) if state==State.BITE else 0.
	var crouch_drop := -0.11 * stalk_blend-.08*bite
	var idle_look := sin(clock_sec * 1.2 + seed) * 0.10 * (1.0 - minf(stride, 1.0)) * (1.0 - stalk_blend)
	var turn_roll := turn_blend * MAX_TURN_ROLL * (1.0 - stalk_blend * 0.6)
	var body_preturn := turn_blend * 0.12 * (1.0 - stalk_blend * 0.4)
	species_root.position = root_pos
	species_root.rotation = root_rot + Vector3(0.0, idle_look, turn_roll)
	if _body != null:
		var bob := absf(cos(phase)) * 0.024 * stride + sin(clock_sec * 2.4 + seed) * 0.006
		_body.position = _rest_pos[_body] + Vector3(0.0, bob + crouch_drop, -.18*bite)
		_body.rotation = _rest_rot[_body] + Vector3(
			-0.09 * stalk_blend + sin(phase * 2.0) * 0.028 * stride,
			body_preturn,
			0.0
		)
	if _tail != null:
		var wag_speed := 5.2 if state == State.CARRY else 2.2
		_tail.rotation = _rest_rot[_tail] + Vector3(
			-0.14 * stride - 0.16 * stalk_blend,
			sin(clock_sec * wag_speed + seed) * (0.20 if stalk_blend < 0.5 else 0.07) - turn_blend * 0.24,
			0.0
		)
	var stalk_splay := 0.22 * stalk_blend
	_set_fox_legs(diag_a + stalk_splay, diag_b + stalk_splay, diag_b - stalk_splay, diag_a - stalk_splay, crouch_drop * 0.65)


func _set_fox_legs(fl: float, fr: float, hl: float, hr: float, hip_drop: float) -> void:
	var angles := [fl, hl, fr, hr]
	var legs := [
		_left_legs[0] if _left_legs.size() > 0 else null,
		_left_legs[1] if _left_legs.size() > 1 else null,
		_right_legs[0] if _right_legs.size() > 0 else null,
		_right_legs[1] if _right_legs.size() > 1 else null,
	]
	for i in range(4):
		var leg: Node3D = legs[i]
		if leg != null:
			leg.position = _rest_pos[leg] + Vector3(0.0, hip_drop, 0.0)
			leg.rotation = _rest_rot[leg] + Vector3(angles[i], 0.0, 0.0)


## L-22 蜜獾专属步态：
## - 普通蜜獾（BADGER_HEAVY_TROT）：低重心沉重对角小跑、肩部起伏、头部前探与预转。
## - Boss 蜜獾（BADGER_BOSS）：更低沉的冲锋前倾、双频重踏重量感与更大肩背幅度。
func _animate_badger(delta: float, active: bool, state: int, rate_scale: float, clock_sec: float, progress: float) -> void:
	var base_omega := (6.8 if is_boss else 8.4) * rate_scale
	_advance_cyclic_phase(delta, active, base_omega)

	var charging := state == State.CHASE
	var charge_weight := maxf(run_blend, 0.85 if (charging and active) else 0.0)
	var leg_amp := (lerpf(0.46, 0.66, charge_weight) if is_boss else lerpf(0.38, 0.56, charge_weight)) * minf(stride, 1.25)
	# 对角步态：FL + HR 同相，FR + HL 反相；重踏波形在着地期更有分量
	var swing_a := sin(phase) * leg_amp
	var swing_b := sin(phase + PI) * leg_amp
	var lift_a := maxf(0.0, cos(phase)) * (0.028 if is_boss else 0.022) * minf(stride, 1.2)
	var lift_b := maxf(0.0, cos(phase + PI)) * (0.028 if is_boss else 0.022) * minf(stride, 1.2)

	# Territorial badgers brace, push off with the hind legs, then reach
	# with the forelegs first. Vertical travel belongs to the physics body.
	var leap := state == State.POUNCE and not is_boss
	var brace := sin(PI * minf(progress / .24, 1.0)) if leap else 0.0
	var air := clampf((progress - .24) / .76, 0.0, 1.0) if leap else 0.0
	var reach := sin(PI * air)
	var front := .32 * brace - .68 * reach
	var hind := -.38 * brace + .47 * sin(TAU * air)
	var fl_hip: Node3D = _badger_hips.get(&"FrontLeftHip")
	var fr_hip: Node3D = _badger_hips.get(&"FrontRightHip")
	var hl_hip: Node3D = _badger_hips.get(&"HindLeftHip")
	var hr_hip: Node3D = _badger_hips.get(&"HindRightHip")
	if fl_hip != null:
		fl_hip.rotation = _rest_rot[fl_hip] + Vector3(swing_a + front, 0.0, 0.0)
		fl_hip.position = _rest_pos[fl_hip] + Vector3(0.0, lift_a, 0.0)
	if hr_hip != null:
		hr_hip.rotation = _rest_rot[hr_hip] + Vector3(swing_a * 0.92 + hind, 0.0, 0.0)
		hr_hip.position = _rest_pos[hr_hip] + Vector3(0.0, lift_a * 0.85, 0.0)
	if fr_hip != null:
		fr_hip.rotation = _rest_rot[fr_hip] + Vector3(swing_b + front, 0.0, 0.0)
		fr_hip.position = _rest_pos[fr_hip] + Vector3(0.0, lift_b, 0.0)
	if hl_hip != null:
		hl_hip.rotation = _rest_rot[hl_hip] + Vector3(swing_b * 0.92 + hind, 0.0, 0.0)
		hl_hip.position = _rest_pos[hl_hip] + Vector3(0.0, lift_b * 0.85, 0.0)

	# 躯干重量感：重踏沉降 + 冲锋前倾（-X 俯仰压低 -Z 车头/头部）+ 转身内侧 roll（≤ 0.12 rad）
	var stomp := pow(absf(sin(phase)), 1.55) * minf(stride, 1.25)
	var breathe := sin(clock_sec * (1.85 if is_boss else 2.45) + seed) * (0.010 if is_boss else 0.006)
	var crouch := (-0.036 if is_boss else -0.018) * charge_weight
	var body_drop := crouch - .059 * brace - .022 * stalk_blend - stomp * (0.026 if is_boss else 0.016) + breathe
	var sway_roll := sin(phase) * (0.055 if is_boss else 0.042) * minf(stride, 1.2)
	var turn_roll := clampf(turn_blend * (0.085 if is_boss else 0.105), -0.115, 0.115)
	var charge_pitch := (-0.14 if is_boss else -0.065) * charge_weight - stomp * (0.045 if is_boss else 0.022)

	species_root.position = _rest_pos[species_root]
	species_root.rotation = _rest_rot[species_root] + Vector3(.16 * sin(TAU * air), 0.0, clampf(turn_roll + sway_roll * 0.35, -0.12, 0.12))

	if _badger_body != null:
		_badger_body.position = _rest_pos[_badger_body] + Vector3(0.0, body_drop, 0.0)
		_badger_body.rotation = _rest_rot[_badger_body] + Vector3(charge_pitch * 0.55, 0.0, sway_roll * 0.45)
	if _badger_shoulders != null:
		var shoulder_heave := cos(phase * 2.0) * (0.018 if is_boss else 0.011) * minf(stride, 1.25)
		_badger_shoulders.position = _rest_pos[_badger_shoulders] + Vector3(0.0, body_drop * 1.15 + shoulder_heave, -0.012 * charge_weight)
		_badger_shoulders.rotation = _rest_rot[_badger_shoulders] + Vector3(charge_pitch * 0.85, turn_blend * 0.06, -sway_roll * 0.65)
	if _badger_head != null:
		var idle_factor := clampf(1.0 - stride, 0.0, 1.0)
		var idle_look := sin(clock_sec * (0.95 if is_boss else 1.25) + seed) * (0.08 if is_boss else 0.13) * idle_factor
		var head_yaw := clampf(idle_look + turn_blend * (0.14 if is_boss else HEAD_PRETURN_YAW), -0.22, 0.22)
		var head_pitch := .14 * stalk_blend - .16 * brace + (-0.12 if is_boss else -0.07) * charge_weight + sin(phase * 2.0) * 0.025 * stride + breathe * 1.8
		_badger_head.position = _rest_pos[_badger_head] + Vector3(0.0, body_drop * 1.1, -0.024 * charge_weight)
		_badger_head.rotation = _rest_rot[_badger_head] + Vector3(head_pitch, head_yaw, -turn_roll * 0.35)
	if _badger_tail != null:
		var tail_wag := sin(phase + 0.6) * 0.18 * stride + sin(clock_sec * 2.1 + seed) * 0.07 * (1.0 - minf(stride, 1.0))
		_badger_tail.position = _rest_pos[_badger_tail] + Vector3(0.0, body_drop * 0.8, 0.0)
		_badger_tail.rotation = _rest_rot[_badger_tail] + Vector3(0.10 * charge_weight, tail_wag - turn_blend * 0.20, 0.0)


func _animate_jellyfish(clock_sec: float) -> void:
	var pulse := sin(clock_sec * 3.0 + seed)
	species_root.scale = _rest_scale[species_root] * Vector3(1.0 + 0.06 * pulse, 1.0 - 0.07 * pulse, 1.0 + 0.06 * pulse)
	species_root.position = _rest_pos[species_root] + Vector3(0.0, 0.02 * pulse, 0.0)


func _animate_fish(clock_sec: float) -> void:
	var wriggle := sin(clock_sec * 11.5 + seed)
	model_root.rotation.z = wriggle * 0.35
	species_root.rotation = _rest_rot[species_root] + Vector3(0.0, cos(clock_sec * 11.5 + seed) * 0.18, 0.0)


func _animate_generic_land(delta: float, active: bool, rate_scale: float, clock_sec: float) -> void:
	_advance_cyclic_phase(delta, active, (11.2 if item == Item.SQUIRREL else 9.2) * rate_scale)
	var bounce := absf(sin(phase)) * (0.045 if item == Item.SQUIRREL else 0.026) * stride
	var pitch := sin(phase) * 0.09 * stride
	var look := sin(clock_sec * 1.4 + seed) * 0.11 * (1.0 - minf(stride, 1.0)) + turn_blend * 0.14
	var turn_roll := clampf(turn_blend * 0.095, -0.115, 0.115)
	species_root.position = _rest_pos[species_root] + Vector3(0.0, bounce, 0.0)
	species_root.rotation = _rest_rot[species_root] + Vector3(pitch, look, turn_roll)


func _remember(node: Node3D) -> void:
	_rest_pos[node] = node.position
	_rest_rot[node] = node.rotation
	_rest_scale[node] = node.scale


static func _append_if_valid(list: Array[Node3D], node: Node) -> void:
	if node is Node3D:
		list.append(node as Node3D)
