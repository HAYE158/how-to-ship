extends RefCounted

const Items := preload("res://scripts/prototype/shore_items.gd")
const SLOT_COUNT := 6
enum Row { QUICKBAR, BAIT }

var items := PackedInt32Array()
var counts := PackedInt32Array()
var active := -1


func _init() -> void:
	items.resize(SLOT_COUNT)
	counts.resize(SLOT_COUNT)


func add(item: int, count := 1) -> bool:
	var slot := items.find(Items.Id.EMPTY)
	if slot < 0 or count <= 0 or not Items.is_bait(item):
		return false
	put(slot, item, count)
	return true


func put(slot: int, item: int, count: int) -> void:
	items[slot] = item
	counts[slot] = count
	if active < 0:
		active = slot


func swap(first: int, second: int) -> void:
	var item := items[first]
	var count := counts[first]
	items[first] = items[second]
	counts[first] = counts[second]
	items[second] = item
	counts[second] = count
	if active == first:
		active = second
	elif active == second:
		active = first


func consume(slot: int) -> void:
	if slot < 0 or slot >= SLOT_COUNT or counts[slot] <= 0:
		return
	counts[slot] -= 1
	if counts[slot] > 0:
		return
	items[slot] = Items.Id.EMPTY
	if active != slot:
		return
	active = -1
	for step in range(1, SLOT_COUNT):
		var candidate := (slot + step) % SLOT_COUNT
		if counts[candidate] > 0:
			active = candidate
			break
