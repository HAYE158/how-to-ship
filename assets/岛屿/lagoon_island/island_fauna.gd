extends "res://scripts/prototype/shore_wildlife.gd"
## Island adapter. The prototype owns each roaming animal's steering, gait and predation.
const PACKS := [Vector2(48,-19),Vector2(62,34),Vector2(-81,13),Vector2(-73,58)]
const Features := preload("island_features.gd")
## Ticket 07 §08: species that attack the player also hurt on touch while they are hunting the player.
## Bosses keep their own body contact.
## Test values, pending playtest.
const AGGRESSIVE := [Item.FOX_MEAT,Item.BADGER_MEAT]
var elites := preload("island_elites.gd").new()
const BADGER_MELEE := {Item.FIELD_KNIFE:22,Item.WOODEN_STICK:18,Item.BASEBALL_BAT:30}
const CONTACT_RADIUS := .85
const CONTACT_HEIGHT := .9
const CONTACT_DAMAGE := 5.
const CONTACT_COOLDOWN_MS := 1000
var host
var marine: Array[Dictionary] = []
var selected := {}
var ready_island := false
var stun := 0.
var poison := 0.
var poison_beat := 0.
var slide_dir := Vector3.ZERO
var camera_roll := 0.
var shells := 0
var jellies := 0
var now_ms := 0
var _clock := 0.
var practice_fox: Site
var practice_until := 0


func setup(controller) -> void:
	host = controller
	_water_depth = func(p: Vector3): return -p.y
	_camp_points = PackedVector3Array([host.FIRE,host.HUT])
	_rng.seed = 825
	creature_attack.connect(_attacked)


func _attacked(species: String, _id: int, at: Vector3, amount: int) -> void:
	var attacker := at
	var best := INF
	for site in _sites:
		if site.health>0 and site.name==species:
			var dist := site.root.position.distance_squared_to(at)
			if dist<best:
				attacker = site.root.position
				best = dist
	var power := amount
	var source := &"animal"
	if species=="狐狸":
		power = 12 if amount==FOX_LANDING else 7
		source = &"fox_pounce" if amount==FOX_LANDING else &"fox_bite"
	elif species=="野外蜜獾":
		power = 11 if amount==FOX_LANDING else 8
		source = &"wild_badger"
	host.damage(power,attacker.direction_to(at),source)


func _surface_at(pos: Vector2) -> Dictionary:
	var cast := Vector3(pos.x,0,pos.y)
	var ground: Dictionary = host.ray(cast+Vector3.UP*42.,cast-Vector3.UP*2.)
	if not ground or ground.normal.y<.78 or ground.collider.name!="Terrain_Body":
		return {}
	return ground


func _grass(center: Vector2) -> void:
	var pen := Habitat.new()
	pen.collision_layer = 0
	pen.collision_mask = 0
	pen.monitoring = false
	pen.monitorable = false
	pen.respawn_seconds = 30.
	pen.position = Vector3(center.x,0,center.y)
	add_child(pen)
	var border := CollisionPolygon3D.new()
	border.rotation.x = PI*.5
	border.polygon = PackedVector2Array([Vector2(-13,-13),Vector2(-13,13),Vector2(13,13),Vector2(13,-13)])
	pen.add_child(border)
	pen.read_outline()
	for j in 4:
		for trial in 50:
			var spot := center+Vector2.from_angle(j*1.57+trial*.54)*minf(9.,float(j)*1.51+trial*.45)
			var ground := _surface_at(spot)
			if not ground or ground.position.y<.6 or _near_camp(ground.position):
				continue
			var marker := SpawnPoint.new()
			marker.name = "Roamer"+str(_sites.size())
			marker.position = ground.position
			marker.species = SpawnPoint.Species.FOX if j==0 else SpawnPoint.Species.RABBIT
			marker.model_scale = 1.22 if j else 1.06
			add_child(marker)
			_add_spawn_site(marker,pen)
			marker.queue_free()
			var site: Site = _sites.back()
			_spawn_site(site,now_ms)
			site.root.position = ground.position
			site.home = ground.position
			site.wander_goal = site.home
			site.health_label.hide()
			break


func _pick_spawn_point(site: Site) -> bool:
	if site.generation>0 and site.item!=Item.BADGER_MEAT and super._pick_spawn_point(site):
		return true
	site.root.global_position = site.initial_transform.origin
	snap_facing(site,_rng.randf_range(-PI,PI))
	return true


func _within_roaming_area(site: Site, point: Vector3) -> bool:
	if elites.keys.has(site) and (site.aggressor or elites.dens[elites.keys[site]].back):
		return true
	return super._within_roaming_area(site,point)


func _probe_land_step(site: Site, position: Vector3, direction: Vector3, step_dist: float, look_dist: float, margin: float) -> Dictionary:
	var result := super._probe_land_step(site,position,direction,step_dist,look_dist,margin)
	if result.ok and elites.keys.has(site):
		var next: Vector3 = result.pos
		if next.y<host.angling.water_level(next)+.08:
			return {"ok":false}
	return result


func _shore() -> void:
	# Sample wet sand on rays from the lagoon and from outside the island.
	var locations: Array[Vector3] = []
	for i in 120:
		var direction := Vector2.from_angle(i*2.39996)
		var base := Vector2(2.,14.)
		var inner := i%2==0
		for n in 84:
			var p := base+direction*((7.+n*.64) if inner else (153.-n*1.48))
			var hit := _surface_at(p)
			if not hit or hit.position.y<.026 or hit.position.y>1.09:
				continue
			var at: Vector3 = hit.position
			if at.distance_to(host.PIER)<5. or at.distance_to(host.FIRE)<6. or at.distance_to(host.Duel.BEACH)<3.2:
				continue
			var close := false
			for other in locations:
				if other.distance_to(at)<2.9:
					close = true
					break
			if close:
				continue
			locations.append(at)
			break
		if locations.size()>=40:
			break
	for j in locations.size():
		var jelly := j%4==1
		var id := Item.JELLYFISH if jelly else Item.SCALLOP_SHELL
		var node: Node3D = host.art.item(self,id,.49 if jelly else .122)
		node.position = locations[j]
		node.rotation.y = 2.4*j
		var gait := MotionRig.new()
		if jelly:
			gait.bind(node,id,.8*j)
			jellies += 1
		else:
			shells += 1
		marine.append({"node":node,"home":node.position,"id":id,"phase":j*1.73,"gait":gait,"sleep":0.,"contact":false})


func _animate_shore(dt: float) -> void:
	var feet: Vector3 = host.body.position
	for entry in marine:
		var m: Node3D = entry.node
		if entry.sleep>0.:
			entry.sleep = maxf(0.,entry.sleep-dt)
			if entry.sleep<=0. and feet.distance_to(entry.home)<2.:
				entry.sleep = 2.
			continue
		m.visible = entry.home.distance_squared_to(feet)<60.*60.
		if not m.visible or entry.id!=Item.JELLYFISH:
			entry.contact = false
			continue
		var t: float = host.elapsed+entry.phase
		var drift: Vector3 = entry.home+Vector3(cos(t*.52)*.48,0,sin(t*.8)*.24)
		var hit: Dictionary = host.ray(drift+Vector3.UP*.42,drift-Vector3.UP*.6)
		if hit and hit.normal.y>.69:
			drift.y = maxf(.045,hit.position.y)
			m.position = m.position.lerp(drift,minf(1.,dt*4.))
		entry.gait.step(dt,MotionRig.State.WANDER,.31,0.,t)
		m.scale.y = 1.+.075*sin(t*4.2)
		var diff := feet-m.position
		var touched: bool = host.skiff.mode==0 and not host.ride and host.revival<=0. and diff.y<.25 and diff.y>-.29 and Vector2(diff.x,diff.z).length()<.57
		if touched and not entry.contact and stun<=0.:
			slide_dir = host.body.velocity.slide(Vector3.UP).normalized()
			if slide_dir.length_squared()<.5:
				slide_dir = -host.cam.basis.z.slide(Vector3.UP).normalized()
			stun = .8
			if poison<=0.:
				poison_beat = 1.
			poison = 5.
			host.bag.throwing = -1.
			host.angling.reset()
			host.tone(163,.41)
			host.art.splash(self,feet,"88fff3",1.42)
		entry.contact = touched


func _status(dt: float) -> void:
	stun = maxf(0.,stun-dt)
	if poison>0.:
		poison_beat -= dt
		poison = maxf(0.,poison-dt)
		if poison_beat<=.00001:
			poison_beat += 1.
			host.damage(2.,Vector3.ZERO,&"jellyfish")
	if stun>0. or camera_roll!=0.:
		camera_roll = -.23*sin(PI*pow(stun/.8,1.35))
		host.cam.rotation.z = camera_roll


func clear_status() -> void:
	host.food.clear()
	stun = 0.
	poison = 0.
	camera_roll = 0.
	host.cam.rotation.z = 0.


func _visuals() -> void:
	for site in _sites:
		site.model.visible = site.health>0
		site.hurtbox.collision_layer = HIT_LAYER if site.health>0 else 0
		site.health_label.hide()
		if site.health<=0:
			site.brace_body.collision_layer = 0
		if site.token!=site.rendered_token:
			_render_loot(site)
			if site.loot_visual:
				for tag in site.loot_visual.find_children("*","Label3D",true,false):
					tag.hide()


func engaged() -> bool:
	for site in _sites:
		if site.health>0 and site.aggressor!=0 and site.item in AGGRESSIVE and site.root.is_visible_in_tree():
			return true
	return false


func reset_pursuit() -> void:
	practice_fox = null
	practice_until = 0
	elites.clear()
	for site in _sites:
		if site.health<=0 or not (site.aggressor or site.pounce_until or site.slide_until or site.snap_until):
			continue
		_end_leap(site)
		site.aggressor = 0
		site.slide_until = 0
		site.snap_until = 0
		site.next_leap = 0
		site.root.position = site.home
		site.move_speed = 0.
		site.speed = 0.
		site.attack_ready_at = now_ms+800


func player_landing(site: Site, target: Vector3) -> Vector3:
	# Centre the animal just short of the player. Its head reaches the target
	# without placing the torso inside the player capsule.
	return target + _flat_direction(target,site.root.global_position)*.76


func _begin_leap(site: Site, aim: Vector3, now: int, target: int, prey := -1, rise := FOX_RISE) -> bool:
	var feet := player_landing(site,aim) if target>0 else aim
	return super._begin_leap(site,feet,now,target,prey,rise)


func _advance_leap(site: Site, now: int, dt: float, actors: Dictionary) -> bool:
	var landed := now>=site.pounce_until
	var changed := super._advance_leap(site,now,dt,actors)
	if landed and site.root.is_visible_in_tree():
		var feet := site.root.global_position
		host.effects.dust(feet,.54,.27,6,.32)
		host.sound.play_at("thump",feet,-11.,9.)
	return changed


func _spawn_site(site: Site, now: int) -> void:
	super._spawn_site(site,now)
	if site.health>0 and site.brace_body.collision_layer==0:
		_set_body_bounds(site,site.living_bounds)


func advance(dt: float) -> void:
	if not (host.page in ["pause","saves","slot_detail","slot_confirm"] or host.page.begins_with("op")):
		_clock += dt
	now_ms = roundi(_clock*1000.)
	if not ready_island:
		for center: Vector2 in PACKS:
			_grass(center)
		_shore()
		ready_island = true
	if host.page in ["pause","saves","slot_detail","slot_confirm"] or host.page.begins_with("op"):
		return
	var player: Vector3 = host.body.position
	if elites.dens.is_empty():
		host._wildlife()
	var actors := {1:[player]} if host.revival<=0. and not host.skiff.mode and not host.ride and host.rest<0 and not host.duel.preview else {}
	for site in _sites:
		if elites.keys.has(site):
			elites.tick(site,dt,player,actors)
			continue
		var near := site.root.position.distance_squared_to(player)<46.*46.
		site.root.visible = near
		if site.respawn_at>=0 and now_ms>=site.respawn_at:
			_spawn_site(site,now_ms)
		elif site.health>0:
			if site==practice_fox and now_ms<practice_until:
				site.motion = Motion.STALK
				continue
			if near or site.pounce_until>0 or site.aggressor!=0:
				if actors and site.habitat.contains(player) and not _near_camp(player):
					_contact(site,player,now_ms)
				_tick_animal(site,now_ms,dt,actors)
			else:
				site.move_speed = 0.
	_visuals()
	_status(dt)
	_animate_shore(dt)


func _contact(site: Site, player: Vector3, now: int) -> void:
	# Only an animal that is hunting the player hurts on touch. One cooldown covers both its bite and the bump,
	# and the bump is resolved first so a single touch never costs two hits.
	if not Features.FAUNA_CONTACT or not AGGRESSIVE.has(site.item) or site.aggressor==0 or site.pounce_until>0:
		return
	if host.revival>0. or host.burst>0. or host.skiff.mode!=0 or host.ride or host.rest>=0:
		return
	var at := site.root.global_position
	if now<site.attack_ready_at or _flat_distance_squared(at,player)>CONTACT_RADIUS*CONTACT_RADIUS or absf(player.y-at.y)>CONTACT_HEIGHT:
		return
	if not _move_path_clear(at,player,.08):
		return
	site.attack_ready_at = now+CONTACT_COOLDOWN_MS
	host.damage(CONTACT_DAMAGE,at.direction_to(player),&"contact")
	host.sound.play_at(site.item,at+Vector3.UP*.25)
	host.art.splash(self,player,"ffca54",1.5)


func take() -> void:
	if selected.has("site"):
		var site: Site = selected.site
		if site.token and site.loot.size()==1 and host.bag.receive(site.loot[0]):
			claim(site.token,now_ms)
			_visuals()
	else:
		var m: Node3D = selected.node
		if selected.sleep<=0. and host.bag.receive(selected.id):
			m.hide()
			selected.sleep = 60.
			selected.contact = false
	selected = {}


func _mark_landing(site: Site) -> void:
	if not elites.keys.has(site):
		super._mark_landing(site)


func tag_animal(index: int, ranged := false, multiplier := 1.) -> void:
	var site := _sites[index]
	if elites.keys.has(site):
		var power: int = roundi(host.sidearm.config.base_damage*multiplier) if ranged else BADGER_MELEE.get(host.bag.held(),0)
		strike_animal(index,power,ranged)
	else:
		damage(index,roundi((6 if site.item==Item.FOX_MEAT else 10)*(host.sidearm.damage_scale*multiplier if ranged else 1.)),1)
	_visuals()


func strike_animal(index: int, amount: int, ranged: bool) -> void:
	var site := _sites[index]
	if damage(index,amount,1) and ranged and site.health>0 and elites.keys.has(site):
		elites.counter(site)


func damage(index: int, amount: int, attacker := 0) -> bool:
	var site := _sites[index]
	var before := site.health
	var applied := super.damage(index,amount,attacker)
	if applied and elites.keys.has(site):
		elites.hit(site,before)
	if applied:
		host.sound.play_at(site.item,site.root.position+Vector3.UP*.25)
	return applied


func _spawn_loot(site: Site, loot: PackedInt32Array) -> void:
	# Keep rabbit corpses in the wildlife registry so a prowling fox can find them.
	if elites.keys.has(site):
		elites.defeated(site)
	elif site.item==Item.RABBIT:
		host.effects.collapse(site.model,loot,false,func(at: Vector3):
			site.root.position = at
			_place_corpse(site,loot))
	else:
		host.effects.collapse(site.model,loot,true)
		site.respawn_at = now_ms+site.respawn_delay_ms


func _place_corpse(site: Site, loot: PackedInt32Array) -> void:
	super._spawn_loot(site,loot)
	_visuals()
