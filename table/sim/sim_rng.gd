class_name SimRng
extends RefCounted
## mulberry32: the same numbers as the web prototype for the same seed.

const MASK := 0xFFFFFFFF
var _s: int


func _init(start: int) -> void:
	_s = start & MASK


func roll() -> float:
	_s = (_s + 0x6D2B79F5) & MASK
	var t := ((_s ^ (_s >> 15)) * (1 | _s)) & MASK
	t = ((t + ((t ^ (t >> 7)) * (61 | t)) & MASK) & MASK) ^ t
	return float((t ^ (t >> 14)) & MASK) / 4294967296.0
