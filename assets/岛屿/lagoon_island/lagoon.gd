extends Node3D
const ShoreZones := preload("res://scripts/prototype/shore_water_zones.gd")
const Zone := preload("res://assets/水/water_zone.gd")
const Canoe := preload("res://scripts/vehicles/canoe.gd")
var water_zones := ShoreZones.new()
var ecology := preload("ecology.gd").new()
var trails := preload("exploration.gd").new()
var voyage := preload("voyage.gd").new()
const Campaign := preload("island_run.gd")
var campaign: Campaign
## Each shot has a start, end, focus and vertical angle. Keep the camera outside foliage.
const SHOTS := [
	[Vector3(9, 10, 34), Vector3(25, 7, 39), Vector3(38, 2.8, -3), 49.0],
	[Vector3(48, 4.5, 1.0), Vector3(41, 3.6, 2.2), Vector3(33, 2.94, -12), 54.0],
	[Vector3(35, 3.6, 15), Vector3(32, 4.5, 6), Vector3(49.3, 2.4, 4.0), 57.0],
	[Vector3(-134, 5, 32), Vector3(-119.5, 4.1, 32), Vector3(-111, 4, -4), 46.0],
	[Vector3(31, 4.8, 81), Vector3(51, 3.4, 86), Vector3(53, 2.3, 62), 48.0],
	[Vector3(44, 130, 202), Vector3(-41, 117, 209), Vector3(0, 1, -9), 46.0],
	[Vector3(-37.6, 40.5, -49.9), Vector3(-43, 34.9, -47.5), Vector3(-30, 23.6, -29), 56.0],
	[Vector3(-33.2, 24.18, -37.8), Vector3(-36.5, 24.27, -39.35), Vector3(-43.7, 25.4, -36.5), 62.0],
	[Vector3(-13.3, 23.65, -32.4), Vector3(-15.4, 25.27, -31.7), Vector3(-19.2, 25.53, -31.94), 58.0],
	[Vector3(-21, 3.1, 22), Vector3(-32, 2.8, 17), Vector3(-30.4, 8.85, -2), 55.0],
	[Vector3(-28.5, 11.35, -15), Vector3(-25.8, 11.52, -23), Vector3(-31.4, 12.1, -30.3), 68.0],
	[Vector3(35.1, 2.74, -3.1), Vector3(33.1, 2.6, -3.96), Vector3(32.9, 2.34, -7.52), 47.0],
	[Vector3(-113.9, 2.63, 7.9), Vector3(-123, 1.91, 6.8), Vector3(-118.5,1.20,0), 53.0],
	[Vector3(-26,11.9,-29), Vector3(-30,11.6,-32.5), Vector3(-30,11.31,-38), 66.0],
	[Vector3(76.4,3.08,35.77),Vector3(78.68,2.63,34.34),Vector3(77.57,2.34,31.94), 49.0],
	[Vector3(58.82,1.7,59.4),Vector3(60,1.56,59.55),Vector3(67,1.76,59.45), 51.0],
	[Vector3(-34.3,35.18,-41.91),Vector3(-30.8,35.21,-41.72),Vector3(-30,10,26), 94.0],
	[Vector3(-55,3.1,86),Vector3(-65,1.67,90),Vector3(-74,.26,90), 52.0],
	[Vector3(15.4,2.59,-7.3),Vector3(14.35,3.65,-13.1),Vector3(17.5,1.8,-17.62), 56.0],
]
const TOUR_ORDER := [0,1,2,3,18,4,5,6,7,8,9,11,17,10,12,13,14,15,16]
const SHOT_TIME := 11.0
const STAGE := "res://.checks/lagoon/"
@onready var camera: Camera3D = $Camera
@onready var fire: OmniLight3D = $Hearth
var elapsed := 0.0
var playhead := 0.0
var tour := true
var speed := 10.0
var drift := Vector3.ZERO
var walker: CharacterBody3D
var checking := false
var capture := false
var storyboard := false
var sheet: Image
const ROUTE := [Vector2(47.0, -1.0), Vector2(54.62,6.2), Vector2(51.0,7.5), Vector2(33.7,13.68),
	Vector2(51.0,7.5), Vector2(54.62,6.2), Vector2(47.0,-1.0), Vector2(40.0,-2.5),
	Vector2(42,-6.8),Vector2(40,-12),Vector2(36,-13),Vector2(37,-20),Vector2(30,-25),
	Vector2(22,-26),Vector2(15,-30),Vector2(9,-35),Vector2(1,-37),Vector2(-7,-35),
	Vector2(-14,-32),Vector2(-19,-30.4),Vector2(-30.4,-30.4),Vector2(-39.8,-30.4),
	Vector2(0,-12.72),Vector2(-9,-10.37),Vector2(-20,-7.5),Vector2(-26.9,-7.5),
	Vector2(-27,-14),Vector2(-26,-19),Vector2(-23,-24),Vector2(-22.5,-30)]
var waypoint := 0
var trial: CharacterBody3D
var trial_time := 0.0
var frames := 0
var started := 0
var last_tick := 0
var samples := PackedInt64Array()
var issue := false
var captured := 0


var flow := preload("island_flow.gd").new()

const WINDOWED_DEFAULT := Vector2i(1280, 720)
var _window_req_id := 0
var _play_campaign := false
var _owns_interpolation := false


func _release_window_max_size(req_id: int, restore_capture := false) -> void:
	var tree := get_tree()
	if tree == null:
		return
	await tree.process_frame
	await tree.process_frame
	if _window_req_id != req_id or not is_inside_tree():
		return
	var window := get_window()
	if window != null:
		window.max_size = Vector2i.ZERO
	if restore_capture and campaign != null and not campaign.test and campaign.page == "" and not campaign.bag.panel.visible and not voyage.book.visible and campaign.revival <= 0.0:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _set_window_mode(fullscreen: bool, target_size := WINDOWED_DEFAULT, offscreen := false, restore_capture := false) -> void:
	_window_req_id += 1
	var req_id := _window_req_id
	var window := get_window()
	if fullscreen and not offscreen:
		window.max_size = Vector2i.ZERO
		window.borderless = false
		window.mode = Window.MODE_FULLSCREEN
		if restore_capture:
			_release_window_max_size.call_deferred(req_id, true)
		return
	# Clamp max_size briefly before exiting fullscreen: on Windows Godot 4.7 with a native-sized
	# viewport (1920x1080), exiting MODE_FULLSCREEN otherwise snaps to MODE_EXCLUSIVE_FULLSCREEN.
	var needs_clamp := not offscreen and target_size != Vector2i(1920, 1080)
	window.max_size = target_size if needs_clamp else Vector2i.ZERO
	window.mode = Window.MODE_WINDOWED
	window.borderless = offscreen or target_size == Vector2i(1920, 1080)
	window.size = target_size
	if offscreen:
		window.position = Vector2i(-3200, -3200)
	elif target_size == Vector2i(1920, 1080):
		window.position = (DisplayServer.screen_get_size() - target_size) / 2
	else:
		window.position = Vector2i(80, 60) if target_size == Vector2i(960, 540) else (DisplayServer.screen_get_size() - target_size) / 2
	if needs_clamp or restore_capture:
		_release_window_max_size.call_deferred(req_id, restore_capture)


func toggle_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var window := get_window()
	var had_capture := campaign != null and not campaign.test and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var go_fullscreen := window.mode != Window.MODE_FULLSCREEN and window.mode != Window.MODE_EXCLUSIVE_FULLSCREEN
	_set_window_mode(go_fullscreen, WINDOWED_DEFAULT, false, had_capture)


func _enter_tree() -> void:
	var user_args := OS.get_cmdline_user_args()
	checking = user_args.has("--self-check")
	capture = user_args.has("--capture")
	storyboard = user_args.has("--storyboard")
	_play_campaign = not (checking or capture or storyboard or user_args.has("--tour")) \
		and (not has_meta("forage_check") or has_meta("demo_check"))
	# Set up interpolation before Island's static meshes enter the renderer.
	# Switching it on in Campaign.setup left their render transforms at the origin.
	if _play_campaign:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		if not get_tree().physics_interpolation:
			get_tree().physics_interpolation = true
			_owns_interpolation = true
	# Support explicit user args (-- --windowed / -- --fullscreen) in both editor & exports.
	# Bare engine -w/--windowed flags are consumed before GDScript and overridden by project mode=3.
	# In editor, test scripts default to a small window so verification never hijacks fullscreen.
	if DisplayServer.get_name() == "headless":
		return
	var engine_args := OS.get_cmdline_args()
	var req_windowed := user_args.has("--windowed") or user_args.has("-w")
	var req_fullscreen := user_args.has("--fullscreen") or user_args.has("-f")
	if not OS.has_feature("editor"):
		if req_fullscreen:
			_set_window_mode(true)
		elif req_windowed:
			_set_window_mode(false, WINDOWED_DEFAULT)
		return
	var offscreen := user_args.has("--verify-offscreen")
	var is_small_test := false
	for i in engine_args.size():
		if engine_args[i] in ["-s", "--script"] and i + 1 < engine_args.size():
			var s: String = engine_args[i + 1]
			is_small_test = (s.contains("tools/lagoon/") or s.contains("tests/")) and not (
				s.ends_with("island_check.gd") or s.ends_with("night_check.gd") or s.ends_with("staging_perf_check.gd")
			)
			break
	var wants_1080 := user_args.has("--verify-1080p")
	var wants_720 := user_args.has("--verify-720p")
	var wants_540 := user_args.has("--verify-540p") or user_args.has("--verify-window")
	if not offscreen and not wants_1080 and not wants_720 and not wants_540 and not is_small_test:
		if req_fullscreen:
			_set_window_mode(true)
		elif req_windowed:
			_set_window_mode(false, WINDOWED_DEFAULT)
		return
	var target := Vector2i(1280, 720) if wants_720 else (
		Vector2i(960, 540) if (wants_540 or is_small_test) and not wants_1080 else Vector2i(1920, 1080)
	)
	var window := get_window()
	if not offscreen and window.size == target and window.mode == Window.MODE_WINDOWED and window.borderless == (target == Vector2i(1920, 1080)):
		return
	_set_window_mode(false, target, offscreen)


func _exit_tree() -> void:
	if _owns_interpolation:
		get_tree().physics_interpolation = false
		_owns_interpolation = false


func _notification(what: int) -> void:
	# Release capture on OS focus loss so clicking back into the game window reliably re-captures.
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if campaign != null and not campaign.test and DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	var foam := _spring()
	water_zones.build($WaterZones, $Water.mesh.material)
	add_child(ecology)
	ecology.setup(camera,$Island.get_meta("harvest_sites"),checking or capture or storyboard or has_meta("forage_check"))
	add_child(trails)
	trails.setup(ecology,$Island,$Water.mesh.material,capture or storyboard)
	add_child(voyage)
	voyage.setup(self)
	add_child(flow)
	flow.setup(self,foam)
	var rocks := preload("island_rocks.gd").new()
	$Island.add_child(rocks)
	rocks.setup($Island)
	if storyboard:
		capture = true
		sheet = Image.create_empty(1600, 180*SHOTS.size(), false, Image.FORMAT_RGB8)
	if checking or capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(STAGE))
		print("LAGOON gpu=", RenderingServer.get_video_adapter_name(), " viewport=",
			get_viewport().get_visible_rect().size, " vsync=", DisplayServer.window_get_vsync_mode())
		if DisplayServer.get_name() == "headless" or get_window().size != Vector2i(1920, 1080) or DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED:
			print("FAIL requires a 1920x1080 rendered window with VSync disabled")
			get_tree().quit(1)
			return
		if checking and capture:
			print("FAIL run --self-check and --capture separately")
			get_tree().quit(1)
			return
	_tour_pose(0.0)
	if _play_campaign:
		campaign = Campaign.new()
		_start_walk()
		add_child(campaign)
		campaign.setup(self)


func _tour_pose(time: float) -> void:
	var index := int(time / SHOT_TIME) % SHOTS.size()
	if capture:
		voyage.preview = 136. if index==17 else (66. if index==18 else 10.)
	elif tour:
		index = TOUR_ORDER[index]
	var shot: Array = SHOTS[index]
	var t := fmod(time, SHOT_TIME) / SHOT_TIME
	var eased := smoothstep(0.0, 1.0, t)
	var start: Vector3 = shot[0]
	camera.position = start.lerp(shot[1], eased)
	camera.position.y += 0.32 * sin(PI * eased)
	camera.look_at(shot[2])
	camera.fov = float(shot[3]) - 1.5 * eased


func _process(delta: float) -> void:
	elapsed += delta
	fire.light_energy = 3.24 + 0.57 * sin(elapsed * 6.3) + 0.34 * sin(elapsed * 17.1)
	if tour and not capture:
		_tour_pose(playhead)
		playhead += delta
	elif walker == null and not capture:
		_fly(delta)
	if capture:
		var cols := 5 if storyboard else 1
		if frames % 8 == 0:
			var progress := (captured%cols)*.249 if storyboard else .38
			_tour_pose((floorf(float(captured)/cols) + progress)*SHOT_TIME)
		if frames % 8 == 6:
			_save_shot(captured)
			captured += 1
			if captured == SHOTS.size()*cols:
				if storyboard:
					issue = issue or sheet.save_jpg(STAGE+"storyboard.jpg",.94) != OK
				get_tree().quit(1 if issue else 0)
		frames += 1
	elif checking:
		_measure()


func _save_shot(index: int) -> void:
	var image := get_viewport().get_texture().get_image()
	if storyboard:
		image.convert(Image.FORMAT_RGB8)
		image.resize(320,180,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(image,Rect2i(0,0,320,180),Vector2i((index%5)*320,floori(index/5.0)*180))
		return
	if image == null or image.save_png(STAGE + "view%d.png" % (index+1)) != OK:
		issue = true
	else:
		image.resize(960,540,Image.INTERPOLATE_LANCZOS)
		image.save_jpg(STAGE + "view%d.jpg" % (index+1), 0.93)


func _measure() -> void:
	var now := Time.get_ticks_usec()
	if started == 0:
		started = now
		last_tick = now
		return
	samples.append(now-last_tick)
	last_tick = now
	frames += 1
	if frames == 15:
		_check_map()
	var duration := (now-started)*0.000001
	if duration >= SHOT_TIME * SHOTS.size():
		samples.sort()
		var p95 := samples[int(samples.size()*.95)]*.001
		var fps := frames/duration
		print("LAGOON frames=%d seconds=%.3f average=%.2f FPS p95=%.3f ms" % [frames,duration,fps,p95])
		issue = issue or fps < 60.0 or waypoint != ROUTE.size()
		print("SELF-CHECK ", "FAIL" if issue else "PASS")
		get_tree().quit(1 if issue else 0)


func _check_map() -> void:
	var scatter := 0
	var detail := 0
	for node in $Island.get_children():
		if node is MultiMeshInstance3D:
			if node.name.begins_with("P_"):
				scatter += node.multimesh.instance_count
			else:
				detail += node.multimesh.instance_count
	# The original single RushBank instance was promoted to a sculpted mesh.
	issue = scatter != 984 or detail != 7256 or not $Island.has_node("RushBank") or not $Island.has_node("SpringVent_Body")
	_check_highlands()
	_check_spring()
	trial = _new_body()
	print("LAGOON scatter=",scatter," groundcover=",detail)
	var space := get_world_3d().direct_space_state
	for test in [[40.5,-7.0,"Terrain_Body",1.85], [41.6,10.86,"P_Pier_i_Body",1.22],
			[52.4,7.0,"Landing_Body",1.07], [0.0,0.0,"Terrain_Body",-1.0]]:
		var pos := Vector3(test[0], 30.0, test[1])
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos,pos-Vector3.UP*65))
		var ok: bool = not hit.is_empty() and hit.collider.name == test[2]
		if ok:
			ok = hit.position.y < 0.0 if test[3] < 0 else absf(hit.position.y-test[3]) < 0.23
		print("PROBE ",pos, " ", hit.get("position","miss")," ", "PASS" if ok else "FAIL")
		issue = issue or not ok


func _check_spring() -> bool:
	var space := get_world_3d().direct_space_state
	var origin := Vector3(-30.4,12,-30.4)
	var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin,origin+Vector3.UP*11))
	var bed := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin,origin-Vector3.UP*9))
	var ceiling: float = top.get("position",Vector3.ZERO).y
	var bottom: float = bed.get("position",Vector3.ZERO).y
	var clear := true
	for i in range(37):
		var t := i/36.
		var p := Vector3(-30.4,9.622-10.02*t*t,-2.+5.68*t)
		var q := PhysicsRayQueryParameters3D.create(p+Vector3.UP*2,p-Vector3.UP*8)
		var rock := space.intersect_ray(q)
		if not rock.is_empty() and rock.position.y>=p.y:
			clear = false
	var counts := [0,0,0]
	for site in ecology.sites:
		counts[ecology.FOOD.find(site.item)] += 1
	print("SPRING bed=",bottom," ceiling=",ceiling," flow_clear=",clear," sites=",counts," dens=",ecology.dens.size())
	issue = issue or not clear or bottom<8.7 or bottom>9.4 or ceiling<17 or ceiling>21.6
	issue = issue or counts!=[30,15,18] or ecology.dens.size()!=19
	return not issue


func _check_highlands() -> void:
	var space := get_world_3d().direct_space_state
	var center: Vector3 = $BadgerArena/MK_BossBadger.global_position
	var low := INF
	var high := -INF
	var blocked := 0
	var samples_count := 0
	for x in range(-20,21):
		for z in range(-20,21):
			if x*x+z*z > 400:
				continue
			samples_count += 1
			var start := center+Vector3(x*.5, 6.0, z*.5)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start,start-Vector3.UP*10))
			if hit.is_empty() or hit.collider.name != "Terrain_Body":
				blocked += 1
			else:
				low = minf(low,hit.position.y)
				high = maxf(high,hit.position.y)
	print("ARENA center=",center," points=",samples_count," blocked=",blocked," height=",low,"..",high)
	issue = issue or blocked != 0 or low < 23.355 or high > 23.605
	var mask: Texture2D = $Water.mesh.material.get_shader_parameter("water_zone_mask")
	var bounds: Vector4 = $Water.mesh.material.get_shader_parameter("water_zone_bounds")
	var pixels := mask.get_image()
	for p: Vector3 in [Vector3.ZERO,Vector3(-4,0,14),Vector3(18,0,24),Vector3(-22,0,16),Vector3(4,0,85)]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*3,p-Vector3.UP*30))
		var shallow := water_zones.depth_at(p) == Zone.Depth.SHALLOW
		var uv := (Vector2(p.x,p.z)-Vector2(bounds.x,bounds.y))/Vector2(bounds.z,bounds.w)
		var masked := Rect2(0,0,1,1).has_point(uv) and pixels.get_pixelv(Vector2i(uv*Vector2(pixels.get_size()))).r > .5
		var height: float = hit.get("position",Vector3.UP).y
		print("ZONE ",p," bed=",height," shallow=",shallow," mask=",masked)
		issue = issue or shallow != masked or shallow != (p.z < 50) or height >= 0.0 or (shallow and height < -1.7) or (not shallow and height > -3.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var raw_k: int = event.physical_keycode
		var is_alt_enter: bool = event.alt_pressed and (raw_k == KEY_ENTER or event.keycode == KEY_ENTER)
		if raw_k == KEY_F11 or event.keycode == KEY_F11 or is_alt_enter:
			toggle_window_mode()
			return
	if campaign:
		event = campaign.controls.adapt_event(event)
		if campaign.action(event):
			return
	if not checking and not capture and voyage.action(event):
		return
	if event.is_action_pressed("ui_cancel"):
		if checking or capture:
			print("CANCELLED")
			get_tree().quit(1)
			return
		get_tree().quit()
		return
	if capture or checking:
		return
	if walker != null and ecology.action(event):
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			tour = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if event.pressed or walker != null else Input.MOUSE_MODE_VISIBLE
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			speed = clampf(speed * (1.3 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.3), 1, 60)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera.rotation.y -= event.relative.x * 0.0025
		camera.rotation.x = clampf(camera.rotation.x-event.relative.y*0.0025, -1.52, 1.52)
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode
		if key in [KEY_C,KEY_G,KEY_O,KEY_P,KEY_U,KEY_I,KEY_Y,KEY_F1,KEY_F2,KEY_F3,KEY_F4]:
			if campaign and not campaign.teleport_enabled():
				campaign.notice("正式试玩已禁用地标快捷传送", 1.8)
				return
			if not campaign:
				_release_walk(true)
				_start_walk()
			else:
				campaign.travel(0)
			var pose: Array = {
				KEY_F1:[Vector3(59.2,.47,59.45),Vector3(68,1.84,59.45)],
				KEY_F2:[Vector3(-11.85,12.61,-54.31),Vector3(-14,21.8,-43.7)],
				KEY_F3:[voyage.fishing.PIER+Vector3.UP*.08,voyage.fishing.MOOR+Vector3.UP*.28],
				KEY_F4:[Vector3(16.8,1.03,-9.4),Vector3(14.6,.2,-10.5)],
				KEY_C:[Vector3(-26.9,10.38,-9),Vector3(-30,10.3,-23)],
				KEY_U:[Vector3(-113,1.45,3.65),Vector3(-118.6,.58,.68)],
				KEY_I:[Vector3(-24,11.07,-32),Vector3(-30.23,10.69,-36.8)],
				KEY_Y:[Vector3(65.83,2.15,36.26),Vector3(65.83,2.06,32.49)],
				KEY_G:[Vector3(34.6,1.78,-5.43),Vector3(33.55,2.28,-7.33)],
				KEY_O:[Vector3(36.58,2.54,-22.44),Vector3(36.63,5.75,-24.66)],
				KEY_P:[Vector3(38.43,2.13,-19.12),Vector3(40.1,6.7,-19.35)]
			}[key]
			walker.position = pose[0]
			camera.position = walker.position + Vector3.UP*1.62
			camera.look_at(pose[1])
		elif key == KEY_B:
			_release_walk(true)
			_start_walk()
			walker.position = $BadgerArena/MK_BadgerEntry.global_position + Vector3.UP*.13
			camera.position = walker.position + Vector3.UP*1.62
			camera.look_at($BadgerArena.global_position + Vector3.UP*1.15)
		elif key == KEY_F:
			if walker == null:
				_start_walk()
			else:
				_release_walk()
		elif key in [KEY_R,KEY_J,KEY_K,KEY_L] or (key >= KEY_1 and key <= KEY_9):
			_release_walk()
			drift = Vector3.ZERO
			tour = key == KEY_R
			var shot := key-KEY_1 if key<=KEY_9 else 9+[KEY_J,KEY_K,KEY_L].find(key)
			playhead = 0.0 if tour else (shot+0.38)*SHOT_TIME
			_tour_pose(playhead)
		elif key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_E,KEY_Q]:
			tour = false


func _fly(delta: float) -> void:
	var axes := Input.get_vector("move_left","move_right","move_forward","move_back")
	var dir := camera.basis*Vector3(axes.x,0,axes.y)
	dir.y += float(Input.is_physical_key_pressed(KEY_E))-float(Input.is_physical_key_pressed(KEY_Q))
	var target := dir.limit_length() * speed * (2.8 if Input.is_action_pressed("sprint") else 1.0)
	drift = drift.lerp(target,1.0-exp(-delta*9.0))
	camera.position += drift * delta
	camera.position = camera.position.clamp(Vector3(-185, .48, -160),Vector3(185,190,220))


func _start_walk() -> void:
	tour = false
	drift = Vector3.ZERO
	# Scripted input must not warp or read the desktop pointer.
	if not has_meta("forage_check") and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if campaign:
		var pilot := preload("res://assets/角色/player.tscn").instantiate() as Player
		pilot.external_view = camera
		var preview := pilot.get_node("Avatar")
		preview.starting_outfit = preload("res://assets/角色/rain_vest.tscn")
		preview.starting_headwear = preload("res://assets/角色/dock_cap.tscn")
		preview.skin_color = Color("ffbc89")
		pilot.floor_snap_length = .36
		pilot.floor_max_angle = deg_to_rad(49.)
		pilot.collision_mask = 1 | Canoe.HULL_LAYER | Canoe.SEAT_LAYER
		pilot.platform_floor_layers = Canoe.HULL_LAYER
		pilot.platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
		add_child(pilot)
		walker = pilot
	else:
		walker = _new_body()
	camera.position = walker.position + Vector3.UP*1.62
	camera.look_at(Vector3(33.0,2.9,-12.6))
	camera.fov = 67
	ecology.set_walker(walker)


func _new_body() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.78
	capsule.radius = .32
	collision.shape = capsule
	collision.position.y = .89
	body.add_child(collision)
	body.position = Vector3(40, 1.98, -2.5)
	body.collision_layer = 2
	body.floor_snap_length = .36
	body.floor_max_angle = deg_to_rad(49.)
	body.collision_mask = 1 | Canoe.HULL_LAYER
	body.platform_floor_layers = Canoe.HULL_LAYER
	body.platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	add_child(body)
	return body


func _release_walk(repositioning := false) -> void:
	voyage.reset_view()
	ecology.set_walker(null)
	if not repositioning:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if walker != null:
		walker.queue_free()
		walker = null


func _physics_process(delta: float) -> void:
	if trial != null:
		_trial_step(delta)
	if walker == null or voyage.busy() or (campaign and campaign.busy()):
		return
	var axis := Input.get_vector("move_left","move_right","move_forward","move_back")
	var dir := Vector3(axis.x,0,axis.y).rotated(Vector3.UP,camera.rotation.y)
	var pace := campaign.pace() if campaign else (6.7 if Input.is_action_pressed("sprint") else 3.85)
	var old := walker.position
	var jump: bool = Input.is_action_just_pressed("jump") and (not campaign or campaign.fauna.stun<=0.)
	if campaign:
		campaign.controls.move_direction = dir
		campaign.vehicles.before_step(dir,jump)
	_step(walker,(campaign.move_velocity(dir) if campaign else dir * pace),delta,jump)
	if campaign:
		campaign.vehicles.after_step(old,delta)
	if not campaign:
		camera.position = walker.position + Vector3.UP*(1.62+.026*axis.length()*sin(elapsed*11))


func _step(body: CharacterBody3D, vel: Vector3, delta: float, jump: bool) -> void:
	var previous_y := body.position.y
	var on_boat_deck: bool = campaign != null and body == walker and campaign.skiff.mode == 1
	var current := Vector3.ZERO if on_boat_deck else flow.current(body.position)
	if campaign and body==walker and campaign.ride and campaign.water.beached:
		# No steering, currents or propulsion once the board touches land.
		var drift := Vector2(body.velocity.x,body.velocity.z).move_toward(Vector2.ZERO,delta*22.)
		body.velocity.x = drift.x
		body.velocity.z = drift.y
	else:
		if current.length_squared()>.001:
			vel += current.limit_length(1.45)*.62
		body.velocity.x = move_toward(body.velocity.x,vel.x,delta*22)
		body.velocity.z = move_toward(body.velocity.z,vel.z,delta*22)
	if campaign and body==walker:
		campaign.water.vertical(delta,jump)
	elif jump and (body.is_on_floor() or (body.position.y<=-.25 and body.velocity.y<=1.5)):
		body.velocity.y = 5.5
	elif body.position.y<=-.6:
		var target_vy := (-.7-body.position.y)*4.+.24*sin(elapsed*2.34)
		if body.velocity.y<=maxf(1.2,target_vy):
			body.velocity.y = move_toward(body.velocity.y,target_vy,delta*22.)
		else:
			body.velocity.y -= 15.*delta
	else:
		body.velocity.y -= 15.*delta
	body.move_and_slide()
	if campaign and body==walker:
		campaign.camp.land_on_crown(body,previous_y)


func _trial_step(delta: float) -> void:
	trial_time += delta
	var offset: Vector2 = ROUTE[waypoint] - Vector2(trial.position.x,trial.position.z)
	_step(trial,Vector3(offset.x,0,offset.y).limit_length()*3.85,delta,false)
	if waypoint>=25 and trial.position.y<=10.04:
		print("WALK FAIL wet bank ",trial.position)
		issue = true
		trial.queue_free()
		trial = null
		return
	if offset.length() < .27:
		waypoint += 1
		trial_time = 0.0
		if waypoint == 22:
			print("WALK PASS camp -> landing -> pier -> camp -> hill trail -> arena -> west edge")
			trial.position = Vector3(3,1.68,-13.5)
			trial.velocity = Vector3.ZERO
	if trial_time > 7.0 or trial.position.y < .60:
		print("WALK FAIL segment=",waypoint," at ",trial.position)
		issue = true
	elif waypoint == ROUTE.size():
		print("WALK PASS beach -> shelf -> cave -> spring bank ",trial.position)
	else:
		return
	trial.queue_free()
	trial = null


func _spring() -> ShaderMaterial:
	for entry: Array in [[Vector3(-31,13.1,-27), "91d5de", 4.6,16.], [Vector3(-24,13,-34), "ffcf96", 2.34,11.],
			[Vector3(-34,12,-15), "99dcce", 2.5,11.], [Vector3(-28,13,-7),"ffd199",2.3,8.]]:
		var lamp := OmniLight3D.new()
		lamp.position = entry[0]
		lamp.light_color = Color(entry[1])
		lamp.light_energy = entry[2]
		lamp.light_specular = .18
		lamp.omni_range = entry[3]
		add_child(lamp)
	var pool := MeshInstance3D.new()
	var patch := PlaneMesh.new()
	patch.size = Vector2(10.7,8.)
	patch.subdivide_width = 52
	patch.subdivide_depth = 39
	pool.mesh = patch
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var foam := ShaderMaterial.new()
	foam.shader = preload("spring.gdshader")
	foam.set_shader_parameter("grain",preload("grain.res"))
	foam.set_shader_parameter("impact",true)
	pool.material_override = foam
	pool.position = Vector3(-30.4,.115,3.36)
	add_child(pool)
	var mist := CPUParticles3D.new()
	mist.amount = 184
	mist.position = pool.position
	mist.lifetime = .97
	mist.preprocess = 1.
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(1.87,.04,.52)
	mist.direction = Vector3.UP
	mist.spread = 63.
	mist.gravity = Vector3(0,-9.8,0)
	mist.initial_velocity_min = 2.6
	mist.initial_velocity_max = 5.9
	mist.scale_amount_min = .25
	mist.scale_amount_max = 1.23
	mist.scale_amount_curve = Curve.new()
	mist.scale_amount_curve.add_point(Vector2(0,1))
	mist.scale_amount_curve.add_point(Vector2(.87,0))
	var bead := SphereMesh.new()
	bead.radius = .069
	bead.height = .164
	bead.radial_segments = 5
	bead.rings = 3
	var pearl := StandardMaterial3D.new()
	pearl.albedo_color = Color("dcffff")
	pearl.emission_enabled = true
	pearl.emission = Color("93c9d6")
	bead.material = pearl
	mist.mesh = bead
	add_child(mist)
	return foam
