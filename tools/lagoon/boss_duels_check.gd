extends "res://tools/lagoon/boss_moves_check.gd"
## Start directly in OP. Drive real movement, dodges, weapon inputs and settlement.


func _run() -> void:
	await _open_world()
	scene.set_process_unhandled_input(true)
	for which in 3:
		game.op.apply(["op_live_badger","op_live_crab","op_shark"][which])
		await _frames(3)
		var duration := await _battle(which)
		if bad:
			return
		_require(game.state.path=="","isolated battle")
		if which==0:
			_require(duration>=108. and duration<=132. and game.data.key==game.State.Key.GROUND,"timed knife win drops key")
		elif which==1:
			_require(game.state.crab_won and game.data.boat and game.data.receipt,"crab first win awards boat and proof")
		else:
			_require(game.data.pass and game.page=="end","shark victory opens results")
	scene.queue_free()
	await _frames(5)
	print("BOSS-DUELS-CHECK ","FAIL" if bad else "PASS")
	quit(int(bad))
