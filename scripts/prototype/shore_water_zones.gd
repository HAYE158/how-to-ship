extends RefCounted

const Area := preload("res://assets/水/water_zone_area.gd")
const Zone := preload("res://assets/水/water_zone.gd")
const MASK_PIXELS_PER_METER := 8.0
const MASK_MAX_SIZE := 1024

var _shallow: Array[PackedVector2Array] = []
var _deep: Array[PackedVector2Array] = []
var _managed := false


func build(container: Node3D, material: ShaderMaterial) -> void:
	_shallow.clear()
	_deep.clear()
	_managed = container != null
	if _managed:
		for child in container.get_children():
			var area := child as Area
			if area == null or area.definition == null:
				continue
			var outlines := area.world_outlines()
			if area.definition.depth_type == Zone.Depth.DEEP:
				_deep.append_array(outlines)
			else:
				_shallow.append_array(outlines)
	material.set_shader_parameter("use_water_zone_mask", _managed)
	if _shallow.is_empty():
		material.set_shader_parameter("water_zone_mask", null)
	else:
		_apply_mask(material)


func depth_at(position: Vector3) -> Zone.Depth:
	if not _managed:
		return Zone.Depth.SHALLOW
	var xz := Vector2(position.x, position.z)
	for polygon in _deep:
		if Geometry2D.is_point_in_polygon(xz, polygon):
			return Zone.Depth.DEEP
	for polygon in _shallow:
		if Geometry2D.is_point_in_polygon(xz, polygon):
			return Zone.Depth.SHALLOW
	return Zone.Depth.DEEP


func _apply_mask(material: ShaderMaterial) -> void:
	var bounds := Rect2(_shallow[0][0], Vector2.ZERO)
	for polygon in _shallow:
		for point in polygon:
			bounds = bounds.expand(point)
	bounds = bounds.grow(0.75)
	var width := clampi(ceili(bounds.size.x * MASK_PIXELS_PER_METER), 16, MASK_MAX_SIZE)
	var height := clampi(ceili(bounds.size.y * MASK_PIXELS_PER_METER), 16, MASK_MAX_SIZE)
	var image := Image.create_empty(width, height, false, Image.FORMAT_R8)
	for polygon in _shallow:
		_fill_polygon(image, bounds, polygon, Color.WHITE)
	# 单张水面遮罩，深水最后写入，重叠处只有一个水色。
	for polygon in _deep:
		_fill_polygon(image, bounds, polygon, Color.BLACK)
	material.set_shader_parameter("water_zone_mask", ImageTexture.create_from_image(image))
	material.set_shader_parameter("water_zone_bounds",
			Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))


func _fill_polygon(image: Image, bounds: Rect2, polygon: PackedVector2Array, color: Color) -> void:
	var scale := Vector2(image.get_size()) / bounds.size
	var pixels := PackedVector2Array()
	var top := INF
	var bottom := -INF
	for point in polygon:
		var pixel := (point - bounds.position) * scale
		pixels.append(pixel)
		top = minf(top, pixel.y)
		bottom = maxf(bottom, pixel.y)
	for row in range(maxi(0, ceili(top - 0.5)), mini(image.get_height(), ceili(bottom - 0.5))):
		var y := float(row) + 0.5
		var crossings := PackedFloat32Array()
		var previous := pixels[-1]
		for point in pixels:
			if (point.y > y) != (previous.y > y):
				crossings.append(lerpf(previous.x, point.x, (y - previous.y) / (point.y - previous.y)))
			previous = point
		crossings.sort()
		for index in range(0, crossings.size() - 1, 2):
			var left := maxi(0, ceili(crossings[index] - 0.5))
			var right := mini(image.get_width(), ceili(crossings[index + 1] - 0.5))
			if right > left:
				image.fill_rect(Rect2i(left, row, right - left, 1), color)
