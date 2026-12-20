extends RefCounted

const Items := preload("res://scripts/prototype/shore_items.gd")
const ATTACK_HEIGHT := 1.47
const LOW_ATTACK_HEIGHT := 0.74
const LOWERING_SLOPE := 0.28
const LEAN_REACH := 0.89
const TEST_DAMAGE := 10
const STAB_TIME := 0.46
const SWING_TIME := 0.72
const SWING_WINDUP_END := 0.30
const SWING_CONTACT := 0.50
const SWING_FOLLOW_END := 0.68
const KNIFE_READY_AXIS := Vector3(-0.24, 0.66, -0.71)
const CLUB_READY_AXIS := Vector3(0.30, 0.65, -0.70)
const KNIFE_ROLL := 151.0 * PI / 180.0


static func duration(item: StringName) -> float:
	return SWING_TIME if Items.is_long_weapon(item) else STAB_TIME


static func hit_window(item: StringName) -> Vector2:
	return Vector2(0.40, 0.59) if Items.is_long_weapon(item) else Vector2(0.24, 0.44)


static func origin(feet: Vector3, aim: Vector3) -> Vector3:
	var horizontal := maxf(Vector2(aim.x, aim.z).length(), 0.001)
	var lower := minf(aim.y / horizontal + LOWERING_SLOPE, 0.0) * LEAN_REACH
	return feet + Vector3.UP * maxf(ATTACK_HEIGHT + lower, LOW_ATTACK_HEIGHT)


static func aim_at(feet: Vector3, point: Vector3) -> Vector3:
	var delta := point - feet
	var horizontal := maxf(Vector2(delta.x, delta.z).length(), 0.001)
	var slope := (delta.y - ATTACK_HEIGHT) / horizontal
	if slope < -LOWERING_SLOPE:
		# 向下够低矮目标时降低起手点，同时保持刀棍轨迹指向准星所选的位置。
		slope = (delta.y - ATTACK_HEIGHT - LEAN_REACH * LOWERING_SLOPE) / (horizontal + LEAN_REACH)
		if ATTACK_HEIGHT + LEAN_REACH * (slope + LOWERING_SLOPE) < LOW_ATTACK_HEIGHT:
			slope = (delta.y - LOW_ATTACK_HEIGHT) / horizontal
	return Vector3(delta.x, slope * horizontal, delta.z).normalized()


static func world_pose(item: StringName, feet: Vector3, aim: Vector3, progress: float) -> Transform3D:
	var up := Vector3.UP if absf(aim.y) < 0.98 else Vector3.BACK
	var frame := Transform3D(Basis.looking_at(aim, up), origin(feet, aim))
	if item == &"tide_claw":
		var arc := smoothstep(.23,.68,progress)
		var angle := lerpf(-1.14,1.18,arc)
		var axis := Vector3.FORWARD.rotated(Vector3.UP,angle)
		var grip := Vector3(.12,-.18,0.)+axis*.64
		return frame*Transform3D(weapon_basis(axis+Vector3.UP*.11,1.33),grip)
	return frame * _swing(progress) if Items.is_long_weapon(item) else frame * _stab(progress)


## 第一人称挥击时的轻微镜头俯仰/滚转跟随（弧度），仅用于表现，不改变准星与判定方向。
static func camera_kick(item: StringName, progress: float) -> Vector3:
	var p := clampf(progress, 0.0, 1.0)
	if Items.is_long_weapon(item):
		# 过肩蓄力微仰 + 下砸瞬间果断前压与轻滚转 + 收招平滑回正
		var wind := smoothstep(0.0, SWING_WINDUP_END, p) * (1.0 - smoothstep(SWING_WINDUP_END, SWING_CONTACT, p))
		var slam := smoothstep(SWING_WINDUP_END, SWING_CONTACT, p) * (1.0 - smoothstep(SWING_CONTACT, 0.88, p))
		var pitch := 0.026 * wind - 0.044 * slam
		var yaw := -0.014 * wind + 0.022 * slam
		var roll := -0.018 * wind + 0.026 * slam
		return Vector3(pitch, yaw, roll)
	# 刀类快刺：轻蓄微收 + 刺出瞬间小幅前探与轻挑
	var draw := smoothstep(0.0, 0.18, p) * (1.0 - smoothstep(0.18, 0.34, p))
	var thrust := smoothstep(0.16, 0.34, p) * (1.0 - smoothstep(0.36, 0.78, p))
	return Vector3(-0.008 * draw + 0.016 * thrust, 0.010 * thrust, 0.012 * thrust)


## 武器模型都以本地 +Y 指向刀尖或棍头。
static func weapon_basis(axis: Vector3, roll: float = 0.0) -> Basis:
	var up := axis.normalized()
	var right := (Vector3.RIGHT - up * up.x).normalized()
	return Basis(right, up, right.cross(up)).rotated(up, roll)


static func ready_basis(long_weapon: bool) -> Basis:
	return weapon_basis(CLUB_READY_AXIS) if long_weapon else weapon_basis(KNIFE_READY_AXIS, KNIFE_ROLL)


static func damage_span(item: StringName) -> Vector3:
	# 沿模型 +Y 的起点、终点，以及判定半径，单位为米。
	match item:
		&"tide_claw": return Vector3(.12,.63,.17)
		&"wooden_stick": return Vector3(0.23, 0.57, 0.11)
		&"baseball_bat": return Vector3(0.25, 0.65, 0.13)
		&"field_knife": return Vector3(0.08, 0.23, 0.09)
		&"folding_knife", &"butterfly_knife": return Vector3(0.075, 0.18, 0.09)
		_: return Vector3.ZERO


static func hit_areas(space: PhysicsDirectSpaceState3D, item: StringName, pose: Transform3D,
		mask: int) -> Array[Dictionary]:
	var span := damage_span(item)
	var volume := CapsuleShape3D.new()
	volume.radius = span.z
	volume.height = span.y - span.x + 2.0 * span.z
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = volume
	query.transform = pose.translated_local(Vector3(0, (span.x + span.y) * 0.5, 0))
	query.collision_mask = mask
	query.collide_with_bodies = false
	query.collide_with_areas = true
	return space.intersect_shape(query)


static func can_reach(space: PhysicsDirectSpaceState3D, source: Vector3, area: Area3D, actor: RID) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(source, area.global_position, 1, [actor])
	var blocker := space.intersect_ray(ray)
	return blocker.is_empty() or area.get_parent().is_ancestor_of(blocker["collider"])


static func _stab(progress: float) -> Transform3D:
	var wind := smoothstep(0.0, 0.21, progress)
	var reach := smoothstep(0.16, 0.37, progress) * (1.0 - smoothstep(0.43, 0.95, progress))
	var ready := Vector3(0.34, -0.30, -0.34)
	var grip := ready.lerp(Vector3(0.33, -0.25, -0.25), wind * (1.0 - smoothstep(0.40, 0.80, progress)))
	grip = grip.lerp(Vector3(0.055, -0.065, -0.73), reach)
	var shaft := KNIFE_READY_AXIS.lerp(Vector3.FORWARD, reach)
	return Transform3D(weapon_basis(shaft, KNIFE_ROLL), grip)


static func _swing(progress: float) -> Transform3D:
	var wind := smoothstep(0.0, SWING_WINDUP_END, progress)
	var downswing := clampf(inverse_lerp(SWING_WINDUP_END, SWING_CONTACT, progress), 0.0, 1.0)
	var follow := clampf(inverse_lerp(SWING_CONTACT, SWING_FOLLOW_END, progress), 0.0, 1.0)
	# 过肩蓄力后快速砸下，击中后继续向左下收势。
	downswing = pow(downswing, 1.70)
	follow = 1.0 - pow(1.0 - follow, 2.0)
	var recover := smoothstep(0.70, 1.0, progress)
	var ready := Vector3(0.34, -0.30, -0.34)
	var grip := ready.lerp(Vector3(0.46, 0.26, -0.25), wind)
	grip = grip.lerp(Vector3(0.10, -0.14, -0.61), downswing)
	grip = grip.lerp(Vector3(-0.35, -0.56, -0.35), follow).lerp(ready, recover)
	var axis := CLUB_READY_AXIS.normalized().slerp(Vector3(0.56, 0.76, -0.33).normalized(), wind)
	axis = axis.slerp(Vector3(-0.08, -0.10, -1.0).normalized(), downswing)
	axis = axis.slerp(Vector3(-0.67, -0.69, -0.28).normalized(), follow)
	return Transform3D(weapon_basis(axis.slerp(CLUB_READY_AXIS.normalized(), recover)), grip)
