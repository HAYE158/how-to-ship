extends RefCounted
## T-35 类《无畏契约》小偏移后坐力、急停收敛、距离衰减与权威射线判定。

const Defs := preload("res://scripts/prototype/firearm_defs.gd")

const COUNTER_STRAFE_SPEED := 0.6
const MOVE_BLOOM_RATE := 9.0
const MAX_RAY_RANGE := 180.0


class ShotState extends RefCounted:
	var move_penalty: float = 0.0
	var was_moving: bool = false
	var settled_flash_until: float = -1.0
	var recoil_pitch_deg: float = 0.0
	var recoil_yaw_deg: float = 0.0
	var burst_count: int = 0
	var last_shot_sec: float = -10.0
	var ads_active: bool = false
	var ads_entered_sec: float = -10.0
	var ads_zoom_index: int = 0

	func reset() -> void:
		move_penalty = 0.0
		was_moving = false
		settled_flash_until = -1.0
		recoil_pitch_deg = 0.0
		recoil_yaw_deg = 0.0
		burst_count = 0
		last_shot_sec = -10.0
		ads_active = false
		ads_entered_sec = -10.0
		ads_zoom_index = 0


static func step_state(
	state: ShotState,
	def: Defs.FirearmDef,
	planar_speed: float,
	on_floor: bool,
	delta: float,
	now_sec: float
) -> void:
	if def == null or delta <= 0.0:
		return
	var stationary := on_floor and planar_speed < COUNTER_STRAFE_SPEED
	var prev_penalty := state.move_penalty
	if stationary:
		var recover_rate := 1.0 / maxf(def.counter_strafe_recover_sec, 0.02)
		state.move_penalty = maxf(0.0, state.move_penalty - recover_rate * delta)
		if prev_penalty > 0.05 and state.move_penalty <= 0.001 and state.was_moving:
			state.settled_flash_until = now_sec + 0.16
			state.was_moving = false
	else:
		state.was_moving = true
		var target_penalty := 1.0 if not on_floor else clampf(planar_speed / 2.6, 0.45, 1.0)
		state.move_penalty = move_toward(state.move_penalty, target_penalty, MOVE_BLOOM_RATE * delta)

	# 停火后按 recoil_reset_sec 平滑回正
	var idle_after_shot := now_sec - state.last_shot_sec
	var reset_delay := minf(def.shot_interval_sec() * 0.55, 0.12)
	if idle_after_shot >= reset_delay and (state.recoil_pitch_deg > 0.0 or absf(state.recoil_yaw_deg) > 0.0):
		var reset_speed := def.max_recoil_deg / maxf(def.recoil_reset_sec, 0.05)
		state.recoil_pitch_deg = move_toward(state.recoil_pitch_deg, 0.0, reset_speed * delta)
		state.recoil_yaw_deg = move_toward(state.recoil_yaw_deg, 0.0, reset_speed * 1.35 * delta)
		if state.recoil_pitch_deg <= 0.01 and absf(state.recoil_yaw_deg) <= 0.01:
			state.burst_count = 0


static func current_spread_deg(state: ShotState, def: Defs.FirearmDef) -> float:
	if def == null:
		return 0.0
	var still_spread := def.base_spread_deg if state.ads_active else def.hip_spread_deg
	if state.ads_active and def.weapon_id != &"sniper":
		still_spread *= def.ads_spread_mult
	var spread := lerpf(still_spread, def.move_spread_deg, clampf(state.move_penalty, 0.0, 1.0))
	if def.weapon_id != &"sniper":
		# 连发期间附加极温和的动态扩散，保持弹着点紧致可控
		spread += minf(state.recoil_pitch_deg * 0.12, 0.45)
	return spread


static func is_instant_scope(state: ShotState, def: Defs.FirearmDef, now_sec: float) -> bool:
	if def == null or def.instant_scope_window_sec <= 0.0 or not state.ads_active:
		return false
	var elapsed := now_sec - state.ads_entered_sec
	return elapsed >= 0.0 and elapsed <= def.instant_scope_window_sec


static func apply_shot(
	state: ShotState,
	def: Defs.FirearmDef,
	now_sec: float,
	rng: RandomNumberGenerator
) -> Dictionary:
	var spread_deg := current_spread_deg(state, def)
	var pre_pitch := state.recoil_pitch_deg
	var pre_yaw := state.recoil_yaw_deg
	var instant := is_instant_scope(state, def, now_sec)
	var counter_strafed := state.move_penalty <= 0.02

	var idx := state.burst_count
	var pitch_kick := def.pitch_kick_for_shot(idx)
	var yaw_limit := def.yaw_range_for_shot(idx)
	var yaw_kick := rng.randf_range(-yaw_limit, yaw_limit)

	state.recoil_pitch_deg = minf(state.recoil_pitch_deg + pitch_kick, def.max_recoil_deg)
	var yaw_cap := def.max_recoil_deg * 0.35
	state.recoil_yaw_deg = clampf(state.recoil_yaw_deg + yaw_kick, -yaw_cap, yaw_cap)
	state.burst_count += 1
	state.last_shot_sec = now_sec

	return {
		"spread_deg": spread_deg,
		"pre_pitch_deg": pre_pitch,
		"pre_yaw_deg": pre_yaw,
		"pitch_kick_deg": pitch_kick,
		"yaw_kick_deg": yaw_kick,
		"total_pitch_deg": state.recoil_pitch_deg,
		"total_yaw_deg": state.recoil_yaw_deg,
		"instant_scope": instant,
		"counter_strafed": counter_strafed,
	}


static func perturbed_direction(
	aim_dir: Vector3,
	spread_deg: float,
	recoil_pitch_deg: float,
	recoil_yaw_deg: float,
	rng: RandomNumberGenerator
) -> Vector3:
	var forward := aim_dir.normalized()
	if forward.is_zero_approx():
		forward = Vector3.FORWARD
	var ref_up := Vector3.UP if absf(forward.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var right := forward.cross(ref_up).normalized()
	var up := right.cross(forward).normalized()

	var rand_angle := rng.randf_range(0.0, TAU)
	var rand_radius := deg_to_rad(spread_deg) * sqrt(rng.randf())
	var pitch_rad := deg_to_rad(recoil_pitch_deg) + sin(rand_angle) * rand_radius
	var yaw_rad := deg_to_rad(recoil_yaw_deg) + cos(rand_angle) * rand_radius

	return (forward + up * tan(pitch_rad) + right * tan(yaw_rad)).normalized()


static func falloff_ratio(def: Defs.FirearmDef, distance: float) -> float:
	if def == null or distance <= def.effective_range:
		return 1.0
	var over := clampf((distance - def.effective_range) / maxf(def.effective_range, 1.0), 0.0, 1.0)
	return lerpf(1.0, def.min_falloff_ratio, over)


static func compute_damage(
	def: Defs.FirearmDef,
	distance: float,
	is_headshot: bool,
	use_test_damage := false
) -> int:
	if def == null:
		return 0
	if use_test_damage or def.test_damage_override:
		return roundi(Defs.TEST_DAMAGE)
	var dmg := def.base_damage * falloff_ratio(def, distance)
	if is_headshot:
		dmg *= def.headshot_mult
	return maxi(1, roundi(dmg))


static func cast_shot_ray(
	space: PhysicsDirectSpaceState3D,
	origin: Vector3,
	dir: Vector3,
	max_range: float,
	collision_mask: int,
	exclude: Array[RID] = []
) -> Dictionary:
	var end_point := origin + dir.normalized() * clampf(max_range, 1.0, MAX_RAY_RANGE)
	var query := PhysicsRayQueryParameters3D.create(origin, end_point, collision_mask, exclude)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	return space.intersect_ray(query)
