extends RefCounted
## T-35 枪械基础参数配置与有效数值组合（Design §4.6 / §4.7 / §5）。
## 组合顺序：基础值 -> 熟练度手感层（不加面板伤害）-> 改件 stat/drawback -> 上下限 clamp。

const UpgradeDefs := preload("res://scripts/prototype/weapon_upgrade_defs.gd")

enum FireMode { SEMI, AUTO, BOLT }
enum AmmoReserveMode { INFINITE_RESERVE_MAG }

const TEST_DAMAGE := 10.0


class FirearmDef extends RefCounted:
	var weapon_id: StringName = &""
	var fire_mode: int = FireMode.SEMI
	var base_damage: float = 22.0
	var headshot_mult: float = 2.0
	var test_damage_override: bool = false
	var fire_rate: float = 4.5
	var mag_size: int = 12
	var reload_sec: float = 1.35
	var effective_range: float = 35.0
	var min_falloff_ratio: float = 0.70
	var base_spread_deg: float = 0.15
	var hip_spread_deg: float = 0.15
	var move_spread_deg: float = 1.80
	var counter_strafe_recover_sec: float = 0.12
	var recoil_pitch_curve: PackedFloat32Array = PackedFloat32Array([0.65])
	var recoil_yaw_range: PackedFloat32Array = PackedFloat32Array([0.15])
	var max_recoil_deg: float = 2.40
	var recoil_reset_sec: float = 0.22
	var ads_zoom_levels: PackedFloat32Array = PackedFloat32Array([1.08])
	var ads_spread_mult: float = 0.90
	var instant_scope_window_sec: float = 0.0
	var ammo_reserve_mode: int = AmmoReserveMode.INFINITE_RESERVE_MAG

	func duplicate_def() -> FirearmDef:
		var copy := FirearmDef.new()
		copy.weapon_id = weapon_id
		copy.fire_mode = fire_mode
		copy.base_damage = base_damage
		copy.headshot_mult = headshot_mult
		copy.test_damage_override = test_damage_override
		copy.fire_rate = fire_rate
		copy.mag_size = mag_size
		copy.reload_sec = reload_sec
		copy.effective_range = effective_range
		copy.min_falloff_ratio = min_falloff_ratio
		copy.base_spread_deg = base_spread_deg
		copy.hip_spread_deg = hip_spread_deg
		copy.move_spread_deg = move_spread_deg
		copy.counter_strafe_recover_sec = counter_strafe_recover_sec
		copy.recoil_pitch_curve = recoil_pitch_curve.duplicate()
		copy.recoil_yaw_range = recoil_yaw_range.duplicate()
		copy.max_recoil_deg = max_recoil_deg
		copy.recoil_reset_sec = recoil_reset_sec
		copy.ads_zoom_levels = ads_zoom_levels.duplicate()
		copy.ads_spread_mult = ads_spread_mult
		copy.instant_scope_window_sec = instant_scope_window_sec
		copy.ammo_reserve_mode = ammo_reserve_mode
		return copy

	func shot_interval_sec() -> float:
		return 1.0 / maxf(fire_rate, 0.05)

	func pitch_kick_for_shot(burst_index: int) -> float:
		if recoil_pitch_curve.is_empty():
			return 0.5
		return recoil_pitch_curve[mini(maxi(burst_index, 0), recoil_pitch_curve.size() - 1)]

	func yaw_range_for_shot(burst_index: int) -> float:
		if recoil_yaw_range.is_empty():
			return 0.1
		return recoil_yaw_range[mini(maxi(burst_index, 0), recoil_yaw_range.size() - 1)]


static var _base_cache: Dictionary[StringName, FirearmDef] = {}


static func is_firearm_key(weapon_id: StringName) -> bool:
	return weapon_id in [&"pistol", &"rifle", &"sniper"]


static func base_def(weapon_id: StringName) -> FirearmDef:
	if _base_cache.is_empty():
		_init_base_defs()
	var def: FirearmDef = _base_cache.get(weapon_id)
	return def.duplicate_def() if def != null else null


static func resolve_effective(
	weapon_id: StringName,
	mod_def: UpgradeDefs.WeaponModDef = null,
	mastery_rank: int = 0,
	use_test_damage: bool = false
) -> FirearmDef:
	var eff := base_def(weapon_id)
	if eff == null:
		return null
	eff.test_damage_override = use_test_damage

	# 1. 熟练度手感层（只改手感项，不加 base_damage）
	var clamped_rank := clampi(mastery_rank, 0, 3)
	if clamped_rank > 0:
		var handling_bonus := 1.0 - 0.04 * float(clamped_rank)
		eff.base_spread_deg *= handling_bonus
		eff.counter_strafe_recover_sec *= handling_bonus
		eff.recoil_reset_sec *= handling_bonus
		eff.reload_sec *= 1.0 - 0.03 * float(clamped_rank)

	# 2. 改件 stat_deltas 与 drawback_deltas
	if mod_def != null and mod_def.is_valid() and mod_def.applies_to(weapon_id):
		_apply_delta_dict(eff, mod_def.stat_deltas)
		_apply_delta_dict(eff, mod_def.drawback_deltas)

	# 3. 上下限安全 clamp
	eff.base_damage = clampf(eff.base_damage, 1.0, 400.0)
	eff.headshot_mult = clampf(eff.headshot_mult, 1.0, 4.0)
	eff.fire_rate = clampf(eff.fire_rate, 0.25, 18.0)
	eff.mag_size = clampi(eff.mag_size, 1, 100)
	eff.reload_sec = clampf(eff.reload_sec, 0.45, 5.0)
	eff.base_spread_deg = clampf(eff.base_spread_deg, 0.01, 2.5)
	eff.hip_spread_deg = clampf(eff.hip_spread_deg, eff.base_spread_deg, 10.0)
	eff.move_spread_deg = clampf(eff.move_spread_deg, eff.base_spread_deg, 12.0)
	eff.counter_strafe_recover_sec = clampf(eff.counter_strafe_recover_sec, 0.06, 0.45)
	eff.max_recoil_deg = clampf(eff.max_recoil_deg, 0.5, 6.0)
	eff.recoil_reset_sec = clampf(eff.recoil_reset_sec, 0.10, 1.2)
	return eff


static func _apply_delta_dict(eff: FirearmDef, deltas: Dictionary) -> void:
	for key in deltas:
		var val := float(deltas[key])
		match String(key):
			"base_damage_mult":
				eff.base_damage *= (1.0 + val)
			"headshot_mult_add":
				eff.headshot_mult += val
			"fire_rate_mult":
				eff.fire_rate *= (1.0 + val)
			"mag_size_mult":
				eff.mag_size = maxi(1, roundi(float(eff.mag_size) * (1.0 + val)))
			"mag_size_add":
				eff.mag_size = maxi(1, eff.mag_size + roundi(val))
			"reload_sec_mult":
				eff.reload_sec *= (1.0 + val)
			"hip_spread_mult":
				eff.hip_spread_deg *= (1.0 + val)
			"recoil_pitch_mult":
				for i in range(eff.recoil_pitch_curve.size()):
					eff.recoil_pitch_curve[i] = maxf(0.05, eff.recoil_pitch_curve[i] * (1.0 + val))
			"recoil_yaw_mult":
				for i in range(eff.recoil_yaw_range.size()):
					eff.recoil_yaw_range[i] = maxf(0.01, eff.recoil_yaw_range[i] * (1.0 + val))


static func _init_base_defs() -> void:
	var pistol := FirearmDef.new()
	pistol.weapon_id = &"pistol"
	pistol.fire_mode = FireMode.SEMI
	pistol.base_damage = 22.0
	pistol.headshot_mult = 2.0
	pistol.fire_rate = 4.5
	pistol.mag_size = 12
	pistol.reload_sec = 1.35
	pistol.effective_range = 35.0
	pistol.min_falloff_ratio = 0.70
	pistol.base_spread_deg = 0.15
	pistol.hip_spread_deg = 0.15
	pistol.move_spread_deg = 1.80
	pistol.counter_strafe_recover_sec = 0.12
	pistol.recoil_pitch_curve = PackedFloat32Array([0.65])
	pistol.recoil_yaw_range = PackedFloat32Array([0.15])
	pistol.max_recoil_deg = 2.40
	pistol.recoil_reset_sec = 0.22
	pistol.ads_zoom_levels = PackedFloat32Array([1.08])
	pistol.ads_spread_mult = 0.90
	pistol.instant_scope_window_sec = 0.0
	_base_cache[&"pistol"] = pistol

	var rifle := FirearmDef.new()
	rifle.weapon_id = &"rifle"
	rifle.fire_mode = FireMode.AUTO
	rifle.base_damage = 28.0
	rifle.headshot_mult = 2.2
	rifle.fire_rate = 9.5
	rifle.mag_size = 25
	rifle.reload_sec = 1.95
	rifle.effective_range = 55.0
	rifle.min_falloff_ratio = 0.75
	rifle.base_spread_deg = 0.08
	rifle.hip_spread_deg = 0.08
	rifle.move_spread_deg = 3.20
	rifle.counter_strafe_recover_sec = 0.16
	rifle.recoil_pitch_curve = PackedFloat32Array([0.45, 0.45, 0.45, 0.60])
	rifle.recoil_yaw_range = PackedFloat32Array([0.10, 0.10, 0.10, 0.35])
	rifle.max_recoil_deg = 3.60
	rifle.recoil_reset_sec = 0.30
	rifle.ads_zoom_levels = PackedFloat32Array([1.20])
	rifle.ads_spread_mult = 0.78
	rifle.instant_scope_window_sec = 0.0
	_base_cache[&"rifle"] = rifle

	var sniper := FirearmDef.new()
	sniper.weapon_id = &"sniper"
	sniper.fire_mode = FireMode.BOLT
	sniper.base_damage = 95.0
	sniper.headshot_mult = 2.5
	sniper.fire_rate = 0.75
	sniper.mag_size = 5
	sniper.reload_sec = 2.50
	sniper.effective_range = 120.0
	sniper.min_falloff_ratio = 0.90
	sniper.base_spread_deg = 0.02
	sniper.hip_spread_deg = 4.50
	sniper.move_spread_deg = 6.50
	sniper.counter_strafe_recover_sec = 0.18
	sniper.recoil_pitch_curve = PackedFloat32Array([2.20])
	sniper.recoil_yaw_range = PackedFloat32Array([0.05])
	sniper.max_recoil_deg = 2.20
	sniper.recoil_reset_sec = 0.45
	sniper.ads_zoom_levels = PackedFloat32Array([2.50, 4.50])
	sniper.ads_spread_mult = 1.0
	sniper.instant_scope_window_sec = 0.25
	_base_cache[&"sniper"] = sniper
