class_name Buzzer
extends Node
## Makes the phone tremble in the patterns of data/buzz.json, if its owner wants that.

const FILE := "res://data/buzz.json"
var felt: Array[String] = [] ## the names of all that were played, for the tests
var _me: Profile
var _all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
var _next: Array[Array] = [] ## seconds left, how long, how strong


func _init(me: Profile) -> void:
	_me = me


## A new pattern ends the one before
func play(what: String) -> void:
	felt.append(what)
	_next.clear()
	if not _me.buzz:
		return
	var at := 0.0
	for step: Dictionary in _all[what]:
		at += float(step.get("wait", 0)) / 1000
		_next.append([at, int(step["ms"]), float(step["strength"])])
	_process(0)


func _process(dt: float) -> void:
	for q in _next:
		q[0] -= dt
	while _next and _next[0][0] <= 0:
		var q: Array = _next.pop_front()
		Input.vibrate_handheld(q[1], q[2])
