extends RefCounted
## Reusable atomic JSON save store with multi-slot paths, backup rotation,
## corruption detection, future-version refusal, and shared WorldSave envelopes
## (aligned with design.md §5 for both single-player Lagoon and future LAN host saves).
class_name SaveStore

const WORLDS_DIR := "user://worlds"
const INDEX_FILE := "user://worlds/index.json"
const SLOT_COUNT := 3

enum LoadStatus {
	EMPTY,
	OK,
	BACKUP_RECOVERED,
	MIGRATED,
	CORRUPTED,
	FUTURE_VERSION,
}


static func slot_id(slot: int) -> String:
	return "slot_%d" % clampi(slot, 1, SLOT_COUNT)


static func slot_path(slot: int, root_dir := WORLDS_DIR) -> String:
	return "%s/%s/save.json" % [root_dir.trim_suffix("/"), slot_id(slot)]


static func backup_path(path: String) -> String:
	return path + ".previous"


static func pending_path(path: String) -> String:
	return path + ".pending"


static func now_timestamp() -> String:
	return Time.get_datetime_string_from_system(false, true)


static func ensure_parent_dir(path: String) -> Error:
	if path.is_empty():
		return ERR_INVALID_PARAMETER
	var dir_path := path.get_base_dir()
	if dir_path.is_empty() or dir_path == "user:" or dir_path == "user://":
		return OK
	return DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))


static func _parse_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"exists": false, "ok": false, "data": {}, "error": "missing"}
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return {"exists": true, "ok": false, "data": {}, "error": "empty_file"}
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"exists": true, "ok": false, "data": {}, "error": "json_parse"}
	if json.data is not Dictionary:
		return {"exists": true, "ok": false, "data": {}, "error": "not_object"}
	return {"exists": true, "ok": true, "data": json.data as Dictionary, "error": ""}


static func read_json_with_fallback(
	path: String,
	validator: Callable,
	max_schema_version: int,
	legacy_paths: Array[String] = []
) -> Dictionary:
	if path.is_empty():
		return {"status": LoadStatus.EMPTY, "data": {}, "source": "", "schema_version": 0, "error": ""}
	var primary_exists := FileAccess.file_exists(path)
	var bak_path := backup_path(path)
	var bak_exists := FileAccess.file_exists(bak_path)

	if primary_exists:
		var parsed := _parse_json_file(path)
		if parsed.ok:
			var content: Dictionary = parsed.data
			var ver := int(content.get("schema_version", 1))
			if ver > max_schema_version:
				return {
					"status": LoadStatus.FUTURE_VERSION,
					"data": content,
					"source": path,
					"schema_version": ver,
					"error": "schema_version %d > %d" % [ver, max_schema_version],
				}
			if not validator.is_valid() or bool(validator.call(content)):
				return {
					"status": LoadStatus.OK,
					"data": content,
					"source": path,
					"schema_version": ver,
					"error": "",
				}

	if bak_exists:
		var parsed_bak := _parse_json_file(bak_path)
		if parsed_bak.ok:
			var content_bak: Dictionary = parsed_bak.data
			var ver_bak := int(content_bak.get("schema_version", 1))
			if ver_bak > max_schema_version:
				return {
					"status": LoadStatus.FUTURE_VERSION,
					"data": content_bak,
					"source": bak_path,
					"schema_version": ver_bak,
					"error": "backup schema_version %d > %d" % [ver_bak, max_schema_version],
				}
			if not validator.is_valid() or bool(validator.call(content_bak)):
				return {
					"status": LoadStatus.BACKUP_RECOVERED,
					"data": content_bak,
					"source": bak_path,
					"schema_version": ver_bak,
					"error": "",
				}

	if primary_exists or bak_exists:
		return {
			"status": LoadStatus.CORRUPTED,
			"data": {},
			"source": path if primary_exists else bak_path,
			"schema_version": 0,
			"error": "primary_and_backup_unreadable",
		}

	for legacy: String in legacy_paths:
		if not FileAccess.file_exists(legacy):
			continue
		var parsed_legacy := _parse_json_file(legacy)
		if not parsed_legacy.ok:
			continue
		var content_legacy: Dictionary = parsed_legacy.data
		var ver_legacy := int(content_legacy.get("schema_version", 1))
		if ver_legacy > max_schema_version:
			continue
		if not validator.is_valid() or bool(validator.call(content_legacy)):
			return {
				"status": LoadStatus.MIGRATED,
				"data": content_legacy,
				"source": legacy,
				"schema_version": ver_legacy,
				"error": "",
			}

	return {"status": LoadStatus.EMPTY, "data": {}, "source": "", "schema_version": 0, "error": ""}


static func atomic_write_json(path: String, payload: Dictionary, preserve_backup := false) -> Dictionary:
	if path.is_empty():
		return {"ok": true, "error": ""}
	var dir_err := ensure_parent_dir(path)
	if dir_err != OK:
		return {"ok": false, "error": "mkdir_failed"}
	var tmp := pending_path(path)
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if not f:
		return {"ok": false, "error": "open_pending_failed"}
	var encoded := JSON.stringify(payload)
	f.store_string(encoded)
	f.flush()
	var write_ok := f.get_error() == OK
	f.close()
	if not write_ok:
		return {"ok": false, "error": "write_pending_failed"}
	# Verify pending file parses back cleanly before touching the live save or backup.
	var verify := _parse_json_file(tmp)
	if not verify.ok:
		return {"ok": false, "error": "verify_pending_failed"}
	var bak := backup_path(path)
	if not preserve_backup and FileAccess.file_exists(path):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		if DirAccess.rename_absolute(path, bak) != OK:
			return {"ok": false, "error": "rotate_backup_failed"}
	elif FileAccess.file_exists(path):
		# preserve_backup == true (e.g. recovering from .previous): keep existing .previous untouched.
		DirAccess.remove_absolute(path)
	if DirAccess.rename_absolute(tmp, path) != OK:
		return {"ok": false, "error": "promote_pending_failed"}
	return {"ok": true, "error": ""}


static func delete_save_files(path: String) -> bool:
	if path.is_empty():
		return true
	var all_ok := true
	for candidate in [path, backup_path(path), pending_path(path)]:
		if FileAccess.file_exists(candidate):
			if DirAccess.remove_absolute(candidate) != OK:
				all_ok = false
	return all_ok


static func load_active_slot(index_file := INDEX_FILE) -> int:
	var parsed := _parse_json_file(index_file)
	if not parsed.ok:
		return 1
	return clampi(int(parsed.data.get("active_slot", 1)), 1, SLOT_COUNT)


static func save_active_slot(slot: int, index_file := INDEX_FILE) -> bool:
	var clamped := clampi(slot, 1, SLOT_COUNT)
	var res := atomic_write_json(index_file, {
		"schema_version": 1,
		"active_slot": clamped,
		"updated_at": now_timestamp(),
	})
	return bool(res.ok)


static func make_world_envelope(world_id: String, schema_version: int, revision: int, payload: Dictionary) -> Dictionary:
	var out := payload.duplicate(true)
	out["schema_version"] = schema_version
	out["world_id"] = world_id
	out["revision"] = revision
	out["saved_at"] = now_timestamp()
	return out


static func default_player_record(player_id: String) -> Dictionary:
	return {
		"player_id": player_id,
		"pistol_claimed": false,
		"personal_grants": [],
		"equipped_ids": [],
		"active_skills": ["sprint", "dash"],
		"equipped_mods": {},
		"mastery": {},
	}
