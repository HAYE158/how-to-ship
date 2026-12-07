extends RefCounted

## T-39 / T-40 营地升营、商店目录、兔子向导与 Boss 蜜獾召唤状态常量配置（测试初值，集中便于调参）。

const Items := preload("res://scripts/prototype/shore_items.gd")
const Item := Items.Id

enum BossState { IDLE, ACTIVE, FREE_RETRY }

const MAX_CAMP_LEVEL := 1
const CUTSCENE_DURATION_SEC := 2.5
const EVICT_RADIUS := 2.65
const COMBAT_COOLDOWN_MS := 4000
const LURE_PRICE := 20
const RABBIT_QUEST_TARGET := 10
const RABBIT_QUEST_ID := &"first_island_rabbit_hunt"

## 营地商店商品目录（0 级近战三件；1 级免费手枪 + 正式鱼竿 + 冲浪板购买位）。
const SHOP_CATALOG: Array[Dictionary] = [
	{
		"id": &"field_knife",
		"label": "军刀",
		"item_id": Item.FIELD_KNIFE,
		"min_camp_level": 0,
		"price": 10,
		"free_claim": false,
		"category": &"melee",
		"desc": "轻快直刺小刀，适合近身快速抓窗口。",
	},
	{
		"id": &"wooden_stick",
		"label": "木棍",
		"item_id": Item.WOODEN_STICK,
		"min_camp_level": 0,
		"price": 12,
		"free_claim": false,
		"category": &"melee",
		"desc": "过肩挥击木棍，攻击范围更稳。",
	},
	{
		"id": &"baseball_bat",
		"label": "球棍",
		"item_id": Item.BASEBALL_BAT,
		"min_camp_level": 0,
		"price": 18,
		"free_claim": false,
		"category": &"melee",
		"desc": "重型白蜡木球棍，挥击覆盖面更广。",
	},
	{
		"id": &"pistol",
		"label": "手枪",
		"item_id": Item.PISTOL,
		"min_camp_level": 1,
		"price": 0,
		"free_claim": true,
		"category": &"firearm",
		"desc": "1 级营地每人免费限领一把（按游戏 ID 记领，不扣点数）。",
	},
	{
		"id": &"formal_rod",
		"label": "正式鱼竿",
		"item_id": -1,
		"min_camp_level": 1,
		"price": 20,
		"free_claim": false,
		"category": &"gear",
		"desc": "1 级营地解锁的正式垂钓竿位，替代基础木杆。",
	},
	{
		"id": &"surfboard",
		"label": "冲浪板",
		"item_id": -1,
		"min_camp_level": 1,
		"price": 30,
		"free_claim": false,
		"category": &"vehicle",
		"desc": "1 级营地解锁的浅海机动载具购买位（禁止越代购买）。",
	},
]


static func find_product(product_id: StringName) -> Dictionary:
	for entry: Dictionary in SHOP_CATALOG:
		if entry["id"] == product_id:
			return entry
	return {}


static func default_unlocks(camp_level: int) -> Dictionary:
	var lv1 := camp_level >= 1
	return {
		"free_pistol": lv1,
		"formal_rod": lv1,
		"simple_kitchen": lv1,
		"surfboard": lv1,
	}


static func new_rabbit_quest_progress() -> Dictionary:
	return {
		"quest_id": String(RABBIT_QUEST_ID),
		"count": 0,
		"target": RABBIT_QUEST_TARGET,
		"completed": false,
		"reward_claimed": false,
	}


## 计算商店卡片展示态：locked / owned / free_claim / buyable / insufficient。
static func card_state(entry: Dictionary, camp_level: int, points: int,
		owned: bool, pistol_claimed: bool) -> Dictionary:
	var min_lv: int = int(entry.get("min_camp_level", 0))
	var price: int = int(entry.get("price", 0))
	var is_free: bool = bool(entry.get("free_claim", false))
	var label: String = str(entry.get("label", ""))

	if is_free:
		if camp_level < min_lv:
			return {
				"state": &"locked",
				"badge": "未解锁",
				"button_text": "需 %d 级营地" % min_lv,
				"disabled": true,
				"deficit": 0,
				"detail": "先用营地钥匙将营地升至 %d 级，即可免费领取%s。" % [min_lv, label],
			}
		if pistol_claimed:
			return {
				"state": &"owned",
				"badge": "已拥有",
				"button_text": "已领取",
				"disabled": true,
				"deficit": 0,
				"detail": "已按当前游戏 ID 领取过免费手枪（每人限领 1 把）。",
			}
		return {
			"state": &"free_claim",
			"badge": "免费领取",
			"button_text": "免费领取（0 点）",
			"disabled": false,
			"deficit": 0,
			"detail": "1 级营地福利：每人免费限领 1 把，不消耗点数。",
		}

	if owned:
		return {
			"state": &"owned",
			"badge": "已拥有",
			"button_text": "已拥有",
			"disabled": true,
			"deficit": 0,
			"detail": "已购买，无需重复消费。",
		}
	if camp_level < min_lv:
		return {
			"state": &"locked",
			"badge": "未解锁",
			"button_text": "需 %d 级营地" % min_lv,
			"disabled": true,
			"deficit": 0,
			"detail": "前置条件：将营地升至 %d 级后开放购买（%d 点）。" % [min_lv, price],
		}
	var deficit := maxi(0, price - points)
	if deficit > 0:
		return {
			"state": &"insufficient",
			"badge": "可购买",
			"button_text": "还差 %d 点（需 %d）" % [deficit, price],
			"disabled": true,
			"deficit": deficit,
			"detail": "点数不足，还差 %d 点（当前 %d / 需要 %d 点）。" % [deficit, points, price],
		}
	return {
		"state": &"buyable",
		"badge": "可购买",
		"button_text": "购买  %d 点" % price,
		"disabled": false,
		"deficit": 0,
		"detail": "点击扣除 %d 营地点数并立即获得。" % price,
	}


static func boss_state_label(state: int) -> String:
	match state:
		BossState.ACTIVE:
			return "挑战进行中（场上已有 1 只）"
		BossState.FREE_RETRY:
			return "可免费重试（不扣召唤物）"
		_:
			return "待召唤"


## 兔子向导分阶段指引对话（严格仅指首岛方向，不剧透后续岛屿或 Boss 解法）。
static func guide_dialogue(camp_level: int, points: int, lure_count: int,
		boss_state: int, has_key: bool, pistol_claimed: bool) -> String:
	if camp_level < 1:
		if has_key:
			return "你已经拿到营地钥匙了！快回到篝火旁的【升营桩】，手持钥匙按 E 把营地升到 1 级吧。击倒强敌不会自动升营，记得亲自回营升级。"
		if boss_state == BossState.ACTIVE:
			return "内陆草地那边已经有动静了！先去营地商店挑一件顺手的近战武器，再往内陆迎接蜜獾挑战吧。"
		if boss_state == BossState.FREE_RETRY:
			return "刚才撤退也没关系，挑战资格已经替你们留好啦！直接去内陆【蜜獾召唤石】按 E 就能免费再战，不用重复兑换召唤物。"
		if lure_count > 0:
			return "召唤物已经备齐！顺着路牌往内陆草地走，找到【蜜獾召唤石】按 E 即可开启挑战。出发前别忘了准备近战武器。"
		if points < LURE_PRICE:
			return "欢迎来到篝火营地！先去海边木杆架拿木杆钓蟹，回篝火烤熟打包攒点数（当前 %d 点，兑换召唤物还差 %d 点）。有余力时也可以先去营地商店买件近战武器。" % [points, LURE_PRICE - points]
		return "营地点数攒够啦！可以在这里用 %d 点兑换「蜜獾召唤物」，并在营地商店配好近战武器，再去内陆挑战蜜獾赢取营地钥匙。" % LURE_PRICE
	if not pistol_claimed:
		return "太棒了，营地已经升级成 1 级钓鱼小屋！快去小屋旁的【领枪箱】（或在营地商店）免费领取你的专属手枪，每人限领一把哦。"
	return "1 级营地已经就绪：手枪已入手，商店也开放了正式鱼竿和冲浪板购买位。接下来沿着沙滩与浅海继续探索本岛水域吧！"
