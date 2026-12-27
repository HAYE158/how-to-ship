extends "res://tools/lagoon/island_check.gd"
## --seal-film with --fixed-fps 60 saves 30 fps footage. Otherwise time live rendering.
const OUT_DIR := "res://.checks/seal/"
func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	await _boot()
	game.op.apply("op_play_seal")
	await _frames(12)
	var lab = game.duel.preview
	var movie := OS.has_feature("movie") or OS.get_cmdline_user_args().has("--seal-movie")
	var film := "--seal-film" in OS.get_cmdline_user_args()
	var overview := Camera3D.new()
	scene.add_child(overview)
	overview.fov = 62.
	print("SEAL ",root.size," vsync ",DisplayServer.window_get_vsync_mode()," isolated ",game.state.path.is_empty())
	_require(game.state.path.is_empty() and root.size==Vector2i(1920,1080) and DisplayServer.window_get_vsync_mode()==DisplayServer.VSYNC_DISABLED,"isolated 1080p")
	for view in ["wide","third","first"]:
		game.controls.third = view!="first"
		if view=="wide":
			overview.make_current()
		else:
			game.cam.make_current()
		await _frames(30)
		lab.restart()
		var at: Vector3 = lab.player.point
		overview.position = at+Vector3(-14.,16.,-13.)
		overview.look_at(at+Vector3.UP*1.6)
		print(view," centre=",at," player=",game.body.position," camera=",root.get_camera_3d().position)
		if film or movie:
			print("TAKE ",view," starts at frame ",Engine.get_process_frames())
			for i in 108:
				if view=="third" and i==15:
					Input.action_press("move_back")
				if view=="third" and i==39:
					Input.action_release("move_back")
				if movie:
					await process_frame
					await process_frame
					continue
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				img.resize(1280,720,Image.INTERPOLATE_BILINEAR)
				img.save_jpg(OUT_DIR+view+"%03d.jpg"%i,.94)
				await process_frame
				await process_frame
			print("END ",view," radial=",(game.body.position-at).slide(Vector3.UP).length()," ",lab.status)
		else:
			var samples := PackedFloat32Array()
			var start := Time.get_ticks_usec()
			var last := start
			while not lab.finished and last-start<6000000:
				await process_frame
				var now := Time.get_ticks_usec()
				samples.append((now-last)*.001)
				last = now
			samples.sort()
			_require(lab.finished and samples.size()>0,"completed seal")
			print("SEAL ",view," FPS=%.2f p95=%.3f ms"%[samples.size()*1e6/(last-start),samples[int(samples.size()*.95)]])
	scene.queue_free()
	await _frames(4)
	quit(int(bad))
