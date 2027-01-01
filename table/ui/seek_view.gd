class_name SeekView
extends Page
## Looks for an opponent: a reel of players spins and stops at one, he comes down on his half, and the match begins.

const FACES: Array[String] = ["goblin_warrior", "elf_archer", "vampire", "mace_knight", "bone_ogre", "elf_blade", "werewolf", "pikeman", "shaman", "druid", "bones", "healer",
	"spiker", "rider", "warden", "swordsman", "bomber", "scout", "zombie", "hook", "goblin_knifer", "elf_tree", "bat", "wall_archer"]
const OF := {"goblin": "goblin_warrior", "elf": "elf_blade", "dark": "vampire", "human": "mace_knight"} ## who stands for a people
const TIPS: Array[String] = ["실력이 비슷한 상대를 찾고 있습니다", "상대가 갑옷 끈을 묶고 있습니다", "성문을 두드리는 중입니다"]
const OURS := { ## the picture of our half and its people, where their faces begin in it (0 above, 1 below), and the dark it ends in
	"human": [0.365, Color("0b1826")],
	"elf": [0.29, Color("0c1f10")],
	"goblin": [0.25, Color("2a0d07")],
	"dark": [0.33, Color("150a24")],
	"all": [0.0, Color("171410")], ## the four dragons, for a deck of several peoples
}
const SPIN := 4.6 ## seconds until the reel stands
const REST := 0.55 ## it rests on him before he comes
const STAY := 2.75 ## then so long until the match
const LONGER := 1.6 ## in the arena there is more to read
const LAST := 58 ## his row
const ROW := 104.0

class Row:
	var name: String
	var font: Font
	var flag: Texture2D
	var face: String
	var level: int
	var trophies: int

var stage := -1 ## of the arena: no reel then, the two peoples meet at once
var back: GoldButton
var foe: Foe
var people: String ## whose deck is borrowed in the arena
var ours := "all" ## a key of OURS
var _choice: Choice
var _rules: Rules
var _me: Profile
var _hall := Control.new()
var _reel := Control.new()
var _window := Control.new()
var _t: float
var _at_row := -1
var _heard: Dictionary[String, bool] = {}
var _rows: Array[Row] = []
var _portraits: Dictionary[String, Texture2D] = {} ## only while the page is seen


func _init(choice: Choice, rules: Rules, me: Profile) -> void:
	super()
	_choice = choice
	_rules = rules
	_me = me
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for q: Array in [[_hall, _draw_hall], [_reel, _draw_reel], [_window, _draw_window]]:
		var c: Control = q[0]
		c.show_behind_parent = true
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.draw.connect(q[1])
		add_child(c)
	_reel.clip_contents = true
	back = GoldButton.new("뒤로", "left", go.emit.bind("lobby"))
	add_child(back)


func open() -> void:
	super()
	if stage < 0:
		foe = _choice.seek()
		ours = _choice.people()
	else:
		foe = _choice.foe
		ours = people
	_t = 0.0 if stage < 0 else SPIN + REST
	_at_row = -1
	_heard.clear()
	back.visible = stage < 0
	if stage < 0:
		_fill()
	queue_redraw()


## Those who fly past, of all languages by turns, and at last the one who was found
func _fill() -> void:
	_rows.clear()
	var names := _choice.foes.names
	var tongues := names.keys()
	var from := randi() % 100
	for i in LAST + 3:
		var r := Row.new()
		if i % tongues.size() == 0:
			tongues.shuffle()
		var tongue: String = tongues[i % tongues.size()]
		var list: Array = names[tongue]
		r.name = list[(from + i / tongues.size()) % list.size()]
		r.font = Words.font_of(tongue)
		r.flag = Words.flag(tongue)
		r.face = FACES[(from + i * 7) % FACES.size()]
		r.level = maxi(1, _me.level + randi_range(-2, 3))
		r.trophies = maxi(0, _me.trophies + randi_range(-60, 60))
		_rows.append(r)
	for i in range(1, _rows.size()):
		if _rows[i].name == foe.name: # he is seen only once
			_rows[i].name = _rows[i - 1].name
			_rows[i].font = _rows[i - 1].font
			_rows[i].flag = _rows[i - 1].flag
	_rows[LAST].name = foe.name
	_rows[LAST].font = Words.font_of(foe.tongue)
	_rows[LAST].flag = Words.flag(foe.tongue)
	_rows[LAST].face = OF[foe.tribe]
	_rows[LAST].level = foe.level
	_rows[LAST].trophies = foe.trophies


func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		_portraits.clear()


func _portrait(unit: String) -> Texture2D:
	if not _portraits.has(unit):
		_portraits[unit] = CardFaces.portrait(unit)
	return _portraits[unit]


func _place() -> void:
	_hall.size = size
	_window.size = size
	var inner := _box().grow(-13)
	lay(_reel, inner)
	lay(back, Rect2(ScreenFit.column(size.x, 8).x, ScreenFit.top - 11, WayBar.WIDE, WayBar.HIGH))


func _box() -> Rect2:
	return Rect2(size.x / 2 - 182, ScreenFit.top + 1, 364, minf(310, size.y * 0.33))


## Which row stands in the middle after so many seconds
static func _turned(t: float) -> float:
	return LAST * (1 - pow(1 - clampf(t / SPIN, 0, 1), 3))


func _hear(what: String, when: float) -> void:
	var key := what + str(when)
	if _t >= when and not _heard.has(key):
		_heard[key] = true
		Sound.play(what)


func _process(dt: float) -> void:
	if not is_visible_in_tree() or not foe:
		return
	run(minf(dt, 0.1))


func run(dt: float) -> void:
	_t += dt
	var row := roundi(_turned(_t))
	if row != _at_row and _t < SPIN:
		_at_row = row
		Sound.play("flick")
	var come := SPIN + REST
	for q: Array in [["pack_rare", SPIN + 0.02], ["swing", come], ["slam", come + 0.28], ["heavy", come + 0.62], ["weight", come + 0.62], ["boom", come + 0.62], ["count", come + 1.6], ["count", come + 2.2]]:
		_hear(q[0], q[1])
	if _me.buzz and _t >= come + 0.62 and not _heard.has("buzz"):
		_heard["buzz"] = true
		Input.vibrate_handheld(120, 1.0)
	back.visible = _t < SPIN
	queue_redraw()
	if _t >= come + _stay():
		go.emit("match")


func _stay() -> float:
	return STAY + (LONGER if stage >= 0 else 0.0)


# ---- the picture

func _draw() -> void:
	var v := _t - SPIN - REST # since he comes
	var shake := Vector2.ZERO
	for hit: float in [0.28, 0.62]:
		if v > hit:
			shake += Vector2(sin(v * 91), cos(v * 77)) * 9 * exp(-(v - hit) * 11)
	draw_set_transform(shake)
	for c: Control in [_hall, _reel, _window]:
		c.visible = v < 0.29
		c.queue_redraw()
	var a := Vector2(0, size.y * 0.28)
	var b := Vector2(size.x, size.y * 0.515)
	if v > 0 and foe:
		var p := clampf(v / 0.28, 0, 1)
		var img := art("foe_" + foe.tribe)
		var w := size.x * (1.06 + 0.05 * clampf(v / 4, 0, 1))
		var up := minf(0, (size.y - 956) * 0.25)
		draw_texture_rect(img, Rect2((size.x - w) / 2, up - size.y * 0.62 * (1 - p * p), w, w * img.get_height() / img.get_width()), false)
	_draw_ours(a, b)
	var flare := exp(-(v - 0.28) * 5) if v > 0.28 else 0.0
	for line: Array in [[26 + 40 * flare, 0.16 + 0.4 * flare], [14, 0.35], [6, 1.0]]:
		draw_line(a - Vector2(20, 10.7), b + Vector2(20, 10.7), Color("fff1c9", minf(line[1], 1)), line[0], true)
	if stage >= 0:
		_draw_guests(size.y - 318)
		_draw_people(Vector2(size.x / 2, size.y - 236), "나의 종족", ours, Color("1c4a39"), Color("0a1d18"))
	else:
		_plate(Vector2(size.x / 2, size.y - 236), Words.who(_me.name), Style.BOLD, Words.now, _me.face, _me.level, _me.trophies, _me.badge, Color("1c4a39"), Color("0a1d18"), "")
	if v > 0.28:
		var s := clampf((v - 0.28) / 0.2, 0, 1)
		var at := Vector2(size.x / 2 - (1 - s) * (1 - s) * size.x, ScreenFit.top + 34)
		if stage >= 0:
			_draw_people(at + Vector2(0, 4), "상대 종족", foe.tribe, Color("5a1c14"), Color("220907"))
		else:
			_plate(at, foe.name, Words.font_of(foe.tongue), foe.tongue, OF[foe.tribe], foe.level, foe.trophies, foe.badge, Color("5a1c14"), Color("220907"),
			Words.of(_rules.tribes[foe.tribe]) + "   ·   ")
	if v > 0.45: # VS falls on the line
		var s := clampf((v - 0.45) / 0.17, 0, 1)
		var big := lerpf(4.2, 1, s * s)
		if v > 0.62:
			Goth.light(self, (a + b) / 2, 120 + 380 * (v - 0.62), 0.9 * exp(-(v - 0.62) * 3.5))
		draw_set_transform_matrix(Transform2D(Vector2(1, -0.06) * big, Vector2(-0.2, 1) * big, (a + b) / 2 + shake))
		Style.title(self, "VS", Vector2.ZERO, 78, 0, Color("33190a", s), 18, 5, Color(Style.CREAM, s))
		draw_set_transform(shake)
	_draw_words(Vector2(size.x / 2, size.y - 128), v)
	if _t > SPIN and _t < SPIN + 0.25:
		draw_rect(Rect2(-20, -20, size.x + 40, size.y + 40), Color(1, 0.95, 0.8, 0.45 * (1 - (_t - SPIN) / 0.25)))
	draw_set_transform(Vector2.ZERO)


## Our half: the people of the deck below the slanted line
func _draw_ours(a: Vector2, b: Vector2) -> void:
	var t := art("scene/people_" + ours)
	var night: Color = OURS[ours][1]
	var high := size.x * t.get_height() / t.get_width()
	var top := minf(a.y, b.y - high * float(OURS[ours][0]))
	var foot := top + high
	draw_rect(Rect2(-20, foot - 60, size.x + 40, maxf(0, size.y - foot + 80)), night)
	var points := PackedVector2Array([a, b, Vector2(size.x, foot), Vector2(0, foot)])
	var uvs := PackedVector2Array()
	for p in points:
		uvs.append(Vector2(p.x / size.x, (p.y - top) / high))
	draw_polygon(points, PackedColorArray([Color.WHITE]), uvs, t)
	draw_rect(Rect2(-20, a.y, 20.5, size.y), night)
	draw_rect(Rect2(size.x - 0.5, b.y, 20, size.y), night)
	Style.fade(self, Rect2(-20, size.y - 330, size.x + 40, 150), Color(night, 0), Color(night, 0.92))
	Style.fade(self, Rect2(-20, size.y - 180, size.x + 40, 200), Color(night, 0.92), night.darkened(0.4))


func _draw_words(mid: Vector2, v: float) -> void:
	if _t < SPIN:
		Goth.serif(self, Words.of("상대를 찾는 중") + ".".repeat(1 + int(_t * 3) % 3), mid, 28)
		var tip := TIPS[int(_t / 1.6) % TIPS.size()]
		Style.write(self, tip, mid + Vector2(0, 38), Style.fit(tip, 15, size.x - 40), Style.SOFT)
		for i in 8: # a small wheel of lights
			draw_circle(mid + Vector2(0, 76) + Vector2.from_angle(i * TAU / 8) * 11, 2.6, Color(Goth.LIGHT, 1 - fposmod(_t * 1.4 - i / 8.0, 1.0) * 0.85))
		return
	Goth.light(self, mid, 190, 0.5 * exp(-(_t - SPIN) * 1.5))
	if stage >= 0:
		var s: Dictionary = Arena.stages[stage]
		var title := Words.of("아레나 %d단계") % (stage + 1)
		Style.write(self, title, mid - Vector2(0, 34), 15, Style.SAND)
		Goth.serif(self, s["name"], mid - Vector2(0, 4), Style.fit(s["name"], 30, size.x - 50, Goth.SERIF))
		Style.write(self, s["tell"], mid + Vector2(0, 29), Style.fit(s["tell"], 16, size.x - 40, Style.TEXT), Style.CREAM, 0.5, 0, Style.TEXT)
		_draw_bar(mid + Vector2(0, 56), v)
		return
	Goth.serif(self, "상대를 찾았습니다!", mid, roundi(Style.fit("상대를 찾았습니다!", 29, size.x - 60, Goth.SERIF) * (1 + 0.25 * exp(-(_t - SPIN) * 9))))
	if v > 0.7:
		_draw_bar(mid + Vector2(0, 44), v)
		Style.write(self, "전장으로 이동 중", mid + Vector2(0, 74), 14, Style.SOFT)


func _draw_bar(mid: Vector2, v: float) -> void:
	var bar := Rect2(mid.x - 150, mid.y - 6, 300, 12)
	draw_style_box(Style.box(Color(0, 0, 0, 0.5), 6, Goth.GILT, 1), bar)
	bar.size.x *= clampf((v - 0.7) / (_stay() - 0.75), 0.04, 1)
	draw_style_box(Style.box(Goth.LIGHT, 6), bar.grow(-2))


## The dragon and the hero that are lent to taste
func _draw_guests(y: float) -> void:
	var list: Array = Arena.data["lends"][ours].values()
	for i in list.size():
		var r := Rect2(size.x / 2 - 190 + i * 193, y - 30, 187, 60)
		draw_style_box(Style.box(Color("120c06", 0.86), 9, Goth.GILT, 1), r)
		_draw_face(self, list[i], Rect2(r.position + Vector2(5, 5), Vector2(46, 50)), 1)
		var x := r.position.x + 59
		Style.write(self, ["용 카드 맛보기", "영웅 카드 맛보기"][i], Vector2(x, y - 12), Style.fit(["용 카드 맛보기", "영웅 카드 맛보기"][i], 13, r.end.x - x - 6), Goth.PALE, 0)
		var called: String = _rules.cards[list[i]].name
		Style.write(self, called, Vector2(x, y + 11), Style.fit(called, 16, r.end.x - x - 6), Style.CREAM, 0)


## One side of a match of the arena: the sign of its people and its name, large
func _draw_people(c: Vector2, what: String, tribe: String, above: Color, below: Color) -> void:
	var r := Rect2(c - Vector2(190, 42), Vector2(380, 84))
	Goth.plate(self, r, above, below)
	Goth.sign_(self, tribe, Vector2(r.position.x + 74, c.y), 66)
	var x := r.position.x + 122
	Style.write(self, what, Vector2(x, c.y - 21), 15, Style.SAND, 0)
	var text := Words.of(CraftView.SHORT[tribe])
	var px := Style.fit(text, 31, 120)
	Style.write(self, text, Vector2(x, c.y + 9), px, Style.CREAM, 0)
	var realm: String = _rules.tribes[tribe]
	x += Style.wide(text, px) + 12
	Style.write(self, realm, Vector2(x, c.y + 13), Style.fit(realm, 15, r.end.x - 40 - x), Style.SAND, 0)


## The dark hall behind the reel
func _draw_hall() -> void:
	Style.fade(_hall, Rect2(-20, -20, size.x + 40, size.y * 0.6), Color("1a0d24"), Color("3a1224"))
	var k := maxf(size.x / Goth.GLASS.get_width(), size.y * 0.56 / Goth.GLASS.get_height())
	_hall.draw_texture_rect(Goth.GLASS, Rect2(Vector2(size.x - Goth.GLASS.get_width() * k, 0) / 2, Goth.GLASS.get_size() * k), false, Color(1, 1, 1, 0.16 + 0.05 * sin(_t * 2.4)))
	Goth.light(_hall, Vector2(size.x / 2, 250), 330, 0.34 + 0.08 * sin(_t * 3), Color("ff9a5a"))
	Goth.panel(_hall, _box(), 74, Color(0.16, 0.08, 0.14), Color(0.04, 0.02, 0.05), 0.1)


func _draw_reel() -> void:
	var c := _reel.size / 2
	var got := _t > SPIN
	var x := _turned(_t)
	var speed := absf(_turned(_t + 0.01) - x) / 0.01
	for i in range(maxi(0, floori(x) - 3), mini(_rows.size(), ceili(x) + 3)):
		var y := c.y + (i - x) * ROW
		var far := absf(i - x)
		var strong := 1 - clampf(far, 0, 1) * (0.75 if got else 0.55)
		var ghosts := clampi(int(speed / 3), 0, 5) # as long as the way of one picture
		for g in ghosts:
			_draw_row(Vector2(c.x, y - (g + 1) * minf(speed * ROW / 60, 90) / ghosts), _rows[i], strong * 0.2, 1)
		_draw_row(Vector2(c.x, y), _rows[i], strong / (1 + ghosts * 0.3), 1 + 0.07 * (1 - clampf(far * 2, 0, 1)) * (1.0 + (exp(-(_t - SPIN) * 6) if got else 0.0)))


func _draw_window() -> void:
	var c := _box().get_center()
	var got := _t > SPIN
	if got:
		Goth.light(_window, c, 260, 0.55)
	_window.draw_style_box(Style.box(Color.TRANSPARENT, 8, Color(Goth.LIGHT, 1.0 if got else 0.5 + 0.2 * sin(_t * 12)), 3), Rect2(c.x - 166, c.y - 52, 332, 104))
	for side: float in [-1.0, 1.0]:
		var tip := Vector2(c.x + side * 160, c.y)
		_window.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(side * 24, -15), tip + Vector2(side * 24, 15)]), Goth.LIGHT)


func _draw_row(c: Vector2, who: Row, strong: float, zoom: float) -> void:
	if strong <= 0.01:
		return
	var h := 78.0 * zoom
	var r := Rect2(c.x - 140, c.y - h / 2, h * 0.92, h)
	_draw_face(_reel, who.face, r, strong)
	var room := c.x * 2 - r.end.x - 24
	_draw_flag(_reel, who.flag, Vector2(r.end.x + 16, c.y - 14 * zoom), 22 * zoom, strong)
	var after := r.end.x + 16 + 42 * zoom
	Style.write(_reel, who.name, Vector2(after, c.y - 14 * zoom), Style.fit(who.name, roundi(23 * zoom), room - 42 * zoom, who.font), Color(Style.CREAM, strong), 0, 0, who.font)
	var facts := _facts(who.level, who.trophies)
	Style.write(_reel, facts, Vector2(r.end.x + 16, c.y + 17 * zoom), Style.fit(facts, 14, room), Color(Style.SAND, strong * 0.85), 0)


## With its left edge at this point; as wide as one and a half times its height
func _draw_flag(on: CanvasItem, flag: Texture2D, at: Vector2, high: float, strong: float = 1) -> void:
	var r := Rect2(at - Vector2(0, high / 2), Vector2(high * 1.5, high))
	Style.picture(on, flag, r, 3, Color(1, 1, 1, strong))
	on.draw_style_box(Style.box(Color.TRANSPARENT, 3, Color(1, 1, 1, 0.55 * strong), 1), r)


static func _facts(level: int, trophies: int) -> String:
	return Words.of("레벨 %d · 트로피 %d") % [level, trophies]


func _draw_face(on: CanvasItem, unit: String, r: Rect2, strong: float) -> void:
	on.draw_style_box(Style.box(Color(Style.CARD, strong), 7), r)
	var t := _portrait(unit)
	if t:
		Style.picture(on, t, r, 7, Color(1, 1, 1, strong), 1.05, Vector2(0.5, 0.1))
	on.draw_style_box(Style.box(Color.TRANSPARENT, 7, Color(Goth.GILT, strong), 2), r)


func _plate(c: Vector2, who: String, font: Font, tongue: String, face: String, level: int, trophies: int, badge: String, above: Color, below: Color, more: String) -> void:
	var half := 206.0 if more else 172.0
	var r := Rect2(c - Vector2(half, 36), Vector2(half * 2, 72))
	Goth.plate(self, r, above, below)
	var q := Rect2(r.position + Vector2(40, 2), Vector2(62, 68))
	_draw_face(self, face, q, 1)
	var room := r.end.x - q.end.x - 50
	_draw_flag(self, Words.flag(tongue), Vector2(q.end.x + 14, c.y - 12), 21)
	var px := Style.fit(who, 22, room - 40 - (34 if badge else 0), font)
	Style.write(self, who, Vector2(q.end.x + 54, c.y - 12), px, Style.CREAM, 0, 0, font)
	if badge:
		Deeds.badge(self, Vector2(q.end.x + 54 + Style.wide(who, px, font) + 20, c.y - 14), 36, badge)
	var facts := more + _facts(level, trophies)
	Style.write(self, facts, Vector2(q.end.x + 14, c.y + 15), Style.fit(facts, 14, room), Style.SAND, 0)
