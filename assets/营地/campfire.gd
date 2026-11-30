extends Node3D

const SURFACE := preload("res://assets/营地/campfire_surface.gdshader")
const FLAME := preload("res://assets/营地/campfire_flame.gdshader")

@onready var _light: OmniLight3D = $Firelight
var _pulse_time := 0.0


func _ready() -> void:
	var stone := _finish(0, Color("#857b70"))
	var wood := _finish(1, Color("#945c38"))
	var coal := _finish(2, Color("#392820"))
	var rock := SphereMesh.new()
	rock.radius = 0.17
	rock.height = 0.29
	rock.radial_segments = 7
	rock.rings = 3
	for index in range(9):
		var angle := TAU * index / 9.0
		var distance := 0.52 + 0.034 * sin(index * 3.61)
		var block := _piece("RingStone%d" % index, rock, stone,
				Vector3(sin(angle) * distance, 0.093, cos(angle) * distance))
		block.rotation = Vector3(index * 0.39, angle + 0.32, index * 0.21)
		block.scale = Vector3(0.88 + 0.23 * sin(index * 4.67), 0.74, 1.17)

	var ember_bed := CylinderMesh.new()
	ember_bed.top_radius = 0.40
	ember_bed.bottom_radius = 0.37
	ember_bed.height = 0.115
	ember_bed.radial_segments = 10
	_piece("EmberBed", ember_bed, coal, Vector3(0, 0.035, 0))
	for index in range(6):
		var log_mesh := CylinderMesh.new()
		log_mesh.top_radius = 0.071 + 0.012 * cos(index * 5.3)
		log_mesh.bottom_radius = 0.093
		log_mesh.height = 0.71 + 0.075 * sin(index * 3.9)
		log_mesh.radial_segments = 8
		var angle := index * PI / 3.0 + 0.18 * sin(index * 5.3)
		var direction := Vector3(sin(angle), 0, cos(angle))
		var log_piece := _piece("SplitLog%d" % index, log_mesh, wood,
				direction * (0.096 + 0.015 * index) + Vector3.UP * (0.12 + index * 0.021))
		log_piece.quaternion = Quaternion(Vector3.UP, (-direction + Vector3.UP * 0.3).normalized())

	for index in range(5):
		var angle := index * PI / 3.0
		var plane := QuadMesh.new()
		plane.size = Vector2(0.52 + 0.14 * cos(index * 2.3), 0.75 + 0.24 * sin(index * 2.1))
		var material := ShaderMaterial.new()
		material.shader = FLAME
		material.set_shader_parameter("variation", index * 8.13)
		material.set_shader_parameter("strength", 0.88 - index * 0.055)
		var tongue := _piece("Flame%d" % index, plane, material,
				Vector3(0.11 * sin(angle), 0.17 + plane.size.y * 0.5, 0.10 * cos(angle)))
		tongue.rotation = Vector3(0.12 * cos(angle), angle, -0.23 * sin(angle))
		tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_pulse_time += delta
	var flicker := 0.12 * sin(_pulse_time * 11.9) + 0.085 * sin(_pulse_time * 19.2)
	_light.light_energy = 1.28 + flicker
	_light.position.x = sin(_pulse_time * 6.4) * 0.035


func _piece(label: String, mesh: Mesh, material: Material, offset: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.material_override = material
	part.position = offset
	add_child(part)
	return part


func _finish(kind: int, color: Color) -> ShaderMaterial:
	var finish := ShaderMaterial.new()
	finish.shader = SURFACE
	finish.set_shader_parameter("surface_type", kind)
	finish.set_shader_parameter("base_color", color)
	return finish
