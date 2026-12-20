extends RefCounted
## Only the F5 walker uses this vertical motion. F6 keeps the shore host's stamina rules.
const Canoe := preload("res://scripts/vehicles/canoe.gd")
const FULL := 10.
const KICK_COST := 1.
const SWIM_DEPTH := .25
const HEAD := 1.8
const SINK_LIMIT := 1.94
const GRAVITY := 15.
const DROWN_RATE := 12.5
const KICK_COOLDOWN := .35
var run
var stamina := FULL
var submerged := false
var depth := 0.
var kick_cd := 0.
var footing_time := 0.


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
	if jump and not swimming and (planted or on_deck):
		body.velocity.y = 6.6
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
		run.life.hurt()
		run.life.health = maxf(0.,run.life.health-DROWN_RATE*dt)
		if run.life.health<=0.:
			run.die()

