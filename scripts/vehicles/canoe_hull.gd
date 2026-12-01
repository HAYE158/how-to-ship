@tool
extends MeshInstance3D

const STATIONS := [
	Vector2(-2.52, 0.02), Vector2(-1.91, 0.71), Vector2(-1.10, 1.04),
	Vector2(0.0, 1.12), Vector2(1.14, 1.05), Vector2(1.92, 0.77), Vector2(2.27, 0.47),
]
const WOOD := [
	Color("#74432c"), Color("#945936"), Color("#b2794a"), Color("#ba8756"), Color("#d0a070"),
]


func _ready() -> void:
	var faces := SurfaceTool.new()
	faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.87
	faces.set_material(material)
	for i in range(STATIONS.size() - 1):
		var a: Vector2 = STATIONS[i]
		var b: Vector2 = STATIONS[i + 1]
		for side: float in [-1.0, 1.0]:
			_quad(faces, _edge(a, side, 0.42, -0.38), _edge(b, side, 0.42, -0.38),
					_edge(b, side, 0.83, -0.15), _edge(a, side, 0.83, -0.15), WOOD[0])
			_quad(faces, _edge(a, side, 0.83, -0.15), _edge(b, side, 0.83, -0.15),
					_edge(b, side, 1.0, 0.37), _edge(a, side, 1.0, 0.37), WOOD[1 + i % 2])
			_quad(faces, _edge(a, side, 1.0, 0.37), _edge(b, side, 1.0, 0.37),
					_edge(b, side, 1.0, 0.47), _edge(a, side, 1.0, 0.47), WOOD[0])
			_quad(faces, _edge(a, side, 1.0, 0.47), _edge(b, side, 1.0, 0.47),
					_edge(b, side, 0.90, 0.47), _edge(a, side, 0.90, 0.47), WOOD[4])
			_quad(faces, _edge(a, side, 0.90, 0.47), _edge(b, side, 0.90, 0.47),
					_edge(b, side, 0.86, 0.22), _edge(a, side, 0.86, 0.22), WOOD[0])
		_quad(faces, _edge(a, -1, 0.42, -0.38), _edge(a, 1, 0.42, -0.38),
				_edge(b, 1, 0.42, -0.38), _edge(b, -1, 0.42, -0.38), WOOD[0])
	for end: Vector2 in [STATIONS.front(), STATIONS.back()]:
		_quad(faces, _edge(end, -1, 0.42, -0.38), _edge(end, 1, 0.42, -0.38),
				_edge(end, 1, 0.83, -0.15), _edge(end, -1, 0.83, -0.15), WOOD[0])
		_quad(faces, _edge(end, -1, 0.83, -0.15), _edge(end, 1, 0.83, -0.15),
				_edge(end, 1, 1, 0.37), _edge(end, -1, 1, 0.37), WOOD[1])
		_quad(faces, _edge(end, -1, 1, 0.37), _edge(end, 1, 1, 0.37),
				_edge(end, 1, 1, 0.47), _edge(end, -1, 1, 0.47), WOOD[0])
	for i in range(18):
		var z := lerpf(-2.52, 2.27, float(i) / 18.0)
		var next_z := lerpf(-2.52, 2.27, float(i + 1) / 18.0) - 0.012
		var a := Vector2(z, _half_width(z))
		var b := Vector2(next_z, _half_width(next_z))
		_quad(faces, _edge(a, -1, 0.89, 0.227), _edge(a, 1, 0.89, 0.227),
				_edge(b, 1, 0.89, 0.227), _edge(b, -1, 0.89, 0.227), WOOD[2 + i % 3])
	faces.generate_normals()
	mesh = faces.commit()


func _half_width(z: float) -> float:
	for i in range(STATIONS.size() - 1):
		var a: Vector2 = STATIONS[i]
		var b: Vector2 = STATIONS[i + 1]
		if z <= b.x:
			return lerpf(a.y, b.y, inverse_lerp(a.x, b.x, z))
	return STATIONS.back().y


func _edge(station: Vector2, side: float, width: float, y: float) -> Vector3:
	return Vector3(side * station.y * width, y, station.x)


func _quad(faces: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	faces.set_color(color)
	faces.set_smooth_group(-1)
	for point in [a, b, c, a, c, d]:
		faces.add_vertex(point)
