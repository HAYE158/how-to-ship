extends RefCounted

const Hotbar := preload("res://scripts/prototype/shore_hotbar.gd")
const Items := preload("res://scripts/prototype/shore_items.gd")

var run
var bike: Node3D
var slots: Array[Label] = []
var cargo_row: HBoxContainer
var bins: Array[Button] = []
var mounted := false
var boosting := false
var remind := false
var exhausted := false
var separated := true
var next_hit := 0.
var trails: Node3D
var wheels: Array[Node3D] = []


func setup(host) -> void:
	run = host
	bike = model(run,true)
	bike.hide()
	# Reserved for a future network rider. No extra collision or ram hit.
	var passenger := Marker3D.new()
	passenger.name = "Passenger"
	bike.add_child(passenger)
	passenger.position = Vector3(0,.15,.36)
	trails = run.art.anchor(bike)
	for i in [-1,1]:
		run.art.shape(trails,Vector3(i*.13,.16,.78),Vector3(.026,.026,.77),"aaffff")


func model(parent: Node, moving := false) -> Node3D:
	var a = run.art
	var n: Node3D = a.anchor(parent)
	var white := "f1e9da"
	var dark := "202637"
	var red := "ff5429"
	a.shape(n,Vector3(0,.104,.04),Vector3(.23,.068,.85),white,1)
	a.shape(n,Vector3(0,.144,.04),Vector3(.202,.018,.69),dark,1)
	for end in [-1,1]:
		var axle := Vector3(0,.14,end*.52)
		var hub: Node3D = a.anchor(n,axle)
		if moving:
			wheels.append(hub)
		a.shape(hub,Vector3.ZERO,Vector3(.28,.085,.28),dark,3,PI/2.)
		a.shape(hub,Vector3.ZERO,Vector3(.184,.098,.184),"8794a2",3,PI/2.)
		a.shape(hub,Vector3.ZERO,Vector3(.104,.107,.022),white,1)
		a.shape(n,axle+Vector3.UP*.144,Vector3(.127,.054,.28),white)
		for side in [-1,1]:
			a.shape(n,axle+Vector3(side*.07,.005,-end*.082),Vector3(.028,.076,.24),white,1)
			a.shape(n,axle+Vector3(side*.086,.005,-end*.067),Vector3(.01,.024,.103),red,1)
	# Slatted hardwood crate on the rear rack, clear of the wheel and footboard.
	a.shape(n,Vector3(0,.333,.54),Vector3(.46,.042,.34),dark,1)
	for j in 3:
		a.shape(n,Vector3(0,.39+.079*j,.54),Vector3(.43,.075,.30),"ae6536" if j==1 else "c78547",1)
	a.shape(n,Vector3(0,.605,.54),Vector3(.46,.047,.33),"edbb76",1)
	for side in [-1,1]:
		a.shape(n,Vector3(side*.154,.49,.54),Vector3(.035,.286,.34),"32494a",1)
	a.shape(n,Vector3(0,.548,.702),Vector3(.075,.082,.026),"ffcc61",1)
	var joint: Node3D = a.anchor(n,Vector3(0,.14,-.52))
	joint.rotation.x = .17
	a.shape(joint,Vector3(0,.55,0),Vector3(.057,1.1,.057),dark,3)
	a.shape(joint,Vector3(0,.18,0),Vector3(.076,.36,.076),white,3)
	a.shape(joint,Vector3(0,.37,0),Vector3(.08,.028,.08),red,3)
	a.shape(joint,Vector3(0,1.09,0),Vector3(.046,.66,.046),dark,3,PI/2.)
	a.shape(joint,Vector3(0,1.09,-.045),Vector3(.09,.08,.06),"ffeb9a")
	for side in [-1,1]:
		a.shape(joint,Vector3(side*.261,1.09,0),Vector3(.061,.155,.061),"131722",3,PI/2.)
	var cable := PackedVector3Array([Vector3(.19,1.08,0),Vector3(.15,.97,-.052),Vector3(.028,.86,0),Vector3(.045,.19,0)])
	for i in 3:
		var link := cable[i+1]-cable[i]
		var wire: Node3D = a.shape(joint,cable[i]+link*.5,Vector3(.012,link.length(),.012),red,3)
		wire.quaternion = Quaternion(Vector3.UP,link.normalized())
	return n


func build_slots(parent: Container) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	for i in 2:
		var frame := PanelContainer.new()
		frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := StyleBoxFlat.new()
		style.bg_color = Color("143738")
		style.set_corner_radius_all(9)
		style.set_content_margin_all(6)
		frame.add_theme_stylebox_override("panel",style)
		row.add_child(frame)
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size",15)
		frame.add_child(label)
		slots.append(label)
	cargo_row = HBoxContainer.new()
	parent.add_child(cargo_row)
	var title := Label.new()
	title.text = "  随车箱  "
	title.add_theme_color_override("font_color",Color("ffcf76"))
	cargo_row.add_child(title)
	for i in 2:
		var button := Button.new()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size",16)
		button.add_theme_constant_override("icon_max_width",26)
		button.add_theme_constant_override("h_separation",8)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 42
		for mode in ["normal","hover","pressed","disabled"]:
			var bg := StyleBoxFlat.new()
			bg.bg_color = Color("205251") if mode=="normal" else (Color("163233") if mode=="disabled" else Color("39756a"))
			bg.set_corner_radius_all(8)
			bg.set_content_margin_all(7)
			bg.border_width_bottom = 2
			bg.border_color = Color("dfaf62")
			button.add_theme_stylebox_override(mode,bg)
		button.pressed.connect(_transfer.bind(i))
		cargo_row.add_child(button)
		bins.append(button)


func accepts(item: int) -> bool:
	return mounted and not boosting and run.state.scooter_owned and Items.ingredient_category(item)!=&""


func _transfer(i: int) -> void:
	var bag = run.bag
	if not mounted or boosting or not bag.panel.visible or run.life.eating>=0. or run.camp.hold>=0.:
		return
	var cargo: Array = run.state.cargo
	var item: int = cargo[i]
	var held: int = bag.held()
	if not item:
		if not accepts(held):
			bag.panel.show_notice("选中生鲜肉、水产或水果，再点空箱格寄存")
			return
		cargo[i] = bag.take()
	elif bag.slots.has(0):
		var free: int = bag.slots.find(0)
		bag.slots[free] = item
		cargo[i] = 0
		run.life.equip(free)
	elif accepts(held):
		var slot: int = bag._held_slot()
		cargo[i] = held
		if slot<0:
			bag.overflow = item
		else:
			bag.slots[slot] = item
		run.life.equip(slot)
	elif not bag.overflow:
		# Full belt: take a single ingredient in hand for the campfire or grill.
		bag.overflow = item
		cargo[i] = 0
		run.life.equip(-1)
	else:
		bag.panel.show_notice("双手已满 · 请先腾出位置")
		return
	bag.sync()


func update_slots() -> void:
	var s = run.state
	cargo_row.visible = s.scooter_owned
	for i in 2:
		var item: int = s.cargo[i]
		bins[i].disabled = not mounted or boosting
		bins[i].icon = Hotbar.FISH_ICON if Items.fish_tier(item)>0 else Hotbar.ICONS.get(item)
		bins[i].text = run.bag.label(item) if item else ("＋  存入原料" if mounted else "空格")
		bins[i].tooltip_text = ("点击取出 · 满包时可交换手持原料" if item else "点击存入手持原料") if mounted else "骑上小电驴后可存取"
	slots[0].text = "陆上载具 · 小电驴\n"+(("骑行中" if mounted else "陆地 R")+" · 油量 %d/100"%ceili(s.fuel) if s.scooter_owned else "零级营地 · 20 点")
	slots[1].text = "水上载具 · 冲浪板\n"+(("冲浪中" if run.ride else "已装备 · 浅海 R") if run.data.board else "一级小屋 · 30 点")
	for i in 2:
		slots[i].modulate = Color("ffcf76") if (mounted if i==0 else run.ride) else Color("9df5ed")


func clear() -> void:
	mounted = false
	boosting = false
	if bike:
		bike.hide()


# Board capability stays separate from fishing pools and encounter depth.
var board_deep_water := false


func board_allowed(at: Vector3) -> bool:
	return board_deep_water or run.water.shallow_at(at)


func toggle(buy := false) -> void:
	if run.busy() or run.map.voyage.book.visible or run.map.voyage.focus>=0 or run.angling.phase or run.life.eating>=0. or run.cut>=0. or run.burst>0. or run.camp.hold>=0.:
		return
	if mounted:
		clear()
		return
	if run.ride:
		run.ride = false
		run.board.hide()
		return
	if run.skiff.mode:
		run.notice("木舟请按 E 操作")
		return
	var at: Vector3 = run.body.position
	var s = run.state
	if run.water.board_water(at):
		if buy:
			run.notice("移到平地再上车")
		elif not board_allowed(at):
			run.notice("这里水太深，请回浅海使用冲浪板")
		elif not run.data.board:
			run.notice("一级小屋 · 30 点购买冲浪板")
		else:
			run.fists.cancel()
			run.ride = true
			run.notice("空格短跳 · 长按大跳 · R 收板")
			remind = false
		return
	if not s.scooter_owned and not buy:
		run.notice("篝火旁的木箱 · 20 点购买小电驴")
		return
	if not s.scooter_owned and run.data.points<20:
		run.notice("购买小电驴还差 %d 点"%(20-run.data.points))
		return
	if not run.body.is_on_floor() and (buy or run.body.swimming or run.floor_at(at)<.32 or run.water._depth(run.body)>0.):
		run.notice("移到平地再上车")
		return
	for offset in [Vector3(0,.23,.63),Vector3(0,.23,-.63),Vector3(.34,1.2,-.36),Vector3(-.34,1.2,-.36)]:
		if not run.ray(at+Vector3.UP*offset.y,at+offset.rotated(Vector3.UP,run.cam.rotation.y)).is_empty():
			run.notice("移到平地再上车")
			return
	if not s.scooter_owned:
		run.data.points -= 20
		s.scooter_owned = true
		s.commit()
	run.sidearm.set_ads(false)
	run.sidearm.cancel_reload()
	run.claw.cancel()
	run.fists.cancel()
	run.body.avatar.rotation.y = run.cam.rotation.y
	mounted = true
	bike.position = at
	bike.rotation.y = run.cam.rotation.y
	trails.hide()
	bike.show()
	bike.reset_physics_interpolation()
	run.notice("空格跳跃 · Shift 猛冲 · R 下车")


func can_use_item() -> bool:
	var id: int = run.bag.held()
	return not boosting and (run.melee_index(id)>=0 or id in [Items.Id.PISTOL,Items.Id.TIDE_CLAW] or Items.is_edible(id))


func before_step(dir: Vector3, jump: bool) -> void:
	if not Input.is_action_pressed("sprint"):
		exhausted = false
	boosting = mounted and not exhausted and not jump and run.body.is_on_floor() and run.fauna.stun<=0. and dir.length()>.1 and run.state.fuel>0. and Input.is_action_pressed("sprint")


func after_step(old: Vector3, dt: float) -> void:
	var at: Vector3 = run.body.position
	var s = run.state
	if remind and run.data.board and not run.skiff.mode and run.water.board_water(at) and board_allowed(at):
		run.notice("浅海按 R 使用冲浪板")
		remind = false
	if mounted and (run.skiff.mode or run.water._depth(run.body)>.25 or run.life.health<=0.):
		clear()
	var delta := (at-old)*Vector3(1,0,1)
	if mounted:
		bike.position = at
		if can_use_item() and not Items.is_edible(run.bag.held()) and (not run.controls.vehicle_third or run.controls.aiming()):
			bike.rotation.y = lerp_angle(bike.rotation.y,run.cam.rotation.y,1.-exp(-dt*20.))
		elif delta.length()>.01:
			bike.rotation.y = lerp_angle(bike.rotation.y,atan2(-delta.x,-delta.z),1.-exp(-dt*16.))
		for wheel in wheels:
			wheel.rotate_x(-delta.length()/.14)
	boosting = boosting and run.body.is_on_floor() and not run.body.is_on_wall() and delta.length()>dt*.1
	trails.visible = boosting
	if boosting:
		if run.life.eating>=0.:
			run.life.cancel_eating()
		run.claw.cancel()
		if run.sidearm.ads_held:
			run.sidearm.set_ads(false)
		s.fuel = maxf(0.,s.fuel-dt*10.)
		s.fuel_delay = 2.
		if s.fuel<.0001:
			s.fuel = 0.
			exhausted = true
	elif s.fuel_delay>0.:
		s.fuel_delay = maxf(0.,s.fuel_delay-dt)
	else:
		s.fuel = minf(100.,s.fuel+dt*10.)
	var d = run.duel
	if d.kind==0 and d.combat and d.combat.player:
		if at.distance_to(d.actor.position)>2.5:
			separated = true
		if boosting:
			ram(old,at,delta.normalized())
	else:
		separated = true


func ram(old: Vector3, at: Vector3, forward: Vector3) -> void:
	var d = run.duel
	var end := at+forward*.54
	var spikes: Array = d.combat.player.spikes
	for i in range(spikes.size()-1,-1,-1):
		var spike = spikes[i]
		var p: Vector3 = spike.node.position
		if spike.active and Geometry3D.get_closest_point_to_segment(p,old,end).distance_to(p)<.62:
			spike.node.hide()
			spike.node.queue_free()
			spikes.remove_at(i)
			run.art.splash(run,p,"7bec66",1.6)
			run.sound.play_at("crack",p)
	var target: Vector3 = d.actor.position
	if separated and run.elapsed>=next_hit and (target-old).dot(forward)>0. and d._targetable() and Geometry3D.get_closest_point_to_segment(target,old,end).distance_to(target)<1.08:
		separated = false
		next_hit = run.elapsed+.8
		run.body.velocity *= .55
		run.sound.play_at("crack",target)
		d.claw_hit(target+Vector3.UP*.72,30.)
