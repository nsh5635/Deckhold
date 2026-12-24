class_name UnitLibrary
extends RefCounted
## Finds the units that have a body of their own. To add one, put a folder with the card's name in units/:
##   unit.json     what it is like (see units/README.md)
##   body.glb      model, skeleton and moves, without pictures
##   color.webp, orm.webp, normal.webp     and <part>_color.webp ... for a part with a skin of its own
##   card.jpg      its picture on the card
## Nothing else has to change. A card without a folder stands on the table as a small card.

const FOLDER := "res://units"


## Card id -> its unit.json
static func read_all() -> Dictionary[String, Dictionary]:
	var out: Dictionary[String, Dictionary] = {}
	for entry in ResourceLoader.list_directory(FOLDER):
		var id := entry.trim_suffix("/")
		var file := "%s/%s/unit.json" % [FOLDER, id]
		if FileAccess.file_exists(file):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
			if d is Dictionary:
				out[id] = d
			else:
				push_error("cannot read " + file)
	return out


## The blows that a unit's movements ask for, for Rules.open()
static func read_blows() -> Dictionary:
	var out := {}
	var all := read_all()
	for id in all:
		if all[id].has("attacks"):
			out[id] = all[id]["attacks"]
	return out
