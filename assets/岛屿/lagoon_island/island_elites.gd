extends RefCounted
## Island-only population rules. Site owns the shared hitbox, motion and landing.
const Wildlife := preload("res://scripts/prototype/shore_wildlife.gd")
const Habitat := Wildlife.Habitat
const Spawn := Wildlife.SpawnPoint
const Motion := Wildlife.Motion
const CAVE := {
	"west":Vector2(-37,-22), "east":Vector2(-23,-26), "deep":Vector2(-36,-34),
}
const RIDGES := {
	"west_ridge":[Vector2(-48,-2),Vector2(-45,-3),Vector2(-43,-2),Vector2(-50,-2)],
	"east_ridge":[Vector2(-17,-9),Vector2(-15,-9),Vector2(-14,-10),Vector2(-18,-8)],
}
const RESPAWN := 56.
const HP := preload("island_state.gd").BADGER_HP
const WINDUP := .40
const ROLL_SPEED := 8.
const ROLL_REACH := .96
const ROLL_RANGE := 5.9
const ALERT := 8.5
const ENGAGE := 7.10
const DEN_RADIUS := 10.
var run
var fauna
var dens := {}
var keys := {}
var serial := 0


func clear() -> void:
	for den in dens.values():
		var site: Wildlife.Site = den.site
		site.brace_body.collision_layer = 0
		site.hurtbox.collision_layer = 0
		site.root.hide()
		site.root.queue_free()
		site.habitat.queue_free()
		fauna._sites.erase(site)
	dens.clear()
	keys.clear()


func _ground(xz: Vector2, cave: bool) -> Vector3:
	var at := Vector3(xz.x,10.3,xz.y)
	var hit: Dictionary = run.ray(at+Vector3.UP*(1.2 if cave else 33.),at-Vector3.UP*2.)
	if not hit or hit.collider.name!="Terrain_Body" or hit.normal.y<.87:
		return Vector3.INF
	var feet: Vector3 = hit.position
	if absf(feet.y-10.3)>1.85 or feet.y<run.angling.water_level(feet)+.12:
		return Vector3.INF
	if fauna._near_camp(feet) or feet.distance_to(run.POSES[5][0])<8.:
		return Vector3.INF
	if not cave and Vector2(feet.x+30.4,feet.z+30.4).length()<15.:
		return Vector3.INF
	var roof: Dictionary = run.ray(feet+Vector3.UP*1.4,feet+Vector3.UP*25.)
	if cave==roof.is_empty():
		return Vector3.INF
	for side in [Vector3.ZERO,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		var near: Vector3 = feet+side*.68
		var base: Dictionary = run.ray(near+Vector3.UP*1.46,near-Vector3.UP*.48)
		if not base or absf(base.position.y-feet.y)>.38 or base.normal.y<.72 or base.position.y<run.angling.water_level(base.position)+.08:
			return Vector3.INF
		if not fauna._move_path_clear(feet,base.position,.19):
			return Vector3.INF
	return feet


func populate(host, wildlife) -> void:
	if not dens.is_empty() or not wildlife.ready_island:
		return
	run = host
	fauna = wildlife
	for key in CAVE:
		_add(key,_ground(CAVE[key],true),0)
	for key in RIDGES:
		var record: Dictionary = run.state.elites.get(key,{})
		var pool: Array = RIDGES[key]
		var offset := int(record.get("index",fauna._rng.randi_range(0,pool.size()-1)))
		for j in pool.size():
			var idx := (offset+j)%pool.size()
			var point := _ground(pool[idx],false)
			if point.is_finite():
				_add(key,point,idx)
				break
	sync()


func _add(key: String, home: Vector3, index: int) -> void:
	if not home.is_finite():
		return
	var pen := Habitat.new()
	pen.collision_layer = 0
	pen.collision_mask = 0
	pen.monitoring = false
	pen.monitorable = false
	fauna.add_child(pen)
	pen.position = home
	var border := CollisionPolygon3D.new()
	border.rotation.x = PI*.5
	var points := PackedVector2Array()
	for i in 20:
		points.append(Vector2.from_angle(TAU*i/20.)*DEN_RADIUS)
	border.polygon = points
	pen.add_child(border)
	pen.read_outline()
	var marker := Spawn.new()
	marker.name = "Territory_"+key
	marker.position = home
	marker.species = Spawn.Species.BADGER
	marker.model_scale = 1.18
	fauna.add_child(marker)
	fauna._add_spawn_site(marker,pen)
	marker.queue_free()
	var site: Wildlife.Site = fauna._sites.back()
	site.name = "野外蜜獾"
	keys[site] = key
	var sign := Label3D.new()
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.pixel_size = .00315
	sign.font_size = 42
	sign.outline_size = 10
	sign.outline_modulate = Color("321e16")
	sign.position.y = site.living_bounds.end.y+.32
	sign.hide()
	site.root.add_child(sign)
	var record: Dictionary = run.state.elites.get(key,{})
	var den := {"roll":"","counter":false,"elapsed":0.,"left":0.,"axis":Vector3.ZERO,
		"site":site,"index":index,"sign":sign,"warn":0.,"back":false,"cool":float(record.get("cool",0.))}
	dens[key] = den
	fauna._spawn_site(site,fauna.now_ms)
	site.generation = int(record.get("generation",1))
	site.health = int(record.get("hp",HP))
	site.root.visible = site.health>0
	site.health_label.hide()
	if site.health==0:
		site.hurtbox.collision_layer = 0
		site.brace_body.collision_layer = 0


func sync() -> void:
	if dens.is_empty():
		return
	var saved := {}
	for key in dens:
		var den: Dictionary = dens[key]
		var site: Wildlife.Site = den.site
		saved[key] = {"index":den.index,"hp":site.health,"generation":site.generation,"cool":den.cool}
	run.state.elites = saved


func defeated(site: Wildlife.Site) -> void:
	if not keys.has(site):
		return
	var den: Dictionary = dens[keys[site]]
	_stop_roll(site,den)
	den.cool = RESPAWN
	den.warn = 0.
	den.back = false
	den.sign.hide()
	site.respawn_at = -1
	site.brace_body.collision_layer = 0
	site.hurtbox.collision_layer = 0
	# Save the cooldown in the very same transaction as both independent drops.
	sync()
	run.effects.collapse(site.model,PackedInt32Array([site.item,site.item]),true)


func hit(site: Wildlife.Site, before: int) -> void:
	serial += 1
	var key: String = keys[site]
	if site.health>0:
		site.aggressor = 1
		dens[key].warn = .76
		dens[key].back = false
		sync()
	run.island_event.emit(&"elite_hit",{"hit":serial,"home":key,"generation":site.generation,"before":before,"after":site.health})


func counter(site: Wildlife.Site) -> void:
	var den: Dictionary = dens[keys[site]]
	if den.roll.is_empty():
		den.counter = true


func _stop_roll(site: Wildlife.Site,den: Dictionary) -> void:
	den.roll = ""
	den.counter = false
	site.model.transform = Transform3D.IDENTITY
	site.move_speed = 0.


func _roll(site: Wildlife.Site,den: Dictionary,player: Vector3,dt: float) -> void:
	var pos := site.root.global_position
	site.motion = Motion.STALK
	if den.roll=="windup":
		den.elapsed += dt
		var curl := smoothstep(0.,WINDUP,den.elapsed)
		fauna.snap_facing(site,fauna._heading_of(fauna._flat_direction(pos,player)))
		site.model.scale = Vector3(1.,1.-.22*curl,1.-.32*curl)
		site.model.rotation.x = -.31*curl
		if den.elapsed+.00001<WINDUP:
			return
		den.roll = "rush"
		den.axis = -site.root.basis.z
		den.left = (player-pos).slide(Vector3.UP).length()+.72
		den.elapsed = 0.
		return
	if dt<=0.:
		return
	var step := minf(den.left,ROLL_SPEED*dt)
	var move: Dictionary = fauna._probe_land_step(site,pos,den.axis,step,step+.08,.22)
	if move.ok:
		var end: Vector3 = move.pos
		site.root.global_position = end
		den.left -= step
		den.elapsed += step
		# Curl around the middle of the visible animal, leaving the collision body upright.
		var center := site.living_bounds.get_center()
		var pose := Basis(Vector3.RIGHT,-.31-den.elapsed/maxf(.25,center.y)).scaled_local(Vector3(1.,.87,.62))
		site.model.transform = Transform3D(pose,center-pose*center)
		var closest := Geometry3D.get_closest_point_to_segment(player,pos,end)
		if closest.distance_to(player)<=ROLL_REACH and fauna._move_path_clear(closest,player,.08):
			run.damage(8.,den.axis,&"wild_badger")
		elif den.left>.001:
			return
	_stop_roll(site,den)
	site.attack_ready_at = fauna.now_ms+890


func _return_home(site: Wildlife.Site, den: Dictionary, dt: float) -> void:
	var here := site.root.global_position
	var home := site.home
	if here.distance_squared_to(home)<.45:
		den.back = false
		site.motion = Motion.IDLE
		site.wander_pause_until = fauna.now_ms+650
		return
	site.motion = Motion.WANDER
	fauna._step_land(site,fauna._flat_direction(here,home),1.85,dt,fauna.now_ms)


func tick(site: Wildlife.Site, dt: float, player: Vector3, actors: Dictionary) -> void:
	var den: Dictionary = dens[keys[site]]
	var now: int = fauna.now_ms
	if run.page in ["pause","saves","slot_detail","slot_confirm"]:
		return
	if site.health<=0:
		den.cool = maxf(0.,den.cool-dt)
		if den.cool<=0. and site.home.distance_squared_to(player)>8.*8.:
			fauna._spawn_site(site,now)
			site.health = HP
			sync()
		return
	var pos := site.root.global_position
	var distance := pos.distance_to(player)
	var near := distance<40.
	site.root.visible = near
	if not near and not site.aggressor and not den.back and not site.pounce_until:
		den.warn = 0.
		return
	# Track the player relative to the animal, even far below the den.
	var can_pursue: bool = near and run.duel.kind<0 and actors.has(1) and not fauna._near_camp(player)
	var visible_target: bool = can_pursue and distance<ALERT and absf(player.y-pos.y)<1.6 and fauna._move_path_clear(pos,player,.09)
	if den.back and visible_target and distance<ENGAGE:
		den.back = false
	if not can_pursue:
		if den.counter or not den.roll.is_empty():
			_stop_roll(site,den)
		if site.aggressor:
			den.back = true
		site.aggressor = 0
		den.warn = 0.
	var sign: Label3D = den.sign
	sign.hide()
	if site.pounce_until:
		fauna._advance_leap(site,now,dt,actors)
	elif den.back:
		_return_home(site,den,dt)
	elif site.slide_until>now:
		fauna._slide(site,now,dt)
	elif site.aggressor:
		site.motion = Motion.CHASE
		sign.show()
		sign.modulate = Color("ff9c66")
		sign.text = "蜜獾   %d / %d"%[site.health,HP]
		var wants_roll: bool = den.counter or (distance>=3. and distance<ROLL_RANGE)
		if not den.roll.is_empty():
			_roll(site,den,player,dt)
		elif wants_roll and now>=site.attack_ready_at and fauna._move_path_clear(pos,player,.09):
			den.counter = false
			den.roll = "windup"
			den.elapsed = 0.
			_roll(site,den,player,0.)
		else:
			fauna._contact(site,player,now)
			if not (visible_target and distance>1.52 and distance<3. and fauna._begin_leap(site,player,now,1,-1,.58)):
				fauna._hunt(site,1,player,2.42,8,now,dt)
	elif visible_target:
		if den.warn==0.:
			run.sound.play_at(site.item,pos)
		den.warn += dt
		site.motion = Motion.STALK
		fauna.steer_toward(site,fauna._heading_of(fauna._flat_direction(pos,player)),0.,dt)
		sign.show()
		sign.modulate = Color("ffda80")
		sign.text = "！ 蜜獾领地"
		sign.position.y = site.living_bounds.end.y+.32+.055*sin(minf(1.,den.warn*2.)*PI)
		if den.warn>=.75 and distance<ENGAGE:
			site.aggressor = 1
			site.attack_ready_at = maxi(now+180,site.attack_ready_at)
	else:
		den.warn = 0.
		fauna._tick_wander(site,now,dt,.74,1.28)
	site.move_speed = pos.distance_to(site.root.global_position)/maxf(dt,.001)
