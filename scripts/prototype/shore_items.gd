extends RefCounted

enum Id {
	EMPTY, ROD, CRAB, GOOD_CRAB, ORDINARY_CRAB, BUTTERFLY_KNIFE, FIELD_KNIFE, FOLDING_KNIFE,
	WOODEN_STICK, BASEBALL_BAT, RABBIT, SQUIRREL, LOBSTER, SEA_URCHIN, JELLYFISH,
	FOX_MEAT, RACCOON_MEAT, BADGER_MEAT, CAMP_KEY, SCALLOP_SHELL, CONCH,
	BAIT_BEGINNER, BAIT_INTERMEDIATE, BAIT_EXPERT, BAIT_MASTER,
	FISH_SILVER, FISH_BLUE, FISH_RED, FISH_GOLD,
	FISH_DEEP_GRAY, FISH_DEEP_CYAN, FISH_DEEP_VIOLET, FISH_DEEP_GOLD,
	PISTOL, RIFLE, SNIPER,
	BERRY, COCONUT, TREE_FRUIT, TIDE_OPAL, MOONFIN, SEA_BOX, LAND_BOX, MIX_BOX, TIDE_SEAL,
	ROAST_BERRY,
}

const SLOT_COUNT := 8
const ROD_SCENE := preload("res://assets/道具/wood_rod.tscn")
const BAIT_PACKET := preload("res://assets/道具/bait_packet.tscn")
const FLYING_FISH := preload("res://assets/动物/flying_fish.tscn")
const FISH_TINTS := [
	Color("#e7f2fb"), Color("#8db9ff"), Color("#ff9c95"), Color("#ffe18a"),
	Color("#aeb5ce"), Color("#8df3dc"), Color("#d5a8ff"), Color("#ffc973"),
]
const KEYS: Array[StringName] = [
	&"", &"rod", &"crab", &"good_crab", &"ordinary_crab",
	&"butterfly_knife", &"field_knife", &"folding_knife", &"wooden_stick", &"baseball_bat",
	&"rabbit", &"squirrel", &"lobster", &"sea_urchin", &"jellyfish", &"fox_meat", &"raccoon_meat",
	&"badger_meat", &"camp_key", &"scallop_shell", &"conch",
	&"bait_beginner", &"bait_intermediate", &"bait_expert", &"bait_master",
	&"fish_silver", &"fish_blue", &"fish_red", &"fish_gold",
	&"fish_deep_gray", &"fish_deep_cyan", &"fish_deep_violet", &"fish_deep_gold",
	&"pistol", &"rifle", &"sniper",
	&"berry", &"coconut", &"tree_fruit", &"tide_opal", &"moonfin", &"sea_box", &"land_box", &"mix_box", &"tide_seal",
	&"roast_berry",
]
const LABELS := [
	"", "木杆", "生蟹", "良好烤蟹", "普通烤蟹", "蝴蝶刀", "军刀", "折刀", "木棍", "球棍",
	"野兔", "松鼠", "龙虾", "海胆", "海蜇", "狐肉", "浣熊肉", "蜜獾肉", "营地钥匙", "贝壳", "海螺",
	"新手鱼饵", "中级鱼饵", "专家鱼饵", "大师鱼饵",
	"银纹飞鱼", "蓝鳍飞鱼", "赤尾飞鱼", "金鳍飞鱼",
	"深水灰鳍鱼", "深水青纹鱼", "深水紫鳍鱼", "深水金背鱼",
	"手枪", "步枪", "狙击枪",
	"红串浆果", "椰子", "蜜金果", "潮纹珠贝", "月鳍鱼", "潮汐便当", "山林便当", "海陆拼盒", "潮汐之印",
	"烤浆果",
]
const FOOD := {
	Id.BERRY: {"satiety": 12, "health": 2, "regrow": 75.0, "stack_limit": 1},
	Id.COCONUT: {"satiety": 28, "health": 5, "regrow": 150.0, "stack_limit": 1},
	Id.TREE_FRUIT: {"satiety": 20, "health": 3, "regrow": 105.0, "stack_limit": 1},
	Id.ROAST_BERRY: {"satiety": 18, "health": 6, "regrow": 75.0, "stack_limit": 1},
}
## Work Order 07 §06: one raw ingredient in the hand becomes its own roasted item at the campfire.
const ROAST := {Id.BERRY: Id.ROAST_BERRY}
const MELEE_SCENES: Dictionary[StringName, PackedScene] = {
	&"butterfly_knife": preload("res://assets/道具/butterfly_knife.tscn"),
	&"field_knife": preload("res://assets/道具/field_knife.tscn"),
	&"folding_knife": preload("res://assets/道具/folding_knife.tscn"),
	&"wooden_stick": preload("res://assets/道具/wooden_stick.tscn"),
	&"baseball_bat": preload("res://assets/道具/baseball_bat.tscn"),
}
const FIREARM_SCENES: Dictionary[StringName, PackedScene] = {
	&"pistol": preload("res://assets/道具/pistol.tscn"),
	&"rifle": preload("res://assets/道具/rifle.tscn"),
	&"sniper": preload("res://assets/道具/sniper.tscn"),
}
const PICKUP_SCENES: Dictionary[int, PackedScene] = {
	Id.TIDE_SEAL: preload("res://assets/岛屿/lagoon_island/tide_seal.scn"),
	Id.SEA_BOX: preload("res://assets/岛屿/lagoon_island/bento_0.scn"),
	Id.LAND_BOX: preload("res://assets/岛屿/lagoon_island/bento_1.scn"),
	Id.MIX_BOX: preload("res://assets/岛屿/lagoon_island/bento_2.scn"),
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
	Id.BERRY: preload("res://assets/岛屿/lagoon_island/BerryCluster.scn"),
	Id.COCONUT: preload("res://assets/岛屿/lagoon_island/Coconut.scn"),
	Id.TREE_FRUIT: preload("res://assets/岛屿/lagoon_island/OrchardFruit.scn"),
	Id.ROAST_BERRY: preload("res://assets/岛屿/lagoon_island/BerryCluster.scn"),
	Id.TIDE_OPAL: preload("res://assets/岛屿/lagoon_island/TideOpal.scn"),
	Id.MOONFIN: preload("res://assets/岛屿/lagoon_island/Moonfin.scn"),
}


static func is_roastable(item: int) -> bool:
	return ROAST.has(item)


static func is_cooked(item: int) -> bool:
	return ROAST.values().has(item)


static func is_long_weapon(key: StringName) -> bool:
	return key == &"wooden_stick" or key == &"baseball_bat"


static func is_firearm(item: int) -> bool:
	return item >= Id.PISTOL and item <= Id.SNIPER


static func is_firearm_key(key: StringName) -> bool:
	return FIREARM_SCENES.has(key)


static func is_long_firearm(key: StringName) -> bool:
	return key == &"rifle" or key == &"sniper"


static func is_display_weapon(key: StringName) -> bool:
	return MELEE_SCENES.has(key) or FIREARM_SCENES.has(key)


static func can_drop(item: int) -> bool:
	return item > Id.EMPTY and item < KEYS.size() and item != Id.CAMP_KEY


## The hand can carry one ordinary item after the last slot is filled.
static func can_hold_extra(item: int, overflow: int) -> bool:
	return overflow == Id.EMPTY and can_drop(item)


static func is_shop_bait(item: int) -> bool:
	return item >= Id.BAIT_BEGINNER and item <= Id.BAIT_MASTER


static func is_natural_bait(item: int) -> bool:
	return fish_tier(item) > 0 or item in [Id.CRAB, Id.LOBSTER, Id.RABBIT, Id.SQUIRREL, Id.SEA_URCHIN, Id.JELLYFISH]


static func is_bait(item: int) -> bool:
	return item == Id.TIDE_SEAL or is_shop_bait(item) or is_natural_bait(item)


static func fish_tier(item: int) -> int:
	if item < Id.FISH_SILVER or item > Id.FISH_DEEP_GOLD:
		return 0
	return (item - Id.FISH_SILVER) % 4 + 1


static func fish_tint(item: int) -> Color:
	return FISH_TINTS[item - Id.FISH_SILVER] if fish_tier(item) > 0 else Color.WHITE


static func tint_fish(model: Node3D, item: int) -> void:
	if model == null or fish_tier(item) == 0:
		return
	var body := model.get_node("Form/BlueAndSilverBody") as MeshInstance3D
	var material := body.get_active_material(0).duplicate() as StandardMaterial3D
	material.albedo_color *= fish_tint(item)
	body.material_override = material


static func scene_for(item: int) -> PackedScene:
	if item == Id.ROD:
		return ROD_SCENE
	if is_shop_bait(item):
		return BAIT_PACKET
	if fish_tier(item) > 0:
		return FLYING_FISH
	if item == Id.GOOD_CRAB or item == Id.ORDINARY_CRAB:
		return PICKUP_SCENES[Id.CRAB]
	var melee: PackedScene = MELEE_SCENES.get(KEYS[item])
	if melee != null:
		return melee
	var firearm: PackedScene = FIREARM_SCENES.get(KEYS[item])
	return firearm if firearm != null else PICKUP_SCENES.get(item)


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
