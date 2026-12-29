extends RefCounted
## Only the F5 walker uses this vertical motion. F6 keeps the shore host's stamina rules.
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const FULL := 10.
const KICK_COST := 1.
const SWIM_DEPTH := .25
const HEAD := 1.8
const SINK_LIMIT := 1.94
const GRAVITY := 15.
const FLIGHT := .70
const Chart := preload("island_chart_meta.gd")
const SHELF: Image = preload("board_zone.res")
const HOLD := .18
const LIFT_TIME := .12
const BIG_FLIGHT := 80./60.
# Extra vertical speed spread over the ascent, calibrated against the 60 Hz short jump.
const LIFT := 5.78
var can_extend := false
var extended := false
var flight_time := FLIGHT
var air := -1.
var beached := false
const DROWN_RATE := 12.5
const KICK_COOLDOWN := .35
var run
var stamina := FULL
var submerged := false
var depth := 0.
var kick_cd := 0.
var footing_time := 0.


func board_level(at: Vector3) -> float:
	# Keep the original 6 cm stance on the 8 cm sea surface.
	return run.angling.water_level(at)-.02


func shallow_at(at: Vector3) -> bool:
	if is_finite(run.angling._spring_level(at)):
		return true
	var size := SHELF.get_width()
	var uv := Chart.world_to_uv(at)
	var cell := ((uv-Vector2(.5,.5))*float(SHELF.get_meta("chart_cells")) + Vector2.ONE*size*.5).floor()
	return Rect2(Vector2.ZERO, Vector2.ONE*size).has_point(cell) and SHELF.get_pixel(int(cell.x),int(cell.y)).r>.5


func board_water(at: Vector3, airborne := false) -> bool:
	var y := board_level(at)
	if not airborne and at.y-y>.46:
		return false
	# Sample from the surface, not from above the rider (cave roofs and piers).
	var surface := Vector3(at.x,y,at.z)
	var hit: Dictionary = run.ray(surface+Vector3.UP*.28,surface-Vector3.UP*.1)
	return hit.is_empty() or hit.position.y <= y+.02


func reset_board() -> void:
	air = -1.
	can_extend = false
	extended = false
	flight_time = FLIGHT


func board_step(dt: float, jump: bool) -> void:
	var body: Player = run.body
	if air<0.:
		if jump and body.position.y<=board_level(body.position)+.04:
			air = 0.
			can_extend = true
			body.velocity.y = GRAVITY*FLIGHT*.5
			run.sound.play_at("splash_small",body.position,-9.)
		else:
			body.velocity.y = minf(0.,body.velocity.y-GRAVITY*dt)
			return
	if body.is_on_ceiling():
		can_extend = false
		extended = false
		flight_time = minf(flight_time,air+sqrt(2.*maxf(0.,body.position.y-board_level(body.position))/GRAVITY))
	if can_extend:
		if not Input.is_action_pressed("jump"):
			can_extend = false
		elif air+dt>=HOLD:
			can_extend = false
			extended = true
			flight_time = BIG_FLIGHT
	if extended:
		var portion := clampf(air+dt-HOLD,0.,LIFT_TIME)-clampf(air-HOLD,0.,LIFT_TIME)
		body.velocity.y += LIFT*portion/LIFT_TIME
	air += dt
	body.velocity.y -= GRAVITY*dt


func place_board() -> void:
	var body: Player = run.body
	var level := board_level(body.position)
	var on_water := board_water(body.position,air>=0.)
	if run.skiff.mode!=0 or (on_water and not run.vehicles.board_allowed(body.position)):
		run.ride = false
		run.notice("冲浪板已收回" if run.skiff.mode!=0 else "进入深海  ·  冲浪板收回")
		return
	if body.is_on_floor() and (not on_water or body.position.y>level+.02):
		if not beached:
			beached = true
			reset_board()
			run.burst = 0.
			run.notice("冲浪板搁浅  ·  R 收板，再按 R 骑车" if run.state.scooter_owned else "冲浪板搁浅  ·  R 收板")
	elif on_water and (air<0. or (body.position.y<=level and body.velocity.y<=0.)):
		beached = false
		body.position.y = level
		body.velocity.y = 0.
		if air>=0.:
			run.sound.play_at("splash_small",body.position,-5.)
			for side in [-1.,1.]:
				run.art.splash(run,body.position+run.cam.basis.x*side*.32,"adefff",1.5)
			reset_board()
	var u := board_progress()
	var rotation := smoothstep(.06,.92,u)*TAU
	run.board.position = body.position+Vector3.UP*(.052-.28*sin(u*PI))
	run.board.basis = Basis(Vector3.UP,body.avatar.rotation.y if run.controls.vehicle_third or beached else run.cam.rotation.y)*Basis(Vector3.BACK,rotation)


func board_progress() -> float:
	# Stretch only the remaining turn when the hold threshold is crossed.
	var u := air/FLIGHT
	if air>HOLD:
		u = lerpf(HOLD/FLIGHT,1.,clampf((air-HOLD)/maxf(.001,flight_time-HOLD),0.,1.))
	return clampf(u,0.,1.)


func reset() -> void:
	stamina = FULL
	submerged = false
	depth = 0.
	kick_cd = 0.
	footing_time = 0.


func _depth(body: Player) -> float:
	return run.angling.water_level(body.position)-body.position.y


func vertical(dt: float, jump: bool) -> void:
	var body: Player = run.body
	var deck: bool = run.skiff.mode==1
	var boat: Canoe = run.skiff.boat
	depth = 0. if deck or run.ride else _depth(body)
	var swimming := depth>=SWIM_DEPTH
	var planted: bool = body.is_on_floor() or run.camp.on_crown
	var on_deck: bool = deck and boat.is_over_deck(body.position) and body.velocity.y<=.1
	var settled := swimming and body.velocity.y<=.8
	body.advance_braces(dt,settled or (not swimming and (planted or on_deck)))
	kick_cd = maxf(0.,kick_cd-dt)
	if run.ride:
		board_step(dt,jump and not beached)
		return
	if jump and not swimming and (planted or on_deck):
		body.velocity.y = 4.9 if run.vehicles.mounted else 6.6
		return
	if jump and settled and kick_cd<=0.:
		var assisted: bool = run.data.boat and body.try_boat_brace(depth,boat)
		if assisted or stamina>=KICK_COST:
			if not assisted:
				stamina -= KICK_COST
			kick_cd = KICK_COOLDOWN
			# Guarantee clearance from the deepest permitted position with one kick.
			var clearance := 1.08 if assisted else .82
			body.velocity.y = maxf(6.6,sqrt(2.*GRAVITY*(minf(depth,SINK_LIMIT)+clearance)))
			run.island_event.emit(&"water_kick",{"boat":assisted,"stamina":stamina})
			return
	if settled:
		var target := clampf((depth-SINK_LIMIT)*4.6,-1.45,.75)
		body.velocity.y = move_toward(maxf(body.velocity.y,-2.2),target,dt*18.)
		# Never sink past the reach of a kick, even on a long frame.
		body.velocity.y = maxf(body.velocity.y,minf(0.,(depth-SINK_LIMIT)/maxf(.001,dt)))
	else:
		body.velocity.y -= GRAVITY*dt


func _supported(body: Player) -> bool:
	if run.ride or run.skiff.mode==2 or body.velocity.y>.22:
		return false
	var boat: Canoe = run.skiff.boat
	var deck: bool = run.skiff.mode==1 and boat.is_over_deck(body.position)
	if not deck and (not body.is_on_floor() or depth>.025):
		return false
	var p := body.position
	var floor_hit: Dictionary = run.ray(p+Vector3.UP*.10,p-Vector3.UP*.16,1 | Canoe.HULL_LAYER)
	if not floor_hit or floor_hit.normal.y<.6:
		return false
	if floor_hit.collider==boat:
		return deck
	return floor_hit.position.y>=run.angling.water_level(floor_hit.position)-.025


func tick(dt: float) -> void:
	if run.busy() or run.map.voyage.book.visible:
		if submerged:
			run.life.hurt()
		return
	var body: Player = run.body
	var before := depth
	depth = _depth(body) if run.skiff.mode==0 and not run.ride else 0.
	# One small burst as the feet cross the surface. Bobbing, climbing and
	# changing view never retrigger the water sound.
	var entering := before<.08 and depth>=.08 and body.velocity.y< -1.8
	var leaving := before>=.08 and depth<.08 and body.velocity.y>1.8
	if (entering or leaving) and run.skiff.mode==0 and not run.ride:
		var at := body.position+Vector3.UP*depth
		run.art.splash(run,at,"bcece8",3.3 if entering else 2.6,.34)
		var splash: AudioStreamPlayer3D = run.sound.play_at("splash_small",at,-5. if entering else -8.,8.)
		if splash:
			splash.pitch_scale = .83 if entering else 1.08
	body.swimming = depth>=SWIM_DEPTH and body.velocity.y<=.8
	if stamina<FULL:
		footing_time = footing_time+dt if _supported(body) else 0.
		if footing_time>=.045:
			stamina = FULL
			footing_time = 0.
	# The physical crown, never the shoulder camera, determines immersion.
	submerged = depth>HEAD if submerged else depth>HEAD+.035
	if submerged:
		run.lose_health(DROWN_RATE*dt,&"drowning")
		if run.life.health<=0.:
			run.die()

