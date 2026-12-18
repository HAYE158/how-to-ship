extends CanvasLayer

signal host_requested
signal join_requested(address: String)
signal leave_requested
signal close_requested
signal game_id_submitted(game_id: String)

const Cooking := preload("res://scripts/prototype/crab_cooking.gd")
const Hotbar := preload("res://scripts/prototype/shore_hotbar.gd")
const PlayerPanel := preload("res://scripts/prototype/shore_player_panel.gd")
const CampPanel := preload("res://scripts/prototype/shore_camp_panel.gd")
const Items := preload("res://scripts/prototype/shore_items.gd")
const INK := Color("#eef9ed")
const MINT := Color("#9ce8d3")
const GOLD := Color("#ffd58c")


class FirearmCrosshair extends Control:
	var spread_px := 6.0
	var settled := false
	var hit_timer := 0.0
	var hit_headshot := false
	var instant_timer := 0.0
	var tide_charged := false
	var boss_open_ring := false
	var ricochet_timer := 0.0

	func _process(delta: float) -> void:
		var dirty := false
		if hit_timer > 0.0:
			hit_timer = maxf(0.0, hit_timer - delta)
			dirty = true
		if instant_timer > 0.0:
			instant_timer = maxf(0.0, instant_timer - delta)
			dirty = true
		if ricochet_timer > 0.0:
			ricochet_timer = maxf(0.0, ricochet_timer - delta)
			dirty = true
		if dirty:
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var gap := clampf(spread_px, 4.0, 96.0)
		var len_px := 9.0
		var main_col := Color("#74f7ff") if tide_charged else (Color("#9ce8d3") if settled else Color("#eef9ed"))
		var outline := Color(0.06, 0.10, 0.12, 0.85)
		if boss_open_ring:
			draw_arc(c, maxf(gap + len_px + 5.0, 22.0), 0.0, TAU, 48, Color("#9edfc3"), 2.4, true)
		var dirs := [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
		for d: Vector2 in dirs:
			var p0 := c + d * gap
			var p1 := c + d * (gap + len_px)
			draw_line(p0, p1, outline, 4.0, true)
			draw_line(p0, p1, main_col, 2.0, true)
		draw_circle(c, 2.1 if tide_charged else 1.6, main_col)

		if hit_timer > 0.0:
			var alpha := clampf(hit_timer / 0.18, 0.0, 1.0)
			var hcol := Color(1.0, 0.86, 0.35, alpha) if hit_headshot else Color(0.95, 0.98, 0.94, alpha)
			var s := 12.5 if hit_headshot else 7.5
			var inner := 3.5
			var width := 3.0 if hit_headshot else 2.0
			for diag: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var dn := diag.normalized()
				draw_line(c + dn * inner, c + dn * s, hcol, width, true)
			if hit_headshot:
				draw_arc(c, 13.0 + (1.0 - alpha) * 8.0, 0.0, TAU, 28, Color(1.0, 0.86, 0.35, alpha * 0.65), 1.8, true)
		elif ricochet_timer > 0.0:
			var ralpha := clampf(ricochet_timer / 0.16, 0.0, 1.0)
			var rcol := Color(0.70, 0.78, 0.82, ralpha)
			for diag: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var dn := diag.normalized()
				draw_line(c + dn * 5.0, c + dn * 8.5, rcol, 1.8, true)


class SniperScopeOverlay extends Control:
	var zoom_label := "2.5×"

	func _draw() -> void:
		var c := size * 0.5
		var radius := minf(size.x, size.y) * 0.43
		var dark := Color(0.04, 0.07, 0.09, 0.94)
		# 外围暗角（用四块矩形 + 环形圆弧遮蔽）
		draw_rect(Rect2(0, 0, size.x, maxf(0.0, c.y - radius)), dark)
		draw_rect(Rect2(0, c.y + radius, size.x, maxf(0.0, size.y - (c.y + radius))), dark)
		draw_rect(Rect2(0, c.y - radius, maxf(0.0, c.x - radius), radius * 2.0), dark)
		draw_rect(Rect2(c.x + radius, c.y - radius, maxf(0.0, size.x - (c.x + radius)), radius * 2.0), dark)
		draw_arc(c, radius + 90.0, 0.0, TAU, 64, dark, 180.0, true)
		# 黄铜与航海刻度环
		draw_arc(c, radius, 0.0, TAU, 64, Color("#e5bc6c"), 3.0, true)
		draw_line(Vector2(c.x - radius, c.y), Vector2(c.x + radius, c.y), Color(0.10, 0.14, 0.16, 0.85), 1.5, true)
		draw_line(Vector2(c.x, c.y - radius), Vector2(c.x, c.y + radius), Color(0.10, 0.14, 0.16, 0.85), 1.5, true)
		for step in range(-4, 5):
			if step == 0:
				continue
			var off := float(step) * (radius * 0.16)
			var tick := 8.0 if abs(step) % 2 == 0 else 5.0
			draw_line(Vector2(c.x + off, c.y - tick), Vector2(c.x + off, c.y + tick), Color("#ffd58c"), 1.5, true)
			draw_line(Vector2(c.x - tick, c.y + off), Vector2(c.x + tick, c.y + off), Color("#ffd58c"), 1.5, true)
		draw_circle(c, 2.2, Color("#9ce8d3"))


var menu: PanelContainer
var player_panel := PlayerPanel.new()
var camp_panel := CampPanel.new()
var _cutscene_banner: PanelContainer
var _cutscene_title: Label
var _cutscene_hint: Label
var _cutscene_active := false
var _camp_level := 0
var _room: Label
var _room_status: Label
var _camp_badge: Label
var _points: Label
var _objective: Label
var _prompt: Label
var _notice: Label
var _roast_panel: PanelContainer
var _roast_status: Label
var _heat_bar: ProgressBar
var _window_bar: ProgressBar
var _reticle: Label
var _crosshair: FirearmCrosshair
var _scope_overlay: SniperScopeOverlay
var _scope_zoom_label: Label
var _instant_scope_label: Label
var _ammo_panel: PanelContainer
var _ammo_label: Label
var _firearm_active := false
var _rowing_hidden := false
var _hit_flash: Tween
var _address: LineEdit
var _host: Button
var _join: Button
var _leave: Button
var _feedback: PanelContainer
var _hotbar := Hotbar.new()
var _bait_slot := Hotbar.new()
var _gameplay_ui: Control
var _entry_ui: ColorRect
var _game_id_input: LineEdit
var _game_id_error: Label


func _ready() -> void:
	var ui := Control.new()
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gameplay_ui = ui

	var top := _dock(ui, Control.PRESET_TOP_WIDE, Vector4(22, 18, -22, 18))
	var header := HBoxContainer.new()
	top.add_child(header)
	header.add_theme_constant_override("separation", 24)
	_objective = _label("到木杆架钓蟹，或转身沿路牌前往近战练习区", 18)
	_objective.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_objective)
	_camp_badge = _label("0 级篝火营地", 16, MINT)
	header.add_child(_camp_badge)
	_points = _label("营地点数  0", 20, GOLD)
	header.add_child(_points)
	_build_roast_panel(ui)

	_reticle = _label("+", 22)
	ui.add_child(_reticle)
	_reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	_reticle.offset_left = -8
	_reticle.offset_top = -16

	_scope_overlay = SniperScopeOverlay.new()
	_scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_scope_overlay)
	_scope_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scope_overlay.hide()

	_scope_zoom_label = _label("2.5×", 18, GOLD)
	_scope_overlay.add_child(_scope_zoom_label)
	_scope_zoom_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_scope_zoom_label.offset_left = 110
	_scope_zoom_label.offset_top = 86

	_crosshair = FirearmCrosshair.new()
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_crosshair)
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crosshair.hide()

	_instant_scope_label = _label("瞬镜命中!", 18, MINT)
	ui.add_child(_instant_scope_label)
	_instant_scope_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_instant_scope_label.offset_left = -46
	_instant_scope_label.offset_top = 34
	_instant_scope_label.hide()

	var ammo_body := _dock(ui, Control.PRESET_BOTTOM_RIGHT, Vector4(-224, -104, -22, -22))
	_ammo_panel = ammo_body.get_parent() as PanelContainer
	_ammo_label = _label("", 18, GOLD)
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ammo_body.add_child(_ammo_label)
	_ammo_panel.hide()

	var bottom := VBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 7)
	ui.add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_left = -325
	bottom.offset_top = -185
	bottom.offset_right = 325
	bottom.offset_bottom = -18

	_feedback = PanelContainer.new()
	_feedback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback.add_theme_stylebox_override("panel", _panel(Color("#19292fdd"), Color("#4b6468")))
	var feedback_text := VBoxContainer.new()
	feedback_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback.add_child(feedback_text)
	bottom.add_child(_feedback)
	_feedback.hide()

	var guide := _label("WASD 移动 · E 交互 · 1–8 取出/收回 · Q 放下 · 左键使用 · F 放饵 · B 玩家 · V 切视角", 14, MINT)
	guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide.add_theme_color_override("font_outline_color", Color("#15252bed"))
	guide.add_theme_constant_override("outline_size", 5)
	_prompt = _label("", 19)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice = _label("", 15, GOLD)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_text.add_child(_prompt)
	feedback_text.add_child(_notice)
	var slots := HBoxContainer.new()
	slots.alignment = BoxContainer.ALIGNMENT_CENTER
	slots.add_theme_constant_override("separation", 14)
	bottom.add_child(slots)
	slots.add_child(_hotbar)
	_bait_slot.key_badge = "饵"
	slots.add_child(_bait_slot)
	_bait_slot.update_items(PackedInt32Array([Items.Id.EMPTY]), -1)
	bottom.add_child(guide)

	_room = _label("单人  ·  F1 局域网", 15, MINT)
	ui.add_child(_room)
	_room.position = Vector2(24, 74)
	_build_menu(ui)
	ui.add_child(player_panel)
	player_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(camp_panel)
	_build_cutscene_banner(ui)
	_build_game_entry()
	_gameplay_ui.hide()


func show_game_entry(saved_id: String) -> void:
	_entry_ui.show()
	_game_id_input.text = saved_id
	_game_id_input.grab_focus()
	_game_id_input.select_all()


func show_game_id_error(message: String) -> void:
	_game_id_error.text = message
	_game_id_input.grab_focus()


func enter_game() -> void:
	_game_id_input.release_focus()
	_entry_ui.hide()
	_gameplay_ui.show()


func _build_game_entry() -> void:
	_entry_ui = ColorRect.new()
	_entry_ui.color = Color("#0b171bd9")
	add_child(_entry_ui)
	_entry_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body := _dock(_entry_ui, Control.PRESET_CENTER, Vector4(-182, -92, 182, 92))
	body.add_child(_label("游戏 ID", 26))
	body.add_child(_label("联机时，其他玩家会在你头顶看到这个 ID。", 14, MINT))
	_game_id_input = LineEdit.new()
	_game_id_input.placeholder_text = "输入游戏 ID"
	body.add_child(_game_id_input)
	_game_id_error = _label("", 14, GOLD)
	_game_id_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_game_id_error.custom_minimum_size.y = 23
	body.add_child(_game_id_error)
	var start := _button(body, "进入游戏")
	_game_id_input.text_submitted.connect(func(value: String) -> void: game_id_submitted.emit(value))
	start.pressed.connect(func() -> void: game_id_submitted.emit(_game_id_input.text))
	_entry_ui.hide()


func show_inventory(items: PackedInt32Array, active: int, points: int, objective: String,
		bait: PackedInt32Array, counts: PackedInt32Array, active_bait: int, camp_level: int = -1) -> void:
	if camp_level >= 0:
		_camp_level = camp_level
	if _camp_badge != null:
		_camp_badge.text = "1 级钓鱼小屋" if _camp_level >= 1 else "0 级篝火营地"
	_points.text = "营地点数  %d" % points
	_objective.text = objective
	_hotbar.update_items(items, active)
	var has_bait := active_bait >= 0 and active_bait < bait.size()
	var bait_item := bait[active_bait] if has_bait else Items.Id.EMPTY
	var bait_count := counts[active_bait] if has_bait else 0
	_bait_slot.update_items(PackedInt32Array([bait_item]), 0 if has_bait else -1, PackedInt32Array([bait_count]))
	player_panel.update_inventory(items, active, bait, counts, active_bait)


func show_prompt(action: String, notice: String) -> void:
	_prompt.text = action
	_notice.text = notice
	_prompt.visible = not action.is_empty() and not _cutscene_active
	_notice.visible = not notice.is_empty() and not _cutscene_active
	_feedback.visible = _prompt.visible or _notice.visible
	player_panel.show_notice(notice)
	camp_panel.show_notice(notice)


func show_melee_hit() -> void:
	if _hit_flash != null and _hit_flash.is_running():
		_hit_flash.kill()
	_reticle.text = "×"
	_reticle.add_theme_color_override("font_color", GOLD)
	_hit_flash = create_tween()
	_hit_flash.tween_interval(0.21)
	_hit_flash.tween_callback(func() -> void:
		_reticle.text = "+"
		_reticle.add_theme_color_override("font_color", INK))


func show_roast(stage: int, elapsed_ms: int) -> void:
	_roast_panel.visible = stage != Cooking.EMPTY
	if stage == Cooking.EMPTY:
		return
	_heat_bar.value = mini(elapsed_ms, Cooking.READY_MS)
	_window_bar.value = clampi(elapsed_ms - Cooking.READY_MS, 0,
			Cooking.GOOD_UNTIL_MS - Cooking.READY_MS)
	match stage:
		Cooking.HEATING:
			var seconds := ceili(maxi(Cooking.READY_MS - elapsed_ms, 0) / 1000.0)
			_roast_status.text = "预计 30 秒 · 还需 %d 秒" % seconds
			_roast_status.add_theme_color_override("font_color", GOLD)
		Cooking.GOOD:
			var seconds := ceili(maxi(Cooking.GOOD_UNTIL_MS - elapsed_ms, 0) / 1000.0)
			_roast_status.text = "良好品质 · 剩余 %d 秒" % seconds if seconds > 0 else "良好品质 · 现在取下"
			_roast_status.add_theme_color_override("font_color", MINT)
		Cooking.ORDINARY:
			_roast_status.text = "已超过 50 秒 · 普通品质"
			_roast_status.add_theme_color_override("font_color", GOLD)


func _build_roast_panel(ui: Control) -> void:
	var body := _dock(ui, Control.PRESET_TOP_RIGHT, Vector4(-298, 74, -22, 74))
	_roast_panel = body.get_parent() as PanelContainer
	body.add_child(_label("烤蟹", 16))
	_roast_status = _label("", 17, GOLD)
	body.add_child(_roast_status)
	var timeline := HBoxContainer.new()
	timeline.add_theme_constant_override("separation", 4)
	body.add_child(timeline)
	_heat_bar = _roast_bar(timeline, Cooking.READY_MS, GOLD)
	_window_bar = _roast_bar(timeline, Cooking.GOOD_UNTIL_MS - Cooking.READY_MS, MINT)
	body.add_child(_label("0–30 秒烤制   ·   30–50 秒良好", 13, MINT))
	_roast_panel.hide()


func _roast_bar(parent: Container, range_ms: int, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = range_ms
	bar.step = 0.0
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_stretch_ratio = float(range_ms) / Cooking.READY_MS
	bar.custom_minimum_size.y = 5.0
	var background := StyleBoxFlat.new()
	background.bg_color = Color("#2c3d40")
	background.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", background)
	var fill := background.duplicate() as StyleBoxFlat
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(bar)
	return bar


func update_firearm_hud(
	active: bool,
	weapon_label: String,
	mag: int,
	mag_size: int,
	reloading: bool,
	reload_remaining_sec: float,
	spread_deg: float,
	fov_deg: float,
	settled: bool,
	scope_active: bool,
	zoom_level: float,
	rowing: bool
) -> void:
	_firearm_active = active
	_rowing_hidden = rowing
	var ui_blocked := menu.visible or player_panel.visible or camp_panel.visible or _cutscene_active or rowing
	var show_gun := active and not ui_blocked
	_scope_overlay.visible = show_gun and scope_active
	if _scope_overlay.visible:
		_scope_zoom_label.text = "%.1f×  [Shift / 滚轮切换]" % zoom_level
	_crosshair.visible = show_gun and not scope_active
	_reticle.visible = not show_gun and not ui_blocked
	_ammo_panel.visible = show_gun
	if show_gun:
		var vh := float(get_viewport().get_visible_rect().size.y)
		if vh <= 0.0:
			vh = 720.0
		var half_fov := deg_to_rad(maxf(fov_deg, 10.0) * 0.5)
		_crosshair.spread_px = (tan(deg_to_rad(spread_deg)) / tan(half_fov)) * (vh * 0.5)
		_crosshair.settled = settled
		_crosshair.queue_redraw()
		if reloading:
			_ammo_label.text = "%s  换弹 %.1fs" % [weapon_label, maxf(reload_remaining_sec, 0.0)]
			_ammo_label.add_theme_color_override("font_color", MINT)
		else:
			_ammo_label.text = "%s  %d / ∞" % [weapon_label, mag]
			_ammo_label.add_theme_color_override("font_color", Color("#ff8a7a") if mag == 0 else (GOLD if mag <= maxi(1, mag_size / 4) else INK))
	_instant_scope_label.visible = show_gun and _crosshair.instant_timer > 0.0


func show_firearm_hit(is_headshot: bool, is_instant_scope := false) -> void:
	_crosshair.hit_timer = 0.22 if is_headshot else 0.15
	_crosshair.hit_headshot = is_headshot
	if is_instant_scope:
		_crosshair.instant_timer = 0.65
		_instant_scope_label.show()
	_crosshair.queue_redraw()


func set_menu_open(open: bool) -> void:
	menu.visible = open
	var ui_blocked := open or player_panel.visible or camp_panel.visible or _cutscene_active or _rowing_hidden
	_reticle.visible = not ui_blocked and not _firearm_active
	_crosshair.visible = not ui_blocked and _firearm_active and not _scope_overlay.visible
	if open:
		_scope_overlay.hide()
		_ammo_panel.hide()
	if not open:
		_address.release_focus()


func set_player_panel_open(open: bool, avatar: DockhandAvatar, game_id: String) -> void:
	player_panel.set_open(open, avatar, game_id)
	var ui_blocked := open or menu.visible or camp_panel.visible or _cutscene_active or _rowing_hidden
	_reticle.visible = not ui_blocked and not _firearm_active
	_crosshair.visible = not ui_blocked and _firearm_active and not _scope_overlay.visible
	if open:
		_scope_overlay.hide()
		_ammo_panel.hide()


func set_camp_panel_open(tab_mode: int) -> void:
	if tab_mode == CampPanel.TabMode.SHOP:
		camp_panel.open_shop()
	elif tab_mode == CampPanel.TabMode.GUIDE:
		camp_panel.open_guide()
	else:
		camp_panel.close_panel()
	var open := camp_panel.visible
	var ui_blocked := open or menu.visible or player_panel.visible or _cutscene_active or _rowing_hidden
	_reticle.visible = not ui_blocked and not _firearm_active
	_crosshair.visible = not ui_blocked and _firearm_active and not _scope_overlay.visible
	if open:
		_scope_overlay.hide()
		_ammo_panel.hide()


func show_camp_cutscene(active: bool, title: String = "", hint: String = "") -> void:
	_cutscene_active = active
	if _cutscene_banner != null:
		_cutscene_banner.visible = active
		if active:
			_cutscene_title.text = title
			_cutscene_hint.text = hint
	var ui_blocked := active or menu.visible or player_panel.visible or camp_panel.visible or _rowing_hidden
	_reticle.visible = not ui_blocked and not _firearm_active
	_crosshair.visible = not ui_blocked and _firearm_active and not _scope_overlay.visible
	if active:
		_scope_overlay.hide()
		_ammo_panel.hide()
		_feedback.hide()


func _build_cutscene_banner(ui: Control) -> void:
	var body := _dock(ui, Control.PRESET_CENTER_BOTTOM, Vector4(-260, -138, 260, -48))
	_cutscene_banner = body.get_parent() as PanelContainer
	_cutscene_title = _label("", 22, GOLD)
	_cutscene_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cutscene_hint = _label("", 14, MINT)
	_cutscene_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_cutscene_title)
	body.add_child(_cutscene_hint)
	_cutscene_banner.hide()


func update_room(title: String, detail: String, offline: bool) -> void:
	_room.text = title + "  ·  F1 局域网"
	_room_status.text = detail
	_host.disabled = not offline
	_join.disabled = not offline
	_address.editable = offline
	_leave.disabled = offline


func _build_menu(ui: Control) -> void:
	var body := _dock(ui, Control.PRESET_CENTER, Vector4(-210, -137, 210, 137))
	menu = body.get_parent() as PanelContainer
	var title := _label("局域网测试", 26)
	body.add_child(title)
	_room_status = _label("", 14, MINT)
	_room_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_room_status.custom_minimum_size.y = 44
	body.add_child(_room_status)
	_address = LineEdit.new()
	_address.placeholder_text = "房主局域网 IP，例如 192.168.1.20"
	_address.max_length = 64
	body.add_child(_address)
	_address.text_submitted.connect(func(address: String) -> void:
		if not _join.disabled:
			join_requested.emit(address)
	)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	body.add_child(actions)
	_host = _button(actions, "创建房间")
	_join = _button(actions, "加入房间")
	_leave = _button(actions, "离开房间")
	_host.pressed.connect(func() -> void: host_requested.emit())
	_join.pressed.connect(func() -> void: join_requested.emit(_address.text))
	_leave.pressed.connect(func() -> void: leave_requested.emit())
	var close := _button(body, "返回游戏")
	close.pressed.connect(func() -> void: close_requested.emit())
	set_menu_open(false)


func _dock(ui: Control, preset: int, offsets: Vector4) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel(Color("#19292fee"), Color("#4b6468")))
	ui.add_child(panel)
	panel.set_anchors_and_offsets_preset(preset)
	panel.offset_left = offsets.x
	panel.offset_top = offsets.y
	panel.offset_right = offsets.z
	panel.offset_bottom = offsets.w
	var body := VBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 6)
	panel.add_child(body)
	return body


func _label(value: String, size: int, color := INK) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", color)
	return item


func _button(container: Container, caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.add_child(button)
	return button


func _panel(bg: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style
