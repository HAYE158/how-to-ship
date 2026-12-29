extends "res://tools/lagoon/island_check.gd"
## Fixed chart landmarks, not a route recomputed from the mask under test.
## Lake -> south outlet -> east cape -> north -> west -> south -> lake.
const ROUTE := [
	Vector2(19.5,51.4), Vector2(24.8,56.7), Vector2(37.6,62.0), Vector2(47.2,72.7),
	Vector2(57.8,72.7), Vector2(64.2,68.4), Vector2(76.9,68.4), Vector2(81.2,64.2),
	Vector2(80.1,56.7), Vector2(87.5,57.8), Vector2(102.4,42.9), Vector2(105.6,36.5),
	Vector2(110.9,36.5), Vector2(114.1,33.3), Vector2(114.1,-1.7), Vector2(122.6,-9.2),
	Vector2(122.6,-18.7), Vector2(105.6,-33.6), Vector2(104.5,-38.9), Vector2(88.6,-54.8),
	Vector2(81.2,-59.1), Vector2(76.9,-59.1), Vector2(72.7,-63.3), Vector2(66.3,-63.3),
	Vector2(61.0,-68.7), Vector2(47.2,-68.7), Vector2(35.5,-77.2), Vector2(32.3,-77.2),
	Vector2(29.1,-74.0), Vector2(24.8,-78.2), Vector2(16.3,-78.2), Vector2(2.5,-77.2),
	Vector2(-1.7,-72.9), Vector2(-49.5,-74.0), Vector2(-52.7,-70.8), Vector2(-53.8,-65.5),
	Vector2(-55.9,-67.6), Vector2(-69.7,-67.6), Vector2(-95.2,-45.3), Vector2(-101.6,-42.1),
	Vector2(-113.3,-28.3), Vector2(-118.6,-25.1), Vector2(-128.2,-25.1), Vector2(-132.4,-21.9),
	Vector2(-132.4,0.4), Vector2(-128.2,10.0), Vector2(-122.8,10.0), Vector2(-119.7,13.2),
	Vector2(-118.6,57.8), Vector2(-115.4,61.0), Vector2(-109.0,61.0), Vector2(-100.5,70.5),
	Vector2(-87.8,70.5), Vector2(-81.4,80.1), Vector2(-61.2,80.1), Vector2(-57.0,74.8),
	Vector2(-53.8,78.0), Vector2(-46.3,78.0), Vector2(-44.2,80.1), Vector2(-32.5,80.1),
	Vector2(-28.3,75.8), Vector2(-17.7,74.8), Vector2(-14.5,70.5), Vector2(-10.2,71.6),
	Vector2(-8.1,69.5), Vector2(0.4,69.5), Vector2(4.7,65.2), Vector2(14.2,61.0),
	Vector2(20.6,54.6), Vector2(18.5,23.8)
]


func _run() -> void:
	await _boot()
	ledger.board = true
	game.body.position = Vector3(18,.1,24)
	game.body.velocity = Vector3.ZERO
	await _key(KEY_R)
	await _frames(6)
	Input.action_press("move_forward")
	var meters := 0.
	for point: Vector2 in ROUTE:
		var target := Vector3(point.x,0.,point.y)
		for i in 420:
			var at: Vector3 = game.body.position
			var diff := (target-at).slide(Vector3.UP)
			if diff.length()<1.6:
				break
			game.cam.rotation.y = atan2(-diff.x,-diff.z)
			await physics_frame
			meters += at.distance_to(game.body.position)
			if not game.ride or i==419:
				Input.action_release("move_forward")
				print("target=",target," shallow=",game.water.shallow_at(game.body.position)," distance=",meters)
				_require(false,"stay mounted around the coast")
				return
	Input.action_release("move_forward")
	_require(game.ride and meters>750.,"continuous board lap %.1f m"%meters)
	scene.queue_free()
	await _frames(5)
	print("BOARD-LAP-CHECK ","FAIL" if bad else "PASS")
	quit(int(bad))
