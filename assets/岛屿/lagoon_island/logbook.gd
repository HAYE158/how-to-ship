extends Control
## Collectible island logbook: preserves the 2 original 《雾湾航记》 pages as contrasting dark-truth
## archives (indices 0/1) and expands to hold the 6 Direction A driving-school fragments (indices 2..7).
const Lore := preload("island_lore.gd")
const TOTAL_PAGES := 8
var owned := [false, false]
var owned_all: Array[bool] = [false, false, false, false, false, false, false, false]
var page := 0
var on_unlocked: Callable
var pen := Color("244953")
var red := Color("b44930")
var paper := Color("f6e3b8")
var face := SystemFont.new()
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	face.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei"])
	hide()


func unlock(index: int) -> void:
	if index < 0 or index >= TOTAL_PAGES:
		return
	if index < 2:
		owned[index] = true
	owned_all[index] = true
	page = index
	if on_unlocked.is_valid():
		on_unlocked.call(index)
	show()
	queue_redraw()


func open_page(index: int) -> void:
	if index < 0 or index >= TOTAL_PAGES or not owned_all[index]:
		return
	page = index
	show()
	queue_redraw()


func sync_owned(lore_ids: Array) -> void:
	for i in TOTAL_PAGES:
		owned_all[i] = false
	for i in 2:
		var vid := "voyage_%d" % i
		var has_v: bool = lore_ids.has(vid)
		owned_all[i] = has_v
		owned[i] = has_v
	for def in Lore.ENTRIES:
		if lore_ids.has(str(def.id)):
			owned_all[int(def.page_idx)] = true
	if visible:
		queue_redraw()


func owned_count() -> int:
	var n := 0
	for flag in owned_all:
		if flag:
			n += 1
	return n


func toggle() -> void:
	if visible:
		hide()
	elif owned_count() > 0:
		if not owned_all[page]:
			for i in TOTAL_PAGES:
				if owned_all[i]:
					page = i
					break
		show()
		queue_redraw()


func flip(step := 1) -> void:
	if owned_count() <= 1:
		return
	var dir := -1 if step < 0 else 1
	for offset in range(1, TOTAL_PAGES):
		var cand := posmod(page + dir * offset, TOTAL_PAGES)
		if owned_all[cand]:
			page = cand
			queue_redraw()
			return


func _ink(coords: Array, tint: Color, width := 2.2) -> void:
	var path := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		var q := Vector2(coords[i], coords[i + 1])
		if path.size() > 0:
			var prev := path[-1]
			for j in range(1, ceili(q.distance_to(prev) / 7.)):
				path.append(prev.move_toward(q, j * 7.) + Vector2(rng.randf_range(-.85, .85), rng.randf_range(-.9, .9)))
		path.append(q)
	draw_polyline(path, tint, width, true)


func _text(at: Vector2, msg: String, px: int, shade: Color) -> void:
	draw_string(face, at, msg, HORIZONTAL_ALIGNMENT_LEFT, -1, px, shade)


func _draw_lore_sketch(kind: String) -> void:
	match kind:
		"bill":
			_ink([300, 178, 578, 178, 578, 392, 300, 392, 300, 178], pen, 3.0)
			for r in 4:
				_ink([334, 224 + r * 36, 542, 224 + r * 36], Color("24495399"), 2.0)
			draw_arc(Vector2(520, 336), 30.0, 0.0, TAU, 28, red, 2.5, true)
			_text(Vector2(497, 343), "零元", 18, red)
		"pier":
			_ink([196, 360, 684, 360], pen, 3.2)
			for k in 17:
				var x := 230.0 + k * 22.0 + (18.0 if k >= 5 else 0.0) + (18.0 if k >= 10 else 0.0) + (18.0 if k >= 15 else 0.0)
				_ink([x, 210, x + rng.randf_range(-4, 4), 278], red if k == 16 else pen, 2.6)
			_ink([350, 344, 520, 344, 492, 304, 382, 304, 350, 344], pen, 2.8)
		"board":
			_ink([250, 198, 434, 190, 412, 346, 250, 332, 250, 198], pen, 3.2)
			_ink([466, 212, 622, 226, 614, 352, 444, 348, 466, 212], pen, 3.2)
			_ink([304, 232, 396, 310], red, 4.0)
			_ink([396, 232, 304, 310], red, 4.0)
		"claw_note":
			_ink([306, 326, 344, 240, 438, 200, 502, 258, 448, 302, 376, 342, 306, 326], pen, 3.2)
			_ink([494, 248, 560, 214, 536, 286, 464, 310], red, 2.8)
			for b in [[578, 218, 12], [608, 192, 8], [602, 246, 10]]:
				draw_arc(Vector2(b[0], b[1]), float(b[2]), 0.0, TAU, 20, pen, 2.0, true)
		"plate":
			_ink([250, 206, 630, 206, 630, 360, 250, 360, 250, 206], pen, 3.6)
			for pt in [[274, 230], [606, 230], [274, 336], [606, 336]]:
				draw_circle(Vector2(pt[0], pt[1]), 6.0, red)
			_text(Vector2(354, 298), "№ 01", 44, pen)
		"envelope":
			_ink([274, 204, 606, 204, 606, 368, 274, 368, 274, 204], pen, 3.2)
			_ink([274, 204, 440, 302, 606, 204], pen, 2.8)
			draw_circle(Vector2(440, 302), 18.0, red)
			draw_arc(Vector2(666, 334), 20.0, 0.0, TAU, 24, pen, 2.0, true)
			draw_arc(Vector2(666, 336), 10.0, 0.2, PI - 0.2, 16, pen, 2.0, true)


func _draw() -> void:
	rng.seed = 583 + page
	var s := minf(size.x / 1100., size.y / 835.)
	draw_rect(Rect2(Vector2.ZERO, size), Color("10273079"))
	draw_set_transform(size * .5 - Vector2(438, 312) * s, -.026, Vector2.ONE * s)
	draw_rect(Rect2(6, 11, 880, 650), Color("15272b73"))
	draw_rect(Rect2(0, 0, 880, 650), paper)
	for i in 2200:
		draw_circle(Vector2(rng.randf() * 880, rng.randf() * 650), rng.randf_range(.24, 1.42), Color("8d553818"))
	draw_rect(Rect2(22, 22, 836, 606), Color("936c437d"), false, 1.8)
	_ink([52, 120, 825, 120], pen)
	var is_legacy := page < 2
	var badge := "旧航记" if is_legacy else "考场碎片"
	var header_num := "0%d" % (page + 1)
	_text(Vector2(56, 69), "%s     /     %s" % [badge, header_num], 19, pen if is_legacy else red)
	for i in range(3):
		draw_arc(Vector2(782, 77), 30. + i * 2, 0, TAU, 64, red, 1.1, true)
	_ink([782, 40, 774, 82, 782, 76, 790, 82, 782, 40], red)
	_ink([746, 77, 819, 77, 782, 77, 782, 112], red, 1.2)
	if is_legacy:
		_text(Vector2(54, 104), "退潮以前" if page == 0 else "北岭望海图", 32, pen)
		if page == 0:
			_ink([246, 327, 285, 379, 569, 379, 634, 309, 559, 328, 397, 343, 246, 327], pen, 4.)
			_ink([413, 343, 409, 156, 542, 305, 414, 309], pen, 3.7)
			_ink([403, 177, 304, 312, 396, 300, 403, 177], red, 3.1)
			for j in range(10):
				_ink([400, 190 + j * 10, 395, 295, 322 + j * 7, 299], Color("ac5d3b53"), 1.2)
			for i in 14:
				var x := rng.randi_range(122, 686)
				var y := rng.randi_range(390, 420)
				_ink([x, y, x + 33, y - 5, x + 74, y + 1], pen, 1.4)
			_text(Vector2(106, 466), "最后一阵西风折断了桅杆。我们把余粮和这页纸封进木箱。", 21, pen)
			_text(Vector2(106, 508), "若还能回到这片海，记得在夜里慢慢划过西南礁。", 21, pen)
			_text(Vector2(106, 550), "蓝光合拢的地方，月鳍鱼就会浮上来。", 21, red)
		else:
			var coast := [104, 315, 126, 250, 221, 199, 332, 170, 520, 187, 685, 242, 767, 370, 686, 492, 570, 519, 529, 478, 591, 402, 581, 335, 478, 287, 321, 280, 266, 344, 341, 412, 431, 454, 434, 515, 301, 527, 155, 454, 104, 315]
			var patch := PackedVector2Array()
			for i in range(0, coast.size(), 2):
				patch.append(Vector2(coast[i], coast[i + 1]))
			draw_colored_polygon(patch, Color("acb88778"))
			_ink(coast, pen, 3.7)
			for point in [Vector2(125, 326), Vector2(579, 302), Vector2(623, 512)]:
				draw_dashed_line(Vector2(342, 220), point, Color("a46243ac"), 2., 8., true, true)
				draw_arc(point, 18, 0, TAU, 32, red, 3., true)
			_ink([268, 251, 325, 180, 340, 218, 374, 186, 412, 249], pen, 3.5)
			_ink([99, 341, 100, 306, 150, 306, 152, 341, 140, 341, 140, 319, 113, 319, 113, 341], pen, 3.5)
			_ink([558, 320, 558, 297, 580, 276, 602, 297, 602, 320, 558, 320], red, 3.5)
			_ink([593, 518, 643, 518, 634, 532, 606, 532, 593, 518, 619, 518, 619, 484, 641, 510, 620, 510], pen, 3.2)
			for at in [[77, 381, "西岸石拱"], [620, 313, "营地"], [655, 543, "沉船"], [420, 213, "北坡"], [379, 359, "岛心湖"]]:
				_text(Vector2(at[0], at[1]), at[2], 20, pen)
	else:
		var def: Dictionary = Lore.ENTRIES[page - 2]
		_text(Vector2(54, 104), str(def.title), 32, pen)
		_draw_lore_sketch(str(def.sketch))
		var lines: Array = def.lines
		for i in lines.size():
			_text(Vector2(94, 466 + i * 44), str(lines[i]), 21, red if i == lines.size() - 1 else pen)
	_text(Vector2(62, 598), "Tab / ← → 翻页   ·   N 关闭", 16, Color("5a5140"))
	_text(Vector2(686, 598), "收录  %d / %d" % [owned_count(), TOTAL_PAGES], 17, red)
