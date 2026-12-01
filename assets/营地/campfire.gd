extends Node3D

@onready var _light: OmniLight3D = $Firelight
var _pulse_time := 0.0


func _process(delta: float) -> void:
	_pulse_time += delta
	var flicker := 0.12 * sin(_pulse_time * 11.9) + 0.085 * sin(_pulse_time * 19.2)
	_light.light_energy = 1.28 + flicker
	_light.position.x = sin(_pulse_time * 6.4) * 0.035
