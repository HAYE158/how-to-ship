extends SceneTree
## No slot or file writes. Exercise actual OP routing and the same fixed-step timeline as F5.
var g
var d
var bad := false
var lab


func _initialize() -> void:
	call_deferred("_run")


func require(ok: bool, label: String) -> void:
	print("08 ",label," ", "PASS" if ok else "FAIL")
	bad = bad or not ok


func key(code: Key) -> void:
	var press := InputEventKey.new()
	press.pressed = true
	press.physical_keycode = code
	press.keycode = code
	g.action(press)


func until(mode: String, limit := 2400) -> bool:
	for i in limit:
		if lab.player.mode==mode or (mode=="end" and lab.finished):
			return true
		if lab.finished:
			return false
		d.tick(1./60.)
	return false


func count(event: String, detail := "") -> int:
	var n := 0
	for item in lab.events:
		if item.take==lab.take and item.event==event and (detail=="" or item.detail==detail):
			n += 1
	return n


func play(id: String) -> void:
	g.op.apply("op_play_"+id)
	for i in 3:
		await physics_frame
	lab = d.preview


func flight(id: String) -> void:
	await play(id)
	var meteor := id in ["meteor","pool"]
	var mode := "falling" if meteor else "jump"
	var took_off := until(mode)
	require(took_off,"takeoff "+id)
	if not took_off:
		return
	var foot: Vector3 = lab.player.point if meteor else lab.player.water
	var peak := 4.15 if meteor else 4.59
	var heights: Array[float] = []
	var early := false
	while lab.player.mode==mode and heights.size()<180:
		heights.append(d.actor.position.y-foot.y)
		if lab.impact_gain>0. or count("接地")>0 or count("水柱","回落")>0:
			early = true
		d.tick(1./60.)
	var apex := heights.find(heights.max())
	var steps := heights.size()
	print("FLIGHT ",id," apex=",apex," steps=",steps," height=",heights[apex])
	require(apex>=20 and apex<=36 and absf(heights[apex]-peak)<.01,"quick ascent "+id)
	var monotone := true
	for i in range(1,steps):
		if (heights[i]-heights[i-1])*(1. if i<=apex else -1.)<=0.:
			monotone = false
	require(monotone,"one continuous arc "+id)
	var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity",9.8))
	var err := 0.
	for i in range(apex+2,steps):
		var acceleration := (heights[i]-2.*heights[i-1]+heights[i-2])*3600.
		err = maxf(err,absf(acceleration+gravity))
	require(steps-apex>40 and err<.025 and d.actor.position.is_equal_approx(foot),"free fall to lock "+id)
	var hits := count("接地") if meteor else count("水柱","回落")
	require(not early and hits==1 and d.phase==(d.Phase.OPEN if meteor else d.Phase.ARRIVAL),"single synchronized impact "+id)
	var rest: Vector3 = g.cam.rotation
	var dip := 0.
	var rebound := 0.
	var max_step := 0.
	for i in 48:
		var prev: Vector3 = g.cam.rotation
		lab._process(1./60.)
		var pitch: float = g.cam.rotation.x-rest.x
		max_step = maxf(max_step,g.cam.rotation.distance_to(prev))
		dip = minf(dip,pitch)
		rebound = maxf(rebound,pitch)
	print("CAMERA ",id," dip=",rad_to_deg(dip)," rebound=",rad_to_deg(rebound))
	require(dip<-.012 and rebound>0. and rebound<absf(dip) and max_step<.016,"smooth dip and smaller rebound "+id)
	require(g.cam.rotation.is_equal_approx(rest) and not lab.is_processing(),"settled camera "+id)


func camera_control() -> void:
	await play("meteor")
	var rest: Vector3 = g.cam.rotation
	var at: Vector3 = g.body.position
	var samples: Array[Vector3] = []
	for fps in [30,60,144]:
		lab.impact(at,1.)
		for i in int(fps/6.):
			lab._process(1./fps)
		samples.append(g.cam.rotation)
		lab.stop_impact()
	require(samples[0].is_equal_approx(samples[1]) and samples[0].is_equal_approx(samples[2]),"same shake at 30 60 144 fps")
	lab.impact(at+Vector3.RIGHT*30.,1.)
	require(not lab.is_processing(),"distant impact attenuated")
	lab.impact(at,1.)
	lab._process(.06)
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(90.,-50.)
	g.action(mouse)
	var turn := Vector3(-mouse.relative.y,-mouse.relative.x,0.)*.00235
	key(KEY_J)
	require(g.cam.rotation.is_equal_approx(rest+turn) and not lab.is_processing(),"replay preserves manual turn")
	lab.impact(at,1.)
	lab._process(.06)
	key(KEY_BACKSPACE)
	require(g.cam.rotation.is_equal_approx(rest+turn) and not lab.is_processing(),"defeat releases camera")
	g.effects.shake(g.cam.position,.024)
	for i in 30:
		await physics_frame
	require(is_zero_approx(g.cam.h_offset) and is_zero_approx(g.cam.v_offset),"no leftover pistol offset in preview")
	key(KEY_J)
	key(KEY_TAB)
	require(until("stuck"),"third person contact")
	for i in 3:
		await process_frame
	require(not g.body.first_person and g.cam.rotation.x<rest.x+turn.x,"live third person dip")
	key(KEY_BRACKETRIGHT)
	require(d.preview!=lab and not lab.is_processing() and lab.impact_angles==Vector3.ZERO,"switch releases previous camera")


func _run() -> void:
	if not OS.get_cmdline_user_args().has("--op"):
		quit(1)
		return
	var world = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	root.add_child(world)
	for i in 8:
		await physics_frame
	g = world.campaign
	d = g.duel
	require(g.op.active and g.state.path=="" and g.page=="op_studio","isolated startup")
	key(KEY_ENTER)
	key(KEY_ENTER)
	await physics_frame
	require(d.preview and d.preview.move_id=="charge" and g.page=="","OP menu to first take")
	key(KEY_BRACKETRIGHT)
	await physics_frame
	require(d.preview.move_id=="spike","next move via bracket")
	key(KEY_TAB)
	for i in 3:
		await physics_frame
	require(not g.body.first_person,"third person in land trial")
	key(KEY_MINUS)
	require(d.preview.monitor.visible,"review filter")
	key(KEY_ESCAPE)
	await physics_frame
	require(d.kind<0 and d.preview==null and g.page=="op_badger","leave and release")
	for id: String in g.op.Rehearsal.MOVES:
		await play(id)
		key(KEY_L)
		var h: float = g.life.health
		var rot: Vector3 = g.cam.rotation
		var peak := 0.
		for step in 2400:
			d.tick(1./60.)
			if lab.player.mode=="jump":
				peak = maxf(peak,d.actor.position.y-lab.player.water.y)
			if lab.finished:
				break
		require(lab.finished and not lab.looping and g.cam.rotation.is_equal_approx(rot) and g.life.health==h and g.state.path=="" and not g.state.crab_won,"single take "+id)
		match id:
			"charge": require(count("落刺")>0 and count("分段","直冲")>=1 and count("撞岩")+count("碎刺")==1,"first impact ends the charge")
			"wall": require(count("撞岩")==1 and count("分段","晕头转向")==1,"real wall stun")
			"spike": require(count("碎刺")==1 and count("撞岩")==0 and count("分段","晕头转向")==1,"first phase thorn stun")
			"ball": require(count("碎刺")>0 and count("撞岩")>0 and (lab.player.bumps>=12 or lab.player.roll_time==10.),"combined impacts")
			"bare":
				require(count("撞岩")+2*count("碎刺")==lab.player.bumps and (lab.player.bumps>=12 or lab.player.roll_time==10.) and count("掉刺")>=2 and count("分段","晕头转向")==1,"empty start stun")
				var lane: Dictionary = lab.arena.sweep(d.MOUNTAIN,Vector3.RIGHT*11.8,false)
				var valid := 0
				for goal: Vector3 in lab.arena.targets:
					if not lab.arena.sweep(d.MOUNTAIN,goal-d.MOUNTAIN,false).is_empty():
						valid += 1
				require(lane.is_empty() and valid==6,"body sweep across six groups and east exit")
			"gun": require(count("预计命中","鱼弹")==3 and count("发射")==3,"three predicted waves")
			"side","cut": require(count("预计命中")==1,"one predicted strike "+id)
			"meteor","pool","seal": require(count("接地")==1 and not d.ring.visible,"single impact "+id)
			"leap": require(count("接地","跃砸")==1,"single leap impact")
			"hops": require(count("接地","蹦砸")==3,"three hop impacts")
			"sea","rise": require(peak>=4. and peak<=5. and count("预计命中")==0 and count("分段","回落压浪")==1,"harmless breach "+id)
			"ebb": require(not d.actor.visible and count("预计命中")==0,"submerged exit")
		key(KEY_J)
		require(lab.take==2 and not lab.finished,"instant replay "+id)
		key(KEY_L)
		require(until("end"),"second completion "+id)
		for j in 86:
			d.tick(1./60.)
		require(lab.take==3 and not lab.finished,"loop "+id)
	await camera_control()
	for id in ["meteor","pool","rise","sea"]:
		await flight(id)
	# Confirm that visible layers and their events agree, including mid-effect restarts.
	for id in ["rise","sea"]:
		await play(id)
		var water = lab.player.splash
		if id=="rise":
			for j in 83:
				d.tick(1./60.)
			require(water.boiling.multimesh.visible_instance_count>0 and water.circles.multimesh.visible_instance_count>0 and not d.actor.visible and water.sound_index>0,"bubbles precede "+id)
		else:
			require(lab.player.mode=="jump" and water.sound_index==0 and count("气泡")==0,"paid immediate breach")
		require(until("jump") and count("水柱","破水")==1 and not water.boiling.visible,"one launch "+id)
		for j in 21:
			d.tick(1./60.)
		require(water.sheets[1].visible and water.sheets[2].visible and water.droplets.visible and d.actor.visible,"column and crown "+id)
		require(until("wash") and count("水柱","回落")==1 and not water.sheets[1].visible and water.sheets[2].visible,"low re-entry fan "+id)
		require(until("end" if id=="sea" else "wade") and not water.droplets.visible and not water.sheets[3].visible,"spray drains "+id)
	await play("rise")
	require(until("jump"),"breach before dawn")
	var spray = lab.player.splash
	key(KEY_BACKSLASH)
	require(not spray.is_visible_in_tree() and lab.player.splash==null and count("水柱","回落")==0,"sunrise clears airborne water")
	await play("meteor")
	require(until("falling"),"preparing dry landing")
	for j in 56:
		d.tick(1./60.)
	var shore = lab.player.splash
	require(shore and not shore.dust.visible and count("扬尘")==0,"no dust before contact")
	require(until("stuck") and shore.dust.visible and shore.droplets.visible and count("扬尘")==1 and count("接地")==1,"dust on single contact")
	for j in 135:
		d.tick(1./60.)
	require(not shore.dust.visible and not shore.droplets.visible and d.phase==d.Phase.OPEN,"clear view while stuck")
	key(KEY_J)
	require(not shore.is_visible_in_tree() and lab.player.splash==null,"restart clears sand")
	await play("pool")
	require(until("stuck") and count("扬尘")==0 and lab.player.splash==null,"water landing has no dust")
	await play("spike")
	var stake: Vector3 = lab.player.spikes[0].node.position
	g.body.position = stake
	for j in 16:
		d.tick(.016667)
	require(count("预计命中","毒刺 · 中毒")==1,"thorn edge triggering")
	g.body.position += Vector3.RIGHT
	d.tick(.016667)
	g.body.position = stake
	d.tick(.016667)
	require(count("预计命中","毒刺 · 中毒")==2,"leave then re-enter")
	key(KEY_BACKSLASH)
	d.tick(.016667)
	require(count("预计命中","毒刺 · 中毒")==2,"no contact after clear")
	await play("gun")
	require(until("shot"),"live fish")
	key(KEY_BACKSLASH)
	require(until("end") and count("预计命中","鱼弹")==0,"no projectile after dawn")
	await play("rise")
	key(KEY_BACKSLASH)
	require(lab.finished and not d.actor.visible and count("分段","破水跃起")==0,"dawn before breach")
	await play("meteor")
	require(until("falling"),"meteor airborne")
	key(KEY_BACKSLASH)
	require(until("end") and count("接地")==0 and not d.actor.visible,"harmless fall at dawn")
	await play("seal")
	g.body.position = lab.player.point+Vector3.RIGHT*3.
	for j in 160:
		d.tick(1./60.)
	d.dodge()
	require(until("pull") and count("闪避","落印")==1 and count("预计命中","落印")==0,"seal dodge")
	key(KEY_J)
	require(lab.player.mode=="lift" and d.phase==d.Phase.TELL and not d.ring.visible,"replay during impact")
	await play("meteor")
	require(until("stuck") and lab.player.dunes.size()==1,"sand attached")
	var focus: Vector3 = d.actor.position+Vector3.UP
	# The chasing meteor lands on the target, so the camera can end up straight above
	# the crab: aim with an up vector that is not the view direction.
	var toward: Vector3 = focus-g.cam.global_position
	g.cam.look_at(focus, Vector3.FORWARD if absf(toward.normalized().dot(Vector3.UP))>.9 else Vector3.UP)
	require(d.hit().is_finite() and count("试击","反击命中")==1,"counter without actual damage")
	key(KEY_SEMICOLON)
	key(KEY_SEMICOLON)
	require(lab.pending and d.phase==d.Phase.OPEN,"finish counter before transition")
	require(until("lift") and count("半血")==1,"once across half")
	var p: Vector3 = lab.player.point
	require(lab.in_disc(p,5.,p+Vector3.RIGHT*4.99) and lab.in_disc(p,5.,p+Vector3.RIGHT*5.) and not lab.in_disc(p,5.,p+Vector3.RIGHT*5.01) and not lab.in_disc(p,5.,p+Vector3.UP*4.),"4.99 / 5.00 / 5.01 and other floor")
	g.body.position = p+Vector3.RIGHT*3.
	require(until("end") and count("接地","落印")==1 and count("预计命中","落印")==1,"one seal, harmless rain")
	await play("seal")
	var cancelled_water = lab.player.stamp
	key(KEY_BACKSLASH)
	require(not cancelled_water.screen.visible and g.drag_scale()==1.,"dawn clears sea tint and slow immediately")
	require(until("end") and count("接地")==0 and d.actor.visible==false,"dawn preempts slam")
	await play("sea")
	key(KEY_BACKSLASH)
	require(not lab.player.retreat,"paid stays")
	await play("cut")
	require(until("blade"),"live blade")
	key(KEY_BACKSPACE)
	require(until("end") and count("预计命中")==0 and not g.state.crab_won,"defeat clears projectile, no reward")
	await play("charge")
	require(until("run"),"first charge")
	require(until("stun"),"impact before half transition")
	lab.player._drop(d.MOUNTAIN+Vector3.FORWARD*3.,true)
	var remaining: int = lab.player.spikes.size()
	key(KEY_SEMICOLON)
	require(until("tell") and lab.player.rolling and lab.player.spikes.size()==remaining,"retained thorns across transition")
	key(KEY_BACKSLASH)
	require(lab.player.spikes.is_empty(),"manual clear")
	g.op.apply("op_boat")
	for i in 4:
		await physics_frame
	require(d.preview==null and d.kind==-1 and d.get_child_count()==0 and g.state.path=="","clean handoff to 07")
	if not bad:
		print("BOSS-PREVIEW-CHECK PASS")
	quit(int(bad))
