extends Node3D
## Sight lines, weather and one-run discoveries share the exploration clock.
const Items := preload("res://scripts/prototype/shore_items.gd")
const LEDGE := Vector3(-32.35,33.24,-43.97)
const LANDMARKS := [Vector3(-113,8,-3.2),Vector3(40,4,-7),Vector3(53,3,63.3)]
const Ecology := preload("ecology.gd")
const Trails := preload("exploration.gd")
var life: Ecology
var trails: Trails
var book := preload("logbook.gd").new()
var fishing := preload("night_fishing.gd").new()
var sky: ShaderMaterial
var sun: DirectionalLight3D
var env: Environment
var ground: ShaderMaterial
var creek := ShaderMaterial.new()
var shower := ShaderMaterial.new()
var rain := MultiMeshInstance3D.new()
var lid: Node3D
var chest: Node3D
var branch: Node3D
var gate: Node3D
var barrier := StaticBody3D.new()
var shortcut := false
var sheltered := false
var focus := -1
var preview := -1.
var storm := 0.
var night := 0.
var previous_light := Vector4(-1.,-1.,-1.,-1.)


func setup(scene: Node3D) -> void:
	life = scene.ecology
	trails = scene.trails
	var island := scene.get_node("Island")
	lid = island.get_node("ChartLid")
	chest = island.get_node("FlotsamChest")
	branch = island.get_node("RainBranch")
	gate = island.get_node("RootGate")
	ground = island.get_node("Terrain").mesh.surface_get_material(0)
	creek.shader = preload("brook.gdshader")
	creek.set_shader_parameter("grain",preload("grain.res"))
	island.get_node("RainCreek").material_override = creek
	env = scene.get_node("Environment").environment
	sky = env.sky.sky_material
	sun = scene.get_node("Sun")
	add_child(barrier)
	barrier.position = gate.position+Vector3.UP*1.16
	var fence := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(.42,2.54,3.13)
	fence.shape = shape
	barrier.add_child(fence)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(book)
	book.visibility_changed.connect(_reading)
	add_child(fishing)
	fishing.setup(life)
	var drops := MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.instance_count = 5100
	var streak := QuadMesh.new()
	streak.size = Vector2(.026,.48)
	shower.shader = preload("rain.gdshader")
	streak.material = shower
	drops.mesh = streak
	rain.multimesh = drops
	rain.custom_aabb = AABB(-Vector3.ONE*260.,Vector3.ONE*520.)
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)


func _reading() -> void:
	life.hud.visible = life.walking and not book.visible
	if life.hand:
		life.hand.visible = life.hud.visible


func reset_view() -> void:
	book.hide()
	fishing.leave()
	_end_focus()


func busy() -> bool:
	var boat_busy: bool = fishing.mode == fishing.Mode.ROW if life.journey else fishing.mode != 0
	return book.visible or boat_busy


func _end_focus() -> void:
	if focus>=0:
		life.cam.fov = 67.
		focus = -1


func _at_ledge() -> bool:
	return life.player.position.distance_to(LEDGE)<2.32 and life.player.position.y>32.86


func sync_chest_lid() -> void:
	if is_instance_valid(lid):
		lid.rotation.x = -1.95 if book.owned[0] else 0.0


func try_open_chest() -> bool:
	if book.owned[0] or life.player.position.distance_to(chest.position) >= 2.51:
		return false
	if life.receive(Items.Id.TREE_FRUIT):
		create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(lid, "rotation:x", -1.95, 0.65)
		book.unlock(0)
		if life.journey != null:
			life.journey.tone(710, 0.16)
			life.journey.notice("开启漂流箱 · 获得果实并收录《退潮以前》", 2.8)
	return true


func action(event: InputEvent) -> bool:
	var key := 0
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.physical_keycode
	if book.visible:
		if key in [KEY_TAB, KEY_RIGHT, KEY_D]:
			book.flip(1)
		elif key in [KEY_LEFT, KEY_A]:
			book.flip(-1)
		elif key in [KEY_N,KEY_ESCAPE] or (event is InputEventMouseButton and event.pressed):
			book.hide()
		return not key in [KEY_F,KEY_F1,KEY_F2,KEY_F3,KEY_F4,KEY_U,KEY_I,KEY_Y,KEY_B,KEY_C,KEY_G,KEY_O,KEY_P,KEY_R]
	if key==KEY_T:
		var seconds := fmod(trails.time,trails.DAY)
		var next := 220. if seconds<200. else (335. if seconds<310. else (650. if seconds<trails.SUNSET else trails.DAY+2.))
		trails.time += next-seconds
		trails._update_day()
		trails._update_tide()
		return true
	if not life.walking:
		return false
	if fishing.action(event):
		return true
	if fishing.mode == fishing.Mode.ROW or (not life.journey and fishing.mode != 0):
		return event is InputEventMouseMotion
	if key==KEY_N:
		book.toggle()
		return true
	if key==(KEY_TAB if life.journey else KEY_V) and _at_ledge():
		focus = (focus+1)%4
		if focus==3:
			_end_focus()
		else:
			life.cam.look_at(LANDMARKS[focus])
			life.cam.fov = [14.,20.,12.][focus]
		return true
	if key==KEY_E and try_open_chest():
		return true
	return false


func _weather(t: float) -> void:
	storm = smoothstep(160.,200.,t)*(1.-smoothstep(265.,310.,t))
	var runoff := smoothstep(175.,275.,t)*(1.-smoothstep(365.,515.,t))
	var dusk := smoothstep(485.,560.,t)*(1.-smoothstep(560.,630.,t))+smoothstep(1120.,1160.,t)*(1.-smoothstep(1160.,1200.,t))
	night = smoothstep(565.,625.,t)*(1.-smoothstep(1140.,1200.,t))
	if night>0.:
		trails.sea.set_shader_parameter("drift_time",t)
	var lighting := Vector4(storm,night,dusk,runoff)
	if lighting!=previous_light:
		previous_light = lighting
		_set_light(dusk,runoff)
	branch.visible = t>=trails.BRANCH_START and t<525.


func _set_light(dusk: float,runoff: float) -> void:
	sky.set_shader_parameter("storm",storm)
	sky.set_shader_parameter("dusk",dusk)
	sky.set_shader_parameter("night",night)
	ground.set_shader_parameter("wetness",maxf(runoff,storm))
	trails.sea.set_shader_parameter("storm",storm)
	trails.sea.set_shader_parameter("night",night)
	creek.set_shader_parameter("runoff",runoff)
	rain.visible = storm>.01
	shower.set_shader_parameter("strength",storm)
	sun.light_energy = 1.64-.92*night-1.16*storm-.41*dusk
	sun.light_color = Color(1,.917,.789).lerp(Color("ff9461"),dusk).lerp(Color("93c1ff"),night).lerp(Color("c0deff"),storm)
	env.ambient_light_color = Color(.823,.92,1).lerp(Color("78a5e6"),night)
	env.ambient_light_energy = .46-.09*night+.057*storm
	env.fog_light_color = Color(.69,.857,.91).lerp(Color("f49265"),dusk).lerp(Color("183354"),night).lerp(Color("759399"),storm)
	env.fog_density = .00069+.0042*storm+.0008*night


func _physics_process(delta: float) -> void:
	var t := preview if preview>=0. else fmod(trails.time,trails.DAY)
	_weather(t)
	fishing.update(delta,t,t>=trails.SUNSET,trails.day)
	trails.sea.set_shader_parameter("moon_school",float(fishing.night and fishing.caught_day!=fishing.day))
	var hull := fishing.boat.position
	trails.sea.set_shader_parameter("paddle_wake",Vector3(hull.x,hull.z,clampf(fishing.speed*.5,0.,1.)))
	sheltered = false
	if not life.walking or busy():
		return
	var pos := life.player.position
	sheltered = absf(pos.x-20.45)<2. and absf(pos.z+17.2)<2.15 and pos.y<3.
	if not shortcut and (sheltered or pos.distance_to(Vector3(17.72,2.,-20.31))<2.25):
		shortcut = true
		barrier.collision_layer = 0
		create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).tween_property(gate,"position:y",-1.2,.64)
	if _at_ledge():
		if not book.owned[1]:
			book.unlock(1)
	elif focus>=0:
		_end_focus()
