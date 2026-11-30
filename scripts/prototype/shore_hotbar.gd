extends HBoxContainer

const GLASS := preload("res://assets/UI/hotbar_glass.gdshader")
const Items := preload("res://scripts/prototype/shore_items.gd")
## 用现有物品模型和烤制材质，通过正交摄像机渲染的透明投影。
const ICONS := {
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
}
const SLOT_SIZE := Vector2(76, 82)
const LABEL_COLOR := Color("#e9f9f8")
const SELECTED_COLOR := Color("#b4ffdd")

class Slot extends Control:
	var item := -1
	var selected := false
	var glass: ShaderMaterial
	var key: Label
	var icon: TextureRect
	var caption: Label
	var empty_mark: ColorRect

var _slots: Array[Slot] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_theme_constant_override("separation", 6)
	for index in range(Items.SLOT_COUNT):
		_slots.append(_build_slot(index))
	update_items(PackedInt32Array(), -1)


func update_items(items: PackedInt32Array, active: int) -> void:
	for index in range(_slots.size()):
		var slot := _slots[index]
		var item := items[index] if index < items.size() else 0
		if slot.item != item:
			slot.item = item
			slot.icon.texture = ICONS.get(item)
			slot.icon.visible = slot.icon.texture != null
			slot.caption.text = Items.LABELS[item] if item >= 0 and item < Items.LABELS.size() else ""
			slot.empty_mark.visible = not slot.icon.visible

		var selected := index == active
		if slot.selected != selected:
			slot.selected = selected
			slot.glass.set_shader_parameter("selected", 1.0 if selected else 0.0)
			var color := SELECTED_COLOR if selected else LABEL_COLOR
			slot.key.add_theme_color_override("font_color", color)
			slot.caption.add_theme_color_override("font_color", color)


func _build_slot(index: int) -> Slot:
	var slot := Slot.new()
	slot.custom_minimum_size = SLOT_SIZE
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(slot)

	var surface := ColorRect.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slot.glass = ShaderMaterial.new()
	slot.glass.shader = GLASS
	slot.glass.set_shader_parameter("slot_size", SLOT_SIZE)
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
	slot.key = _text(str(index + 1), 11)
	chip.add_child(slot.key)
	slot.key.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	slot.caption = _text("", 12)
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
