extends SceneTree
## T-38 单人枪械自动化验收脚本：
## 校验三把枪资产/贴图/挂点/正交图标、类 Valorant 散布与急停收敛、后坐封顶与回正、
## 弹匣扣减与空弹拒射、R 换弹与切槽打断不补弹、正式爆头倍率与测试 10 伤开关、T-37 升级接口。

const Items := preload("res://scripts/prototype/shore_items.gd")
const Hotbar := preload("res://scripts/prototype/shore_hotbar.gd")
const FirearmDefs := preload("res://scripts/prototype/firearm_defs.gd")
const FirearmRules := preload("res://scripts/prototype/firearm_rules.gd")
const UpgradeDefs := preload("res://scripts/prototype/weapon_upgrade_defs.gd")
const Item := Items.Id

var _coast: Node3D
var _player: Player
var _angler: Variant
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_assets_and_icons()
	_check_valorant_math()
	_check_upgrade_interfaces()

	var scene := (load("res://assets/水/测试场地.tscn") as PackedScene).instantiate()
	_coast = scene.get_node("Prototype")
	_player = scene.get_node("Player")
	var temp_dir := OS.get_environment("TEMP")
	if temp_dir.is_empty():
		temp_dir = "user://"
	_coast._game_id_path = temp_dir.path_join("ship_firearm_check_%d.cfg" % OS.get_process_id())
	root.add_child(scene)
	current_scene = scene
	await _pause(0.25)
	_coast._hud._game_id_input.text_submitted.emit("枪手测试")
	DirAccess.remove_absolute(_coast._game_id_path)
	_angler = _coast._anglers[1]

	await _check_gameplay_loop()

	print("T38 FIREARM SINGLEPLAYER: ", "PASS" if _failures == 0 else "FAIL")
	quit(int(_failures != 0))


func _check_assets_and_icons() -> void:
	var albedo_img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/道具/firearms_albedo.png"))
	_check(albedo_img != null and albedo_img.get_width() <= 512 and albedo_img.get_height() <= 512
			and not albedo_img.detect_alpha() != Image.ALPHA_NONE,
			"T-34 firearms_albedo.png <= 512x512 and has no alpha")

	var required := {
		Item.PISTOL: ["MuzzleSocket", "GripSocket", "AttachMuzzle", "AttachMag", "AttachOptic", "Slide"],
		Item.RIFLE: ["MuzzleSocket", "GripSocket", "OffhandSocket", "AttachMuzzle", "AttachMag", "AttachOptic"],
		Item.SNIPER: ["MuzzleSocket", "GripSocket", "OffhandSocket", "ScopeCamera", "AttachMuzzle", "AttachMag", "AttachOptic", "BoltHandle"],
	}
	for item_id in required:
		var packed := Items.scene_for(item_id)
		_check(packed != null, "T-34 scene registered for " + Items.LABELS[item_id])
		var inst := packed.instantiate() as Node3D
		var sockets_ok := true
		for sname in required[item_id]:
			if inst.get_node_or_null(sname) == null:
				sockets_ok = false
		var meshes := inst.find_children("*", "MeshInstance3D", true, false)
		var mat_ok := not meshes.is_empty()
		for m: MeshInstance3D in meshes:
			var mat := m.get_active_material(0) as StandardMaterial3D
			if mat == null or mat.albedo_texture == null:
				mat_ok = false
		_check(sockets_ok and mat_ok, "T-34 " + Items.LABELS[item_id] + " has required sockets and albedo texture")
		inst.free()

		var icon: Texture2D = Hotbar.ICONS.get(item_id)
		_check(icon != null and icon.get_width() >= 128 and icon.get_height() >= 128,
				"T-34 ortho icon registered and valid for " + Items.LABELS[item_id])


func _check_valorant_math() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261205

	# 10m 静止首发精度
	for entry in [[&"pistol", false, 0.03], [&"rifle", false, 0.016], [&"sniper", true, 0.005]]:
		var def := FirearmDefs.base_def(entry[0])
		var st := FirearmRules.ShotState.new()
		st.ads_active = entry[1]
		var spread := FirearmRules.current_spread_deg(st, def)
		var max_dev := 0.0
		for _i in range(40):
			var d := FirearmRules.perturbed_direction(Vector3.FORWARD, spread, 0.0, 0.0, rng)
			var hit10 := d * (10.0 / maxf(absf(d.z), 0.001))
			max_dev = maxf(max_dev, Vector2(hit10.x, hit10.y).length())
		_check(max_dev <= float(entry[2]), "T-35 10m stationary first-shot precision for " + str(entry[0]))

	# 步枪前 3 发横向偏移 <= +-0.10°、后坐封顶、停火回正
	var rifle := FirearmDefs.base_def(&"rifle")
	var st := FirearmRules.ShotState.new()
	var first3_ok := true
	for i in range(3):
		var res := FirearmRules.apply_shot(st, rifle, float(i) * 0.11, rng)
		if absf(float(res["yaw_kick_deg"])) > 0.1001:
			first3_ok = false
	_check(first3_ok, "T-35 rifle first 3 shots yaw offset <= +-0.10 deg")

	for i in range(20):
		FirearmRules.apply_shot(st, rifle, 0.4 + float(i) * 0.11, rng)
	_check(st.recoil_pitch_deg <= rifle.max_recoil_deg + 0.001, "T-35 rifle recoil capped at max_recoil_deg")

	for _step in range(35):
		FirearmRules.step_state(st, rifle, 0.0, true, 0.02, 4.0)
	_check(st.recoil_pitch_deg <= 0.01 and st.burst_count == 0, "T-35 rifle recoil resets after cease-fire")

	# 移动散布放大与 0.12-0.18s 急停收敛
	var st_move := FirearmRules.ShotState.new()
	for _s in range(15):
		FirearmRules.step_state(st_move, rifle, 3.0, true, 0.02, 1.0)
	var moving_spread := FirearmRules.current_spread_deg(st_move, rifle)
	_check(moving_spread > 2.5, "T-35 moving expands spread significantly")
	for _s in range(10):
		FirearmRules.step_state(st_move, rifle, 0.1, true, 0.02, 1.5)
	var settled_spread := FirearmRules.current_spread_deg(st_move, rifle)
	_check(settled_spread <= 0.10, "T-35 counter-strafe recovers to stationary accuracy within 0.2s")


func _check_upgrade_interfaces() -> void:
	var mods := UpgradeDefs.sample_mod_defs()
	var all_valid := not mods.is_empty()
	for k in mods:
		if not mods[k].is_valid() or ("price" in mods[k]):
			all_valid = false
	var bad := UpgradeDefs.WeaponModDef.new()
	bad.mod_id = &"invalid_no_drawback"
	bad.weapon_ids = [&"pistol"]
	bad.stat_deltas = {"fire_rate_mult": 0.1}
	_check(all_valid and not bad.is_valid(), "T-37 WeaponModDef enforces non-empty stat+drawback and no price")

	var udefs := UpgradeDefs.default_upgrade_defs()
	_check(udefs[&"pistol"].mod_slot_count == 1 and udefs[&"rifle"].mod_slot_count == 1
			and udefs[&"sniper"].mod_slot_count == 1, "T-37 each firearm has fixed 1 mod slot")

	var pstate := UpgradeDefs.PlayerWeaponState.new()
	var owned: Array[StringName] = [&"extended_mag"]
	_check(pstate.equip_mod(&"pistol", &"extended_mag", owned)
			and pstate.get_equipped_mod(&"pistol") == &"extended_mag",
			"T-37 PlayerWeaponState equips owned mod")
	pstate.unequip_mod(&"pistol")
	_check(pstate.get_equipped_mod(&"pistol") == &"", "T-37 PlayerWeaponState supports unequipping to empty slot")

	var eff_mastery := FirearmDefs.resolve_effective(&"pistol", null, 3, false)
	var eff_mod := FirearmDefs.resolve_effective(&"pistol", mods[&"extended_mag"], 0, false)
	_check(is_equal_approx(eff_mastery.base_damage, 22.0) and eff_mastery.base_spread_deg < 0.15
			and eff_mod.mag_size == 18 and eff_mod.reload_sec > 1.35,
			"T-37 resolve_effective applies mastery handling (no damage) and mod stat+drawback")


func _check_gameplay_loop() -> void:
	# 1. 陈列架拾取三把枪
	for key in [&"pistol", &"rifle", &"sniper"]:
		_check(_coast._props.targets.has(key), "T-36 test scene has weapon stand for " + str(key))
		var stand_pos: Vector3 = _coast._props.targets[key].global_position
		_player.place_on_foot(stand_pos + Vector3(-1.1, 0.03, 0.0))
		await physics_frame
		await physics_frame
		_coast._send_action(key)
		await physics_frame
		_check(_angler.items.has(Items.KEYS.find(key)), "T-36 picked up " + str(key))

	# 2. 切至手枪 -> 射击扣弹 -> 空弹拒射 -> 换弹中途切槽打断不补弹 -> 完整换弹补满
	var pistol_slot: int = _angler.items.find(Item.PISTOL)
	var rifle_slot: int = _angler.items.find(Item.RIFLE)
	var sniper_slot: int = _angler.items.find(Item.SNIPER)
	if _angler.active != pistol_slot:
		_coast._send_action(&"select", pistol_slot)
	await physics_frame
	_check(_angler.selected() == Item.PISTOL, "T-36 selected pistol")

	var dummy1: Variant = _coast._props.practice._dummies[0]
	var head_area := dummy1.root.get_node("HeadHurtbox") as Area3D
	_player.place_on_foot(dummy1.root.global_position + Vector3(3.0, 0.02, 0.0))
	await physics_frame
	var eye := _player.global_position + Vector3.UP * 1.55
	var aim_head := (head_area.global_position - eye).normalized()

	_coast.firearm_test_damage = false
	var fired: bool = _coast._handle_fire_weapon(1, &"pistol", eye, aim_head, false)
	_check(fired and int(_angler.ammo[&"pistol"]) == 11, "T-36 authoritative pistol shot deducts 1 round")

	# 空弹拒射
	_angler.ammo[&"pistol"] = 0
	_angler.fire_ready_at = 0
	var dry_fire: bool = _coast._handle_fire_weapon(1, &"pistol", eye, aim_head, false)
	_check(not dry_fire and int(_angler.ammo[&"pistol"]) == 0, "T-36 empty mag rejects firing")

	# 换弹中途切槽打断不补弹
	_coast._send_action(&"reload")
	await physics_frame
	_check(_angler.reload_weapon == &"pistol", "T-36 R starts reload")
	_coast._send_action(&"select", rifle_slot)
	await physics_frame
	_check(_angler.reload_weapon == &"" and int(_angler.ammo[&"pistol"]) == 0,
			"T-36 switching slot interrupts reload without refilling magazine")

	# 切回手枪并完整换弹
	_coast._send_action(&"select", pistol_slot)
	await physics_frame
	_coast._send_action(&"reload")
	await _pause(1.50)
	_check(_angler.reload_weapon == &"" and int(_angler.ammo[&"pistol"]) == 12,
			"T-36 full reload refills pistol magazine to 12")

	# 3. 狙击枪正式爆头倍率 vs 测试期 10 伤覆盖开关
	_coast._send_action(&"select", sniper_slot)
	await physics_frame
	var sniper_def := FirearmDefs.resolve_effective(&"sniper", null, 0, false)
	_check(FirearmRules.compute_damage(sniper_def, 30.0, true, false) == 238
			and FirearmRules.compute_damage(sniper_def, 30.0, true, true) == 10,
			"T-36 sniper formal headshot=238 and test override=10")

	_coast.firearm_test_damage = true
	var shot_sniper: bool = _coast._handle_fire_weapon(1, &"sniper", eye, aim_head, true)
	_check(shot_sniper and int(_angler.ammo[&"sniper"]) == 4, "T-36 sniper fires with test damage override")
	_coast.firearm_test_damage = false


func _pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(passed: bool, label: String) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	_failures += int(not passed)
