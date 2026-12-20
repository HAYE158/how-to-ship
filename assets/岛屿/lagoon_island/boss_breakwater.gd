extends Node3D
## Local, clock-driven effects. Cancel by freeing the current move's VFX root.
const SURGE := preload("boss_surge.gdshader")
const POWDER := preload("boss_powder.gdshader")
const DROPS := preload("boss_droplets.gdshader")
const BUBBLE := preload("boss_bubble.gdshader")
const UP := Vector3.UP
const BUBBLES := 63
const SPOKES := 144
const ROLLS := [0.035, .19, .34, .48, .59, .69, .76, .83, .9]
var sheets: Array[MeshInstance3D] = []
var droplets: MultiMeshInstance3D
var boiling: MultiMeshInstance3D
var circles: MultiMeshInstance3D
var dust: MultiMeshInstance3D
var sound_index := 0
var bubble_paths: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()


func _batch(count: int, mesh: Mesh, material: Material, custom: bool) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_custom_data = custom
	group.instance_count = count
	group.mesh = mesh
	node.multimesh = group
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-8.,-1.,-8.),Vector3(16.,9.,16.))
	add_child(node)
	return node


func _spray(amount: int, sand: bool) -> void:
	var drop := SphereMesh.new()
	drop.radial_segments = 6
	drop.rings = 3
	drop.radius = 1.
	drop.height = 2.
	var spray := ShaderMaterial.new()
	spray.shader = DROPS
	spray.set_shader_parameter("sand",sand)
	droplets = _batch(amount,drop,spray,true)
	for i in amount:
		droplets.multimesh.set_instance_transform(i,Transform3D.IDENTITY)
		droplets.multimesh.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	droplets.hide()


func prepare_dust(fx, at: Vector3) -> void:
	position = at
	rng.seed = 8703
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	dust = _batch(96,quad,fx._material(POWDER),true)
	dust.hide()
	_spray(720,true)
	for i in 96:
		var band := float(i%3)*.5
		var az := (i+rng.randf_range(-.5,.5))/96.
		var axis := Vector3(cos(TAU*az),0.,sin(TAU*az))
		var p: Vector3 = fx.ground(at+axis*rng.randf_range(1.22,1.83))
		var edge: Vector3 = fx.ground(at+axis*3.1)
		var wet := 1.-smoothstep(.14,.35,edge.y)
		dust.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,p-at))
		dust.multimesh.set_instance_custom_data(i,Color(az,rng.randf(),band,wet))


func impact(seconds: float) -> void:
	if dust:
		droplets.visible = seconds<.91
		droplets.material_override.set_shader_parameter("phase",seconds)
		dust.visible = seconds < 2.12
		if dust.visible:
			dust.material_override.set_shader_parameter("elapsed",seconds)


func prepare_sea(fx, at: Vector3) -> void:
	position = at
	rng.seed = 8071
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	for j in 19:
		for i in SPOKES+1:
			var u := j/18.
			var a := float(i)/SPOKES
			verts.append(Vector3(cos(a*TAU),u,sin(a*TAU)))
			uv.append(Vector2(a,u))
	var first: MeshInstance3D = fx._grid(18,SPOKES,verts,uv,fx._material(SURGE))
	first.reparent(self,false)
	for i in 4:
		var layer := first
		if i>0:
			layer = MeshInstance3D.new()
			layer.mesh = first.mesh
			layer.material_override = fx._material(SURGE)
			add_child(layer)
		layer.extra_cull_margin = 7.
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.material_override.set_shader_parameter("layer",i)
		layer.visible = i==0
		sheets.append(layer)
	var sphere := SphereMesh.new()
	sphere.radius = 1.
	sphere.height = 2.
	sphere.radial_segments = 16
	sphere.rings = 8
	var soap := ShaderMaterial.new()
	soap.shader = BUBBLE
	boiling = _batch(BUBBLES,sphere,soap,false)
	var ring := TorusMesh.new()
	ring.rings = 24
	ring.ring_segments = 4
	ring.inner_radius = .93
	ring.outer_radius = 1.
	var pale := StandardMaterial3D.new()
	pale.albedo_color = Color("bcfffa")
	pale.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	circles = _batch(BUBBLES,ring,pale,false)
	for i in BUBBLES:
		var a := float(i%7)*TAU/7.+rng.randf_range(-.39,.39)
		var p := Vector3(cos(a),0.,sin(a))*rng.randf_range(.34,1.97)
		# Progressively denser clusters, with a few large surface blisters.
		var birth := .88*pow(float(i)/BUBBLES,.72)
		bubble_paths.append({"at":p, "birth":birth, "life":rng.randf_range(.115,.188),
			"r":rng.randf_range(.088,.193)*(1.56 if i%6==0 else 1.)})
	_spray(940,false)
	boiling.multimesh.visible_instance_count = 0
	circles.multimesh.visible_instance_count = 0


func boil(t: float, sound: Node) -> void:
	var count := 0
	var wakes := 0
	for b in bubble_paths:
		var u: float = (t-b.birth)/b.life
		if u<0. or u>1.64:
			continue
		if u<1.:
			var r: float = b.r*(.64+.36*smoothstep(.0,.67,u))
			var p: Vector3 = b.at + Vector3(.055*sin(u*5.+b.at.z),r*(1.72*u-.98),.024*cos(u*5.))
			var pose := Basis.IDENTITY.scaled(Vector3(r,r*(1.08-.37*u),r))
			boiling.multimesh.set_instance_transform(count,Transform3D(pose,p))
			count += 1
		else:
			var f := (u-1.)/.64
			var r: float = b.r*(.93+1.94*f)
			var pose := Basis.IDENTITY.scaled(Vector3(r,.19,r))
			circles.multimesh.set_instance_transform(wakes,Transform3D(pose,b.at+UP*(.044-.11*f*f)))
			wakes += 1
	boiling.multimesh.visible_instance_count = count
	circles.multimesh.visible_instance_count = wakes
	sheets[0].material_override.set_shader_parameter("phase",t)
	if sound_index<ROLLS.size() and t>=ROLLS[sound_index]:
		var pop = sound.play_at("splash_small",position,-8.+4.*t,14.,true)
		if pop:
			pop.pitch_scale = rng.randf_range(.62,1.22)
			tree_exiting.connect(pop.queue_free)
		sound_index += 1


func surge(t: float, height: float, returning: bool) -> void:
	boiling.hide()
	circles.hide()
	sheets[0].hide()
	for i in range(1,4):
		var layer := sheets[i]
		layer.visible = t<.86 and (i!=1 or (not returning and t<.7))
		if layer.visible:
			layer.material_override.set_shader_parameter("phase",t)
			layer.material_override.set_shader_parameter("lift",maxf(.05,height))
			layer.material_override.set_shader_parameter("returning",returning)
	droplets.visible = t<.86
	droplets.material_override.set_shader_parameter("phase",t)
	droplets.material_override.set_shader_parameter("returning",returning)
