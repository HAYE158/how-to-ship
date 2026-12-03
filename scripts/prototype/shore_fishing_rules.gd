extends RefCounted

const Items := preload("res://scripts/prototype/shore_items.gd")
const Item := Items.Id
const LIGHT_BAIT_CONSUMPTION := 0.30
const DEEP_BITE_MS := 2200
const DEEP_REEL_MS := 1250
const MAX_ISLAND := 5

## 测试配置。价格单位为营地点数，渔获价格留给后续销售使用。
const SHOP_PRICES := {
	Item.BAIT_BEGINNER: 4,
	Item.BAIT_INTERMEDIATE: 8,
	Item.BAIT_EXPERT: 12,
	Item.BAIT_MASTER: 16,
}
const SHALLOW_POOL := {
	Item.CRAB: { "weight": 70, "price": 2 },
	Item.LOBSTER: { "weight": 30, "price": 3 },
	Item.FISH_SILVER: { "weight": 42, "price": 5 },
	Item.FISH_BLUE: { "weight": 28, "price": 8 },
	Item.FISH_RED: { "weight": 16, "price": 12 },
	Item.FISH_GOLD: { "weight": 7, "price": 17 },
}
const DEEP_POOL := {
	Item.CRAB: { "weight": 50, "price": 2 },
	Item.LOBSTER: { "weight": 50, "price": 3 },
	Item.FISH_DEEP_GRAY: { "weight": 38, "price": 9 },
	Item.FISH_DEEP_CYAN: { "weight": 24, "price": 14 },
	Item.FISH_DEEP_VIOLET: { "weight": 14, "price": 20 },
	Item.FISH_DEEP_GOLD: { "weight": 7, "price": 28 },
}


static func shop_unlock_island(item: int) -> int:
	return 2 + item - Item.BAIT_BEGINNER if Items.is_shop_bait(item) else 0


static func guaranteed_tier(bait: int) -> int:
	var tier := Items.fish_tier(bait)
	if tier > 0:
		return tier
	if Items.is_natural_bait(bait) and bait != Item.CRAB and bait != Item.LOBSTER:
		return 1
	return 0


static func roll_catch(bait: int, deep: bool, rng: RandomNumberGenerator) -> int:
	var pool := DEEP_POOL if deep else SHALLOW_POOL
	var minimum := guaranteed_tier(bait)
	var maximum := 0
	if minimum > 0:
		maximum = mini(minimum + 1, 4)
	elif Items.is_shop_bait(bait):
		maximum = shop_unlock_island(bait) - 1
	elif bait == Item.CRAB or bait == Item.LOBSTER:
		maximum = 1
	var eligible := []
	var total := 0
	for item: int in pool:
		var tier := Items.fish_tier(item)
		if tier >= minimum and tier <= maximum:
			eligible.append(item)
			total += int(pool[item]["weight"])
	if total <= 0:
		return Item.EMPTY
	var pick := rng.randi_range(1, total)
	for item: int in eligible:
		pick -= int(pool[item]["weight"])
		if pick <= 0:
			return item
	return Item.EMPTY


static func consume_on_bite(bait: int, rng: RandomNumberGenerator) -> bool:
	return guaranteed_tier(bait) > 0 or (Items.is_bait(bait) and rng.randf() < LIGHT_BAIT_CONSUMPTION)
