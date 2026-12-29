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
	ROAST_BERRY, ROAST_COCONUT, ROAST_TREE_FRUIT, ROAST_RABBIT, ROAST_SQUIRREL,
	ROAST_FOX_MEAT, ROAST_BADGER_MEAT, ROAST_LOBSTER, ROAST_FISH,
	MEAL_FRUIT_BBQ, MEAL_FRUIT_SEAFOOD, MEAL_FRUIT_FEAST, MEAL_MEAT_BBQ,
	TIDE_CLAW,
	MEAL_SEA_FEAST, MEAL_SURF_TURF, MEAL_ISLAND, MEAL_ODD,
	ROAST_MOONFIN,
	ROAST_SILVER, ROAST_BLUE, ROAST_RED, ROAST_GOLD, ROAST_DEEP_GRAY, ROAST_DEEP_CYAN, ROAST_DEEP_VIOLET, ROAST_DEEP_GOLD,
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
	&"roast_berry", &"roast_coconut", &"roast_tree_fruit", &"roast_rabbit", &"roast_squirrel",
	&"roast_fox_meat", &"roast_badger_meat", &"roast_lobster", &"roast_fish",
	&"meal_fruit_bbq", &"meal_fruit_seafood", &"meal_fruit_feast", &"meal_meat_bbq",
	&"tide_claw",
	&"meal_sea_feast", &"meal_surf_turf", &"meal_island", &"meal_odd",
	&"roast_moonfin",
	&"roast_silver", &"roast_blue", &"roast_red", &"roast_gold", &"roast_deep_gray", &"roast_deep_cyan", &"roast_deep_violet", &"roast_deep_gold",
]
const LABELS := [
	"", "木杆", "生蟹", "良好烤蟹", "普通烤蟹", "蝴蝶刀", "军刀", "折刀", "木棍", "球棍",
	"野兔", "松鼠", "龙虾", "海胆", "海蜇", "狐肉", "浣熊肉", "蜜獾肉", "营地钥匙", "贝壳", "海螺",
	"新手鱼饵", "中级鱼饵", "专家鱼饵", "大师鱼饵",
	"银纹飞鱼", "蓝鳍飞鱼", "赤尾飞鱼", "金鳍飞鱼",
	"深水灰鳍鱼", "深水青纹鱼", "深水紫鳍鱼", "深水金背鱼",
	"手枪", "步枪", "狙击枪",
	"红串浆果", "椰子", "蜜金果", "潮纹珠贝", "月鳍鱼", "潮汐便当", "山林便当", "海陆拼盒", "潮汐之印",
	"烤浆果", "烤椰子", "烤蜜金果", "烤野兔", "烤松鼠", "烤狐肉", "烤蜜獾肉", "烤龙虾", "烤鱼",
	"水果烧烤大餐", "水果海鲜大餐", "水果大餐", "肉类烧烤",
	"洞窟蟹钳",
	"海鲜大餐", "海鲜烤肉大餐", "海陆水果大餐", "奇妙的便当",
	"烤月鳍鱼",
	"烤银纹飞鱼", "烤蓝鳍飞鱼", "烤赤尾飞鱼", "烤金鳍飞鱼", "烤深水灰鳍飞鱼", "烤深水青纹飞鱼", "烤深水紫鳍飞鱼", "烤深水金背飞鱼",
]
const FOOD := {
	Id.ROAST_SILVER: {"satiety": 34, "health": 12},
	Id.ROAST_BLUE: {"satiety": 34, "health": 12},
	Id.ROAST_RED: {"satiety": 34, "health": 12},
	Id.ROAST_GOLD: {"satiety": 34, "health": 12},
	Id.ROAST_DEEP_GRAY: {"satiety": 34, "health": 12},
	Id.ROAST_DEEP_CYAN: {"satiety": 34, "health": 12},
	Id.ROAST_DEEP_VIOLET: {"satiety": 34, "health": 12},
	Id.ROAST_DEEP_GOLD: {"satiety": 34, "health": 12},

	Id.MEAL_SEA_FEAST: {"satiety": 65, "health": 35},
	Id.MEAL_SURF_TURF: {"satiety": 70, "health": 38},
	Id.MEAL_ISLAND: {"satiety": 70, "health": 38},
	Id.MEAL_ODD: {"satiety": 10, "health": 0},
	# 生肉与生虾蟹（工单 07 §07：仅直接恢复饱食度，不直接加血）
	Id.CRAB: {"satiety": 10, "health": 0},
	Id.LOBSTER: {"satiety": 12, "health": 0},
	Id.RABBIT: {"satiety": 12, "health": 0},
	Id.SQUIRREL: {"satiety": 10, "health": 0},
	Id.FOX_MEAT: {"satiety": 14, "health": 0},
	Id.RACCOON_MEAT: {"satiety": 12, "health": 0},
	Id.BADGER_MEAT: {"satiety": 14, "health": 0},
	# 野生水果（少量饱食度 + 少量生命）
	Id.BERRY: {"satiety": 12, "health": 2, "regrow": 75.0, "stack_limit": 1},
	Id.COCONUT: {"satiety": 28, "health": 5, "regrow": 150.0, "stack_limit": 1},
	Id.TREE_FRUIT: {"satiety": 20, "health": 3, "regrow": 105.0, "stack_limit": 1},
	# 单件熟食（中等饱食度 + 中等生命）
	Id.ROAST_BERRY: {"satiety": 18, "health": 6, "regrow": 75.0, "stack_limit": 1},
	Id.ROAST_COCONUT: {"satiety": 38, "health": 12},
	Id.ROAST_TREE_FRUIT: {"satiety": 28, "health": 9},
	Id.GOOD_CRAB: {"satiety": 32, "health": 12},
	Id.ORDINARY_CRAB: {"satiety": 22, "health": 6},
	Id.ROAST_LOBSTER: {"satiety": 32, "health": 12},
	Id.ROAST_RABBIT: {"satiety": 34, "health": 12},
	Id.ROAST_SQUIRREL: {"satiety": 30, "health": 10},
	Id.ROAST_FOX_MEAT: {"satiety": 36, "health": 12},
	Id.ROAST_BADGER_MEAT: {"satiety": 40, "health": 14},
	Id.ROAST_FISH: {"satiety": 34, "health": 12},
	Id.ROAST_MOONFIN: {"satiety": 34, "health": 12},
	# 旧便当与拼盒（兼容旧存档，可读可食可卖）
	Id.SEA_BOX: {"satiety": 35, "health": 15},
	Id.LAND_BOX: {"satiety": 38, "health": 16},
	Id.MIX_BOX: {"satiety": 55, "health": 28},
	# 一级烤架大餐（大量饱食度 + 大量生命）
	Id.MEAL_FRUIT_FEAST: {"satiety": 55, "health": 30},
	Id.MEAL_FRUIT_BBQ: {"satiety": 65, "health": 35},
	Id.MEAL_FRUIT_SEAFOOD: {"satiety": 65, "health": 35},
	Id.MEAL_MEAT_BBQ: {"satiety": 75, "health": 40},
}
## Work Order 07 §06: one raw ingredient in the hand becomes its own roasted item at the campfire.
const ROAST := {
	Id.BERRY: Id.ROAST_BERRY,
	Id.COCONUT: Id.ROAST_COCONUT,
	Id.TREE_FRUIT: Id.ROAST_TREE_FRUIT,
	Id.CRAB: Id.GOOD_CRAB,
	Id.LOBSTER: Id.ROAST_LOBSTER,
	Id.RABBIT: Id.ROAST_RABBIT,
	Id.SQUIRREL: Id.ROAST_SQUIRREL,
	Id.FOX_MEAT: Id.ROAST_FOX_MEAT,
	Id.RACCOON_MEAT: Id.ROAST_FOX_MEAT,
	Id.BADGER_MEAT: Id.ROAST_BADGER_MEAT,
	Id.MOONFIN: Id.ROAST_MOONFIN,
	Id.FISH_SILVER: Id.ROAST_SILVER,
	Id.FISH_BLUE: Id.ROAST_BLUE,
	Id.FISH_RED: Id.ROAST_RED,
	Id.FISH_GOLD: Id.ROAST_GOLD,
	Id.FISH_DEEP_GRAY: Id.ROAST_DEEP_GRAY,
	Id.FISH_DEEP_CYAN: Id.ROAST_DEEP_CYAN,
	Id.FISH_DEEP_VIOLET: Id.ROAST_DEEP_VIOLET,
	Id.FISH_DEEP_GOLD: Id.ROAST_DEEP_GOLD,
}
const ROAST_TINT := Color(0.86, 0.56, 0.34, 1.0)
const MELEE_SCENES: Dictionary[StringName, PackedScene] = {
	&"tide_claw": preload("res://assets/道具/tide_claw.tscn"),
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
	Id.MEAL_SEA_FEAST: preload("res://assets/岛屿/lagoon_island/meal_sea_feast.scn"),
	Id.MEAL_SURF_TURF: preload("res://assets/岛屿/lagoon_island/meal_surf_turf.scn"),
	Id.MEAL_ISLAND: preload("res://assets/岛屿/lagoon_island/meal_island.scn"),
	Id.MEAL_ODD: preload("res://assets/岛屿/lagoon_island/meal_odd.scn"),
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
	Id.ROAST_COCONUT: preload("res://assets/岛屿/lagoon_island/Coconut.scn"),
	Id.ROAST_TREE_FRUIT: preload("res://assets/岛屿/lagoon_island/OrchardFruit.scn"),
	Id.ROAST_RABBIT: preload("res://assets/动物/white_rabbit.tscn"),
	Id.ROAST_SQUIRREL: preload("res://assets/动物/squirrel.tscn"),
	Id.ROAST_FOX_MEAT: preload("res://assets/道具/fox_meat.tscn"),
	Id.ROAST_BADGER_MEAT: preload("res://assets/道具/badger_meat.tscn"),
	Id.ROAST_LOBSTER: preload("res://assets/动物/lobster.tscn"),
	Id.ROAST_FISH: preload("res://assets/动物/flying_fish.tscn"),
	Id.MEAL_FRUIT_BBQ: preload("res://assets/岛屿/lagoon_island/meal_fruit_bbq.scn"),
	Id.MEAL_FRUIT_SEAFOOD: preload("res://assets/岛屿/lagoon_island/meal_fruit_seafood.scn"),
	Id.MEAL_FRUIT_FEAST: preload("res://assets/岛屿/lagoon_island/meal_fruit_feast.scn"),
	Id.MEAL_MEAT_BBQ: preload("res://assets/岛屿/lagoon_island/meal_meat_bbq.scn"),
	Id.TIDE_OPAL: preload("res://assets/岛屿/lagoon_island/TideOpal.scn"),
	Id.MOONFIN: preload("res://assets/岛屿/lagoon_island/Moonfin.scn"),
	Id.ROAST_MOONFIN: preload("res://assets/岛屿/lagoon_island/Moonfin.scn"),
}


static func is_edible(item: int) -> bool:
	return FOOD.has(item)


static func is_roastable(item: int) -> bool:
	return ROAST.has(item)


static func is_cooked(item: int) -> bool:
	return ROAST.values().has(item) or item in [Id.ORDINARY_CRAB,Id.ROAST_FISH]


static func is_feast(item: int) -> bool:
	return (item >= Id.MEAL_FRUIT_BBQ and item <= Id.MEAL_MEAT_BBQ) or item in [Id.MEAL_SEA_FEAST, Id.MEAL_SURF_TURF, Id.MEAL_ISLAND]


static func ingredient_category(item: int) -> StringName:
	if item in [Id.BERRY, Id.COCONUT, Id.TREE_FRUIT]:
		return &"fruit"
	if item in [Id.RABBIT, Id.SQUIRREL, Id.FOX_MEAT, Id.RACCOON_MEAT, Id.BADGER_MEAT]:
		return &"meat"
	if item in [Id.CRAB, Id.LOBSTER, Id.MOONFIN] or fish_tier(item) > 0:
		return &"seafood"
	return &""


static func tint_cooked(model: Node3D, item: int) -> void:
	if model == null or item < Id.ROAST_BERRY or item > Id.ROAST_FISH:
		return
	var meshes: Array = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.push_front(model)
	var cache := {}
	for mesh_node: MeshInstance3D in meshes:
		if mesh_node.mesh == null:
			continue
		var surf_count := mesh_node.mesh.get_surface_count()
		if surf_count <= 0:
			continue
		if mesh_node.material_override is StandardMaterial3D or surf_count == 1:
			var base: Material = mesh_node.material_override if mesh_node.material_override is StandardMaterial3D else mesh_node.get_active_material(0)
			if base is StandardMaterial3D:
				if not cache.has(base):
					var copy := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
					copy.albedo_color = copy.albedo_color * ROAST_TINT
					copy.roughness = clampf(copy.roughness * 0.85, 0.45, 0.88)
					cache[base] = copy
				mesh_node.material_override = cache[base]
		elif DisplayServer.get_name() != "headless":
			for surf in surf_count:
				var base: Material = mesh_node.get_active_material(surf)
				if base is StandardMaterial3D:
					if not cache.has(base):
						var copy := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
						copy.albedo_color = copy.albedo_color * ROAST_TINT
						copy.roughness = clampf(copy.roughness * 0.85, 0.45, 0.88)
						cache[base] = copy
					mesh_node.set_surface_override_material(surf, cache[base])


static func is_long_weapon(key: StringName) -> bool:
	return key in [&"wooden_stick",&"baseball_bat",&"tide_claw"]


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


static func raw_fish(item: int) -> int:
	return Id.FISH_SILVER+item-Id.ROAST_SILVER if item>=Id.ROAST_SILVER and item<=Id.ROAST_DEEP_GOLD else item


static func fish_tint(item: int) -> Color:
	item = raw_fish(item)
	return FISH_TINTS[item - Id.FISH_SILVER] if fish_tier(item) > 0 else Color.WHITE


static func tint_fish(model: Node3D, item: int) -> void:
	item = raw_fish(item)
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
	if fish_tier(item) > 0 or item in range(Id.ROAST_SILVER,Id.ROAST_DEEP_GOLD+1):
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
