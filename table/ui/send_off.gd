class_name SendOff
extends Page
## The send-off after the last stage of the arena: words of farewell, one of the four peoples is chosen, its deck comes
## and as the last card for certain a hero, and with light and trumpets one goes out into the world.
## It is given once; whoever leaves before the choice finds it again behind the battle button.

const WORDS: Array[String] = ["영웅이여,", "이제 월드로 나아가 당신만의 왕국으로", "새로운 여정을 함께하시길..."]
const LINE := 1.15 ## seconds between two lines
const DEAL := 0.11 ## between two cards
const HERO := 2.3 ## after the choice the hero comes
const MARCH := 2.2
const GOLD := Color("ffd98a")

enum {SPEECH, CHOOSE, DEALT, AWAY}

var state := SPEECH
var picks: Dictionary[String, Button] = {}
var march: GoldButton
var _choice: Choice
var _rules: Rules
var _faces: CardFaces
var _me: Profile
var _tribe := ""
var _hero := ""
var _deck: Array = []
var _t := 0.0 ## since this part began
var _all := 0.0
var _heard := 0


func _init(choice: Choice, rules: Rules, faces: CardFaces, me: Profile) -> void:
	super()
	_choice = choice
	_rules = rules
	_faces = faces
	_me = me
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for tribe: String in rules.tribes:
		var b := Style.bare(_take.bind(tribe))
		b.draw.connect(_paint_pick.bind(b, tribe))
		picks[tribe] = b
		add_child(b)
	march = GoldButton.new("출정!", "", _leave)
	add_child(march)


func open() -> void:
	super()
	_tribe = ""
	_hero = ""
	_deck = []
	_all = 0
	_turn(SPEECH)
	Sound.play("weight")


func _turn(to: int) -> void:
	state = to
	_t = 0
	_heard = 0
	for b: Button in picks.values():
		b.visible = to == CHOOSE
	march.visible = false
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and state == SPEECH and _t > 0.5:
		_turn(CHOOSE)


func _take(tribe: String) -> void:
	_tribe = tribe
	var got := _choice.send_off(tribe)
	_deck = got.slice(0, -1)
	_hero = got[-1]
	_turn(DEALT)
	Sound.play("lay")


func _leave() -> void:
	_turn(AWAY)
	Sound.play("boom")
	Sound.play("pack_epic")
	if _me.buzz:
		Input.vibrate_handheld(260, 1.0)


func _place() -> void:
	var wide := minf(size.x - 32, 408)
	var each := Vector2(wide / 2 - 5, 112)
	for i in picks.size():
		lay(picks.values()[i], Rect2(Vector2((size.x - wide) / 2 + i % 2 * (each.x + 10), size.y - 290 + i / 2 * (each.y + 10)), each))
	lay(march, Rect2(size.x / 2 - 140, size.y - 104, 280, 70))


func _process(dt: float) -> void:
	if is_visible_in_tree():
		run(minf(dt, 0.1))


func run(dt: float) -> void:
	_t += dt
	_all += dt
	match state:
		SPEECH:
			if _t > LINE * WORDS.size() + 1.3:
				_turn(CHOOSE)
		DEALT:
			var out := mini(_deck.size(), floori(_t / DEAL))
			if out > _heard and out <= _deck.size():
				_heard = out
				Sound.play("flick")
			if _t >= HERO and not march.visible:
				march.visible = true
				Sound.play("pack_epic")
				Sound.play("slam")
				if _me.buzz:
					Input.vibrate_handheld(180, 1.0)
		AWAY:
			if _t > MARCH:
				go.emit("lobby")
				return
	queue_redraw()


# ---- the picture

func _draw() -> void:
	var away := smoothstep(0, 1, _t / MARCH) if state == AWAY else 0.0
	var mid := size / 2
	var full := Rect2(Vector2.ZERO, size)
	draw_rect(full, Color("0a0806"))
	draw_set_transform(mid * (1 - (1 + away * 0.9)), 0, Vector2.ONE * (1.0 + away * 0.9)) # we go into the picture
	Style.cover(self, art("scene/people_" + (_tribe if _tribe else "all")), full, Vector2(0.5, 0.3), Color(1, 1, 1, minf(1, _all)))
	draw_set_transform(Vector2.ZERO)
	_rays(Vector2(mid.x, size.y * 0.34), 0.16 + 0.3 * away + (0.28 * exp(-(_t - HERO) * 1.4) if state == DEALT and _t > HERO else 0.0))
	Style.fade(self, Rect2(0, 0, size.x, size.y * 0.34), Color(0, 0, 0, 0.8 * (1 - away)), Color(0, 0, 0, 0))
	Style.fade(self, Rect2(0, size.y * 0.42, size.x, size.y * 0.3), Color(0.03, 0.02, 0.01, 0), Color(0.03, 0.02, 0.01, 0.86 * (1 - away)))
	draw_rect(Rect2(0, size.y * 0.72, size.x, size.y * 0.28), Color(0.03, 0.02, 0.01, 0.86 * (1 - away)))
	_embers(1 + 2 * away)
	if state != AWAY:
		_speak()
	if state == CHOOSE:
		var y := size.y - 330
		Goth.serif(self, "함께 떠날 종족을 고르세요", Vector2(mid.x, y), Style.fit("함께 떠날 종족을 고르세요", 25, size.x - 40, Goth.SERIF))
		Style.write(self, "그 종족의 덱과 영웅 카드를 드립니다", Vector2(mid.x, y + 26), Style.fit("그 종족의 덱과 영웅 카드를 드립니다", 15, size.x - 40, Style.TEXT), Style.CREAM, 0.5, 0, Style.TEXT)
	if _deck and state >= DEALT:
		_cards(away)
	if state == AWAY: # and out into the light
		draw_rect(full, Color(1, 0.95, 0.82, smoothstep(0.55, 1, _t / MARCH) + 0.5 * exp(-_t * 6)))


func _speak() -> void:
	var y := ScreenFit.top + 30
	Goth.heading(self, "출정식", Vector2(size.x / 2, y), minf(size.x - 60, 360), 30)
	for i in WORDS.size():
		var k := clampf((_t - 0.5 - i * LINE) / 0.7, 0, 1) if state == SPEECH else 1.0
		if k > 0:
			Goth.serif(self, WORDS[i], Vector2(size.x / 2, y + 52 + i * 34 + 8 * (1 - k)), Style.fit(WORDS[i], 24, size.x - 36, Goth.SERIF), Color(Style.CREAM, k))


func _rays(c: Vector2, strong: float) -> void:
	for i in 14:
		var a := i * TAU / 14 + _all * 0.08
		var w := 0.055 + 0.03 * sin(_all * 0.9 + i * 2.1)
		var far := size.length()
		draw_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - w) * far, c + Vector2.from_angle(a + w) * far]), PackedColorArray([Color(GOLD, strong), Color(GOLD, 0), Color(GOLD, 0)]))
	Goth.light(self, c, size.x * 0.8, minf(1, strong * 1.5), GOLD)


## Sparks that rise, always the same ones
func _embers(fast: float) -> void:
	for i in 46:
		var seed_ := i * 12.9898
		var life := fposmod(_all * (0.07 + 0.05 * fposmod(sin(seed_) * 43758.5, 1)) * fast + i * 0.137, 1.0)
		var x := fposmod(sin(seed_ * 1.7) * 9631.3, 1) * size.x + sin(_all * 1.3 + i) * 14
		draw_circle(Vector2(x, size.y * (1.02 - life)), 1.2 + 1.6 * fposmod(sin(seed_ * 2.3) * 731.1, 1), Color(GOLD, sin(life * PI) * 0.85))


## The deck comes in two rows, and then the hero before it
func _cards(away: float) -> void:
	var fade := 1 - clampf(away * 3, 0, 1)
	if fade <= 0:
		return
	var line := ceili(_deck.size() / 2.0)
	var w := minf((size.x - 24) / line - 4, 62)
	var low := size.y - 118
	for i in _deck.size():
		var k := clampf((_t - i * DEAL) / 0.3, 0, 1) if state == DEALT else 1.0
		if k <= 0:
			continue
		var n := i % line
		var at := Vector2(size.x / 2 + (n - (line - 1) / 2.0) * (w + 4), low - w * 0.7 - (1 - i / line) * (w * 1.4 + 5))
		var r := Rect2(at - Vector2(w, w * 1.4) / 2 + Vector2(0, 120 * (1 - k) * (1 - k)), Vector2(w, w * 1.4))
		var face := _faces.face(_deck[i])
		if face:
			draw_texture_rect(face, r, false, Color(1, 1, 1, k * fade))
	var v := _t - HERO if state == DEALT else 9.0
	if v < -0.5:
		return
	var c := Vector2(size.x / 2, size.y * 0.5)
	if v < 0: # the light gathers
		Goth.light(self, c, 60 + 320 * (v + 0.5), (v + 0.5) * 2, GOLD)
		return
	var big := minf(size.y * 0.3, 290) * (1 + 0.9 * exp(-v * 9))
	var box := Vector2(big / 1.4, big)
	for i in 3: # rings that run outward
		var far := v - i * 0.14
		if far > 0 and far < 1:
			draw_arc(c, 90 + 330 * far, 0, TAU, 64, Color(GOLD, (1 - far) * 0.8), 7 * (1 - far) + 1, true)
	Goth.light(self, c, big * 1.05, (0.75 + 0.15 * sin(_all * 3)) * fade, GOLD)
	draw_style_box(Style.box(Color(GOLD, 0.95 * fade), 12), Rect2(c - box / 2, box).grow(4))
	var hero := _faces.face(_hero)
	if hero:
		draw_texture_rect(hero, Rect2(c - box / 2, box), false, Color(1, 1, 1, fade))
	var text := Words.of("영웅 카드: %s") % Words.of(_rules.cards[_hero].name)
	var px := Style.fit(text, 20, size.x - 60)
	var tag := Rect2(0, 0, Style.wide(text, px) + 36, 34)
	tag.position = Vector2(c.x - tag.size.x / 2, c.y - box.y / 2 - 44)
	draw_style_box(Style.box(Color(0.07, 0.05, 0.02, 0.9 * fade), 12, Color(Goth.GILT, fade), 2), tag)
	Style.write(self, text, tag.get_center(), px, Color(Goth.PALE, fade))
	if v < 0.3:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.95, 0.8, 0.7 * (1 - v / 0.3)))


func _paint_pick(b: Button, tribe: String) -> void:
	var r := Rect2(Vector2.ZERO, b.size)
	if b.is_pressed():
		Goth.light(b, r.get_center(), r.size.x * 0.7, 0.8)
	Goth.panel(b, r, 24, Crest.INK[tribe].darkened(0.55), Crest.INK[tribe].darkened(0.85), 0.15)
	Goth.sign_(b, tribe, Vector2(50, r.get_center().y), 66)
	var text := Words.of(CraftView.SHORT[tribe])
	Style.write(b, text, Vector2(92, r.get_center().y - 10), Style.fit(text, 25, r.size.x - 106), Style.CREAM, 0)
	var realm: String = _rules.tribes[tribe]
	Style.write(b, realm, Vector2(92, r.get_center().y + 18), Style.fit(realm, 14, r.size.x - 106), Style.SAND, 0)
