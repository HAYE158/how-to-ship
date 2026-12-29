extends RefCounted
## Scene adapter for the sidearm in Coconut Bay:
## dynamic crosshair, mild RMB ADS, 12/18-round mag with auto/manual reload,
## spring camera recoil punch + return, tide-charge glow, and layered FX.
const ShoreHUD := preload("res://scripts/prototype/shore_hud.gd")
const Defs := preload("res://scripts/prototype/firearm_defs.gd")
const Rules := preload("res://scripts/prototype/firearm_rules.gd")
const ShotFX := preload("res://scripts/prototype/shore_shot_fx.gd")
const Items := preload("res://scripts/prototype/shore_items.gd")
const Pistol := preload("island_pistol.gd")
const BASE_FOV := 67.0
var crosshair := ShoreHUD.FirearmCrosshair.new()
var config := Defs.base_def(&"pistol")
var state := Rules.ShotState.new()
var rng := RandomNumberGenerator.new()
var run
var fitting := "plain"
var damage_scale := 1.0
var mag: int = 12
var reloading := false
var reload_clock := 0.0
var ads_held := false
var _cam_kick_pitch := 0.0
var _cam_kick_yaw := 0.0
var _cam_kick_vel := 0.0
var _reload_out_played := false


func setup(host) -> void:
	run = host
	mag = config.mag_size
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.hide()
	host.hud.add_child(crosshair)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func equipped() -> String:
	return "charm" if run.data.charm else fitting


func set_fitting(id: String) -> void:
	run.data.charm = id=="charm"
	fitting = "plain" if run.data.charm else id
	config = Pistol.configuration(id)
	damage_scale = config.base_damage / Defs.base_def(&"pistol").base_damage
	mag = mini(mag,config.mag_size)


func is_reloading() -> bool:
	return reloading


func reload_ratio() -> float:
	if not reloading or reload_clock <= 0.0:
		return 0.0
	return clampf(reload_clock / maxf(config.reload_sec, 0.05), 0.0, 1.0)


func can_fire() -> bool:
	return not reloading and mag > 0


func reset_mag() -> void:
	mag = config.mag_size
	reloading = false
	reload_clock = 0.0
	_reload_out_played = false
	ads_held = false
	_cam_kick_pitch = 0.0
	_cam_kick_yaw = 0.0
	_cam_kick_vel = 0.0
	if run != null and is_instance_valid(run.body):
		run.body.set_firearm_reload_progress(0.0)
		run.body.set_firearm_ads(false, 1.0, false)
		run.body.set_firearm_charge_glow(false)


func start_reload(delay := 0.0) -> bool:
	if reloading or mag >= config.mag_size:
		return false
	reloading = true
	reload_clock = -maxf(0.0, delay)
	_reload_out_played = false
	set_ads(false)
	if delay <= 0.0 and run != null:
		_reload_out_played = true
		run.sound.play_at("reload_out", run.cam.global_position, -6.0, 6.0)
	return true


func cancel_reload() -> void:
	if not reloading:
		return
	reloading = false
	reload_clock = 0.0
	_reload_out_played = false
	if run != null and is_instance_valid(run.body):
		run.body.set_firearm_reload_progress(0.0)


func set_ads(active: bool) -> void:
	var allow: bool = active and run != null and run.bag.held() == Items.Id.PISTOL and not reloading and run.skiff.mode != 2 and not run.vehicles.boosting and not run.busy() and not run.map.voyage.book.visible and run.bag.throwing < 0.0
	ads_held = allow
	state.ads_active = allow
	if run != null and is_instance_valid(run.body):
		var zoom := config.ads_zoom_levels[0] if not config.ads_zoom_levels.is_empty() else 1.08
		run.body.set_firearm_ads(allow, zoom, false)


func _step_camera_recoil(dt: float) -> void:
	if dt <= 0.0 or run == null or not is_instance_valid(run.cam):
		return
	var prev_p := _cam_kick_pitch
	var prev_y := _cam_kick_yaw
	if absf(_cam_kick_pitch) > 0.0001 or absf(_cam_kick_vel) > 0.0005:
		var dt_s := minf(dt, 0.05)
		var acc := -165.0 * _cam_kick_pitch - 21.0 * _cam_kick_vel
		_cam_kick_vel += acc * dt_s
		_cam_kick_pitch = clampf(_cam_kick_pitch + _cam_kick_vel * dt_s, -0.02, 0.09)
		if absf(_cam_kick_pitch) < 0.0002 and absf(_cam_kick_vel) < 0.004:
			_cam_kick_pitch = 0.0
			_cam_kick_vel = 0.0
	_cam_kick_yaw = move_toward(_cam_kick_yaw, 0.0, dt * 0.24)
	if run.skiff.mode != 2 and run.revival <= 0.0 and run.page == "":
		var dp := _cam_kick_pitch - prev_p
		var dy := _cam_kick_yaw - prev_y
		if absf(dp) > 0.00001:
			run.cam.rotation.x = clampf(run.cam.rotation.x + dp, -1.5, 1.5)
		if absf(dy) > 0.00001:
			run.cam.rotation.y += dy


func update(dt: float) -> void:
	var active: bool = run.bag.held() == Items.Id.PISTOL and run.skiff.mode != 2 and not run.vehicles.boosting and not run.busy() and not run.map.voyage.book.visible
	var player: Player = run.body
	_step_camera_recoil(dt)
	var resting := BASE_FOV
	if run.duel.preview and run.duel.preview.wide:
		resting = 88. if run.duel.preview.move_id in ["meteor","pool"] else 79.
	if not active:
		cancel_reload()
		if ads_held:
			set_ads(false)
		player.set_firearm_charge_glow(false)
		if run.revival <= 0.0:
			run.cam.fov = lerpf(run.cam.fov, resting, minf(1.0, dt * 14.0))
		if crosshair.visible:
			crosshair.hide()
			crosshair.hit_timer = 0.0
			crosshair.ricochet_timer = 0.0
			state.reset()
		return

	if reloading:
		reload_clock += dt
		if reload_clock >= 0.0 and not _reload_out_played:
			_reload_out_played = true
			run.sound.play_at("reload_out", run.cam.global_position, -6.0, 6.0)
		player.set_firearm_reload_progress(reload_ratio())
		if reload_clock >= config.reload_sec:
			mag = config.mag_size
			reloading = false
			reload_clock = 0.0
			_reload_out_played = false
			player.set_firearm_reload_progress(0.0)
			run.sound.play_at("reload_in", run.cam.global_position, -5.0, 6.0)
	else:
		player.set_firearm_reload_progress(0.0)

	if ads_held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		set_ads(false)

	var target_fov := resting / (config.ads_zoom_levels[0] if not config.ads_zoom_levels.is_empty() else 1.08) if ads_held else resting
	run.cam.fov = lerpf(run.cam.fov, target_fov, minf(1.0, dt * 15.0))

	var speed := player.velocity.slide(Vector3.UP).length()
	Rules.step_state(state, config, speed, player.is_on_floor() or run.skiff.mode == 1, dt, run.elapsed)
	var spread := Rules.current_spread_deg(state, config)
	var px: float = tan(deg_to_rad(spread)) * run.hud.size.y * 0.5 / tan(deg_to_rad(run.cam.fov * 0.5))
	var settled: bool = state.settled_flash_until > run.elapsed
	var charged: bool = run.data.charm and run.tide_ready<=0. and run.volley.count(run)>0
	var open_ring: bool = run.duel.kind >= 0 and run.duel.phase == run.duel.Phase.OPEN
	player.set_firearm_charge_glow(charged)
	var dirty := (
		not crosshair.visible
		or not is_equal_approx(crosshair.spread_px, px)
		or crosshair.settled != settled
		or crosshair.tide_charged != charged
		or crosshair.boss_open_ring != open_ring
	)
	if dirty:
		crosshair.spread_px = px
		crosshair.settled = settled
		crosshair.tide_charged = charged
		crosshair.boss_open_ring = open_ring
		crosshair.show()
		crosshair.queue_redraw()


func play(contact: Vector3, meta: Dictionary = {}) -> void:
	var actor: Player = run.body
	var start := actor.firearm_muzzle_world_position()
	var eye: Vector3 = run.cam.global_position
	var aim_dir: Vector3 = -run.cam.global_basis.z
	var end: Vector3 = meta.get("end_pos", Vector3.INF) as Vector3
	var is_crit: bool = bool(meta.get("crit", false))
	var tide_charged: bool = bool(meta.get("tide_charged", false))
	var impact_kind: String = str(meta.get("impact_kind", ""))
	var impact_normal: Vector3 = meta.get("impact_normal", Vector3.UP) as Vector3

	if contact.is_finite():
		end = contact
		crosshair.hit_timer = 0.18 if (is_crit or tide_charged) else 0.15
		crosshair.hit_headshot = is_crit or tide_charged
		crosshair.queue_redraw()
	elif not end.is_finite():
		end = eye + aim_dir * config.effective_range
		var scenery: Dictionary = run.ray(eye, end)
		if not scenery.is_empty():
			end = scenery.position
			if impact_kind == "":
				impact_kind = "dust"
				impact_normal = scenery.get("normal", Vector3.UP)

	var cue := Rules.apply_shot(state, config, run.elapsed, rng)
	var kick_scale := 1.35 if tide_charged else (0.78 if ads_held else 1.0)
	actor.play_firearm_recoil(cue.pitch_kick_deg * kick_scale, cue.yaw_kick_deg * kick_scale)
	# Tactile camera punch with spring auto-return on run.cam
	_cam_kick_vel = clampf(_cam_kick_vel + deg_to_rad((15.0 if tide_charged else 9.8) * (0.75 if ads_held else 1.0)), -0.1, 0.55)
	_cam_kick_yaw = clampf(_cam_kick_yaw - deg_to_rad(cue.yaw_kick_deg * 0.45), -0.025, 0.025)
	run.effects.shake(run.cam.position, 0.024 if tide_charged else 0.011)

	var visual_end := end
	if run.data.charm:
		var round_fx := preload("island_claw_round.gd").new()
		visual_end = round_fx.launch(run,start,end,false,meta.get("surface",{}))
		if round_fx.anchor and meta.has("marks"):
			meta.marks.pins.append(round_fx)
	var eject := actor.firearm_eject_world_pose()
	ShotFX.play(run, start, visual_end, is_crit or tide_charged, {
		"tide_charged": tide_charged,
		"impact_kind": impact_kind,
		"impact_normal": impact_normal,
		"eject_pos": eject.pos,
		"eject_right": eject.right,
	})
	run.sound.play_at("pop_tide" if tide_charged else "pop", start, -3.5 if tide_charged else -4.0, 9.0)
	if is_crit:
		run.sound.play_at("crit", end, -4.5, 16.0)
	elif impact_kind == "water":
		run.sound.play_at("splash_small", end, -5.0, 12.0)

	mag = maxi(0, mag - 1)
	if mag == 0:
		start_reload(0.14)
	run.island_event.emit(&"shot", {
		"contact": contact.is_finite(),
		"end": end,
		"crit": is_crit,
		"tide_charged": tide_charged,
		"mag": mag,
	})
