extends SceneTree
## godot --headless --path . --script res://tests/shore_ecology_check.gd

const Items := preload("res://scripts/prototype/shore_items.gd")
const Fishing := preload("res://scripts/prototype/fishing_phases.gd")
const Melee := preload("res://scripts/prototype/melee_attack.gd")
const Item := Items.Id
const SHORE := Vector3(34.5, 1.18, 0.4)
var _coast: Node3D
var _player: Player
var _angler
var _wildlife
var _failures := 0
var _boat_attacks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world := (load("res://assets/水/测试场地.tscn") as PackedScene).instantiate()
	_coast = world.get_node("Prototype")
	_player = world.get_node("Player")
	var temp := OS.get_environment("TEMP")
	if temp.is_empty():
		temp = "user://"
	var profile := temp.path_join("ship_ecology_%d.cfg" % OS.get_process_id())
	_coast._game_id_path = profile
	root.add_child(world)
	current_scene = world
	await _pause(0.3)
	_coast._hud.game_id_submitted.emit("T28验收")
	DirAccess.remove_absolute(profile)
	_angler = _coast._anglers[1]
	_wildlife = _coast._wildlife
	_wildlife.creature_attack.connect(_record_attack)
	_check(not _coast._hud.player_panel._shop.visible, "new island one has no shop bait")
	_check(_wildlife.fox_digest_seconds == 15.0 and _wildlife.are_fox_radii_valid(
			_wildlife.fox_player_alert_radius, _wildlife.fox_prey_perception_radius)
			and not _wildlife.are_fox_radii_valid(8.0, 10.0),
			"T-32 fox default digest is 15s and alert radius exceeds prey radius")
	await _wild_animals()
	await _l21_l22_steering_and_badger()
	await _fox_predation_and_templates()
	await _fish_round_trip()
	print("T28/T33 SINGLEPLAYER: ", "PASS" if _failures == 0 else "FAIL")
	quit(int(_failures > 0))

func _wild_animals() -> void:
	var homes := {}
	var grass := 0
	var beach := 0
	for site in _wildlife._sites:
		_check(site.item not in [Item.CRAB, Item.LOBSTER], "land roster does not include crab or lobster")
		if site.habitat != null:
			homes[site.item] = site.home
			_check(site.habitat.contains(site.home), "wildlife starts inside its polygon")
			if site.habitat.name == &"Grass":
				grass += 1
			else:
				beach += 1
	var shell = _site(Item.SCALLOP_SHELL)
	_check(grass == 5 and beach == 3 and shell.health == 0 and shell.hurtbox == null and shell.token > 0,
			"habitat capacity and shell pickup-only behavior")
	var shell_token: int = shell.token
	_wildlife.claim(shell_token, Time.get_ticks_msec())
	_check(shell.respawn_at > 0 and shell.token == 0, "shell pickup uses region respawn interval")
	_wildlife.tick(shell.respawn_at, 0.0, {}, _coast._canoe)
	_check(shell.token != 0 and shell.token != shell_token and shell.habitat.contains(shell.home),
			"shell respawns once at a valid random point")
	_wildlife.reset()
	_coast._publish()
	var changed := 0
	for site in _wildlife._sites:
		if site.habitat != null:
			changed += int(site.home.distance_to(homes[site.item]) > 0.2)
	_check(changed >= 5, "room reset re-rolls wildlife locations")
	var jelly = _site(Item.JELLYFISH)
	var jelly_start: Vector3 = jelly.root.global_position
	await _pause(0.85)
	_check(jelly_start.distance_to(jelly.root.global_position) > 0.12 and jelly.habitat.contains(jelly.root.global_position),
			"jellyfish drifts slowly inside its beach zone")

	for item in [Item.RABBIT, Item.SQUIRREL]:
		var prey = _site(item)
		prey.root.global_position = Vector3(10.0, 2.9, 5.0)
		var start: Vector3 = prey.root.global_position
		_player.place_on_foot(start - Vector3(1.4, 0, 0))
		await _pause(0.95)
		_check(prey.root.global_position.x > start.x + 0.55, "small animal flees a nearby player")

	var rabbit = _site(Item.RABBIT)
	rabbit.root.global_position = Vector3(10, 2.9, 5)
	_wildlife.snap_facing(rabbit, _wildlife._heading_of(Vector3.RIGHT), true)
	var trunk := Vector3(10.8, 2.9, 5)
	var palms: PackedVector3Array = _wildlife._palms.duplicate()
	_wildlife._palms.append(trunk)
	_player.place_on_foot(Vector3(8.6, 2.9, 5))
	await _pause(1.0)
	_check(absf(rabbit.root.global_position.z - trunk.z) > 0.3
			and rabbit.root.global_position.distance_to(trunk) > 0.38, "rabbit steers around a trunk")
	_wildlife._palms = palms

	var fox = _site(Item.FOX_MEAT)
	fox.root.global_position = Vector3(11, 2.9, 2.0)
	_wildlife.snap_facing(fox, _wildlife._heading_of(Vector3.RIGHT), true)
	var start: Vector3 = fox.root.global_position
	_player.place_on_foot(start + Vector3(1.9, 0.0, 0.0))
	await _pause(0.52)
	_check(fox.aggressor == 0 and fox.root.global_position.is_equal_approx(start), "fox starts neutral")
	_wildlife.damage(_wildlife._sites.find(fox), 1, 1)
	await _pause(0.80)
	_check(fox.aggressor == 1 and fox.root.global_position.x > start.x + 0.6, "nonlethal strike triggers sustained chase")
	_player.place_on_foot(_coast._props.targets[&"camp"].global_position + Vector3.UP * 0.1)
	await _pause(0.24)
	_check(fox.aggressor == 0 and not _wildlife._near_camp(fox.root.global_position), "fox disengages at camp/outside grass")

	var raccoon = _site(Item.RACCOON_MEAT)
	raccoon.root.global_position = Vector3(12.4, 2.9, -7.5)
	raccoon.attack_ready_at = 0
	var food_position: Vector3 = raccoon.root.global_position + Vector3(0.4, 0, 0)
	var token: int = _wildlife.drop_item(Item.RABBIT, -1, Transform3D(Basis.IDENTITY, food_position))
	await _pause(0.2)
	_check(raccoon.stolen_item == Item.RABBIT and not _wildlife._drops.has(token), "raccoon steals the same ground food")
	_wildlife.damage(_wildlife._sites.find(raccoon), 1, 1)
	_check(raccoon.stolen_item == Item.EMPTY and _drops_for(Item.RABBIT).size() == 1,
			"interrupting the raccoon puts exactly one food back")
	var badger = _site(Item.BADGER_MEAT)
	badger.home = Vector3(4.0, 2.9, -3.2)
	badger.root.global_position = badger.home
	badger.attack_ready_at = 0
	var health: int = _angler.health
	_player.place_on_foot(badger.home + Vector3(0.6, 0, 0))
	await _pause(0.25)
	_check(_angler.health < health, "ordinary badger responds inside its territory")


func _l21_l22_steering_and_badger() -> void:
	_wildlife.reset()
	_coast._publish()
	var dt := 1.0 / 60.0

	# 1. L-21 单帧 yaw 跳变 <= turn_rate_max * dt * 1.25 + 180° 原地转身耗时（对照长期优化计划 §2）
	var turn_specs := [
		[Item.RABBIT, "rabbit", 0.45, 0.70],
		[Item.FOX_MEAT, "fox", 0.70, 1.00],
		[Item.RACCOON_MEAT, "raccoon", 0.80, 1.10],
		[Item.BADGER_MEAT, "badger", 1.10, 1.60],
	]
	for spec: Array in turn_specs:
		var item_id: int = spec[0]
		var label: String = spec[1]
		var min_t: float = spec[2]
		var max_t: float = spec[3]
		var s = _site(item_id)
		var cfg: Dictionary = _wildlife.steer_config(item_id, false)
		var max_rate: float = float(cfg["turn_rate_max"])
		_wildlife.snap_facing(s, 0.0, true)
		var max_step_yaw := 0.0
		var elapsed := 0.0
		var turn_time := -1.0
		for _step in range(180):
			var prev_yaw: float = s.root.rotation.y
			_wildlife.steer_toward(s, PI, 0.0, dt)
			elapsed += dt
			var dyaw := absf(angle_difference(prev_yaw, s.root.rotation.y))
			max_step_yaw = maxf(max_step_yaw, dyaw)
			if turn_time < 0.0 and absf(wrapf(PI - s.heading, -PI, PI)) <= 0.09:
				turn_time = elapsed
		var yaw_limit: float = max_rate * dt * 1.25
		print("METRIC L21 turn180 ", label, ": time=", snappedf(turn_time, 0.001),
				"s max_dyaw=", snappedf(max_step_yaw, 0.0001), " limit=", snappedf(yaw_limit, 0.0001))
		_check(max_step_yaw <= yaw_limit + 1e-5,
				"L-21 %s max single-frame yaw <= turn_rate_max * dt * 1.25" % label)
		_check(turn_time >= min_t and turn_time <= max_t,
				"L-21 %s 180-deg turn time (%.3fs) within [%.2f, %.2f]s" % [label, turn_time, min_t, max_t])

	# 2. L-21 起步到 90% 速度耗时（兔 <= 0.2s, 狐 <= 0.3s, 蜜獾 <= 0.5s；游荡与追逃双检）
	var accel_specs := [
		[Item.RABBIT, "rabbit_wander", 0.95, 1.0, 0.20],
		[Item.RABBIT, "rabbit_flee", 2.65, 1.55, 0.20],
		[Item.FOX_MEAT, "fox_wander", 1.08, 1.0, 0.30],
		[Item.FOX_MEAT, "fox_chase", 2.45, 1.35, 0.30],
		[Item.BADGER_MEAT, "badger_wander", 0.85, 1.0, 0.50],
		[Item.BADGER_MEAT, "badger_chase", 1.65, 1.0, 0.50],
	]
	for spec: Array in accel_specs:
		var item_id: int = spec[0]
		var label: String = spec[1]
		var target_spd: float = spec[2]
		var burst: float = spec[3]
		var max_t: float = spec[4]
		var s = _site(item_id)
		_wildlife.snap_facing(s, 0.0, true)
		var elapsed := 0.0
		var reach_90 := -1.0
		for _step in range(90):
			_wildlife.steer_toward(s, 0.0, target_spd, dt, burst)
			elapsed += dt
			if reach_90 < 0.0 and s.speed >= target_spd * 0.90:
				reach_90 = elapsed
				break
		print("METRIC L21 accel90 ", label, ": time=", snappedf(reach_90, 0.001), "s limit=", max_t)
		_check(reach_90 > 0.0 and reach_90 <= max_t + 0.002,
				"L-21 %s accel to 90%% speed (%.3fs) <= %.2fs" % [label, reach_90, max_t])

	# 3. L-21 转向—位移耦合：|delta| > 60° 压低速度/原地转身；|delta| < 20° 满速
	var badger = _site(Item.BADGER_MEAT)
	_wildlife.snap_facing(badger, 0.0, true)
	badger.speed = 1.65
	for _step in range(18):
		_wildlife.steer_toward(badger, deg_to_rad(100.0), 1.65, dt)
	_check(badger.speed < 1.0 and badger.speed > 0.15,
			"L-21 badger slows to arc-turn when |delta| > 60 deg")
	var rab = _site(Item.RABBIT)
	_wildlife.snap_facing(rab, 0.0, true)
	_wildlife.steer_toward(rab, PI, 2.65, dt)
	_check(rab.speed < 0.05, "L-21 rabbit turns in place when |delta| > 60 deg")

	# 4. L-21 绕障 1 秒内 yaw 方向反转 <= 2 次 + 无超限单帧 yaw
	_player.place_on_foot(SHORE)
	rab.root.global_position = Vector3(10.0, 2.9, 5.0)
	_wildlife.snap_facing(rab, _wildlife._heading_of(Vector3.RIGHT), true)
	var trunk := Vector3(10.75, 2.9, 5.0)
	var palms: PackedVector3Array = _wildlife._palms.duplicate()
	_wildlife._palms.append(trunk)
	_player.place_on_foot(Vector3(8.5, 2.9, 5.0))
	var prev_yaw: float = rab.root.rotation.y
	var prev_sign := 0
	var reversals := 0
	var max_live_dyaw := 0.0
	var rab_max_rate: float = float(_wildlife.steer_config(Item.RABBIT, false)["turn_rate_max"])
	for _frame in range(60):
		await physics_frame
		var cur_yaw: float = rab.root.rotation.y
		var dyaw := angle_difference(prev_yaw, cur_yaw)
		max_live_dyaw = maxf(max_live_dyaw, absf(dyaw))
		if absf(dyaw) > 0.008:
			var cur_sign := 1 if dyaw > 0.0 else -1
			if prev_sign != 0 and cur_sign != prev_sign:
				reversals += 1
			prev_sign = cur_sign
		prev_yaw = cur_yaw
	_wildlife._palms = palms
	print("METRIC L21 obstacle_avoid_1s: reversals=", reversals, " max_dyaw=", snappedf(max_live_dyaw, 0.0001))
	_check(reversals <= 2, "L-21 obstacle avoidance yaw reversals in 1s (%d) <= 2" % reversals)
	_check(max_live_dyaw <= rab_max_rate * dt * 1.25 + 1e-4,
			"L-21 live obstacle avoidance single-frame yaw within limit")

	# 5. L-21 动画收步落定（0.15-0.25s 平滑归位，禁止相位冻结）与转身 roll / 头部预转
	var fox = _site(Item.FOX_MEAT)
	fox.animator.reset_pose()
	fox.animator.step(0.016, _wildlife.Motion.CHASE, 2.2, 0.0, 1.0, 0.9, 0.2)
	var fox_roll: float = absf(fox.animator.species_root.rotation.z - fox.animator._rest_rot[fox.animator.species_root].z)
	_check(fox_roll > 0.005 and fox_roll <= 0.12, "L-21 turning torso roll (%.4f rad) <= 0.12 rad" % fox_roll)
	fox.animator.phase = 1.15
	fox.animator.stride = 0.85
	var phase_before_stop: float = fox.animator.phase
	for _s in range(15):
		fox.animator.step(0.016, _wildlife.Motion.IDLE, 0.0, 0.0, 1.5, 0.0, 0.0)
	_check(not is_equal_approx(fox.animator.phase, phase_before_stop) and fox.animator.stride <= 0.02,
			"L-21 stopping settles gait phase instead of freezing mid-step")

	# 6. L-22 蜜獾髋枢轴重组 + 普通 / Boss 专属步态区分
	var boss_badger = null
	for s in _wildlife._sites:
		if s.item == Item.BADGER_MEAT and s.boss:
			boss_badger = s
			break
	_check(badger.animator != null and badger.animator.has_badger_hips()
			and boss_badger != null and boss_badger.animator != null and boss_badger.animator.has_badger_hips(),
			"L-22 honey_badger.tscn has FrontLeft/FrontRight/HindLeft/HindRight hip pivots")
	badger.animator.reset_pose()
	boss_badger.animator.reset_pose()
	for _s in range(18):
		badger.animator.step(0.02, _wildlife.Motion.CHASE, 1.65, 0.0, 2.0, 0.8, 0.1)
		boss_badger.animator.step(0.02, _wildlife.Motion.CHASE, 1.65, 0.0, 2.0, 0.8, 0.1)
	var fl_hip: Node3D = badger.animator._badger_hips[&"FrontLeftHip"]
	var fr_hip: Node3D = badger.animator._badger_hips[&"FrontRightHip"]
	var normal_body: Node3D = badger.animator._badger_body
	var boss_body: Node3D = boss_badger.animator._badger_body
	var badger_head: Node3D = badger.animator._badger_head
	var hip_diff := absf(fl_hip.rotation.x - fr_hip.rotation.x)
	var normal_pitch: float = normal_body.rotation.x - badger.animator._rest_rot[normal_body].x
	var boss_pitch: float = boss_body.rotation.x - boss_badger.animator._rest_rot[boss_body].x
	var head_yaw: float = badger_head.rotation.y - badger.animator._rest_rot[badger_head].y
	print("METRIC L22 badger: hip_diff=", snappedf(hip_diff, 0.001),
			" normal_pitch=", snappedf(normal_pitch, 0.001),
			" boss_pitch=", snappedf(boss_pitch, 0.001),
			" head_preturn=", snappedf(head_yaw, 0.001))
	_check(hip_diff > 0.12, "L-22 badger hip pivots swing legs and paws alternately")
	_check(boss_pitch < normal_pitch - 0.02, "L-22 Boss badger leans forward heavier than ordinary badger")
	_check(head_yaw > 0.06 and head_yaw <= 0.22, "L-22 badger head pre-turns into turn direction")
	_check(badger.animator.species_root.position.is_equal_approx(
			badger.animator._rest_pos[badger.animator.species_root]),
			"L-22 badger uses dedicated gait instead of generic land root bounce")
	_wildlife.reset()
	_coast._publish()


func _fox_predation_and_templates() -> void:
	_wildlife.reset()
	_coast._publish()
	var fox = _site(Item.FOX_MEAT)
	var rabbit = _site(Item.RABBIT)
	var fox_idx: int = _wildlife._sites.find(fox)
	var rab_idx: int = _wildlife._sites.find(rabbit)
	_check(fox.animator != null and fox.animator.mouth_socket != null
			and fox.animator._left_legs.size() == 2 and fox.animator._right_legs.size() == 2,
			"T-30 fox has split four legs and MouthSocket")
	_check(rabbit.animator != null and rabbit.animator._rabbit_parts.has(&"LeftHindFoot")
			and rabbit.animator._rabbit_parts.has(&"LeftForeleg"),
			"T-31 rabbit binds hop limb nodes")

	# T-29: Idle wandering when player is far away on the shore
	_player.place_on_foot(SHORE)
	var wander_starts := {}
	for s in _wildlife._sites:
		if s.habitat != null and s.habitat.name == &"Grass" and s.health > 0:
			s.aggressor = 0
			s.wander_pause_until = 0
			s.wander_retarget_at = 0
			wander_starts[s] = s.root.global_position
	# Keep rabbit far from fox briefly so we observe pure wandering first
	fox.root.global_position = Vector3(13.0, 2.9, -7.2)
	rabbit.root.global_position = Vector3(4.2, 2.9, 5.2)
	wander_starts[fox] = fox.root.global_position
	wander_starts[rabbit] = rabbit.root.global_position
	var saw_rabbit_hop := false
	for _step in range(18):
		await _pause(0.05)
		if rabbit.animator.species_root.position.y > rabbit.animator._rest_pos[rabbit.animator.species_root].y + 0.02:
			saw_rabbit_hop = true
	var moved_count := 0
	var stayed_valid := true
	for s in wander_starts:
		if s.root.global_position.distance_to(wander_starts[s]) > 0.18:
			moved_count += 1
		if not s.habitat.contains(s.root.global_position) or _wildlife._near_camp(s.root.global_position):
			stayed_valid = false
	_check(moved_count >= 4 and stayed_valid, "T-29 grass animals wander within habitat and outside camp")
	_check(saw_rabbit_hop, "T-31 rabbit hops along parabolic arc during movement")

	# T-32 (1): Active pounce when no player is nearby -> MouthSocket carry -> digest disappearance
	_wildlife.fox_digest_seconds = 1.1
	fox.aggressor = 0
	fox.carried_item = Item.EMPTY
	fox.attack_ready_at = 0
	fox.root.global_position = Vector3(10.2, 2.9, 1.5)
	rabbit.root.global_position = Vector3(12.2, 2.9, 1.5)
	rabbit.wander_pause_until = Time.get_ticks_msec() + 3000
	var saw_pounce := false
	var apex := 0.
	var deadline := Time.get_ticks_msec() + 3500
	while Time.get_ticks_msec() < deadline and fox.carried_item == Item.EMPTY:
		if fox.motion == _wildlife.Motion.POUNCE:
			saw_pounce = true
			apex = maxf(apex,fox.root.global_position.y-2.9)
		await physics_frame
	_check(apex>=4. and apex<=5.,"08 fox actual body apex "+str(apex))
	_check(saw_pounce and fox.carried_item == Item.RABBIT and rabbit.health == 0 and rabbit.token == 0
			and fox.animator.carried_visual != null and _coast._rabbit_quest_count == 0,
			"T-32 fox pounces live rabbit into MouthSocket without leaving ground corpse or quest credit")
	await _until("T-32 carried rabbit digests and disappears after timer",
			func(): return fox.carried_item == Item.EMPTY and fox.animator.carried_visual == null, 2800)

	# T-32 (2): Nonlethal strike while carrying does NOT drop rabbit; killing fox drops FOX_MEAT + RABBIT
	_wildlife.fox_digest_seconds = 15.0
	_wildlife._spawn_site(rabbit, Time.get_ticks_msec())
	rabbit.root.global_position = Vector3(12.0, 2.9, 1.6)
	rabbit.wander_pause_until = Time.get_ticks_msec() + 3000
	fox.root.global_position = Vector3(10.3, 2.9, 1.6)
	fox.attack_ready_at = 0
	await _until("fox catches second rabbit for carry-hit test", func(): return fox.carried_item == Item.RABBIT)
	_player.place_on_foot(Vector3(11.2, 2.9, 2.5))
	await physics_frame
	_wildlife.damage(fox_idx, 1, 1)
	_coast._publish()
	await _pause(0.3)
	_check(fox.health == 9 and fox.aggressor == 1 and fox.motion == _wildlife.Motion.CHASE
			and fox.carried_item == Item.RABBIT and _drops_for(Item.RABBIT).is_empty() and rabbit.token == 0,
			"T-32 nonlethal strike keeps rabbit in fox mouth while chasing")
	_wildlife.damage(fox_idx, 10, 1)
	_coast._publish()
	var extras := _drops_for(Item.RABBIT)
	_check(fox.health == 0 and fox.token > 0 and fox.loot == PackedInt32Array([Item.FOX_MEAT])
			and extras.size()==1 and extras[0]!=fox.token,
			"T-32 carrying fox drops independent meat and rabbit tokens")
	var dual_token: int = fox.token
	var fox_drop_pos: Vector3 = fox.pickup.global_position
	var stand_floor = _wildlife._floor_at(fox_drop_pos + Vector3(0.6, 0, 0), 1, fox_drop_pos.y)
	_player.place_on_foot(stand_floor.position + Vector3.UP * 0.03)
	await physics_frame
	_coast._send_action(&"loot", dual_token)
	_coast._send_action(&"loot", dual_token)
	_check(_angler.items.count(Item.FOX_MEAT)==1 and not _angler.items.has(Item.RABBIT)
			and _drops_for(Item.RABBIT)==extras, "one claim leaves the other token intact")
	_coast._send_action(&"loot",extras[0])
	_check(_angler.items.count(Item.FOX_MEAT) == 1 and _angler.items.count(Item.RABBIT) == 1
			and _coast._rabbit_quest_count == 0,
			"T-32 dual drop grants 1 fox meat + 1 rabbit once without hidden quest credit")
	# Clear picked items so quickbar stays clean for subsequent fishing checks
	for slot_i in range(_angler.items.size()):
		if _angler.items[slot_i] in [Item.FOX_MEAT, Item.RABBIT]:
			_angler.items[slot_i] = Item.EMPTY
	_angler.active = -1

	# T-32 (3): Player in alert radius triggers STALK; a killing blow counts even if the fox takes the corpse
	_wildlife._spawn_site(fox, Time.get_ticks_msec())
	_wildlife._spawn_site(rabbit, Time.get_ticks_msec())
	fox.root.global_position = Vector3(10.4, 2.9, 1.8)
	rabbit.root.global_position = Vector3(12.2, 2.9, 1.8)
	rabbit.wander_pause_until = Time.get_ticks_msec() + 4000
	var stalk_stand = _wildlife._floor_at(Vector3(8.2, 2.9, 1.8), 1, 2.9)
	_player.place_on_foot(stalk_stand.position + Vector3.UP * 0.03)
	await _pause(0.45)
	_check(fox.motion == _wildlife.Motion.STALK and rabbit.health == 10 and fox.carried_item == Item.EMPTY,
			"T-32 nearby player puts fox into STALK instead of pouncing live rabbit")
	_wildlife.damage(rab_idx, 10, 1)
	_coast._publish()
	_check(rabbit.health == 0 and rabbit.token > 0 and rabbit.player_killed and _coast._rabbit_quest_count == 1,
			"direct kill counts before pickup even when the fox snatches the rabbit")
	await _until("T-32 stalking fox rushes out and snatches player-killed rabbit corpse",
			func(): return fox.carried_item == Item.RABBIT and rabbit.token == 0)

	# A second direct kill counts once. Winning the pickup race adds nothing.
	_wildlife._spawn_site(fox, Time.get_ticks_msec())
	_wildlife._spawn_site(rabbit, Time.get_ticks_msec())
	fox.root.global_position = Vector3(8.5, 2.9, 1.8)
	var rab_spot = _wildlife._floor_at(Vector3(12.4, 2.9, 1.8), 1, 2.9)
	rabbit.root.global_position = rab_spot.position
	_player.place_on_foot(rab_spot.position + Vector3(0.55, 0.03, 0.0))
	await physics_frame
	_wildlife.damage(rab_idx, 10, 1)
	_coast._publish()
	var player_rab_token: int = rabbit.token
	_coast._send_action(&"loot", player_rab_token)
	await _pause(0.55)
	_check(_angler.items.count(Item.RABBIT) == 1 and fox.carried_item == Item.EMPTY
			and _coast._rabbit_quest_count == 2,
			"T-32 two direct kills yield exactly two credits regardless of pickup")
	var slot_rab: int = _angler.items.find(Item.RABBIT)
	if slot_rab >= 0:
		_angler.items[slot_rab] = Item.EMPTY
	_angler.active = -1
	_wildlife.reset()
	_coast._publish()

func _fish_round_trip() -> void:
	_player.place_on_foot(_coast._props.interaction_point(&"rack") + Vector3(1.4, -1.0, 0.0))
	await _pause(0.25)
	_coast._send_action(&"rack")
	_check(_angler.items.has(Item.ROD), "angler picks up the actual rod")
	_coast._fishing_rng.seed = 42
	_player.place_on_foot(SHORE)
	var crab: int = await _cast()
	if crab == 0:
		return
	var crab_site = _wildlife._catches[crab]
	_check(crab_site.item == Item.CRAB and crab_site.health == 10 and not _angler.items.has(Item.CRAB),
			"no-bait reel creates a 10 HP crab in the world")
	await _pause(0.15)
	var facing: Vector3 = -crab_site.root.global_basis.z
	_check(absf(facing.dot(crab_site.escape_direction)) < 0.1, "crab travels sideways")
	_check(crab_site.animator != null and crab_site.animator._left_legs.size() == 3
			and crab_site.animator._right_legs.size() == 3
			and not crab_site.animator._left_legs[0].rotation.is_equal_approx(
				crab_site.animator._rest_rot[crab_site.animator._left_legs[0]]),
			"split crab animates walking legs while strafing")
	var offset: Vector3 = crab_site.pickup.global_position - _player.camera.global_position
	_player.camera_rig.rotation.y = atan2(-offset.x, -offset.z)
	_player.pitch_pivot.rotation.x = atan2(offset.y, Vector2(offset.x, offset.z).length())
	_key(KEY_E)
	_check(_angler.items.count(Item.CRAB) == 1, "aiming and pressing E picks up the live crab")
	_coast._send_action(&"loot", crab)
	_check(_angler.items.count(Item.CRAB) == 1, "one ordinary pickup succeeds once")
	_coast._fishing_rng.seed = 20261203
	var lobster := await _cast()
	if lobster == 0:
		return
	var lobster_site = _wildlife._catches[lobster]
	_check(lobster_site.item == Item.LOBSTER and not _angler.items.has(Item.LOBSTER), "no-bait cast can also produce lobster")
	await _pause(0.1)
	facing = -lobster_site.root.global_basis.z
	_check(facing.dot(lobster_site.escape_direction) > 0.95, "lobster flees facing its direction of motion")
	_check(lobster_site.animator != null and lobster_site.animator._left_legs.size() == 4
			and lobster_site.animator._right_legs.size() == 4
			and not lobster_site.animator._left_legs[0].rotation.is_equal_approx(
				lobster_site.animator._rest_rot[lobster_site.animator._left_legs[0]]),
			"split lobster animates walking legs while moving forward")
	await _until("lobster travels into the water and escapes before its lifetime ends",
			func(): return not _wildlife._catches.has(lobster), 13000)

	_coast._give_item(_angler, Item.RABBIT)
	_coast._send_action(&"select", _angler.items.find(Item.RABBIT))
	_key(KEY_F)
	_check(_angler.bait.items[0] == Item.RABBIT, "F puts rabbit into bait row")
	_key(KEY_B)
	_check(_coast._hud.player_panel.visible and not paused, "B shows equipped bait without pausing")
	_key(KEY_B)
	_coast._send_action(&"select", _angler.items.find(Item.ROD))
	var fish := await _cast()
	if fish == 0:
		return
	var shallow = _wildlife._catches[fish]
	_check(Items.fish_tier(shallow.item) > 0 and not shallow.hostile and _angler.bait.active == -1,
			"rabbit bait is consumed and guarantees a non-hostile shallow fish")
	var bait_fish: int = shallow.item
	_coast._send_action(&"loot", fish)
	_coast._send_action(&"select", _angler.items.find(bait_fish))
	_key(KEY_F)
	_check(_angler.bait.items[0] == bait_fish, "caught fish can be stowed as the next bait")
	_coast._send_action(&"select", _angler.items.find(Item.ROD))
	var canoe = _coast._canoe
	_player.place_on_foot(canoe.to_global(Vector3(0.2, 0.3, -0.9)))
	var deep := await _cast()
	if deep == 0:
		return
	var hostile = _wildlife._catches[deep]
	var whole_fish: int = hostile.item
	_check(hostile.hostile and hostile.health == 10 and Items.fish_tier(whole_fish) >= Items.fish_tier(bait_fish)
			and _wildlife._find_loot(deep) == null, "deep fish keeps the tier guarantee and refuses live pickup")
	await _until("deep fish attacks the canoe", func(): return _boat_attacks > 0)
	# On land the same fish can bite a player, who can finish it with the normal melee entry point.
	var fish_floor = _wildlife._floor_at(Vector3(34.9, 1.1, 0.3), 1, 1.1)
	var feet_floor = _wildlife._floor_at(Vector3(34.2, 1.18, 0.3), 1, 1.18)
	hostile.root.global_position = fish_floor.position + Vector3.UP * 0.04
	_player.place_on_foot(feet_floor.position + Vector3.UP * 0.03)
	hostile.attack_ready_at = 0
	var health: int = _angler.health
	await _until("deep fish bites the player and changes health", func(): return _angler.health < health)
	_coast._give_item(_angler, Item.FIELD_KNIFE)
	_coast._send_action(&"select", _angler.items.find(Item.FIELD_KNIFE))
	await _pause(0.56)
	var aim := Melee.aim_at(_player.global_position, hostile.hurtbox.global_position)
	_check(_player.can_melee_attack(), "the equipped knife is ready to strike")
	_coast._start_melee(1, _angler, aim)
	await _until("real weapon strike removes hostile fish", func(): return not _wildlife._catches.has(deep))
	var drops := _drops_for(whole_fish)
	_check(drops.size() == 1, "killed fish drops one whole fish")
	if drops.size() == 1:
		_coast._send_action(&"loot", drops[0])
		_check(_angler.items.count(whole_fish) == 1, "whole deep fish is picked up")
	await _check_ordinary_kill()
	_player.place_on_foot(_coast._props.targets[&"camp"].global_position + Vector3.UP * 0.1)
	await _pause(0.15)
	_coast._send_action(&"camp")
	_check(_coast._roast_started >= 0, "returned to camp and started cooking the caught crab")

func _check_ordinary_kill() -> void:
	var feet := _player.global_position
	_wildlife.spawn_catch(Item.FISH_SILVER, 1, false, feet, feet + Vector3.RIGHT, Time.get_ticks_msec())
	_coast._publish()
	var token: int = _wildlife._catches.keys()[0]
	await _pause(0.52)
	var site = _wildlife._catches[token]
	var spot: Vector3 = site.root.global_position + site.escape_direction * 0.92
	var ground = _wildlife._floor_at(spot, 1, spot.y)
	_player.place_on_foot(ground.position + Vector3.UP * 0.03)
	await physics_frame
	_coast._start_melee(1, _angler, Melee.aim_at(_player.global_position, site.hurtbox.global_position))
	await _until("normal catch can also be killed with a weapon", func(): return not _wildlife._catches.has(token))
	var drops := _drops_for(Item.FISH_SILVER)
	_check(drops.size() == 1, "ordinary catch death creates one whole-item drop")
	if drops.size() == 1:
		_coast._send_action(&"loot", drops[0])
		_check(_angler.items.count(Item.FISH_SILVER) == 1, "dead ordinary fish is picked up once")

func _cast() -> int:
	_player.camera_rig.rotation.y = -PI / 2.0
	_player.pitch_pivot.rotation.x = 0.0
	await _pause(0.22)
	_coast._send_action(&"fish")
	if not await _until("actual cast reaches bite", func(): return _angler.fishing == Fishing.BITE):
		return 0
	_coast._send_action(&"fish")
	if not await _until("reel finishes", func(): return _angler.fishing == Fishing.IDLE):
		return 0
	for token in _wildlife._catches:
		return token
	_check(false, "reel spawns a catch")
	return 0

func _record_attack(_source: String, target_id: int, _position: Vector3, _damage: int) -> void:
	if target_id == 0:
		_boat_attacks += 1

func _site(item: int):
	for site in _wildlife._sites:
		if site.item == item and not site.boss:
			return site
	return null

func _drops_for(item: int) -> Array[int]:
	var result: Array[int] = []
	for token in _wildlife._drops:
		if _wildlife._drops[token].item == item:
			result.append(token)
	return result

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)

func _pause(seconds: float) -> void:
	await create_timer(seconds).timeout

func _until(label: String, condition: Callable, timeout_ms := 5700) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await physics_frame
	var passed: bool = condition.call()
	_check(passed, label)
	return passed

func _check(passed: bool, label: String) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	_failures += int(not passed)
