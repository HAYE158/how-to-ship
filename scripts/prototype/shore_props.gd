extends Node3D

const CrabSpit := preload("res://assets/营地/crab_spit.gd")
const Cast := preload("res://scripts/prototype/fishing_line.gd")
const Fishing := preload("res://scripts/prototype/fishing_phases.gd")
const MeleePractice := preload("res://scripts/prototype/melee_practice.gd")
const WaterZones := preload("res://scripts/prototype/shore_water_zones.gd")
const WaterZone := preload("res://assets/水/water_zone.gd")
const CampDefs := preload("res://scripts/prototype/camp_defs.gd")
const RABBIT_SCENE := preload("res://assets/动物/white_rabbit.tscn")
const PISTOL_SCENE := preload("res://assets/道具/pistol.tscn")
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
var _camp_node: Node3D
var _level1_hut: Node3D
var _hut_lantern: OmniLight3D
var _hut_smoke_root: Node3D
var _hut_tween: Tween
var _pistol_light: OmniLight3D
var _pistol_display: Node3D
var _rabbit_guide_model: Node3D
var _rabbit_guide_base_y := 0.0
var _boss_altar_glow: StandardMaterial3D
var _camp_level_visual := 0
var _camp_seat_marker: Marker3D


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
	_camp_node = camp
	_build_camp_stations(space, camp, layout)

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
	if _rabbit_guide_model != null:
		_rabbit_guide_model.position.y = _rabbit_guide_base_y + 0.018 * sin(wave_time * 2.4)
		_rabbit_guide_model.rotation.y = 0.10 * sin(wave_time * 1.1)
	if _pistol_display != null and _camp_level_visual >= 1:
		_pistol_display.rotation.y = fposmod(_pistol_display.rotation.y + delta * 0.9, TAU)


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


func ground_point(space: PhysicsDirectSpaceState3D, point: Vector3, fallback_y: float) -> Vector3:
	if space == null:
		return Vector3(point.x, fallback_y, point.z)
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(point.x, fallback_y + 6.0, point.z),
		Vector3(point.x, fallback_y - 6.0, point.z),
		1
	)
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		var hp: Vector3 = hit["position"]
		return hp
	return Vector3(point.x, fallback_y, point.z)


func camp_seat_world_position() -> Vector3:
	return _camp_seat_marker.global_position if _camp_seat_marker != null else _camp_node.global_position


func camp_world_position() -> Vector3:
	return _camp_node.global_position if _camp_node != null else Vector3.ZERO


func safe_camp_evict_position(space: PhysicsDirectSpaceState3D, slot_index: int) -> Vector3:
	var base := camp_world_position()
	var angle := -0.45 + float(slot_index % 4) * 0.42
	var radial := Vector3(cos(angle), 0.0, sin(angle)) * (CampDefs.EVICT_RADIUS + 1.15)
	var candidate := base + radial
	var grounded := ground_point(space, candidate, base.y)
	return grounded + Vector3.UP * 0.08


func update_camp_visuals(camp_level: int, boss_state: int, animate := false) -> void:
	_camp_level_visual = camp_level
	var lv1 := camp_level >= 1
	if _camp_node != null:
		var camp_sign := _camp_node.get_node_or_null("Sign") as Label3D
		if camp_sign != null:
			camp_sign.text = "简易厨房 · 烤蟹 [1级]" if lv1 else "篝火 · 烤蟹"
	if targets.has(&"camp_upgrade"):
		var usign := targets[&"camp_upgrade"].get_node("Sign") as Label3D
		usign.text = "营地已升至 1 级" if lv1 else "升营桩 · 0→1 级"
		usign.modulate = Color("#9ce8d3") if lv1 else Color("#ffd58c")
	if targets.has(&"pistol_crate"):
		var psign := targets[&"pistol_crate"].get_node("Sign") as Label3D
		psign.text = "免费手枪领取" if lv1 else "手枪箱 · 需 1 级"
		psign.modulate = Color("#9ce8d3") if lv1 else Color("#c8dce4")
	if _pistol_light != null:
		_pistol_light.visible = lv1
	if _pistol_display != null:
		_pistol_display.visible = lv1
	if _level1_hut != null:
		if _hut_tween != null and _hut_tween.is_running():
			_hut_tween.kill()
		if not lv1:
			_level1_hut.visible = false
			_level1_hut.position.y = 0.0
			if _hut_lantern != null:
				_hut_lantern.light_energy = 0.0
		elif animate and DisplayServer.get_name() != "headless":
			_level1_hut.visible = true
			_level1_hut.position.y = 4.6
			if _hut_lantern != null:
				_hut_lantern.light_energy = 0.0
			_hut_tween = create_tween()
			_hut_tween.tween_property(_level1_hut, "position:y", 0.0, 1.05) \
				.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			_hut_tween.parallel().tween_callback(_spawn_upgrade_smoke).set_delay(0.45)
			if _hut_lantern != null:
				_hut_tween.tween_property(_hut_lantern, "light_energy", 2.2, 0.7)
		else:
			_level1_hut.visible = true
			_level1_hut.position.y = 0.0
			if _hut_lantern != null:
				_hut_lantern.light_energy = 2.2
	if targets.has(&"boss_summon"):
		var bsign := targets[&"boss_summon"].get_node("Sign") as Label3D
		match boss_state:
			CampDefs.BossState.ACTIVE:
				bsign.text = "蜜獾召唤石 · 挑战中"
				bsign.modulate = Color("#ffae7a")
				if _boss_altar_glow != null:
					_boss_altar_glow.albedo_color = Color("#d95830")
			CampDefs.BossState.FREE_RETRY:
				bsign.text = "蜜獾召唤石 · 免费重试"
				bsign.modulate = Color("#9ce8d3")
				if _boss_altar_glow != null:
					_boss_altar_glow.albedo_color = Color("#9ce8d3")
			_:
				bsign.text = "蜜獾召唤石"
				bsign.modulate = Color("#ffd58c")
				if _boss_altar_glow != null:
					_boss_altar_glow.albedo_color = Color("#ffd58c")


func _build_camp_stations(space: PhysicsDirectSpaceState3D, camp: Node3D, layout: Node3D) -> void:
	var cpos := camp.global_position
	var wood := _matte_mat(Color("#9c744f"), 0.86)
	var walnut := _matte_mat(Color("#523826"), 0.88)
	var slate := _matte_mat(Color("#335461"), 0.85)
	var brass := _matte_mat(Color("#ffd58c"), 0.80)
	var stone := _matte_mat(Color("#8b9294"), 0.88)
	var scarf_mat := _matte_mat(Color("#9ce8d3"), 0.86)
	var band_mat := _matte_mat(Color("#d95830"), 0.86)

	# 1. 升营桩 (camp_upgrade)
	var upgrade_post := _make_station("CampUpgradePost", ground_point(space, cpos + Vector3(-2.3, 0, -1.6), cpos.y),
			"升营桩 · 0→1 级", Color("#ffd58c"), 1.55, 0.95)
	_add_box(upgrade_post, Vector3(0.42, 0.22, 0.42), Vector3(0, 0.11, 0), stone)
	_add_box(upgrade_post, Vector3(0.18, 1.05, 0.18), Vector3(0, 0.62, 0), walnut)
	_add_box(upgrade_post, Vector3(0.56, 0.30, 0.08), Vector3(0, 1.02, 0.08), wood)
	_add_box(upgrade_post, Vector3(0.16, 0.18, 0.16), Vector3(0, 1.24, 0), brass)
	targets[&"camp_upgrade"] = upgrade_post

	# 2. 营地枕木座位 (camp_seat) —— 用于验证占座与升营弹开
	var seat_pos := ground_point(space, cpos + Vector3(1.55, 0, 1.15), cpos.y)
	var seat_node := _make_station("CampLogSeat", seat_pos, "营地枕木 · 坐下", Color("#e6cfa8"), 1.15, 0.45)
	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.20
	log_mesh.bottom_radius = 0.21
	log_mesh.height = 1.45
	log_mesh.radial_segments = 10
	log_mesh.material = walnut
	var log_inst := MeshInstance3D.new()
	log_inst.mesh = log_mesh
	log_inst.position = Vector3(0, 0.20, 0)
	log_inst.rotation = Vector3(0, 0.55, PI * 0.5)
	seat_node.add_child(log_inst)
	_camp_seat_marker = Marker3D.new()
	_camp_seat_marker.name = "SeatPoint"
	_camp_seat_marker.position = Vector3(0, 0.34, 0)
	seat_node.add_child(_camp_seat_marker)
	targets[&"camp_seat"] = seat_node

	# 3. 免费手枪领取箱 (pistol_crate)
	var crate_pos := ground_point(space, cpos + Vector3(-3.9, 0, -0.2), cpos.y)
	var crate := _make_station("PistolClaimCrate", crate_pos, "手枪箱 · 需 1 级", Color("#c8dce4"), 1.45, 0.72)
	_add_box(crate, Vector3(0.76, 0.46, 0.48), Vector3(0, 0.23, 0), slate)
	_add_box(crate, Vector3(0.80, 0.08, 0.52), Vector3(0, 0.49, 0), walnut)
	_add_box(crate, Vector3(0.14, 0.10, 0.04), Vector3(0, 0.42, 0.25), brass)
	_pistol_display = PISTOL_SCENE.instantiate() as Node3D
	_pistol_display.position = Vector3(0, 0.76, 0)
	_pistol_display.scale = Vector3.ONE * 1.15
	_pistol_display.visible = false
	crate.add_child(_pistol_display)
	_pistol_light = OmniLight3D.new()
	_pistol_light.position = Vector3(0, 1.05, 0)
	_pistol_light.light_color = Color("#ffd58c")
	_pistol_light.light_energy = 1.2
	_pistol_light.omni_range = 3.2
	_pistol_light.visible = false
	crate.add_child(_pistol_light)
	targets[&"pistol_crate"] = crate

	# 4. 营地商店货架 (camp_shop)
	var shop_pos := ground_point(space, cpos + Vector3(3.3, 0, 2.3), cpos.y)
	var shop := _make_station("CampShopBoard", shop_pos, "营地商店", Color("#ffd58c"), 1.95, 1.0)
	_add_box(shop, Vector3(1.35, 0.78, 0.58), Vector3(0, 0.39, 0), wood)
	_add_box(shop, Vector3(0.10, 1.45, 0.10), Vector3(-0.60, 0.72, -0.20), walnut)
	_add_box(shop, Vector3(0.10, 1.45, 0.10), Vector3(0.60, 0.72, -0.20), walnut)
	var canopy := _add_box(shop, Vector3(1.52, 0.10, 0.86), Vector3(0, 1.48, 0.02), slate)
	canopy.rotation.x = 0.20
	_add_box(shop, Vector3(0.86, 0.24, 0.06), Vector3(0, 1.24, 0.36), brass)
	shop.look_at(Vector3(cpos.x, shop_pos.y, cpos.z), Vector3.UP)
	targets[&"camp_shop"] = shop

	# 5. 兔子向导 NPC (rabbit_guide) —— 绝对免伤、无 hurtbox、不进入 wildlife 狩猎/掉落池
	var guide_pos := ground_point(space, cpos + Vector3(3.2, 0, -0.55), cpos.y)
	var guide := _make_station("RabbitGuideNPC", guide_pos, "兔子向导 · 安全", Color("#9ce8d3"), 1.38, 0.52)
	guide.set_meta(&"invulnerable_npc", true)
	var rug := CylinderMesh.new()
	rug.top_radius = 0.52
	rug.bottom_radius = 0.56
	rug.height = 0.04
	rug.radial_segments = 14
	rug.material = _matte_mat(Color("#e6cfa8"), 0.90)
	var rug_inst := MeshInstance3D.new()
	rug_inst.mesh = rug
	rug_inst.position = Vector3(0, 0.02, 0)
	guide.add_child(rug_inst)
	var rabbit_holder := Node3D.new()
	rabbit_holder.name = "GuideVisual"
	rabbit_holder.position = Vector3(0, 0.04, 0)
	rabbit_holder.scale = Vector3.ONE * 1.18
	guide.add_child(rabbit_holder)
	var rabbit_inst := RABBIT_SCENE.instantiate() as Node3D
	rabbit_holder.add_child(rabbit_inst)
	# 用薄荷青围巾 + 港湾青灰/红蟹橘小帽与普通野兔明显区分
	var scarf := TorusMesh.new()
	scarf.inner_radius = 0.085
	scarf.outer_radius = 0.125
	scarf.rings = 12
	scarf.ring_segments = 8
	scarf.material = scarf_mat
	var scarf_inst := MeshInstance3D.new()
	scarf_inst.mesh = scarf
	scarf_inst.position = Vector3(0, 0.255, -0.025)
	scarf_inst.rotation.x = 0.25
	rabbit_holder.add_child(scarf_inst)
	var cap_brim := CylinderMesh.new()
	cap_brim.top_radius = 0.125
	cap_brim.bottom_radius = 0.135
	cap_brim.height = 0.022
	cap_brim.radial_segments = 12
	cap_brim.material = slate
	var brim_inst := MeshInstance3D.new()
	brim_inst.mesh = cap_brim
	brim_inst.position = Vector3(0, 0.425, -0.025)
	rabbit_holder.add_child(brim_inst)
	var cap_crown := CylinderMesh.new()
	cap_crown.top_radius = 0.072
	cap_crown.bottom_radius = 0.095
	cap_crown.height = 0.075
	cap_crown.radial_segments = 12
	cap_crown.material = slate
	var crown_inst := MeshInstance3D.new()
	crown_inst.mesh = cap_crown
	crown_inst.position = Vector3(0, 0.468, -0.025)
	rabbit_holder.add_child(crown_inst)
	var cap_band := CylinderMesh.new()
	cap_band.top_radius = 0.098
	cap_band.bottom_radius = 0.098
	cap_band.height = 0.020
	cap_band.radial_segments = 12
	cap_band.material = band_mat
	var band_inst := MeshInstance3D.new()
	band_inst.mesh = cap_band
	band_inst.position = Vector3(0, 0.440, -0.025)
	rabbit_holder.add_child(band_inst)
	guide.look_at(Vector3(cpos.x, guide_pos.y, cpos.z), Vector3.UP)
	_rabbit_guide_model = rabbit_holder
	_rabbit_guide_base_y = rabbit_holder.position.y
	targets[&"rabbit_guide"] = guide

	# 6. Boss 蜜獾召唤石 (boss_summon) —— 置于内陆 BossBadger 遭遇区旁
	var boss_marker := layout.get_node_or_null("WildlifeSpawns/BossBadger") as Node3D
	var bbase := boss_marker.global_position if boss_marker != null else Vector3(9.8, 2.9, -0.5)
	var altar_pos := ground_point(space, bbase + Vector3(2.8, 0, 2.0), bbase.y)
	var altar := _make_station("BossSummonAltar", altar_pos, "蜜獾召唤石", Color("#ffd58c"), 1.85, 0.95)
	_add_box(altar, Vector3(0.95, 0.26, 0.95), Vector3(0, 0.13, 0), stone)
	_add_box(altar, Vector3(0.46, 0.92, 0.34), Vector3(0, 0.68, 0), _matte_mat(Color("#4e5659"), 0.88))
	_boss_altar_glow = _matte_mat(Color("#ffd58c"), 0.80)
	_add_box(altar, Vector3(0.28, 0.24, 0.28), Vector3(0, 1.24, 0), _boss_altar_glow)
	targets[&"boss_summon"] = altar

	# 7. 1 级钓鱼小屋 / 简易厨房灰盒表现（初始隐藏，0→1 升营过场时落下并亮灯起烟）
	_level1_hut = Node3D.new()
	_level1_hut.name = "Level1FishingHut"
	_level1_hut.position = Vector3(0.4, 0.0, 2.65)
	_level1_hut.visible = false
	camp.add_child(_level1_hut)
	_add_box(_level1_hut, Vector3(2.8, 0.18, 1.9), Vector3(0, 0.09, 0), walnut)
	_add_box(_level1_hut, Vector3(2.5, 1.75, 1.55), Vector3(0, 1.02, 0.12), wood)
	var roof_l := _add_box(_level1_hut, Vector3(3.05, 0.14, 1.32), Vector3(0, 2.15, -0.38), slate)
	roof_l.rotation.x = -0.38
	var roof_r := _add_box(_level1_hut, Vector3(3.05, 0.14, 1.32), Vector3(0, 2.15, 0.56), slate)
	roof_r.rotation.x = 0.38
	# 简易厨房延伸台面与烟囱
	_add_box(_level1_hut, Vector3(1.15, 0.82, 0.56), Vector3(-1.82, 0.41, -0.15), wood)
	_add_box(_level1_hut, Vector3(1.22, 0.08, 0.62), Vector3(-1.82, 0.85, -0.15), stone)
	_add_box(_level1_hut, Vector3(0.32, 0.85, 0.32), Vector3(0.88, 2.48, 0.25), stone)
	_add_box(_level1_hut, Vector3(0.58, 0.44, 0.08), Vector3(-0.62, 1.26, -0.66), brass)
	_add_box(_level1_hut, Vector3(0.68, 1.24, 0.08), Vector3(0.45, 0.80, -0.66), walnut)
	_hut_lantern = OmniLight3D.new()
	_hut_lantern.position = Vector3(-0.2, 1.92, -1.05)
	_hut_lantern.light_color = Color("#ffd58c")
	_hut_lantern.light_energy = 0.0
	_hut_lantern.omni_range = 7.5
	_level1_hut.add_child(_hut_lantern)
	_hut_smoke_root = Node3D.new()
	_hut_smoke_root.name = "SmokeRoot"
	_hut_smoke_root.position = Vector3(0.88, 2.95, 0.25)
	_level1_hut.add_child(_hut_smoke_root)


func _spawn_upgrade_smoke() -> void:
	if _hut_smoke_root == null or not is_inside_tree():
		return
	var smoke_offsets := [
		Vector3(-1.1, -2.4, -0.8), Vector3(0.9, -2.4, -0.9),
		Vector3(0.0, 0.0, 0.0), Vector3(0.2, 0.15, -0.1),
	]
	for i in range(smoke_offsets.size()):
		var puff := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.32 if i < 2 else 0.18
		sm.height = sm.radius * 2.0
		sm.radial_segments = 8
		sm.rings = 4
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.92, 0.90, 0.84, 0.68)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.95
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.material = mat
		puff.mesh = sm
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.position = smoke_offsets[i]
		_hut_smoke_root.add_child(puff)
		var tw := puff.create_tween()
		tw.tween_property(puff, "position:y", puff.position.y + (1.3 if i < 2 else 1.8), 1.45)
		tw.parallel().tween_property(puff, "scale", Vector3.ONE * 2.1, 1.45)
		tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 1.45)
		tw.tween_callback(puff.queue_free)


func _make_station(node_name: String, world_pos: Vector3, label_text: String,
		color: Color, sign_y: float, aim_y: float) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	add_child(node)
	node.global_position = world_pos
	var sign_lbl := Label3D.new()
	sign_lbl.name = "Sign"
	sign_lbl.text = label_text
	sign_lbl.position = Vector3(0, sign_y, 0)
	sign_lbl.pixel_size = 0.004
	sign_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_lbl.modulate = color
	sign_lbl.font_size = 40
	sign_lbl.outline_size = 6
	node.add_child(sign_lbl)
	var aim := Marker3D.new()
	aim.name = "AimPoint"
	aim.position = Vector3(0, aim_y, 0)
	node.add_child(aim)
	return node


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.position = pos
	parent.add_child(inst)
	return inst


func _matte_mat(color: Color, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = 0.0
	mat.metallic_specular = 0.25
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	return mat
