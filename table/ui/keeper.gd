class_name Keeper
extends RefCounted
## Keeps something on the phone so that it is never half written: first beside the old file, and only when that can be read
## again it takes its place. The one before stays as a second copy.


static func read(file: String) -> Variant:
	for name: String in [file, file + ".new", file + ".old"]:
		var got: Variant = _parse(name)
		if got != null:
			return got
	return null


static func write(file: String, what: Variant) -> bool:
	var f := FileAccess.open(file + ".new", FileAccess.WRITE)
	if not f:
		push_warning("cannot keep " + file)
		return false
	f.store_string(JSON.stringify(what))
	f.close()
	if _parse(file + ".new") == null: # no room, or the phone is broken: what was there stays
		push_warning("cannot keep " + file)
		return false
	if _parse(file) != null:
		if FileAccess.file_exists(file + ".old"):
			DirAccess.remove_absolute(file + ".old")
		DirAccess.rename_absolute(file, file + ".old")
	elif FileAccess.file_exists(file):
		DirAccess.remove_absolute(file)
	return DirAccess.rename_absolute(file + ".new", file) == OK


static func drop(file: String) -> void:
	for name: String in [file, file + ".new", file + ".old"]:
		if FileAccess.file_exists(name):
			DirAccess.remove_absolute(name)


static func _parse(file: String) -> Variant:
	if not FileAccess.file_exists(file):
		return null
	var json := JSON.new()
	return json.data if json.parse(FileAccess.get_file_as_string(file)) == OK else null
