extends RefCounted

const Items := preload("res://scripts/prototype/shore_items.gd")
const Item := Items.Id

enum State { IDLE, WANDER, FLEE, CHASE, STALK, POUNCE, CARRY }

var item := Item.EMPTY
var phase := 0.0
var stride := 0.0
var stalk_blend := 0.0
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


func bind(container: Node3D, item_id: int, random_seed := 0.0) -> void:
	model_root = container
	item = item_id
	seed = random_seed
	phase = fposmod(random_seed, 1.0)
	_rest_pos.clear()
	_rest_rot.clear()
	_rest_scale.clear()
	_left_legs.clear()
	_right_legs.clear()
	_rabbit_parts.clear()
	_body = null
	_tail = null
	_rabbit_sculpt = null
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
		# Center the rabbit torso right in the fox's jaws (local X across mouth, slightly below snout)
		rab.position = Vector3(0.10, -0.03, -0.04)
		carried_visual = holder
	elif not has_rabbit and carried_visual != null:
		carried_visual.hide()
		carried_visual.queue_free()
		carried_visual = null


func reset_pose() -> void:
	stride = 0.0
	stalk_blend = 0.0
	hop_active = false
	for node: Node3D in _rest_pos:
		if is_instance_valid(node):
			node.position = _rest_pos[node]
			node.rotation = _rest_rot[node]
			node.scale = _rest_scale[node]


func step(delta: float, state: int, speed: float, pounce_progress := 0.0, clock_sec := 0.0) -> void:
	if species_root == null or not is_instance_valid(species_root):
		return
	var moving := speed > 0.04 and state not in [State.IDLE, State.STALK, State.POUNCE]
	var target_stride := clampf(speed / 1.8, 0.28, 1.25) if moving else 0.0
	stride = move_toward(stride, target_stride, delta * 5.5)
	stalk_blend = move_toward(stalk_blend, 1.0 if state == State.STALK else 0.0, delta * 5.0)

	match item:
		Item.LOBSTER:
			_animate_lobster(delta, moving, speed, clock_sec)
		Item.CRAB:
			_animate_crab(delta, moving, speed, clock_sec)
		Item.RABBIT:
			_animate_rabbit(delta, moving, state, speed, clock_sec)
		Item.FOX_MEAT:
			_animate_fox(delta, moving, state, speed, pounce_progress, clock_sec)
		Item.JELLYFISH:
			_animate_jellyfish(clock_sec)
		_:
			if Items.fish_tier(item) > 0:
				_animate_fish(clock_sec)
			else:
				_animate_generic_land(delta, moving, speed, clock_sec)


func _animate_lobster(delta: float, moving: bool, speed: float, clock_sec: float) -> void:
	if moving:
		phase = fposmod(phase + delta * (4.5 + speed * 7.2), TAU)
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
		_body.position = _rest_pos[_body] + Vector3(0.0, breathe + absf(sin(phase)) * 0.005 * stride, 0.0)
		_body.rotation = _rest_rot[_body] + Vector3(sin(phase * 2.0) * 0.04 * stride, 0.0, 0.0)


func _animate_crab(delta: float, moving: bool, speed: float, clock_sec: float) -> void:
	if moving:
		phase = fposmod(phase + delta * (5.2 + speed * 8.4), TAU)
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
		_body.rotation = _rest_rot[_body] + Vector3(0.0, 0.0, sin(phase) * 0.075 * stride)


func _animate_rabbit(delta: float, moving: bool, state: int, speed: float, clock_sec: float) -> void:
	var base_root_pos := _rest_pos[species_root]
	var base_root_rot := _rest_rot[species_root]
	if moving or hop_active:
		var freq := 3.5 if state == State.FLEE else maxf(2.1, 1.4 + speed * 0.85)
		var next_phase := phase + delta * freq
		if not moving and next_phase >= 1.0:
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
	if hop_active:
		if u < 0.20:
			var c := sin((u / 0.20) * PI)
			body_pitch = 0.10 * c
			hind_kick = 0.22 * c
			fore_reach = -0.16 * c
		elif u < 0.82:
			var air := (u - 0.20) / 0.62
			var arc := 4.0 * air * (1.0 - air)
			var peak := 0.155 if state == State.FLEE else 0.095
			hop_height = arc * peak
			body_pitch = lerpf(-0.30, 0.26, air)
			# Takeoff extends hind legs backward (-X rotation lifts/kicks back), descent tucks them forward
			hind_kick = sin(air * PI * 1.15 - 0.2) * -0.78
			fore_reach = sin(air * PI) * 0.68
			ear_flap = -arc * 0.22
		else:
			var land := sin(((u - 0.82) / 0.18) * PI)
			body_pitch = 0.08 * land
			hind_kick = 0.16 * land
	var look_yaw := sin(clock_sec * 1.35 + seed) * 0.14 * (1.0 - stride) if not hop_active else 0.0
	species_root.position = base_root_pos + Vector3(0.0, hop_height, 0.0)
	species_root.rotation = base_root_rot + Vector3(body_pitch, look_yaw * 0.35, 0.0)

	_pose_rabbit_part(&"Head", Vector3(sin(clock_sec * 3.1 + seed) * 0.04, look_yaw * 0.65, 0.0))
	_pose_rabbit_part(&"LeaningEar", Vector3(ear_flap, 0.0, 0.0))
	_pose_rabbit_part(&"UprightEar", Vector3(ear_flap * 0.85, 0.0, 0.0))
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


func _animate_fox(delta: float, moving: bool, state: int, speed: float,
		pounce_progress: float, clock_sec: float) -> void:
	var root_pos := _rest_pos[species_root]
	var root_rot := _rest_rot[species_root]
	if state == State.POUNCE:
		var p := clampf(pounce_progress, 0.0, 1.0)
		var jump_y := 0.0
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
			jump_y = 4.0 * t * (1.0 - t) * 0.62
			# Minecraft fox leap: nose-up launch (-X in Godot -Z forward? Wait: in Godot right-hand rule:
			# rotating +X tilts -Z UPWARD! Rotating -X tilts -Z DOWNWARD!)
			pitch = lerpf(0.46, -0.68, smoothstep(0.08, 0.88, t))
			fl_angle = lerpf(0.55, 0.78, t)
			hl_angle = lerpf(-0.72, -0.45, t)
			tail_pitch = lerpf(-0.18, 0.35, t)
		species_root.position = root_pos + Vector3(0.0, jump_y, 0.0)
		species_root.rotation = root_rot + Vector3(pitch, 0.0, 0.0)
		if _body != null:
			_body.position = _rest_pos[_body] + Vector3(0.0, body_drop, 0.0)
			_body.rotation = _rest_rot[_body]
		if _tail != null:
			_tail.rotation = _rest_rot[_tail] + Vector3(tail_pitch, 0.0, 0.0)
		_set_fox_legs(fl_angle, fl_angle, hl_angle, hl_angle, 0.0)
		return

	if moving:
		phase = fposmod(phase + delta * (4.2 + speed * 4.4), TAU)
	var diag_a := sin(phase) * 0.52 * stride
	var diag_b := sin(phase + PI) * 0.52 * stride
	var crouch_drop := -0.11 * stalk_blend
	var idle_look := sin(clock_sec * 1.2 + seed) * 0.10 * (1.0 - stride) * (1.0 - stalk_blend)
	species_root.position = root_pos
	species_root.rotation = root_rot + Vector3(0.0, idle_look, 0.0)
	if _body != null:
		var bob := absf(cos(phase)) * 0.022 * stride + sin(clock_sec * 2.4 + seed) * 0.006
		_body.position = _rest_pos[_body] + Vector3(0.0, bob + crouch_drop, 0.0)
		_body.rotation = _rest_rot[_body] + Vector3(-0.09 * stalk_blend + sin(phase * 2.0) * 0.025 * stride, 0.0, 0.0)
	if _tail != null:
		var wag_speed := 5.2 if state == State.CARRY else 2.2
		_tail.rotation = _rest_rot[_tail] + Vector3(
			-0.14 * stride - 0.16 * stalk_blend,
			sin(clock_sec * wag_speed + seed) * (0.20 if stalk_blend < 0.5 else 0.07),
			0.0
		)
	var stalk_splay := 0.22 * stalk_blend
	_set_fox_legs(diag_a + stalk_splay, diag_b + stalk_splay, diag_b - stalk_splay, diag_a - stalk_splay, crouch_drop * 0.65)


func _set_fox_legs(fl: float, fr: float, hl: float, hr: float, hip_drop: float) -> void:
	var angles := [fl, hl, fr, hr]
	var legs := [_left_legs[0] if _left_legs.size() > 0 else null,
		_left_legs[1] if _left_legs.size() > 1 else null,
		_right_legs[0] if _right_legs.size() > 0 else null,
		_right_legs[1] if _right_legs.size() > 1 else null]
	for i in range(4):
		var leg: Node3D = legs[i]
		if leg != null:
			leg.position = _rest_pos[leg] + Vector3(0.0, hip_drop, 0.0)
			leg.rotation = _rest_rot[leg] + Vector3(angles[i], 0.0, 0.0)


func _animate_jellyfish(clock_sec: float) -> void:
	var pulse := sin(clock_sec * 3.0 + seed)
	species_root.scale = _rest_scale[species_root] * Vector3(1.0 + 0.06 * pulse, 1.0 - 0.07 * pulse, 1.0 + 0.06 * pulse)
	species_root.position = _rest_pos[species_root] + Vector3(0.0, 0.02 * pulse, 0.0)


func _animate_fish(clock_sec: float) -> void:
	var wriggle := sin(clock_sec * 11.5 + seed)
	model_root.rotation.z = wriggle * 0.35
	species_root.rotation = _rest_rot[species_root] + Vector3(0.0, cos(clock_sec * 11.5 + seed) * 0.18, 0.0)


func _animate_generic_land(delta: float, moving: bool, speed: float, clock_sec: float) -> void:
	if moving:
		phase = fposmod(phase + delta * (5.0 + speed * 4.5), TAU)
	var bounce := absf(sin(phase)) * (0.045 if item == Item.SQUIRREL else 0.026) * stride
	var pitch := sin(phase) * 0.09 * stride
	var look := sin(clock_sec * 1.4 + seed) * 0.11 * (1.0 - stride)
	species_root.position = _rest_pos[species_root] + Vector3(0.0, bounce, 0.0)
	species_root.rotation = _rest_rot[species_root] + Vector3(pitch, look, 0.0)


func _remember(node: Node3D) -> void:
	_rest_pos[node] = node.position
	_rest_rot[node] = node.rotation
	_rest_scale[node] = node.scale


static func _append_if_valid(list: Array[Node3D], node: Node) -> void:
	if node is Node3D:
		list.append(node as Node3D)
