extends SceneTree
## T-39 & T-40 单人自动化验收脚本：
## 校验 0→1 升营（无钥匙提示、仅持有未手持提示、战斗态拦截、占座弹开无伤、扣 1 把钥匙、
## 重复使用不扣不升、过场去重）、每人限领 1 把免费手枪（含 4 人并发与 game_id 防重复）、
## 1 级解锁位（正式鱼竿/简易厨房/冲浪板）、营地商店三态卡片与原子购买（禁止越代、差额提示、
## 重复购买不扣点、已拥有置灰）、兔子向导免伤与不剧透对话/隐藏任务接口、
## Boss 蜜獾三态召唤机（IDLE → ACTIVE → FREE_RETRY → ACTIVE → IDLE，防双 Boss 叠加）。

const Items := preload("res://scripts/prototype/shore_items.gd")
const CampDefs := preload("res://scripts/prototype/camp_defs.gd")
const CampPanel := preload("res://scripts/prototype/shore_camp_panel.gd")
const Wildlife := preload("res://scripts/prototype/shore_wildlife.gd")
const Item := Items.Id

var _coast: Node3D
var _player: Player
var _angler: Variant
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := (load("res://assets/水/测试场地.tscn") as PackedScene).instantiate()
	_coast = scene.get_node("Prototype")
	_player = scene.get_node("Player")
	var temp_dir := OS.get_environment("TEMP")
	if temp_dir.is_empty():
		temp_dir = "user://"
	_coast._game_id_path = temp_dir.path_join("ship_camp_check_%d.cfg" % OS.get_process_id())
	root.add_child(scene)
	current_scene = scene
	await _pause(0.25)
	_coast._hud._game_id_input.text_submitted.emit("营地测试")
	DirAccess.remove_absolute(_coast._game_id_path)
	_angler = _coast._anglers[1]

	await _check_rabbit_guide_and_quest()
	await _check_boss_summon_and_free_retry()
	await _check_shop_pre_upgrade()
	await _check_camp_upgrade_and_eviction()
	await _check_free_pistol_and_four_player_race()
	await _check_shop_post_upgrade()

	print("T39/T40 CAMP SINGLEPLAYER: ", "PASS" if _failures == 0 else "FAIL")
	quit(int(_failures != 0))


func _check_rabbit_guide_and_quest() -> void:
	var guide: Node3D = _coast._props.targets.get(&"rabbit_guide")
	_check(guide != null and bool(guide.get_meta(&"invulnerable_npc", false)),
			"T-40 rabbit guide exists and is marked invulnerable NPC")
	_check(guide != null and guide.get_node_or_null("GuideVisual") != null,
			"T-40 rabbit guide has distinct visual node (scarf + explorer cap)")
	var hurtboxes := 0
	if guide != null:
		for area: Area3D in guide.find_children("*", "Area3D", true, false):
			if (area.collision_layer & Wildlife.HIT_LAYER) != 0:
				hurtboxes += 1
	_check(hurtboxes == 0, "T-40 rabbit guide has zero Wildlife.HIT_LAYER hurtboxes (cannot be killed)")
	var in_pool := false
	for site in _coast._wildlife._sites:
		if guide != null and (site.root == guide or guide.is_ancestor_of(site.root)):
			in_pool = true
	_check(not in_pool, "T-40 rabbit guide is excluded from wildlife hunting/drop pool")

	# 验证各阶段对话不剧透第 2 岛、狼或三头鲨解法
	var spoilers := ["第二岛", "第2岛", "狼", "三头鲨", "追猎者", "船网"]
	var states_to_check := [
		CampDefs.guide_dialogue(0, 0, 0, CampDefs.BossState.IDLE, false, false),
		CampDefs.guide_dialogue(0, 25, 0, CampDefs.BossState.IDLE, false, false),
		CampDefs.guide_dialogue(0, 5, 1, CampDefs.BossState.IDLE, false, false),
		CampDefs.guide_dialogue(0, 5, 0, CampDefs.BossState.ACTIVE, false, false),
		CampDefs.guide_dialogue(0, 5, 0, CampDefs.BossState.FREE_RETRY, false, false),
		CampDefs.guide_dialogue(0, 5, 0, CampDefs.BossState.IDLE, true, false),
		CampDefs.guide_dialogue(1, 5, 0, CampDefs.BossState.IDLE, false, false),
		CampDefs.guide_dialogue(1, 5, 0, CampDefs.BossState.IDLE, false, true),
	]
	var clean_dialogue := true
	for line: String in states_to_check:
		if line.is_empty():
			clean_dialogue = false
		for bad: String in spoilers:
			if line.contains(bad):
				clean_dialogue = false
	_check(clean_dialogue, "T-40 rabbit guide dialogues stay on Island 1 with zero spoilers")

	# 隐藏任务预留接口
	var q0: Dictionary = _coast.get_rabbit_guide_quest_progress()
	_check(int(q0.get("count", -1)) == 0 and int(q0.get("target", 0)) == 10 and not bool(q0.get("reward_claimed", true)),
			"T-40 rabbit_guide_quest_progress initialized cleanly")
	var q1: Dictionary = _coast.record_rabbit_guide_kill(1)
	_check(int(q1.get("count", -1)) == 1 and int(_coast._rabbit_quest_count) == 1 and not bool(q1.get("completed", true)),
			"T-40 record_rabbit_guide_kill increments counter cleanly")
	_coast.rabbit_guide_quest_progress = CampDefs.new_rabbit_quest_progress()
	_coast._rabbit_quest_count = 0


func _check_boss_summon_and_free_retry() -> void:
	# 切到纯 IDLE 新档态
	_coast.reset_boss_encounter_to_idle()
	await _pause(0.1)
	_check(_coast.get_boss_state() == CampDefs.BossState.IDLE and _coast._wildlife.count_active_bosses() == 0,
			"T-40 boss encounter starts in IDLE with 0 active bosses after reset")

	# 点数不足兑换召唤物 → 差额提示、不扣点
	_coast._points = 12
	_coast._publish()
	_coast._send_action(&"exchange_lure")
	await _pause(0.08)
	_check(_coast._points == 12 and _coast.get_badger_lures() == 0 and String(_angler.notice).contains("还差 8 点"),
			"T-40 lure exchange reports exact deficit when points insufficient")

	# 无召唤物召唤 → 拒绝
	await _move_to_prop(&"boss_summon")
	_coast._send_action(&"boss_summon")
	await _pause(0.08)
	_check(_coast.get_boss_state() == CampDefs.BossState.IDLE and _coast._wildlife.count_active_bosses() == 0,
			"T-40 cannot summon boss with 0 lures")

	# 兑换 1 份召唤物并召唤 → IDLE -> ACTIVE（扣 1 份）
	_coast._points = 40
	_coast._publish()
	_coast._send_action(&"exchange_lure")
	await _pause(0.08)
	_check(_coast._points == 20 and _coast.get_badger_lures() == 1,
			"T-40 lure exchange deducts LURE_PRICE (20) and grants 1 lure")
	_coast._send_action(&"boss_summon")
	await _pause(0.08)
	_check(_coast.get_boss_state() == CampDefs.BossState.ACTIVE
			and _coast.get_badger_lures() == 0
			and _coast._wildlife.count_active_bosses() == 1,
			"T-40 summon consumes 1 lure and spawns exactly 1 Boss badger")

	# 再买 1 份召唤物并在 ACTIVE 状态下重复召唤 → 拒绝、不扣召唤物、不叠双 Boss
	_coast._send_action(&"exchange_lure")
	await _pause(0.08)
	_check(_coast.get_badger_lures() == 1, "T-40 holds reserve lure while boss is active")
	_coast._send_action(&"boss_summon")
	await _pause(0.08)
	_check(_coast.get_boss_state() == CampDefs.BossState.ACTIVE
			and _coast.get_badger_lures() == 1
			and _coast._wildlife.count_active_bosses() == 1,
			"T-40 duplicate summon during ACTIVE is rejected without consuming lure or spawning 2nd boss")

	# 模拟团灭（单人血量归零）→ ACTIVE -> FREE_RETRY，Boss 撤离且不掉钥匙
	_coast._on_creature_attack("Boss蜜獾", 1, _player.global_position, _coast.TEST_PLAYER_HP)
	await _pause(0.15)
	_check(_coast.get_boss_state() == CampDefs.BossState.FREE_RETRY
			and _coast._wildlife.count_active_bosses() == 0
			and not _coast._wildlife.is_boss_key_issued(),
			"T-40 party wipe transitions ACTIVE -> FREE_RETRY and despawns boss without dropping key")

	# FREE_RETRY 期间拒绝多余兑换
	_coast._points = 30
	_coast._publish()
	_coast._send_action(&"exchange_lure")
	await _pause(0.06)
	_check(_coast._points == 30 and _coast.get_badger_lures() == 1,
			"T-40 lure exchange blocked while FREE_RETRY qualification is active")

	# 快速复活后免费重试 → 不消耗备用召唤物（仍为 1）
	_angler.respawn_remaining = 0.01
	await _pause(0.45)
	await _move_to_prop(&"boss_summon")
	_coast._send_action(&"boss_summon")
	await _pause(0.08)
	_check(_coast.get_boss_state() == CampDefs.BossState.ACTIVE
			and _coast.get_badger_lures() == 1
			and _coast._wildlife.count_active_bosses() == 1,
			"T-40 FREE_RETRY re-summons boss with 0 lure consumed")

	# 击杀 Boss → ACTIVE -> IDLE，且首杀掉落 camp_key ×1
	var boss_site = _coast._wildlife.boss_site()
	var boss_idx: int = _coast._wildlife._sites.find(boss_site)
	_coast._wildlife.damage(boss_idx, 10, 1)
	await _pause(0.15)
	_check(_coast.get_boss_state() == CampDefs.BossState.IDLE
			and boss_site.token > 0
			and boss_site.loot.count(Item.CAMP_KEY) == 1,
			"T-40 killing summoned boss resets to IDLE and issues first-clear camp_key")
	# 拾取首杀钥匙，同时清理备用召唤物与战斗冷却
	_player.place_on_foot(boss_site.root.global_position + Vector3(0.4, 0, 0))
	await _pause(0.12)
	_coast._send_action(&"loot", boss_site.token)
	await _pause(0.1)
	_check(_angler.items.has(Item.CAMP_KEY), "T-39 player picked up first-clear camp_key")
	_coast._badger_lures = 0
	_coast._last_combat_ms = -100000


func _check_shop_pre_upgrade() -> void:
	_check(_coast.get_camp_level() == 0
			and not _coast.is_camp_feature_unlocked(&"surfboard")
			and not _coast.is_camp_feature_unlocked(&"formal_rod")
			and not _coast.is_camp_feature_unlocked(&"simple_kitchen")
			and not _coast.is_camp_feature_unlocked(&"free_pistol"),
			"T-39 level-1 unlocks are locked at camp_level == 0")

	# 给充足点数，校验不能越代买 formal_rod / surfboard / 领免费手枪
	_coast._points = 100
	_coast._publish()
	_coast._show_camp_panel(CampPanel.TabMode.SHOP)
	_check(not _player.pointer_captured and _coast._hud.camp_panel.visible,
			"T-40 opening camp shop releases mouse capture")
	var cards: Dictionary = _coast._hud.camp_panel.get_card_states()
	_check(cards[&"surfboard"]["state"] == &"locked" and bool(cards[&"surfboard"]["disabled"])
			and cards[&"formal_rod"]["state"] == &"locked" and bool(cards[&"formal_rod"]["disabled"])
			and cards[&"pistol"]["state"] == &"locked" and bool(cards[&"pistol"]["disabled"]),
			"T-40 shop UI marks lv1 items & pistol as locked before upgrade")
	_coast._send_camp_buy(&"surfboard")
	_coast._send_camp_buy(&"formal_rod")
	await _pause(0.08)
	_check(_coast._points == 100 and not _coast.get_player_purchased().has("surfboard")
			and not _coast.get_player_purchased().has("formal_rod"),
			"T-40 authoritative RPC rejects cross-tier purchase before camp level 1")

	# 未升营前在手枪箱按 E 提示需先升至 1 级
	_coast._show_camp_panel(CampPanel.TabMode.NONE)
	_check(_player.pointer_captured and not _coast._hud.camp_panel.visible,
			"T-40 closing camp shop restores mouse capture")
	await _move_to_prop(&"pistol_crate")
	_coast._send_action(&"pistol_crate")
	await _pause(0.08)
	_check(not _angler.items.has(Item.PISTOL) and String(_angler.notice).contains("1 级"),
			"T-39 pistol crate rejects claim before camp upgrade with clear hint")

	# 点数不足买 0 级球棍（18点）→ 提示精确差额
	_coast._points = 5
	_coast._publish()
	_coast._show_camp_panel(CampPanel.TabMode.SHOP)
	cards = _coast._hud.camp_panel.get_card_states()
	_check(cards[&"baseball_bat"]["state"] == &"insufficient"
			and int(cards[&"baseball_bat"]["deficit"]) == 13
			and String(cards[&"baseball_bat"]["button_text"]).contains("还差 13 点"),
			"T-40 shop card displays exact deficit when points are short")
	_coast._send_camp_buy(&"baseball_bat")
	await _pause(0.06)
	_check(_coast._points == 5 and not _angler.items.has(Item.BASEBALL_BAT)
			and String(_angler.notice).contains("还差 13 点"),
			"T-40 authoritative buy rejects insufficient points without going negative")

	# 0 级购买军刀（10点）→ 扣点发货 → 重复购买不扣点、UI 置灰
	_coast._points = 25
	_coast._publish()
	_coast._send_camp_buy(&"field_knife")
	await _pause(0.06)
	_check(_coast._points == 15 and _angler.items.has(Item.FIELD_KNIFE),
			"T-40 level-0 melee purchase succeeds and deducts 10 points")
	_coast._send_camp_buy(&"field_knife")
	_coast._send_camp_buy(&"field_knife")
	await _pause(0.06)
	cards = _coast._hud.camp_panel.get_card_states()
	_check(_coast._points == 15
			and _angler.items.count(Item.FIELD_KNIFE) == 1
			and cards[&"field_knife"]["state"] == &"owned"
			and bool(cards[&"field_knife"]["disabled"]),
			"T-40 repeat purchase prevented with zero extra deduction and owned card disabled")
	_coast._show_camp_panel(CampPanel.TabMode.NONE)


func _check_camp_upgrade_and_eviction() -> void:
	var key_slot: int = _angler.items.find(Item.CAMP_KEY)
	# 先临时拿掉钥匙测“无钥匙提示”
	_angler.items[key_slot] = Item.EMPTY
	_angler.active = -1
	_coast._publish()
	await _move_to_prop(&"camp_upgrade")
	_coast._send_action(&"camp_upgrade")
	await _pause(0.06)
	_check(_coast.get_camp_level() == 0 and String(_angler.notice).contains("缺少营地钥匙"),
			"T-39 upgrade without key gives clear missing-key hint")

	# 放回背包但未手持 → 提示先手持，不扣钥匙
	_angler.items[key_slot] = Item.CAMP_KEY
	_angler.active = -1
	_coast._publish()
	_coast._send_action(&"camp_upgrade")
	await _pause(0.06)
	_check(_coast.get_camp_level() == 0 and _angler.items.count(Item.CAMP_KEY) == 1,
			"T-39 upgrade requires holding key and preserves unheld key")

	# 选中钥匙，但处于战斗状态 → 拒绝升级且不扣钥匙
	_coast._send_action(&"select", key_slot)
	await _pause(0.05)
	_coast._last_combat_ms = Time.get_ticks_msec()
	_coast._send_action(&"camp_upgrade")
	await _pause(0.06)
	_check(_coast.get_camp_level() == 0 and _angler.items.count(Item.CAMP_KEY) == 1
			and String(_angler.notice).contains("战斗"),
			"T-39 upgrade blocked during combat without consuming key")
	_coast._last_combat_ms = -100000

	# 安排 1 名占位玩家坐在营地枕木上 + 另 1 名站在篝火旁，验证升级时强制安全弹开且无伤
	var camper = _coast._new_angler("占位队友")
	camper.position = _coast._props.camp_seat_world_position()
	_coast._anglers[99] = camper
	_coast._camp_seat_occupant = 99
	var hp_before: int = camper.health

	# 本地玩家手持钥匙在篝火旁触发 0 -> 1 升营
	_player.place_on_foot(_coast._props.targets[&"camp"].global_position + Vector3(0.9, 0.05, -0.5))
	await _pause(0.12)
	var self_hp_before: int = _angler.health
	_coast._send_action(&"camp")
	await _pause(0.15)
	var camp_pos: Vector3 = _coast._props.camp_world_position()
	var camper_dist := Vector2(camper.position.x - camp_pos.x, camper.position.z - camp_pos.z).length()
	var self_dist := Vector2(_player.global_position.x - camp_pos.x, _player.global_position.z - camp_pos.z).length()
	_check(_coast.get_camp_level() == 1 and _angler.items.count(Item.CAMP_KEY) == 0,
			"T-39 0->1 camp upgrade consumes exactly 1 camp_key")
	_check(_coast._camp_seat_occupant == 0
			and camper_dist > CampDefs.EVICT_RADIUS
			and self_dist > CampDefs.EVICT_RADIUS
			and camper.health == hp_before
			and _angler.health == self_hp_before,
			"T-39 seated & nearby players safely evicted outside camp zone with 0 damage")
	_check(_coast._cutscene_seen_count == 1 and _coast._props._level1_hut.visible,
			"T-39 cutscene RPC fired once and level-1 fishing hut became visible (non-blocking headless)")
	_check(_coast.is_camp_feature_unlocked(&"free_pistol")
			and _coast.is_camp_feature_unlocked(&"formal_rod")
			and _coast.is_camp_feature_unlocked(&"simple_kitchen")
			and _coast.is_camp_feature_unlocked(&"surfboard"),
			"T-39 all level-1 features unlocked after upgrade")

	# 重复事务 ID 过场去重
	_coast._receive_camp_cutscene(_coast._camp_tx_id, 1)
	_check(_coast._cutscene_seen_count == 1, "T-39 duplicate camp cutscene tx_id ignored")

	# 清理虚拟占位玩家
	_coast._anglers.erase(99)
	if _coast._remote_players.has(99):
		_coast._remote_players[99].queue_free()
		_coast._remote_players.erase(99)

	# 1 级后再手持一把钥匙尝试升级 → 不重复升级、不扣钥匙
	_angler.items[key_slot] = Item.CAMP_KEY
	_angler.active = key_slot
	_coast._publish()
	await _pause(0.35)
	await _move_to_prop(&"camp_upgrade")
	_coast._send_action(&"camp_upgrade")
	await _pause(0.06)
	_check(_coast.get_camp_level() == 1 and _angler.items.count(Item.CAMP_KEY) == 1
			and String(_angler.notice).contains("未消耗"),
			"T-39 repeat key use at level 1 does not upgrade again or consume key")
	_angler.items[key_slot] = Item.EMPTY
	_angler.active = -1
	_coast._publish()


func _check_free_pistol_and_four_player_race() -> void:
	var pts_before: int = _coast._points
	await _move_to_prop(&"pistol_crate")
	_coast._send_action(&"pistol_crate")
	await _pause(0.06)
	_check(_angler.items.count(Item.PISTOL) == 1
			and _coast._points == pts_before
			and _coast.is_pistol_claimed("营地测试"),
			"T-39 local player claims 1 free pistol at level 1 (0 points spent)")
	# 再次领取被拒
	_coast._send_action(&"pistol_crate")
	_coast._send_action(&"claim_pistol")
	await _pause(0.06)
	_check(_angler.items.count(Item.PISTOL) == 1, "T-39 repeat free pistol claim rejected")

	# 模拟 4 人（含 3 名联机队友）同时连续按 E 领枪 + 断线换 peer_id 重连再领
	var crate_pos: Vector3 = _coast._props.targets[&"pistol_crate"].global_position
	var mock_ids := [201, 202, 203]
	var mock_gids := ["水手甲", "水手乙", "水手丙"]
	for i in range(3):
		var a = _coast._new_angler(mock_gids[i])
		a.position = crate_pos
		_coast._anglers[mock_ids[i]] = a
	# 同帧每人连发 3 次
	for _burst in range(3):
		_coast._handle_action(1, &"pistol_crate", -1, Vector3.ZERO)
		for pid in mock_ids:
			_coast._handle_action(pid, &"pistol_crate", -1, Vector3.ZERO)
	var all_exact_one: bool = (_angler.items.count(Item.PISTOL) == 1)
	for pid in mock_ids:
		if _coast._anglers[pid].items.count(Item.PISTOL) != 1:
			all_exact_one = false
	_check(all_exact_one, "T-39 4-player simultaneous pistol claim grants exactly 1 pistol each")

	# 模拟“水手甲”断线后以新 peer_id=301 重连并再次领枪 → 拒绝！
	_coast._anglers.erase(201)
	var rejoined = _coast._new_angler("水手甲")
	rejoined.position = crate_pos
	_coast._anglers[301] = rejoined
	_coast._handle_action(301, &"pistol_crate", -1, Vector3.ZERO)
	_check(rejoined.items.count(Item.PISTOL) == 0,
			"T-39 reconnected peer with same game_id cannot claim a 2nd free pistol")
	for pid in [202, 203, 301]:
		_coast._anglers.erase(pid)
	_coast._publish()


func _check_shop_post_upgrade() -> void:
	_coast._points = 60
	_coast._publish()
	_coast._show_camp_panel(CampPanel.TabMode.SHOP)
	var cards: Dictionary = _coast._hud.camp_panel.get_card_states()
	_check(cards[&"pistol"]["state"] == &"owned" and bool(cards[&"pistol"]["disabled"])
			and cards[&"formal_rod"]["state"] == &"buyable"
			and cards[&"surfboard"]["state"] == &"buyable",
			"T-40 post-upgrade shop unlocks formal_rod & surfboard and marks claimed pistol owned")
	_coast._send_camp_buy(&"formal_rod")
	_coast._send_camp_buy(&"surfboard")
	await _pause(0.08)
	_check(_coast._points == 10
			and _coast.get_player_purchased().has("formal_rod")
			and _coast.get_player_purchased().has("surfboard"),
			"T-40 buying formal_rod (20) + surfboard (30) deducts 50 points accurately")
	# 重复买冲浪板不扣点
	_coast._send_camp_buy(&"surfboard")
	await _pause(0.05)
	_check(_coast._points == 10, "T-40 duplicate surfboard purchase blocked without deducting points")
	_coast._show_camp_panel(CampPanel.TabMode.NONE)


func _move_to_prop(key: StringName) -> void:
	var target: Node3D = _coast._props.targets[key]
	_player.place_on_foot(target.global_position + Vector3(0.45, 0.08, -0.35))
	await _pause(0.12)


func _pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(value: bool, label: String) -> void:
	print("PASS: " if value else "FAIL: ", label)
	if not value:
		_failures += 1
