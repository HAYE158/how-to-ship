extends Control
const Icons := preload("res://scripts/prototype/shore_hotbar.gd")
const Items := preload("res://scripts/prototype/shore_items.gd")
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const ChartMeta := preload("res://assets/岛屿/lagoon_island/island_chart_meta.gd")
const INK := Color("102f30f2")
const PINE := Color("1d4849")
const LEAF := Color("9edfc3")
const PAPER := Color("fff3d4")
const GOLD := Color("ffc667")
const RED := Color("ff7856")
var _chart_tex: Texture2D
var _chart_loaded := false
var face := SystemFont.new()
var run
var mid: Vector2
var styles := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	face.font_names = PackedStringArray(["Microsoft YaHei","Noto Sans CJK SC","SimHei"])


func _box(rect: Rect2, color: Color, radius := 14, border := Color.TRANSPARENT) -> void:
	var fill_key := color.to_rgba32()
	var border_key := border.to_rgba32() if border.a > 0. else 0
	var by_border: Dictionary = styles.get(fill_key, {})
	if by_border.is_empty():
		styles[fill_key] = by_border
	var by_radius: Dictionary = by_border.get(border_key, {})
	if by_radius.is_empty():
		by_border[border_key] = by_radius
	var style: StyleBoxFlat = by_radius.get(radius)
	if style == null:
		style = StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(radius)
		if border.a>0.:
			style.border_color = border
			style.set_border_width_all(2)
		by_radius[radius] = style
	draw_style_box(style,rect)


func _say(p: Vector2, s: String, fs := 22, color := PAPER, width := -1., align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(face,p+Vector2(0,fs*.36),s,align,width,fs,color)


func _center(p: Vector2, s: String, fs := 22, color := PAPER, width := 520.) -> void:
	_say(p-Vector2(width*.5,0),s,fs,color,width,HORIZONTAL_ALIGNMENT_CENTER)


func _bar(p: Vector2, w: float, progress: float, color: Color, h := 9.) -> void:
	draw_line(p,p+Vector2(w,0),Color("071f24"),h+3,true)
	draw_line(p,p+Vector2(w*clampf(progress,0.,1.),0),color,h,true)


func _gem(p: Vector2, r: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r*.73,p+Vector2.DOWN*r,p+Vector2.LEFT*r*.73]),c)


# Presentation only. The ledger already includes the entire transaction.
var shown_points := 0
var point_scale := 1.
var _from_points := 0
var _to_points := 0
var _count_time := 0.
var _elapsed := -1.


func reset_balance() -> void:
	shown_points = run.data.points
	point_scale = 1.
	_elapsed = -1.


func animate_income(amount: int) -> void:
	var balance: int = run.data.points
	if _elapsed<0. or _to_points!=balance-amount:
		shown_points = balance-amount
	_from_points = shown_points
	_to_points = balance
	_count_time = clampf(.24+.012*(balance-shown_points),.25,.60)
	_elapsed = 0.


func _process(dt: float) -> void:
	if run.page=="smith":
		smith.prepare(self)
	if _elapsed<0. or run.data.points!=_to_points:
		reset_balance()
		return
	_elapsed += dt
	var t := minf(1.,_elapsed/_count_time)
	shown_points = _from_points+floori((_to_points-_from_points)*t*(2.-t))
	point_scale = 1.+.25*smoothstep(0.,.12,_elapsed)*(1.-smoothstep(.12,.40,_elapsed))
	if _elapsed>=maxf(.40,_count_time):
		reset_balance()
	queue_redraw()


func _balance() -> void:
	if _elapsed<0. or run.data.points!=_to_points:
		reset_balance()
	var label := str(shown_points)
	var width := face.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	var factor := minf(point_scale,84./maxf(1.,width))
	var center := Vector2(269.+minf(width,84.)*.5,62.)
	draw_set_transform(center,0.,Vector2.ONE*factor)
	_say(Vector2(-width*.5,0.),label,21,GOLD)
	draw_set_transform(Vector2.ZERO)


func _player() -> void:
	var d: Dictionary = run.data
	_box(Rect2(38,34,325,88),INK,22,Color("75ab9566"))
	draw_circle(Vector2(80,78),26,Color("355855"))
	_gem(Vector2(80,78),19,RED)
	_say(Vector2(125,62),"生命  %d"%maxi(0,ceili(run.life.health)),20)
	draw_circle(Vector2(250,63),10,GOLD)
	draw_circle(Vector2(250,63),5,Color("ad6526"))
	_balance()
	_bar(Vector2(124,93),209,run.life.health*.01,RED)
	if run.feedback.danger:
		var beat := .62 if run.feedback.reduced else .55+.33*sin(run.elapsed*4.1)
		draw_rect(Rect2(117,83,223,20),Color(1.,.24,.19,beat),false,3.,true)
	var poisoned: bool = run.fauna.poison>0. or run.food.poisoned()
	if poisoned:
		var status := "眩晕" if run.fauna.stun>0. else "中毒"
		if run.food.nauseous():
			status += " · 反胃"
		var seconds := maxf(run.fauna.poison,run.food.status.get("remaining",0.))
		_box(Rect2(40,125,224,40),Color("103437ea"))
		_say(Vector2(57,152),status+"  %d 秒"%ceili(seconds),18,Color("e7baff") if run.food.nauseous() else LEAF)
	var show_water: bool = run.water.stamina<run.water.FULL or run.body.swimming
	var next_y := 174. if poisoned else 132.
	if run.vehicles.mounted:
		_box(Rect2(38,next_y,308,48),INK,14)
		_say(Vector2(54,next_y+22),"油量 %d  ·  "%ceili(run.state.fuel)+("猛冲 · 减伤 50%" if run.vehicles.boosting else "Shift 猛冲 · R 下车"),17,LEAF)
		_box(Rect2(54,next_y+32,276,6),Color("0b2228"),3)
		_box(Rect2(54,next_y+32,2.76*run.state.fuel,6),Color("ffbc53"),3)
		next_y += 54.
	if run.state.moon_seconds>0.:
		_box(Rect2(38,next_y,267,40),INK,14)
		_say(Vector2(55,next_y+21),"月鳍鱼 · 攻速 +20%%   %d 秒"%ceili(run.state.moon_seconds),18,Color("74f7ff"))
		next_y += 46.
	if show_water:
		var danger: bool = run.water.submerged
		_box(Rect2(38,next_y,325,58),INK,16,RED if danger else LEAF)
		var tag := "没顶 · 正在失血" if danger else "蹬水体力"
		if not danger and run.water.stamina<1.:
			tag = "体力耗尽 · 慢游"
			if run.data.boat and run.skiff.is_water_climb(run.body.position):
				tag = "贴船借力 · A 爬船" if run.controls.pad else "贴船借力 · E 爬船"
		_say(Vector2(56,next_y+21),tag+"   %d / 10"%int(run.water.stamina),17,RED if danger else PAPER)
		_bar(Vector2(56,next_y+43),284,run.water.stamina/run.water.FULL,LEAF,7.)
		next_y += 66.
	if run.op.active:
		var op_x: float = size.x - 406. if run.duel.kind >= 0 else mid.x - 184.
		_box(Rect2(op_x,26,368,36),Color("63380ad8"),12,GOLD)
		_center(Vector2(op_x + 184.,44),"OP 测试模式  ·  存档已隔离  (小键盘 *)",17,GOLD,352.)
	if not run.test and DisplayServer.get_name() != "headless" and run.page == "" and not run.bag.panel.visible and not run.map.voyage.book.visible and run.revival <= 0.0 and (Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or DisplayServer.mouse_get_mode() != DisplayServer.MOUSE_MODE_CAPTURED):
		var cap_y: float = 70. if run.op.active else 26.
		_box(Rect2(mid.x - 178., cap_y, 356., 38.), Color("5c2614e6"), 12, RED)
		_center(Vector2(mid.x, cap_y + 19.), "光标未锁定 · 点击画面恢复转向", 17, PAPER, 340.)
	if d.boat and (run.skiff.mode!=0 or run.skiff.boat.sunk or run.body.position.distance_to(run.skiff.boat.position)<9.0 or run._near(run.PIER,4.0)):
		var hull_y := next_y
		var boat: Canoe = run.skiff.boat
		_box(Rect2(38,hull_y,325,58),INK,16,RED if boat.sunk or boat.is_critical_hull() else Color("75ab9566"))
		if boat.sunk:
			_say(Vector2(58,hull_y+29),"木舟已沉  ·  回栈桥按 E 重召",18,RED)
		else:
			var ratio: float = boat.hull_ratio()
			var tint: Color = RED if boat.is_critical_hull() else (GOLD if ratio<=0.5 else LEAF)
			var tag: String = "木舟濒沉  %d / %d" if boat.is_critical_hull() else "木舟耐久  %d / %d"
			if run.repairing:
				tag = "木舟修复中  %d / %d"
			_say(Vector2(58,hull_y+21),tag%[ceili(boat.hull),roundi(boat.max_hull)],17,tint)
			_bar(Vector2(58,hull_y+43),285,ratio,tint,7.)
	var pack = run.bag
	var id: int = pack.current_bait()
	if (d.pole or pack.overflow) and run.skiff.mode!=2:
		_box(Rect2(mid.x+191,size.y-116,162,76),INK,18)
		if id:
			var image: Texture2D = Icons.FISH_ICON if Items.fish_tier(id)>0 else (Icons.BAIT_ICON if Items.is_shop_bait(id) else Icons.ICONS.get(id))
			if image:
				draw_texture_rect(image,Rect2(mid.x+202,size.y-103,48,48),false,Items.fish_tint(id))
			_say(Vector2(mid.x+257,size.y-78),"饵 ×%d"%pack.bait.counts[pack.bait.active],18,GOLD)
		else:
			_say(Vector2(mid.x+230,size.y-78),"空钩",19,LEAF)
		var name_text: String = pack.held_label() if pack.held() else "空手"
		_box(Rect2(40,size.y-107,265,66),INK,18)
		_say(Vector2(54,size.y-75),name_text,16 if name_text.length()>6 else 20,PAPER,141.)
		_say(Vector2(198,size.y-75),"B  行囊",18,LEAF)
		if d.dash:
			_bar(Vector2(56,size.y-49),232,1.-run.recharge/1.48,LEAF,3.)
		var stack_y := size.y - 164.
		var pins: int = run.volley.count(run) if d.charm and pack.held()==Items.Id.PISTOL else 0
		var primed: bool = pins>0 and run.tide_ready<=0.
		if pack.held() == Items.Id.PISTOL and not run.vehicles.boosting:
			var sa = run.sidearm
			var low_ammo: bool = sa.mag <= 3 and not sa.is_reloading()
			_box(Rect2(40, stack_y, 265, 48), INK, 14, RED if low_ammo else (Color("6cfaff") if primed else Color.TRANSPARENT))
			if sa.is_reloading():
				_say(Vector2(62, stack_y + 18), "换弹中 ...", 17, GOLD)
				_bar(Vector2(62, stack_y + 37), 220, sa.reload_ratio(), GOLD, 5.)
			else:
				_say(Vector2(62, stack_y + 24), "弹匣  %d / ∞" % sa.mag, 19, RED if low_ammo else PAPER)
				var sub := "瞄准中" if sa.ads_held else ("Z 换弹" if sa.mag < sa.config.mag_size and not primed else "右键瞄准")
				_say(Vector2(182, stack_y + 24), sub, 16, LEAF if not sa.ads_held else GOLD)
			stack_y -= 56.
		if d.charm and run.state.crab_services() and pack.held() == Items.Id.PISTOL and not run.vehicles.boosting:
			_box(Rect2(40, stack_y, 265, 48), INK, 14, Color("6cfaff") if primed else Color.TRANSPARENT)
			var status := "引爆 %d 枚" % pins if primed else ("冷却 %.1f 秒" % run.tide_ready if run.tide_ready > 0. else "等待扎入")
			_say(Vector2(62, stack_y + 24), "Z   潮印    " + status, 18, Color("74f7ff") if primed else LEAF)
			stack_y -= 56.
		if run.skiff.mode!=0 and not run.angling.phase:
			_box(Rect2(40, stack_y, 288, 46), INK, 14)
			_say(Vector2(56, stack_y + 22), "B 放下 · L3+B 上岸" if run.controls.pad else "Q 放下 · Shift+Q 上岸", 18, GOLD)
		elif pack.overflow and run.life.selected < 0:
			_box(Rect2(40, stack_y, 265, 46), INK, 14)
			_say(Vector2(62, stack_y + 22), "临时手持    Q  放下", 18, GOLD)
	if run.duel.kind<0:
		_box(Rect2(size.x-434,34,396,88),INK,22,Color("75ab9566"))
		_gem(Vector2(size.x-396,77),17,GOLD)
		_say(Vector2(size.x-365,60),"椰影湾   /   营地 %d 级"%run.state.level(),17,LEAF)
		_say(Vector2(size.x-365,92),run.goal,22)
		if run.page=="":
			_box(Rect2(size.x-182,size.y-95,142,51),INK,18)
			_center(Vector2(size.x-111,size.y-70),"Y   航图" if run.controls.pad else "M   航图",20,GOLD)
			if run.map != null and run.map.voyage != null and run.map.voyage.book != null:
				var found_pages: int = run.map.voyage.book.owned_count()
				if found_pages > 0:
					_box(Rect2(size.x-372,size.y-95,178,51),INK,18,Color("b4493088"))
					_center(Vector2(size.x-283,size.y-70),"N  航海册  %d/%d"%[found_pages,run.map.voyage.book.TOTAL_PAGES],18,PAPER,164.)
			if run.state.level()>=1 and run.camp != null and run.camp.cooking != null:
				var ck = run.camp.cooking
				if ck.is_cooking():
					_box(Rect2(size.x-434,132,396,60),INK,16,GOLD)
					_say(Vector2(size.x-412,152),"烤架烤制中 · %s  %.1fs" % [ck.batch_label(), ck.cook_remaining()],17,GOLD)
					_bar(Vector2(size.x-412,175),352.,ck.cook_ratio(),GOLD,7.)
				elif ck.is_ready():
					_box(Rect2(size.x-434,132,396,48),INK,16,LEAF)
					_say(Vector2(size.x-412,156),("装盘中 · " if ck.serving>0. else "烤架待取 · ")+run.bag.label(ck.ready_meal_id),17,LEAF)
		if run.destination!=Vector3.ZERO and run.page=="" and run.skiff.mode==0 and not run.angling.phase:
			_marker()


func _marker() -> void:
	var at_world: Vector3 = run.destination+Vector3.UP*1.9
	var cam: Camera3D = run.cam
	var dist: float = run.body.position.distance_to(run.destination)
	if dist<3. or cam.is_position_behind(at_world):
		return
	var p := cam.unproject_position(at_world)
	if p.x<60 or p.x>size.x-60 or p.y<170 or p.y>size.y-260:
		return
	_box(Rect2(p-Vector2(40,45),Vector2(80,31)),INK,13)
	_center(p-Vector2(0,30),"%d m"%roundi(dist),17,PAPER)
	p.y += 4.*sin(run.elapsed*3.)
	_gem(p,16,INK)
	_gem(p,12,GOLD)
	_gem(p,5,INK)


func _rehearsal(boss) -> void:
	var lab = boss.preview
	var p := Vector2(mid.x,76)
	if lab.wide:
		p = Vector2(302,194 if run.skiff.mode==0 else 267)
	var accent := LEAF if boss.phase==boss.Phase.OPEN else GOLD
	var caption: String = lab.MOVES[lab.move_id][0] + "   /   " + boss.text
	_box(Rect2(p-Vector2(264,46),Vector2(528,96)),INK,19,accent)
	_center(p-Vector2(0,18),caption,22,accent,502.)
	_center(p+Vector2(0,16),"第 %d 轮   ·   %s   /   %s" % [lab.take,"循环" if lab.looping else "单次",lab.status],17,PAPER,502.)
	_bar(p+Vector2(-233,36),466,clampf(boss.clock/boss.span,0.,1.),accent,4)
	var x := size.x-389.
	_box(Rect2(x,72,351,107),INK,15)
	_say(Vector2(x+17,96),"J 重播    L 循环    [ ] 切招    Esc 选招",16,PAPER)
	_say(Vector2(x+17,124),"; 跨半血    \\ "+("天亮" if boss.kind else "清刺")+"    退格 模拟击败",16,LEAF)
	_say(Vector2(x+17,152),"Ctrl 闪避    - 灰屏反胃    V 视角",16,LEAF)
	if boss.phase==boss.Phase.OPEN:
		draw_arc(mid,19,0,TAU,36,LEAF,2.,true)
	if run.bag.held()!=Items.Id.PISTOL:
		draw_circle(mid,3.,accent)


func _fight() -> void:
	var boss = run.duel
	if boss.preview:
		_rehearsal(boss)
		return
	if boss.phase==boss.Phase.DEFEATED:
		if boss.clock<.32:
			_box(Rect2(Vector2(mid.x-307,36),Vector2(614,96)),INK,20)
			_center(Vector2(mid.x,71),boss.NAMES[boss.kind],26,PAPER)
			_bar(Vector2(mid.x-278,106),556,0.,RED,13)
		return
	if boss.kind==1 and boss.combat and boss.combat.player and not boss.combat.finished:
		var fish: Dictionary = boss.combat.player.aimed_fish(true)
		if not fish.is_empty():
			var at: Vector2 = run.cam.unproject_position(fish.at)
			_box(Rect2(at-Vector2(22,33),Vector2(44,10)),INK,5)
			_box(Rect2(at-Vector2(19,30),Vector2(38,4)),RED,2)
	var p := Vector2(mid.x,93)
	_box(Rect2(p-Vector2(307,57),Vector2(614,118)),INK,20)
	_center(p-Vector2(0,27),boss.NAMES[boss.kind],27,PAPER)
	var role_tags := ["占章恶霸", "守关蟹", "深海加试"]
	if boss.kind >= 0 and boss.kind < role_tags.size():
		_say(p+Vector2(-278,-26),role_tags[boss.kind],17,GOLD)
	if boss.kind==1:
		_say(p+Vector2(188,-26),"引潮" if run.tides.manual else "至天明",18,LEAF)
	else:
		_say(p+Vector2(221,-26),"%d s"%ceili(boss.remaining),18,LEAF)
	_bar(p+Vector2(-278,13),556,boss.hp/boss.VITALITY[boss.kind],RED,13)
	_bar(p+Vector2(-278,32),556,boss.clock/boss.span,LEAF if boss.phase==boss.Phase.OPEN else GOLD,4)
	if boss.combat:
		var live = boss.combat
		var hint := ""
		if live.pending:
			hint = "半血转场准备中"
		elif boss.kind==0 and boss.phase==boss.Phase.OPEN:
			hint = "眩晕中，近身追击"
		elif boss.kind==0 and live.half:
			hint = "眩晕  %d/%d 分 或 %.1f/%d 秒"%[mini(live.player.bumps,live.player.GOAL),live.player.GOAL,live.player.roll_time,live.player.ROLL_LIMIT]
		elif boss.kind==0:
			hint = "引它撞岩或撞刺"
		elif boss.phase==boss.Phase.OPEN:
			hint = "瞄准眼部"
		else:
			hint = "可持续攻击"
		var protection := "全额伤害" if boss.phase==boss.Phase.OPEN else "减伤 %d%%"%roundi(boss.LAND_REDUCTION*100.)
		hint = protection+" · "+hint
		if live.poison_left:
			hint += "   中毒 %d"%live.poison_left
		_center(Vector2(mid.x,142),hint,18,LEAF if boss.phase==boss.Phase.OPEN else PAPER)
	var danger: bool = boss.phase in [boss.Phase.TELL,boss.Phase.STRIKE]
	var accent := RED if danger else (LEAF if boss.phase==boss.Phase.OPEN else GOLD)
	_box(Rect2(mid.x-103,164,206,44),INK,17,accent)
	_center(Vector2(mid.x,186),boss.text,21,accent)
	if boss.marks.latest!="":
		var part: String = boss.marks.latest
		var mark: Dictionary = boss.marks.parts[part]
		var ticking: bool = mark.next>0.
		var tint := GOLD if ticking else LEAF
		var label := "%s  %d/3  ·  +%d%%"%[part,mark.level,10*(mark.level-1)]
		if ticking:
			label += "  ·  持续伤害"
		_box(Rect2(mid.x+116,164,288,44),INK,15,tint)
		_center(Vector2(mid.x+260,186),label,17,tint,280)
		_bar(Vector2(mid.x+132,202),256,(mark.expires-boss.marks.time)/boss.marks.EXPIRE,tint,2.)
	var pistol_active: bool = run.bag.held() == Items.Id.PISTOL and run.skiff.mode != 2
	if not pistol_active:
		var focus := mid+Vector2(0,5)
		draw_arc(focus,16,0,TAU,32,Color("fffde4ac"),2.,true)
		draw_circle(focus,3.,accent)
		if boss.strike_mark>0.:
			for i in 4:
				var d := Vector2.RIGHT.rotated(PI*.25+i*PI*.5)
				draw_line(focus+d*7,focus+d*(18+boss.strike_mark*62),GOLD if boss.flash>0 else PAPER,3,true)
		if boss.phase==boss.Phase.OPEN:
			draw_arc(mid,23.,0.,TAU,48,LEAF,2.5,true)


func _row_step() -> float:
	if run.page == "map":
		return (map_list_rect().size.y) / maxf(1.0, float(run.choices.size()))
	return 43. if run.choices.size()>14 else 48. if run.choices.size()>10 else (52. if run.choices.size()>7 else 68.)


func _row_height() -> float:
	if run.page == "map":
		return clampf(_row_step() - 6.0, 20.0, 50.0)
	return 37. if run.choices.size()>14 else 41. if run.choices.size()>10 else (44. if run.choices.size()>7 else 58.)


func _header_pad() -> float:
	return 128. if run.choices.size()>7 else 145.


var smith := preload("island_smith.gd").new()

func panel_rect() -> Rect2:
	if run.page=="smith":
		return Rect2(mid-Vector2(560,310),Vector2(1120,620))
	if run.page == "map":
		var h := clampf(size.y - 120.0, 500.0, 816.0)
		var w := clampf(h + 444.0, 860.0, size.x - 96.0)
		return Rect2(mid - Vector2(w, h) * 0.5, Vector2(w, h))
	var h: float = (_header_pad()+34.)+run.choices.size()*_row_step()
	return Rect2(mid-Vector2(334,h*.5),Vector2(668,h))


func map_rect() -> Rect2:
	var r := panel_rect()
	var pad := 24.0
	var side := clampf(minf(r.size.y - pad * 2.0, r.size.x - 420.0), 320.0, r.size.y - pad * 2.0)
	return Rect2(r.position + Vector2(pad, (r.size.y - side) * 0.5), Vector2(side, side))


func map_list_rect() -> Rect2:
	var r := panel_rect()
	var mr := map_rect()
	var lx := mr.end.x + 26.0
	var lw := maxf(240.0, r.end.x - lx - 26.0)
	var ly := r.position.y + 114.0
	var lh := maxf(220.0, r.end.y - ly - 74.0)
	return Rect2(lx, ly, lw, lh)


func map_world_to_screen(pos: Vector3) -> Vector2:
	var mr := map_rect()
	var uv := ChartMeta.world_to_uv(pos)
	return mr.position + uv.clamp(Vector2.ZERO, Vector2.ONE) * mr.size


func player_uv() -> Vector2:
	return ChartMeta.world_to_uv(run.body.position)


func player_heading_2d() -> Vector2:
	var fwd: Vector3 = -run.cam.global_basis.z
	var flat := Vector2(fwd.x, fwd.z)
	if flat.length_squared() < 0.0004:
		var back: Vector3 = run.cam.global_basis.y
		flat = Vector2(back.x, back.z)
	if flat.length_squared() < 0.0004:
		return Vector2(0.0, -1.0)
	return flat.normalized()


func map_pin_at(p: Vector2) -> int:
	if not map_rect().has_point(p):
		return -1
	var best := -1
	var best_d := 24.0
	for i in run.POSES.size():
		var pin := map_world_to_screen(run.POSES[i][0])
		var d := p.distance_to(pin)
		if d <= best_d:
			best_d = d
			best = i
	return best


func close_area() -> Rect2:
	var r := panel_rect()
	return Rect2(r.position + Vector2(r.size.x - 74.0, 21.0), Vector2(50.0, 50.0))


func at(p: Vector2) -> int:
	if run.page=="smith":
		return smith.at(p,panel_rect())
	if run.page == "map":
		var lr := map_list_rect()
		var step := _row_step()
		var rh := _row_height()
		var rel := p - lr.position
		if rel.x < 0. or rel.x > lr.size.x or rel.y < 0. or rel.y >= step * run.choices.size() or fmod(rel.y, step) > rh:
			return -1
		return floori(rel.y / step)
	var step := _row_step()
	var rh := _row_height()
	var rel := p-panel_rect().position-Vector2(36,_header_pad())
	if rel.x<0. or rel.x>596. or rel.y<0. or rel.y>=step*run.choices.size() or fmod(rel.y,step)>rh:
		return -1
	return floori(rel.y/step)


func _ensure_chart() -> Texture2D:
	if not _chart_loaded:
		_chart_loaded = true
		if ResourceLoader.exists(ChartMeta.TEXTURE_PATH):
			_chart_tex = load(ChartMeta.TEXTURE_PATH)
	return _chart_tex


func _draw_map() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("061e25a8"))
	var r := panel_rect()
	var mr := map_rect()
	var lr := map_list_rect()
	_box(Rect2(r.position + Vector2(0, 12), r.size), Color("051b2266"), 28)
	_box(r, INK, 28, Color("779b87"))
	_box(Rect2(mr.position - Vector2(6, 6), mr.size + Vector2(12, 12)), Color("0d2629"), 18, Color("8a7c58"))
	var tex := _ensure_chart()
	if tex:
		draw_texture_rect(tex, mr, false)
	else:
		draw_rect(mr, Color("1d4548"))
	# Highlight active objective destination on the chart.
	if run.destination != Vector3.ZERO:
		var dest_p := map_world_to_screen(run.destination)
		var pulse := 0.5 + 0.5 * sin(run.elapsed * 4.2)
		draw_arc(dest_p, 13.0 + pulse * 6.0, 0.0, TAU, 32, Color(GOLD.r, GOLD.g, GOLD.b, 0.45 + 0.35 * pulse), 2.0, true)
		_gem(dest_p, 9.0, INK)
		_gem(dest_p, 6.2, GOLD)
	# Boat marker so players always know where their canoe is moored or sunk.
	if run.data.boat:
		var bp := map_world_to_screen(run.skiff.boat.position)
		if run.skiff.boat.sunk:
			for d in [Vector2(7, 7), Vector2(-7, 7)]:
				draw_line(bp - d, bp + d, RED, 2.8, true)
		else:
			draw_circle(bp, 8.0, INK)
			draw_circle(bp, 5.5, Color("66e0d2"))
	# All authored landmarks plotted linearly from exact orthographic metadata.
	for i in run.TRIPS.size():
		var pin := map_world_to_screen(run.POSES[i][0])
		var picked: bool = i == run.index
		if picked:
			var ring_p := 0.5 + 0.5 * sin(run.elapsed * 5.0)
			draw_arc(pin, 14.0 + ring_p * 4.0, 0.0, TAU, 28, GOLD, 2.5, true)
			draw_circle(pin, 8.5, INK)
			draw_circle(pin, 5.5, GOLD)
		else:
			draw_circle(pin, 6.2, INK)
			draw_circle(pin, 3.8, PAPER)
	# Discovered lore fragments drawn as faint red-ink numbered rings (never spoiled before discovery).
	if run.lore != null:
		var offsets := {
			1: Vector2(-18.0, 14.0),
			2: Vector2(14.0, 10.0),
			3: Vector2(16.0, -10.0),
			4: Vector2(-18.0, 16.0),
			5: Vector2(12.0, -14.0),
			6: Vector2(14.0, -12.0),
		}
		for mark: Dictionary in run.lore.discovered_chart_marks():
			var num := int(mark.num)
			var mp := map_world_to_screen(mark.pos) + (offsets.get(num, Vector2(12.0, -10.0)) as Vector2)
			draw_circle(mp, 9.5, Color("f6e3b8e4"))
			draw_arc(mp, 9.5, 0.0, TAU, 20, Color("b44930ee"), 2.0, true)
			_center(mp, str(num), 12, Color("8c2d1f"), 18.0)
	# Glowing player FOV fan + directional arrow driven live by camera yaw and horizontal FOV.
	var pp := map_world_to_screen(run.body.position)
	var fwd := player_heading_2d()
	var aspect := size.x / maxf(1.0, size.y)
	var half_hfov := clampf(atan(tan(deg_to_rad(run.cam.fov) * 0.5) * aspect), 0.32, 1.15)
	var cone_r := clampf(mr.size.x * 0.115, 52.0, 88.0)
	var base_ang := fwd.angle()
	var segs := 20
	var outer_pts := PackedVector2Array([pp])
	var inner_pts := PackedVector2Array([pp])
	for s in range(segs + 1):
		var a := base_ang - half_hfov + (float(s) / float(segs)) * half_hfov * 2.0
		var dir := Vector2(cos(a), sin(a))
		outer_pts.append(pp + dir * cone_r)
		inner_pts.append(pp + dir * (cone_r * 0.58))
	draw_colored_polygon(outer_pts, Color("a2f0cf30"))
	draw_colored_polygon(inner_pts, Color("fff3a84a"))
	draw_line(pp, outer_pts[1], Color("c8ffe099"), 1.6, true)
	draw_line(pp, outer_pts[segs + 1], Color("c8ffe099"), 1.6, true)
	# Crisp heading arrow with dark ink backing.
	var perp := Vector2(-fwd.y, fwd.x)
	var tip := pp + fwd * 14.0
	var left_w := pp - fwd * 8.0 + perp * 8.5
	var notch := pp - fwd * 3.5
	var right_w := pp - fwd * 8.0 - perp * 8.5
	var arrow_out := PackedVector2Array([
		pp + fwd * 16.5,
		pp - fwd * 10.0 + perp * 10.5,
		pp - fwd * 4.5,
		pp - fwd * 10.0 - perp * 10.5,
	])
	var arrow_in := PackedVector2Array([tip, left_w, notch, right_w])
	draw_colored_polygon(arrow_out, Color("0d2224ee"))
	draw_colored_polygon(arrow_in, Color("fff8dc"))
	# Floating selected landmark tag drawn above the player arrow for readability.
	if run.index >= 0 and run.index < run.TRIPS.size():
		var sel_pin := map_world_to_screen(run.POSES[run.index][0])
		var tag_txt: String = "%s  %s" % [run.TRIPS[run.index], run.choices[run.index][1]]
		var tw := clampf(tag_txt.length() * 14.0 + 28.0, 128.0, 224.0)
		var tag_pos := Vector2(
			clampf(sel_pin.x - tw * 0.5, mr.position.x + 8.0, mr.end.x - tw - 8.0),
			clampf(sel_pin.y - 44.0, mr.position.y + 8.0, mr.end.y - 36.0)
		)
		_box(Rect2(tag_pos, Vector2(tw, 28.0)), Color("0f2b2ee8"), 8, GOLD)
		_center(tag_pos + Vector2(tw * 0.5, 14.0), tag_txt, 15, GOLD, tw - 10.0)
	# Compact legend strip at bottom-left of the chart using matching vector glyphs.
	var leg := Rect2(mr.position + Vector2(12.0, mr.size.y - 38.0), Vector2(minf(318.0, mr.size.x - 24.0), 28.0))
	_box(leg, Color("0d2629d4"), 8)
	var ly := leg.position.y + 14.0
	var lx := leg.position.x + 16.0
	draw_colored_polygon(PackedVector2Array([Vector2(lx, ly - 5.5), Vector2(lx + 5.0, ly + 4.5), Vector2(lx, ly + 2.0), Vector2(lx - 5.0, ly + 4.5)]), Color("fff8dc"))
	_say(Vector2(lx + 11.0, ly), "位置与视野", 13, PAPER)
	lx += 96.0
	_gem(Vector2(lx, ly), 5.5, GOLD)
	_say(Vector2(lx + 10.0, ly), "目标", 13, PAPER)
	lx += 58.0
	draw_circle(Vector2(lx, ly), 5.0, Color("66e0d2"))
	_say(Vector2(lx + 10.0, ly), "木舟", 13, PAPER)
	lx += 58.0
	draw_circle(Vector2(lx, ly), 5.2, INK)
	draw_circle(Vector2(lx, ly), 3.3, PAPER)
	_say(Vector2(lx + 10.0, ly), "地标", 13, PAPER)
	# Right-hand landmark index & teleport policy banner.
	var header_x := lr.position.x
	draw_arc(Vector2(header_x + 22.0, r.position.y + 49.0), 17.0, 0.0, TAU, 36, GOLD, 2.0, true)
	_gem(Vector2(header_x + 22.0, r.position.y + 49.0), 11.0, GOLD)
	_say(Vector2(header_x + 54.0, r.position.y + 47.0), run.title, 26)
	_say(Vector2(header_x, r.position.y + 86.0), run.subtitle, 16, LEAF, lr.size.x)
	var x := close_area().get_center()
	for d in [Vector2(9, 9), Vector2(-9, 9)]:
		draw_line(x - d, x + d, PAPER, 2.0, true)
	var step := _row_step()
	var rh := _row_height()
	for i in run.choices.size():
		var entry: Array = run.choices[i]
		var pos := lr.position + Vector2(0.0, i * step)
		var picked: bool = i == run.index
		_box(Rect2(pos, Vector2(lr.size.x, rh)), GOLD if picked else PINE, 10)
		_say(pos + Vector2(16.0, rh * 0.5), entry[0], 17, INK if picked else PAPER)
		_say(pos + Vector2(lr.size.x - 16.0 - 110.0, rh * 0.5), entry[1], 15, INK if picked else LEAF, 110.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var can_tp: bool = run.teleport_enabled()
	var foot_r := Rect2(Vector2(lr.position.x, r.end.y - 54.0), Vector2(lr.size.x, 34.0))
	var foot_txt := "回车 / 点击地标传送（测试开关已开）" if can_tp else "仅查看导航 · 正式版已禁用主动传送"
	if can_tp and run.op.active:
		foot_txt = "OP 模式已放行地标传送（点击 / 回车）"
	_box(foot_r, Color("173d3d") if can_tp else Color("3a3021"), 10, LEAF if can_tp else GOLD)
	_center(foot_r.get_center(), foot_txt, 15, LEAF if can_tp else GOLD, foot_r.size.x - 16.0)


func _panel() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("061e2595"))
	var r := panel_rect()
	var p := r.position
	var step := _row_step()
	var rh := _row_height()
	var compact: bool = run.choices.size()>7
	_box(Rect2(p+Vector2(0,12),r.size),Color("051b2252"),29)
	_box(r,INK,29,Color("779b87"))
	draw_arc(p+Vector2(63,56 if compact else 60),22,0,TAU,40,GOLD,2,true)
	_gem(p+Vector2(63,56 if compact else 60),15,GOLD)
	_say(p+Vector2(111,55 if compact else 59),run.title,28 if compact else 32)
	_say(p+Vector2(42,99 if compact else 110),run.subtitle,18 if compact else 20,LEAF,r.size.x-84.)
	var x := close_area().get_center()
	for d in [Vector2(9,9),Vector2(-9,9)]:
		draw_line(x-d,x+d,PAPER,2,true)
	for i in run.choices.size():
		var entry: Array = run.choices[i]
		var pos := p+Vector2(36,_header_pad()+i*step)
		var picked: bool = i==run.index
		var c := INK if picked else PAPER
		_box(Rect2(pos,Vector2(596,rh)),GOLD if picked else PINE,12 if compact else 14)
		_say(pos+Vector2(22,rh*.49),entry[0],19 if compact else 22,c)
		_say(pos+Vector2(300,rh*.49),entry[1],17 if compact else 20,INK if picked else LEAF,270,HORIZONTAL_ALIGNMENT_RIGHT)


func _draw() -> void:
	mid = size*.5
	if run.revival>0.:
		var point := Vector2(mid.x,size.y-99)
		_box(Rect2(point-Vector2(194,30),Vector2(388,60)),INK,22)
		_center(point,"科目一补考免费 · 回营  %d"%ceili(run.revival),20,PAPER,368.)
		return
	_player()
	if run.duel.kind>=0:
		_fight()
	if run.page=="" and run.bag.held_claw() and not run.bag.panel.visible:
		var action := "X / RB" if run.controls.pad else "左键"
		var msg := "蟹钳 #%d   ·   %s  点按横扫 / 长按喷泡"%[run.bag.held_claw(),action]
		var anchor := Vector2(mid.x,size.y-154.)
		_box(Rect2(anchor-Vector2(199,19),Vector2(398,38)),INK,14)
		_center(anchor,msg,17,GOLD)
	var boat_prompt: bool = run.prompt in ["爬回木舟","登上木舟","掌舵","掌舵 · Shift+Q 上岸","停舟","停舟 · Shift+Q 上岸","重新召出木舟"]
	if (run.duel.kind<0 or (run.data.boat and boat_prompt)) and run.prompt!="" and run.page=="" and run.speech_left<=0.:
		var tag := "A" if run.controls.pad else "E"
		if run.angling.phase!=0:
			tag = "X" if run.controls.pad else "左键"
		if run.prompt=="等待浮标":
			tag = "···"
		var point := mid+Vector2(0,223)
		if boat_prompt and run.controls.pull>.2 and run.duel.kind<0:
			point = Vector2(202.,356.)
		var w := clampf(run.prompt.length()*21.+106., 242., 520.)
		_box(Rect2(point-Vector2(w*.5,27),Vector2(w,54)),INK,18)
		_center(point+Vector2(-w*.5+46.,0),tag,19,GOLD,76.)
		_center(point+Vector2(30.,0),run.prompt,20,PAPER,w-96.)
		if run.camp.hold>=0.:
			_bar(point+Vector2(-w*.5+18,34),w-36,run.camp.hold/run.camp.HOLD_SECONDS,GOLD,5.)
		elif run.camp.focus.get("key","")=="mixed" and run.camp.cooking.is_cooking():
			_bar(point+Vector2(-w*.5+18,34),w-36,run.camp.cooking.cook_ratio(),GOLD,5.)
	elif run.skiff.mode==1 and run.duel.kind<0 and run.page=="" and run.speech_left<=0.:
		var hint_p := Vector2(248.,356.) if run.controls.pull>.2 else mid+Vector2(0,223)
		_box(Rect2(hint_p-Vector2(210,22),Vector2(420,44)),INK,16)
		_center(hint_p,"WASD 甲板走动  ·  空格跳水  ·  船尾按 E 掌舵",17,LEAF,400.)
	if run.cooldown_hint>0.:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.86,.16,.1,run.cooldown_hint*.57))
	if run.page=="" and run.speech_left>0. and not run.vehicles.mounted:
		var mouth: Vector3 = run.guide.to_global(Vector3(0,.82,-.41))
		if not run.cam.is_position_behind(mouth) and run.ray(run.cam.position,mouth).is_empty():
			var pt: Vector2 = run.cam.unproject_position(mouth)
			if Rect2(Vector2.ZERO,size).has_point(pt):
				var side := 1 if pt.x<mid.x else -1
				var pos := (pt+Vector2(side*282,-95)).clamp(Vector2(266,90),size-Vector2(266,116))
				draw_colored_polygon(PackedVector2Array([pt+Vector2(side*26,-11),pos+Vector2(-side*168,30),pos+Vector2(-side*214,5)]),PAPER)
				_box(Rect2(pos-Vector2(246,53),Vector2(492,106)),PAPER,25)
				_say(pos+Vector2(-216,-24),"兔子教练",17,Color("a6592c"))
				_center(pos+Vector2(0,13),run.speech,18,INK,462)
	var fish: Dictionary = run.angling.target
	if fish and fish.hp>0 and run.page=="":
		_box(Rect2(mid+Vector2(-102,-101),Vector2(204,54)),INK,13)
		_center(mid-Vector2(0,83),run.bag.label(fish.item),18,GOLD)
		_bar(mid+Vector2(-81,-59),162,float(fish.hp)/fish.max,LEAF,6.)
	if run.page=="map":
		_draw_map()
	elif run.page=="smith":
		smith.draw(self)
	elif run.page!="":
		_panel()
	if run.duration>0. or run.state.io_issue or run.state.write_locked:
		var msg: String = run.note if run.duration > 0. else ("存档异常只读 · 请按 Esc 管理槽位" if run.state.write_locked else "存档写入失败")
		var w := clampf(msg.length() * 23. + 52., 418., size.x - 80.)
		var p := Vector2(mid.x, size.y-75 if run.page!="" else size.y-230)
		if run.page=="" and (run.ride or run.vehicles.mounted):
			# Leave the boss move and damage reduction readable during mounted combat.
			p.y = 246. if run.duel.kind>=0 else 155.
		_box(Rect2(p-Vector2(w*.5,25),Vector2(w,50)),INK,18)
		_center(p,msg,20 if w > 520. else 21,GOLD,w - 28.)
