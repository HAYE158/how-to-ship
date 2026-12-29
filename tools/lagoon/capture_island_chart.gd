extends SceneTree
## Captures a true North-up orthographic overhead view and terrain height grid of Coconut Bay
## so build_island_chart.py can render a pixel-accurate hand-drawn nautical chart.
const OUT_DIR := "res://.checks/lagoon/chart/"
const CAM_CENTER := Vector3(-15.0, 180.0, 2.0)
const ORTHO_SIZE := 272.0
const CAPTURE_PX := 1024
const GRID_RES := 256
const SHALLOW_MAX_DEPTH := -2.2


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var packed: PackedScene = load("res://assets/岛屿/lagoon_island/main.tscn")
	var world: Node3D = packed.instantiate()
	world.set_meta("forage_check", true)
	root.add_child(world)
	world.tour = false
	for _i in 4:
		await physics_frame
		await process_frame

	if "--board-only" not in OS.get_cmdline_user_args():
		await _capture_images(world)

	var space := world.get_world_3d().direct_space_state
	var heights := []
	var shallow_flags := []
	var land_min_x := INF
	var land_max_x := -INF
	var land_min_z := INF
	var land_max_z := -INF
	var wz = world.get("water_zones")
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	for gz in GRID_RES:
		var row_h := []
		var row_s := []
		var vz := (float(gz) + 0.5) / float(GRID_RES)
		var wz_pos := CAM_CENTER.z + (vz - 0.5) * ORTHO_SIZE
		for gx in GRID_RES:
			var ux := (float(gx) + 0.5) / float(GRID_RES)
			var wx_pos := CAM_CENTER.x + (ux - 0.5) * ORTHO_SIZE
			q.from = Vector3(wx_pos, 90.0, wz_pos)
			q.to = Vector3(wx_pos, -40.0, wz_pos)
			var hit := space.intersect_ray(q)
			var y := -12.0
			if not hit.is_empty():
				y = float(hit.position.y)
				if y > 0.05:
					land_min_x = minf(land_min_x, wx_pos)
					land_max_x = maxf(land_max_x, wx_pos)
					land_min_z = minf(land_min_z, wz_pos)
					land_max_z = maxf(land_max_z, wz_pos)
			row_h.append(snappedf(y, 0.01))
			var is_shallow := 0
			if y <= 0.05 and wz != null:
				if wz.depth_at(Vector3(wx_pos, 0.0, wz_pos)) == 0:
					is_shallow = 1
				elif y > SHALLOW_MAX_DEPTH:
					is_shallow = 1
			row_s.append(is_shallow)
		heights.append(row_h)
		shallow_flags.append(row_s)

	_save_board_zone(heights,shallow_flags)
	var meta := {
		"center_x": CAM_CENTER.x,
		"center_z": CAM_CENTER.z,
		"ortho_size": ORTHO_SIZE,
		"grid_res": GRID_RES,
		"capture_px": CAPTURE_PX,
		"land_bounds": [land_min_x, land_min_z, land_max_x, land_max_z],
		"heights": heights,
		"shallow": shallow_flags,
		"landmarks": [
			{"name": "篝火营地", "x": 41.6, "z": -3.5},
			{"name": "兔子教练", "x": 37.75, "z": -6.28},
			{"name": "木舟栈桥", "x": 33.7, "z": 13.68},
			{"name": "山巅平台", "x": -30.4, "z": -30.4},
			{"name": "落潮沙滩", "x": 38.6, "z": -1.32},
			{"name": "瀑布洞口", "x": -26.9, "z": -9.0},
			{"name": "西岸潮池", "x": -113.0, "z": 3.65},
			{"name": "沉船海岸", "x": 59.2, "z": 59.45},
			{"name": "小屋地基", "x": 30.3, "z": -15.5},
			{"name": "林间树径", "x": 31.87, "z": -28.57},
			{"name": "北坡观景台", "x": -32.35, "z": -43.97},
		],
	}
	var f := FileAccess.open(OUT_DIR + "chart_data.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(meta))
	f.close()
	print("CHART-CAPTURE OK land_bounds=", meta.land_bounds, " out=", OUT_DIR)
	quit(0)


# Match build_island_chart.py's outer coastal contour (48 chart pixels).
# Pad the sampled shelf so the chart crop doesn't cut off the east cape.
func _save_board_zone(heights: Array, shallow: Array) -> void:
	const R := 48 * GRID_RES / CAPTURE_PX
	var side := GRID_RES + 2 * R
	var zone := Image.create_empty(side, side, false, Image.FORMAT_L8)
	zone.set_meta("chart_cells",GRID_RES)
	zone.fill(Color.BLACK)
	for z in GRID_RES:
		for x in GRID_RES:
			if shallow[z][x]:
				zone.set_pixel(x+R,z+R,Color.WHITE)
			if heights[z][x] <= .08:
				continue
			for dz in range(-R,R+1):
				var span := floori(sqrt(R*R-dz*dz))
				zone.fill_rect(Rect2i(x+R-span,z+R+dz,2*span+1,1),Color.WHITE)
	var result := ResourceSaver.save(zone,"res://assets/岛屿/lagoon_island/board_zone.res",ResourceSaver.FLAG_COMPRESS)
	assert(result==OK)


func _capture_images(world: Node3D) -> void:
	var env_node: WorldEnvironment = world.get_node("Environment")
	if env_node and env_node.environment:
		env_node.environment.fog_enabled = false
		env_node.environment.ssao_enabled = false
		env_node.environment.adjustment_contrast = 1.04
		env_node.environment.adjustment_saturation = 1.02

	var sun: DirectionalLight3D = world.get_node_or_null("Sun")
	if sun:
		sun.rotation_degrees = Vector3(-56.0, -38.0, 0.0)
		sun.light_energy = 1.45
		sun.directional_shadow_max_distance = 320.0

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = ORTHO_SIZE
	cam.near = 1.0
	cam.far = 360.0
	cam.position = CAM_CENTER
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	world.add_child(cam)
	cam.current = true
	if world.get("ecology") and world.ecology.get("hud"):
		world.ecology.hud.hide()

	for _i in 8:
		await process_frame

	var img := root.get_texture().get_image()
	var w := img.get_width()
	var h := img.get_height()
	if w != h:
		var side := mini(w, h)
		var sx := (w - side) / 2
		var sy := (h - side) / 2
		img = img.get_region(Rect2i(sx, sy, side, side))
	if img.get_width() != CAPTURE_PX:
		img.resize(CAPTURE_PX, CAPTURE_PX, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	var raw_path := ProjectSettings.globalize_path(OUT_DIR + "overhead_raw.png")
	img.save_png(raw_path)

	# Build a second pass without the water mesh to expose shallow seabed contours accurately.
	var water_node: Node3D = world.get_node_or_null("Water")
	if water_node:
		water_node.visible = false
	for _i in 3:
		await process_frame
	var dry_img := root.get_texture().get_image()
	var dw := dry_img.get_width()
	var dh := dry_img.get_height()
	if dw != dh:
		var side := mini(dw, dh)
		dry_img = dry_img.get_region(Rect2i((dw - side) / 2, (dh - side) / 2, side, side))
	if dry_img.get_width() != CAPTURE_PX:
		dry_img.resize(CAPTURE_PX, CAPTURE_PX, Image.INTERPOLATE_LANCZOS)
	dry_img.convert(Image.FORMAT_RGB8)
	dry_img.save_png(ProjectSettings.globalize_path(OUT_DIR + "overhead_dry.png"))
	if water_node:
		water_node.visible = true
