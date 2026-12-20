extends Node3D
## The shared melee grip is at the origin, +Y points to the tips.
const RED := "e53c20"
const ORANGE := "ff8036"
const GOLD := "ffc65c"
const SHELL := "a52223"
var thumb := Node3D.new()
static var meshes: Array[ArrayMesh] = []
var shell_surface: SurfaceTool
var jaw_surface: SurfaceTool
var distant := false
var counts := {}


func _init() -> void:
	add_child(thumb)
	thumb.position = Vector3(-.075,.312,0)
	if meshes.is_empty():
		var material := preload("res://assets/materials/stylized_base.tres").duplicate() as StandardMaterial3D
		material.vertex_color_use_as_albedo = true
		material.albedo_texture = preload("res://assets/道具/textures/melee_weapons_albedo.png")
		material.roughness_texture = preload("res://assets/道具/textures/melee_weapons_roughness.png")
		for far_view in [false,true]:
			distant = far_view
			shell_surface = SurfaceTool.new()
			jaw_surface = SurfaceTool.new()
			for surface in [shell_surface,jaw_surface]:
				counts[surface] = 0
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				surface.set_material(material)
			_build()
			meshes.append(shell_surface.commit())
			meshes.append(jaw_surface.commit())
		counts.clear()
		shell_surface = null
		jaw_surface = null
	for i in meshes.size():
		var part := MeshInstance3D.new()
		part.mesh = meshes[i]
		part.name = "Near" if i<2 else "Far"
		if i<2:
			part.visibility_range_end = 12.
		else:
			part.visibility_range_begin = 12.
		if i%2==0:
			add_child(part)
		else:
			thumb.add_child(part)


func _build() -> void:
	_round(self,Vector3(0,.015,0),Vector3(.084,.31,.084),"633843")
	for i in 6:
		_round(self,Vector3(0,-.08+i*.034,0),Vector3(.09,.054,.09),GOLD if i in [0,5] else "235056",.12)
	_round(self,Vector3(0,.131,0),Vector3(.167,.12,.145),SHELL)
	_round(self,Vector3(0,.15,0),Vector3(.178,.091,.155),GOLD)
	_round(self,Vector3(-.008,.28,0),Vector3(.333,.304,.239),RED,-.24)
	_round(self,Vector3(.003,.196,.004),Vector3(.25,.116,.19),ORANGE,-.16)
	# Tapered, curved pincers with a softer orange cutting edge.
	_finger(self,[Vector3(.018,.236,.118),Vector3(.073,.326,.109),Vector3(.12,.411,.082),
		Vector3(.133,.487,.057),Vector3(.12,.556,.036),Vector3(.086,.616,.017),Vector3(.056,.64,.002)],RED)
	_finger(thumb,[Vector3(.014,-.053,.077),Vector3(-.038,.027,.074),Vector3(-.062,.096,.059),
		Vector3(-.056,.158,.039),Vector3(-.032,.206,.023),Vector3(.001,.246,.003)],ORANGE)
	for i in 3:
		_round(self,Vector3(.053+i*.004,.397+.057*i,0),Vector3(.058-.009*i,.055-.009*i,.072),GOLD,.23)
		_round(thumb,Vector3(-.006-i*.003,.059+.047*i,0),Vector3(.05-.007*i,.048-.005*i,.053),GOLD,-.23)
	for sign_z in [-1.,1.]:
		_round(self,Vector3(-.025,.285,.11*sign_z),Vector3(.102,.105,.039),SHELL)
		_round(self,Vector3(-.025,.285,.124*sign_z),Vector3(.087,.088,.026),GOLD)
		_round(self,Vector3(-.025,.285,.135*sign_z),Vector3(.054,.058,.023),"46e1da")
		for i in 3:
			_round(self,Vector3(.127+i*.013,.336+.039*i,sign_z*(.083-.007*i)),Vector3(.022,.034,.02),"ffaf56",-.4)


func pinch(amount: float) -> void:
	thumb.rotation.z = -.43*amount


# The pale polished area of the melee atlas tints the shell without a new texture.
func _vertex(surface: SurfaceTool, p: Vector3, normal: Vector3, tint: String) -> void:
	surface.set_color(Color(tint))
	surface.set_normal(normal)
	var uv := Vector2(.375+p.x*.45,.55+p.y*.23)
	if tint=="633843" or tint=="235056":
		uv = Vector2(.88+p.x,.11+p.y*.7)
	surface.set_uv(uv)
	surface.add_vertex(p)
	counts[surface] += 1


func _round(parent: Node3D, at: Vector3, size: Vector3, tint: String, tilt := 0.) -> void:
	if distant and (size.x<.08 or size.y<.075):
		return
	var surface := jaw_surface if parent==thumb else shell_surface
	var steps := 16 if size.x>.22 else (10 if size.x>.08 else 7)
	var rings := 8 if size.x>.22 else 4
	if distant:
		steps = 7
		rings = 4
	var offset: int = counts[surface]
	for i in range(rings+1):
		var lat := PI*(float(i)/rings-.5)
		for j in steps:
			var angle := TAU*j/steps
			var unit := Vector3(cos(lat)*cos(angle),sin(lat),cos(lat)*sin(angle))
			var point := at+(unit*size*.5).rotated(Vector3.BACK,tilt)
			var normal := (unit/size).normalized().rotated(Vector3.BACK,tilt)
			_vertex(surface,point,normal,tint)
			if i==0: continue
			var k := offset+i*steps+j
			var n := offset+i*steps+(j+1)%steps
			if i>1:
				for index in [k-steps,n-steps,k]:
					surface.add_index(index)
			if i<rings:
				for index in [k,n-steps,n]:
					surface.add_index(index)


func _finger(parent: Node3D, sections: Array, tint: String) -> void:
	var surface := jaw_surface if parent==thumb else shell_surface
	var offset: int = counts[surface]
	var sides := 7 if distant else 16
	for i in sections.size():
		var p: Vector3 = sections[i]
		var tangent: Vector3 = sections[mini(i+1,sections.size()-1)]-sections[maxi(i-1,0)]
		var side := Vector3(tangent.y,-tangent.x,0).normalized()
		for j in sides:
			var angle := TAU*j/sides
			var normal := side*cos(angle)+Vector3.BACK*sin(angle)
			_vertex(surface,Vector3(p.x,p.y,0)+normal*p.z,normal,tint)
			if i>0:
				var k := offset+sides*i+j
				var n := offset+sides*i+(j+1)%sides
				for index in [k-sides,n-sides,k,k,n-sides,n]:
					surface.add_index(index)
