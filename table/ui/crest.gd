class_name Crest
extends RefCounted
## The sign of a people: a shield, a leaf, fangs or a crescent.

const INK := {"human": Color("bcd6f7"), "elf": Color("8fe8c4"), "goblin": Color("ffc48a"), "dark": Color("d3b8ff")}


static func paint(c: CanvasItem, tribe: String, at: Vector2, high: float) -> void:
	Style.icon(c, tribe, at, high, INK[tribe])
