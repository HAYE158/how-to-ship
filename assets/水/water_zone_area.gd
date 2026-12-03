@tool
extends Area3D

const Zone := preload("res://assets/水/water_zone.gd")

@export var definition: Zone


## 水域使用 CollisionPolygon3D 在世界 XZ 平面的投影，忽略波高和棱柱厚度。
func world_outlines() -> Array[PackedVector2Array]:
	return world_outlines_for(self)


static func world_outlines_for(area: Area3D) -> Array[PackedVector2Array]:
	var outlines: Array[PackedVector2Array] = []
	for child in area.get_children():
		var shape := child as CollisionPolygon3D
		if shape == null or shape.disabled or shape.polygon.size() < 3:
			continue
		var points := PackedVector2Array()
		for point in shape.polygon:
			var world := shape.to_global(Vector3(point.x, point.y, 0.0))
			points.append(Vector2(world.x, world.z))
		if not Geometry2D.triangulate_polygon(points).is_empty():
			outlines.append(points)
	return outlines
