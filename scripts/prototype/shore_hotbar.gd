extends HBoxContainer

const GLASS := preload("res://assets/UI/hotbar_glass.gdshader")
const Items := preload("res://scripts/prototype/shore_items.gd")
const Bait := preload("res://scripts/prototype/shore_bait.gd")
const FISH_ICON := preload("res://assets/UI/item_icons/flying_fish.png")
const BAIT_ICON := preload("res://assets/UI/item_icons/bait_packet.png")
## 用现有物品模型和烤制材质，通过正交摄像机渲染的透明投影。
const ICONS := {
	Items.Id.MEAL_SEA_FEAST: preload("res://assets/UI/item_icons/meal_sea_feast.res"),
	Items.Id.MEAL_SURF_TURF: preload("res://assets/UI/item_icons/meal_surf_turf.res"),
	Items.Id.MEAL_ISLAND: preload("res://assets/UI/item_icons/meal_island.res"),
	Items.Id.MEAL_ODD: preload("res://assets/UI/item_icons/meal_odd.res"),
	Items.Id.TIDE_CLAW: preload("res://assets/UI/item_icons/tide_claw.res"),
	Items.Id.SEA_BOX: preload("res://assets/UI/item_icons/bento_0.png"),
	Items.Id.LAND_BOX: preload("res://assets/UI/item_icons/bento_1.png"),
	Items.Id.MIX_BOX: preload("res://assets/UI/item_icons/bento_2.png"),
	Items.Id.ROD: preload("res://assets/UI/item_icons/wood_rod.png"),
	Items.Id.CRAB: preload("res://assets/UI/item_icons/raw_crab.png"),
	Items.Id.GOOD_CRAB: preload("res://assets/UI/item_icons/good_roast_crab.png"),
	Items.Id.ORDINARY_CRAB: preload("res://assets/UI/item_icons/ordinary_roast_crab.png"),
	Items.Id.BUTTERFLY_KNIFE: preload("res://assets/UI/item_icons/butterfly_knife.png"),
	Items.Id.FIELD_KNIFE: preload("res://assets/UI/item_icons/field_knife.png"),
	Items.Id.FOLDING_KNIFE: preload("res://assets/UI/item_icons/folding_knife.png"),
	Items.Id.WOODEN_STICK: preload("res://assets/UI/item_icons/wooden_stick.png"),
	Items.Id.BASEBALL_BAT: preload("res://assets/UI/item_icons/baseball_bat.png"),
	Items.Id.RABBIT: preload("res://assets/UI/item_icons/rabbit.png"),
	Items.Id.SQUIRREL: preload("res://assets/UI/item_icons/squirrel.png"),
	Items.Id.LOBSTER: preload("res://assets/UI/item_icons/lobster.png"),
	Items.Id.SEA_URCHIN: preload("res://assets/UI/item_icons/sea_urchin.png"),
	Items.Id.JELLYFISH: preload("res://assets/UI/item_icons/jellyfish.png"),
	Items.Id.FOX_MEAT: preload("res://assets/UI/item_icons/fox_meat.png"),
	Items.Id.RACCOON_MEAT: preload("res://assets/UI/item_icons/raccoon_meat.png"),
	Items.Id.BADGER_MEAT: preload("res://assets/UI/item_icons/badger_meat.png"),
	Items.Id.CAMP_KEY: preload("res://assets/UI/item_icons/camp_key.png"),
	Items.Id.SCALLOP_SHELL: preload("res://assets/UI/item_icons/scallop_shell.png"),
	Items.Id.CONCH: preload("res://assets/UI/item_icons/conch.png"),
	Items.Id.BERRY: preload("res://assets/UI/item_icons/berry.png"),
	Items.Id.ROAST_BERRY: preload("res://assets/UI/item_icons/roast_berry.png"),
	Items.Id.ROAST_COCONUT: preload("res://assets/UI/item_icons/roast_coconut.png"),
	Items.Id.ROAST_TREE_FRUIT: preload("res://assets/UI/item_icons/roast_tree_fruit.png"),
	Items.Id.ROAST_RABBIT: preload("res://assets/UI/item_icons/roast_rabbit.png"),
	Items.Id.ROAST_SQUIRREL: preload("res://assets/UI/item_icons/roast_squirrel.png"),
	Items.Id.ROAST_FOX_MEAT: preload("res://assets/UI/item_icons/roast_fox_meat.png"),
	Items.Id.ROAST_BADGER_MEAT: preload("res://assets/UI/item_icons/roast_badger_meat.png"),
	Items.Id.ROAST_LOBSTER: preload("res://assets/UI/item_icons/roast_lobster.png"),
	Items.Id.ROAST_SILVER: preload("res://assets/UI/item_icons/roast_fish.png"),
	Items.Id.ROAST_BLUE: preload("res://assets/UI/item_icons/roast_fish.png"),
	Items.Id.ROAST_RED: preload("res://assets/UI/item_icons/roast_fish.png"),
	Items.Id.ROAST_GOLD: preload("res://assets/UI/item_icons/roast_fish.png"),
	Items.Id.ROAST_DEEP_GRAY: preload("res://assets/UI/item_icons/roast_fish.png"),
	Items.Id.ROAST_DEEP_CYAN: preload("res://assets/UI/item_icons/roast_fish.png"),
	Items.Id.ROAST_DEEP_VIOLET: preload("res://assets/UI/item_icons/roast_fish.png"),
	Items.Id.ROAST_DEEP_GOLD: preload("res://assets/UI/item_icons/roast_fish.png"),
	Items.Id.ROAST_FISH: preload("res://assets/UI/item_icons/roast_fish.png"),
	Items.Id.MEAL_FRUIT_BBQ: preload("res://assets/UI/item_icons/meal_fruit_bbq.png"),
	Items.Id.MEAL_FRUIT_SEAFOOD: preload("res://assets/UI/item_icons/meal_fruit_seafood.png"),
	Items.Id.MEAL_FRUIT_FEAST: preload("res://assets/UI/item_icons/meal_fruit_feast.png"),
	Items.Id.MEAL_MEAT_BBQ: preload("res://assets/UI/item_icons/meal_meat_bbq.png"),
	Items.Id.COCONUT: preload("res://assets/UI/item_icons/coconut.png"),
	Items.Id.TREE_FRUIT: preload("res://assets/UI/item_icons/tree_fruit.png"),
	Items.Id.TIDE_SEAL: preload("res://assets/UI/item_icons/tide_seal.png"),
	Items.Id.TIDE_OPAL: preload("res://assets/UI/item_icons/tide_opal.png"),
	Items.Id.MOONFIN: preload("res://assets/UI/item_icons/moonfin.png"),
	Items.Id.ROAST_MOONFIN: preload("res://assets/UI/item_icons/moonfin.png"),
	Items.Id.PISTOL: preload("res://assets/UI/item_icons/pistol.png"),
	Items.Id.RIFLE: preload("res://assets/UI/item_icons/rifle.png"),
	Items.Id.SNIPER: preload("res://assets/UI/item_icons/sniper.png"),
}
const SLOT_SIZE := Vector2(76, 82)
const LABEL_COLOR := Color("#e9f9f8")
const SELECTED_COLOR := Color("#b4ffdd")

class Slot extends Control:
	signal chosen(index: int)
	signal moved(from_slot: Vector2i, to_slot: Vector2i, expected: Vector2i)

	var allow_food := false
	var item := -1
	var selected := false
	var location := Vector2i(-1, -1)
	var glass: ShaderMaterial
	var key: Label
	var icon: TextureRect
	var caption: Label
	var quantity: Label
	var empty_mark: ColorRect

	func _bait(id: int) -> bool:
		return Items.is_bait(id) or (allow_food and Items.is_edible(id))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			chosen.emit(location.y)
			accept_event()

	func _get_drag_data(_at_position: Vector2) -> Variant:
		if not _bait(item):
			return null
		var preview := Label.new()
		preview.text = caption.text
		preview.add_theme_color_override("font_color", SELECTED_COLOR)
		preview.add_theme_color_override("font_outline_color", Color("#0c1823"))
		preview.add_theme_constant_override("outline_size", 6)
		set_drag_preview(preview)
		return {"shore_slot": location, "item": item}

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if not data is Dictionary or not data.has("shore_slot") or data.shore_slot == location:
			return false
		if data.shore_slot.x == Bait.Row.BAIT and location.x == Bait.Row.BAIT:
			return true
		return data.shore_slot.x != location.x and _bait(data.item) \
				and (item == Items.Id.EMPTY or _bait(item))

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		moved.emit(data.shore_slot, location, Vector2i(data.item, item))


signal slot_chosen(index: int)
signal slot_moved(from_slot: Vector2i, to_slot: Vector2i, expected: Vector2i)

var allow_food := false
var interaction_row := -1
var slot_size := SLOT_SIZE
var key_badge := ""
var _slots: Array[Slot] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_theme_constant_override("separation", 6)


func update_items(items: PackedInt32Array, active: int, counts := PackedInt32Array()) -> void:
	while _slots.size() < items.size():
		_slots.append(_build_slot(_slots.size()))
	while _slots.size() > items.size():
		var removed: Slot = _slots.pop_back()
		remove_child(removed)
		removed.queue_free()
	for index in range(_slots.size()):
		var slot := _slots[index]
		var item := items[index]
		if slot.item != item:
			slot.item = item
			if Items.fish_tier(item) > 0:
				slot.icon.texture = FISH_ICON
			elif Items.is_shop_bait(item):
				slot.icon.texture = BAIT_ICON
			else:
				slot.icon.texture = ICONS.get(item)
			slot.icon.modulate = Items.fish_tint(item)
			slot.icon.visible = slot.icon.texture != null
			slot.caption.text = Items.LABELS[item] if item >= 0 and item < Items.LABELS.size() else ""
			slot.empty_mark.visible = item == Items.Id.EMPTY
			slot.tooltip_text = slot.caption.text
		slot.quantity.text = "×%d" % counts[index] if index < counts.size() and counts[index] > 0 else ""

		var selected := index == active
		if slot.selected != selected:
			slot.selected = selected
			slot.glass.set_shader_parameter("selected", 1.0 if selected else 0.0)
			var color := SELECTED_COLOR if selected else LABEL_COLOR
			slot.key.add_theme_color_override("font_color", color)
			slot.caption.add_theme_color_override("font_color", color)


func _build_slot(index: int) -> Slot:
	var slot := Slot.new()
	slot.allow_food = allow_food
	slot.custom_minimum_size = slot_size
	slot.location = Vector2i(interaction_row, index)
	slot.mouse_filter = Control.MOUSE_FILTER_STOP if interaction_row >= 0 else Control.MOUSE_FILTER_IGNORE
	slot.chosen.connect(func(chosen: int) -> void: slot_chosen.emit(chosen))
	slot.moved.connect(func(from_slot: Vector2i, to_slot: Vector2i, expected: Vector2i) -> void:
		slot_moved.emit(from_slot, to_slot, expected))
	add_child(slot)

	var surface := ColorRect.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slot.glass = ShaderMaterial.new()
	slot.glass.shader = GLASS
	slot.glass.set_shader_parameter("slot_size", slot_size)
	surface.material = slot.glass
	surface.resized.connect(func(): slot.glass.set_shader_parameter("slot_size", surface.size))

	slot.empty_mark = ColorRect.new()
	slot.empty_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.empty_mark.color = Color(0.85, 0.97, 1.0, 0.42)
	slot.add_child(slot.empty_mark)
	slot.empty_mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	slot.empty_mark.offset_left = -6
	slot.empty_mark.offset_right = 6
	slot.empty_mark.offset_top = -0.5
	slot.empty_mark.offset_bottom = 0.5

	slot.icon = TextureRect.new()
	slot.icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	slot.icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	slot.add_child(slot.icon)
	slot.icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slot.icon.offset_left = 13
	slot.icon.offset_top = 4
	slot.icon.offset_right = -12
	slot.icon.offset_bottom = -18

	var chip := Panel.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var chip_style := StyleBoxFlat.new()
	chip_style.bg_color = Color("#142732a8")
	chip_style.set_corner_radius_all(5)
	chip.add_theme_stylebox_override("panel", chip_style)
	chip.position = Vector2(9, 8)
	chip.size = Vector2(19, 18)
	slot.add_child(chip)
	slot.key = _text(key_badge if not key_badge.is_empty() else str(index + 1), 11)
	chip.add_child(slot.key)
	slot.key.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slot.quantity = _text("", 11)
	slot.add_child(slot.quantity)
	slot.quantity.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	slot.quantity.offset_left = -32
	slot.quantity.offset_right = -4
	slot.quantity.offset_top = 7
	slot.quantity.offset_bottom = 25

	slot.caption = _text("", 12)
	slot.caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	slot.add_child(slot.caption)
	slot.caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	slot.caption.offset_top = -22
	slot.caption.offset_bottom = -6
	return slot


func _text(value: String, size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", LABEL_COLOR)
	label.add_theme_color_override("font_outline_color", Color("#0c1823d9"))
	label.add_theme_constant_override("outline_size", 4)
	return label
