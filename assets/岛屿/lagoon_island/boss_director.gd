extends Node3D
## Shared phase callbacks and world-space cues for preview, live encounters and passage.
const Summit := preload("boss_summit.gd")
const Signals := preload("boss_signals.gd")
const Badger := preload("boss_badger.gd")
const General := preload("boss_general.gd")
var run
var duel
var arena: Summit
var cues: Signals
var player
var move_id := ""
var take := 0
var segment := 0
var looping := true
var finished := false
var half := false
var pending := false
var status := ""
var events: Array[Dictionary] = []
var seen := {}
var elapsed := 0.
var trace_clock := 0.
var impact_age := 0.
var impact_gain := 0.
var impact_side := 0.
var impact_angles := Vector3.ZERO


# One low, damped pitch impulse with a smaller, delayed roll. Apply the
# difference each render frame so turning and firearm recoil stay intact.
func impact(at: Vector3, strength: float) -> void:
	stop_impact()
	var delta: Vector3 = at-run.body.position
	impact_gain = strength*(1.-smoothstep(3.,24.,delta.length()))
	if impact_gain<=0.:
		return
	var side := delta.dot(run.cam.basis.x)
	impact_side = (-1. if side<0. else 1.)*lerpf(.42,1.,smoothstep(0.,4.,absf(side)))
	impact_age = 0.
	set_process(true)


func stop_impact() -> void:
	set_process(false)
	if impact_angles!=Vector3.ZERO:
		run.cam.rotation -= impact_angles
		run.cam.rotation.x = clampf(run.cam.rotation.x,-1.5,1.5)
		impact_angles = Vector3.ZERO
	impact_gain = 0.


func _process(dt: float) -> void:
	if run.busy():
		return
	impact_age += dt
	var t := impact_age
	if t>=.72:
		stop_impact()
		return
	# Ramp up from zero velocity over the first few frames, then ring down.
	var phase := t-.025*(1.-exp(-t/.025))
	var gain := impact_gain*exp(-5.6*phase)*(1.-smoothstep(.46,.72,t))
	var pitch := -deg_to_rad(3.35)*sin(TAU*3.6*phase)*gain
	var roll := deg_to_rad(.85)*impact_side*sin(TAU*2.8*phase)*gain
	var base: Vector3 = run.cam.rotation-impact_angles
	base.x = clampf(base.x,-1.5,1.5)
	impact_angles = Vector3(clampf(base.x+pitch,-1.5,1.5)-base.x,0.,roll)
	run.cam.rotation = base+impact_angles


func stage(phase: int, seconds: float, title: String) -> void:
	duel._next(phase,seconds,title)
	segment += 1
	duel.ring.visible = phase == duel.Phase.OPEN
	record("分段",title)


func channel() -> StringName:
	return &"boss_preview"


func record(event: String, detail: String, at := Vector3.INF, wave := 0) -> void:
	var item := {"encounter":get_instance_id(), "move":move_id, "take":take, "segment":segment,
		"at":elapsed, "event":event, "detail":detail, "position":duel.actor.position if not at.is_finite() else at,
		"lock":duel.lock, "heading":-duel.actor.basis.z.normalized()}
	if wave:
		item["wave"] = wave
	if channel()==&"boss_combat":
		item.merge({"phase":duel.phase,"duration":duel.span,"time":duel.clock,
			"boss_hp":duel.hp,"player_hp":run.life.health})
	if events.size() >= 160:
		events.pop_front()
	events.append(item)
	run.island_event.emit(channel(),item)


func predict(_tag: String, _at: Vector3, _once := true, _wave := 0) -> void:
	pass


func route_point(a: Vector3, b: Vector3, t: float) -> Vector3:
	return a.lerp(b,t)


func swept(a: Vector3, b: Vector3, width: float, tag: String, wave := 0) -> void:
	var foot: Vector3 = run.body.position
	var closest := Geometry3D.get_closest_point_to_segment(foot+Vector3.UP*.78,a,b) if not a.is_equal_approx(b) else b
	if absf(foot.y-b.y) < 2.1 and duel._dist_point_to_segment_xz(foot,a,b) <= width and run.ray(closest+Vector3.UP*.49,foot+Vector3.UP*.74).is_empty():
		predict(tag,b,true,wave)


func in_disc(at: Vector3, r: float, foot: Vector3) -> bool:
	var v := foot-at
	return absf(v.y)<=2.1 and v.slide(Vector3.UP).length_squared()<=r*r and run.ray(at+Vector3.UP*.74,foot+Vector3.UP*.74).is_empty()
