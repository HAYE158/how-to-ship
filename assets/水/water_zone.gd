class_name WaterZone
extends Resource

enum Depth { SHALLOW, DEEP }

const DEEP_STAMINA_MULTIPLIER := 1.5

@export var depth_type: Depth = Depth.SHALLOW
