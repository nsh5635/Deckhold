class_name LandMarks
extends Control
## Over the lands during a match: whoever touches a land sees for a while the small sign of what it does, in the colour of
## its owner (the words come above, TopBar.ask_land), and always the ring that fills while a land is being taken.

const STAYS := 3.0 ## seconds a sign is seen
const R := 15.0
const RING := 35.0
var _fight: FightView
var _t: float
var _shown := 0 ## the land that was touched
var _until := 0.0


func _init(fight: FightView) -> void:
	_fight = fight
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


func run(dt: float) -> void:
	_t += dt
	queue_redraw()


## Which land lies there; 0 for none
func at(p: Vector2) -> int:
	for n in range(1, 6):
		if visible and _fight.game.lands[n].kind and Geometry2D.is_point_in_polygon(p, _ground(n)):
			return n
	return 0


func show_sign(n: int) -> void:
	_shown = n
	_until = _t + STAYS


func _ground(n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(_on_screen(n, Vector3(-0.95 if q.x < 0 else 0.8, 0, q.y * 0.9) if _fight.camera.base else Vector3(q.x * 1.02, 0, (-0.85 if q.y < 0 else 0.68))))
	return out


## Opposite to the flag, where neither name nor cards lie
func _spot(n: int) -> Vector2:
	return _on_screen(n, _corner(-0.8 if n == 3 else -0.8 * LandsView.flag_side(_fight.rules, n)))


## A land that is seen from the side is less wide and deeper
func _corner(x: float) -> Vector3:
	return Vector3(-0.75, 0.1, -x * 0.68) if _fight.camera.base else Vector3(x, 0.1, -0.52)


func _on_screen(n: int, off: Vector3) -> Vector2:
	var p := _fight.rules.places[n]
	return _fight.camera.on_screen(_fight.field.at(p.x, p.y) * Shapes.S * Vector3(1, 0, 1) + off)


static func sign_of(kind: String) -> String:
	return HelpView.OF["land_" + kind][0][0] if HelpView.OF.has("land_" + kind) else "land"


func _draw() -> void:
	var g := _fight.game
	if not g:
		return
	var at_ := _shown if _t < _until and g.lands[_shown] and g.lands[_shown].kind else 0
	if at_:
		var l := g.lands[at_]
		var c := _spot(at_)
		var tint := Style.SAND if l.owner < 0 else Style.TEAM[l.owner]
		draw_circle(c, R + 2.5, Color(Style.COAL, 0.6), true, -1, true)
		draw_circle(c, R, tint, true, -1, true)
		draw_circle(c, R - 2.5, Color("10201d") if l.owner == 0 else Color("2a120c") if l.owner == 1 else Color("262016"), true, -1, true)
		Style.icon(self, sign_of(l.kind), c, R * 1.25, tint.lightened(0.35))
	if g.winner < 0:
		for n in range(1, 6):
			if g.lands[n].kind:
				_draw_ring(g, n)


## Seconds until the land changes hands, or why it does not
func _draw_ring(g: MatchSim, n: int) -> void:
	var l := g.lands[n]
	var c := _on_screen(n, Vector3(0, 0.62, 0))
	if l.by < 0:
		if l.owner != 0 and _both(g, n):
			_say("적을 몰아내면 차지", c, Style.SAND)
		return
	var ours := l.by == 0
	var whole := float(g.capture_time(l))
	var part := clampf(l.hold / whole, 0, 1)
	var tint := Style.TEAM[l.by]
	var beat := 1 + 0.05 * sin(_t * (13 if part > 0.6 else 8))
	var r := RING * beat
	Goth.light(self, c, r * 2.1, 0.35 + 0.3 * part, tint)
	draw_circle(c, r, Color(Style.COAL, 0.66), true, -1, true)
	draw_arc(c, r - 4, 0, TAU, 48, Color(1, 1, 1, 0.22), 7, true)
	if part > 0.01:
		draw_arc(c, r - 4, -PI / 2, -PI / 2 + TAU * part, 48, tint, 7, true)
		draw_circle(c + Vector2.from_angle(-PI / 2 + TAU * part) * (r - 4), 5.5, Color.WHITE, true, -1, true)
	Style.write(self, str(ceili((whole - l.hold) / Rules.TPS)), c, 32, Style.INK, 0.5, 1)
	_say("차지하는 중" if ours else "빼앗겨요!", c + Vector2(0, r + 13), tint.lightened(0.3))


func _say(text: String, c: Vector2, color: Color) -> void:
	var w := Style.wide(text, 15)
	draw_style_box(Style.box(Color(Style.COAL, 0.8), 11), Rect2(c.x - w / 2 - 10, c.y - 11, w + 20, 22))
	Style.write(self, text, c, 15, color)


static func _both(g: MatchSim, n: int) -> bool:
	var there := [false, false]
	for u in g.units:
		if u.hp > 0 and u.at == n and u.to < 0:
			there[u.team] = true
	return there[0] and there[1]
