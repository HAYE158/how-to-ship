extends Node3D
## Disposable world-space cues. No damage, inventory or persistent timers.
const GRAIN = preload("grain.res")
const SEA = preload("boss_water.gdshader")
const SAND = preload("boss_sand.gdshader")
const UP := Vector3.UP
var run
var art
var debris: Array[Dictionary] = []
var lanes_made := 0
var chip := SphereMesh.new()
var breaker_patch: MeshInstance3D


func setup(host) -> void:
	run = host
	art = host.art
	chip.radial_segments = 5
	chip.rings = 2
	var mat := StandardMaterial3D.new()
	mat.roughness = .93
	mat.vertex_color_use_as_albedo = true
	chip.material = mat


## Probe from `top` so callers can resolve ledges above the 3.4 m beach ceiling.
func ground(at: Vector3, top := 3.4) -> Vector3:
	var hit: Dictionary = run.ray(Vector3(at.x,top,at.z),Vector3(at.x,-1.,at.z))
	at.y = maxf(.13, hit.position.y) if hit else .13
	return at


func grains(at: Vector3, radius: float, speed: float, wet := false, count := 175) -> void:
	var spray := CPUParticles3D.new()
	spray.mesh = chip
	spray.amount = count
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.lifetime = .88
	spray.one_shot = true
	spray.explosiveness = .86
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	spray.emission_ring_axis = UP
	spray.emission_ring_height = .07
	spray.emission_ring_radius = radius
	spray.emission_ring_inner_radius = radius*.74
	spray.direction = UP
	spray.spread = 57.
	spray.gravity = -UP*12.
	spray.initial_velocity_min = speed*.26
	spray.initial_velocity_max = speed
	spray.scale_amount_min = .011
	spray.scale_amount_max = .078 if wet else .041
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color("5fd7e6" if wet else "c69a64"),Color("edfff9" if wet else "ffe3aa")])
	spray.color_initial_ramp = ramp
	spray.finished.connect(spray.queue_free)
	add_child(spray)
	spray.position = at
	spray.emitting = true


func ripple(at: Vector3, radius: float, tint := "a5f4f3", life := .91) -> void:
	var ring := art.circle(self, at+UP*.05, radius, tint) as MeshInstance3D
	debris.append({"mesh":ring, "age":0., "life":life})


func tick(dt: float) -> void:
	for i in range(debris.size()-1,-1,-1):
		var d := debris[i]
		d.age += dt
		var t := clampf(d.age/d.life,0.,1.)
		d.mesh.scale = Vector3.ONE*(.24+.76*sqrt(t))
		d.mesh.transparency = t*t
		if t>=1.:
			d.mesh.queue_free()
			debris.remove_at(i)


func _grid(rows: int, columns: int, verts: PackedVector3Array, uv: PackedVector2Array, mat: Material) -> MeshInstance3D:
	var indices := PackedInt32Array()
	for i in rows:
		for j in columns:
			var k := i*(columns+1)+j
			var l := k+columns+1
			indices.append_array(PackedInt32Array([k,l,k+1,k+1,l,l+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	# Derivatives on the indexed grid avoid expanding every triangle for SurfaceTool.
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for i in rows+1:
		for j in columns+1:
			var k := i*(columns+1)+j
			var across := verts[k+int(j<columns)]-verts[k-int(j>0)]
			var along := verts[k+(columns+1)*int(i<rows)]-verts[k-(columns+1)*int(i>0)]
			normals[k] = across.cross(along).normalized()
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = mat
	obj.extra_cull_margin = 1.
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)
	return obj


func _material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("grain", GRAIN)
	return mat


func dune(at: Vector3, yaw: float, scale_factor := 1.) -> MeshInstance3D:
	# A continuous elliptical berm, built on the actual sloping beach. UV.y stores
	# displaced sand depth, so settling does not flatten or rotate the beach itself.
	var pts := PackedVector3Array()
	var uv := PackedVector2Array()
	# Only interpolate elevation between samples on the same radial spoke.
	var rim := PackedFloat32Array()
	for i in 13:
		var u := i/12.
		for j in 97:
			var a := j*TAU/96.
			var lobes := .068*sin(7*a)+.047*sin(4*a)+.025*cos(15*a)
			var axis := Vector3(cos(a),0,sin(a)).rotated(UP,yaw)
			var rad := (.76 + 1.97*u + lobes) * (1.+.23*cos(a)*cos(a))
			var p := at + axis*rad*scale_factor
			if i%4==0:
				rim.append(ground(p).y)
			else:
				rim.append(0.)
			pts.append(p)
			uv.append(Vector2(u,lobes))
	for i in 13:
		for j in 97:
			var k := i*97+j
			var u := uv[k].x
			var a := j*TAU/96.
			var lobes := uv[k].y
			var p := pts[k]
			var base := k-i%4*97
			p.y = lerpf(rim[base],rim[mini(base+388,rim.size()-1)],float(i%4)*.25)
			var ridge := .36 + .047*cos(6*a)
			var width := .21 if u < ridge else .32
			var h := (.44 + lobes + .064*sin(3*a)) * exp(-pow((u-ridge)/width,2.))
			h *= smoothstep(.13,.37,p.y)*scale_factor*(1.-smoothstep(.85,1.,u))
			pts[k] = p + UP*h
			uv[k] = Vector2(u,h)
	var obj := _grid(12,96,pts,uv,_material(SAND))
	# Use sculpted normals even when contracted.
	obj.material_override.set_shader_parameter("raised",-1.)
	return obj


# Replace only a grid-aligned square of the bay. Sharing its material keeps
# the tide, light, plankton, depth tint and ordinary ripples in phase.
func breaker(at: Vector3) -> MeshInstance3D:
	var sea: MeshInstance3D = run.map.get_node("Water")
	var bay: PlaneMesh = sea.mesh
	var step := bay.size.x/(bay.subdivide_width+1)
	var centre := Vector2(at.x,at.z).snapped(Vector2.ONE*step)
	const CELLS := 21 # Odd like Bay. Half-width covers the outer crest and its slope.
	var width := CELLS*step
	if not breaker_patch:
		var grid := PlaneMesh.new()
		grid.size = Vector2.ONE*width
		grid.subdivide_width = CELLS*10-1
		grid.subdivide_depth = grid.subdivide_width
		grid.material = bay.material
		breaker_patch = MeshInstance3D.new()
		breaker_patch.mesh = grid
		breaker_patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		breaker_patch.extra_cull_margin = 3.
		add_child(breaker_patch)
	breaker_patch.global_position = Vector3(centre.x,0.,centre.y)
	breaker_patch.set_instance_shader_parameter("breaker_grid",Vector4(centre.x,centre.y,width*.5,step))
	breaker_patch.show()
	sea.set_instance_shader_parameter("breaker_grid",Vector4(centre.x,centre.y,-width*.5,step))
	return breaker_patch


func clear_breaker() -> void:
	if breaker_patch and breaker_patch.visible:
		breaker_patch.hide()
		run.map.get_node("Water").set_instance_shader_parameter("breaker_grid",Vector4.ZERO)


func _exit_tree() -> void:
	if is_instance_valid(run) and is_instance_valid(run.map):
		clear_breaker()


func water(blade: bool) -> MeshInstance3D:
	var pts := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in 17:
		var u := i/16.
		for j in 97:
			var t := j/96.
			var a := t*TAU
			if blade:
				var x := t*2.-1.
				pts.append(Vector3(x*1.69,.09+u*(1.-x*x*.82)*1.35,.94*x*x - .41*sin(PI*u)))
			else:
				var r := 1.27+3.18*u+.12*sin(5*a+u)
				pts.append(Vector3(cos(a)*r,.21*sin(3*a+u*4)+.61*u*u,sin(a)*r))
			uv.append(Vector2(t,u))
	var mat := _material(SEA)
	mat.set_shader_parameter("blade",blade)
	return _grid(16,96,pts,uv,mat)


func _light(tint: String, opacity: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(tint,opacity)
	return mat


func boundary(at: Vector3, r: float, shadow := false, top := 3.4) -> MeshInstance3D:
	var pts := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in 2:
		for j in 121:
			var a := TAU*j/120.
			var radius := r if i else (.001 if shadow else r-.099-.078*pow(maxf(0.,cos(20*a)),8))
			var p := ground(at+Vector3(cos(a),0,sin(a))*radius, top)
			pts.append(p+UP*(.032 if shadow else .065))
			uv.append(Vector2(j/120.,i))
	return _grid(1,120,pts,uv,_light("462536" if shadow else "ffbc38",.58 if shadow else .97))


# A closed strip with five radial samples per spoke. Sample once, then lift and land the same grid.
func seal_band(at: Vector3, radius: float, half_width: float, top: float, mat: Material, at_sea := false) -> MeshInstance3D:
	var pts := PackedVector3Array()
	var uv := PackedVector2Array()
	const STEPS := 144
	for i in 9:
		var u := 1.-absf(float(i)/4.-1.)
		for j in STEPS+1:
			var turn := float(j)/STEPS
			var axis := Vector3(cos(TAU*turn),0,sin(TAU*turn))
			var p := at+axis*(radius+(2.*u-1.)*half_width)
			if not at_sea:
				p = ground(p,top)
			pts.append(p+UP*.072)
			uv.append(Vector2(turn,float(i)/4.))
	var ribbon := _grid(8,STEPS,pts,uv,mat)
	ribbon.extra_cull_margin = 8.
	return ribbon


func lane(at: Vector3, dir: Vector3, length: float, width: float, tint: String) -> Node3D:
	lanes_made += 1
	var root := Node3D.new()
	add_child(root)
	for side in [-1.,1.]:
		var pts := PackedVector3Array()
		var uv := PackedVector2Array()
		for i in 2:
			for j in 49:
				var p: Vector3 = at+dir*length*(j/48.)+dir.cross(UP)*side*(width-.064*i)
				pts.append(ground(p)+UP*.06 if p.y<10. else p+UP*.08)
				uv.append(Vector2(j/48.,i))
		_grid(1,48,pts,uv,_light(tint,.87)).reparent(root)
	return root
