class_name Land
extends RefCounted
## One of the five places. kind "" = still empty, owner -1 = nobody's.

var n: int
var kind: String
var owner: int = -1
var by: int = -1 ## who is taking it
var hold: int


func _init(place: int, what: String, whose: int) -> void:
	n = place
	kind = what
	owner = whose
