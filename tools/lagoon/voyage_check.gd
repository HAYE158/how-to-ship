extends "res://tools/lagoon/explore_check.gd"
## Walk actual collision routes and issue inputs at a deterministic simulation rate.
var trip
var skiff


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	scene = load("res://assets/岛屿/lagoon_island/main.tscn").instantiate()
	scene.set_meta("forage_check",true)
	root.add_child(scene)
	scene.set_physics_process(false)
	state = scene.ecology
	trails = scene.trails
	trip = scene.voyage
	skiff = trip.fishing
	await process_frame
	await _wreck()
	await _ridge()
	await _creek()
	await _sea()
	print("VOYAGE-CHECK ","FAIL" if bad else "PASS")
	quit(1 if bad else 0)


func _wreck() -> void:
	await _enter(KEY_F1)
	await _look(Vector3(68,1.84,59.45))
	await _picture("breach")
	await _walk([Vector2(59.1,57.09),Vector2(61.25,56.79),Vector2(62.2,59.45),
		Vector2(67.2,59.45),Vector2(72.42,59.3)],"D reach chest")
	await _look(trip.chest.position+Vector3.UP*.57)
	state.slots.fill(Items.Id.BERRY)
	await _key(KEY_E)
	_expect(not trip.book.owned[0] and not state.slots.has(0),"full bar protects chest")
	state.slots.fill(0)
	await _key(KEY_E)
	_expect(trip.book.visible and trip.book.owned[0] and state.slots[0]==Items.Id.TREE_FRUIT,"D journal + fruit")
	for i in 48:
		await physics_frame
	await _picture("journal")
	await _key(KEY_N)
	await _key(KEY_E)
	_expect(not trip.book.visible and state.slots.count(Items.Id.TREE_FRUIT)==1,"D unique reward")
	await _picture("chest")
	await _walk([Vector2(67,59.4),Vector2(62.25,59.45),Vector2(61.4,56.75),
		Vector2(59.42,56.6),Vector2(59.45,51.2),Vector2(59.55,48.3)],"D return")
	_expect(body.position.y>0.,"back on shore")


func _ridge() -> void:
	trails.time = 1.
	await _enter(KEY_F2)
	await _look(Vector3(-14,21.88,-43.7))
	await _picture("ribbon")
	await _walk([Vector2(-13,-48.64),Vector2(-14,-43.7),Vector2(-18,-46.72),
		Vector2(-22,-49.75),Vector2(-27,-46.95),Vector2(-32.35,-43.97)],"E switchbacks")
	_expect(trip.book.visible and trip.book.owned[1],"E summit")
	await _picture("chart")
	await _key(KEY_TAB)
	_expect(trip.book.page==0,"turn pages")
	await _key(KEY_N)
	for j in 3:
		await _key(KEY_V)
		_expect(trip.focus==j,"view "+str(j))
		await _picture("landmark"+str(j))
	await _walk([Vector2(-22,-49.75),Vector2(-14,-43.7),Vector2(-11.85,-54.31)],"E descent")
	_expect(trip.focus==-1 and absf(body.position.y-12.)<.7,"E exit")


func _creek() -> void:
	trails.time = 2.
	await _enter(KEY_F4)
	_expect(not trip.shortcut and not trip.branch.visible and trip.barrier.collision_layer!=0,"G dry approach")
	await _key(KEY_T)
	await _look(Vector3(16.,1.7,-17.8))
	await _picture("storm")
	_expect(trip.rain.visible and trip.storm>.9,"G rain")
	trails.time = 248.
	for i in 5:
		await physics_frame
	_expect(trip.branch.visible and trip.branch.position.z < -15.,"G drift begins")
	await _key(KEY_T)
	await _look(trip.branch.position)
	await _picture("branch")
	_expect(trip.branch.visible and trip.branch.position.z>-10. and not trip.rain.visible,"G after rain")
	await _walk([Vector2(15.58,-13.4),Vector2(15.81,-16.4),Vector2(16.96,-18.72),
		Vector2(18.1,-17.27),Vector2(20.38,-17.22)],"G roots to shelter")
	_expect(trip.shortcut and trip.barrier.collision_layer==0 and trip.sheltered,"G shelter open")
	trails.time = 230.
	await _look(Vector3(16.,1.9,-16.7))
	await _picture("shelter")
	_expect(trip.sheltered and trip.rain.visible,"G under cover")
	trails.time = 2.
	await _walk([Vector2(23,-17.05),Vector2(27.55,-9.98),Vector2(32.32,-5.3),Vector2(35,-4.)],"G dry return")
	_expect(trip.shortcut and not trip.branch.visible and not trip.sheltered,"G remains available")


const Rowing := preload("res://tools/lagoon/rowing_inputs.gd")
const MOUTH := [Vector2(23,29),Vector2(19.55,38),Vector2(19.55,46)]
const REEF := [Vector2(16,59),Vector2(-1,73),Vector2(-26,85),Vector2(-55,90),Vector2(-74,90)]


func _sea() -> void:
	await _enter(KEY_F3)
	await _look(skiff.MOOR+Vector3.UP*.28)
	_expect(scene.get_node_or_null("Sloop")==null and scene.get_node_or_null("Island/GlowLanding")==null and scene.get_node_or_null("Island/GlowLanding_Body")==null,"F single berth")
	await _picture("berth")
	await _key(KEY_E)
	_expect(skiff.mode==1 and not skiff.night,"F board by day")
	await _key(KEY_E)
	_expect(await Rowing.steer(self,skiff,MOUTH),"free rowing")
	_expect(absf(skiff.boat.position.x-19.55)<1.4 and skiff.boat.position.z>42. and skiff.boat.position.z<49.,"F lagoon mouth "+str(skiff.boat.position))
	await _picture("outlet")
	_expect(not skiff.found and not skiff.motes.visible,"daylight")
	_expect(await Rowing.steer(self,skiff,[Vector2(19.55,38),Vector2(23,29),Vector2(32.9,18.75)],true),"reverse into berth")
	await _key(KEY_Q)
	_expect(skiff.mode==0,"F back to pier")
	trails.time = 340.
	await _key(KEY_T)
	await _key(KEY_E)
	await _key(KEY_E)
	_expect(skiff.mode==2 and skiff.night,"F moonlight")
	_expect(await Rowing.steer(self,skiff,MOUTH+REEF.slice(0,4)),"island to outer reef")
	await _picture("plankton")
	_expect(await Rowing.steer(self,skiff,[REEF.back()]),"slow approach")
	await _key(KEY_E)
	_expect(skiff.found and skiff.fish[0].visible and skiff.mode==1,"F school "+str(skiff.boat.position))
	await _picture("shoal")
	# Isolate the missed bite and catch from the variable duration of the free crossing.
	trails.time = trails.day*trails.DAY+710.
	await physics_frame
	state.slots.fill(Items.Id.BERRY)
	await _bite()
	_expect(skiff.cast<0. and skiff.caught_day<0,"F full inventory")
	state.slots.fill(0)
	await _bite()
	for i in 250:
		await physics_frame
	_expect(skiff.cast<0. and skiff.caught_day<0 and not state.slots.has(Items.Id.MOONFIN),"F missed bite")
	await _bite()
	for i in 112:
		await physics_frame
	_expect(skiff.hooked,"F hook")
	await _picture("float")
	await _bite()
	for i in 58:
		await physics_frame
	await _bite()
	print("REEF caught=",skiff.caught_day," day=",trails.day," cast=",skiff.cast," slots=",state.slots," night=",skiff.night)
	_expect(skiff.cast<0. and state.slots.count(Items.Id.MOONFIN)==1 and skiff.caught_day==trails.day,"F one catch")
	await _picture("moonfin")
	await _key(KEY_E)
	Input.action_press("sprint")
	_expect(await Rowing.steer(self,skiff,[Vector2(-55,90),Vector2(-26,85),Vector2(-1,73),Vector2(16,59),
		Vector2(19.55,47),Vector2(19.55,38),Vector2(23,29),Vector2(32.9,18.75)],true),"night reverse")
	Input.action_release("sprint")
	await _key(KEY_Q)
	_expect(skiff.mode==0 and state.walking,"F night return")
	await _key(KEY_1)
	await _bite()
	_expect(state.eating<0. and state.hand!=null,"F raw fish cannot be eaten")
	await _look(skiff.PIER+Vector3(2.,-.24,-.71))
	await _key(KEY_Q)
	_expect(state.slots[0]==0 and state.sites[-1].loose,"F fish placed on pier")
	await _key(KEY_E)
	_expect(skiff.mode==0 and state.slots[0]==Items.Id.MOONFIN,"F recover before boarding")
	if skiff.caught_day==trails.day:
		await _key(KEY_T)
	_expect(not skiff.found and not skiff.night and skiff.caught_day<trails.day,"F day reset")


func _row(axis: String,frames: int) -> void:
	Input.action_press(axis)
	for i in frames:
		await physics_frame
	Input.action_release(axis)
