extends ColorRect

## T-40 营地商店与兔子向导轻量交互面板（与 shore_hud.gd / shore_player_panel.gd 视觉风格一致）。

signal closed
signal buy_requested(product_id: StringName)
signal claim_pistol_requested
signal exchange_lure_requested

const CampDefs := preload("res://scripts/prototype/camp_defs.gd")
const Hotbar := preload("res://scripts/prototype/shore_hotbar.gd")

const INK := Color("#eef9ed")
const MINT := Color("#9ce8d3")
const GOLD := Color("#ffd58c")
const MUTED := Color("#8aa2a6")
const WARN := Color("#ffb088")

enum TabMode { NONE, SHOP, GUIDE }

var mode: int = TabMode.NONE
var _title: Label
var _subtitle: Label
var _points_label: Label
var _shop_box: VBoxContainer
var _guide_box: VBoxContainer
var _status_label: Label
var _card_widgets: Dictionary[StringName, Dictionary] = {}
var _card_states: Dictionary[StringName, Dictionary] = {}
var _guide_dialogue: Label
var _guide_boss_badge: Label
var _guide_lure_label: Label
var _guide_exchange_btn: Button
var _guide_quest_label: Label


func _ready() -> void:
	color = Color("#0b161f66")
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", _frame(Color("#162930f2"), Color("#4b6468"), 16, 18))
	center.add_child(panel)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 12)
	panel.add_child(root_box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root_box.add_child(header)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	header.add_child(title_col)
	_title = _label("营地商店", 23, INK)
	_subtitle = _label("", 13, MINT)
	title_col.add_child(_title)
	title_col.add_child(_subtitle)

	_points_label = _label("点数  0", 18, GOLD)
	header.add_child(_points_label)

	var close_btn := _styled_button("关闭  Esc", Color("#27414a"))
	close_btn.pressed.connect(func() -> void: closed.emit())
	header.add_child(close_btn)

	_shop_box = VBoxContainer.new()
	_shop_box.add_theme_constant_override("separation", 8)
	root_box.add_child(_shop_box)
	_build_shop_cards()

	_guide_box = VBoxContainer.new()
	_guide_box.add_theme_constant_override("separation", 12)
	root_box.add_child(_guide_box)
	_build_guide_view()

	_status_label = _label("", 14, GOLD)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.custom_minimum_size.y = 20
	root_box.add_child(_status_label)
	hide()


func open_shop() -> void:
	mode = TabMode.SHOP
	_title.text = "营地商店"
	_shop_box.show()
	_guide_box.hide()
	show()


func open_guide() -> void:
	mode = TabMode.GUIDE
	_title.text = "兔子向导"
	_shop_box.hide()
	_guide_box.show()
	show()


func close_panel() -> void:
	mode = TabMode.NONE
	hide()


func show_notice(message: String) -> void:
	if _status_label != null:
		_status_label.text = message


func refresh(camp_level: int, points: int, owned_ids: Array, pistol_claimed: bool,
		lure_count: int, boss_state: int, has_key: bool, rabbit_quest: Dictionary) -> void:
	if _points_label == null:
		return
	_points_label.text = "营地点数  %d" % points
	if mode == TabMode.SHOP:
		_subtitle.text = "当前 %d 级营地 · 手枪 1 级免费领取 · 禁止越代购买" % camp_level
	elif mode == TabMode.GUIDE:
		_subtitle.text = "首岛安全区向导（免伤） · 当前 %d 级营地" % camp_level

	for entry: Dictionary in CampDefs.SHOP_CATALOG:
		var pid: StringName = entry["id"]
		var is_owned := owned_ids.has(String(pid))
		var st := CampDefs.card_state(entry, camp_level, points, is_owned, pistol_claimed)
		_card_states[pid] = st
		var widgets: Dictionary = _card_widgets.get(pid, {})
		if widgets.is_empty():
			continue
		var card: PanelContainer = widgets["card"]
		var badge: Label = widgets["badge"]
		var detail: Label = widgets["detail"]
		var btn: Button = widgets["button"]
		var state_key: StringName = st["state"]
		badge.text = str(st["badge"])
		detail.text = str(entry["desc"]) + "  " + str(st["detail"])
		btn.text = str(st["button_text"])
		btn.disabled = bool(st["disabled"])
		match state_key:
			&"owned":
				badge.add_theme_color_override("font_color", MUTED)
				card.modulate = Color(0.74, 0.78, 0.80, 0.90)
			&"locked":
				badge.add_theme_color_override("font_color", WARN)
				card.modulate = Color(0.82, 0.82, 0.84, 0.94)
			&"free_claim":
				badge.add_theme_color_override("font_color", MINT)
				card.modulate = Color.WHITE
			&"insufficient":
				badge.add_theme_color_override("font_color", WARN)
				card.modulate = Color.WHITE
			_:
				badge.add_theme_color_override("font_color", GOLD)
				card.modulate = Color.WHITE

	_guide_dialogue.text = CampDefs.guide_dialogue(camp_level, points, lure_count, boss_state, has_key, pistol_claimed)
	_guide_boss_badge.text = "Boss 蜜獾状态：%s" % CampDefs.boss_state_label(boss_state)
	_guide_lure_label.text = "当前队伍持有「蜜獾召唤物」：×%d（单价 %d 点）" % [lure_count, CampDefs.LURE_PRICE]
	var lure_deficit := maxi(0, CampDefs.LURE_PRICE - points)
	if boss_state == CampDefs.BossState.FREE_RETRY:
		_guide_exchange_btn.text = "已有免费重试资格（无需兑换）"
		_guide_exchange_btn.disabled = true
	elif lure_deficit > 0:
		_guide_exchange_btn.text = "兑换召唤物（还差 %d 点）" % lure_deficit
		_guide_exchange_btn.disabled = true
	else:
		_guide_exchange_btn.text = "兑换蜜獾召唤物  -%d 点" % CampDefs.LURE_PRICE
		_guide_exchange_btn.disabled = false
	var q_count := int(rabbit_quest.get("count", 0))
	var q_target := int(rabbit_quest.get("target", CampDefs.RABBIT_QUEST_TARGET))
	_guide_quest_label.text = "隐藏任务记录（接口预留）：直接击杀并拾取普通野兔  %d / %d" % [q_count, q_target]


func get_card_states() -> Dictionary:
	return _card_states.duplicate(true)


func _build_shop_cards() -> void:
	for entry: Dictionary in CampDefs.SHOP_CATALOG:
		var pid: StringName = entry["id"]
		var item_id: int = int(entry["item_id"])
		var is_free: bool = bool(entry["free_claim"])
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _frame(Color("#1d353e"), Color("#3e5c62"), 10, 10))
		_shop_box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(46, 46)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if item_id >= 0 and Hotbar.ICONS.has(item_id):
			icon_rect.texture = Hotbar.ICONS[item_id]
		elif pid == &"formal_rod":
			icon_rect.texture = Hotbar.ICONS.get(CampDefs.Item.ROD)
			icon_rect.modulate = GOLD
		row.add_child(icon_rect)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		row.add_child(info)

		var top_line := HBoxContainer.new()
		top_line.add_theme_constant_override("separation", 8)
		info.add_child(top_line)
		var name_lbl := _label(str(entry["label"]), 16, INK)
		var lv_tag := _label("Lv.%d" % int(entry["min_camp_level"]), 12, MINT)
		var badge := _label("可购买", 12, GOLD)
		top_line.add_child(name_lbl)
		top_line.add_child(lv_tag)
		top_line.add_child(badge)

		var detail := _label(str(entry["desc"]), 12, Color("#cfe5e3"))
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(detail)

		var btn := _styled_button("购买", Color("#2a5458") if not is_free else Color("#245e53"))
		btn.custom_minimum_size = Vector2(158, 38)
		if is_free:
			btn.pressed.connect(func() -> void: claim_pistol_requested.emit())
		else:
			btn.pressed.connect(func() -> void: buy_requested.emit(pid))
		row.add_child(btn)

		_card_widgets[pid] = {
			"card": card,
			"badge": badge,
			"detail": detail,
			"button": btn,
		}


func _build_guide_view() -> void:
	var quote_box := PanelContainer.new()
	quote_box.add_theme_stylebox_override("panel", _frame(Color("#1d353e"), Color("#5d847d"), 12, 14))
	_guide_box.add_child(quote_box)
	_guide_dialogue = _label("", 15, INK)
	_guide_dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide_dialogue.custom_minimum_size = Vector2(560, 74)
	quote_box.add_child(_guide_dialogue)

	var lure_box := PanelContainer.new()
	lure_box.add_theme_stylebox_override("panel", _frame(Color("#1b313a"), Color("#4b6468"), 10, 12))
	_guide_box.add_child(lure_box)
	var lure_col := VBoxContainer.new()
	lure_col.add_theme_constant_override("separation", 8)
	lure_box.add_child(lure_col)
	_guide_boss_badge = _label("Boss 蜜獾状态：待召唤", 14, MINT)
	lure_col.add_child(_guide_boss_badge)
	var lure_row := HBoxContainer.new()
	lure_row.add_theme_constant_override("separation", 12)
	lure_col.add_child(lure_row)
	_guide_lure_label = _label("", 14, GOLD)
	_guide_lure_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lure_row.add_child(_guide_lure_label)
	_guide_exchange_btn = _styled_button("兑换蜜獾召唤物", Color("#355c4d"))
	_guide_exchange_btn.custom_minimum_size = Vector2(215, 38)
	_guide_exchange_btn.pressed.connect(func() -> void: exchange_lure_requested.emit())
	lure_row.add_child(_guide_exchange_btn)

	_guide_quest_label = _label("", 12, MUTED)
	_guide_box.add_child(_guide_quest_label)


func _label(text: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _styled_button(caption: String, base: Color) -> Button:
	var btn := Button.new()
	btn.text = caption
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_color_override("font_color", INK)
	btn.add_theme_color_override("font_disabled_color", MUTED)
	btn.add_theme_stylebox_override("normal", _frame(base, Color("#567c80"), 8, 8))
	btn.add_theme_stylebox_override("hover", _frame(base.lightened(0.14), MINT, 8, 8))
	btn.add_theme_stylebox_override("pressed", _frame(base.darkened(0.10), GOLD, 8, 8))
	btn.add_theme_stylebox_override("disabled", _frame(Color("#203036"), Color("#374b50"), 8, 8))
	return btn


func _frame(bg: Color, border: Color, radius: int, pad: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad
	style.content_margin_right = pad
	style.content_margin_top = pad * 0.72
	style.content_margin_bottom = pad * 0.72
	return style
