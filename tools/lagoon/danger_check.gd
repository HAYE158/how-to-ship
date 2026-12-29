extends "res://tools/lagoon/camp_heat_check.gd"
## Work order 08 E. Exercise the real attack clock, OP entry, inventory and isolated save.
var injuries := []
var hits := []


func _record(kind: StringName, data: Dictionary) -> void:
	if kind==&"health_lost":
		injuries.append(data)
	if kind==&"elite_hit":
		hits.append(data)


func _injuries() -> void:
	var fx = g.feedback
	check(g.op.active and g.state.path=="" and g.page=="op_grp_danger" and g.choices==g.op.danger_choices(),"isolated danger menu")
	g.op.apply("op_reset")
	await frames(3)
	check(g.fauna.elites.dens.is_empty(),"no elites before upgrade")
	var pulses: int = fx.pulses
	for hp in [51,50,49,21,20,19]:
		g.op.apply("op_threshold")
		check(g.life.health==hp and (fx.gray>0.)==(hp<50) and fx.danger==(hp<20) and fx.pulse==0.,"threshold %d"%hp)
	g.burst = .5
	g.damage(12.)
	g.burst = 0.
	g.skiff.boat.damage_hull(5.,"test")
	g.lose_health(0.,&"zero")
	check(g.life.health==19. and injuries.is_empty() and fx.pulses==pulses,"dodge, hull and edits stay quiet")
	g.op.apply("op_wound")
	await frames(6)
	var pulse: float = fx.pulse
	check(injuries.size()==1 and injuries[0].before==29. and injuries[0].after==19. and injuries[0].source==&"practice" and pulse>.2,"one pulse on real loss")
	g.menu("pause")
	var row: int = g.choices.find_custom(func(item):return item[2]=="reduce_flashes")
	check(row>=0,"pause exposes independent edge control")
	if row<0:
		return
	g.index = row
	g.choose()
	fx.tick(0.)
	check(fx.reduced and fx.pulse>0. and fx.pulse<pulse*.3 and fx.danger and not g.food.reduced,"reduced edge strength")
	g.choose()
	g._close()
	check(not fx.reduced and g.page=="","pause toggle restores normal intensity")
	g.lose_health(1.,&"drowning")
	g.lose_health(1.,&"food")
	check(g.life.health==17. and fx.pulses==pulses+1 and injuries.size()==3,"adjacent losses share a pulse")
	await roundtrip()
	await frames(3)
	check(g.life.health==17. and fx.gray>.5 and fx.danger and fx.pulse==0. and fx.pulses==pulses+1,"reload restores steady effects only")
	g.life.health = 80.
	await frames(3)
	check(not fx.visible and not fx.danger,"recovery clears feedback")
	g.op.apply("op_sick")
	g.controls.third = true
	var skin: MeshInstance3D = a.avatar.body
	var original := skin.material_overlay
	g.life.eat()
	await frames(100)
	check(g.food.nauseous() and skin.material_overlay==g.food.skin_flush and g.food.haze.visible and fx.copy.visible and fx.danger and injuries.back().source==&"food","food, edge and HUD coexist")
	g.damage(100.)
	await frames(3)
	check(g.revival>0. and not fx.visible and not fx.danger and skin.material_overlay==original and not g.food.haze.visible,"ragdoll clears screen and tint")
	await frames(252)
	check(g.revival<=0. and not fx.visible and not fx.danger and not g.food.nauseous() and skin.material_overlay==original,"clean respawn")
	g.controls.third = false


func _fox() -> void:
	var f = g.fauna
	g.op.apply("op_fox_jump")
	await frames(6)
	var s = f.practice_fox
	var low := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.,.32,6.)
	col.shape = box
	low.add_child(col)
	g.add_child(low)
	low.global_position = s.home.lerp(a.position,.5)+Vector3.UP*2.6
	await frames(3)
	check(not f._plan_leap(s,a.position,f.FOX_RISE),"low ceiling rejects arc")
	low.queue_free()
	await frames(3)
	check(f._plan_leap(s,a.position,f.FOX_RISE) and not f._plan_leap(s,g.FIRE,f.FOX_RISE),"clear path and camp exclusion")
	var start_hp: float = g.life.health
	for i in 120:
		await physics_frame
		if s.pounce_progress>.27:
			break
	var end: Vector3 = s.pounce_to
	var base: Vector3 = s.pounce_from
	var peak := 0.
	var locked: bool = s.pounce_until>0
	var sideways: Vector3 = (end-base).normalized().cross(Vector3.UP).normalized()
	for i in 52:
		if i<18:
			a.position += sideways*.14
		await physics_frame
		peak = maxf(peak,s.root.position.y-base.y)
		locked = locked and s.pounce_to==end
	check(locked and peak>=4. and peak<=5. and s.pounce_until==0 and s.root.position.distance_to(end)<.62,"locked world-space apex %.2fm and landing"%peak)
	check(g.life.health==start_hp and s.landing and not s.landing.visible,"sidestep leaves no phantom contact")
	var n := injuries.size()
	g.op.apply("op_fox_jump")
	await frames(158)
	check(s.root.position.distance_to(a.position)>.58 and injuries.size()==n+1 and injuries.back().source==&"fox_pounce" and g.life.health==88.,"pounce lands once")
	g.op.apply("op_fox_bite")
	await frames(97)
	check(injuries.size()==n+2 and injuries.back().source==&"fox_bite" and g.life.health==93.,"bite lands once outside touch range")
	g.op.apply("op_fox_jump")
	s = f.practice_fox
	s.carried_item = I.RABBIT
	s.animator.set_carried_rabbit(true)
	await frames(115)
	check(s.root.position.y-s.home.y>3. and s.carried_item==I.RABBIT,"airborne carrier")
	f.damage(f._sites.find(s),10,1)
	await frames(62)
	check(b.drops.size()==2 and s.pounce_until==0 and s.health==0 and g.life.health==100.,"airborne defeat cancels the hit")
	for d in b.drops:
		check(absf(d.node.position.y-g.floor_at(d.node.position))<.48,"loot reaches terrain")


func _dens() -> void:
	var f = g.fauna
	var e = f.elites
	g.op.apply("op_elite")
	await frames(30)
	var count: int = f._sites.size()
	g._wildlife()
	g._wildlife()
	check(e.dens.size()==5 and e.keys.size()==5 and count==f._sites.size(),"three cave and two ridge sites once")
	for key in e.dens:
		var p: Vector3 = e.dens[key].site.home
		check(e._ground(Vector2(p.x,p.z),key in e.CAVE).is_finite(),"legal habitat "+key)
	var s = e.dens.west.site
	check(e.dens.west.sign.visible and not s.aggressor and g.life.health==100.,"border signal before combat")
	a.position = s.home+Vector3(.2,.12,-2.67)
	await frames(24)
	check(s.aggressor==1 and g.life.health==100.,"advance triggers pursuit first")
	await frames(60)
	check(g.life.health==89. and not s.landing and injuries.back().source==&"wild_badger","short leap lands once")
	g.travel(0)
	await frames(15)
	check(not s.aggressor and not f.engaged(),"camp drops pursuit")
	g.op.apply("op_ridge")
	await frames(20)
	check(e.dens.west_ridge.sign.visible and g.life.health==100.,"mountain practice faces sentry")
	g.op.apply("op_elite")
	await frames(8)
	s = e.dens.west.site
	var key_state = g.data.key
	var id: int = s.generation
	var saved_index: int = e.dens.east_ridge.index
	var first: Vector3 = g._hunt(true)
	var second: Vector3 = g._hunt(true)
	check(first.is_finite() and second.is_finite() and s.health==44 and hits.size()==2 and hits.back().before==66 and hits.back().after==44,"two aimed hits leave a living elite")
	await roundtrip()
	await frames(5)
	s = e.dens.west.site
	check(e.dens.size()==5 and s.health==44 and e.dens.east_ridge.index==saved_index,"partial health and population persist")
	a.position = s.home+Vector3(-.2,.06,-2.2)
	await aim(s.home+Vector3.UP*.32)
	g.life.equip(0)
	g._hunt(false)
	check(s.health==22,"melee shares damage path")
	f.tag_animal(f._sites.find(s),true)
	await frames(65)
	check(s.health==0 and not s.brace_body.collision_layer and not s.hurtbox.collision_layer and hits.size()==4 and g.data.key==key_state,"defeat without key or collider")
	check(b.drops.size()==2 and b.drops.all(func(d):return d.item==I.BADGER_MEAT) and b.drops[0].node.position.distance_to(b.drops[1].node.position)>.4,"two separate meat drops")
	await roundtrip()
	await frames(3)
	s = e.dens.west.site
	check(s.health==0 and s.generation==id and e.dens.west.cool>50. and b.drops.size()==2,"death clock and loot reload together")
	if b.drops.size()==2:
		var one: Dictionary = b.drops.front()
		var two: Dictionary = b.drops.back()
		b.slots.assign([I.FIELD_KNIFE,I.PISTOL,I.ROD,I.RABBIT])
		b.overflow = I.RABBIT
		b.pick(one)
		check(b.drops.size()==2,"full hands preserve both drops")
		b.take()
		b.pick(one)
		b.pick(one)
		check(b.drops.size()==1 and b.held()==I.BADGER_MEAT,"first piece only once")
		b.take()
		b.pick(two)
		check(b.drops.is_empty() and b.held()==I.BADGER_MEAT,"second piece collected separately")
	e.dens.west.cool = .02
	await frames(6)
	check(s.health==0,"no local respawn under player")
	g.travel(0)
	await frames(8)
	check(s.health==88 and s.generation==id+1 and s.brace_body.collision_layer and s.hurtbox.collision_layer and g.data.key==key_state,"one distant replacement")
	g.op.apply("op_reset")
	await frames(4)
	check(e.dens.size()==5 and e.dens.west.site.health==88 and b.drops.is_empty(),"preset replay resets all sites once")
	g.op.apply("op_wound")
	await frames(4)
	check(g.state.level()==0 and e.dens.size()==5 and f._sites.size()==count and e.dens.west.site.health==88 and g.state.path=="","unupgraded reset restores five starting dens once")


func _rolls() -> void:
	var f = g.fauna
	var e = f.elites
	for weapon in 3:
		g.op.apply("op_elite")
		await frames(3)
		var s = e.dens.west.site
		g.data.melee = weapon
		g.bag.slots[0] = g.Camp.SHOP_CATALOG[weapon].item_id
		g.life.equip(0)
		var blows: int = [4,5,3][weapon]
		for i in blows:
			f.tag_animal(f._sites.find(s))
			check((s.health>0)==(i<blows-1) and not e.dens.west.counter,"melee threshold %d/%d"%[weapon,i+1])
	for dist in [2.67,3.,3.5,4.8,6.5]:
		g.op.apply("op_elite")
		await frames(3)
		var den: Dictionary = e.dens.west
		var s = den.site
		var idx: int = f._sites.find(s)
		# Start the 3 m run farther back so the charge stays on the dry cave shelf.
		if dist==3.:
			s.root.global_position += Vector3.BACK*.65
		var start: Vector3 = s.root.global_position
		var pos: Vector3 = start+Vector3.FORWARD*dist
		var actors := {1:[pos]}
		s.attack_ready_at = 0
		if dist==3.:
			s.aggressor = 1
		else:
			f.strike_animal(idx,6 if dist==2.67 else 22,true)
		e.tick(s,1./60.,pos,actors)
		check(den.roll=="windup" and s.root.global_position.is_equal_approx(start),"immediate roll from %.2f"%dist)
		for i in 23:
			e.tick(s,1./60.,pos,actors)
		check(den.roll=="windup","still curling before 400 ms")
		if dist!=4.8:
			f.strike_animal(idx,6,true)
		e.tick(s,1./60.,pos,actors)
		check(den.roll=="rush" and not den.counter,"continuous hit does not reset roll")
		e.tick(s,1./60.,pos,actors)
		check(absf((s.root.global_position-start).slide(Vector3.UP).length()*60.-8.)<.004,"horizontal roll speed")
		if dist==6.5:
			# A polygon vertex belongs to the habitat. Cross it before checking retreat.
			var outside: Vector3 = s.home+Vector3.FORWARD*(e.DEN_RADIUS+.1)
			check(not s.habitat.contains(outside),"roll target leaves the habitat")
			e.tick(s,1./60.,outside,{1:[outside]})
			check(den.roll=="rush" and s.aggressor==1,"crossing the den edge keeps the charge active")
			e.tick(s,1./60.,outside+Vector3.DOWN*3.,{1:[outside+Vector3.DOWN*3.]})
			check(s.aggressor==1 and not den.back,"lower ground does not reset pursuit")
			e.tick(s,1./60.,outside,{})
			check(den.roll=="" and not s.aggressor,"lost player stops the roll")
		elif dist==3.5:
			for i in 25:
				e.tick(s,1./60.,pos,actors)
				if den.roll=="":
					break
			check(den.roll=="" and g.life.health==100. and s.root.global_position.distance_to(pos)>1.,"edge of dry shelf stops roll before contact")
		elif dist==4.8:
			f.strike_animal(idx,22,true)
			f.strike_animal(idx,22,true)
			check(s.health==22,"third pistol hit leaves life")
			f.strike_animal(idx,22,true)
			check(s.health==0 and den.roll=="" and not den.counter,"fourth pistol hit cancels roll")
		else:
			for i in 28:
				e.tick(s,1./60.,pos,actors)
			check(g.life.health==92. and not s.landing,"single roll injury without ground mark")


func _run() -> void:
	if "--op" not in OS.get_cmdline_user_args():
		quit(2)
		return
	file = "user://danger_check_%d.json"%OS.get_process_id()
	var stage := load("res://assets/岛屿/lagoon_island/main.tscn").instantiate() as Node
	root.add_child(stage)
	stage.set_process_unhandled_input(false)
	g = stage.campaign
	g.test = true
	c = g.camp.cooking
	b = g.bag
	a = g.body
	await frames(15)
	g.island_event.connect(_record)
	await _injuries()
	await _fox()
	await _dens()
	await _rolls()
	stage.queue_free()
	await frames(14)
	State.Store.delete_save_files(file)
	print("DANGER-CHECK ","FAIL" if bad else "PASS")
	quit(1 if bad else 0)
