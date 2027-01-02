class_name Gate
extends Control
## After the first lesson the lobby leads to the arena and nowhere else; every stage that is won opens a few more places.
## Which, and after how many stages: "gates" in data/arena.json. This is the lock that lies on the button of a closed place.

static var open := false ## in tests and pictures: nothing is closed
var _at: Vector2
var _high: float


## The stage, from 1, that must be won before one may go there; 0 when the way is free
static func stage(me: Profile, where: String) -> int:
	var n := int(Arena.data["gates"].get(where.trim_prefix("tab "), [0])[0])
	return n if not open and me.arena < n and not me.has_all() else 0


## What the last victory has opened, in words
static func opened(arena: int) -> Array[String]:
	var out: Array[String] = []
	for row: Array in Arena.data["gates"].values():
		if int(row[0]) == arena and row[1] and Words.of(row[1]) not in out:
			out.append(Words.of(row[1]))
	return out


## The bar below on any page
static func dress(nav: NavBar, me: Profile) -> void:
	for i in nav.tabs.size():
		put(nav.tabs[i], stage(me, NavBar.PLACES[i][0]) > 0, Vector2(60, 68))


## Shuts a button or opens it again; at: where the lock lies, high: its size
static func put(b: Button, shut: bool, at: Vector2, high: float = 17) -> void:
	var old := b.get_node_or_null("Gate") as Gate
	b.self_modulate = Color(0.5, 0.5, 0.56) if shut else Color.WHITE
	if shut and not old:
		old = Gate.new()
		old.name = "Gate"
		old.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(old)
	if old:
		old.visible = shut
		old._at = at
		old._high = high
		old.queue_redraw()


func _draw() -> void:
	draw_circle(_at, _high * 0.82, Color(0.03, 0.05, 0.06, 0.82), true, -1, true)
	draw_arc(_at, _high * 0.82, 0, TAU, 32, Goth.GILT, 1.5, true)
	Style.icon(self, "lock", _at, _high, Style.CREAM)
