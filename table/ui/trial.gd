class_name Trial
extends RefCounted
## The one switch of the trial version: gold and gems without end, and every card and castle is there. What a person really
## has gathered stays untouched below it. data/trial.json must say false before the game goes to a shop.

const FILE := "res://data/trial.json"

static var on: bool = (JSON.parse_string(FileAccess.get_file_as_string(FILE)) as Dictionary)["on"]
