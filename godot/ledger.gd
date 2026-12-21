extends RefCounted

const G = preload("res://game.gd")
const SAVE = "user://dungeon.json"
const MAX_BYTES = 1024 * 1024

static func read(file_name: String, legacy := false) -> Dictionary:
	var file := FileAccess.open(file_name, FileAccess.READ)
	if not file or file.get_length() > MAX_BYTES:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return G.import_legacy(json.data) if legacy else G.restore(json.data)

static func write(s: Dictionary, file_name := SAVE) -> bool:
	var temp := file_name + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(s))
	file.flush()
	var status := file.get_error()
	file.close()
	if status != OK:
		return false
	var backup := file_name + ".bak"
	if FileAccess.file_exists(file_name) and not read(file_name).is_empty():
		if DirAccess.copy_absolute(file_name, backup) != OK:
			return false
	return DirAccess.rename_absolute(temp, file_name) == OK
