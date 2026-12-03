extends Area3D

const Outlines := preload("res://assets/水/water_zone_area.gd")

@export_range(1, 20) var capacity := 5
@export_range(1.0, 120.0, 0.5) var respawn_seconds := 8.0

var _polygons: Array[PackedVector2Array] = []
var _bounds := Rect2()


func read_outline() -> void:
	_polygons = Outlines.world_outlines_for(self)
	if _polygons.is_empty():
		return
	_bounds = Rect2(_polygons[0][0], Vector2.ZERO)
	for polygon in _polygons:
		for point in polygon:
			_bounds = _bounds.expand(point)


func contains(point: Vector3) -> bool:
	var xz := Vector2(point.x, point.z)
	for polygon in _polygons:
		if Geometry2D.is_point_in_polygon(xz, polygon):
			return true
	return false


func sample(rng: RandomNumberGenerator) -> Vector3:
	return Vector3(rng.randf_range(_bounds.position.x, _bounds.end.x), global_position.y,
			rng.randf_range(_bounds.position.y, _bounds.end.y))
