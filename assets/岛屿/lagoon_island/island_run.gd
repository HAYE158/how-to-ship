extends Node3D
## The public solo route. In this scene the local game is the sole authority.
const Features := preload("island_features.gd")
const State := preload("island_state.gd")
const Art := preload("island_art.gd")
const Duel := preload("island_encounter.gd")
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const HUD := preload("island_hud.gd")
const Items := Art.Items
const Camp := State.Camp
const FIRE := Vector3(40.5,1.85,-7)
const HOME := Vector3(41.6,1.97,-3.5)
const BUNNY := Vector3(37.75,1.51,-6.28)
const HUT := Vector3(30.3,1.47,-15.5)
const FORGE := HUT
const PIER := Vector3(33.7,1.22,13.68)
const SEATS := [Vector3(37,1.47,-10.6),Vector3(43.6,1.55,-11),Vector3(45,1.65,-5),Vector3(37,1.4,-3.8)]
const SHOP_SEAT := 3
const TRIPS := ["篝火营地","兔子教练","木舟栈桥","山巅平台","落潮沙滩","瀑布洞口","西岸潮池","沉船海岸","小屋地基","林间树径","北坡观景台"]
const POSES := [
	[HOME,Vector3(41.42,2.64,-6.14)],
	[Vector3(37.75,1.67,-4.02),BUNNY+Vector3.UP*.94],
	[PIER+Vector3.UP*.08,Vector3(32.2,.06,18.9)],
	[Vector3(-21.9,23.61,-30.4),Duel.MOUNTAIN+Vector3.UP],
	[Vector3(38.6,1.16,-1.32),Duel.BEACH+Vector3.UP*.68],
	[Vector3(-26.9,10.38,-9),Vector3(-30,10.3,-23)],
	[Vector3(-113,1.45,3.65),Vector3(-118.6,.58,.68)],
	[Vector3(59.2,.47,59.45),Vector3(68,1.84,59.45)],
	[Vector3(32.22,1.68,-12.48),HUT+Vector3.UP],
	[Vector3(31.87,2.93,-28.57),Vector3(29.6,4.05,-28.7)],
	[Vector3(-32.35,33.28,-43.97),Vector3(-113.,8.,-3.2)]]
var state := State.new()
var data := state.data
var art := Art.new()
var duel := Duel.new()
var map
var life
var skiff
var cam: Camera3D
var body: CharacterBody3D
var hud: HUD
var guide: Node3D
var bear: Node3D
var lodge: Node3D
var copter: Node3D
var key_model: Node3D
var token: Node3D
var board: Node3D

var rod: MeshInstance3D
var line: MeshInstance3D
var bobber: Node3D
var bag := preload("shore_pack.gd").new()
var angling := preload("island_angling.gd").new()
var claw := preload("island_claw.gd").new()
var camp := preload("island_camp.gd").new()
var food := preload("food_effects.gd").new()
var lore := preload("island_lore.gd").new()
var speech := ""
var speech_left := 0.
var _opening_said := false
var _smith_note := ""
var _guide_note := ""
var fauna := preload("island_fauna.gd").new()
var feedback := preload("damage_feedback.gd").new()
var tides := preload("island_tides.gd").new()
var dash_dir := Vector3.ZERO
var seat_cam := Vector3.ZERO
var moored := false
var deck_forward := Vector3.ZERO
var sidearm := preload("island_sidearm.gd").new()
var last_strike := 0.
var sound := preload("island_sound.gd").new()
var effects := preload("island_effects.gd").new()
var rotor_sound: AudioStreamPlayer3D
var hover_wait := 0.
var ragdoll: Node3D
var focus := preload("island_focus.gd").new()
var cooldown_hint := 0.
var tide_ready := 0.
var volley := preload("island_volley.gd").new()
signal island_event(kind: StringName, payload: Dictionary)
var cut := -1.
var revival := 0.
var water := preload("island_water.gd").new()
# Read/write compatibility for the original OP probes. This is kick stamina now.
var breath: float:
	get: return water.stamina
	set(value): water.stamina = clampf(value,0.,water.FULL)
const REPAIR_DELAY := 8.
const REPAIR_RATE := 2.
var repair_wait := REPAIR_DELAY
var repairing := false
var elapsed := 0.
var total := 0.
var note := ""
var duration := 0.
var prompt := ""
var goal := ""
var destination := Vector3.ZERO
var page := ""
var map_teleport_override := -1
var title := ""
var subtitle := ""
var choices: Array = []
var index := 0
var stand_origin := Vector3.ZERO
var rest := -1:
	set(value):
		if value==rest:
			return
		if value>=0:
			stand_origin = body.position
			var seat: Vector3 = SEATS[value]
			var toward := (FIRE-seat).slide(Vector3.UP).normalized()
			var offset := .84 if value==SHOP_SEAT else .34
			body.position = seat+toward*.055+Vector3.UP.cross(toward)*offset+Vector3.UP*.095
			body.avatar.rotation.y = atan2(-toward.x,-toward.z)
			body.velocity = Vector3.ZERO
			body._update_locomotion_animation(0.)
			body._rowing_pose.reset_stroke()
			fists.cancel()
		elif rest>=0:
			body.position = stand_origin
		body._rowing_pose.active = value>=0
		body.reset_physics_interpolation()
		rest = value
var ride := false:
	set(value):
		ride = value
		water.beached = false
		water.reset_board()
		if board:
			board.visible = value
			board.rotation.z = 0.
var vehicles := preload("island_vehicles.gd").new()
var fists := preload("island_fists.gd").new()
var receipt_clock := 0.
var burst := 0.
var recharge := 0.
var test := false
var tones := {}
var audio_player := AudioStreamPlayer.new()
var controls := preload("island_controls.gd").new()
var op := preload("island_op.gd").new()
var save_root_dir := State.Store.WORLDS_DIR
var save_index_file := State.Store.INDEX_FILE
var save_slot_focus := 1
var save_confirm_action := ""
var summit := preload("boss_summit.gd").new()
var _autosave_clock := 0.0
var _ray_query := PhysicsRayQueryParameters3D.new()
var _ray_exclude: Array[RID] = []


func setup(scene) -> void:
	map = scene
	add_child(summit)
	summit.build(map.get_node("Island"))
	_pier_posts()
	water.run = self
	focus.run = self
	life = map.ecology
	skiff = map.voyage.fishing
	skiff.boat.hull_changed.connect(_hull_changed)
	cam = map.camera
	body = map.walker
	test = map.has_meta("demo_check")
	if test:
		var path := "user://staging_v9.json" if map.has_meta("staging") else "user://island_check_v1.json"
		if not map.has_meta("resume_test"):
			for suffix in ["", ".previous", ".pending"]:
				if FileAccess.file_exists(path + suffix):
					DirAccess.remove_absolute(path + suffix)
		state.load_save(path)
	elif OS.get_cmdline_user_args().has("--fresh") or OS.get_cmdline_user_args().has("--op"):
		state.load_save("")
	else:
		var active_slot := State.Store.load_active_slot(save_index_file)
		state.load_slot(active_slot, save_root_dir)
	total = data.seconds
	guide = art.guide(self,BUNNY)
	bear = art.smith(self,FORGE)
	bear.rotation.y = 2.74
	bear.visible = true
	lodge = Art.CABIN.instantiate()
	add_child(lodge)
	lodge.position = HUT
	lodge.rotation.y = PI*.67
	lodge.visible = state.level()==1
	lodge.collision_layer = state.level()
	key_model = art.anchor(self)
	var key := art.item(key_model,Items.Id.CAMP_KEY,.135)
	key.rotation = Vector3(PI*.5,0,.51)
	key_model.position = Duel.MOUNTAIN+Vector3.UP*.77
	art.circle(key_model,Vector3(0,-.69,0),.58,"ffca54")
	key_model.visible = data.key==State.Key.GROUND
	token = art.anchor(self,state.proof_position)
	art.shape(token,Vector3.ZERO,Vector3(.68,.68,.17),"ffca54",3).rotation.x=PI*.5
	art.shape(token,Vector3(0,0,0),Vector3(.44,.44,.25),"e45424")
	art.circle(token,Vector3(0,-.43,0),.52,"fff7c1")
	token.visible = data.receipt
	board = preload("res://assets/冲浪板/surfboard.tscn").instantiate()
	add_child(board)
	board.hide()
	vehicles.setup(self)
	fists.setup(self)
	rod = skiff._pole(.026,Color("ae713c"))
	line = skiff._pole(.006,Color("fff9df"))
	bobber = art.anchor(self)
	art.shape(bobber,Vector3.ZERO,Vector3(.14,.34,.14),"ffca54")
	art.shape(bobber,Vector3(0,.12,0),Vector3(.134,.17,.134),"ec5624")
	_end_cast()
	add_child(sound)
	effects.run = self
	add_child(effects)
	add_child(duel)
	add_child(audio_player)
	audio_player.volume_db = -13
	var layer := CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	hud = HUD.new()
	hud.run = self
	state.income.connect(hud.animate_income)
	layer.add_child(hud)
	sidearm.setup(self)
	add_child(controls)
	controls.setup(self)
	add_child(bag)
	bag.setup(self,layer)
	add_child(claw)
	claw.setup(self)
	add_child(angling)
	angling.setup(self)
	add_child(camp)
	camp.setup(self)
	add_child(lore)
	lore.setup(self)
	map.voyage.book.on_unlocked = func(idx: int) -> void:
		if idx < 2:
			state.add_lore("voyage_%d" % idx)
			state.commit()
			map.voyage.book.sync_owned(state.lore)
			if idx == 1:
				tone(710, 0.16)
				notice("抵达北坡观景台 · 收录《北岭望海图》（关闭后按 Tab 眺望）", 3.0)
	add_child(tides)
	tides.setup(self)
	add_child(fauna)
	add_child(food)
	food.setup(self)
	add_child(feedback)
	feedback.setup(self)
	fauna.setup(self)
	fauna.player_killed_rabbit.connect(record_rabbit_kill)
	op.setup(self)
	if OS.get_cmdline_user_args().has("--op"):
		op.enable()
	bag.settled.connect(func(id: int,n: int): island_event.emit(&"sale",{"id":id,"gain":n}))
	_apply_loaded_state(not test, true)
	if op.active:
		if OS.get_cmdline_user_args().has("--combat-lab"):
			menu("op_grp_combat")
		elif OS.get_cmdline_user_args().has("--danger-lab"):
			menu("op_grp_danger")
		elif OS.get_cmdline_user_args().has("--grill-lab"):
			op.apply("op_free_grill")
		elif OS.get_cmdline_user_args().has("--heat-lab"):
			op.apply("op_heat")
		elif OS.get_cmdline_user_args().has("--water-lab"):
			op.apply("op_water")
		elif OS.get_cmdline_user_args().has("--claw-lab"):
			op.apply("op_claw")
		else:
			menu("op_studio" if OS.get_cmdline_user_args().has("--boss-lab") else "op")


func tone(frequency: int, seconds := .19) -> void:
	# Accelerated logic tests have no playback device or real-time mixer.
	if DisplayServer.get_name()=="headless":
		return
	var id := Vector2i(frequency,roundi(seconds*100))
	if not tones.has(id):
		var sound := AudioStreamWAV.new()
		sound.format = AudioStreamWAV.FORMAT_16_BITS
		sound.mix_rate = 22050
		var n := int(22050*seconds)
		var bytes := PackedByteArray()
		bytes.resize(n*2)
		for i in n:
			var x := float(i)/n
			var wave := TAU*frequency*seconds*x*(1.-.08*x)
			bytes.encode_s16(2*i,int(22000.*(sin(wave)+.27*sin(2.014*wave))*smoothstep(0.,.04,x)*pow(1.-x,2.)))
		sound.data = bytes
		tones[id] = sound
	audio_player.stream = tones[id]
	audio_player.play()


func notice(msg: String, delay := 2.) -> void:
	note = msg
	duration = delay


func busy() -> bool:
	return page!="" or revival>0. or rest>=0 or bag.panel.visible


func drag_scale() -> float:
	if duel.kind==1:
		var director = duel.preview if duel.preview else duel.combat
		if director and not director.finished and director.player and director.player.mode=="lift":
			return 1. if director.player.water_move else .4
	return 1.


func pace() -> float:
	return (10. if ride else (7.75 if state.sprint_enabled and Input.is_action_pressed("sprint") else 3.85))*drag_scale()


func move_velocity(dir: Vector3) -> Vector3:
	if fauna.stun>0.:
		return fauna.slide_dir*5.4*smoothstep(.45,.8,fauna.stun)
	if burst>0.:
		return dash_dir*12.4
	if body.swimming:
		return dir*(1.95 if water.stamina<water.KICK_COST else 3.85)*drag_scale()
	if vehicles.mounted:
		if not body.is_on_floor():
			return body.velocity*Vector3(1,0,1)
		return dir*(13. if vehicles.boosting else 6.)
	return dir*pace()


func ray(a: Vector3,b: Vector3,layers := 1) -> Dictionary:
	if _ray_exclude.is_empty():
		_ray_exclude.append(body.get_rid())
		_ray_query.exclude = _ray_exclude
	_ray_query.from = a
	_ray_query.to = b
	_ray_query.collision_mask = layers
	return get_world_3d().direct_space_state.intersect_ray(_ray_query)


func in_sight(p: Vector3,reach: float,tolerance: float) -> bool:
	if not controls.reachable(p,reach):
		return false
	var delta := p-cam.position
	if delta.dot(-cam.basis.z)<.04:
		return false
	if delta.cross(cam.basis.z).length()>tolerance:
		return false
	var hit := ray(cam.position,p)
	return hit.is_empty() or hit.position.distance_squared_to(p)<.32*.32


func safe_ground(distance := 1.22, dry := false) -> Vector3:
	if skiff.mode==1 and not skiff.boat.sunk:
		var fwd := -cam.basis.z.slide(Vector3.UP).normalized()
		return skiff.boat.clamp_deck_point(body.position + fwd * minf(distance, 1.15), 0.10)
	var f := -cam.basis.z.slide(Vector3.UP).normalized()
	for scale in [1.,.73,.49,.16,0.]:
		var p: Vector3 = body.position+f*distance*scale
		var hit := ray(p+Vector3.UP*1.46,p-Vector3.UP*2.4)
		if dry and hit and hit.position.y<angling.water_level(hit.position):
			continue
		if hit and hit.position.y>-.12 and hit.normal.y>.58 and ray(body.position+Vector3.UP*1.23,hit.position+Vector3.UP*.23).is_empty():
			return hit.position+Vector3.UP*.04
	return Vector3.INF


# Each caller resolves its own dodge, invulnerability and audio before/after this transition.
func lose_health(amount: float, source: StringName, direction := Vector3.ZERO) -> void:
	var before: float = life.health
	if vehicles.boosting and source not in [&"thorn_poison",&"food",&"drowning",&"hunger"]:
		amount *= .5
	var after := maxf(0.,before-amount)
	if after>=before or revival>0.:
		return
	life.hurt()
	life.health = after
	island_event.emit(&"health_lost",{"before":before,"after":after,"source":source,"direction":direction})


func damage(amount: float, push := Vector3.ZERO, source: StringName = &"impact") -> void:
	if revival>0. or burst>0. or page=="end" or (duel.kind>=0 and duel.phase==Duel.Phase.DEFEATED):
		return
	repair_wait = REPAIR_DELAY
	lose_health(amount,source,push)
	cooldown_hint = .38
	sound.play_at("player",body.position+Vector3.UP)
	if life.health<=0.:
		die(push)


func talk(words: String, secs := 4.2) -> void:
	speech = words
	speech_left = secs


func record_rabbit_kill() -> void:
	data.rabbits += 1
	state.commit()


func guide_status_line() -> String:
	if not data.pole:
		return "火边那根木杆免费借你。丢了可要扣操行分。"
	elif data.key and not state.level():
		return "钥匙拿稳。回火边或地基核验，宿舍马上空投。"
	elif state.level():
		return "船给你留着。去海口做深海加试，别把船弄沉。" if state.crab_services() else "夜里盯紧湖面——或者买张潮汐之印把考官钓上来。"
	elif state.crab_won:
		return "考官认可你了。建完宿舍就能找铁匠，去外海加试。"
	elif data.melee>=0:
		return "山顶那只蜜獾抢了科目印章。去拿回来，补考免费。"
	return "驾校学费自筹，烤肉抛我或直接点交付结账。"


func chat() -> void:
	if data.rabbits >= Camp.RABBIT_QUEST_TARGET and not data.gift:
		data.gift = true
		state.credit(30)
		talk("行，这十只蹭考的野兔清干净了。绩效给你，+30 点。")
	else:
		talk(guide_status_line())


func open_guide() -> void:
	chat()
	_guide_note = speech
	speech_left = 0.0
	menu("guide")


func guide_sellable_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in life.slots.size():
		var id: int = life.slots[i]
		var gain: int = bag.value(id,bag.heat_at(i))
		if id > 0 and gain > 0:
			out.append({"slot": i, "id": id, "gain": gain, "label": "%s（格 %d）" % [bag.Heat.label(id,bag.heat_at(i)), i + 1], "feast": Items.is_feast(id)})
	if bag.overflow > 0:
		var ogain: int = bag.value(bag.overflow,bag.heat_at(-1))
		if ogain > 0:
			out.append({"slot": -1, "id": bag.overflow, "gain": ogain, "label": "%s（临时手持）" % bag.held_label(), "feast": Items.is_feast(bag.overflow)})
	return out


func deliver_guide_slot(slot_idx: int) -> bool:
	var id := 0
	if slot_idx == -1:
		id = bag.overflow
	elif slot_idx >= 0 and slot_idx < life.slots.size():
		id = life.slots[slot_idx]
	if id<=0:
		return false
	var gain: int = bag.value(id,bag.heat_at(slot_idx))
	if gain <= 0:
		return false
	var sold_name := bag.Heat.label(id,bag.heat_at(slot_idx))
	var is_feast_item: bool = Items.is_feast(id)
	bag.meal_needs.erase(str(slot_idx))
	bag.heat.erase(str(slot_idx))
	if slot_idx == -1:
		bag.overflow = 0
		if life.selected < 0:
			life.equip(-1)
	else:
		life.slots[slot_idx] = 0
		if life.selected == slot_idx:
			life.equip(-1)
	state.credit(gain)
	var msg := ""
	if is_feast_item and camp != null and camp.cooking != null:
		msg = camp.cooking.next_guide_feast_quote()
	else:
		msg = "收到了「%s」，+%d 点。" % [sold_name, gain]
	_guide_note = msg
	speech = msg
	speech_left = 0.0
	bag.settled.emit(id, gain)
	bag.sync(true)
	tone(912, 0.34)
	notice("交付 %s · +%d 点" % [sold_name, gain], 2.2)
	if page == "guide_deliver":
		menu("guide_deliver", clampi(index, 0, maxi(0, guide_sellable_entries().size())))
	return true


func deliver_guide_all() -> int:
	var entries := guide_sellable_entries()
	if entries.is_empty():
		return 0
	var total_gain := 0
	var any_feast := false
	var sold_events: Array[Array] = []
	for e: Dictionary in entries:
		var s: int = int(e.slot)
		var id: int = int(e.id)
		var gain: int = int(e.gain)
		bag.meal_needs.erase(str(s))
		bag.heat.erase(str(s))
		if s == -1:
			bag.overflow = 0
		else:
			life.slots[s] = 0
			if life.selected == s:
				life.equip(-1)
		total_gain += gain
		if bool(e.feast):
			any_feast = true
		sold_events.append([id, gain])
	state.credit(total_gain)
	var msg := ""
	if any_feast and camp != null and camp.cooking != null:
		msg = camp.cooking.next_guide_feast_quote()
	else:
		msg = "一次结清 %d 件，共 +%d 点。" % [sold_events.size(), total_gain]
	_guide_note = msg
	speech = msg
	speech_left = 0.0
	for pair: Array in sold_events:
		bag.settled.emit(int(pair[0]), int(pair[1]))
	bag.sync(true)
	tone(912, 0.34)
	notice("交付全部 %d 件 · +%d 点" % [sold_events.size(), total_gain], 2.4)
	if page == "guide_deliver":
		menu("guide_deliver", 0)
	return total_gain


func floor_at(pos: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(pos+Vector3.UP*3.1,pos-Vector3.UP*5.)
	q.exclude = [body.get_rid()]
	var result := get_world_3d().direct_space_state.intersect_ray(q)
	return result.get("position",pos).y


func teleport_enabled() -> bool:
	if op != null and op.active:
		return true
	if test and map_teleport_override >= 0:
		return map_teleport_override == 1
	return Features.map_teleport_allowed(OS.is_debug_build())


func _teleport(dest: int) -> bool:
	if not teleport_enabled():
		notice("正式试玩已禁用主动传送，请步行或驾舟前往", 2.0)
		return false
	if dest < 0 or dest >= POSES.size():
		return false
	travel(dest)
	return true


func travel(dest: int) -> void:
	claw.clear()
	if skiff.mode!=0:
		skiff.leave(not skiff.boat.sunk)
	map.voyage._end_focus()
	_close()
	_end_cast()
	if angling:
		angling.reset()
	bag.throwing = -1.
	speech_left = 0.
	moored = false
	camp.focus = {}
	fauna.selected = {}
	angling.selected = {}
	angling.target = {}
	focus.clear()
	rest = -1
	vehicles.clear()
	fists.cancel()
	ride = false
	board.hide()
	body.position = POSES[dest][0]
	body.velocity = Vector3.ZERO
	cam.position = body.position+Vector3.UP*1.62
	cam.look_at(POSES[dest][1])
	cam.fov = 67.
	life.equip(-1)
	life.hud.show()
	duration = 0.


func _route() -> void:
	var need: int = Camp.SHOP_CATALOG[1].price if data.melee<0 else 0
	if state.level() and not data.rod:
		need = 20
	if op.active and op.last_preset in op.DANGER:
		_goal(op.DANGER[op.last_preset]+"  ·  * 重置",Vector3.ZERO)
		return
	if op.active and op.last_preset in ["op_free_grill","op_gear_grill"]:
		_goal("对准铁网投入 · 对准物品取回",Vector3.ZERO)
		return
	if op.active and op.last_preset in ["op_heat","op_plate"]:
		_goal("篝火续烤  ·  长按 E 一次一档" if op.last_preset=="op_heat" else "水果烧烤大餐  ·  两果一肉",Vector3.ZERO)
		return
	if op.active and op.last_preset=="op_claw":
		_goal("洞湖试钓 · 印 ×%d   蟹钳 ×%d"%[bag.bait.counts[0],bag.claw_serial],Vector3.ZERO)
		return
	if op.active and op.last_preset in ["op_water","op_rescue"] and not skiff.boat.sunk and duel.kind<0:
		var look_key := "Back" if controls.pad else "V"
		var use_key := "A" if controls.pad else "E"
		var kick_key := "右摇杆按下" if controls.pad else "空格"
		if skiff.mode==2:
			_goal("划桨环视  ·  %s 起身"%use_key,Vector3.ZERO)
		elif skiff.mode==1:
			_goal("%s 切视角  ·  %s 掌舵"%[look_key,use_key],Vector3.ZERO)
		elif skiff.is_water_climb(body.position):
			_goal("%s 借力  ·  %s 爬船"%[kick_key,use_key],Vector3.ZERO)
		else:
			_goal("%s 蹬水  ·  游回木舟"%kick_key,skiff.boat.position)
		return
	var sale := bag.value(bag.overflow,bag.heat_at(-1))
	for i in life.slots.size():
		sale += bag.value(life.slots[i],bag.heat_at(i))
	if data.pass:
		_goal("科目一已结业 · 暂未签发船长证",FIRE)
	elif not data.pole:
		_goal("拾取火旁的木杆",camp.pole.position)
	elif not camp.cooking.pending.is_empty():
		_goal("烤架  ·  订单板领回装备",camp.grill_world_pos())
	elif (bag.missing_equipment(Items.Id.ROD) or (data.melee>=0 and bag.missing_equipment(Camp.SHOP_CATALOG[data.melee].item_id))
			or (data.sidearm and bag.missing_equipment(Items.Id.PISTOL))):
		_goal("营地  ·  K 找回随身装备",FIRE)
	elif data.key==State.Key.GROUND:
		_goal("拾取山巅的科目印章",key_model.position)
	elif data.key==State.Key.HELD:
		_goal("回到篝火  ·  核验空投宿舍",FIRE)
	elif state.level() and not data.sidearm:
		_goal("领取屋内的赠礼",HUT)
	elif state.level() and not state.crab_won:
		if tides.stage==tides.Stage.ROAM:
			_goal("钳将军巡岸 · 水上守关蟹",tides.crab.position)
		elif tides.stage in [tides.Stage.WARNING,tides.Stage.SURGE]:
			_goal("湖面怪浪 · 守关蟹正在逼近",tides.start)
		else:
			_goal("夜访湖岸  ·  或用潮汐之印",HUT)
	elif data.points<need and sale>0:
		_goal("抛给兔子教练凑学费  ·  还差 %d 点"%(need-data.points),BUNNY)
	elif data.points<need:
		_goal("浅滩钓蟹虾  ·  还差 %d 点"%(need-data.points),PIER)
	elif data.melee<0:
		_goal("兔子教练旁的枕木  ·  购买装备",SEATS[SHOP_SEAT])
	elif not state.level():
		_goal("山巅平台 · 夺回科目印章（蜜獾）",Duel.MOUNTAIN)
	elif data.boat and skiff.boat.sunk:
		_goal("木舟已沉  ·  回栈桥重召",PIER)
	elif skiff.mode==0:
		_goal("栈桥登舟  ·  驶向外海",PIER)
	elif not _deep():
		_goal("穿过海峡  ·  驶向深水",Vector3(17,0,57))
	else:
		_goal("驶回浅水再出海 · 重试加试",Vector3.ZERO)


func _goal(label: String, dest: Vector3) -> void:
	goal = label
	destination = dest


func _close() -> void:
	if page=="smith":
		hud.smith.dragging = false
	page = ""
	if not test:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func menu(which: String, row := 0) -> void:
	claw.cancel()
	page = which
	index = row
	if not test:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	match which:
		"abilities":
			title = "营地  /  随身技能"
			subtitle = "离开营地后锁定配置。失物可从这里找回。"
			choices = [["加速跑   ·   Shift","已装备   /   无冷却" if state.sprint_enabled else "已卸下","sprint"],
				["快速冲刺   ·   Ctrl","已装备   /   1.48 秒" if data.dash else "已卸下","dash"],
				["找回随身装备","优先找回鱼竿","recall"],
				["问兔子教练","「我算鲁滨逊还是星期五？」","ask_friday"]]
		"smith":
			title = "熊铁匠  /  潮痕"
			var default_smith := "真有学员嫌打完没证？外海可不像考场，拿着防身。" if state.lore.has("canopy_letter") else "哪家驾校要发破甲钳？别问，先拿去防海盗。"
			subtitle = _smith_note if _smith_note != "" else default_smith
			choices = []
			for mod_id in sidearm.Pistol.IDS:
				choices.append([sidearm.Pistol.NAMES[mod_id],"",mod_id])
		"map":
			title = "椰影湾  /  航图"
			subtitle = goal
			choices = []
			for i in TRIPS.size():
				choices.append([TRIPS[i],"%d 米"%roundi(body.position.distance_to(POSES[i][0])),i])
		"end":
			title = "椰影湾  /  科目一结业"
			subtitle = "暂未签发船长证。熊铁匠：『外海的科目二可不算海盗了。』"
			choices = [["本次航程","%02d 分 %02d 秒"%[int(total/60.),int(total)%60],"info"],
				["入篓渔获","%d 份"%data.caught,"info"],["累计收入","%d 点"%data.earned,"info"],
				["倒地回营","%d 次"%data.deaths,"info"],["返回椰影湾","自由探索","home"],["结束航程","保存离开","quit"]]
			index = 4
		"pause":
			title = "椰影湾  /  航行手记"
			subtitle = goal
			var save_tag := "OP 模式已隔离" if op.active else ("槽位 %d · 只读保护" % state.slot_index if state.write_locked else ("临时试玩（--fresh）" if state.path.is_empty() else ("槽位 %d · %s" % [maxi(1, state.slot_index), state.saved_at.right(8) if not state.saved_at.is_empty() else "尚未手动保存"])))
			choices = [
				["继续探索", "", "resume"],
				["立即保存", save_tag, "save_now"],
				["存档管理（3 槽位）", "槽位 %d" % maxi(1, state.slot_index) if not op.active and state.slot_index > 0 else "切换 / 读档 / 新建", "saves"],
				["岛屿航图", "前往地标" if teleport_enabled() else "查看地形与方位", "map"],
				["结束航程", "保存离开", "quit"],
				["反胃画面扭曲", "关闭" if food.reduced else "开启", "food_motion"],
				["减弱受击闪烁", "开启" if feedback.reduced else "关闭", "reduce_flashes"],
			]
		"saves":
			title = "椰影湾  /  存档槽位"
			subtitle = "OP 测试模式已隔离 · 读取正式槽位将退出 OP" if op.active else ("当前：槽位 %d  ·  自动存档 + 手动保存  ·  损坏自动备恢" % maxi(1, state.slot_index))
			choices = []
			for s: Dictionary in State.slot_summaries(save_root_dir):
				var sn: int = int(s.slot)
				var is_cur := not op.active and state.slot_index == sn and not state.path.is_empty()
				var left_lbl := ("★ 槽位 %d（当前）" if is_cur else "槽位 %d") % sn
				var right_lbl := _format_slot_brief(s)
				choices.append([left_lbl, right_lbl, "slot_open_%d" % sn])
			choices.append(["返回手记", "", "pause"])
		"slot_detail":
			var s_info: Dictionary = State.slot_summary(save_slot_focus, save_root_dir)
			var is_active := not op.active and state.slot_index == save_slot_focus and not state.path.is_empty()
			title = "存档槽位 %d%s" % [save_slot_focus, "（当前）" if is_active else ""]
			subtitle = _format_slot_detail(s_info)
			choices = []
			if op.active:
				if not s_info.corrupted and not s_info.future_version:
					var action := "读取此存档" if s_info.occupied else "从空槽位开始"
					choices.append([action, "退出 OP，丢弃测试进度", "slot_load"])
			elif s_info.corrupted or s_info.future_version:
				choices.append(["清空并重置此槽位", "清除损坏/不兼容文件并新建", "slot_ask_reset"])
				choices.append(["删除此槽位文件", "释放为空槽位", "slot_ask_delete"])
			elif not s_info.occupied:
				choices.append(["在此槽位新建存档", "重置并开始全新航程", "slot_new"])
				choices.append(["将当前进度另存到此槽位", "含当前位置、生命、饱食度与木舟", "slot_save_here"])
			else:
				choices.append(["读取此存档", "热重载世界、位置与木舟状态", "slot_load"])
				choices.append(["覆盖保存到此槽位", "写入当前实时进度", "slot_save_here"])
				choices.append(["重置为全新存档", "二次确认 · 清空此槽位重开", "slot_ask_reset"])
				choices.append(["删除此存档", "二次确认 · 删除主档与备份", "slot_ask_delete"])
			choices.append(["返回槽位列表", "", "saves"])
		"slot_confirm":
			var is_del := save_confirm_action == "delete"
			title = ("确认删除 槽位 %d？" if is_del else "确认重置 槽位 %d？") % save_slot_focus
			subtitle = "此操作将清除该槽位的主存档与备份文件，无法撤销。"
			choices = [
				["取消", "返回槽位详情", "slot_detail"],
				["确认删除槽位 %d" % save_slot_focus if is_del else "确认重置并新开槽位 %d" % save_slot_focus, "立即执行", "slot_exec_confirm"],
			]
			index = 0
		"op_studio":
			title = "08   /   双 Boss 演出"
			subtitle = "选招后自动循环，预计命中不扣血  ·  不写入存档"
			choices = [
				["山巅蜜獾", "连冲、毒刺与疯狂弹球", "op_badger"],
				["钳将军", "五种招式与进退场", "op_general"],
				["洞窟蟹钳 · E1", "洞湖钓取与试挥", "op_claw"],
				["返回 OP", "其他测试起点", "op_main"],
			]
		"op_grp_camp":
			title = "OP  /  营地与养成"
			subtitle = "篝火单烤 / 枕木休息 / 小屋空投 / 烤架双单 / 剧情碎片"
			choices = op.camp_choices()
		"op_grp_water":
			title = "OP  /  钓鱼与水域"
			subtitle = "栈桥岸钓与木舟 / 洞湖蟹钳 / 船上环视 / 落水自救"
			choices = op.water_choices()
		"op_grp_boss":
			title = "OP  /  实战 Boss"
			subtitle = "真实扣血与掉落（存档已隔离）· 需演练请去「双 Boss 演出」"
			choices = op.boss_choices()
		"op_grp_combat":
			title = "08   /   战斗调校"
			subtitle = "真实伤害 · 临时进度 · J 重开 · [ ] 换场"
			choices = op.combat_choices()
		"op_grp_danger":
			title = "08   /   岛上威胁"
			subtitle = "真实受击 · 存档隔离 · 小键盘 * 可重置当前情境"
			choices = op.danger_choices()
		"op_grp_tools":
			title = "OP  /  状态与船只工具"
			subtitle = "实时调节不切起点  ·  Esc 返回 OP 主菜单"
			choices = op.tools_choices()
		"op_badger", "op_general":
			title = "08   /   " + ("山巅蜜獾" if which=="op_badger" else "钳将军")
			subtitle = "J 重播   L 循环   [ ] 切招   V 视角   Esc 选招"
			choices = op.Rehearsal.choices(which=="op_general")
		"op":
			title = "OP 测试模式  /  进度隔离"
			subtitle = "仅内存生效，不写入主线存档  ·  小键盘 * 开合"
			choices = op.menu_choices()
		"guide":
			title = "兔子教练  /  驾校接待处"
			var sellables := guide_sellable_entries()
			var total_gain := 0
			for e: Dictionary in sellables:
				total_gain += int(e.gain)
			var quest_tag := "已领 +30 点" if data.gift else ("可领 +30 点" if data.rabbits >= Camp.RABBIT_QUEST_TARGET else "%d / %d" % [data.rabbits, Camp.RABBIT_QUEST_TARGET])
			subtitle = _guide_note if _guide_note != "" else guide_status_line()
			choices = [
				["当前阶段指引", "考场下一步", "guide_hint"],
				["隐藏委托 · 野兔清理", quest_tag, "guide_quest"],
				["闲聊 · 鲁滨逊？", "关于科目一", "guide_friday"],
				["驾校规矩与收购", "钓鱼 / 烤肉 / 订单", "guide_rules"],
				["交付物品", ("可售 %d 件 · +%d 点" % [sellables.size(), total_gain]) if not sellables.is_empty() else "暂无可售物", "guide_deliver"],
				["离开", "Esc / 右键", "resume"],
			]
		"guide_deliver":
			title = "兔子教练  /  物品交付"
			var deliver_list := guide_sellable_entries()
			var sum_gain := 0
			choices = []
			for e: Dictionary in deliver_list:
				sum_gain += int(e.gain)
				var price_txt := ("+%d 点 · 原价" if bool(e.feast) else "+%d 点") % int(e.gain)
				choices.append([str(e.label), price_txt, "guide_sell_%d" % int(e.slot)])
			if deliver_list.is_empty():
				choices.append(["背包里暂无可交付物品", "去钓鱼 / 采果 / 烤制", "info"])
			elif deliver_list.size() >= 2:
				choices.append(["一键交付全部可售物", "%d 件 · 共 +%d 点" % [deliver_list.size(), sum_gain], "guide_sell_all"])
			choices.append(["返回聊天", "Esc / 右键", "guide"])
			subtitle = _guide_note if _guide_note != "" else "点选食材、渔获或大餐结账（工具武器不在此列表）"
		"grill":
			title = "一级烤架  /  外卖订单"
			subtitle = camp.cooking.menu_subtitle()
			choices = camp.cooking.menu_choices()


func _format_slot_brief(s: Dictionary) -> String:
	if s.corrupted:
		return "存档损坏 · 需重置"
	if s.future_version:
		return "更高版本 v%d · 只读" % int(s.schema_version)
	if not s.occupied:
		return "空存档位 · 点击新建"
	var secs: int = int(s.seconds)
	var tag := "营地%d级 · %d点 · %02d:%02d" % [int(s.camp_level), int(s.points), int(secs / 60.0), secs % 60]
	if s.pass:
		tag += " · 通关"
	elif s.boat:
		tag += " · 船沉" if s.boat_sunk else " · 有舟"
	if s.using_backup:
		tag += " · 备份"
	elif s.migrated:
		tag += " · 旧档迁移"
	return tag


func _format_slot_detail(s: Dictionary) -> String:
	if s.corrupted:
		return "主档与备份均无法读取，已禁止自动覆盖以防丢失数据。"
	if s.future_version:
		return "存档版本 v%d 高于当前支持版本 v%d，拒绝覆盖写入。" % [int(s.schema_version), State.SCHEMA_VERSION]
	if not s.occupied:
		return "空槽位 · 可新建独立航程，或将当前进度另存至此。"
	var secs: int = int(s.seconds)
	var when_str: String = str(s.saved_at) if not str(s.saved_at).is_empty() else "旧版迁移"
	var status_note := "（已从备份恢复）" if s.using_backup else ("（待迁移旧档）" if s.migrated else "")
	return "营地 %d 级 · %d 点 · 航程 %02d分%02d秒 · 保存 %s %s" % [int(s.camp_level), int(s.points), int(secs / 60.0), secs % 60, when_str, status_note]


func can_save_live_pose() -> bool:
	return duel.kind < 0 and revival <= 0.0 and life.health > 0.0 and cut < 0.0 and not ride and tides.stage not in [tides.Stage.WARNING, tides.Stage.SURGE]


func capture_live_state() -> void:
	fauna.elites.sync()
	state.world_time = map.trails.time
	state.boat_hull = skiff.boat.hull
	state.boat_sunk = skiff.boat.sunk
	if camp != null and camp.cooking != null:
		camp.cooking.sync_to_state(false)
	bag.sync(false)
	if revival <= 0.0 and life.health > 0.0:
		state.player_health = clampf(life.health, 1.0, 100.0)
		state.player_hunger = clampf(life.hunger, 0.0, 100.0)
	if not can_save_live_pose():
		return
	if data.boat and not skiff.boat.sunk:
		state.has_boat_pose = true
		state.boat_pos = skiff.boat.global_position
		state.boat_yaw = skiff.boat.rotation.y
	if skiff.mode in [1, 2] and data.boat and not skiff.boat.sunk:
		state.has_live_pose = true
		state.player_on_boat = true
		state.player_pos = skiff.boat.boarding.global_position if skiff.mode == 2 else body.position
		state.player_yaw = cam.rotation.y
	elif skiff.mode == 0 and body.position.y >= 0.02 and not body.swimming:
		var ground_ok := true
		if is_inside_tree() and get_world_3d() != null:
			ground_ok = floor_at(body.position) >= -0.15
		if ground_ok:
			state.has_live_pose = true
			state.player_on_boat = false
			state.player_pos = body.position
			state.player_yaw = cam.rotation.y


func _clear_transient_runtime() -> void:
	claw.clear()
	if duel.kind >= 0:
		duel.clear()
	tides._finish()
	angling.reset()
	for fish in angling.creatures.duplicate():
		angling._remove(fish)
	bag.throwing = -1.0
	rest = -1
	vehicles.clear()
	fists.cancel()
	ride = false
	board.hide()
	water.reset()
	fauna.clear_status()
	if camp != null:
		camp.hold = -1.0
		camp.roasting = 0
	focus.clear()
	if cut >= 0.0:
		if rotor_sound:
			rotor_sound.queue_free()
			rotor_sound = null
		if is_instance_valid(copter):
			copter.queue_free()
			copter = null
		for rope in camp.ropes:
			if is_instance_valid(rope):
				rope.queue_free()
		camp.ropes.clear()
		cut = -1.0
	if revival > 0.0:
		revival = 0.0
		if is_instance_valid(ragdoll):
			ragdoll.finish()
			ragdoll = null
	fauna.reset_pursuit()
	if skiff.mode != 0:
		skiff.leave(false)


func _apply_loaded_state(notify_status := true, is_boot := false) -> void:
	volley.clear()
	tide_ready = 0.
	hud.reset_balance()
	vehicles.remind = false
	vehicles.exhausted = false
	vehicles.next_hit = 0.
	if not is_boot:
		_clear_transient_runtime()
	repair_wait = REPAIR_DELAY
	repairing = false
	_opening_said = false
	_smith_note = ""
	_guide_note = ""
	water.reset()
	total = data.seconds
	map.trails.restore_clock(state)
	skiff.caught_day = state.moonfin_day
	lodge.position = HUT
	lodge.visible = state.level() == 1
	lodge.collision_layer = state.level()
	key_model.visible = data.key == State.Key.GROUND
	token.position = state.proof_position
	token.visible = data.receipt
	if not is_boot:
		bag.reload_from_state(false)
	lore.sync_from_state()
	life.health = state.player_health
	life.hunger = state.player_hunger
	life.restart_regen()
	if data.boat:
		skiff.boat.set_hull_state(state.boat_hull, state.boat_sunk)
		if not state.boat_sunk:
			if state.has_boat_pose and state.boat_pos.is_finite():
				skiff.boat.set_saved_pose(state.boat_pos, state.boat_yaw)
				skiff.last_pos = state.boat_pos
			else:
				skiff.boat.reset()
				skiff.last_pos = skiff.MOOR
	else:
		skiff.boat.set_hull_state(skiff.boat.max_hull, false)
		skiff.boat.reset()
		skiff.last_pos = skiff.MOOR
	travel(0)
	if bag.saved_claw_slot>=0 and not bag.overflow:
		life.equip(bag.saved_claw_slot)
		bag.sync(false)
	if state.has_live_pose:
		if state.player_on_boat and data.boat and not skiff.boat.sunk:
			skiff.board_onto_deck(skiff.boat.boarding.global_position)
			cam.position = body.position + Vector3.UP * 1.62
			cam.rotation = Vector3(0.0, state.player_yaw, 0.0)
		elif state.player_pos.is_finite() and state.player_pos.y >= -0.05 and floor_at(state.player_pos) >= -0.25:
			body.position = state.player_pos
			body.velocity = Vector3.ZERO
			cam.position = body.position + Vector3.UP * 1.62
			cam.rotation = Vector3(0.0, state.player_yaw, 0.0)
	if state.level():
		_wildlife()
	if camp != null and camp.cooking != null:
		camp.cooking.load_from_state()
	food.restore(state.food_effects)
	feedback.reset()
	camp.refresh()
	# Older saves allowed walking and dropping items inside camp furniture.
	if state.level():
		if camp.inside_fixture(body.position,0.):
			body.position = POSES[8][0]+Vector3(.69,0,.79)
			body.velocity = Vector3.ZERO
			cam.position = body.position+Vector3.UP*1.62
		var moved := false
		for drop in bag.drops:
			if camp.inside_fixture(drop.node.position,0.):
				drop.node.position = bag.spaced(POSES[8][0],drop.node)
				moved = true
		if moved:
			bag.sync(false)
	tides._idle_badger()
	# Restoring an out-of-combat position inside the arena is not a new entry.
	tides.wait_for_summit_exit = body.position.distance_to(Duel.MOUNTAIN)<=Duel.SUMMIT_EXIT
	sidearm.reset_mag()
	sidearm.mag = int(state.inventory.get("pistol_mag",sidearm.config.mag_size))
	_route()
	_autosave_clock = 0.0
	if notify_status:
		match state.load_status:
			State.Store.LoadStatus.BACKUP_RECOVERED:
				notice("主存档受损，已自动从备份恢复", 3.2)
			State.Store.LoadStatus.MIGRATED:
				notice("已自动迁移旧存档至槽位 1", 2.8)
			State.Store.LoadStatus.CORRUPTED:
				notice("槽位 %d 存档损坏且无备份，已暂停覆盖（Esc 管理）" % maxi(1, state.slot_index), 4.0)
			State.Store.LoadStatus.FUTURE_VERSION:
				notice("槽位 %d 为更高版本存档，已只读保护（Esc 切槽）" % maxi(1, state.slot_index), 4.0)


func save_now(target_slot := -1) -> bool:
	if op.active:
		notice("OP 测试模式已隔离，禁止覆盖正式存档", 2.4)
		return false
	if not can_save_live_pose():
		notice("战斗或演出期间无法手动保存，请脱离后再试", 2.4)
		return false
	if target_slot <= 0 and state.path.is_empty():
		notice("当前为 --fresh 临时试玩，请到存档管理选择槽位另存", 2.6)
		return false
	if state.write_locked and (target_slot <= 0 or target_slot == state.slot_index):
		notice("当前槽位处于只读保护，请先重置或另存至其他槽位", 2.8)
		return false
	capture_live_state()
	var ok := state.save_to_slot(target_slot, save_root_dir) if target_slot > 0 else state.commit()
	if ok:
		var indexed := target_slot <= 0 or State.Store.save_active_slot(state.slot_index, save_index_file)
		tone(760, 0.18)
		notice("已保存至 槽位 %d  ·  %s" % [maxi(1, state.slot_index), state.saved_at.right(8)], 2.2)
		if not indexed:
			notice("已保存至槽位 %d，但未能更新启动槽位" % state.slot_index, 3.0)
		island_event.emit(&"saved", {"slot": state.slot_index, "revision": state.revision})
	else:
		notice("未能保存，请检查目标槽位的只读状态和磁盘权限", 2.8)
	return ok


func load_save_slot(slot: int) -> bool:
	var target := clampi(slot, 1, State.Store.SLOT_COUNT)
	var was_op: bool = op.active
	op.active = false
	state.load_slot(target, save_root_dir)
	State.Store.save_active_slot(target, save_index_file)
	_apply_loaded_state(true, false)
	_close()
	if state.load_status == State.Store.LoadStatus.OK:
		notice(("已退出 OP 并读取槽位 %d" if was_op else "已读取 槽位 %d") % target, 2.2)
	island_event.emit(&"slot_loaded", {"slot": target, "status": state.load_status})
	return state.load_status in [State.Store.LoadStatus.OK, State.Store.LoadStatus.BACKUP_RECOVERED, State.Store.LoadStatus.MIGRATED, State.Store.LoadStatus.EMPTY]


func new_game_in_slot(slot: int) -> bool:
	if op.active:
		notice("请先读取槽位退出 OP，再新建或重置存档")
		return false
	var target := clampi(slot, 1, State.Store.SLOT_COUNT)
	if not State.delete_slot(target, save_root_dir):
		notice("无法重置槽位，请检查磁盘权限")
		return false
	state.reset_defaults()
	state.slot_index = target
	state.path = State.Store.slot_path(target, save_root_dir)
	State.Store.save_active_slot(target, save_index_file)
	_apply_loaded_state(false, false)
	capture_live_state()
	state.commit()
	_close()
	notice("已在 槽位 %d 开启全新航程" % target, 2.4)
	island_event.emit(&"slot_created", {"slot": target})
	return not state.io_issue


func delete_save_slot(slot: int) -> bool:
	if op.active:
		notice("请先读取槽位退出 OP，再删除存档")
		return false
	var target := clampi(slot, 1, State.Store.SLOT_COUNT)
	var ok := State.delete_slot(target, save_root_dir)
	if ok and state.slot_index == target:
		state.reset_defaults()
		state.slot_index = target
		state.path = State.Store.slot_path(target, save_root_dir)
		_apply_loaded_state(false, false)
	notice("已删除 槽位 %d 存档" % target if ok else "删除槽位 %d 失败" % target, 2.2)
	island_event.emit(&"slot_deleted", {"slot": target, "ok": ok})
	return ok


func choose() -> void:
	var id = choices[index][2]
	tone(622,.13)
	if id is int:
		if page=="map":
			_teleport(id)
		return
	if id is String and id.begins_with("op_"):
		op.apply(id)
		return
	if id is String and id.begins_with("grill_"):
		camp.cooking.apply_menu(id)
		return
	if id is String and id.begins_with("slot_open_"):
		save_slot_focus = int(id.right(1))
		menu("slot_detail")
		return
	if id is String and id.begins_with("guide_sell_"):
		var suffix: String = id.trim_prefix("guide_sell_")
		if suffix == "all":
			deliver_guide_all()
		else:
			deliver_guide_slot(int(suffix))
		return
	match id:
		"guide_hint":
			var line := guide_status_line()
			_guide_note = line
			speech = line
			menu("guide", index)
			return
		"guide_quest":
			if data.rabbits >= Camp.RABBIT_QUEST_TARGET and not data.gift:
				chat()
				_guide_note = speech
				speech_left = 0.0
				state.commit()
			elif data.gift:
				_guide_note = "那十只野兔的绩效已经发你了，别来蹭第二遍。"
				speech = _guide_note
			else:
				_guide_note = "山野里还有 %d 只野兔挡考道，清完来找我领绩效。" % maxi(0, Camp.RABBIT_QUEST_TARGET - data.rabbits)
				speech = _guide_note
			menu("guide", index)
			return
		"guide_friday":
			_guide_note = "……少看闲书。螃蟹跑了，不想变成怪物就赶紧练船。"
			speech = _guide_note
			menu("guide", index)
			return
		"guide_rules":
			_guide_note = "篝火长按单烤；烤架双单交夹单绳 1.5 倍，交付按原价。"
			speech = _guide_note
			menu("guide", index)
			return
		"guide_deliver":
			_guide_note = ""
			menu("guide_deliver")
			return
		"guide":
			menu("guide", 4)
			return
		"resume": _close()
		"reduce_flashes":
			feedback.reduced = not feedback.reduced
			menu("pause",index)
		"food_motion":
			food.reduced = not food.reduced
			food._visuals()
			menu("pause",index)
		"save_now":
			if save_now():
				menu("pause", index)
			return
		"saves", "pause", "slot_detail":
			menu(id)
			return
		"slot_load":
			load_save_slot(save_slot_focus)
			return
		"slot_save_here":
			if save_now(save_slot_focus):
				menu("slot_detail")
			return
		"slot_new":
			new_game_in_slot(save_slot_focus)
			return
		"slot_ask_reset":
			save_confirm_action = "reset"
			menu("slot_confirm")
			return
		"slot_ask_delete":
			save_confirm_action = "delete"
			menu("slot_confirm")
			return
		"slot_exec_confirm":
			if save_confirm_action == "delete":
				delete_save_slot(save_slot_focus)
				menu("saves", save_slot_focus - 1)
			else:
				new_game_in_slot(save_slot_focus)
			return
		"sprint","dash":
			if id=="dash":
				data.dash = not data.dash
			else:
				state.sprint_enabled = not state.sprint_enabled
			menu("abilities",index)
		"recall":
			_close()
			bag.recall()
		"ask_friday":
			_close()
			talk("……少看闲书。螃蟹跑了，不想变成怪物就赶紧练船。", 5.0)
			return
		"charm","plain","trigger","extended":
			if page!="smith" or not state.crab_services() or not data.sidearm or duel.kind>=0 or ride or sidearm.reloading:
				notice("请在脱战、下船并完成换弹后，带手枪来改装。")
				return
			sidearm.set_fitting("plain" if id==sidearm.equipped() else id)
			volley.clear()
			bag.sync(false)
			_smith_note = "已装好%s，当前余弹 %d 发。"%[sidearm.Pistol.NAMES[sidearm.equipped()],sidearm.mag]
			menu("smith",index)
		"home": travel(0)
		"info": return
		"quit":
			if not op.active and not state.path.is_empty() and not state.write_locked:
				capture_live_state()
				state.commit()
			get_tree().quit()
			return
		_: menu(id)
	state.commit()


func _near(at: Vector3, dist: float) -> bool:
	return body.position.distance_to(at)<dist


func _pier_posts() -> void:
	# Seven pairs, aligned with the seven-sided timbers of the baked pier.
	var pier := map.get_node("Island/P_Pier_i_Body") as StaticBody3D
	var post := CylinderShape3D.new()
	post.radius = .20
	post.height = 4.20  # Model spans local Y -3.60 through +0.60.
	for i in 7:
		for side in [-1.,1.]:
			var shape := CollisionShape3D.new()
			shape.name = "Pile%d%s"%[i,"L" if side<0 else "R"]
			shape.shape = post
			shape.position = Vector3(.3+3.*i,-1.50,1.6*side)
			pier.add_child(shape)


func _outer_sea() -> void:
	if not _deep():
		state.shark_seen = false
		return
	if state.shark_seen or not data.boat or data.pass or skiff.mode==0 or skiff.boat.sunk:
		return
	if not state.crab_services():
		state.shark_seen = true
		notice("可自由航行 · 建成一级小屋并战胜钳将军后，再出海挑战三头鲨",3.)
		return
	if duel.kind>=0 or busy() or cut>=0. or angling.phase!=0 or map.voyage.book.visible:
		return
	if tides.manual and tides.stage!=tides.Stage.ABSENT:
		state.shark_seen = true
		return
	_begin(2)


func _deep() -> bool:
	return skiff.boat.position.z>=54. and map.water_zones.depth_at(skiff.boat.position)==WaterZone.Depth.DEEP


func _hull_changed(current: float, _maximum: float, delta: float, _source: String) -> void:
	state.boat_hull = current
	if delta<0.:
		repair_wait = REPAIR_DELAY
		repairing = false


func _repair_boat(dt: float) -> void:
	repairing = false
	var boat: Canoe = skiff.boat
	if not data.boat or boat.sunk or boat.hull>=boat.max_hull:
		return
	if duel.kind>=0 or revival>0. or fauna.poison>0. or food.poisoned() or fauna.stun>0. or fauna.engaged():
		repair_wait = REPAIR_DELAY
		return
	if busy() or map.voyage.book.visible or not boat.visible:
		return
	if absf(boat.position.y-angling.water_level(boat.position))>.8:
		return
	if repair_wait>0.:
		repair_wait = maxf(0.,repair_wait-dt)
		return
	# hull_changed updates the live snapshot. Use the existing save cadence.
	repairing = boat.repair_hull(REPAIR_RATE*dt)>0. and boat.hull<boat.max_hull


func damage_boat(amount: float, source := "") -> bool:
	if not data.boat or skiff.boat.sunk or amount <= 0.0:
		return false
	var boat: Canoe = skiff.boat
	var at: Vector3 = boat.global_position
	var sank: bool = boat.damage_hull(amount, source)
	state.boat_hull = boat.hull
	state.boat_sunk = boat.sunk
	if sank:
		angling.reset()
		skiff.handle_sink(body)
		sound.play_at("break", at + Vector3.UP * 0.4, -2.0, 18.0)
		effects.shake(at, 0.14)
		effects.chunks(at + Vector3.UP * 0.35, Vector3.UP * 0.4, "8e5133", 0.28, 28, 6.2)
		art.splash(self, at, "a9e5e6", 7.5)
		notice("木舟沉没！请游回岸边并在栈桥重新召船", 3.4)
		state.commit()
		island_event.emit(&"boat_sunk", {"source": source})
		return true
	sound.play_at("crack", at + Vector3.UP * 0.35, -3.0, 14.0)
	effects.shake(at, 0.075)
	if boat.is_critical_hull():
		notice("木舟濒沉！剩余 %d / %d" % [ceili(boat.hull), roundi(boat.max_hull)], 2.4)
	else:
		notice("木舟受损 -%d（剩余 %d / %d）" % [roundi(amount), ceili(boat.hull), roundi(boat.max_hull)], 1.8)
	state.commit()
	island_event.emit(&"boat_damaged", {"amount": amount, "hull": boat.hull, "source": source})
	return false


func resummon_boat() -> bool:
	if not data.boat or not skiff.boat.sunk:
		return false
	skiff.boat.restore_hull(true)
	skiff.last_pos = skiff.MOOR
	state.boat_hull = skiff.boat.hull
	state.boat_sunk = false
	state.commit()
	art.splash(self, skiff.MOOR, "88fff3", 5.2)
	tone(720, 0.24)
	notice("木舟已重新召出  ·  耐久 %d/%d" % [roundi(skiff.boat.hull), roundi(skiff.boat.max_hull)], 2.2)
	island_event.emit(&"boat_resummoned", {})
	return true


func _context() -> String:
	if vehicles.mounted:
		return focus.winner.get("label","")
	if skiff.mode==2:
		return "停舟 · Shift+Q 上岸" if skiff.is_moored_at_pier() else "停舟"
	if rest>=0:
		return "起身（E / 移动）"
	if angling.phase==angling.Phase.BITE:
		return "收竿"
	if angling.phase!=angling.Phase.IDLE:
		return ""
	if focus.winner:
		return focus.winner.label
	if skiff.mode==1:
		if skiff.boat.can_sit_rower(body.position):
			return "掌舵 · Shift+Q 上岸" if skiff.is_moored_at_pier() else "掌舵"
		return "靠泊中 · Shift+Q 上岸" if skiff.is_moored_at_pier() else ""
	if data.boat and skiff.boat.sunk and _near(PIER, 3.0):
		return "重新召出木舟"
	if data.boat and skiff.is_water_climb(body.position):
		return "爬回木舟"
	if skiff.can_board_now(body.position):
		return "登上木舟"
	if not data.boat and not skiff.boat.sunk and skiff.is_near_boat_hull(body.position):
		return "未解锁木舟"
	return ""


func _interact() -> bool:
	if rest>=0:
		rest = -1
		return true
	if focus.winner:
		var kind: String = str(focus.winner.get("kind", ""))
		var handled: bool = focus.use()
		if handled:
			return true
		if kind == "chest":
			return map.voyage.try_open_chest()
	if angling.selected and angling.selected.hp>0:
		angling.pickup()
		return true
	if skiff.mode==2:
		skiff.stand_from_row()
		return true
	if skiff.mode==1:
		if skiff.boat.can_sit_rower(body.position):
			skiff.sit_to_row()
		else:
			notice("请走到船尾桨位附近再按 E 掌舵", 1.4)
		return true
	if data.boat and skiff.boat.sunk and _near(PIER, 3.0):
		resummon_boat()
		return true
	if skiff.can_board_now(body.position):
		var was_water: bool = skiff.is_water_climb(body.position)
		if skiff.board_onto_deck(body.position) and was_water:
			notice("已爬回木舟甲板", 1.2)
		return true
	if (_near(PIER,2.24) or skiff.is_near_boat_hull(body.position)) and not data.boat:
		notice("击败钳将军并建屋后可登舟（测试可按小键盘 * 选「栈桥试船钓鱼」）", 2.8)
		return true
	if skiff.mode == 0 and map.voyage.try_open_chest():
		return true
	return true


func _strike() -> void:
	if vehicles.boosting:
		return
	if elapsed<last_strike:
		if not bag.held() and fists.time>=0. and last_strike-elapsed<=.14:
			fists.queued = true
		return
	var id := bag.held()
	var close := id in [Items.Id.FIELD_KNIFE,Items.Id.WOODEN_STICK,Items.Id.BASEBALL_BAT]
	var ranged := id==Items.Id.PISTOL
	if not (close or ranged or id==0):
		return
	if ranged and not sidearm.can_fire():
		if not sidearm.is_reloading() and sidearm.mag <= 0:
			sidearm.start_reload()
		return
	var rate := food.attack_speed()
	if id==0:
		last_strike = elapsed+.4/rate
		fists.start(rate)
		return
	last_strike = elapsed+(sidearm.config.shot_interval_sec() if ranged else .39)/rate
	if close:
		body.play_melee_attack(Items.KEYS[id],-cam.basis.z,rate)
	var shot_meta := {"crit": false, "tide_charged": false, "impact_kind": "", "impact_normal": Vector3.UP, "end_pos": Vector3.INF}
	var contact := _strike_contact(id,ranged,close,shot_meta)
	# A miss is still a complete input event, even without nearby wildlife.
	if ranged:
		sidearm.play(contact, shot_meta)


func _strike_contact(id: int, ranged: bool, close: bool, meta := {}) -> Vector3:
	var reach: float = sidearm.config.effective_range if ranged else 3.6
	meta.claw = ranged and data.charm and state.crab_won
	if angling.strike(roundi(14*sidearm.damage_scale) if ranged else (17 if close else 9),reach,meta):
		meta["impact_kind"] = "crit" if meta.get("crit", false) else "water"
		return angling.target.node.position+Vector3.UP*.24
	if duel.kind<0 and tides.provoke(26. if ranged else 4.3):
		if meta.claw:
			meta.surface = duel.RoundFX.locate(duel.actor,cam,duel.actor.position+Vector3.UP)
			if meta.surface.is_empty():
				meta.surface = {"part":"甲壳","anchor":duel.actor,"point":duel.actor.position+Vector3.UP}
			meta.marks = duel.marks
			duel.marks.strike(meta.surface.get("part","甲壳"))
		meta["impact_kind"] = "spark"
		return duel.actor.position+Vector3.UP
	if duel.kind>=0:
		# A hopping fish in the line of fire goes first: one shot or swing pops it.
		var swat: Vector3 = duel.swat(ranged)
		if swat.is_finite():
			meta["impact_kind"] = "water"
			return swat
		if (duel.kind==0 and (close or not id or (ranged and data.key!=State.Key.NONE))) or (duel.kind==1 and (ranged or ((close or not id) and body.position.distance_to(duel.actor.position)<4.55))) or (duel.kind==2 and ranged):
			var hit_pt := duel.hit(ranged,meta)
			if hit_pt.is_finite():
				meta["crit"] = duel.last_hit_crit
				meta["impact_kind"] = "crit" if duel.last_hit_crit else "dust"
			elif ranged:
				_shoot_environment(cam.global_position, -cam.global_basis.z, reach, meta, false)
			return hit_pt
		notice("请切换随身装备",.7)
	elif close or ranged:
		var prey := _hunt(ranged,meta)
		if prey.is_finite():
			meta["impact_kind"] = "crit" if meta.get("crit", false) else "dust"
			return prey
		if ranged:
			return _shoot_environment(cam.global_position, -cam.global_basis.z, reach, meta, true)
	return Vector3.INF


func _shoot_environment(eye: Vector3, dir: Vector3, reach: float, meta: Dictionary, allow_props: bool) -> Vector3:
	if allow_props:
		# 0. Shootable hanging lore envelope (canopy_letter) -> knock down to pick up!
		if lore != null:
			var lore_hit := lore.try_shoot(eye, dir, reach)
			if lore_hit.is_finite():
				meta["impact_kind"] = "foliage"
				meta["end_pos"] = lore_hit
				return lore_hit
		# 1. Shootable fruits on trees / palms / shrubs -> knock them down as physical pickups!
		var best_dist := INF
		var hit_site = null
		var hit_fruit: MeshInstance3D = null
		var hit_pos := Vector3.INF
		for site in life.sites + life.finds:
			if not site.available or site.fruits.is_empty():
				continue
			var tol := 0.42 if site.item in [Items.Id.COCONUT, Items.Id.TREE_FRUIT] else 0.32
			# Within one bush the outline wins over a closer off-axis neighbor.
			# Other bushes, walls and the weapon's aim limits still occlude it.
			var target: MeshInstance3D
			var target_dist := INF
			for fruit: MeshInstance3D in site.fruits:
				if not is_instance_valid(fruit) or not fruit.is_visible_in_tree() or fruit.is_queued_for_deletion():
					continue
				var fpos := fruit.global_position
				var delta := fpos - eye
				var along := delta.dot(dir)
				if along < 0.25 or along > reach+controls.arm_length or (along >= target_dist and fruit!=focus.current):
					continue
				var perp := (delta - dir * along).length()
				if perp > tol or not controls.reachable(fpos,reach):
					continue
				var wall := ray(eye, fpos)
				if not wall.is_empty() and wall.position.distance_to(fpos) > 0.85:
					continue
				target = fruit
				target_dist = along
				if fruit==focus.current:
					break
			if target_dist<best_dist:
				best_dist = target_dist
				hit_site = site
				hit_fruit = target
				hit_pos = target.global_position
		if hit_site != null and hit_fruit != null:
			var knocked: Vector3 = life.knock_fruit(hit_site, hit_fruit)
			if knocked.is_finite():
				var launch := dir.slide(Vector3.UP).normalized() * 2.1 + Vector3.UP * 1.45
				bag.spawn(hit_site.item, knocked, launch)
				sound.play_at("crack", knocked, -5.0, 12.0)
				notice("击落了" + bag.label(hit_site.item), 1.4)
				meta["impact_kind"] = "foliage"
				meta["end_pos"] = knocked
				island_event.emit(&"fruit_shot", {"item": hit_site.item, "pos": knocked})
				return knocked

		# 2. Shootable dropped items on the ground -> physically pop & bounce them!
		for drop: Dictionary in bag.drops:
			if drop.air or not is_instance_valid(drop.node):
				continue
			var dpos: Vector3 = drop.node.global_position + Vector3.UP * 0.14
			var delta := dpos - eye
			var along := delta.dot(dir)
			if along < 0.25 or along > reach+controls.arm_length or not controls.reachable(dpos,reach):
				continue
			if (delta - dir * along).length() <= 0.34:
				var wall := ray(eye, dpos)
				if wall.is_empty() or wall.position.distance_to(dpos) < 0.45:
					drop.v = dir.slide(Vector3.UP).normalized() * 3.2 + Vector3.UP * 2.3
					drop.air = true
					sound.play_at("crack", dpos, -6.0, 10.0)
					meta["impact_kind"] = "dust"
					meta["end_pos"] = dpos
					return dpos

		# 3. Campfire logs -> burst embers!
		var fire_pt := FIRE + Vector3.UP * 0.45
		var fdelta := fire_pt - eye
		var falong := fdelta.dot(dir)
		if falong > 0.3 and controls.reachable(fire_pt,reach) and (fdelta - dir * falong).length() <= 0.65:
			var wall := ray(eye, fire_pt)
			if wall.is_empty() or wall.position.distance_to(fire_pt) < 0.9:
				art.splash(self, fire_pt, "ffaa44", 2.6)
				sound.play_at("crack", fire_pt, -5.0, 12.0)
				meta["impact_kind"] = "spark"
				meta["end_pos"] = fire_pt
				return fire_pt

	# 4. World scenery / water impact FX (keeps contact == Vector3.INF for sky/miss semantics).
	var end_pt := eye + dir * reach
	var solid := ray(eye, end_pt, 1 | Canoe.HULL_LAYER)
	var solid_dist := eye.distance_to(solid.position) if not solid.is_empty() else INF
	var water_dist := INF
	var water_pt := Vector3.INF
	if dir.y < -0.01 and eye.y > 0.08:
		var t_w := (0.08 - eye.y) / dir.y
		if t_w > 0.25 and t_w <= reach:
			water_pt = eye + dir * t_w
			water_dist = t_w
	if water_dist < solid_dist and water_pt.is_finite():
		meta["end_pos"] = water_pt
		meta["impact_kind"] = "water"
		meta["impact_normal"] = Vector3.UP
	elif not solid.is_empty():
		meta["end_pos"] = solid.position
		meta["impact_normal"] = solid.get("normal", Vector3.UP)
		var col = solid.get("collider")
		meta["impact_kind"] = "spark" if (col is Canoe or meta["impact_normal"].y < 0.55) else "dust"
	return Vector3.INF


func action(event: InputEvent) -> bool:
	if map.voyage.book.visible:
		return false
	var k: int = event.physical_keycode if event is InputEventKey and event.pressed and not event.echo else 0
	var left: bool = event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT
	var click: bool = left and event.pressed
	var right: bool = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT
	if revival>0.:
		return true
	if fauna.stun>0. and k not in [KEY_E,KEY_ESCAPE] and not busy():
		return true
	var op_key: bool = event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_KP_MULTIPLY or event.keycode == KEY_KP_MULTIPLY)
	if page!="":
		if page=="smith" and hud.smith.handle(event,hud.panel_rect()):
			return true
		if k in [KEY_ESCAPE,KEY_M,KEY_Q] or op_key or right:
			if page=="end":
				travel(0)
			elif not op_key and page in ["op_badger","op_general"]:
				menu("op_studio",int(page=="op_general"))
			elif not op_key and page in ["op_grp_combat","op_grp_danger","op_studio", "op_grp_camp", "op_grp_water", "op_grp_boss", "op_grp_tools"]:
				menu("op")
			elif not op_key and k != KEY_M and page == "slot_confirm":
				menu("slot_detail")
			elif not op_key and k != KEY_M and page == "slot_detail":
				menu("saves", save_slot_focus - 1)
			elif not op_key and k != KEY_M and page == "saves":
				menu("pause", 2)
			elif not op_key and k != KEY_M and page == "guide_deliver":
				menu("guide", 4)
			else:
				_close()
		elif k in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
			index = posmod(index+(-1 if k in [KEY_UP,KEY_W] else 1),choices.size())
		elif k in [KEY_ENTER,KEY_E,KEY_SPACE]:
			choose()
		elif event is InputEventMouseMotion or click:
			var row := hud.at(event.position)
			if row < 0 and page == "map":
				row = hud.map_pin_at(event.position)
			if row>=0:
				index = row
				if click:
					choose()
			elif click and hud.close_area().has_point(event.position):
				_close()
		return true
	if k and op.combat_input(k):
		return true
	if duel.preview and k and duel.preview.input(k):
		return true
	if op_key:
		angling.reset()
		op.enable()
		menu("op")
		return true
	if bag.panel.visible:
		if k in [KEY_ESCAPE,KEY_B]:
			bag.toggle()
		elif k==KEY_F:
			bag.load_bait()
		elif k>=KEY_1 and k<KEY_1+life.slots.size():
			bag.select_slot(k-KEY_1)
		return true
	# V is shared with the shore Player. Keep Tab for journal pages and
	# lookout cycling, and accept the old shortcut elsewhere.
	if k==KEY_V or event.is_action_pressed(&"toggle_view") or (k==KEY_TAB and not map.voyage._at_ledge()):
		map.voyage._end_focus()
		controls.toggle()
		return true
	if bag.throwing>=0.:
		if k==KEY_ESCAPE or right:
			bag.throwing = -1.
			return true
		if event is not InputEventMouseMotion and not (event is InputEventKey and event.physical_keycode==KEY_Q and not event.pressed):
			return true
	if duel.kind>=0 and duel.phase==Duel.Phase.DEFEATED and k==KEY_ESCAPE:
		return true
	if k==KEY_ESCAPE:
		if duel.kind>=0:
			withdraw()
		elif angling.phase:
			angling.reset()
		else:
			menu("pause")
		return true
	var mouse_captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and DisplayServer.mouse_get_mode() == DisplayServer.MOUSE_MODE_CAPTURED
	if not test and not mouse_captured and event is InputEventMouseButton and event.pressed:
		DisplayServer.mouse_set_mode(DisplayServer.MOUSE_MODE_CAPTURED)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return true
	if event is InputEventMouseMotion:
		if map.voyage.focus<0 and (test or skiff.mode!=0 or duel.kind>=0 or mouse_captured):
			controls.turn(event.relative*(.00235 if skiff.mode!=0 or duel.kind>=0 else .0025))
		return true
	if rest>=0:
		if k in [KEY_E,KEY_W,KEY_S,KEY_A,KEY_D,KEY_SPACE]:
			rest = -1
		return true
	if k==KEY_B and skiff.mode!=2:
		angling.reset()
		bag.toggle()
		return true
	if k==KEY_R:
		vehicles.toggle()
		return true
	if vehicles.mounted:
		if k==KEY_E:
			if not angling.phase and bag.throwing<0.:
				focus.scan()
				focus.use()
			return true
		if k in [KEY_F,KEY_Q,KEY_CTRL]:
			return true
		if (left or right) and not vehicles.can_use_item():
			return true
		if vehicles.boosting and k==KEY_Z:
			return true
	if k==KEY_K and duel.kind<0 and skiff.mode==0:
		if _near(FIRE,9.) or _near(HUT,5.):
			angling.reset()
			menu("abilities")
		else:
			notice("回营地后可配置随身技能")
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and bag.held() == Items.Id.PISTOL and skiff.mode != 2:
		sidearm.set_ads(event.pressed)
		return true
	if k==KEY_Z and bag.held()==Items.Id.PISTOL and skiff.mode!=2:
		if data.charm and state.crab_services() and volley.detonate(self):
			return true
		if sidearm.mag < sidearm.config.mag_size:
			sidearm.start_reload()
		return true
	if k==KEY_CTRL:
		if data.dash and recharge<=0. and skiff.mode!=2 and not (ride and water.beached):
			recharge = 1.48
			burst = .38
			var dir := Input.get_vector("move_left","move_right","move_forward","move_back")
			if dir.length()<.1:
				dir = Vector2.RIGHT if duel.kind>=0 else Vector2.UP
			dash_dir = Vector3(dir.x,0,dir.y).rotated(Vector3.UP,cam.rotation.y)
			if duel.kind>=0:
				duel.dodge()
		return true
	if duel.kind<0:
		if k==KEY_H:
			_teleport(0)
			return true
		if k==KEY_M:
			angling.reset()
			menu("map")
			return true
		if k in [KEY_X,KEY_F3]:
			_teleport(4 if k==KEY_X else 2)
			return true
	if skiff.mode!=0 and event is InputEventKey and event.physical_keycode==KEY_Q:
		if k!=KEY_Q:
			return true
		if angling.phase:
			angling.reset()
			notice("已收线",1.1)
		elif event.shift_pressed:
			var reason: String = skiff.try_disembark_at_pier()
			if reason != "":
				notice(reason, 2.2)
		elif bag.held():
			bag.place_on_deck()
		else:
			notice("手中没有物品 · 靠泊后 Shift+Q 上岸")
		return true
	if skiff.mode==2:
		if k==KEY_E:
			skiff.stand_from_row()
		return true
	if k>=KEY_1 and k<KEY_1+life.slots.size():
		angling.reset()
		bag.select_slot(k-KEY_1)
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		angling.reset()
		bag.select_slot(posmod(life.selected+(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1),life.slots.size()))
		return true
	if k==KEY_F:
		if not angling.phase:
			bag.load_bait()
		return true
	if left:
		if bag.held()==Items.Id.TIDE_CLAW:
			claw.press(click)
		elif bag.held()==Items.Id.ROD and duel.kind<0:
			angling.press(click)
		elif click and Items.is_edible(bag.held()):
			life.eat()
		elif click:
			_strike()
		return true
	if duel.kind>=0:
		if data.boat and k==KEY_E and not skiff.boat.sunk:
			if skiff.mode==1:
				if skiff.boat.can_sit_rower(body.position):
					skiff.sit_to_row()
				else:
					notice("请走到船尾桨位附近再按 E 掌舵", 1.4)
			elif skiff.mode==0 and skiff.can_board_now(body.position):
				var was_water: bool = skiff.is_water_climb(body.position)
				if skiff.board_onto_deck(body.position) and was_water:
					notice("已爬回木舟甲板", 1.2)
		elif data.boat and k==KEY_E and skiff.boat.sunk and _near(PIER, 3.0):
			resummon_boat()
		elif not data.boat and k==KEY_E and skiff.mode==0 and skiff.is_near_boat_hull(body.position):
			notice("击败钳将军并建屋后可登舟", 2.0)
		return true
	if event is InputEventKey and event.physical_keycode==KEY_Q:
		if k==KEY_Q:
			if angling.phase:
				angling.reset()
			elif bag.held() and life.eating<0. and elapsed>=last_strike:
				claw.cancel()
				bag.throwing = 0.
		elif not event.pressed:
			bag.release()
		return true
	if k==KEY_E:
		if angling.phase or bag.throwing>=0.:
			return true
		if skiff.mode==0:
			bag.previous_slot = life.selected
		return _interact()
	return k in [KEY_R,KEY_J,KEY_K,KEY_L] or (k>=KEY_5 and k<=KEY_9) or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT)


func _end_cast() -> void:
	bobber.hide()
	rod.hide()
	line.hide()


func _wildlife() -> void:
	fauna.elites.populate(self,fauna)


func _aimed(who: Node3D, reach: float) -> bool:
	if not who.visible or not _near(who.position,reach):
		return false
	var at := who.position+Vector3.UP*.31
	return -cam.basis.z.dot(cam.position.direction_to(at))>.91 and controls.reachable(at,reach)


func _hunt(ranged: bool,meta := {}) -> Vector3:
	if not ranged and data.melee<0:
		return Vector3.INF
	var reach: float = sidearm.config.effective_range if ranged else 3.8
	var contact := Vector3.INF
	var nearest := INF
	var site_index := -1
	var den
	for i in fauna._sites.size():
		var site = fauna._sites[i]
		if site.health<=0 or not site.root.is_visible_in_tree():
			continue
		var point: Vector3 = site.root.position+Vector3.UP*.32
		var dist := cam.position.distance_squared_to(point)
		if dist<nearest and in_sight(point,reach,.58):
			site_index = i
			nearest = dist
			contact = point
	for entry in life.dens:
		if entry.guiding or not entry.who.is_visible_in_tree():
			continue
		var point: Vector3 = entry.who.position+Vector3.UP*.31
		var dist := cam.position.distance_squared_to(point)
		if dist<nearest and (in_sight(point,reach,.48) if ranged else _aimed(entry.who,3.82)):
			den = entry
			nearest = dist
			contact = point
	var multiplier := 1.
	if meta.get("claw",false) and not den and site_index>=0:
		multiplier = volley.strike(self,meta,fauna._sites[site_index].model,contact,site_index)
	_hit_wildlife(den,site_index,ranged,multiplier)
	return contact


func _hit_wildlife(den,site_index: int,ranged: bool,multiplier := 1.) -> void:
	if den:
		var species := Items.Id.RABBIT if den.rabbit else Items.Id.SQUIRREL
		sound.play_at(species,den.who.position)
		effects.collapse(den.who,PackedInt32Array([species]),false)
		den.who.hide()
		den.progress = 0.
		den.clock = 33.
		den.returning = false
		if den.rabbit:
			record_rabbit_kill()
		life.hiding[den] = 33.
	elif site_index>=0:
		fauna.tag_animal(site_index,ranged,multiplier)


func _upgrade() -> void:
	if cut>=0. or data.key!=State.Key.HELD or duel.kind>=0:
		return
	cut = 0.
	hover_wait = 0.
	camp.refresh()
	lodge.show()
	lodge.position = HUT+Vector3(-35.,22.,-12.)
	copter = art.airlift(self)
	copter.position = lodge.position+Vector3.UP*5.5
	copter.rotation.y = -1.37
	for x in [-1.,1.]:
		for z in [-1.,1.]:
			camp.ropes.append(skiff._pole(.029,Color("523724")))
	rotor_sound = sound.play_at("rotor",copter.position,-6.,18.)
	island_event.emit(&"airlift",{"landing":HUT})


func _drop(dt: float) -> void:
	var previous := cut
	cut += dt
	if previous<3.5 and cut>=3.5:
		var occupied := lodge.to_local(body.position)
		if absf(occupied.x)<1.94 and absf(occupied.z)<1.69 and body.position.y<6. and hover_wait<1.35:
			hover_wait += dt
			cut = 3.49999
		for site in fauna._sites:
			if site.root.position.distance_to(HUT)<3.2:
				site.root.position = effects.landing(POSES[8][0],Vector3(1.,0.,.4))
		for den in life.dens:
			if den.who.visible and den.who.position.distance_to(HUT)<3.2:
				den.who.position = POSES[8][0]
				den.who.set_meta("pulled",elapsed+2.)
	copter.get_node("Rotor").rotation.y += dt*32.
	var approach := 1.-smoothstep(0.,3.15,cut)
	var hoist := HUT+Vector3(-35,11,-12)*approach+Vector3.UP*11.
	copter.position = hoist+Vector3.UP*7.4+Vector3(37,14,15)*smoothstep(3.5,7.,cut)
	if rotor_sound:
		rotor_sound.position = copter.position
		rotor_sound.volume_db = -6.-30.*smoothstep(5.,7.,cut)
	if previous<3.5 and cut>=3.5:
		sound.play_at("hook",hoist,-3.,12.)
	var fall := clampf((cut-3.5)/1.5,0.,1.)
	lodge.position = hoist-Vector3.UP*11.*fall*fall
	lodge.rotation.z = sin(cut*3.1)*.071*approach
	if cut<3.82:
		for i in 4:
			var corner := Vector3(1. if i%2 else -1.,0,1. if i>1 else -1.)
			var rope := camp.ropes[i]
			skiff._stretch(rope,copter.position+corner*.44-Vector3.UP,(lodge.position+Vector3.UP*2.67+corner*1.71).lerp(copter.position+corner, smoothstep(3.5,3.82,cut)))
	elif not camp.ropes.is_empty():
		for rope in camp.ropes:
			rope.queue_free()
		camp.ropes.clear()
	if cut>=3.12 and previous<5.:
		var local := lodge.to_local(body.position)
		var under_hut := absf(local.x)<1.94 and absf(local.z)<1.69
		if body.position.y<6. and (under_hut or camp.inside_fixture(body.position,.34,true)):
			if cut<3.5:
				notice("小屋即将落地，请让开地基",1.2)
			else:
				body.position = POSES[8][0]+Vector3(.69,0,.79)
				body.velocity = Vector3.ZERO
	if previous<5. and cut>=5.:
		for drop in bag.drops:
			if drop.node.position.distance_to(HUT)<3.1 or camp.inside_fixture(drop.node.position,.24,true):
				drop.node.position = bag.spaced(POSES[8][0],drop.node)
				drop.air = false
		var tree := map.get_node("Island/WindSnag") as MeshInstance3D
		var reach := (tree.position-HUT).slide(Vector3.UP).length()
		if Features.HUT_LANDING_V2:
			effects.ground_burst(HUT, reach, 22, 2.9, -lodge.global_basis.z)
			sound.play_at("hut_land", HUT, 0.0, 18.0)
		else:
			effects.dust(HUT,reach,tree.get_aabb().end.y,78,2.52)
			sound.play_at("land",HUT,0.,12.)
		effects.chunks(HUT,Vector3.ZERO,"c28f55",.14,54,8.)
		effects.shake(HUT,.157)
		data.key = State.Key.USED
		lodge.collision_layer = 1
		lodge.position = HUT
		camp.refresh()
		bag.sync()
		_wildlife()
		island_event.emit(&"camp",{"level":1})
		notice("科目一换宿完成 · 不退押金，旧篝火不算公物",3.2)
		talk("过科换宿，不退押金。旧篝火不算公物。", 4.5)
	if cut>=7.:
		if rotor_sound:
			rotor_sound.queue_free()
		copter.queue_free()
		cut = -1.


func melee_index(item: int) -> int:
	for i in 3:
		if Camp.SHOP_CATALOG[i].item_id == item:
			return i
	return -1


func _begin(which: int, rehearsal := false) -> void:
	if which==2:
		state.shark_seen = true
	map.voyage._end_focus()
	angling.reset()
	var id: int = Items.Id.PISTOL
	if (which==0 and not (data.key and bag.held()==Items.Id.PISTOL)) or (which==1 and not data.sidearm):
		id = bag.held()
		if melee_index(id)<0:
			id = Camp.SHOP_CATALOG[data.melee].item_id if data.melee>=0 else 0
			if not life.slots.has(id):
				for item in life.slots:
					if melee_index(item)>=0:
						id = item
						break
	if rest>=0:
		rest = -1
	if bag.held_claw() and life.selected>=0:
		id = Items.Id.TIDE_CLAW
	var slot: int = life.selected if id==Items.Id.TIDE_CLAW else life.slots.find(id)
	duration = 0.
	duel.start_fight(self,which,rehearsal)
	life.equip(slot if id and slot>=0 else -1)


func _finish() -> void:
	tides.forget(duel.kind)
	duel.clear()
	if bag.overflow:
		life.equip(-1)
	cam.rotation.z = 0.
	life.hud.visible = skiff.mode!=skiff.Mode.ROW


func victory(which: int, first: bool) -> void:
	_finish()
	match which:
		0:
			key_model.visible = data.key==State.Key.GROUND
			notice("山巅蜜獾已击败  ·  钥匙掉在平台中央" if first else "山巅蜜獾已击败  ·  约 3 分钟后重新出现")
		1:
			if first:
				token.show()
				receipt_clock = 0.
				notice("首胜  ·  获得破甲钳，开放外海加试" if state.level() else "首胜已记录  ·  升营后开放铁匠和外海加试",3.)
			else:
				notice("钳将军已击败",2.)
		2:
			menu("end")


func _receipt() -> void:
	data.receipt = false
	token.hide()
	state.commit()


func has_living_player_near(center: Vector3, radius: float) -> bool:
	# Only living participants count. Empty boats and changes in height do not.
	if revival>0. or life.health<=0.:
		return false
	var at: Vector3 = skiff.boat.seat.global_position if skiff.mode==skiff.Mode.ROW else body.global_position
	return (at-center).slide(Vector3.UP).length_squared()<=radius*radius


func withdraw(reason := "已撤离战斗") -> void:
	if duel.kind<0 or duel.phase==Duel.Phase.DEFEATED or revival>0. or life.health<=0.:
		return
	claw.clear()
	if duel.combat:
		duel.combat.cancel(reason)
	if duel.kind==0:
		tides.resume_summit_patrol()
		if tides.wait_for_summit_exit:
			reason += " · 离开领地再回来挑战"
	elif duel.kind==1:
		tides.release_crab(not tides.manual and skiff.night)
	_finish()
	notice(reason,2.6)


func die(push := Vector3.ZERO) -> void:
	volley.clear()
	claw.clear()
	if revival>0.:
		return
	focus.clear()
	map.voyage.book.hide()
	map.voyage._end_focus()
	rest = -1
	revival = 4.
	feedback.reset()
	sidearm.update(0.)
	life.equip(-1)
	vehicles.clear()
	fists.cancel()
	ride = false
	board.hide()
	burst = 0.
	water.reset()
	_close()
	state.moon_seconds = 0.
	fauna.clear_status()
	if bag.panel.visible:
		bag.toggle()
	angling.reset()
	bag.throwing = -1.
	if duel.kind>=0:
		_finish()
	life.hud.hide()
	data.deaths += 1
	state.commit()
	life.health = 0.
	ragdoll = preload("island_ragdoll.gd").new()
	add_child(ragdoll)
	ragdoll.start(self,push)
	prompt = ""
	hud.show()
	hud.queue_redraw()


func _physics_process(dt: float) -> void:
	elapsed += dt
	if not duel.preview:
		tides.tick(dt)
	else:
		# Tides normally establish the offset baseline before additive effects.
		cam.h_offset = 0.
		cam.v_offset = 0.
	effects.tick(dt)
	fauna.advance(dt)
	volley.advance(self,dt)
	food.tick(dt)
	fists.tick(dt)
	feedback.tick(dt)
	if not data.pass and page not in ["pause", "saves", "slot_detail", "slot_confirm"]:
		total += dt
		data.seconds = int(total)
	if not test and not op.active and not state.path.is_empty() and not state.write_locked and page == "" and can_save_live_pose():
		_autosave_clock += dt
		if _autosave_clock >= 25.0:
			_autosave_clock = 0.0
			capture_live_state()
			state.commit()
	duration = maxf(0.,duration-dt)
	if revival>0.:
		revival = maxf(0.,revival-dt)
		if revival<.00001:
			revival = 0.
			ragdoll.finish()
			ragdoll = null
			life.health = 100.
			feedback.reset()
			travel(0)
			notice("科目一补考免费 · 已回营，装备与资格保留")
			talk("科目一补考免费。下次别脸接，垫子挺贵的。", 4.5)
	elif duel.kind>=0:
		duel.tick(dt)
	elif rest>=0:
		life.health = minf(100.,life.health+dt*12.)
	if cut>=0.:
		_drop(dt)
	if revival>0.:
		ragdoll.step(dt)
		hud.queue_redraw()
		return
	if skiff.mode==1:
		moored = true
	elif skiff.mode==2:
		moored = false
		body.position = skiff.boat.seat.global_position
	else:
		moored = false
	_outer_sea()
	if duel.kind==2 and skiff.boat.sunk and map.water_zones.depth_at(body.position)!=WaterZone.Depth.DEEP:
		withdraw("已游离深海 · 回栈桥重召木舟后再战")
	if not _opening_said and not data.pole and data.points == 0 and data.earned == 0 and duel.kind < 0 and page == "" and revival <= 0.0 and _near(BUNNY, 5.0) and not cam.is_position_behind(guide.global_position):
		_opening_said = true
		talk("科目一考场到了。经费零元，拿火边木杆先混口饭吃。", 4.6)
	if speech_left>0.:
		speech_left = maxf(0.,speech_left-dt) if _near(BUNNY,5.) else 0.
	cooldown_hint = maxf(0.,cooldown_hint-dt)
	bag.tick(dt)
	if map.voyage.focus<0:
		sidearm.update(dt)
	angling.update(dt)
	claw.tick(dt)
	lore.tick(dt)
	camp.scan(dt)
	focus.scan()
	if data.receipt:
		receipt_clock += dt
		token.rotation.y += dt*1.76
		if receipt_clock>60.:
			_receipt()
	if key_model.visible:
		key_model.rotation.y += dt*1.55
		key_model.position.y = Duel.MOUNTAIN.y+.94+.13*sin(3.*elapsed)
	if _near(BUNNY,6.):
		guide.rotation.y = lerp_angle(guide.rotation.y,atan2(BUNNY.x-body.position.x,BUNNY.z-body.position.z),dt*4.)
	guide.scale.y = 1.+.019*sin(4.72*elapsed)
	tide_ready = maxf(0.,tide_ready-dt)
	burst = maxf(0.,burst-dt)
	recharge = maxf(0.,recharge-dt)
	if ride:
		water.place_board()
	water.tick(dt)
	_repair_boat(dt)
	if body.position.y < -4. and revival<=0. and not body.swimming:
		travel(0)
	_route()
	prompt = _context()
	hud.visible = not map.voyage.book.visible and not bag.panel.visible
	hud.queue_redraw()


func _exit_tree() -> void:
	audio_player.stop()
	audio_player.stream = null
	focus.clear()
	if not op.active and not state.path.is_empty() and not state.write_locked:
		if not test:
			capture_live_state()
		state.commit()
