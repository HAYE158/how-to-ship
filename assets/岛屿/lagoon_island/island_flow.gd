extends Node
## Two short-range height fields. Velocity is horizontal, height is measured from the
## graded stream surface. The lake acts as an open boundary at both outlets.
const STONES := [Vector3(-.36,18.,.245),Vector3(.46,15.2,.29),Vector3(-.52,12.3,.33),Vector3(.57,10.06,.34)]
const POOL := Vector3(-30.4,0,3.36)
const BROOK_CENTER := Vector3(15.5,1.0,-14.8)
const STREAM_ACTIVE_DIST := 42.0
const POOL_ACTIVE_DIST := 48.0
const STEP := 1./30.
class Field:
	var w: int
	var h: int
	var cells := PackedVector4Array()
	var next := PackedVector4Array()
	var base := PackedVector2Array()
	var bed := PackedFloat32Array()
	var img: Image
	var texture: ImageTexture
	var dx: float
	var channel: bool
	var indices := PackedInt32Array()

	func _init(width: int, length: int, spacing: float, stream: bool) -> void:
		w = width
		h = length
		dx = spacing
		channel = stream
		cells.resize(w*h)
		next.resize(w*h)
		base.resize(w*h)
		bed.resize(w*h)
		for j in range(1,h-1):
			for i in range(1,w-1):
				var idx := j*w+i
				var x := (i-w*.5)*dx
				if stream:
					var n := 22.4-j*dx
					var side := x/(1.+.11*sin(n*1.67)+.33*(1.-smoothstep(8.3,10.,n)))
					var depth := .39-.35*smoothstep(.34,1.09,absf(side))
					if absf(side)>1.12:
						continue
					var reverse := 0.
					for stone: Vector3 in STONES:
						var d := Vector2(x-stone.x,n-stone.y).length()
						depth *= smoothstep(stone.z*.66,stone.z*1.26,d)
						if stone.y>n and stone.y-n<.86:
							reverse += (1.-smoothstep(.03,stone.z,absf(x-stone.x)))*(1.-smoothstep(.19,.85,stone.y-n))
					if depth<.009:
						continue
					bed[idx] = depth
					base[idx] = Vector2(0,(.57+depth*1.11)*(1.-1.48*reverse))
				else:
					var delta := Vector2(x,(j-h*.5)*dx)
					bed[idx] = .6
					base[idx] = delta.normalized()*1.42*(1.-smoothstep(.6,4.,delta.length()))
				indices.append(idx)
				cells[idx] = Vector4(0,base[idx].x,base[idx].y,0)
		img = Image.create_from_data(w,h,false,Image.FORMAT_RGBAF,cells.to_byte_array())
		texture = ImageTexture.create_from_image(img)

	func image() -> Image:
		img.set_data(w,h,false,Image.FORMAT_RGBAF,cells.to_byte_array())
		return img

	func step(rain: float) -> void:
		var scale := STEP/dx
		var drive := 1.+.54*rain
		for k in indices:
			var a := cells[k]
			var l := cells[k-1]
			var r := cells[k+1]
			var t := cells[k-w]
			var b := cells[k+w]
			var bk := base[k]
			var bl := bed[k-1]
			var br := bed[k+1]
			var bt := bed[k-w]
			var bb := bed[k+w]
			# Gravity acting on surface gradients, drag toward the bed-driven flow.
			var u := lerpf(a.y,bk.x*drive,.084)-4.9*scale*(r.x-l.x)
			var v := lerpf(a.z,bk.y*drive,.115)-4.9*scale*(b.x-t.x)
			if bl==0. and u<0. or br==0. and u>0.:
				u = 0.
			if bb==0. and v>0. and k<w*(h-2) or bt==0. and v<0.:
				v = 0.
			var flux := r.y*br-l.y*bl+b.z*bb-t.z*bt
			var laplace := l.x+r.x+b.x+t.x-4.*a.x
			var height := .943*a.x+.146*laplace-.5*scale*flux
			if channel and (k<2*w or k>=(h-2)*w):
				height = 0.
			var foam := maxf(.91*a.w,absf(flux)*1.6+absf(laplace)*1.34)
			next[k] = Vector4(clampf(height,-.125,.145),clampf(u,-1.5,1.5),clampf(v,-1.9,2.35),minf(1.,foam))
		var old := cells
		cells = next
		next = old

	func sample(x: float, z: float) -> Vector4:
		var ix := clampi(roundi(w*.5+x/dx),0,w-1)
		var iz := clampi(roundi(z/dx),0,h-1)
		return cells[iz*w+ix]

	func splash(x: float, z: float, strength: float) -> void:
		var i := roundi(w*.5+x/dx)
		var j := roundi(z/dx)
		if i<2 or i>=w-2 or j<2 or j>=h-2 or not bed[j*w+i]:
			return
		for k in [0,1,-1,w,-w]:
			var idx: int = j*w+i+k
			if bed[idx]>0.:
				cells[idx].x -= strength*(1. if k==0 else .48)
				cells[idx].w = 1.

var stream := Field.new(18,80,.2,true)
var pool := Field.new(30,26,.36,false)
var map
var rain := 0.
var time := 0.
var bank := 0.
var last_foot := Vector3.INF
var branch_clock := -1.
var branch_offset := 0.
var branch_n := 21.15
var fall: ShaderMaterial
var impact: ShaderMaterial
var brook: ShaderMaterial
var _last_darkness := -1.0

static func mid(n: float) -> float:
	var s := clampf((n-8.6)/12.3,0.,1.)
	return 14.56+2.33*s+.48*sin(s*TAU)

func surface(p: Vector3) -> float:
	var n := -p.z
	if n<7.3 or n>22.23:
		return -INF
	var x := p.x-mid(n)
	if absf(x)>1.05+.12*sin(1.67*n)+.32*(1.-smoothstep(8.3,10.,n)):
		return -INF
	var cell := stream.sample(x,22.4-n)
	return .07+1.96*clampf((n-8.6)/12.3,0.,1.)+.32*smoothstep(20.6,21.66,n)-.18*(1.-smoothstep(7.05,8.6,n))+rain*.075+cell.x

func current(p: Vector3) -> Vector3:
	if absf(p.x-POOL.x)<5. and absf(p.z-POOL.z)<4. and p.y<1.:
		var f := pool.sample(p.x-POOL.x,p.z-POOL.z+4.68)
		return Vector3(f.y,0,f.z)
	var n := -p.z
	if p.y>surface(p)+.18:
		return Vector3.ZERO
	var f := stream.sample(p.x-mid(n),22.4-n)
	var slope := (mid(n-.1)-mid(n+.1))*5.
	return Vector3(f.y+slope*f.z,0.,f.z)

func setup(scene, foam: ShaderMaterial) -> void:
	map = scene
	brook = scene.voyage.creek
	impact = foam
	fall = scene.get_node("Island/LagoonFalls").mesh.surface_get_material(0)
	brook.set_shader_parameter("field",stream.texture)
	impact.set_shader_parameter("field",pool.texture)
	# Separate jets start together at the lip and have different ballistic ranges.
	for i in 11:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var center: float = -30.4+(i-3)*.434 if i<7 else -31.8+(i-7)*.89
		var speed := 5.29+.81*sin(i*13.76+.6)
		for j in 54:
			for side in 4:
				for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
					var t := (j+corner.y)/54.
					var u := (side+corner.x)*.5-1.
					var spread := smoothstep(.03,.94,t)
					var width := .228+spread*(.062+.117*cos(i*8.39))
					var x := center+u*width+spread*((i-3)*.164+.11*sin(i*23.))
					var z := -2.+lerpf(5.35,speed,smoothstep(.0,.8,t))*t+.15*spread*sin(x*6.7+i)
					if i>=7:
						x = center+u*(.06+.039*sin(i*4.6))+.23*t*sin(i*5.)
						z = -2.+t*(6.16+.57*cos(i*5.33))
					st.set_normal(Vector3(0.,1.-t,4.*t).normalized())
					st.set_uv(Vector2(u,t))
					st.add_vertex(Vector3(x,9.622-10.11*t*t,z))
		var jet := MeshInstance3D.new()
		jet.mesh = st.commit()
		jet.material_override = fall
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(jet)
	map.get_node("Island/LagoonFalls").hide()
	var spray := CPUParticles3D.new()
	spray.amount = 416
	spray.lifetime = 1.46
	spray.preprocess = 1.4
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(1.51,.06,.14)
	spray.position = Vector3(-30.4,9.6,-2.)
	spray.direction = Vector3.BACK
	spray.spread = 10.
	spray.gravity = Vector3.DOWN*9.81
	spray.initial_velocity_min = 3.
	spray.initial_velocity_max = 4.86
	var bead := SphereMesh.new()
	bead.radius = .019
	bead.height = .084
	bead.radial_segments = 4
	bead.rings = 2
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("b9efe9")
	bead.material = paint
	spray.mesh = bead
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spray)
	for i in 22:
		stream.step(0.)
		pool.step(0.)

func _branch(t: float) -> void:
	var branch: Node3D = map.voyage.branch
	if not branch.visible:
		branch_clock = -1.
		return
	if branch_clock<0. or t<branch_clock:
		branch_clock = map.trails.BRANCH_START
		branch_n = 21.15
		branch_offset = 0.
	while branch_clock<t and branch_n>8.82:
		var dt := minf(t-branch_clock,.05)
		var c := stream.sample(branch_offset,22.4-branch_n)
		branch_offset = clampf(branch_offset+(c.y-branch_offset*.52)*dt,-.67,.67)
		branch_n -= maxf(.18,c.z)*dt*.78
		for stone: Vector3 in STONES:
			var d := Vector2(branch_offset-stone.x,branch_n-stone.y)
			if d.length()<stone.z+.21:
				branch_offset = stone.x+signf(d.x)*sqrt(maxf(0.,pow(stone.z+.21,2.)-d.y*d.y))
		branch_clock += dt
	branch_clock = t
	var p := Vector3(mid(branch_n)+branch_offset,0,-branch_n)
	p.y = surface(p)+.074+.022*sin(time*3.)
	branch.position = p
	branch.rotation.y = .2*sin(time*2.)+branch_offset*.95

func _physics_process(dt: float) -> void:
	time += dt
	bank = minf(bank + dt, STEP * 2.0)
	if bank<STEP:
		return
	var steps := 0
	while bank>=STEP:
		bank -= STEP
		steps += 1
	var night: float = map.voyage.night
	if absf(night - _last_darkness) > 0.001:
		_last_darkness = night
		for mat in [fall,impact,brook]:
			mat.set_shader_parameter("darkness", night)
	var feet: CharacterBody3D = map.walker
	var eye_pos: Vector3 = feet.position if feet else map.camera.position
	var cam_pos: Vector3 = map.camera.position
	var stream_near: bool = eye_pos.distance_squared_to(BROOK_CENTER) < STREAM_ACTIVE_DIST * STREAM_ACTIVE_DIST or cam_pos.distance_squared_to(BROOK_CENTER) < STREAM_ACTIVE_DIST * STREAM_ACTIVE_DIST
	var pool_near: bool = eye_pos.distance_squared_to(POOL) < POOL_ACTIVE_DIST * POOL_ACTIVE_DIST or cam_pos.distance_squared_to(POOL) < POOL_ACTIVE_DIST * POOL_ACTIVE_DIST
	if not stream_near and not pool_near:
		return
	rain = map.voyage.previous_light.w
	if feet and feet.position.distance_squared_to(last_foot) > .31 * .31:
		var p := feet.position
		if stream_near and absf(p.y-surface(p))<.65:
			stream.splash(p.x-mid(-p.z),22.4+p.z,.17)
		if pool_near and p.distance_squared_to(POOL) < 4.1 * 4.1:
			pool.splash(p.x-POOL.x,p.z-POOL.z+4.68,.19)
		last_foot = p
	if stream_near:
		for _i in steps:
			stream.step(rain)
		stream.texture.update(stream.image())
		_branch(fmod(map.trails.time,map.trails.DAY))
	if pool_near:
		for _i in steps:
			pool.splash(sin(time*6.)*1.57,4.68+.29*cos(time*14.),.095)
			pool.step(0.)
		pool.texture.update(pool.image())
