extends RefCounted
## Shift the back faces in screen space. Flat-shaded models have discontinuous
## normals, so a normal extrusion alone leaves gaps on the edges of facets.
static func material() -> ShaderMaterial:
	var rim: ShaderMaterial
	for i in 8:
		var part := ShaderMaterial.new()
		part.shader = preload("res://scripts/prototype/focus_edge.gdshader")
		part.set_shader_parameter("shift",Vector2.from_angle(i*TAU/8.)*2.7)
		part.next_pass = rim
		rim = part
	return rim
