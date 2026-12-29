extends SceneTree
## T-34 正交相机渲染脚本：加载手枪/步枪/狙击枪实机模型，按 AABB 自动居中并生成透明 PNG 物品栏图标。
## 运行方式（窗口化 Forward+ 渲染）：
##   Godot_v4.7.2-stable_win64_console.exe --path <proj> --script res://tools/render_firearm_icons.gd

## 仅生成原装或蟹骨手枪时，分别追加 -- --plain-pistol 或 -- --crab-pistol
const CRAB_PISTOL := {
	"scene": "res://assets/道具/pistol.tscn",
	"out": "res://assets/UI/item_icons/crab_pistol.png",
	"pad": 1.04,
}
const ICON_SIZE := 256
const TARGETS := [
	{"scene": "res://assets/道具/pistol.tscn", "out": "res://assets/UI/item_icons/pistol.png", "pad": 1.04},
	{"scene": "res://assets/道具/rifle.tscn", "out": "res://assets/UI/item_icons/rifle.png", "pad": 1.18},
	{"scene": "res://assets/道具/sniper.tscn", "out": "res://assets/UI/item_icons/sniper.png", "pad": 1.14},
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(ICON_SIZE, ICON_SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c8dce4")
	env.ambient_light_energy = 0.72
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	# 柔和三点光
	var key := DirectionalLight3D.new()
	key.light_color = Color("#fff4df")
	key.light_energy = 1.35
	key.rotation_degrees = Vector3(-34.0, 42.0, 0.0)
	vp.add_child(key)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color("#9ce8d3")
	rim.light_energy = 0.65
	rim.rotation_degrees = Vector3(-18.0, -135.0, 0.0)
	vp.add_child(rim)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#dbeeff")
	fill.light_energy = 0.48
	fill.rotation_degrees = Vector3(22.0, -45.0, 0.0)
	vp.add_child(fill)

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.05
	cam.far = 20.0
	vp.add_child(cam)
	cam.current = true

	var pivot := Node3D.new()
	vp.add_child(pivot)

	var crab_only := OS.get_cmdline_user_args().has("--crab-pistol")
	var targets := [CRAB_PISTOL] if crab_only else TARGETS
	if OS.get_cmdline_user_args().has("--plain-pistol"):
		targets = [TARGETS[0]]
	if OS.get_cmdline_user_args().has("--smith"):
		targets = []
		for variant in ["trigger", "extended"]:
			var target: Dictionary = TARGETS[0].duplicate()
			target.out = "res://assets/UI/item_icons/%s_pistol.png" % variant
			target.variant = variant
			targets.append(target)
	for item in targets:
		var packed := load(item["scene"]) as PackedScene
		assert(packed != null, "Cannot load " + item["scene"])
		var model := packed.instantiate() as Node3D
		if crab_only:
			model.get_node("Body").mesh = load("res://assets/岛屿/lagoon_island/crab_pistol_body.res")
			model.get_node("Slide").mesh = load("res://assets/岛屿/lagoon_island/crab_pistol_slide.res")
		if item.has("variant"):
			model.get_node("Body").mesh = load("res://assets/岛屿/lagoon_island/%s_pistol_body.res" % item.variant)
		pivot.add_child(model)
		# 标准斜 45° 侧视，枪口朝右上方
		model.rotation_degrees = Vector3(14.0, -78.0, 38.0)

		var box := _world_bounds(model)
		var center := box.get_center()
		model.position -= center
		box = _world_bounds(model)
		var extent := maxf(box.size.x, box.size.y)
		cam.size = maxf(extent * float(item["pad"]), 0.15)
		cam.position = Vector3(0.0, 0.0, 3.0)
		cam.look_at(Vector3.ZERO, Vector3.UP)

		await process_frame
		await process_frame
		await process_frame

		var img := vp.get_texture().get_image()
		var abs_out := ProjectSettings.globalize_path(item["out"])
		var err := img.save_png(abs_out)
		assert(err == OK, "Failed to save icon: " + abs_out)
		print("Rendered ortho icon: ", item["out"], " size=", img.get_size())

		pivot.remove_child(model)
		model.queue_free()
		await process_frame

	quit(0)


func _world_bounds(node: Node3D) -> AABB:
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.push_front(node)
	var first := true
	var bounds := AABB()
	for m: MeshInstance3D in meshes:
		var b := m.global_transform * m.get_aabb()
		bounds = b if first else bounds.merge(b)
		first = false
	return bounds
