extends "res://tools/lagoon/island_check.gd"
## Isolated fixture for real throws. Only the starting spots and the view direction
## are seeded. Do not set the float, its velocity, a zone or a catch.
var outcomes := 0


func _cast(label: String, start: Vector3, point: Vector3, charged: bool, wet := true) -> void:
	var rod = game.angling
	game.body.position = start
	game.body.velocity = Vector3.ZERO
	await _frames(27)
	var origin: Vector3 = game.body.position + Vector3.UP * 1.47
	var along := (point-origin).slide(Vector3.UP)
	# Calculate a view angle to land on a small target, e.g. the cave stream.
	var speed := 16.4 if charged else 7.7+8.7*(2./60.)/.85
	var lo := -1.48
	var hi := .25
	for i in 20:
		var pitch := (lo+hi)*.5
		var t := (along.length()/cos(pitch)-.48)/speed
		var height := origin.y+tan(pitch)*along.length()+2.75*t-4.9*t*t
		if height>point.y:
			hi = pitch
		else:
			lo = pitch
	await _aim(game.cam.position+along.normalized()+Vector3.UP*tan(lo))
	for down in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(56 if down and charged else 2)
	for i in 260:
		if rod.phase in [rod.Phase.BITE,rod.Phase.IDLE,rod.Phase.MISSED]:
			break
		await physics_frame
	print("CAST SETUP body=",game.body.position," health=",game.life.health," stun=",game.fauna.stun)
	var got_bite: bool = rod.phase==rod.Phase.BITE and not rod.hooked_den
	var success: bool = (got_bite and not rod.deep and rod.wet_point.distance_to(point)<.5 and rod.catch_id in [Items.Id.CRAB,Items.Id.LOBSTER]) if wet else rod.phase in [rod.Phase.MISSED,rod.Phase.IDLE]
	var test := label+(" full" if charged else " quick")
	print("CAST ",test," from=",game.body.position," target=",point," result=",rod.wet_point if got_bite else rod.pos," phase=",rod.phase," power=",rod.power)
	_expect(success,test)
	if success:
		outcomes += 1
	if rod.phase!=rod.Phase.IDLE:
		await _key(KEY_ESCAPE)


func _run() -> void:
	await _boot()
	await _key(KEY_E)
	var beach := Vector3(102.6,1.62,16.8)
	var heading := Vector3.RIGHT
	for charged in [false,true]:
		var target := beach+heading*(15. if charged else 5.)
		target.y = .08
		await _cast("outer",beach,target,charged)
		await _cast("inner",game.PIER+Vector3.UP*.08,Vector3(18. if charged else 28.5,.08,15.3),charged)
		await _cast("grotto",Vector3(-23.6,10.89,-28.),Vector3(-33. if charged else -29.,10.04,-28.),charged)
		await _cast("stream",Vector3(-26.9,10.38,-9.),Vector3(-30.1,9.755,-9.),charged)
		await _cast("falls",Vector3(-28.2,10.45,-2.3) if charged else Vector3(-26.9,10.38,-6.),Vector3(-30.4,.08,5.4),charged)
	await _cast("blocked by cliff",Vector3(-26.9,10.38,-6.),Vector3(-30.4,.08,5.4),true,false)
	await _cast("canoe obstruction",game.PIER+Vector3.UP*.08,Vector3(32.9,.08,18.75),false,false)
	await _cast("dry camp",game.HOME,game.HOME+Vector3(4.,-1.9,0.),false,false)
	print("CAST-CHECK ", "FAIL" if bad else "PASS", " count=", outcomes)
	quit(1 if bad else 0)
