extends RefCounted

const SHADER := preload("res://assets/营地/roasting_crab.gdshader")
const FALLBACK_TEXTURE := preload("res://assets/beach_crab/beach_crab_texture_20250901.jpg")


static func apply_to(crab: Node3D) -> Array[ShaderMaterial]:
	var finishes: Array[ShaderMaterial] = []
	for part: MeshInstance3D in crab.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		for index in range(part.mesh.get_surface_count()):
			var current := part.get_active_material(index) as BaseMaterial3D
			var texture := FALLBACK_TEXTURE
			if current != null and current.albedo_texture != null:
				texture = current.albedo_texture
			var finish := ShaderMaterial.new()
			finish.shader = SHADER
			finish.set_shader_parameter("shell_texture", texture)
			# The shell and each leg have one surface. Keep its finish on the
			# instance so the dummy renderer can release the mesh safely.
			if part.mesh.get_surface_count() == 1:
				part.material_override = finish
			else:
				part.set_surface_override_material(index, finish)
			finishes.append(finish)
	return finishes


static func set_doneness(finishes: Array[ShaderMaterial], cooked: float, charred: float) -> void:
	for finish in finishes:
		finish.set_shader_parameter("browning", cooked)
		finish.set_shader_parameter("char_amount", charred)
