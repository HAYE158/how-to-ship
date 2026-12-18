extends "res://tools/lagoon/island_check.gd"
## Work Order 07 §03 cabin landing (deep bass "hut_land" + non-particle rolling dust spheres)
## plus universal eating animation check for cooked meat/seafood/feasts (1P + 3P).

const Features := preload("res://assets/岛屿/lagoon_island/island_features.gd")


func _pcm_stats(stream: AudioStreamWAV) -> Dictionary:
	var data: PackedByteArray = stream.data
	var samples := data.size() / 2
	var sq_sum := 0.0
	var diff_sq := 0.0
	var zc := 0
	var prev := 0.0
	for i in samples:
		var s := float(data.decode_s16(i * 2)) / 32768.0
		sq_sum += s * s
		var d := s - prev
		diff_sq += d * d
		if (prev <= 0.0 and s > 0.0) or (prev >= 0.0 and s < 0.0):
			zc += 1
		prev = s
	var rms := sqrt(sq_sum / maxf(1.0, float(samples)))
	var hf_ratio := sqrt(diff_sq / maxf(1.0, float(samples))) / maxf(rms, 0.0001)
	var zcr := float(zc) / maxf(0.001, float(samples) / float(stream.mix_rate))
	return {"rms": rms, "hf_ratio": hf_ratio, "zcr": zcr, "seconds": float(samples) / float(stream.mix_rate)}


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await _boot()
	_require(Features.HUT_LANDING_V2, "HUT_LANDING_V2 enabled")

	# 1. Verify audio synthesis: "hut_land" is deeper/lower-HF than "land" with matched loudness, and "bite" exists.
	var old_s: AudioStreamWAV = game.sound._sample("land", 0)
	var new_s: AudioStreamWAV = game.sound._sample("hut_land", 0)
	var bite_s: AudioStreamWAV = game.sound._sample("bite", 0)
	var old_st := _pcm_stats(old_s)
	var new_st := _pcm_stats(new_s)
	var bite_st := _pcm_stats(bite_s)
	print("AUDIO land=", old_st, " hut_land=", new_st, " bite=", bite_st)
	_require(new_st.rms > 0.12 and new_st.zcr < old_st.zcr and new_st.hf_ratio < old_st.hf_ratio, "hut_land is lower-frequency than legacy land with audible RMS")
	_require(bite_st.rms > 0.05 and bite_st.seconds >= 0.12, "bite Foley sample synthesized cleanly")

	# 2. Verify universal eating animation for cooked meat (ROAST_RABBIT) in 1P and 3P.
	game.op.apply("op_grill")
	await _frames(6)
	game.bag.slots[0] = Items.Id.ROAST_RABBIT
	game.life.equip(0)
	game.bag.sync(false)
	await _frames(22)
	var rest_1p_z: float = game.body._view_item.position.z
	var rest_1p_y: float = game.body._view_item.position.y
	var rest_3p_y: float = game.body._world_arms.right_grip.y
	game.life.health = 50.0
	game.life.hunger = 20.0
	game.life.hurt_clock = 0.0
	await _bite()
	await _frames(16) # ~0.267s mid-chew
	var mid_1p_z: float = game.body._view_item.position.z
	var mid_1p_y: float = game.body._view_item.position.y
	var mid_3p_y: float = game.body._world_arms.right_grip.y
	_require(game.body._eat_ratio > 0.35 and game.body._eat_ratio < 0.85, "cooked meat eat ratio advances mid-bite")
	_require(mid_1p_z > rest_1p_z + 0.15 and mid_1p_y > rest_1p_y + 0.06, "1P cooked meat and hand raise toward mouth")
	_require(mid_3p_y > rest_3p_y + 0.12, "3P arm raises cooked meat toward mouth")
	await _show("eat_cooked_meat")
	await _frames(24)
	_require(game.body._eat_ratio < 0.0 and game.bag.slots[0] == 0 and is_equal_approx(game.life._eat_cam_dip, 0.0), "eat completes cleanly and resets pose and camera dip")
	var rabbit_stats: Dictionary = Items.FOOD[Items.Id.ROAST_RABBIT]
	_require(is_equal_approx(game.life.health, 50.0 + rabbit_stats.health) and absf(game.life.hunger - (20.0 + rabbit_stats.satiety)) < 0.35, "eating cooked rabbit restores both stats")

	# Slot-switch interruption clears eat state cleanly without consuming the item.
	game.bag.slots[0] = Items.Id.MEAL_FRUIT_BBQ
	game.life.equip(0)
	game.bag.sync(false)
	await _frames(8)
	await _bite()
	await _frames(8)
	_require(game.body._eat_ratio > 0.0, "feast starts eating animation")
	await _slot(1)
	await _frames(4)
	_require(game.body._eat_ratio < 0.0 and game.bag.slots[0] == Items.Id.MEAL_FRUIT_BBQ and is_equal_approx(game.life._eat_cam_dip, 0.0), "switching slot cancels feast eating without spending")

	# 3. Verify §03 cabin landing: non-particle rolling dust spheres spawn only AFTER touchdown.
	game.op.apply("op_cabin")
	await _frames(6)
	var stand_dir: Vector3 = -game.lodge.global_basis.z.slide(Vector3.UP).normalized()
	var side_dir: Vector3 = stand_dir.cross(Vector3.UP).normalized()
	var watch_pos: Vector3 = game.HUT + stand_dir * 6.5 + side_dir * 4.5
	watch_pos.y = game.floor_at(watch_pos) + 1.15
	await _key(KEY_H)
	await _frames(6)
	await _spot("cook")
	_require(game.cut >= 0.0 and game.effects.rolling_clouds.is_empty(), "no dust burst before cabin touchdown")
	# Move away from foundation and place low camera angle for clean A/B shots.
	game.body.position = game.HUT + stand_dir * 7.8 + side_dir * 3.2
	game.body.position.y = game.floor_at(game.body.position) + 0.05
	game.body.velocity = Vector3.ZERO
	game.cam.position = watch_pos
	game.cam.look_at(game.HUT + Vector3.UP * 1.1)

	var landed_frame := -1
	for i in 420:
		await physics_frame
		if game.state.level() == 1:
			landed_frame = i
			break
	_require(landed_frame >= 0 and game.effects.rolling_clouds.size() == 22, "touchdown spawns 22 rolling dust lobes")
	var burst_node: Node3D = game.effects.get_node_or_null("GroundBurst")
	_require(burst_node != null and burst_node.get_child_count() == 22, "GroundBurst holds 22 child meshes")
	var particle_count := burst_node.find_children("*", "CPUParticles3D", true, false).size()
	var gpu_particle_count := burst_node.find_children("*", "GPUParticles3D", true, false).size()
	var sphere_count := 0
	for child in burst_node.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh is SphereMesh:
			sphere_count += 1
	_require(particle_count == 0 and gpu_particle_count == 0 and sphere_count == 22, "rolling dust burst is purely non-particle spheres")
	var door_shorter := true
	for rc: Dictionary in game.effects.rolling_clouds:
		if rc.in_door and rc.life > 2.0:
			door_shorter = false
	_require(door_shorter, "doorway dust lobes clear earlier than main ring")

	# Capture fixed-angle low shots at 0.1 / 0.5 / 1.0 / 2.0 / 3.5 s after touchdown.
	var marks := [[6, "hut_01"], [30, "hut_05"], [60, "hut_10"], [120, "hut_20"], [210, "hut_35"]]
	var waited := 0
	for mark: Array in marks:
		var target_f: int = mark[0]
		await _frames(target_f - waited)
		waited = target_f
		game.cam.position = watch_pos
		game.cam.look_at(game.HUT + Vector3.UP * 1.1)
		await _show(mark[1])
	_require(game.effects.rolling_clouds.is_empty() and game.effects.get_node_or_null("GroundBurst") == null, "rolling dust burst clears cleanly by 3.5s")

	# 4. Verify legacy effects.dust() remains untouched (still uses QuadMesh clouds).
	game.effects.dust(game.FIRE, 1.5, 1.2, 8, 0.5)
	_require(game.effects.clouds.size() == 8 and (game.effects.clouds[0].mesh as MeshInstance3D).mesh is QuadMesh, "legacy dust path unchanged for bosses")

	if is_instance_valid(scene):
		scene.queue_free()
		await _frames(6)
	print("HUT-LANDING-CHECK ", "FAIL" if bad else "PASS")
	quit(1 if bad else 0)
