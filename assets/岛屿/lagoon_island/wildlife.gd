extends Node3D
## Ambient gulls use a common mesh, with two rotating wings per bird.
var birds: Array[Node3D] = []
var embers: Array[MeshInstance3D] = []
var seconds := 0.0


func _ready() -> void:
	var wing := _wing()
	var body := SphereMesh.new()
	body.radius = .104
	body.height = .55
	body.radial_segments = 7
	body.rings = 4
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("fff5da")
	body.material = white
	for i in 9:
		var gull := Node3D.new()
		add_child(gull)
		birds.append(gull)
		for side in [-1,1]:
			var flap := MeshInstance3D.new()
			flap.mesh = wing
			flap.scale.x = side
			gull.add_child(flap)
		var breast := MeshInstance3D.new()
		breast.mesh = body
		breast.rotation.x = PI * .5
		gull.add_child(breast)
	var spark := SphereMesh.new()
	spark.radius = .024
	spark.height = .078
	spark.radial_segments = 5
	spark.rings = 2
	var amber := StandardMaterial3D.new()
	amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amber.albedo_color = Color(2.7,1.33,.23)
	spark.material = amber
	for i in 25:
		var ember := MeshInstance3D.new()
		ember.mesh = spark
		ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ember)
		embers.append(ember)


func _wing() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var vertices := PackedVector3Array([
		Vector3(0,0,-.14),Vector3(.49,.21,-.17),Vector3(.54,.19,.038),
		Vector3(0,0,-.14),Vector3(.54,.19,.038),Vector3(0,0,.16),
		Vector3(.49,.21,-.17),Vector3(.54,.19,.038),Vector3(.87,.125,.09),
		Vector3(.49,.21,-.17),Vector3(.87,.125,.09),Vector3(.80,.15,-.09),
		Vector3(.80,.15,-.09),Vector3(.87,.125,.09),Vector3(1.07,.01,.15)
	])
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	for i in vertices.size():
		colors.append(Color(.95,.92,.84) if i<12 else Color(.07,.11,.14))
		normals.append(Vector3.UP)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var feather := StandardMaterial3D.new()
	feather.cull_mode = BaseMaterial3D.CULL_DISABLED
	feather.vertex_color_use_as_albedo = true
	mesh.surface_set_material(0,feather)
	return mesh


func _process(delta: float) -> void:
	seconds += delta
	for i in birds.size():
		var gull := birds[i]
		var flock := i / 3.0
		var angle := seconds*.16+float(i%3)*.16 + floorf(flock)*1.15 + 1.38
		var focus := [Vector3(24,12,8),Vector3(-100,16,16),Vector3(54,12,63)][floori(flock)] as Vector3
		var r := 22.0 + 4.0*(i%3)
		gull.position = focus + Vector3(sin(angle)*r,sin(angle*2.0)*2.0+i%3,cos(angle)*r)
		gull.rotation.y = angle-PI*.5
		gull.rotation.z = -.23+.1*sin(angle)
		var tilt := .38 * sin(seconds*6.5+i) * pow(maxf(0,sin(seconds*1.6+i)),.7)
		gull.get_child(0).rotation.z = -tilt
		gull.get_child(1).rotation.z = tilt
	for i in embers.size():
		var ember := embers[i]
		var age := fposmod(seconds*(.41+.05*(i%6))+i*.618,1)
		var phi := seconds*1.28+i*9.0
		ember.position = Vector3(40.5+.325*cos(phi)+age*age*.78,2.54+age*2.4,-7+.37*sin(phi)+age*.24)
		ember.scale = Vector3.ONE*(.06+.88*sin(age*PI))
