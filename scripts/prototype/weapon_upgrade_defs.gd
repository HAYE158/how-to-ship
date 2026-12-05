extends RefCounted
## T-37 枪械升级、改件、首杀凭证与玩家熟练度接口预留（Design §4.7 / §5）。
## 改件永不售卖（无 price 字段）、每把枪固定 1 个改件槽、允许空槽、必须同时带收益与代价。

const VALID_UNLOCK_SOURCES: Array[StringName] = [&"base_with_weapon", &"first_clear"]
const DEFAULT_MASTERY_COUNTERS := {
	&"headshot": 0,
	&"instant_scope": 0,
	&"counter_strafe": 0,
	&"streak": 0,
}


class WeaponModDef extends RefCounted:
	var mod_id: StringName = &""
	var weapon_ids: Array[StringName] = []
	var stat_deltas: Dictionary = {}
	var drawback_deltas: Dictionary = {}
	var unlock_source: StringName = &"base_with_weapon"
	var icon_path: String = ""
	var world_model_path: String = ""
	var albedo_path: String = ""
	var weapon_skill_id: StringName = &""
	var attach_model_path: String = ""
	var attach_socket: StringName = &""

	func validate() -> String:
		if mod_id == &"":
			return "mod_id 不能为空"
		if weapon_ids.is_empty():
			return "weapon_ids 不能为空"
		if stat_deltas.is_empty():
			return "stat_deltas 不能为空（改件必须提供收益）"
		if drawback_deltas.is_empty():
			return "drawback_deltas 不能为空（改件必须是换而不是纯加）"
		if unlock_source not in VALID_UNLOCK_SOURCES:
			return "unlock_source 非法: %s" % str(unlock_source)
		return ""

	func is_valid() -> bool:
		return validate().is_empty()

	func applies_to(weapon_id: StringName) -> bool:
		return weapon_ids.has(weapon_id)


class WeaponUpgradeDef extends RefCounted:
	var weapon_id: StringName = &""
	var tier_cap: int = 1
	var mod_slot_count: int = 1
	var mastery_milestones: Array[Dictionary] = []

	func validate() -> String:
		if weapon_id == &"":
			return "weapon_id 不能为空"
		if mod_slot_count != 1:
			return "每把枪固定 1 个改件槽（mod_slot_count 必须为 1）"
		if tier_cap < 1:
			return "tier_cap 必须 >= 1"
		return ""

	func is_valid() -> bool:
		return validate().is_empty()


class ModUnlockDef extends RefCounted:
	var unlock_id: StringName = &""
	var weapon_id: StringName = &""
	var mod_id: StringName = &""
	var source_encounter_id: StringName = &""
	var island_id: int = 1
	var drop_token: bool = true
	var ttl_sec: float = 60.0
	var grants_inventory: bool = false
	var banner_text_key: String = ""

	func validate() -> String:
		if unlock_id == &"" or weapon_id == &"" or mod_id == &"":
			return "unlock_id / weapon_id / mod_id 不能为空"
		if ttl_sec <= 0.0:
			return "ttl_sec 必须 > 0"
		if grants_inventory:
			return "凭证不进背包，grants_inventory 必须为 false"
		return ""

	func is_valid() -> bool:
		return validate().is_empty()


class PlayerWeaponState extends RefCounted:
	## 每枪最多 1 项改件；未装备或空槽记为 &"" 或缺键。
	var equipped_mods: Dictionary[StringName, StringName] = {}
	## 按玩家各自统计的熟练度：weapon_id -> { "counters": Dictionary, "rank": int }
	var mastery: Dictionary[StringName, Dictionary] = {}

	func get_equipped_mod(weapon_id: StringName) -> StringName:
		return equipped_mods.get(weapon_id, &"")

	func equip_mod(weapon_id: StringName, mod_id: StringName, owned_mods: Array[StringName]) -> bool:
		if mod_id == &"":
			equipped_mods.erase(weapon_id)
			return true
		if not owned_mods.has(mod_id):
			return false
		equipped_mods[weapon_id] = mod_id
		return true

	func unequip_mod(weapon_id: StringName) -> void:
		equipped_mods.erase(weapon_id)

	func get_mastery_rank(weapon_id: StringName) -> int:
		var entry: Dictionary = mastery.get(weapon_id, {})
		return int(entry.get("rank", 0))

	func record_mastery_event(weapon_id: StringName, counter_key: StringName, amount := 1) -> int:
		if amount <= 0:
			return get_mastery_rank(weapon_id)
		var entry: Dictionary = mastery.get(weapon_id, {
			"counters": DEFAULT_MASTERY_COUNTERS.duplicate(),
			"rank": 0,
		})
		var counters: Dictionary = entry["counters"]
		counters[counter_key] = int(counters.get(counter_key, 0)) + amount
		mastery[weapon_id] = entry
		return int(entry["rank"])

	func to_dict() -> Dictionary:
		var mods_out := {}
		for wid in equipped_mods:
			mods_out[String(wid)] = String(equipped_mods[wid])
		var mastery_out := {}
		for wid in mastery:
			mastery_out[String(wid)] = mastery[wid].duplicate(true)
		return {
			"equipped_mods": mods_out,
			"mastery": mastery_out,
		}

	func from_dict(data: Dictionary) -> void:
		equipped_mods.clear()
		mastery.clear()
		var mods_in: Dictionary = data.get("equipped_mods", {})
		for wid in mods_in:
			var mid := StringName(str(mods_in[wid]))
			if mid != &"":
				equipped_mods[StringName(str(wid))] = mid
		var mastery_in: Dictionary = data.get("mastery", {})
		for wid in mastery_in:
			if mastery_in[wid] is Dictionary:
				mastery[StringName(str(wid))] = (mastery_in[wid] as Dictionary).duplicate(true)


static func default_upgrade_defs() -> Dictionary[StringName, WeaponUpgradeDef]:
	var result: Dictionary[StringName, WeaponUpgradeDef] = {}
	for entry in [
		[&"pistol", 1],
		[&"rifle", 2],
		[&"sniper", 2],
	]:
		var def := WeaponUpgradeDef.new()
		def.weapon_id = entry[0]
		def.tier_cap = entry[1]
		def.mod_slot_count = 1
		result[def.weapon_id] = def
	return result


static func sample_mod_defs() -> Dictionary[StringName, WeaponModDef]:
	var result: Dictionary[StringName, WeaponModDef] = {}
	result[&"muzzle_brake"] = _make_mod(
		&"muzzle_brake", [&"rifle"],
		{"recoil_pitch_mult": -0.20}, {"hip_spread_mult": 0.10},
		&"base_with_weapon", &"", &"AttachMuzzle"
	)
	result[&"compensator"] = _make_mod(
		&"compensator", [&"rifle"],
		{"recoil_yaw_mult": -0.30}, {"recoil_pitch_mult": 0.10},
		&"base_with_weapon", &"", &"AttachMuzzle"
	)
	result[&"extended_mag"] = _make_mod(
		&"extended_mag", [&"pistol", &"rifle"],
		{"mag_size_mult": 0.50}, {"reload_sec_mult": 0.25},
		&"base_with_weapon", &"", &"AttachMag"
	)
	result[&"rupture_claw"] = _make_mod(
		&"rupture_claw", [&"pistol"],
		{"headshot_mult_add": 0.15}, {"mag_size_add": -2},
		&"first_clear", &"armor_pierce_shot", &"AttachMuzzle"
	)
	result[&"light_bolt"] = _make_mod(
		&"light_bolt", [&"sniper"],
		{"fire_rate_mult": 0.10}, {"recoil_pitch_mult": 0.10},
		&"base_with_weapon", &"", &"AttachOptic"
	)
	return result


static func sample_unlock_defs() -> Dictionary[StringName, ModUnlockDef]:
	var unlock := ModUnlockDef.new()
	unlock.unlock_id = &"mod_unlock:pistol:rupture_claw"
	unlock.weapon_id = &"pistol"
	unlock.mod_id = &"rupture_claw"
	unlock.source_encounter_id = &"general_claw"
	unlock.island_id = 1
	unlock.drop_token = true
	unlock.ttl_sec = 60.0
	unlock.grants_inventory = false
	unlock.banner_text_key = "banner.mod_unlocked.rupture_claw"
	return {unlock.unlock_id: unlock}


static func _make_mod(
	id: StringName,
	weapons: Array[StringName],
	stats: Dictionary,
	drawbacks: Dictionary,
	source: StringName,
	skill_id: StringName,
	socket: StringName
) -> WeaponModDef:
	var mod := WeaponModDef.new()
	mod.mod_id = id
	mod.weapon_ids = weapons
	mod.stat_deltas = stats
	mod.drawback_deltas = drawbacks
	mod.unlock_source = source
	mod.albedo_path = "res://assets/道具/firearms_albedo.png"
	mod.weapon_skill_id = skill_id
	mod.attach_socket = socket
	return mod
