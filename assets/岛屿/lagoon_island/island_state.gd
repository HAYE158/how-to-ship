extends RefCounted
## One local host, one ledger. Backed by SaveStore for multi-slot atomic writes,
## backup recovery, schema-version protection, and live pose/survival snapshots.
const Camp := preload("res://scripts/prototype/camp_defs.gd")
const Store := preload("res://scripts/save/save_store.gd")
## 6: Work Order 07 §06 full single-roast + grill order flow adds item ids 46..57 and state.cooking.
## 7: preserve portions on the grill, in the bag and on the ground. Older meals have no portion tag.
## 8: tide claw serials follow equipment between slots, the world and the grill.
## 9: separate builds used v9 for either roast state or collected logbook pages.
## 10: write both together. A v9 build must not overwrite the other feature's data.
## 11: free-grill slots retain identity until plating. Returned gear has one owner.
## 12: territorial packs and their remaining respawn time share the loot snapshot.
## 13: twenty-minute days and per-day collection records.
## 14: ordinary badgers store weapon damage instead of hit counts.
signal income(amount: int)

## 15: two raw cargo slots owned by the scooter.
const SCHEMA_VERSION := 16
const BADGER_HP := 88
const Clock := preload("exploration.gd")
const Cooking := preload("island_cooking.gd")
const Heat := preload("island_heat.gd")
const Items := preload("res://scripts/prototype/shore_items.gd")
const FILE := "user://coconut_bay_v3.json"
const LEGACY := "user://coconut_bay_v2.json"
const DEFAULT_PROOF := Vector3(38.6, 1.0, 3.45)
enum Key { NONE, GROUND, HELD, USED }

var shark_seen := false
var crab_won := false
var world_time := 0.0
var last_night := -1
var shell_day := -1
var cache_day := -1
var moonfin_day := -1
var proof_position := DEFAULT_PROOF
var sprint_enabled := true
var boat_hull := 100.0
var boat_sunk := false
var schema_version := SCHEMA_VERSION
var revision := 0
var slot_index := 1
var saved_at := ""
var load_status: int = Store.LoadStatus.EMPTY
var load_error := ""
var write_locked := false
var has_live_pose := false
var player_pos := Vector3.ZERO
var player_yaw := 0.0
var player_health := 100.0
var player_hunger := 55.0
var player_on_boat := false
var has_boat_pose := false
var boat_pos := Vector3.ZERO
var boat_yaw := 2.51
var path := FILE
var data := {}
var io_issue := false
var using_backup := false
var inventory := {}
var cooking := {}
var elites := {}
var food_effects := {}
var moon_seconds := 0.
const SUMMIT_RESPAWN := 180.
var summit_remaining := 0.
var scooter_owned := false
var cargo := [0,0]
var fuel := 100.
var fuel_delay := 0.
var lore: Array[String] = []


func _init() -> void:
	reset_defaults()


static func _default_data() -> Dictionary:
	return {
		"pole": false, "points": 0, "earned": 0, "melee": -1, "lure": false, "retry": false,
		"key": Key.NONE, "sidearm": false, "rod": false, "board": false, "boat": true, "pass": false,
		"sea": 0, "land": 0, "creel": 0, "game": 0, "caught": 0, "rabbits": 0, "gift": false,
		"deaths": 0, "receipt": false, "charm": false, "dash": true, "seconds": 0,
	}


func reset_defaults() -> void:
	var defaults := _default_data()
	if data.is_empty():
		data = defaults
	else:
		# Mutate in-place so existing references (e.g. `run.data`) stay bound!
		data.clear()
		for k in defaults:
			data[k] = defaults[k]
	shark_seen = false
	crab_won = false
	world_time = 0.0
	last_night = -1
	shell_day = -1
	cache_day = -1
	moonfin_day = -1
	proof_position = DEFAULT_PROOF
	sprint_enabled = true
	boat_hull = 100.0
	boat_sunk = false
	schema_version = SCHEMA_VERSION
	revision = 0
	saved_at = ""
	load_status = Store.LoadStatus.EMPTY
	load_error = ""
	write_locked = false
	has_live_pose = false
	player_pos = Vector3.ZERO
	player_yaw = 0.0
	player_health = 100.0
	player_hunger = 55.0
	player_on_boat = false
	has_boat_pose = false
	boat_pos = Vector3.ZERO
	boat_yaw = 2.51
	io_issue = false
	using_backup = false
	inventory = {}
	cooking = {}
	elites = {}
	food_effects = {}
	moon_seconds = 0.
	summit_remaining = 0.
	scooter_owned = false
	cargo = [0,0]
	fuel = 100.
	fuel_delay = 0.
	lore.clear()


static func _validate_payload(content: Dictionary) -> bool:
	var template := _default_data()
	if content.get("shark_seen",false) is not bool:
		return false
	for key in template:
		if not content.has(key):
			return false
		var field = content.get(key)
		if template[key] is bool:
			if field is not bool:
				return false
		elif template[key] is int:
			if typeof(field) not in [TYPE_FLOAT, TYPE_INT] or float(field) < (-1.0 if key == "melee" else 0.0):
				return false
	if int(content.key) > Key.USED or int(content.melee) > 2:
		return false
	for key in ["world_time","last_night","shell_day","cache_day","moonfin_day"]:
		var value = content.get(key,0.)
		if typeof(value) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(value)):
			return false
		if float(value)<(0. if key=="world_time" else -1.):
			return false
	var inv = content.get("inventory", {})
	if inv is not Dictionary:
		return false
	var fitting = inv.get("pistol_mod","plain")
	if fitting not in ["plain","trigger","extended"]:
		return false
	if fitting!="plain" and (not content.get("sidearm",false) or content.get("charm",false) or not inv.has("slots")):
		return false
	if inv.has("slots"):
		if inv.slots is not Array or inv.slots.size() != 4:
			return false
		if inv.get("bait") is not Array or inv.bait.size() != 6:
			return false
		if inv.get("counts") is not Array or inv.counts.size() != 6:
			return false
		if int(inv.get("active", -2)) not in range(-1, 6):
			return false
		if not _valid_equipment(inv,content.get("cooking",{})):
			return false
	else:
		# Legacy saves may have no bag. A new ownership record requires one.
		var serials := []
		if not _valid_grill(content.get("cooking",{}),serials) or not serials.is_empty():
			return false
	var max_hp := BADGER_HP if int(content.get("schema_version",1))>=14 else 4
	var dens = content.get("elites",{})
	if dens is not Dictionary:
		return false
	for key in dens:
		var den = dens[key]
		if den is not Dictionary or not _integer(den.get("generation"),2147483647) or not _integer(den.get("index"),3) or not _integer(den.get("hp"),max_hp):
			return false
		if typeof(den.get("cool")) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(den.cool) or den.cool<0. or den.cool>56.:
			return false
	if content.has("lore"):
		var raw_lore = content.get("lore")
		if raw_lore is not Array:
			return false
		for entry in raw_lore:
			if entry is not String:
				return false
	return _valid_heat(content,inv)


static func _valid_grade(value) -> bool:
	return typeof(value) in [TYPE_FLOAT,TYPE_INT] and value>=0 and value<=4 and value==int(value)


static func _valid_heat(content: Dictionary,inv: Dictionary) -> bool:
	var food = inv.get("bait_food",{})
	if food is not Dictionary:
		return false
	for key in food:
		if key not in ["0","1","2","3","4","5"] or not inv.has("slots"):
			return false
		var row = food[key]
		var item = inv.bait[int(key)]
		if not _integer(item,2147483647):
			return false
		var id := int(item)
		if row is not Dictionary or not Items.is_edible(id) or inv.counts[int(key)]!=1:
			return false
		if not _valid_grade(row.get("heat")) or int(row.heat)!=Heat.level(id,int(row.heat)) or row.get("need") is not Dictionary:
			return false
	var grades = inv.get("heat",{})
	if grades is not Dictionary or (not grades.is_empty() and not inv.has("slots")):
		return false
	for key in grades:
		if key not in ["-1","0","1","2","3"] or not _valid_grade(grades[key]):
			return false
		var id := int(inv.get("overflow",0)) if key=="-1" else int(inv.slots[int(key)])
		if int(grades[key])!=Heat.level(id,int(grades[key])):
			return false
	if inv.has("slots"):
		for row in inv.get("dropped",[]):
			if row.size()>7:
				if row[7] is not Array or row[7].size()!=3:
					return false
				for axis in row[7]:
					if typeof(axis) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(axis)) or absf(float(axis))>3.:
						return false
			if row.size()>6 and (not _valid_grade(row[6]) or int(row[6])!=Heat.level(int(row[0]),int(row[6]))):
				return false
	var grill = content.get("cooking",{})
	if grill is Dictionary:
		var levels = grill.get("staged_heat",[])
		var pieces = grill.get("staged_items",[])
		if levels is not Array or pieces is not Array or (grill.has("staged_heat") and levels.size()!=pieces.size()):
			return false
		for i in levels.size():
			if typeof(pieces[i]) not in [TYPE_FLOAT,TYPE_INT] or not _valid_grade(levels[i]) or int(levels[i])!=Heat.level(int(pieces[i]),int(levels[i])):
				return false
		var severity = grill.get("batch_heat",0)
		if not _valid_grade(severity) or int(severity) not in [0,3,4]:
			return false
	if content.get("scooter_owned",false) is not bool:
		return false
	var box = content.get("scooter_cargo",[0,0])
	if box is not Array or box.size()!=2:
		return false
	for item in box:
		if typeof(item) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(item)) or item!=int(item):
			return false
		if item!=0 and (not content.get("scooter_owned",false) or Items.ingredient_category(int(item))==&""):
			return false
	for key in ["fuel","fuel_delay"]:
		var n = content.get(key,0.)
		if typeof(n) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(n)) or n<0 or n>(100 if key=="fuel" else 2):
			return false
	var moon = content.get("moon_seconds",0.)
	var summit = content.get("summit_remaining",0.)
	if typeof(summit) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(summit) or summit<0. or summit>SUMMIT_RESPAWN:
		return false
	if typeof(moon) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(moon)) or float(moon)<0. or float(moon)>20.:
		return false
	var status = content.get("food_effects",{})
	if status is not Dictionary:
		return false
	if not status.is_empty():
		for key in ["remaining","nausea","beat"]:
			var seconds = status.get(key,0. if key=="nausea" else -1.)
			if typeof(seconds) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(seconds) or seconds<0. or seconds>6.:
				return false
		if status.beat>1.001 or status.get("nausea",0.)>status.remaining:
			return false
	return true


static func _integer(value, maximum: int) -> bool:
	return typeof(value) in [TYPE_FLOAT,TYPE_INT] and value>=0 and value<=maximum and value==int(value)


static func _valid_grill(grill, serials: Array) -> bool:
	if grill is not Dictionary:
		return false
	var pieces = grill.get("staged_items",[])
	var positions = grill.get("staged_slots",[])
	var uids = grill.get("staged_uid",[])
	var pending = grill.get("pending",[])
	if pieces is not Array or positions is not Array or uids is not Array or pending is not Array or pieces.size()>3:
		return false
	var current: bool = grill.has("staged_slots")
	if current:
		var active = grill.get("cooking_meal_id",0)
		var ready = grill.get("ready_meal_id",0)
		for id in [active,ready]:
			if not _integer(id,Items.KEYS.size()-1) or (id!=0 and id!=Items.Id.MEAL_ODD and not Items.is_feast(int(id))):
				return false
		if ready and (active or not pieces.is_empty()):
			return false
		if (active and pieces.size() in [1,2]) or (not active and pieces.size()==3):
			return false
		var elapsed = grill.get("cook_elapsed",0.)
		if typeof(elapsed) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(elapsed) or elapsed<0. or elapsed>Cooking.COOK_SECONDS:
			return false
	if current and (pieces.size()!=positions.size() or pieces.size()!=uids.size()):
		return false
	var occupied := {}
	for i in pieces.size():
		var id = pieces[i]
		if not _integer(id,Items.KEYS.size()-1) or (Heat.category(int(id))=="" and not (current and Cooking.equipment(int(id)))):
			return false
		if current:
			if not _integer(positions[i],2) or occupied.has(int(positions[i])):
				return false
			occupied[int(positions[i])] = true
			if id==Items.Id.TIDE_CLAW:
				serials.append(uids[i])
			elif uids[i]!=0:
				return false
	for row in pending:
		if row is not Dictionary or not _integer(row.get("id"),Items.KEYS.size()-1) or not Cooking.equipment(int(row.id)):
			return false
		if row.id==Items.Id.TIDE_CLAW:
			serials.append(row.get("uid"))
		elif row.get("uid")!=0:
			return false
	if grill.get("orders",[]) is not Array:
		return false
	for order in grill.get("orders",[]):
		if order is not Dictionary or order.get("old",[]) is not Array or order.get("old",[]).size()>3:
			return false
		for piece in order.get("old",[]):
			if piece is not Array or piece.size()!=2 or not _integer(piece[0],Items.KEYS.size()-1) or Heat.category(int(piece[0]))=="":
				return false
			if not _valid_grade(piece[1]) or Heat.level(int(piece[0]),int(piece[1]))!=piece[1]:
				return false
	return true


static func _valid_equipment(inv: Dictionary,grill = {}) -> bool:
	var serials = inv.get("claws",{})
	var rack = inv.get("claw_rack",[])
	var last = inv.get("claw_serial",0)
	if serials is not Dictionary or rack is not Array or rack.size()>3 or inv.get("dropped",[]) is not Array:
		return false
	if typeof(last) not in [TYPE_FLOAT,TYPE_INT] or last<0 or int(last)!=last:
		return false
	var all: Array = rack.duplicate()
	if not _valid_grill(grill,all) or not _integer(inv.get("pistol_mag",0),18 if inv.get("pistol_mod")=="extended" else 12):
		return false
	var count := 0
	for i in range(-1,4):
		var id = inv.get("overflow",0) if i<0 else inv.slots[i]
		if typeof(id) not in [TYPE_INT,TYPE_FLOAT] or id<0 or id>=Items.KEYS.size() or int(id)!=id:
			return false
		if id==Items.Id.TIDE_CLAW:
			count += 1
			all.append(serials.get(str(i),0))
	var held = inv.get("held_claw",0)
	if typeof(held) not in [TYPE_FLOAT,TYPE_INT] or (held and not serials.values().has(held)):
		return false
	if count!=serials.size() or inv.bait.has(Items.Id.TIDE_CLAW):
		return false
	for row in inv.get("dropped",[]):
		if row is not Array or row.size()<4 or typeof(row[0]) not in [TYPE_INT,TYPE_FLOAT] or row[0]<1 or row[0]>=Items.KEYS.size() or int(row[0])!=row[0]:
			return false
		if row[0]==Items.Id.TIDE_CLAW:
			all.append(row[5] if row.size()>5 else 0)
	var seen := {}
	for uid in all:
		if typeof(uid) not in [TYPE_INT,TYPE_FLOAT] or uid<1 or uid>last or int(uid)!=uid or seen.has(int(uid)):
			return false
		seen[int(uid)] = true
	# Claws cannot be consumed or sold. Every issued serial must have one owner.
	return seen.size()==int(last)


static func _legacy_candidates_for(location: String, legacy: String, slot := 0) -> Array[String]:
	var out: Array[String] = []
	if slot == 1 and location == Store.slot_path(1):
		out.append_array([
			FILE, Store.backup_path(FILE),
			LEGACY, Store.backup_path(LEGACY),
			"user://coconut_bay_v1.json", Store.backup_path("user://coconut_bay_v1.json"),
		])
		return out
	if location == FILE or legacy != LEGACY:
		out.append(legacy)
		out.append(Store.backup_path(legacy))
		if location == FILE:
			out.append("user://coconut_bay_v1.json")
			out.append(Store.backup_path("user://coconut_bay_v1.json"))
	return out


static func _vec3_from_array(raw, fallback: Vector3) -> Vector3:
	if raw is Array and raw.size() >= 3:
		var v := Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
		if v.is_finite():
			return v
	return fallback


static func migrate_clock(seconds: float) -> float:
	# Old night was smoothstep(113,124,t)*(1-smoothstep(160,173,t)) > .65.
	var threshold := .5+sin(asin(.3)/3.)
	var dusk := 113.+11.*threshold
	var dawn := 160.+13.*(1.-threshold)
	var base := floorf(seconds/180.)*Clock.DAY
	var t := fmod(seconds,180.)
	if t <= dusk:
		# Old days after the first started partway through a continuous light interval.
		var morning := 180.-dawn if base>0. else 0.
		return base + minf(Clock.SUNSET-.001,Clock.SUNSET*(morning+t)/(morning+dusk))
	if t < dawn:
		return base + Clock.SUNSET + (Clock.DAY-Clock.SUNSET)*(t-dusk)/(dawn-dusk)
	# Already past the last night. Continue in the following morning.
	return base + Clock.DAY + Clock.SUNSET*(t-dawn)/(180.-dawn+dusk)


func _apply_content(content: Dictionary, status: int) -> void:
	var template := _default_data()
	for key in template:
		data[key] = bool(content[key]) if template[key] is bool else int(content[key])
	inventory = (content.get("inventory", {}) as Dictionary).duplicate(true)
	elites = content.get("elites",{}).duplicate(true)
	if int(content.get("schema_version",1))<14:
		for den in elites.values():
			den.hp = roundi(float(den.hp)*BADGER_HP/4.)
	scooter_owned = content.get("scooter_owned",false)
	var box = content.get("scooter_cargo",[0,0])
	cargo = [int(box[0]),int(box[1])]
	fuel = float(content.get("fuel",100.))
	fuel_delay = float(content.get("fuel_delay",0.))
	moon_seconds = float(content.get("moon_seconds",0.))
	summit_remaining = float(content.get("summit_remaining",0.)) if data.key else 0.
	food_effects = content.get("food_effects",{}).duplicate()
	var raw_cooking = content.get("cooking", {})
	cooking = (raw_cooking as Dictionary).duplicate(true) if raw_cooking is Dictionary else {}
	lore.clear()
	var raw_lore = content.get("lore", [])
	if raw_lore is Array:
		for item in raw_lore:
			if item is String and not lore.has(item):
				lore.append(item)
	shark_seen = content.get("shark_seen",false)==true
	# Read legacy progress before enabling the starter canoe.
	crab_won = bool(content.get("crab_won", data.boat))
	data.boat = true
	world_time = float(content.get("world_time", 0.0))
	last_night = int(content.get("last_night", -1))
	if int(content.get("schema_version",1)) < 13:
		world_time = migrate_clock(maxf(0.,world_time))
	shell_day = int(content.get("shell_day",-1))
	cache_day = int(content.get("cache_day",-1))
	moonfin_day = int(content.get("moonfin_day",-1))
	proof_position = _vec3_from_array(content.get("proof_position"), DEFAULT_PROOF)
	if data.key == Key.NONE and (data.lure or data.retry):
		data.points += 20
	data.lure = false
	data.retry = false
	sprint_enabled = bool(content.get("sprint_enabled", true))
	if not content.has("sprint_enabled"):
		data.dash = true
	boat_sunk = bool(content.get("boat_sunk", false))
	boat_hull = 0.0 if boat_sunk else clampf(float(content.get("boat_hull", 100.0)), 0.0, 100.0)
	schema_version = int(content.get("schema_version", 1))
	revision = maxi(0, int(content.get("revision", 0)))
	saved_at = str(content.get("saved_at", ""))
	player_health = clampf(float(content.get("player_health", 100.0)), 1.0, 100.0)
	player_hunger = clampf(float(content.get("player_hunger", 55.0)), 0.0, 100.0)
	has_live_pose = bool(content.get("has_live_pose", false))
	player_pos = _vec3_from_array(content.get("player_pos"), Vector3.ZERO)
	player_yaw = float(content.get("player_yaw", 0.0))
	player_on_boat = bool(content.get("player_on_boat", false))
	has_boat_pose = bool(content.get("has_boat_pose", false))
	boat_pos = _vec3_from_array(content.get("boat_pos"), Vector3.ZERO)
	boat_yaw = float(content.get("boat_yaw", 2.51))
	load_status = status
	load_error = ""
	write_locked = false
	io_issue = false
	using_backup = status in [Store.LoadStatus.BACKUP_RECOVERED, Store.LoadStatus.MIGRATED]


func load_save(location: String, legacy := LEGACY, slot := 0) -> int:
	reset_defaults()
	path = location
	slot_index = slot
	if path.is_empty():
		return load_status
	var legacy_list := _legacy_candidates_for(location, legacy, slot)
	var res := Store.read_json_with_fallback(path, _validate_payload, SCHEMA_VERSION, legacy_list)
	var status: int = int(res.status)
	load_status = status
	load_error = str(res.error)
	match status:
		Store.LoadStatus.OK, Store.LoadStatus.BACKUP_RECOVERED, Store.LoadStatus.MIGRATED:
			_apply_content(res.data as Dictionary, status)
		Store.LoadStatus.CORRUPTED, Store.LoadStatus.FUTURE_VERSION:
			write_locked = true
			io_issue = true
		Store.LoadStatus.EMPTY:
			write_locked = false
			io_issue = false
	return load_status


func load_slot(slot: int, root_dir := Store.WORLDS_DIR) -> int:
	var clamped := clampi(slot, 1, Store.SLOT_COUNT)
	return load_save(Store.slot_path(clamped, root_dir), LEGACY, clamped)


static func slot_summary(slot: int, root_dir := Store.WORLDS_DIR) -> Dictionary:
	var clamped := clampi(slot, 1, Store.SLOT_COUNT)
	var p := Store.slot_path(clamped, root_dir)
	var legacy_list := _legacy_candidates_for(p, LEGACY, clamped)
	var res := Store.read_json_with_fallback(p, _validate_payload, SCHEMA_VERSION, legacy_list)
	var status: int = int(res.status)
	# Future versions may use different types even for familiar keys.
	var content: Dictionary = {} if status == Store.LoadStatus.FUTURE_VERSION else res.data
	var occupied := status != Store.LoadStatus.EMPTY
	return {
		"slot": clamped,
		"path": p,
		"status": status,
		"occupied": occupied,
		"corrupted": status == Store.LoadStatus.CORRUPTED,
		"future_version": status == Store.LoadStatus.FUTURE_VERSION,
		"using_backup": status == Store.LoadStatus.BACKUP_RECOVERED,
		"migrated": status == Store.LoadStatus.MIGRATED,
		"camp_level": int(int(content.get("key", 0)) == Key.USED),
		"points": int(content.get("points", 0)),
		"seconds": int(content.get("seconds", 0)),
		"boat": bool(content.get("boat", false)),
		"boat_sunk": bool(content.get("boat_sunk", false)),
		"pass": bool(content.get("pass", false)),
		"saved_at": str(content.get("saved_at", "")),
		"revision": int(content.get("revision", 0)),
		"schema_version": int(res.get("schema_version", 0)),
		"error": str(res.get("error", "")),
	}


static func slot_summaries(root_dir := Store.WORLDS_DIR) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for i in range(1, Store.SLOT_COUNT + 1):
		list.append(slot_summary(i, root_dir))
	return list


static func delete_slot(slot: int, root_dir := Store.WORLDS_DIR) -> bool:
	var clamped := clampi(slot, 1, Store.SLOT_COUNT)
	return Store.delete_save_files(Store.slot_path(clamped, root_dir))


func commit() -> bool:
	if path.is_empty():
		return true
	if write_locked:
		io_issue = true
		return false
	return _write_snapshot(path, slot_index, using_backup)


func save_to_slot(slot: int, root_dir := Store.WORLDS_DIR) -> bool:
	# A menu summary may be stale. Recheck the destination and use its backup policy.
	if slot < 1 or slot > Store.SLOT_COUNT:
		return false
	var target := slot_summary(slot, root_dir)
	if target.corrupted or target.future_version or (write_locked and target.path == path):
		return false
	return _write_snapshot(target.path, slot, target.using_backup)


func _write_snapshot(destination: String, slot: int, preserve_backup: bool) -> bool:
	var world_id := Store.slot_id(slot) if slot > 0 else "custom"
	var save := Store.make_world_envelope(world_id, SCHEMA_VERSION, revision + 1, data)
	save["inventory"] = inventory
	save["cooking"] = cooking
	save["elites"] = elites
	save["food_effects"] = food_effects
	save["scooter_owned"] = scooter_owned
	save["scooter_cargo"] = cargo.duplicate()
	save["fuel"] = fuel
	save["fuel_delay"] = fuel_delay
	save["moon_seconds"] = moon_seconds
	save["summit_remaining"] = summit_remaining
	save["lore"] = lore.duplicate()
	save["shark_seen"] = shark_seen
	save["crab_won"] = crab_won
	save["world_time"] = world_time
	save["last_night"] = last_night
	save["shell_day"] = shell_day
	save["cache_day"] = cache_day
	save["moonfin_day"] = moonfin_day
	save["proof_position"] = [proof_position.x, proof_position.y, proof_position.z]
	save["sprint_enabled"] = sprint_enabled
	save["boat_hull"] = boat_hull
	save["boat_sunk"] = boat_sunk
	save["player_health"] = player_health
	save["player_hunger"] = player_hunger
	save["has_live_pose"] = has_live_pose
	save["player_pos"] = [player_pos.x, player_pos.y, player_pos.z]
	save["player_yaw"] = player_yaw
	save["player_on_boat"] = player_on_boat
	save["has_boat_pose"] = has_boat_pose
	save["boat_pos"] = [boat_pos.x, boat_pos.y, boat_pos.z]
	save["boat_yaw"] = boat_yaw
	var res := Store.atomic_write_json(destination, save, preserve_backup)
	io_issue = not bool(res.ok)
	if not io_issue:
		path = destination
		slot_index = slot
		revision = save.revision
		saved_at = save.saved_at
		schema_version = SCHEMA_VERSION
		write_locked = false
		using_backup = false
		load_status = Store.LoadStatus.OK
		load_error = ""
	return not io_issue


func add_lore(id: String) -> bool:
	if id.is_empty() or lore.has(id):
		return false
	lore.append(id)
	return true


func level() -> int:
	return int(data.key == Key.USED)


func owned(i: int) -> bool:
	return data.melee == i if i < 3 else data[["sidearm", "rod", "board"][i - 3]]


func buy(i: int, bag = null) -> String:
	var offer: Dictionary = Camp.SHOP_CATALOG[i]
	if level() < offer.min_camp_level:
		return "需先建成小屋"
	if i>=3 and owned(i):
		return "已经领过了"
	if data.points < offer.price:
		return "还差 %d 点  ·  抛给兔子教练凑学费" % (offer.price - data.points)
	if bag and i<4:
		if not bag.insert_item(offer.item_id):
			return "请先放下手中物品"
		bag.sync(false)
	data.points -= offer.price
	if i < 3:
		# The bag stores individual copies. This legacy field tracks the preferred fallback.
		data.melee = i
	else:
		data[["sidearm", "rod", "board"][i - 3]] = true
	commit()
	return "已获得  ·  " + offer.label


func crab_services() -> bool:
	return level()==1 and crab_won


func credit(amount: int) -> void:
	if amount<=0:
		return
	data.points += amount
	data.earned += amount
	income.emit(amount)


# Called once on the encounter's transition to DEFEATED, before the outro.
func win(which: int) -> void:
	match which:
		0:
			summit_remaining = SUMMIT_RESPAWN
			if data.key == Key.NONE:
				data.retry = false
				data.key = Key.GROUND
			credit(20)
		1:
			if not crab_won:
				crab_won = true
				data.receipt = true
			credit(30)
		2:
			data.pass = true
	commit()
