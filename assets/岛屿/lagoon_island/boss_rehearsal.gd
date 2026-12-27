extends "boss_director.gd"
## OP-only rehearsal. Predicted contacts never enter real damage or reward paths.
const MOVES := {
	"charge": ["B1–3   刨土连冲", "起滚留刺 · 引它撞墙"],
	"spike": ["B3       引撞毒刺", "预置一刺 · 练习侧移"],
	"wall": ["B3       引撞岩壁", "近壁起点 · 卡头蹬腿"],
	"ball": ["B4–6   疯狂弹球", "留刺开场 · 混合撞击"],
	"bare": ["B5–6   空场弹球", "无预置刺 · 落地留刺"],
	"side": ["K1       横行霸道", "六足收紧 · 横向冲过"],
	"gun": ["K2       海鲜炮台", "直线三连发 · 横移躲避"],
	"meteor": ["K3–4   蟹壳陨石", "落影追人 · 落地前变红"],
	"seal": ["C1–3   借海落印", "三环同落 · 站进环间"],
	"cut": ["K5       潮汐剪刀", "合钳 · 贴地水刃"],
	"leap": ["K6       跃身砸落", "远距起跳 · 起跳即锁"],
	"hops": ["K7       连环蹦砸", "三连跳 · 落影追人"],
	"rise": ["T1–3   破水登岸", "跃起 · 回落 · 横行"],
	"ebb": ["T4       天亮归海", "无害退场 · 没顶回收"],
	"sea": ["T1–2   远海引潮", "用印来源 · 船侧无岸"],
	"pool": ["K3–4   远海陨石", "浪窝受困 · 无沙"],
}
var original_view := false
var previous_light := -1.
var contacts := 0.
var monitor: ColorRect
var wide := false


static func choices(crab: bool) -> Array:
	var rows := []
	for id: String in MOVES:
		if is_crab(id) == crab:
			rows.append([MOVES[id][0], MOVES[id][1], "op_play_"+id])
	rows.append(["返回", "双 Boss 演出", "op_studio"])
	return rows


static func is_crab(id: String) -> bool:
	return id not in ["charge","spike","wall","ball","bare"]


func setup(host, id: String) -> void:
	run = host
	duel = run.duel
	move_id = id
	wide = id in ["meteor","rise","pool","sea","seal","leap"]
	original_view = run.controls.third
	previous_light = run.map.voyage.preview
	if duel.kind == 0:
		arena = run.summit
	restart()


func restart() -> void:
	stop_impact()
	if take and not finished:
		record("取消", "重播")
	if cues:
		cues.hide()
		cues.queue_free()
	take += 1
	segment = 0
	finished = false
	half = move_id in ["ball","bare","seal","cut","hops"]
	pending = false
	contacts = 0.
	seen.clear()
	elapsed = 0.
	trace_clock = 0.
	status = "仅预测 · 不扣血"
	run.map.voyage.preview = 650. if move_id == "rise" else 16.
	duel.hp = duel.VITALITY[duel.kind] * (.5 if half else 1.)
	duel.lock = Vector3.ZERO
	duel.grace = 0.
	duel.lurch = 0.
	duel.cooldown = 0.
	run.burst = 0.
	run.recharge = 0.
	duel.ring.hide()
	duel.actor.show()
	duel.actor.transform = Transform3D.IDENTITY
	duel.flash = 0.
	duel.reload = 0.
	duel.strike_mark = 0.
	cues = Signals.new()
	add_child(cues)
	cues.setup(run)
	if duel.kind == 1 and player:
		player.release()
	player = General.new() if duel.kind == 1 else Badger.new()
	player.start(self,move_id)


func close() -> void:
	stop_impact()
	if duel.kind == 1 and player:
		player.release()
	record("取消","离场")
	run.controls.third = original_view
	run.map.voyage.preview = previous_light
	if monitor:
		monitor.hide()
	hide()


func predict(tag: String, at: Vector3, once := true, wave := 0) -> void:
	var key := "%d/%s/%d" % [segment,tag,wave]
	if once and seen.has(key):
		return
	seen[key] = true
	var dodge: bool = duel.grace > 0. or run.burst > 0.
	status = ("闪避 · " if dodge else "预计命中 · ") + tag
	record("闪避" if dodge else "预计命中",tag,at,wave)


func counter(point: Vector3) -> void:
	status = "反击命中" if duel.phase == duel.Phase.OPEN else "命中 · 减伤"
	record("试击",status,point)
	run.sound.play_at("crit" if duel.phase==duel.Phase.OPEN else ("badger" if duel.kind==0 else "crab"),point)
	run.art.splash(cues,point,"ffca54",2.1)
	duel.flash = .16


func cross_half() -> void:
	if half or finished or pending or duel.phase in [duel.Phase.ARRIVAL,duel.Phase.DEFEATED]:
		return
	pending = true
	duel.hp = duel.VITALITY[duel.kind]*.5
	status = "跨半血 · 本段后转场"
	record("半血","排队")


func finish() -> void:
	if pending:
		half = true
		pending = false
		player.transition()
		return
	finished = true
	stage(duel.Phase.RECOVER,1.35,"本轮结束" if looping else "等待重播")


func input(k: int) -> bool:
	match k:
		KEY_J: restart()
		KEY_L:
			looping = not looping
			if finished and not looping:
				duel.text = "等待重播"
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			var ids := MOVES.keys()
			var i := posmod(ids.find(move_id) + (1 if k==KEY_BRACKETRIGHT else -1),ids.size())
			run.op.apply("op_play_"+ids[i])
		KEY_SEMICOLON: cross_half()
		KEY_BACKSLASH:
			if duel.kind == 0:
				player.clear_spikes()
			else:
				player.dawn()
		KEY_BACKSPACE:
			if not finished and duel.phase!=duel.Phase.DEFEATED:
				pending = false
				player.defeat()
		KEY_MINUS: _filter()
		KEY_ESCAPE:
			var page := "op_general" if duel.kind else "op_badger"
			var row := MOVES.keys().find(move_id) - (MOVES.keys().find("side") if duel.kind else 0)
			run._finish()
			run.travel(0)
			run.menu(page,row)
		_: return false
	return true


func _filter() -> void:
	if monitor:
		monitor.visible = not monitor.visible
		return
	var layer := CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	monitor = ColorRect.new()
	layer.add_child(monitor)
	monitor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	monitor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("boss_review.gdshader")
	monitor.material = mat


func tick(dt: float) -> void:
	if run.busy():
		return
	elapsed += dt
	trace_clock -= dt
	if trace_clock<=0. and not finished and duel.phase==duel.Phase.STRIKE:
		trace_clock = .2
		record("轨迹",duel.text)
	duel.clock += dt
	contacts = maxf(0.,contacts-dt)
	cues.tick(dt)
	if finished:
		if looping and duel.clock >= duel.span:
			restart()
		return
	if duel.kind==1:
		player.tick_rain(dt)
		player.tick_ghost(dt)
	player.step(dt,clampf(duel.clock/duel.span,0.,1.))
	var pos: Vector3 = duel.actor.position
	duel.fill.position = pos+Vector3.UP*2.8-duel.actor.basis.z*1.8
	duel.fill.light_energy = (1.65+duel.flash*11.) if duel.actor.visible else 0.
	if duel.phase in [duel.Phase.TRACK,duel.Phase.TELL,duel.Phase.RECOVER] and contacts<=0. and not finished:
		if in_disc(pos,1.28 if duel.kind==0 else 1.84,run.body.position):
			predict("贴身",pos,false)
			contacts = duel.BODY_CONTACT_CD
