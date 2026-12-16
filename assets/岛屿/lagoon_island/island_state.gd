extends RefCounted
## One local host, one ledger. A key on the ground and a key in hand cannot coexist.
const Camp := preload("res://scripts/prototype/camp_defs.gd")
const FILE := "user://coconut_bay_v3.json"
const LEGACY := "user://coconut_bay_v2.json"
var crab_won := false
var world_time := 0.
var last_night := -1
var proof_position := Vector3(38.6,1.,3.45)
var sprint_enabled := true
enum Key { NONE, GROUND, HELD, USED }
var path := FILE
var data := {
	"pole":false, "points":0, "earned":0, "melee":-1, "lure":false, "retry":false,
	"key":Key.NONE, "sidearm":false, "rod":false, "board":false, "boat":false, "pass":false,
	"sea":0, "land":0, "creel":0, "game":0, "caught":0, "rabbits":0, "gift":false,
	"deaths":0, "receipt":false, "charm":false, "dash":true, "seconds":0
}
var io_issue := false
var using_backup := false
var inventory := {}


func load_save(location: String, legacy := LEGACY) -> void:
	path = location
	if path.is_empty():
		return
	var candidates := [path,path+".previous"]
	if (path==FILE or legacy!=LEGACY) and not FileAccess.file_exists(path) and not FileAccess.file_exists(path+".previous"):
		candidates = [legacy,legacy+".previous"]
		if path==FILE:
			candidates.append_array(["user://coconut_bay_v1.json","user://coconut_bay_v1.json.previous"])
	for candidate in candidates:
		if not FileAccess.file_exists(candidate):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(candidate))!=OK:
			continue
		var content = json.data
		if content is not Dictionary:
			continue
		var valid := true
		for key in data:
			var field = content.get(key)
			if (data[key] is bool and field is not bool) or (data[key] is int and
					(typeof(field) not in [TYPE_FLOAT,TYPE_INT] or field < (-1 if key=="melee" else 0))):
				valid = false
				break
		if not valid or content.key>Key.USED or content.melee>2:
			continue
		var inv = content.get("inventory",{})
		if inv is not Dictionary:
			continue
		if inv.has("slots") and (inv.slots is not Array or inv.slots.size()!=4 or
				inv.get("bait") is not Array or inv.bait.size()!=6 or inv.get("counts") is not Array or inv.counts.size()!=6 or
				int(inv.get("active",-2)) not in range(-1,6)):
			continue
		for key in data:
			data[key] = content[key] if data[key] is bool else int(content[key])
		inventory = inv
		crab_won = bool(content.get("crab_won",data.boat))
		world_time = float(content.get("world_time",0.))
		last_night = int(content.get("last_night",-1))
		if content.has("proof_position"):
			var p: Array = content.proof_position
			proof_position = Vector3(p[0],p[1],p[2])
		if data.key==Key.NONE and (data.lure or data.retry):
			data.points += 20
		data.lure = false
		data.retry = false
		sprint_enabled = content.get("sprint_enabled",true)
		if not content.has("sprint_enabled"):
			data.dash = true
		using_backup = candidate!=path
		return


func commit() -> void:
	if path.is_empty():
		return
	var tmp := path+".pending"
	var f := FileAccess.open(tmp,FileAccess.WRITE)
	io_issue = true
	if not f:
		return
	var save := data.duplicate()
	save.inventory = inventory
	save.crab_won = crab_won
	save.world_time = world_time
	save.last_night = last_night
	save.proof_position = [proof_position.x,proof_position.y,proof_position.z]
	save.sprint_enabled = sprint_enabled
	f.store_string(JSON.stringify(save))
	f.flush()
	var saved := f.get_error()==OK
	f.close()
	if not saved:
		return
	if not using_backup and FileAccess.file_exists(path) and DirAccess.rename_absolute(path,path+".previous")!=OK:
		return
	io_issue = DirAccess.rename_absolute(tmp,path)!=OK
	if not io_issue:
		using_backup = false


func level() -> int:
	return int(data.key==Key.USED)


func owned(i: int) -> bool:
	return data.melee==i if i<3 else data[["sidearm","rod","board"][i-3]]


func buy(i: int) -> String:
	var offer: Dictionary = Camp.SHOP_CATALOG[i]
	if level()<offer.min_camp_level:
		return "需先建成小屋"
	if owned(i):
		return "已经领过了"
	if i<3 and data.melee>=0:
		return "本次航程已选定随身装备"
	if data.points<offer.price:
		return "还差 %d 点  ·  抛给白耳朵结款" % (offer.price-data.points)
	data.points -= offer.price
	if i<3:
		data.melee = i
	else:
		data[["sidearm","rod","board"][i-3]] = true
	commit()
	return "已获得  ·  "+offer.label


func unlock_boat() -> void:
	if level() and crab_won and not data.boat:
		data.boat = true


func win(which: int) -> void:
	match which:
		0:
			if data.key!=Key.NONE:
				return
			data.retry = false
			data.key = Key.GROUND
		1:
			if crab_won:
				return
			crab_won = true
			unlock_boat()
			data.receipt = true
		2:
			if not data.boat or not data.rod:
				return
			data.pass = true
	commit()
