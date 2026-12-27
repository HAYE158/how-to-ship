extends Node
## Boss rehearsal frame capture for visual review.
## Detached by design: the demo_check meta keeps the run on the isolated test path and
## op.apply() clears state.path, so the player slots are neither read nor written.
## Launched as a scene (Godot MCP run_project) so no game code has to change.

const OUT := "res://.checks/lagoon/boss_frames/"
const MOVES := ["charge", "spike", "wall", "ball", "bare", "side", "gun", "meteor", "seal", "cut", "leap", "hops", "rise", "ebb", "sea", "pool"]
const EVERY := 12          ## physics ticks between saved frames (0.2 s at 60 Hz)
const MAX_TICKS := 900     ## 15 s cap for one rehearsal take
const SHARK_TICKS := 1500  ## 25 s of the live shark encounter
const LIVE := "op_live_crab"  ## empty string skips the live fight capture
const LIVE_TICKS := 1320    ## 22 s of the live fight
const SETTLE := 360        ## ticks allowed for the preset to finish travelling
const MODE_FILE := "res://.checks/lagoon/boss_frames/mode.txt"  ## optional: comma list of take ids, live, shark
const LOG_FILE := "res://.checks/lagoon/boss_frames/frames_log.txt"
const THUMB := Vector2i(480, 270)
const COLS := 4
const ROWS := 2

var world
var g
var d
var lab
var only := ""
var log_file: FileAccess


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		print("FRAMES headless renderer: no frames can be captured")
		get_tree().quit(2)
		return
	AudioServer.set_bus_mute(0, true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var mode_file := FileAccess.open(MODE_FILE, FileAccess.READ)
	if mode_file != null:
		only = mode_file.get_as_text().strip_edges().trim_prefix("\ufeff").strip_edges()
		mode_file.close()
	log_file = FileAccess.open(LOG_FILE, FileAccess.WRITE)
	say(["display=", DisplayServer.get_name(), " adapter=", RenderingServer.get_video_adapter_name(), " only=[", only, "]"])
	world = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	world.set_meta("demo_check", true)
	add_child(world)
	for i in 8:
		await get_tree().physics_frame
	await _small_window()
	for i in 6:
		await get_tree().physics_frame
	g = world.campaign
	d = g.duel
	say(["test=", g.test, " path=[", g.state.path, "] locked=", g.state.write_locked])
	for id: String in MOVES:
		if _wants(id):
			await _take(id)
	if LIVE != "" and _wants("live"):
		await _live(LIVE)
	if _wants("shark"):
		await _shark()
	say(["done path=[", g.state.path, "]"])
	get_tree().quit(0)


func _wants(token: String) -> bool:
	return only == "" or token in only.split(",")


func say(parts: Array) -> void:
	var pieces := PackedStringArray()
	for p in parts:
		pieces.append(str(p))
	var line := "FRAMES " + " ".join(pieces)
	print(line)
	if log_file != null:
		log_file.store_line(line)
		log_file.flush()


func _small_window() -> void:
	var window := get_window()
	window.mode = Window.MODE_WINDOWED
	window.borderless = false
	window.size = Vector2i(960, 540)
	window.position = Vector2i(80, 60)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i in 4:
		await get_tree().process_frame
	print("FRAMES window=", window.size, " view=", get_viewport().get_visible_rect().size)


func _grab(file: String, shots: Array[Image]) -> bool:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		say(["empty image for ", file])
		return false
	image.convert(Image.FORMAT_RGB8)
	image.save_jpg(ProjectSettings.globalize_path(OUT + file), 0.9)
	var thumb := image.duplicate() as Image
	thumb.resize(THUMB.x, THUMB.y, Image.INTERPOLATE_LANCZOS)
	shots.append(thumb)
	return true


func _save(id: String, shots: Array[Image], index: Array[String]) -> void:
	var count := shots.size()
	if count > 0:
		var sheet := Image.create(THUMB.x * COLS, THUMB.y * ROWS, false, Image.FORMAT_RGB8)
		for i in COLS * ROWS:
			var k := roundi(float(i) * float(count - 1) / float(COLS * ROWS - 1))
			sheet.blit_rect(shots[k], Rect2i(Vector2i.ZERO, THUMB), Vector2i((i % COLS) * THUMB.x, floori(float(i) / float(COLS)) * THUMB.y))
		sheet.save_jpg(ProjectSettings.globalize_path(OUT + id + "_sheet.jpg"), 0.9)
	var log_file := FileAccess.open(OUT + id + "_index.txt", FileAccess.WRITE)
	if log_file != null:
		log_file.store_string("\n".join(index) + "\n")
		log_file.close()


func _take(id: String) -> void:
	g.op.apply("op_play_" + id)
	for i in 3:
		await get_tree().physics_frame
	lab = d.preview
	if lab == null:
		say([id, " no preview"])
		return
	var waited := 0
	while g.busy() and waited < SETTLE:
		await get_tree().physics_frame
		waited += 1
	var shots: Array[Image] = []
	var index: Array[String] = []
	var seen := 0
	var ticks := 0
	var reach := 0.
	var last := Vector3.ZERO
	var have := false
	while ticks < MAX_TICKS:
		await get_tree().physics_frame
		ticks += 1
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		# Largest arm rotation step between two ticks: a pose that snaps shows up here.
		var arms = lab.player.get("arms")
		if arms != null and arms.size() > 0:
			var now: Vector3 = arms[0].rotation
			if have:
				reach = maxf(reach,now.distance_to(last))
			last = now
			have = true
		if ticks % EVERY != 0 and not lab.finished:
			continue
		var file := "%s_%02d.jpg" % [id, shots.size()]
		if not await _grab(file, shots):
			continue
		index.append("%s  t=%.2f  tick=%d  phase=%d  text=%s  status=%s  mode=%s" % [file, lab.elapsed, ticks, d.phase, d.text, lab.status, lab.player.mode])
		while seen < lab.events.size():
			var item: Dictionary = lab.events[seen]
			index.append("    event t=%.2f  %s / %s" % [item.get("at", -1.0), item.get("event", ""), item.get("detail", "")])
			seen += 1
		if lab.finished:
			break
	_save(id, shots, index)
	say(["take ", id, " shots=", shots.size(), " ticks=", ticks, " settled=", waited, " finished=", lab.finished, " reach=%.3f" % reach, " path=[", g.state.path, "]"])


func _shark() -> void:
	g.op.apply("op_shark")
	for i in 6:
		await get_tree().physics_frame
	var shots: Array[Image] = []
	var index: Array[String] = []
	var ticks := 0
	while ticks < SHARK_TICKS and d.kind == 2:
		await get_tree().physics_frame
		ticks += 1
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if ticks % EVERY != 0:
			continue
		# Stand-in for a player who keeps turning toward the shark; the game itself never turns the camera.
		if is_instance_valid(d.actor):
			g.cam.look_at(d.actor.global_position + Vector3.UP * 0.6)
		var file := "shark_%02d.jpg" % shots.size()
		if not await _grab(file, shots):
			continue
		index.append("%s  t=%.2f  tick=%d  phase=%d  text=%s  head=%d  hull=%.0f" % [file, float(ticks) / 60.0, ticks, d.phase, d.text, d.active_head, g.skiff.boat.hull])
	_save("shark", shots, index)
	say(["shark shots=", shots.size(), " ticks=", ticks, " kind=", d.kind, " path=[", g.state.path, "]"])


func _live(preset: String) -> void:
	g.op.apply(preset)
	for i in 6:
		await get_tree().physics_frame
	var shots: Array[Image] = []
	var index: Array[String] = []
	var ticks := 0
	while ticks < LIVE_TICKS and g.revival <= 0.:
		await get_tree().physics_frame
		ticks += 1
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if ticks % EVERY != 0:
			continue
		var file := "live_%02d.jpg" % shots.size()
		if not await _grab(file, shots):
			continue
		var actor: Node3D = d.actor if is_instance_valid(d.actor) else null
		var gap: float = g.body.position.distance_to(actor.position) if actor else -1.
		var foe = d.get("player")
		index.append("%s  t=%.2f  phase=%d  text=%s  hp=%.0f  gap=%.2f  mode=%s" % [file, float(ticks) / 60., d.phase, d.text, g.life.health, gap, foe.mode if foe else "-"])
	_save("live", shots, index)
	say(["live shots=", shots.size(), " ticks=", ticks, " kind=", d.kind, " path=[", g.state.path, "]"])
