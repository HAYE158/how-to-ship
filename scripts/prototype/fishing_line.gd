extends Node3D

const Fishing := preload("res://scripts/prototype/fishing_phases.gd")
const FLOATER := preload("res://assets/道具/fishing_bobber.tscn")
const Items := preload("res://scripts/prototype/shore_items.gd")
const RIPPLE := preload("res://assets/水/fishing_ripple.gdshader")
const SEGMENTS := 28
const STEP := 1.0 / 90.0

var actor: Player
var phase := Fishing.IDLE
var bobber: Node3D
var _line := ImmediateMesh.new()
var _line_material := StandardMaterial3D.new()
var _points := PackedVector3Array()
var _previous := PackedVector3Array()
var _started := 0
var _duration := 0.0
var _reset_line := true
var _setup_flight := false
var _release_offset := Vector3.ZERO
var _aim := Vector3.FORWARD
var _trajectory: Dictionary = {}
var _reel_start := Vector3.ZERO
var _splash := Vector3.ZERO
var _splash_started := -1000
var _remainder := 0.0
var _ripple: MeshInstance3D
var _ripple_material := ShaderMaterial.new()
var _hooked_model: Node3D


func _ready() -> void:
	var line_model := MeshInstance3D.new()
	line_model.mesh = _line
	line_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line_material.albedo_color = Color("#e1dfbb")
	add_child(line_model)
	bobber = FLOATER.instantiate() as Node3D
	add_child(bobber)
	bobber.hide()
	_points.resize(SEGMENTS + 1)
	_previous.resize(SEGMENTS + 1)

	_ripple = MeshInstance3D.new()
	_ripple.mesh = PlaneMesh.new()
	_ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ripple_material.shader = RIPPLE
	_ripple.material_override = _ripple_material
	add_child(_ripple)
	_ripple.hide()


func set_phase(player: Player, state: Dictionary) -> void:
	var next: int = state.get("fishing", Fishing.IDLE)
	if player == null:
		next = Fishing.IDLE
	if actor == player and phase == next:
		return
	var previous_phase := phase
	if actor != player:
		_reset_line = true
		_splash_started = -1000
	actor = player
	phase = next
	_aim = state.get("aim", Vector3.FORWARD)
	_trajectory = state.get("trajectory", {})
	_started = Time.get_ticks_msec() - int(state.get("phase_ms", 0))
	_duration = int(state.get("phase_duration_ms", Fishing.duration(phase))) * 0.001
	if _hooked_model != null:
		_hooked_model.hide()
		_hooked_model.queue_free()
		_hooked_model = null
	match phase:
		Fishing.FLIGHT:
			_setup_flight = true
			_reset_line = true
		Fishing.WAITING, Fishing.BITE:
			if previous_phase == Fishing.FLIGHT or previous_phase == Fishing.WAITING:
				_splash = to_local(_trajectory["landing"]) if previous_phase == Fishing.FLIGHT else bobber.position
				_splash_started = _started
		Fishing.REELING, Fishing.MISSED:
			_reel_start = bobber.position if bobber.visible else to_local(_trajectory["landing"])
			if phase == Fishing.REELING:
				var item: int = state.get("hooked_item", Items.Id.EMPTY)
				var model_scene := Items.scene_for(item)
				if model_scene != null:
					_hooked_model = model_scene.instantiate() as Node3D
					add_child(_hooked_model)
					var size := Items.model_bounds(_hooked_model, self).get_longest_axis_size()
					_hooked_model.scale *= 0.27 / maxf(size, 0.01)
					Items.tint_fish(_hooked_model, item)
		Fishing.IDLE, Fishing.WINDUP:
			_line.clear_surfaces()
			bobber.hide()
			_ripple.hide()
			_splash_started = -1000
			_reset_line = true


func update_effect(delta: float, water: Node3D) -> void:
	var now := Time.get_ticks_msec()
	var elapsed := maxf((now - _started) * 0.001, 0.0)
	var duration := _duration
	if phase == Fishing.FLIGHT:
		duration = _trajectory["seconds"]
	var progress := clampf(elapsed / duration, 0.0, 1.0) if duration > 0.0 else 0.0
	if not is_instance_valid(actor):
		return
	var pull := _bite_pull(elapsed) if phase == Fishing.BITE else 0.0
	var tip := to_local(actor.fishing_pose(phase, progress, actor.global_position + 10.0 * _aim, pull))
	if phase == Fishing.IDLE or phase == Fishing.WINDUP:
		return

	var water_time: float = water.wave_time
	var anchor := to_local(_trajectory["landing"])
	var orientation := Vector3.ZERO
	match phase:
		Fishing.FLIGHT:
			var origin := to_local(_trajectory["origin"])
			if _setup_flight:
				_setup_flight = false
				_release_offset = to_local(actor.fishing_release_point()) - origin
			var time := progress * duration
			var position := Fishing.position_at(origin, _trajectory["velocity"], time)
			position += _release_offset * (1.0 - smoothstep(0.0, 0.42, progress))
			if _trajectory["impact"] == Fishing.HIT_WATER:
				var wave: Vector3 = water.sample_wave(anchor, water_time)
				position.y += (wave.x + 0.025 - anchor.y) * smoothstep(0.61, 1.0, progress)
			bobber.position = position
			bobber.quaternion = Quaternion(Vector3.UP, (_trajectory["velocity"] as Vector3).normalized())
			orientation = bobber.rotation * (1.0 - progress)
		Fishing.WAITING, Fishing.BITE:
			var settle := smoothstep(0.0, 0.48, elapsed) if phase == Fishing.WAITING else 1.0
			var drift := Vector3(0.065 * sin(water_time * 2.4), 0.0,
					0.095 * cos(water_time * 1.6 + anchor.z))
			var flat_aim := Vector3(_aim.x, 0, _aim.z).normalized()
			var position := anchor + drift * settle + flat_aim * (0.27 * pull)
			var wave: Vector3 = water.sample_wave(position, water_time)
			position.y = wave.x + 0.025 - 0.28 * pull
			bobber.position = position
			orientation = Vector3(-wave.z - 0.22 * pull, 0.0, wave.y + 0.37 * pull)
		Fishing.ON_GROUND:
			bobber.position = anchor
			var on_slope := Basis(Quaternion(Vector3.UP, _trajectory["normal"]))
			orientation = (on_slope * Basis(Vector3.FORWARD, PI * 0.44)).get_euler()
		Fishing.REELING, Fishing.MISSED:
			var retract := pow(progress, 0.76)
			var pocket := tip - Vector3.UP * 0.16
			bobber.position = _reel_start.lerp(pocket, retract)
			bobber.position.y += sin(retract * PI) * (0.72 if phase == Fishing.REELING else 0.38)
			orientation.z += sin(progress * TAU * 2.0) * (1.0 - progress)
	bobber.rotation = orientation
	bobber.show()
	if _hooked_model != null:
		_hooked_model.position = bobber.position + Vector3(
				0.06 * sin(elapsed * 18.0), -0.19, 0.036 * cos(elapsed * 17.0))
		_hooked_model.rotation = Vector3(-0.47, elapsed * 3.1, sin(elapsed * 12.0) * 0.31)
	var eyelet := bobber.position + bobber.basis.y * 0.08
	if phase == Fishing.FLIGHT:
		_shape_flight_line(tip, eyelet, progress)
	else:
		_solve_line(tip, eyelet, delta, progress, pull)
	_draw_line()
	_update_ripple(water, now)


func _bite_pull(elapsed: float) -> float:
	# 前两下短促下顿，随后渔获持续拖线。
	var first := exp(-pow((elapsed - 0.16) / 0.11, 2.0))
	var second := exp(-pow((elapsed - 0.48) / 0.14, 2.0))
	var tug := smoothstep(0.5, 0.83, elapsed) * (0.59 + 0.25 * sin(elapsed * 15.0))
	return minf(first * 0.89 + second * 0.82 + tug, 1.0)


func _shape_flight_line(start: Vector3, end: Vector3, progress: float) -> void:
	# 渔线在空中沿视野清晰的抛物线展开，入水或落地前收平。
	var chord := end - start
	var direction := chord.normalized()
	var up := Vector3.UP.slide(direction).normalized()
	var height := minf(chord.length() * 0.19, 1.10)
	height *= smoothstep(0.0, 0.32, progress) * (1.0 - smoothstep(0.57, 1.0, progress))
	for index in range(SEGMENTS + 1):
		var t := float(index) / SEGMENTS
		_points[index] = start.lerp(end, t) + up * (4.0 * t * (1.0 - t) * height)
		_previous[index] = _points[index]
	_reset_line = false
	_remainder = 0.0


func _solve_line(start: Vector3, end: Vector3, delta: float, progress: float, pull: float) -> void:
	if _reset_line:
		_reset_line = false
		_remainder = STEP
		for index in range(SEGMENTS + 1):
			_points[index] = start.lerp(end, float(index) / SEGMENTS)
			_previous[index] = _points[index]
	var slack := 0.32
	if phase == Fishing.REELING or phase == Fishing.MISSED:
		slack = 0.24 * (1.0 - progress)
	else:
		slack *= 1.0 - 0.86 * pull
	var target_length := (start.distance_to(end) * 1.012 + slack) / SEGMENTS
	_remainder = minf(_remainder + delta, STEP * 5.0)
	while _remainder >= STEP:
		_remainder -= STEP
		for index in range(1, SEGMENTS):
			var current := _points[index]
			_points[index] += (current - _previous[index]) * 0.96 + Fishing.GRAVITY * 0.58 * STEP * STEP
			_previous[index] = current
		for iteration in range(7):
			_points[0] = start
			_points[SEGMENTS] = end
			for index in range(SEGMENTS):
				var span := _points[index + 1] - _points[index]
				var length := span.length()
				if length <= target_length:
					continue
				var correction := span * ((length - target_length) / length)
				if index == 0:
					_points[index + 1] -= correction
				elif index == SEGMENTS - 1:
					_points[index] += correction
				else:
					_points[index] += correction * 0.5
					_points[index + 1] -= correction * 0.5
	_points[0] = start
	_points[SEGMENTS] = end
	# 放线时保留侧向惯性；纵向按已放出的线长展开，避免快收时鱼线反卷到竿后。
	var axis := start.direction_to(end)
	if axis.is_zero_approx():
		return
	var limit := 0.22
	if phase == Fishing.REELING or phase == Fishing.MISSED:
		limit = 0.12 * (1.0 - progress)
	for index in range(1, SEGMENTS):
		var fraction := float(index) / SEGMENTS
		var chord := start.lerp(end, fraction)
		var drift := (_points[index] - chord).slide(axis)
		var span := limit * sin(fraction * PI)
		var corrected := chord + drift.limit_length(span)
		_previous[index] += corrected - _points[index]
		_points[index] = corrected


func _draw_line() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := to_local(camera.global_position)
	_line.clear_surfaces()
	_line.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _line_material)
	for index in range(SEGMENTS + 1):
		var p := _points[index]
		var tangent := _points[mini(index + 1, SEGMENTS)] - _points[maxi(index - 1, 0)]
		var side := tangent.cross(eye - p).normalized() * 0.005
		_line.surface_add_vertex(p - side)
		_line.surface_add_vertex(p + side)
	_line.surface_end()


func _update_ripple(water: Node3D, now: int) -> void:
	var age := float(now - _splash_started) * 0.001
	_ripple.visible = age < 0.83
	if not _ripple.visible:
		return
	_ripple.position = _splash
	var wave: Vector3 = water.sample_wave(_splash, water.wave_time)
	_ripple.position.y = wave.x + 0.026
	_ripple.rotation = Vector3(-wave.z, 0.0, wave.y)
	_ripple_material.set_shader_parameter("progress", age / 0.83)
