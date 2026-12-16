extends Node3D
## The public solo route. In this scene the local game is the sole authority.
const State := preload("island_state.gd")
const Art := preload("island_art.gd")
const Duel := preload("island_encounter.gd")
const Motion := preload("res://scripts/prototype/wildlife_motion.gd")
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
const TRIPS := ["篝火营地","兔子向导","木舟栈桥","山巅平台","落潮沙滩","瀑布洞口","西岸潮池","沉船海岸","小屋地基","林间树径"]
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
	[Vector3(31.87,2.93,-28.57),Vector3(29.6,4.05,-28.7)]]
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
var animals: Array[Dictionary] = []
var rod: MeshInstance3D
var line: MeshInstance3D
var bobber: Node3D
var bag := preload("shore_pack.gd").new()
var angling := preload("island_angling.gd").new()
var camp := preload("island_camp.gd").new()
var speech := ""
var speech_left := 0.
var fauna := preload("island_fauna.gd").new()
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
var tide_charge := 0.
signal island_event(kind: StringName, payload: Dictionary)
var cut := -1.
var revival := 0.
var breath := 10.
var elapsed := 0.
var total := 0.
var note := ""
var duration := 0.
var prompt := ""
var goal := ""
var destination := Vector3.ZERO
var page := ""
var title := ""
var subtitle := ""
var choices: Array = []
var index := 0
var rest := -1
var ride := false
var receipt_clock := 0.
var burst := 0.
var recharge := 0.
var test := false
var tones := {}
var audio_player := AudioStreamPlayer.new()
var controls := preload("island_controls.gd").new()


func setup(scene) -> void:
	map = scene
	focus.run = self
	life = map.ecology
	skiff = map.voyage.fishing
	cam = map.camera
	body = map.walker
	test = map.has_meta("demo_check")
	var path := State.FILE
	if test:
		path = "user://staging_v9.json" if map.has_meta("staging") else "user://island_check_v1.json"
		if not map.has_meta("resume_test"):
			for suffix in ["",".previous"]:
				if FileAccess.file_exists(path+suffix):
					DirAccess.remove_absolute(path+suffix)
	elif OS.get_cmdline_user_args().has("--fresh"):
		path = ""
	state.load_save(path)
	total = data.seconds
	map.trails.time = state.world_time
	map.trails._update_day()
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
	layer.add_child(hud)
	sidearm.setup(self)
	add_child(controls)
	controls.setup(self)
	add_child(bag)
	bag.setup(self,layer)
	add_child(angling)
	angling.setup(self)
	add_child(camp)
	camp.setup(self)
	add_child(tides)
	tides.setup(self)
	add_child(fauna)
	fauna.setup(self)
	bag.settled.connect(func(id: int,n: int): island_event.emit(&"sale",{"id":id,"gain":n}))
	travel(0)
	if state.level():
		_wildlife()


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


func pace() -> float:
	return 10. if ride else (7.75 if state.sprint_enabled and Input.is_action_pressed("sprint") else 3.85)


func move_velocity(dir: Vector3) -> Vector3:
	if fauna.stun>0.:
		return fauna.slide_dir*5.4*smoothstep(.45,.8,fauna.stun)
	if burst>0.:
		return dash_dir*12.4
	return dir*pace()


func ray(a: Vector3,b: Vector3,layers := 1) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(a,b,layers)
	query.exclude = [body.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)


func in_sight(p: Vector3,reach: float,tolerance: float) -> bool:
	var delta := p-cam.position
	if body.position.distance_to(p)>reach or delta.dot(-cam.basis.z)<.04:
		return false
	if delta.cross(cam.basis.z).length()>tolerance:
		return false
	var hit := ray(cam.position,p)
	return hit.is_empty() or hit.position.distance_to(p)<.32


func safe_ground(distance := 1.22) -> Vector3:
	if skiff.mode==1:
		return skiff.boat.position-skiff.boat.basis.z*1.24+Vector3.UP*.42
	var f := -cam.basis.z.slide(Vector3.UP).normalized()
	for scale in [1.,.73,.49,.16,0.]:
		var p: Vector3 = body.position+f*distance*scale
		var hit := ray(p+Vector3.UP*1.46,p-Vector3.UP*2.4)
		if hit and hit.position.y>-.12 and hit.normal.y>.58 and ray(body.position+Vector3.UP*1.23,hit.position+Vector3.UP*.23).is_empty():
			return hit.position+Vector3.UP*.04
	return Vector3.INF


func damage(amount: float, push := Vector3.ZERO) -> void:
	if revival>0. or burst>0. or page=="end" or (duel.kind>=0 and duel.phase==Duel.Phase.DEFEATED):
		return
	life.health -= amount
	cooldown_hint = .38
	sound.play_at("player",body.position+Vector3.UP)
	if life.health<=0.:
		die(push)


func talk(words: String) -> void:
	speech = words
	speech_left = 4.2


func chat() -> void:
	if data.rabbits>=10 and not data.gift:
		data.gift = true
		data.points += 30
		data.earned += 30
		talk("林间的约定完成了！  +30 点")
	elif not data.pole:
		talk("火堆旁插着木杆，拿上它吧。")
	elif data.key and not state.level():
		talk("用钥匙在火旁或地基上建造小屋吧。")
	elif state.level():
		talk("去海口看看吧。" if data.boat else "夜里留心湖面。小屋旁也有潮汐之印。")
	elif state.crab_won:
		talk("船已为你留好，建成小屋就能出海。")
	elif data.melee>=0:
		talk("山顶的蜜獾在守着那把钥匙。")
	else:
		talk("把食物抛给我吧，枕木上的装备要花点数。")


func floor_at(pos: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(pos+Vector3.UP*3.1,pos-Vector3.UP*5.)
	q.exclude = [body.get_rid()]
	var result := get_world_3d().direct_space_state.intersect_ray(q)
	return result.get("position",pos).y


func travel(dest: int) -> void:
	if skiff.mode!=0:
		skiff.leave()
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
	ride = false
	board.hide()
	breath = 10.
	body.position = POSES[dest][0]
	body.velocity = Vector3.ZERO
	cam.position = body.position+Vector3.UP*1.62
	cam.look_at(POSES[dest][1])
	cam.fov = 67.
	life.equip(-1)
	life.hud.show()
	duration = 0.


func _route() -> void:
	var need := 10 if data.melee<0 else 0
	if state.level() and not data.rod:
		need = 20
	var sale := bag.value(bag.overflow)
	for id in life.slots:
		sale += bag.value(id)
	if data.pass:
		_goal("离岛许可已签发",FIRE)
	elif not data.pole:
		_goal("拾取火旁的木杆",camp.pole.position)
	elif (not bag.carries(Items.Id.ROD) or (data.melee>=0 and not bag.carries(Camp.SHOP_CATALOG[data.melee].item_id))
			or (data.sidearm and not bag.carries(Items.Id.PISTOL))):
		_goal("营地  ·  K 找回随身装备",FIRE)
	elif data.key==State.Key.GROUND:
		_goal("拾取山巅的营地钥匙",key_model.position)
	elif data.key==State.Key.HELD:
		_goal("回到篝火  ·  建造小屋",FIRE)
	elif state.level() and not data.sidearm:
		_goal("领取屋内的赠礼",HUT)
	elif state.level() and not data.boat:
		if tides.stage==tides.Stage.ROAM:
			_goal("钳将军正在巡岸",tides.crab.position)
		elif tides.stage in [tides.Stage.WARNING,tides.Stage.SURGE]:
			_goal("湖面泛起怪浪",tides.start)
		else:
			_goal("夜访湖岸  ·  或用潮汐之印",HUT)
	elif data.points<need and sale>0:
		_goal("投递给白耳朵  ·  还差 %d 点"%(need-data.points),BUNNY)
	elif data.points<need:
		_goal("浅滩钓蟹虾  ·  还差 %d 点"%(need-data.points),PIER)
	elif data.melee<0:
		_goal("枕木旁  ·  选取装备",SEATS[0])
	elif not state.level():
		_goal("山巅平台  ·  挑战蜜獾",Duel.MOUNTAIN)
	elif not data.rod:
		_goal("小屋外  ·  正式鱼竿",HUT)
	elif skiff.mode==0:
		_goal("栈桥登舟  ·  驶向外海",PIER)
	elif not _deep():
		_goal("穿过海峡  ·  驶向深水",Vector3(17,0,57))
	else:
		_goal("深海停舟  ·  抛竿引鲨",Vector3.ZERO)


func _goal(label: String, dest: Vector3) -> void:
	goal = label
	destination = dest


func _close() -> void:
	page = ""
	if not test:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func menu(which: String, row := 0) -> void:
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
				["找回随身装备","优先找回鱼竿","recall"]]
		"smith":
			title = "熊铁匠  /  潮痕"
			subtitle = "破裂钳  ·  R 激活潮印，4 秒内首次命中强化，冷却 8 秒。"
			choices = [["破裂钳","已启用" if data.charm else "启用","charm"],["基础配置","已启用" if not data.charm else "启用","plain"],["远海收藏","未解锁","info"],["陈列柜","暂无可售新品","info"]]
		"map":
			title = "椰影湾  /  航图"
			subtitle = goal
			choices = []
			for i in TRIPS.size():
				choices.append([TRIPS[i],"%d 米"%roundi(body.position.distance_to(POSES[i][0])),i])
		"end":
			title = "椰影湾  /  离岛许可"
			subtitle = "山巅蜜獾、钳将军与夺命三头鲨均已击败"
			choices = [["本次航程","%02d 分 %02d 秒"%[int(total/60.),int(total)%60],"info"],
				["入篓渔获","%d 份"%data.caught,"info"],["累计收入","%d 点"%data.earned,"info"],
				["倒地回营","%d 次"%data.deaths,"info"],["返回椰影湾","自由探索","home"],["结束航程","保存离开","quit"]]
			index = 4
		"pause":
			title = "椰影湾  /  航行手记"
			subtitle = goal
			choices = [["继续探索","","resume"],["岛屿航图","前往地标","map"],["结束航程","保存离开","quit"]]


func choose() -> void:
	var id = choices[index][2]
	tone(622,.13)
	if id is int:
		if page=="map":
			travel(id)
		return
	match id:
		"resume": _close()
		"sprint","dash":
			if id=="dash":
				data.dash = not data.dash
			else:
				state.sprint_enabled = not state.sprint_enabled
			menu("abilities",index)
		"recall":
			_close()
			bag.recall()
		"charm","plain":
			data.charm = id=="charm"
			tide_charge = 0.
			menu("smith",index)
		"home": travel(0)
		"info": return
		"quit":
			state.commit()
			get_tree().quit()
		_: menu(id)
	state.commit()


func _near(at: Vector3, dist: float) -> bool:
	return body.position.distance_to(at)<dist


func _deep() -> bool:
	return skiff.boat.position.z>=54. and map.water_zones.depth_at(skiff.boat.position)==WaterZone.Depth.DEEP


func _context() -> String:
	if skiff.mode==2:
		return "停舟"
	if rest>=0:
		return "起身"
	if angling.phase==angling.Phase.BITE:
		return "收竿"
	if angling.phase!=angling.Phase.IDLE:
		return ""
	if focus.winner:
		return focus.winner.label
	if skiff.mode==1:
		return "深海抛竿" if _deep() and data.pass==false and bag.held()==Items.Id.ROD else "掌舵"
	if _near(PIER,2.24) and data.boat:
		return "登上木舟"
	return ""


func _interact() -> bool:
	if rest>=0:
		rest = -1
		return true
	if focus.winner:
		return focus.use()
	if angling.selected and angling.selected.hp>0:
		angling.pickup()
		return true
	if skiff.mode!=0 or _near(PIER,2.24) and data.boat:
		return false
	if _near(PIER,2.24) and not data.boat:
		notice("击败钳将军后可登舟")
		return true
	return true


func _strike() -> void:
	if elapsed<last_strike:
		return
	var id := bag.held()
	var close := id in [Items.Id.FIELD_KNIFE,Items.Id.WOODEN_STICK,Items.Id.BASEBALL_BAT]
	var ranged := id==Items.Id.PISTOL
	if not (close or ranged or id==0):
		return
	last_strike = elapsed+(sidearm.config.shot_interval_sec() if ranged else .39)
	if close:
		body.play_melee_attack(Items.KEYS[id],-cam.basis.z)
	var contact := _strike_contact(id,ranged,close)
	# A miss is still a complete input event, even without nearby wildlife.
	if ranged:
		sidearm.play(contact)


func _strike_contact(id: int, ranged: bool, close: bool) -> Vector3:
	var reach: float = sidearm.config.effective_range if ranged else 3.6
	if angling.strike((25 if tide_charge>0. else 14) if ranged else (17 if close else 9),reach):
		if ranged:
			tide_charge = 0.
		return angling.target.node.position+Vector3.UP*.24
	if duel.kind<0 and tides.provoke(26. if ranged else 4.3):
		return duel.actor.position+Vector3.UP
	if duel.kind>=0:
		if (duel.kind==0 and (close or not id)) or (duel.kind==1 and (ranged or ((close or not id) and body.position.distance_to(duel.actor.position)<4.55))) or (duel.kind==2 and ranged):
			return duel.hit()
		notice("请切换随身装备",.7)
	elif close or ranged:
		return _hunt(ranged)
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
	if page!="":
		if k in [KEY_ESCAPE,KEY_M,KEY_Q] or right:
			if page=="end":
				travel(0)
			else:
				_close()
		elif k in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
			index = posmod(index+(-1 if k in [KEY_UP,KEY_W] else 1),choices.size())
		elif k in [KEY_ENTER,KEY_E,KEY_SPACE]:
			choose()
		elif event is InputEventMouseMotion or click:
			var row := hud.at(event.position)
			if row>=0:
				index = row
				if click:
					choose()
			elif click and hud.close_area().has_point(event.position):
				_close()
		return true
	if bag.panel.visible:
		if k in [KEY_ESCAPE,KEY_B]:
			bag.toggle()
		elif k==KEY_F:
			bag.load_bait()
		elif k>=KEY_1 and k<KEY_1+life.slots.size():
			bag.select_slot(k-KEY_1)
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
	if event is InputEventMouseMotion:
		if skiff.mode==1 or duel.kind>=0:
			cam.rotation.y -= event.relative.x*.00235
			cam.rotation.x = clampf(cam.rotation.x-event.relative.y*.00235,-1.5,1.5)
			return true
		return false
	if k==KEY_B and skiff.mode!=2:
		angling.reset()
		bag.toggle()
		return true
	if k==KEY_TAB and duel.kind<0 and skiff.mode==0:
		controls.third = not controls.third
		angling.line._reset_line = true
		return true
	if k==KEY_K and duel.kind<0 and skiff.mode==0:
		if _near(FIRE,9.) or _near(HUT,5.):
			angling.reset()
			menu("abilities")
		else:
			notice("回营地后可配置随身技能")
		return true
	if k==KEY_R and data.charm and data.boat and bag.held()==Items.Id.PISTOL and skiff.mode!=2:
		if tide_ready<=0.:
			tide_charge = 4.
			tide_ready = 8.
			tone(678,.32)
		return true
	if k==KEY_CTRL or right:
		if data.dash and recharge<=0. and skiff.mode!=2:
			recharge = 1.48
			burst = .38
			var dir := Input.get_vector("move_left","move_right","move_forward","move_back")
			if dir.length()<.1:
				dir = Vector2.RIGHT if duel.kind>=0 else Vector2.UP
			dash_dir = Vector3(dir.x,0,dir.y).rotated(Vector3.UP,cam.rotation.y)
			if duel.kind>=0:
				duel.dodge()
		return true
	if duel.kind<0 and not (tides.manual and tides.stage==tides.Stage.SURGE):
		if k==KEY_H:
			travel(0)
			return true
		if k==KEY_M:
			angling.reset()
			menu("map")
			return true
		if k in [KEY_X,KEY_F3]:
			travel(4 if k==KEY_X else 2)
			return true
	if skiff.mode==2:
		return k not in [KEY_E,KEY_Q]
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
		if bag.held()==Items.Id.ROD and duel.kind<0:
			angling.press(click)
		elif click and bag.held() in life.FOOD:
			life.eat()
		elif click:
			_strike()
		return true
	if duel.kind>=0:
		return true
	if event is InputEventKey and event.physical_keycode==KEY_Q:
		if skiff.mode==1 and skiff.boat.position.distance_to(skiff.MOOR)<2.85:
			return false
		if k==KEY_Q:
			if angling.phase:
				angling.reset()
			elif bag.held() and life.eating<0. and elapsed>=last_strike:
				bag.throwing = 0.
		elif not event.pressed:
			bag.release()
		return true
	if k==KEY_E:
		if angling.phase or bag.throwing>=0. or (tides.manual and tides.stage==tides.Stage.SURGE):
			return true
		if skiff.mode==0:
			bag.previous_slot = life.selected
		return _interact()
	if rest>=0:
		if k in [KEY_W,KEY_S,KEY_SPACE]:
			rest = -1
		return true
	if k==KEY_Z and data.board and (ride or (body.position.y<.52 and floor_at(body.position)<.32)):
		ride = not ride
		board.visible = ride
		return true
	return k in [KEY_R,KEY_J,KEY_K,KEY_L] or (k>=KEY_5 and k<=KEY_9) or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT)


func _end_cast() -> void:
	bobber.hide()
	rod.hide()
	line.hide()


func _wildlife() -> void:
	for base in [Vector3(38.,2.4,-19.),Vector3(16.,3.,-29.)]:
		var model := art.item(self,Items.Id.BADGER_MEAT,.78,Art.BADGER)
		model.position = base
		var motion := Motion.new()
		motion.bind(model,Items.Id.BADGER_MEAT,base.x*.77)
		animals.append({"model":model,"motion":motion,"base":base,"sleep":0.,"hp":3,"speed":0.})


func _roam(dt: float) -> void:
	for a in animals:
		var m: Node3D = a.model
		a.sleep = maxf(0.,a.sleep-dt)
		m.visible = a.sleep<=0.
		if not m.visible or not _near(a.base,38.):
			continue
		var t: float = elapsed*.46+a.base.x
		var aim: Vector3 = a.base+Vector3(cos(t)*2.6,0,sin(t*1.17)*1.72)
		aim.y = m.position.y
		var dir := m.position.direction_to(aim)
		var angle := atan2(-dir.x,-dir.z)
		var turn := angle_difference(m.rotation.y,angle)
		m.rotation.y = rotate_toward(m.rotation.y,angle,dt*2.6)
		a.speed = move_toward(a.speed,minf(1.54,aim.distance_to(m.position))*maxf(0.,cos(turn)),dt*3.)
		m.position -= m.basis.z*a.speed*dt
		m.position.y = floor_at(m.position)
		a.motion.step(dt,Motion.State.WANDER,a.speed,0.,elapsed,turn)


func _aimed(who: Node3D, reach: float) -> bool:
	if not who.visible or not _near(who.position,reach):
		return false
	return -cam.basis.z.dot(cam.position.direction_to(who.position+Vector3.UP*.31))>.91


func _hunt(ranged: bool) -> Vector3:
	if not ranged and data.melee<0:
		return Vector3.INF
	var reach: float = sidearm.config.effective_range if ranged else 3.8
	var contact := Vector3.INF
	var nearest := INF
	var site_index := -1
	var den
	var animal := {}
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
	for entry in animals:
		if not entry.model.is_visible_in_tree():
			continue
		var point: Vector3 = entry.model.position+Vector3.UP*.31
		var dist := cam.position.distance_squared_to(point)
		if dist<nearest and (in_sight(point,reach,.56) if ranged else _aimed(entry.model,3.82)):
			animal = entry
			nearest = dist
			contact = point
	if animal:
		sound.play_at(Items.Id.BADGER_MEAT,animal.model.position)
		animal.hp -= 1
		art.splash(self,animal.model.position+Vector3.UP*.54,"ffca54",1.45)
		if animal.hp<=0:
			effects.collapse(animal.model,PackedInt32Array([Items.Id.BADGER_MEAT]),true)
			animal.sleep = 56.
			animal.model.hide()
			animal.hp = 3
	elif den:
		var species := Items.Id.RABBIT if den.rabbit else Items.Id.SQUIRREL
		sound.play_at(species,den.who.position)
		effects.collapse(den.who,PackedInt32Array([species]),false)
		den.who.hide()
		den.progress = 0.
		den.clock = 33.
		den.returning = false
		if den.rabbit:
			data.rabbits += 1
		life.hiding[den] = 33.
		bag.sync()
	elif site_index>=0:
		fauna.tag_animal(site_index)
	return contact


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
		if absf(local.x)<1.94 and absf(local.z)<1.69 and body.position.y<6.:
			if cut<3.5:
				notice("小屋即将落地，请让开地基",1.2)
			else:
				body.position = POSES[8][0]+Vector3(.69,0,.79)
				body.velocity = Vector3.ZERO
	if previous<5. and cut>=5.:
		for drop in bag.drops:
			if drop.node.position.distance_to(HUT)<3.1:
				drop.node.position = bag.spaced(POSES[8][0],drop.node)
				drop.air = false
		var tree := map.get_node("Island/WindSnag") as MeshInstance3D
		var reach := (tree.position-HUT).slide(Vector3.UP).length()
		effects.dust(HUT,reach,tree.get_aabb().end.y,78,2.52)
		effects.chunks(HUT,Vector3.ZERO,"c28f55",.14,54,8.)
		effects.shake(HUT,.157)
		sound.play_at("land",HUT,0.,12.)
		data.key = State.Key.USED
		state.unlock_boat()
		lodge.collision_layer = 1
		lodge.position = HUT
		camp.refresh()
		bag.sync()
		_wildlife()
		island_event.emit(&"camp",{"level":1})
		notice("一级营地 · 小屋已开放",3.)
	if cut>=7.:
		if rotor_sound:
			rotor_sound.queue_free()
		copter.queue_free()
		cut = -1.


func _begin(which: int) -> void:
	map.voyage._end_focus()
	angling.reset()
	var id: int = Items.Id.PISTOL
	if which==0 or (which==1 and not data.sidearm):
		id = Camp.SHOP_CATALOG[data.melee].item_id if data.melee>=0 else 0
	if rest>=0:
		rest = -1
	var slot: int = life.slots.find(id)
	duration = 0.
	duel.start_fight(self,which)
	life.equip(slot if id and slot>=0 else -1)


func _finish() -> void:
	tides.forget(duel.kind)
	duel.clear()
	if bag.overflow:
		life.equip(-1)
	cam.rotation.z = 0.
	life.hud.show()


func victory(which: int, first: bool) -> void:
	_finish()
	match which:
		0:
			key_model.show()
			notice("山巅蜜獾已击败  ·  钥匙掉在平台中央")
		1:
			if first:
				token.show()
				receipt_clock = 0.
				notice("首胜  ·  获得木舟与破裂钳" if state.level() else "首胜已记录  ·  升营后开放木舟和铁匠",3.)
			else:
				notice("钳将军已击败",2.)
		2:
			menu("end")


func _receipt() -> void:
	data.receipt = false
	token.hide()
	state.commit()


func withdraw() -> void:
	_finish()
	travel(0)
	life.health = 100.
	notice("已撤回营地")


func die(push := Vector3.ZERO) -> void:
	if revival>0.:
		return
	focus.clear()
	map.voyage.book.hide()
	map.voyage._end_focus()
	rest = -1
	revival = 4.
	sidearm.update(0.)
	life.equip(-1)
	ride = false
	board.hide()
	burst = 0.
	breath = 10.
	_close()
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
	tides.tick(dt)
	effects.tick(dt)
	fauna.advance(dt)
	if not data.pass and page!="pause":
		total += dt
		data.seconds = int(total)
	duration = maxf(0.,duration-dt)
	if revival>0.:
		revival = maxf(0.,revival-dt)
		if revival<.00001:
			revival = 0.
			ragdoll.finish()
			ragdoll = null
			life.health = 100.
			travel(0)
			notice("已回营  ·  装备与资格保留")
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
		var seat: Vector3 = skiff.boat.position+Vector3.UP*.43
		body.position = seat
		if not moored:
			moored = true
			cam.position = seat+Vector3.UP*1.52
		cam.position = seat+Vector3.UP*1.52
		if duel.kind>=0:
			cam.position += cam.basis.x*duel.turn*sin(duel.lurch*PI/.48)*1.05
	elif skiff.mode==2:
		moored = false
		body.position = skiff.boat.seat.global_position
	else:
		moored = false
	if speech_left>0.:
		speech_left = maxf(0.,speech_left-dt) if _near(BUNNY,5.) else 0.
	cooldown_hint = maxf(0.,cooldown_hint-dt)
	bag.tick(dt)
	sidearm.update(dt)
	angling.update(dt)
	camp.scan()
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
	_roam(dt)
	tide_ready = maxf(0.,tide_ready-dt)
	tide_charge = maxf(0.,tide_charge-dt)
	burst = maxf(0.,burst-dt)
	recharge = maxf(0.,recharge-dt)
	if ride:
		if floor_at(body.position)<-2.3 or body.position.y>.54 or skiff.mode!=0 or map.water_zones.depth_at(body.position)==WaterZone.Depth.DEEP:
			ride = false
			board.hide()
			notice("离开浅海  ·  冲浪板收回")
		else:
			board.position = body.position+Vector3.UP*.052
			board.rotation.y = cam.rotation.y
			if body.position.y<.06:
				body.position.y = .06
				body.velocity.y = 0.
	if body.position.y<-.54 and skiff.mode==0 and page=="" and revival<=0. and not ride:
		breath = maxf(0.,breath-dt)
		if breath<=0.:
			life.health -= dt*12.5
			if life.health<=0.:
				die()
	else:
		breath = 10.
	if body.position.y < -4. and revival<=0.:
		travel(0)
	_route()
	prompt = _context()
	hud.visible = not map.voyage.book.visible and not bag.panel.visible
	hud.queue_redraw()


func _exit_tree() -> void:
	audio_player.stop()
	audio_player.stream = null
	focus.clear()
	state.commit()
