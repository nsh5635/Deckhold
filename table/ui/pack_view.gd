class_name PackView
extends Page
## The opening of packs: a pack on the altar gathers light, is torn, bursts, and its cards come one after another, each
## with the light of its grade. Everything follows from the time `_t`, which waits for the finger before the
## first pack is torn, and stands still when all cards lie there. A tap in between hurries on to the next card.

signal done

const WIDE := 440.0 ## the stage is drawn as large as the drafts and then fitted to the screen
const HIGH := 956.0
const TEAR := 2.0 ## after the tap; then the burst, and the first card
const BANG := 3.0
const FIRST := 4.5
const CUT := 0.125 ## here, from its top, the pack is torn
const CURL := 0.5 ## the strip rolls up while it is torn off: the radius in widths of the pack
const PAPER := Color("f6efdf") ## what shows where the foil is torn
const REST := 3.0 ## the time stands still so long after the last card
const STAY: Array[float] = [0.62, 1.15, 1.75, 4.3] ## how long a card of each grade is alone
const FLIP: Array[float] = [0.16, 0.42, 0.75, 2.1] ## how long it lies face down before
const CARD := Vector2(250, 350)
const MID := Vector2(220, 475) ## where each card is shown
const LEGEND := 3
const AHEAD := 3 ## so many large pictures are on their way at a time
const PATIENCE := 4.0 ## seconds that the opening waits for a picture that does not come
const SMALL := Vector2i(375, 525) ## dots of a card that lies in its place; the large picture is let go
const LIGHTS: Array[Color] = [Color("ffecbe"), Color("5aa5ff"), Color("be69ff"), Color("ffc446")]
const WORDS: Array[Color] = [Color("ffffff"), Color("8dc3ff"), Color("d3a4ff"), Color("ffd76b")]
const FOUR := {"human": Color("78a5eb"), "elf": Color("5ad77d"), "goblin": Color("ff5f41"), "dark": Color("b46eff")}

var _faces: CardFaces
var _packs: Packs
var _buzz: Buzzer
var _key := Packs.ANY
var _edge := PackedVector2Array() ## where it tears this time, never the same twice; both in parts of the pack
var _fringe := PackedVector2Array() ## how far the paper stands out there, below the strip and above the pack
var _left: Array = [] ## the packs, each a list of card, grade, fresh
var _n := 0
var _gift: bool ## the first pack, which has no chances to tell
var _t := 0.0
var _life := 0.0 ## goes on while `_t` waits
var _wait := true ## for the finger, before the first pack is torn
var _over: float ## when all of them lie there
var _cards: Array[Dictionary] = [] ## card, grade, fresh, face, and when it comes (a), turns (f), goes to its place (go)
var _beats: Array[Array] = [] ## when which trembling begins
var _shake: float
var _back := Control.new()
var _stage := Control.new()
var _under := Control.new() ## light below the cards
var _rose := RoseWindow.new()
var _body := Control.new()
var _light := Control.new() ## light over the cards
var _shards := Control.new()
var _front := Control.new()
var _late: float ## seconds that the opening has waited for a picture
var _copies: Array[SubViewport] = []
var tear: GoldButton
var take: GoldButton
var skip: GoldButton ## over to the cards, for this pack and for those that lie beside it
var ways: WayBar
var _hasty: bool ## it was pressed


func _init(faces: CardFaces, packs: Packs, me: Profile) -> void:
	super()
	_faces = faces
	_packs = packs
	_buzz = Buzzer.new(me)
	add_child(_buzz)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_under.material = add
	_light.material = add
	for row: Array in [[self, _back, _paint_back], [self, _stage, Callable()], [_stage, _under, _paint_under], [_stage, _rose, Callable()], [_stage, _body, _paint_body],
			[_stage, _light, _paint_light], [_stage, _shards, _paint_shards], [self, _front, _paint_front]]:
		var c: Control = row[1]
		c.mouse_filter = MOUSE_FILTER_IGNORE
		(row[0] as Control).add_child(c)
		if (row[2] as Callable).is_valid():
			c.draw.connect(row[2])
	_rose.position = MID
	tear = GoldButton.new("뜯기", "", _tear)
	take = GoldButton.new("획득", "", _take)
	skip = GoldButton.new("넘기기", "fast", hasten)
	ways = WayBar.new(go.emit.bind("back"), go.emit.bind("lobby"))
	for b: Control in [tear, take, skip, ways]:
		add_child(b)


## Puts these packs on the altar
func bring(key: String, packs: Array, gift := false) -> void:
	_gift = gift
	_key = key
	_left = packs
	_n = 0
	_life = 0
	_hasty = false
	_set_out()
	_wait = true


## The time table of one pack
func _set_out() -> void:
	_t = 0
	_late = 0
	_clear()
	_edge = ragged()
	_fringe.clear()
	for p in _edge:
		_fringe.append(Vector2(randf_range(0.002, 0.012), randf_range(0.005, 0.018) if randf() < 0.8 else 0.028))
	_beats = [[0.0, "tap"], [0.35, "gather"], [TEAR, "tear"], [BANG, "burst"]]
	var at := FIRST
	for q: Dictionary in _left[_n]:
		var c := q.duplicate()
		var g: int = c["grade"]
		c["face"] = null
		c["a"] = at
		c["f"] = at + FLIP[g]
		c["go"] = at + STAY[g] - 0.16
		at += STAY[g]
		_cards.append(c)
		if g == LEGEND:
			_beats.append([c["a"] + 0.5, "legend_wait"])
		_beats.append([c["f"], ["common", "rare", "epic", "legend"][g]])
	_over = at + 0.35


func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		_clear()
		_left = []


func _clear() -> void:
	_cards.clear()
	for v in _copies:
		v.queue_free()
	_copies.clear()


## Brings the pictures of the next cards, a few at a time, and lets go of those that have been seen. Is the card that
## turns now still without its picture?
func _fetch() -> bool:
	var missing := false
	var ahead := 0
	var kind := "mid" if _hasty else "full"
	for c in _cards:
		if not c["face"] and not c.get("lost") and (ahead < AHEAD or _hasty):
			ahead += 1
			if c.get("asked") != kind:
				c["asked"] = kind
				_faces.ask(c["card"], kind)
			c["face"] = _faces.got(c["card"], kind)
			missing = missing or not c["face"] and (_hasty or _t >= c["f"] - 0.12)
		elif c["face"] and not c.get("small") and _t > c["go"] + 0.5:
			c["small"] = true
			_shrink(c)
	return missing


## A small copy takes the place of the large picture
func _shrink(c: Dictionary) -> void:
	var v := SubViewport.new()
	v.size = SMALL
	v.disable_3d = true
	v.transparent_bg = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var t := TextureRect.new()
	t.texture = c["face"]
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.size = SMALL
	v.add_child(t)
	_copies.append(v)
	add_child(v)
	for i in 2:
		await RenderingServer.frame_post_draw
	if is_instance_valid(v) and not v.is_queued_for_deletion():
		c["face"] = v.get_texture()
		_body.queue_redraw()
		t.queue_free()


func _place() -> void:
	var k := minf(size.x / WIDE, size.y / HIGH)
	_stage.scale = Vector2.ONE * k
	_stage.position = (size - Vector2(WIDE, HIGH) * k) / 2
	_stage.pivot_offset = Vector2.ZERO
	for c: Control in [_back, _front]:
		c.size = size
	for c: Control in [_stage, _under, _body, _light, _shards]: # without a size they are not drawn when the shaking takes them over the edge
		c.size = Vector2(WIDE, HIGH)
	lay(tear, Rect2(size.x / 2 - 100, _stage.position.y + 842 * k, 200, 64))
	ways.fit(size.x)
	lay(skip, Rect2(ways.position.x + ways.size.x - 136, ways.position.y, 136, WayBar.HIGH + 4))
	lay(take, Rect2(size.x / 2 - 120, _stage.position.y + 842 * k, 240, 64))


func _tear() -> void:
	if _wait and _t == 0:
		_wait = false


## The cards go into the collection, and the next pack comes
func _take() -> void:
	if _t < _over or not _left:
		return
	_buzz.play("collect")
	Sound.play("pack_collect")
	_n += 1
	if _n < _left.size():
		_set_out()
	else:
		done.emit()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not _wait:
		hurry()


## On to the next card; a legend is not passed over before it has shown its face
func hurry() -> void:
	if _t < FIRST:
		return
	for c in _cards:
		if _t < c["f"]:
			if c["grade"] < LEGEND:
				_t = c["f"]
			return
		if _t < c["go"]:
			if c["grade"] < LEGEND or _t > c["f"] + 0.8:
				_t = c["go"]
			return


## No more waiting: all cards at once, as soon as their pictures are there
func hasten() -> void:
	if not _wait and _t < _over:
		_hasty = true


func _leap() -> void:
	_t = _over
	var best := 0
	for c in _cards:
		best = maxi(best, c["grade"])
	var name_: String = ["common", "rare", "epic", "legend"][best]
	_buzz.play(name_)
	_sound(name_)


func _process(dt: float) -> void:
	if is_visible_in_tree() and _left:
		run(minf(dt, 0.1))


func run(dt: float) -> void:
	_life += dt
	var missing := _fetch()
	if missing:
		_late += dt
		if _late > PATIENCE: # it is shown without a picture, by its name
			for c in _cards:
				if not c["face"] and (_hasty or _t >= c["f"] - 0.12):
					c["lost"] = true
	else:
		_late = 0
	if _hasty and _t < _over:
		if not missing:
			_leap()
	elif not _wait and not missing: # no card is turned before its picture has come
		var before := _t
		_t += dt
		for b in _beats:
			if b[0] >= before and b[0] < _t:
				_buzz.play(b[1])
				_sound(b[1])
		_t = minf(_t, _over + REST)
	tear.visible = _wait and _t == 0
	skip.visible = not _wait and _t < _over and not _hasty
	ways.visible = _wait or _t >= _over
	take.visible = _t >= _over
	take.modulate.a = Sparks.part(_t, _over, 0.35)
	if take.visible:
		take.note = "" if _n + 1 >= _left.size() else Words.of("다음 팩 %d / %d") % [_n + 2, _left.size()]
	_shake = 0
	_kick(BANG, 13, 0.16)
	for c in _cards:
		_kick(c["f"], [0.0, 2.5, 6.0, 15.0][c["grade"]], [0.1, 0.1, 0.14, 0.24][c["grade"]])
		if c["grade"] == LEGEND and _t > c["a"] + 0.5 and _t < c["f"]:
			_shake += 3 * Sparks.part(_t, c["a"] + 0.5, c["f"] - c["a"] - 0.5)
	var full := Sparks.part(_t, 0.15, TEAR - 0.15)
	if _t < BANG:
		_shake += full * full * 2.4
	var k := minf(size.x / WIDE, size.y / HIGH)
	_stage.position = (size - Vector2(WIDE, HIGH) * k) / 2 + Vector2(sin(_t * 97), cos(_t * 83)) * _shake * k
	var legend := _shown_legend()
	_rose.run(Sparks.part(_t, legend["f"], 1.0) if legend else 0.0, _t * 0.22, 0.96 * (1 - Sparks.soft(Sparks.part(_t, legend["go"], 0.5))) if legend else 0.0)
	for c: Control in [_back, _under, _body, _light, _shards, _front]:
		c.queue_redraw()


## What is heard with a trembling; the bang and the first moments of the tearing are one sound
func _sound(what: String) -> void:
	if what in ["gather", "tear", "burst", "common", "rare", "epic", "legend_wait", "legend"]:
		Sound.play("pack_" + what)
	if what.begins_with("legend"):
		Sound.hush(4.5 if what == "legend" else 2.5)


func _kick(at: float, strong: float, d: float) -> void:
	if _t >= at and _t - at < d * 6:
		_shake += strong * exp(-(_t - at) / d)


## The legend that is in the middle just now, or nothing
func _shown_legend() -> Dictionary:
	for c in _cards:
		if c["grade"] == LEGEND and _t > c["a"] and _t < c["go"] + 0.8:
			return c
	return {}


## How dark it is round a legend
func _night() -> float:
	var c := _shown_legend()
	return Sparks.soft(Sparks.part(_t, c["a"], 0.5)) * (1 - Sparks.soft(Sparks.part(_t, c["go"], 0.6))) if c else 0.0


## Where card i of so many lies in the end: two rows of three, or rows of four if there are more; its middle, and its size
static func seat(i: int, all: int = 6) -> Array:
	if all == 1:
		return [MID, 1.1]
	if all > 6:
		var last := all - i / 4 * 4
		var wide := mini(4, last) * 105.0
		return [Vector2((WIDE - wide) / 2 + (i % 4 + 0.5) * 105, 146 + i / 4 * 168 + CARD.y * 0.2), 0.4]
	var w := CARD.x * 0.52
	var gap := 10.0
	return [Vector2(WIDE / 2 + (i % 3 - 1) * (w + gap), 240 + i / 3 * (CARD.y * 0.52 + 34) + CARD.y * 0.26), 0.52]


func _pack_at() -> Vector2:
	var full := Sparks.part(_t, 0.15, TEAR - 0.15)
	return Vector2(220, 595 - 46 * Sparks.soft(Sparks.part(_t, 0.1, 1.3)) + sin(_life * 2.2) * 5 * (1 - full))


## The colours of the signs on this pack
func _signs() -> Array[Color]:
	var out: Array[Color] = []
	out.assign(FOUR.values() if _key == Packs.ANY else [FOUR[_key], Color("ffd678"), FOUR[_key], Color("fff0be")])
	return out


# ---- the layers, from the back

func _paint_back() -> void:
	var full := Sparks.part(_t, 0.15, TEAR - 0.15)
	var gone := Sparks.part(_t, BANG, 0.3)
	var night := _night()
	var zoom := 1.035 + 0.1 * Sparks.soft(full) * (1 - Sparks.soft(gone)) + 0.02 * night + _shake * 0.0055
	var t := art("altar")
	var s := t.get_size()
	var k := maxf(size.x / s.x, size.y / s.y) * zoom
	var k0 := minf(size.x / WIDE, size.y / HIGH)
	var foot := _stage.position + Vector2(220, 710) * k0 # the altar's stone stays under the pack
	_back.draw_texture_rect(t, Rect2(foot - s * k * Vector2(0.5, 0.742), s * k), false)
	var dark := maxf(maxf(0.5 * Sparks.soft(full) * (1 - gone), 0.72 * Sparks.soft(Sparks.part(_t, BANG + 0.3, 0.7))), 0.93 * night)
	_back.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, dark))


func _paint_under() -> void:
	var c := _under
	var night := _night()
	var full := Sparks.part(_t, 0.15, TEAR - 0.15)
	var gone := Sparks.part(_t, BANG, 0.3)
	Sparks.dot(c, Vector2(220, 640), 400, Color("ffc65a"), (0.2 + 0.08 * sin(_life * 1.7) + 0.45 * full * (1 - Sparks.part(_t, BANG, 1.2))) * 0.6)
	for i in 46: # dust in the light
		var s := 8 + 16 * Sparks.dice(i, 1)
		var y := 720 - fmod(_life * s + Sparks.dice(i, 2) * 620, 620)
		var x := 220 + (Sparks.dice(i, 4) - 0.5) * (90 + (y - 100) * 0.35) + sin(_life * 0.8 + i) * 9
		Sparks.dot(c, Vector2(x, y), 2 + 3 * Sparks.dice(i, 6), Color("ffdc96"), 0.55 * sin(PI * clampf((y - 100) / 620, 0, 1)) * (1 - 0.6 * night))
	var at := _pack_at()
	var four := _signs()
	if _t < BANG + 0.3:
		Sparks.dot(c, at, 150, Color("ffdc8c"), (0.4 + 0.12 * sin(_life * 3)) * (1 - gone) * 0.7)
	if _t > 0 and _t < BANG + 0.3: # light runs into the pack
		var a := Sparks.soft(full) * (1 - gone)
		Sparks.rays(c, at, 22, 190 + 330 * full, [Color("ffcd6e"), Color("ffeebe"), four[int(_t * 3) % 4]], a * 0.75, _t * 0.55, 0.62)
		Sparks.dot(c, at, 150 + 110 * full, Color("ffc85f"), a * 0.75)
	if _t > BANG and _t < BANG + 2.6:
		var colors: Array[Color] = []
		for q in four:
			colors.append_array([Color("ffd678"), q])
		Sparks.rays(c, at, 26, 620, colors, 1 - Sparks.part(_t, BANG + 0.1, 1.3), _t * 0.35, 0.7)
	for i in _cards.size():
		_paint_grade(c, _cards[i], i, four)


## The light behind a card, larger with its grade
func _paint_grade(c: Control, q: Dictionary, i: int, four: Array[Color]) -> void:
	var a: float = q["a"]
	var f: float = q["f"]
	var go_: float = q["go"]
	var g: int = q["grade"]
	if _t <= a or _t >= go_ + 0.9:
		return
	var color := LIGHTS[g]
	var o := Sparks.part(_t, a, 0.2) * (1 - Sparks.part(_t, go_, 0.4))
	match g:
		0:
			Sparks.dot(c, MID, 230, color, 0.4 * (1 - Sparks.part(_t, f, 0.4)) * Sparks.part(_t, a, 0.15))
		1:
			Sparks.rays(c, MID, 18, 400, [color, Color("bee1ff")], o * 0.7, _t * 0.5, 0.55)
			Sparks.dot(c, MID, 260, color, o * 0.55)
		2:
			Sparks.pillar(c, 220, lerpf(230, 150, Sparks.part(_t, f, 0.5)), color, 0.35 * Sparks.part(_t, a + 0.2, 0.5) if _t < f else o * (1 - 0.5 * Sparks.part(_t, f, 0.8)))
			Sparks.rays(c, MID, 24, 540, [color, Color("ebc8ff"), Color("7850ff")], o * 0.85, -_t * 0.6, 0.6)
			Sparks.dot(c, MID, 300, color, o * 0.7)
		LEGEND:
			var w := Sparks.part(_t, a + 0.4, f - a - 0.4)
			if _t < f: # all light runs into the card
				Sparks.rays(c, MID, 16, 120 + 330 * w * w, [color, Color("ffecb4")], w, _t * 0.9, 0.45)
				Sparks.dot(c, MID, 170 + 120 * w, Color("ffb43c"), w)
				for k in 80:
					var u := fmod((_t - a) * (0.6 + 1.1 * w) + Sparks.dice(k, 71), 1.0)
					var way := Vector2.from_angle(Sparks.dice(k, 72) * 7 + 1.4 * u) * pow(1 - u, 1.3) * (300 + 190 * Sparks.dice(k, 73))
					Sparks.dot(c, MID + way * Vector2(1, 1.2), 3 + 4 * Sparks.dice(k, 74), Color("ffcd64") if k % 4 else four[(k >> 2) % 4], w * sin(PI * u))
			else:
				var left := 1 - Sparks.soft(Sparks.part(_t, go_, 0.5))
				Sparks.pillar(c, 220, lerpf(330, 200, Sparks.part(_t, f, 0.6)), Color("ffbe46"), (1 - Sparks.part(_t, f + 0.1, 1.3)) * 0.95 + 0.12 * left)
				Sparks.rays(c, MID, 28, 680, [Color("ffcd5f"), Color("fff0c3"), FOUR["human"], Color("ffcd5f"), FOUR["dark"], Color("fff0c3"), FOUR["elf"], FOUR["goblin"]], left * 0.85, _t * 0.28, 0.62)


## The pack, and the cards from the lowest to the highest
func _paint_body() -> void:
	var away := 1 - Sparks.part(_t, BANG + 0.04, 0.24)
	if away > 0:
		_paint_pack(Sparks.out(Sparks.part(_t, BANG, 0.55)), away)
	if _t > TEAR and _t < BANG + 1.1:
		_paint_shreds(Goth.art("pack_" + _key).get_size())
	if _t <= BANG + 0.03:
		return
	var order := range(_cards.size())
	var high := func(i: int) -> int: return i if Sparks.part(_t, _cards[i]["go"], 0.34) >= 1 else 60 + i if _t >= _cards[i]["a"] else 40 - i
	order.sort_custom(func(a: int, b: int) -> bool: return high.call(a) < high.call(b))
	for i: int in order:
		_paint_card(i)
	_body.draw_set_transform(Vector2.ZERO)


## An uneven line from the left to the right: it wanders, with teeth of every size, as foil and paper tear
static func ragged() -> PackedVector2Array:
	var out := PackedVector2Array()
	var x := 0.0
	var drift := 0.0
	var side := 1
	while x < 1:
		out.append(Vector2(x, CUT + drift + side * (0.004 + 0.03 * pow(randf(), 1.7))))
		x += randf_range(0.012, 0.055)
		drift = clampf(drift + randf_range(-0.013, 0.013), -0.022, 0.022)
		side = -side if randf() < 0.85 else side
	out.append(Vector2(1, CUT + drift))
	return out


## How far it is torn: by fits and starts, 0 to 1
func _torn() -> float:
	var k := Sparks.part(_t, TEAR, BANG - TEAR)
	return k + 0.045 * sin(k * TAU * 3)


## How the pack stands now, trembling before it bursts; x and y of it run from -0.5 to 0.5 of its picture
func _pack_stand(s: Vector2) -> Transform2D:
	var full := Sparks.part(_t, 0.15, TEAR - 0.15)
	var sway := full * full
	var near := Sparks.soft(Sparks.part(_t, TEAR - 0.35, 0.45)) # closer, to see it tear
	var big := 150 / s.x * (1 + 0.09 * sway + 0.42 * near + 0.25 * Sparks.out(Sparks.part(_t, BANG, 0.55)))
	return Transform2D(deg_to_rad(sin(_t * 55) * 2.2 * sway), Vector2.ONE * big, 0, _pack_at() + Vector2(sin(_t * 71) * 4, cos(_t * 63) * 2) * sway)


func _paint_pack(off: float, a: float) -> void:
	var t := Goth.art("pack_" + _key)
	var s := t.get_size()
	var stand := _pack_stand(s)
	var white := Color(1, 1, 1, a)
	_body.draw_set_transform_matrix(stand)
	if _t <= TEAR:
		_body.draw_texture_rect(t, Rect2(-s / 2, s), false, white)
		_body.draw_set_transform(Vector2.ZERO)
		return
	var k := _torn()
	var paper := Color(PAPER, a)
	_body.draw_set_transform_matrix(stand.translated(Vector2(0, off * 30)))
	for i in _edge.size() - 1: # what stays: the paper that stands out, and the pack below the line
		var p := _edge[i]
		var q := _edge[i + 1]
		if q.x <= k:
			_piece([p - Vector2(0, _fringe[i].y), q - Vector2(0, _fringe[i + 1].y), q, p], s, paper.darkened(0.12), paper.darkened(0.12), null)
		_piece([p, q, Vector2(q.x, 1), Vector2(p.x, 1)], s, white, white, t)
	_body.draw_set_transform_matrix(Transform2D(deg_to_rad(off * 140), Vector2(off * 120, -off * 230) + stand.origin) * Transform2D(stand.x, stand.y, Vector2.ZERO))
	for i in _edge.size() - 1: # the strip above it rolls away where it is torn
		var p := _edge[i]
		var q := _edge[i + 1]
		var dark := func(x: float) -> Color: return white.darkened(0.45 * clampf((k - x) / CURL / 1.9, 0, 1))
		if q.x <= k:
			_piece([_rolled(p, k, s), _rolled(q, k, s), _rolled(q + Vector2(0, _fringe[i + 1].x), k, s), _rolled(p + Vector2(0, _fringe[i].x), k, s)], s, paper, paper, null)
		var up: Array = [Vector2(p.x, 0), Vector2(q.x, 0), q, p]
		_piece(up.map(func(v: Vector2) -> Vector2: return _rolled(v, k, s)), s, dark.call(p.x), dark.call(q.x), t, up)
	_body.draw_set_transform(Vector2.ZERO)


## Where a point of the strip lies when it is torn as far as k
func _rolled(v: Vector2, k: float, s: Vector2) -> Vector2:
	if v.x >= k:
		return v
	var turn := (k - v.x) / CURL
	var round_ := Vector2(k * s.x, CUT * s.y) - Vector2(sin(turn), 1 - cos(turn)) * CURL * s.x
	return (round_ + Vector2(sin(turn), -cos(turn)) * (CUT - v.y) * s.y) / s


## Four corners in parts of the pack, the left two and the right two of one colour
func _piece(at: Array, s: Vector2, left: Color, right: Color, t: Texture2D, uv: Array = at) -> void:
	var points := PackedVector2Array()
	var on := PackedVector2Array()
	for i in 4:
		points.append((at[i] - Vector2(0.5, 0.5)) * s)
		on.append(uv[i])
	_body.draw_primitive(points, PackedColorArray([left, right, right, left]), on, t)


## Shreds that spring from the tear
func _paint_shreds(s: Vector2) -> void:
	var stand := _pack_stand(s)
	for i in 26:
		var x := Sparks.dice(i, 201)
		var u := _t - TEAR - x * (BANG - TEAR)
		if u <= 0 or u > 1.1:
			continue
		var from := stand * ((_edge[int(x * (_edge.size() - 1))] - Vector2(0.5, 0.5)) * s)
		var way := Vector2((Sparks.dice(i, 202) - 0.65) * 240, -120 - 190 * Sparks.dice(i, 203)) * u + Vector2(0, 420 * u * u)
		var r := 2.5 + 5 * Sparks.dice(i, 204)
		_body.draw_set_transform(from + way, u * (5 + 12 * Sparks.dice(i, 205)) + i, Vector2(1, maxf(0.15, absf(cos(u * 11 + i)))))
		var c := Color(PAPER if i % 3 else _signs()[i % 4].darkened(0.25), 1 - Sparks.part(u, 0.7, 0.4))
		_body.draw_colored_polygon(PackedVector2Array([Vector2(-r, -r * 0.3), Vector2(-r * 0.1, -r * 0.6), Vector2(r, -r * 0.1), Vector2(r * 0.3, r * 0.2), Vector2(r * 0.4, r * 0.6), Vector2(-r * 0.5, r * 0.35)]), c)
	_body.draw_set_transform(Vector2.ZERO)


func _paint_card(i: int) -> void:
	var c := _cards[i]
	var g: int = c["grade"]
	var a: float = c["a"]
	var f: float = c["f"]
	var fly := Sparks.out(Sparks.part(_t, BANG + 0.05 + i * 0.035, 0.55)) # out of the pack in a wide fan
	var home := Sparks.soft(Sparks.part(_t, BANG + 0.75 + i * 0.03, 0.5)) # onto the pile below
	var up := Sparks.out(Sparks.part(_t, a, [0.2, 0.3, 0.36, 0.6][g])) # to the middle
	var turned := Sparks.out(Sparks.part(_t, f - 0.1, 0.3)) if g == LEGEND else Sparks.soft(Sparks.part(_t, f - 0.1, 0.24))
	var down := Sparks.soft(Sparks.part(_t, c["go"], 0.34)) # to its place
	var half := (_cards.size() - 1) / 2.0
	var wait := 2 * half - i
	var tight := 4.5 / maxf(half, 0.5)
	var pack := Vector2(220, 549)
	var way := Vector2.from_angle(-PI / 2 + (i - half) * tight * 0.33) * Vector2(165, 205)
	var at := pack.lerp(Vector2(220, 470) + way, fly).lerp(Vector2(220 + (wait - half) * tight * 5, 832 + absf(wait - half) * tight * 1.2), home)
	var big := lerpf(lerpf(0.12, 0.36, fly), 0.3, home)
	var lean := lerpf((i - half) * tight * 15 * fly + (1 - fly) * 200, (wait - half) * tight * 3.4, home)
	var tremble := Sparks.part(_t, a + 0.5, f - a - 0.5) if g == LEGEND and _t < f else 0.0
	var pop: float = 1 + [0.05, 0.09, 0.13, 0.2][g] * exp(-(_t - f) * 7) if _t >= f else 1.0
	var place := seat(i, _cards.size())
	at = at.lerp(MID, up).lerp(place[0], down)
	big = lerpf(lerpf(big, 1, up) * pop * (1 + 0.06 * tremble), place[1], down)
	lean = lerpf(lean, 0, up) + sin(_t * 66) * 3.2 * tremble
	var legend := _shown_legend()
	var seen := 1 - 0.88 * _night() if legend and legend != c else 1.0
	var r := Rect2(-CARD / 2, CARD)
	var lit: float = 0.0 if g == 0 else (0.55 * Sparks.soft(Sparks.part(_t, a + 0.1, 0.3)) if _t < f else 1.0) * (0.8 + 0.2 * sin(_life * 4 + i))
	_body.draw_set_transform(at, deg_to_rad(lean), Vector2.ONE * big)
	if lit > 0:
		for q: Array in [[24, 0.4], [10, 0.7]]:
			var glow := Style.box(Color(LIGHTS[g], q[1] * lit * seen), 14)
			glow.shadow_color = Color(LIGHTS[g], q[1] * lit * seen)
			glow.shadow_size = q[0]
			_body.draw_style_box(glow, r)
	else:
		_body.draw_style_box(Style.box(Color(0, 0, 0, 0.35 * seen), 16), r.grow(4))
	var flat := cos((1 - turned) * PI)
	_body.draw_set_transform(at, deg_to_rad(lean), Vector2(big * maxf(0.03, absf(flat)), big))
	if flat > 0 and c["face"]:
		_body.draw_texture_rect(c["face"], r, false, Color(1, 1, 1, seen))
	else:
		Style.picture(_body, CardBack.now(), r, 12, Color(1, 1, 1, seen))
		if flat > 0:
			var called := _packs.name_of(c["card"])
			Style.write(_body, called, Vector2.ZERO, Style.fit(called, 30, CARD.x - 30), Color(Style.CREAM, seen), 0.5, 3)
	# its grade below it, and whether it is the first of its kind
	var told := down if g == LEGEND else turned
	if told > 0:
		_body.draw_set_transform(at, deg_to_rad(lean), Vector2.ONE * big)
		var px := roundi(34 * lerpf(1.8, 1, Sparks.out(Sparks.part(_t, f, 0.2))))
		Style.write(_body, _packs.grades[g]["name"], Vector2(0, CARD.y / 2 + 25), px, Color(WORDS[g], told * seen), 0.5, 1)
	if c["fresh"] and turned > 0.9 and seen > 0.5:
		_body.draw_set_transform(at, deg_to_rad(lean), Vector2.ONE * big)
		var tag := Rect2(-62, -CARD.y / 2 - 22, 124, 44)
		Goth.plate(_body, tag, Color("2f8a54"), Color("0f4426"))
		Style.write(_body, "새 카드", tag.get_center(), Style.fit("새 카드", 22, 92), Color(Style.CREAM, seen))


func _paint_light() -> void:
	var c := _light
	var at := _pack_at()
	var four := _signs()
	var full := Sparks.part(_t, 0.15, TEAR - 0.15)
	var gone := Sparks.part(_t, BANG, 0.3)
	if _t > 0 and _t < BANG + 0.3:
		var a := Sparks.soft(full) * (1 - gone)
		for i in 70:
			var u := fmod(_t * (0.75 + 0.9 * full) + Sparks.dice(i, 11), 1.0)
			var way := Vector2.from_angle(Sparks.dice(i, 12) * 7 + 0.8 * u) * pow(1 - u, 1.4) * (230 + 150 * Sparks.dice(i, 13))
			Sparks.dot(c, at + way * Vector2(1, 1.15), (2.5 + 3.5 * Sparks.dice(i, 14)) * (1.2 - u * 0.5), Color("ffd678") if i % 3 else four[i % 4], a * sin(PI * u) * 1.1)
		for i in 4: # the signs wake, one after another; a people's pack has only one, which beats four times
			var from := 0.35 + i * 0.34
			var spot: Vector2 = at + ([Vector2(-29, -23), Vector2(29, -23), Vector2(-29, 23), Vector2(29, 23)][i] if _key == Packs.ANY else Vector2(0, 21))
			var on := Sparks.soft(Sparks.part(_t, from, 0.22))
			var pop := 1 - Sparks.part(_t, from, 0.6)
			Sparks.dot(c, spot, 24 + 26 * pop * on, four[i], on * (0.5 + 0.5 * pop) * (1 - gone) * (1.0 if _key == Packs.ANY else 0.5))
			Sparks.ring(c, _t, from + 0.05, spot, 62, four[i], 0.5, 6)
	if _t > TEAR and _t < BANG + 0.5:
		_paint_tear(c)
	if _t > BANG and _t < BANG + 2.6:
		var a := 1 - Sparks.part(_t, BANG + 0.1, 1.3)
		Sparks.dot(c, at, 430 * Sparks.out(Sparks.part(_t, BANG, 0.25)), Color("ffd782"), a * 0.8)
		Sparks.ring(c, _t, BANG, at, 430, Color("ffebb4"), 0.7, 26)
		Sparks.ring(c, _t, BANG + 0.12, at, 330, Color("ffb450"), 0.7, 14)
		Sparks.burst(c, _t, BANG, at, {"n": 120, "life": 1.5, "v": 1150, "g": 420, "c": [Color("ffdc82"), Color("ffaf41"), Color("fff6d7")], "w": 2.6, "s": 40})
		Sparks.burst(c, _t, BANG + 0.03, at, {"n": 44, "life": 1.3, "v": 900, "g": 260, "c": four, "w": 3.4, "s": 50})
	for i in _cards.size():
		_paint_flash(c, _cards[i], i)
	if _t > _over and _t < _over + 1.3: # one gleam runs over the ten
		var x := -160 + 760 * Sparks.part(_t, _over + 0.1, 1.1)
		for i in _cards.size():
			var place := seat(i, _cards.size())
			var r := Rect2(place[0] - CARD * place[1] / 2, CARD * place[1])
			for side: Array in [[x - 60, x], [x, x + 60]]:
				var l := clampf(side[0], r.position.x, r.end.x)
				var m := clampf(side[1], r.position.x, r.end.x)
				if m > l:
					var cl := Color(1, 0.94, 0.78, 0.42 * (1 - absf(l - x) / 60))
					var cm := Color(1, 0.94, 0.78, 0.42 * (1 - absf(m - x) / 60))
					c.draw_primitive(PackedVector2Array([Vector2(l, r.position.y), Vector2(m, r.position.y), Vector2(m, r.end.y), Vector2(l, r.end.y)]), PackedColorArray([cl, cm, cm, cl]), PackedVector2Array())


## Light comes out of the pack where it is torn
func _paint_tear(c: Control) -> void:
	var s := Goth.art("pack_" + _key).get_size()
	var stand := _pack_stand(s)
	var k := _torn()
	var a := 1 - Sparks.part(_t, BANG, 0.25)
	var line := PackedVector2Array()
	for p in _edge:
		if p.x <= k:
			line.append(stand * ((p - Vector2(0.5, 0.5)) * s))
	if a > 0 and line.size() > 1:
		var hot := Color(1, 0.94, 0.75, a * (0.12 + 0.22 * k))
		var cold := Color(1, 0.75, 0.27, 0)
		var mid := stand * Vector2.ZERO
		for i in line.size() - 1: # every tooth throws its own ray
			var p := line[i]
			var q := line[i + 1]
			var ray := hot * Color(1, 1, 1, 0.55 + 0.45 * Sparks.dice(i, 211))
			c.draw_primitive(PackedVector2Array([p, q, q + Vector2((q.x - mid.x) * 0.9, -330) * k, p + Vector2((p.x - mid.x) * 0.9, -330) * k]), PackedColorArray([ray, ray, cold, cold]), PackedVector2Array())
		Sparks.dot(c, line[-1], 26, Color("ffe196"), a * (1 - Sparks.part(_t, BANG - 0.1, 0.1)))
	for i in 9:
		var x := i / 9.0
		var from := stand * ((_edge[int(x * (_edge.size() - 1))] - Vector2(0.5, 0.5)) * s)
		Sparks.burst(c, _t, TEAR + x * (BANG - TEAR), from, {"n": 3, "life": 0.4, "v": 420, "g": 900, "c": [Color("ffe196"), Color("ffaa3c")], "w": 1.6, "s": 20 + i})


## Sparks when a card turns
func _paint_flash(c: Control, q: Dictionary, i: int) -> void:
	var a: float = q["a"]
	var f: float = q["f"]
	var g: int = q["grade"]
	if _t < a:
		return
	var color := LIGHTS[g]
	match g:
		0:
			Sparks.burst(c, _t, f, MID, {"n": 16, "life": 0.5, "v": 640, "g": 200, "c": [Color("ffecbe"), Color("ffcd78")], "w": 1.7, "s": 100 + i})
		1:
			Sparks.ring(c, _t, f, MID, 300, color, 0.5, 14)
			Sparks.burst(c, _t, f, MID, {"n": 52, "life": 0.9, "v": 900, "g": 260, "c": [color, Color("cde8ff")], "w": 2.2, "s": 100 + i})
		2:
			Sparks.ring(c, _t, f, MID, 400, color, 0.6, 20)
			Sparks.ring(c, _t, f + 0.12, MID, 300, Color("f0d7ff"), 0.6, 10)
			Sparks.burst(c, _t, f, MID, {"n": 92, "life": 1.2, "v": 1080, "g": 280, "c": [color, Color("f0d7ff"), Color("786eff")], "w": 2.6, "s": 100 + i})
			var n := floorf(_t * 8) # it changes only eight times a second, gentle for the eyes
			if _t > a + 0.25 and _t < f + 0.55:
				for b in 3:
					if Sparks.dice(n, b) > 0.25:
						var way := Vector2.from_angle(Sparks.dice(n, b + 5) * 7)
						Sparks.bolt(c, n * 3 + b, MID + way * Vector2(100, 150), MID + way * Vector2(250, 330), Color("c882ff"), 0.95)
		LEGEND:
			_paint_legend(c, a, f)
	if g and q["go"] < _t:
		Sparks.burst(c, _t, q["go"] + 0.3, seat(i, _cards.size())[0], {"n": 14, "life": 0.5, "v": 420, "g": 100, "c": [color], "w": 1.8, "s": 130 + i})


func _paint_legend(c: Control, a: float, f: float) -> void:
	if _t < f: # light breaks through the back of the card
		var k := Sparks.part(_t, a + 0.5, f - a - 0.5)
		for b in 7:
			var g := Sparks.part(k, b * 0.11, 0.25)
			var way := Vector2.from_angle(b * 0.93 + 0.4)
			Sparks.bolt(c, b + 300, MID, MID + way * Vector2(118, 165) * g, Color("ffcd5a"), g * 0.85)
		Sparks.dot(c, MID, 60 + 150 * k, Color("ffe18c"), k * 0.7)
		return
	var w := Color("fff6d7")
	Sparks.burst(c, _t, f, MID, {"n": 150, "life": 1.9, "v": 1300, "g": 380, "c": [Color("ffd66e"), Color("ffaa32"), w, Color("ff7846")], "w": 3.0, "s": 80})
	for q: Array in [[0.45, Vector2(120, 300), "ffd66e", "dark", 84], [0.8, Vector2(335, 330), "fff0be", "elf", 87], [1.15, Vector2(215, 215), "ffc85a", "goblin", 90]]:
		Sparks.burst(c, _t, f + q[0], q[1], {"n": 46, "life": 1.1, "v": 620, "g": 420, "c": [Color(q[2]), FOUR[q[3]]], "w": 2.4, "s": q[4]})
	Sparks.ring(c, _t, f, MID, 470, Color("ffe18c"), 0.8, 30)
	Sparks.ring(c, _t, f + 0.15, MID, 360, Color("ffa03c"), 0.8, 16)
	var left := 1 - Sparks.part(_t, _over + 1.2, 1.2)
	for i in 54: # gold rains
		var y := (_life + i * 7.3) * (95 + 120 * Sparks.dice(i, 91))
		Sparks.dot(c, Vector2(Sparks.dice(i, 94) * 440 + sin(_life * 2 + i) * 14, fmod(y, 1000) - 20), 2.5 + 4 * Sparks.dice(i, 95), Color("ffd46e"),
			Sparks.part(_t, f + 0.2 + Sparks.dice(i, 93), 0.4) * left * (0.45 + 0.5 * sin(_life * 9 + i * 1.7)))


## What is left of the foil
func _paint_shards() -> void:
	var u := _t - BANG
	if u <= 0 or u > 1.9:
		return
	var at := _pack_at()
	for i in 30:
		var way := Vector2.from_angle(Sparks.dice(i, 61) * 7) * (260 + 620 * Sparks.dice(i, 62)) * (1 - exp(-2.6 * u)) / 2.6
		var s := 5 + 9 * Sparks.dice(i, 63)
		_shards.draw_set_transform(at + way + Vector2(0, 330 * u * u), u * (6 + 9 * Sparks.dice(i, 64)) + i, Vector2(1, cos(u * 13 + i)))
		var color := Color([Color("eef1f4"), Color("aeb6bf"), Color("ffe9a6"), Color("7e8790")][i % 4], clampf(1.9 - u, 0, 1))
		_shards.draw_primitive(PackedVector2Array([Vector2(-s, -s * 0.7), Vector2(s, -s * 0.2), Vector2(-s * 0.1, s)]), PackedColorArray([color, color, color]), PackedVector2Array())
	_shards.draw_set_transform(Vector2.ZERO)


## The white of the bursts, and all words
func _paint_front() -> void:
	var c := _front
	var white := 0.95 * Sparks.part(_t, BANG - 0.05, 0.07) * (1 - Sparks.part(_t, BANG + 0.05, 0.4))
	for q in _cards:
		if q["grade"] == LEGEND:
			white = maxf(white, 0.9 * Sparks.part(_t, q["f"] - 0.04, 0.06) * (1 - Sparks.part(_t, q["f"] + 0.06, 0.5)))
		elif q["grade"] == 2:
			white = maxf(white, 0.3 * Sparks.part(_t, q["f"] - 0.03, 0.05) * (1 - Sparks.part(_t, q["f"] + 0.04, 0.22)))
	if white > 0:
		c.draw_rect(Rect2(Vector2.ZERO, size), Color(Color("fff3cf"), white))
	var top := ScreenFit.top
	var x := size.x / 2
	var before := 1 - Sparks.part(_t, 0, 0.35)
	if before > 0 and _n == 0 and not _gift:
		var p := _packs.pack(_key)
		c.draw_rect(Rect2(0, 0, size.x, top + 100), Color(0, 0, 0, 0.78 * before))
		Style.fade(c, Rect2(0, top + 100, size.x, 90), Color(0, 0, 0, 0.78 * before), Color(0, 0, 0, 0))
		Goth.serif(c, p["name"] if _left.size() < 2 else Words.of("%s %d팩") % [Words.of(p["name"]), _left.size()], Vector2(x, top + 62), 36, Color(Goth.PALE, before))
		Style.write(c, Words.of("카드 %d장 · %s 이상 1장 보장") % [_packs.size, Words.of(_packs.grades[_packs.least]["name"])], Vector2(x, top + 100), 14, Color(1, 1, 1, before), 0.5, 1)
		var odds := _packs.odds()
		var parts := range(odds.size()).map(func(i: int) -> String: return "%s %s" % [Words.of(_packs.grades[i]["name"]), OddsSheet.part(odds[i])])
		var gap := 18.0
		var at := x - (parts.reduce(func(sum: float, t: String) -> float: return sum + Style.wide(t, 14) + gap, -gap) as float) / 2
		for i in parts.size():
			Style.write(c, parts[i], Vector2(at, top + 126), 14, Color(_packs.grades[i]["color"], before), 0, 1)
			at += Style.wide(parts[i], 14) + gap
	var legend := _shown_legend()
	if legend:
		var k := Sparks.part(_t, legend["f"] + 0.12, 0.3)
		var a := k * (1 - Sparks.soft(Sparks.part(_t, legend["go"] - 0.1, 0.3)))
		if a > 0:
			var k0 := _stage.scale.x
			c.draw_set_transform(Vector2(x, _stage.position.y + 178 * k0), 0, Vector2.ONE * k0 * lerpf(3.2, 1, Sparks.out(k)))
			Goth.light(c, Vector2.ZERO, 190, a * 0.5, Color("ffb93a"))
			var legend_ := Words.of("전설")
			var px := Style.fit(legend_, 84, 330, Goth.SERIF)
			for q: Array in [[14, Color("2b1500", 0.9 * a)], [5, Color("8a4a08", a)]]:
				c.draw_string_outline(Goth.SERIF, Vector2(-Style.wide(legend_, px, Goth.SERIF) / 2, px * 0.36), legend_, HORIZONTAL_ALIGNMENT_LEFT, -1, px, q[0], q[1])
			Goth.serif(c, legend_, Vector2.ZERO, px, Color(Color("ffe28a"), a))
			c.draw_set_transform(Vector2.ZERO)
	var got := Sparks.part(_t, _over, 0.35)
	if got > 0:
		Goth.serif(c, Words.of("카드 %d장 획득") % _cards.size(), Vector2(x, minf(top + 60, _stage.position.y + 128 * _stage.scale.y)), 30, Color(Goth.PALE, got))
	if _left.size() > 1 and _t > 0:
		Style.write(c, Words.of("%d / %d팩") % [_n + 1, _left.size()], Vector2(x, top + 12), 15, Color(Style.CREAM, 0.85), 0.5, 1)
