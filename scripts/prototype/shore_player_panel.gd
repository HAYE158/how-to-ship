extends ColorRect

signal closed
signal bait_chosen(index: int)
signal bait_moved(from_slot: Vector2i, to_slot: Vector2i, expected: Vector2i)
signal bait_purchased(item: int)

const Hotbar := preload("res://scripts/prototype/shore_hotbar.gd")
const Bait := preload("res://scripts/prototype/shore_bait.gd")
const Items := preload("res://scripts/prototype/shore_items.gd")
const FishingRules := preload("res://scripts/prototype/shore_fishing_rules.gd")
const AVATAR := preload("res://assets/角色/dockhand.tscn")
const PREVIEW_TARGET := Vector3(0.0, 0.94, 0.0)
const SLOT_SIZE := Vector2(76, 87)
const INK := Color("#e9f9f8")
const MINT := Color("#a7e4d9")

var _quickbar := Hotbar.new()
var _bait_bar := Hotbar.new()
var _preview: SubViewport
var _avatar: DockhandAvatar
var _camera: Camera3D
var _player_id: Label
var _status: Label
var _rows: ScrollContainer
var _shop: VBoxContainer
var _shop_buttons: Dictionary[int, Button] = {}
var _yaw := -0.32
var _pitch := 0.12


func _ready() -> void:
	color = Color("#0b161f55")
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _glass_frame(Color("#162930ed"), 18, 18))
	center.add_child(panel)
	var backdrop := BackBufferCopy.new()
	backdrop.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	panel.add_child(backdrop)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)
	var header := HBoxContainer.new()
	content.add_child(header)
	var title := _label("玩家", 22)
	header.add_child(title)
	_player_id = _label("", 14, MINT)
	_player_id.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_player_id)
	var close := Button.new()
	close.text = "关闭  B"
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_color_override("font_color", INK)
	close.add_theme_stylebox_override("normal", _glass_frame(Color("#27414a"), 8, 8))
	close.add_theme_stylebox_override("hover", _glass_frame(Color("#345760"), 8, 8))
	close.add_theme_stylebox_override("pressed", _glass_frame(Color("#3c656b"), 8, 8))
	close.pressed.connect(func() -> void: closed.emit())
	header.add_child(close)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	content.add_child(columns)
	_build_preview(columns)
	_rows = ScrollContainer.new()
	_rows.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(_rows)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	_rows.add_child(right)
	right.add_child(_label("快捷栏", 16))
	_setup_row(right, _quickbar, Bait.Row.QUICKBAR)
	right.add_child(_label("鱼饵栏", 16))
	_setup_row(right, _bait_bar, Bait.Row.BAIT)
	_bait_bar.slot_chosen.connect(func(index: int) -> void: bait_chosen.emit(index))
	right.add_child(_label("点击选用鱼饵 · 拖动换位或放回快捷栏", 13, MINT))
	_build_bait_shop(right)
	_status = _label("", 13, Color("#ffd58c"))
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status.custom_minimum_size.y = 18
	content.add_child(_status)
	resized.connect(_fit_inventory)
	_fit_inventory()
	hide()


func set_open(open: bool, avatar: DockhandAvatar = null, game_id := "") -> void:
	if open:
		_avatar.skin_color = avatar.skin_color
		_avatar.outfit_color = avatar.outfit_color
		_avatar.head_shape = avatar.head_shape
		_avatar.head_scale = avatar.head_scale
		_player_id.text = "  " + game_id
	visible = open
	_preview.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if open else SubViewport.UPDATE_DISABLED


func update_inventory(items: PackedInt32Array, active: int, bait: PackedInt32Array,
		counts: PackedInt32Array, active_bait: int) -> void:
	_quickbar.update_items(items, active)
	_bait_bar.update_items(bait, active_bait, counts)
	_fit_inventory()


func show_notice(notice: String) -> void:
	_status.text = notice


func show_bait_shop(highest_island: int, points: int) -> void:
	_shop.visible = highest_island >= 2
	for item in _shop_buttons:
		var button := _shop_buttons[item]
		button.visible = highest_island >= FishingRules.shop_unlock_island(item)
		button.disabled = points < FishingRules.SHOP_PRICES[item]


func _build_bait_shop(parent: Container) -> void:
	_shop = VBoxContainer.new()
	parent.add_child(_shop)
	_shop.add_child(_label("鱼饵商店", 16))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_shop.add_child(row)
	for item: int in FishingRules.SHOP_PRICES:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.text = "%s · %d 点" % [Items.LABELS[item], FishingRules.SHOP_PRICES[item]]
		button.add_theme_font_size_override("font_size", 12)
		button.add_theme_stylebox_override("normal", _glass_frame(Color("#27414a"), 8, 6))
		button.add_theme_stylebox_override("hover", _glass_frame(Color("#345760"), 8, 6))
		button.add_theme_stylebox_override("pressed", _glass_frame(Color("#3c656b"), 8, 6))
		button.add_theme_stylebox_override("disabled", _glass_frame(Color("#27333c"), 8, 6))
		button.pressed.connect(func() -> void: bait_purchased.emit(item))
		row.add_child(button)
		_shop_buttons[item] = button
	_shop.hide()


func _fit_inventory() -> void:
	var slots_width := maxf(486.0, maxf(_bait_bar.get_combined_minimum_size().x,_quickbar.get_combined_minimum_size().x)+18.)
	_rows.custom_minimum_size.x = clampf(size.x - 264.0, 334.0, slots_width)


func _setup_row(parent: Container, row: Hotbar, inventory_row: int) -> void:
	row.slot_size = SLOT_SIZE
	row.interaction_row = inventory_row
	row.slot_moved.connect(func(from_slot: Vector2i, to_slot: Vector2i, expected: Vector2i) -> void:
		bait_moved.emit(from_slot, to_slot, expected))
	parent.add_child(row)
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _build_preview(parent: Container) -> void:
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 245
	card.add_theme_stylebox_override("panel", _glass_frame(Color("#29454b"), 12, 4))
	parent.add_child(card)
	var layout := VBoxContainer.new()
	card.add_child(layout)
	var view := SubViewportContainer.new()
	view.custom_minimum_size.y = 289
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.stretch = true
	view.gui_input.connect(_preview_input)
	layout.add_child(view)
	var guide := _label("拖动旋转", 13, MINT)
	guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(guide)

	_preview = SubViewport.new()
	_preview.own_world_3d = true
	_preview.transparent_bg = true
	_preview.gui_disable_input = true
	_preview.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.add_child(_preview)
	_avatar = AVATAR.instantiate() as DockhandAvatar
	_preview.add_child(_avatar)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#b5d6e2")
	environment.environment.ambient_light_energy = 0.65
	_preview.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-27, 132, 0)
	light.light_color = Color("#fff0d7")
	light.light_energy = 1.6
	_preview.add_child(light)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 2.14
	_camera.current = true
	_preview.add_child(_camera)
	_update_preview_camera()


func _preview_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw -= event.relative.x * 0.013
		_pitch = clampf(_pitch + event.relative.y * 0.009, -0.35, 0.55)
		_update_preview_camera()


func _update_preview_camera() -> void:
	var heading := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), -cos(_yaw) * cos(_pitch))
	_camera.position = PREVIEW_TARGET + heading * 4.0
	_camera.look_at(PREVIEW_TARGET)


func _label(text: String, font_size: int, tint := INK) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", tint)
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _glass_frame(tint: Color, radius: int, pad: float) -> StyleBoxFlat:
	var frame := StyleBoxFlat.new()
	frame.bg_color = tint
	frame.border_color = Color("#9dc8c48c")
	frame.set_corner_radius_all(radius)
	frame.set_border_width_all(1)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		frame.set_content_margin(side, pad)
	return frame
