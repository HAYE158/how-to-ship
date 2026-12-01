extends RefCounted

enum Id {
	EMPTY, ROD, CRAB, GOOD_CRAB, ORDINARY_CRAB, BUTTERFLY_KNIFE, FIELD_KNIFE, FOLDING_KNIFE,
	WOODEN_STICK, BASEBALL_BAT, RABBIT, SQUIRREL, LOBSTER, SEA_URCHIN, JELLYFISH,
	FOX_MEAT, RACCOON_MEAT, BADGER_MEAT, CAMP_KEY, SCALLOP_SHELL, CONCH,
}

const SLOT_COUNT := 8
const ROD_SCENE := preload("res://assets/道具/wood_rod.tscn")
const KEYS: Array[StringName] = [
	&"", &"rod", &"crab", &"good_crab", &"ordinary_crab",
	&"butterfly_knife", &"field_knife", &"folding_knife", &"wooden_stick", &"baseball_bat",
	&"rabbit", &"squirrel", &"lobster", &"sea_urchin", &"jellyfish", &"fox_meat", &"raccoon_meat",
	&"badger_meat", &"camp_key", &"scallop_shell", &"conch",
]
const LABELS := [
	"", "木杆", "生蟹", "良好烤蟹", "普通烤蟹", "蝴蝶刀", "军刀", "折刀", "木棍", "球棍",
	"野兔", "松鼠", "龙虾", "海胆", "海蜇", "狐肉", "浣熊肉", "蜜獾肉", "营地钥匙", "贝壳", "海螺",
]
const MELEE_SCENES: Dictionary[StringName, PackedScene] = {
	&"butterfly_knife": preload("res://assets/道具/butterfly_knife.tscn"),
	&"field_knife": preload("res://assets/道具/field_knife.tscn"),
	&"folding_knife": preload("res://assets/道具/folding_knife.tscn"),
	&"wooden_stick": preload("res://assets/道具/wooden_stick.tscn"),
	&"baseball_bat": preload("res://assets/道具/baseball_bat.tscn"),
}
const PICKUP_SCENES: Dictionary[int, PackedScene] = {
	Id.CRAB: preload("res://assets/beach_crab/beach_crab.glb"),
	Id.RABBIT: preload("res://assets/动物/white_rabbit.tscn"),
	Id.SQUIRREL: preload("res://assets/动物/squirrel.tscn"),
	Id.LOBSTER: preload("res://assets/动物/lobster.tscn"),
	Id.SEA_URCHIN: preload("res://assets/动物/sea_urchin.tscn"),
	Id.JELLYFISH: preload("res://assets/动物/jellyfish.tscn"),
	Id.FOX_MEAT: preload("res://assets/道具/fox_meat.tscn"),
	Id.RACCOON_MEAT: preload("res://assets/道具/raccoon_meat.tscn"),
	Id.BADGER_MEAT: preload("res://assets/道具/badger_meat.tscn"),
	Id.CAMP_KEY: preload("res://assets/道具/camp_key.tscn"),
	Id.SCALLOP_SHELL: preload("res://assets/动物/scallop_shell.tscn"),
	Id.CONCH: preload("res://assets/动物/conch.tscn"),
}


static func is_long_weapon(key: StringName) -> bool:
	return key == &"wooden_stick" or key == &"baseball_bat"


static func can_drop(item: int) -> bool:
	return item > Id.EMPTY and item < KEYS.size() and item != Id.CAMP_KEY


static func scene_for(item: int) -> PackedScene:
	if item == Id.ROD:
		return ROD_SCENE
	if item == Id.GOOD_CRAB or item == Id.ORDINARY_CRAB:
		return PICKUP_SCENES[Id.CRAB]
	var melee: PackedScene = MELEE_SCENES.get(KEYS[item])
	return melee if melee != null else PICKUP_SCENES.get(item)


static func model_bounds(model: Node3D, frame: Node3D) -> AABB:
	var to_frame := frame.global_transform.affine_inverse()
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.push_front(model)
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in meshes:
		var box: AABB = to_frame * mesh.global_transform * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds
