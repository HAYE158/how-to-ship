@tool
extends Marker3D

const Items := preload("res://scripts/prototype/shore_items.gd")

enum Species { RABBIT, SQUIRREL, FOX, RACCOON, BADGER, CRAB, LOBSTER, SEA_URCHIN, JELLYFISH, SCALLOP, CONCH }

const LOOT_ITEMS: Array[int] = [
	Items.Id.RABBIT, Items.Id.SQUIRREL, Items.Id.FOX_MEAT, Items.Id.RACCOON_MEAT,
	Items.Id.BADGER_MEAT, Items.Id.CRAB, Items.Id.LOBSTER, Items.Id.SEA_URCHIN,
	Items.Id.JELLYFISH, Items.Id.SCALLOP_SHELL, Items.Id.CONCH,
]
const LARGE_MODELS := {
	Species.FOX: preload("res://assets/动物/fox.tscn"),
	Species.RACCOON: preload("res://assets/动物/raccoon.tscn"),
	Species.BADGER: preload("res://assets/动物/honey_badger.tscn"),
}

@export var species: Species = Species.RABBIT:
	set(value):
		species = value
		_refresh_editor_preview()
@export var is_boss := false
@export_range(0.05, 4.0, 0.01) var model_scale := 1.0:
	set(value):
		model_scale = value
		_refresh_editor_preview()
@export_range(0.0, 120.0, 0.1, "or_greater", "suffix:s") var respawn_seconds := 8.0

var _preview: Node3D


func _ready() -> void:
	_refresh_editor_preview()


func loot_item() -> int:
	return LOOT_ITEMS[species]


func is_animal() -> bool:
	return species != Species.SCALLOP and species != Species.CONCH


func leaves_corpse() -> bool:
	return is_animal() and not LARGE_MODELS.has(species)


func is_boss_badger() -> bool:
	return species == Species.BADGER and is_boss


func display_name() -> String:
	match species:
		Species.FOX: return "狐狸"
		Species.RACCOON: return "浣熊"
		Species.BADGER: return "Boss 蜜獾" if is_boss_badger() else "普通蜜獾"
		Species.CRAB: return "野生螃蟹"
		_: return Items.LABELS[loot_item()]


func model_scene() -> PackedScene:
	return LARGE_MODELS.get(species, Items.PICKUP_SCENES[loot_item()])


func _refresh_editor_preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if is_instance_valid(_preview):
		remove_child(_preview)
		_preview.queue_free()
	_preview = Node3D.new()
	_preview.name = "EditorPreview"
	add_child(_preview, false, Node.INTERNAL_MODE_BACK)
	add_grounded_model(_preview, model_scene(), model_scale)


static func add_grounded_model(parent: Node3D, scene: PackedScene, size: float,
		angles := Vector3.ZERO) -> AABB:
	var model := scene.instantiate() as Node3D
	parent.add_child(model)
	model.rotation = angles
	model.scale *= size
	var bounds := Items.model_bounds(model, parent)
	model.position.y -= bounds.position.y
	bounds.position.y = 0.0
	return bounds
