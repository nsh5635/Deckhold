class_name CastleView
extends PlainPage
## The castles a player has: which one stands in the lobby and in the match, and how it grows. A tap on a small one shows it large.

const SHOTS := {"human": "swords", "elf": "bow", "goblin": "fire", "dark": "magic"}
static var _pictures: Dictionary[String, Texture2D] = {}
var tiles: Dictionary[String, Button] = {}
var take: GoldButton
var raise: GoldButton
var _me: Profile
var _rules: Rules
var _seen: String
var _big := Control.new()
var _facts := Control.new()
var _glow: float


func _init(me: Profile, rules: Rules) -> void:
	super("캐슬")
	home = "lobby"
	_low = 112
	_me = me
	_rules = rules
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for c: Control in [_big, _facts]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
	_big.custom_minimum_size.y = 356
	_big.draw.connect(_paint_big)
	column.add_child(_big)
	_facts.custom_minimum_size.y = 118
	_facts.draw.connect(_paint_facts)
	column.add_child(_facts)
	head("cards", "캐슬 덱")
	var g := grid(4, 8)
	for key: String in Castles.keys():
		var b := Style.bare(look.bind(key))
		b.mouse_filter = MOUSE_FILTER_PASS
		b.custom_minimum_size = Vector2(94, 118)
		b.draw.connect(_paint_tile.bind(b, key))
		tiles[key] = b
		g.add_child(b)
	var l := Style.label("고른 캐슬이 로비와 전투에 섭니다. 겹친 캐슬로 레벨을 올립니다.", 14, Color("d6cdb6"), Style.TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(l)
	take = GoldButton.new("이 캐슬로", "", _take)
	raise = GoldButton.new("레벨 올리기", "", _raise)
	add_child(take)
	add_child(raise)
	_seen = me.castle
	me.changed.connect(_fresh)
	_fresh()


## Its card, or until that is painted the island of the lobby
static func picture(key: String) -> Texture2D:
	if not _pictures.has(key):
		var file := "res://art/castle/%s/card.webp" % key
		_pictures[key] = load(file if ResourceLoader.exists(file) else "res://art/scene/island.jpg")
	return _pictures[key]


func open() -> void:
	super()
	look(_me.castle)


func look(key: String) -> void:
	_seen = key
	_fresh()


func _place() -> void:
	super()
	var at := _room()
	var half := (at.y - 10) / 2
	lay(take, Rect2(at.x, size.y - 98, half, 64))
	lay(raise, Rect2(at.x + half + 10, size.y - 98, half, 64))


func _process(dt: float) -> void:
	if _glow > 0:
		_glow = maxf(0, _glow - dt * 1.1)
		_big.queue_redraw()


func _fresh() -> void:
	var has := _me.has_castle(_seen)
	var mine := _me.castle == _seen
	take.say("쓰는 중" if mine else "이 캐슬로" if has else "상점에서 얻기")
	take.disabled = mine
	take.modulate = Color(0.6, 0.6, 0.65) if mine else Color.WHITE
	var level := _me.castle_level(_seen)
	raise.disabled = not Castles.can_raise(_me, _seen)
	raise.modulate = Color(0.6, 0.6, 0.65) if raise.disabled else Color.WHITE
	raise.note = Words.of("금화 %s") % Profile.number(Castles.gold(level)) if level < Castles.most() else ""
	raise.say("레벨 올리기" if level < Castles.most() else "가장 높은 레벨입니다")
	for c: Control in [_big, _facts] + tiles.values():
		c.queue_redraw()


func _take() -> void:
	if not _me.has_castle(_seen):
		go.emit("shop")
		return
	_me.castle = _seen
	_me.keep()
	Sound.play("castle")


func _raise() -> void:
	if Castles.raise(_me, _seen):
		Tally.note("castle_raise", {"castle": _seen, "level": _me.castle_level(_seen)})
		_glow = 1
		Sound.play("pack_epic")
		if _me.buzz:
			Input.vibrate_handheld(120, 1.0)


func _paint_big() -> void:
	var r := Rect2(Vector2.ZERO, _big.size)
	var c: Dictionary = Castles.data["list"][_seen]
	if _glow > 0:
		Goth.light(_big, r.get_center(), r.size.x * 0.8, _glow)
	Goth.panel(_big, r, 46, Color("33413f"), Color("0c1213"), 0)
	var inner := r.grow(-13)
	inner.size.y -= 78
	var t := picture(_seen)
	Style.picture(_big, t, inner, 14, Color.WHITE.lerp(Color(1.6, 1.5, 1.2), _glow), 1, Vector2(0.5, 0.3))
	if not _me.has_castle(_seen):
		_big.draw_style_box(Style.box(Color(0, 0, 0, 0.6), 14), inner)
		Style.icon(_big, "lock", inner.get_center(), 46, Goth.PALE)
	var y := inner.end.y
	Goth.sign_(_big, _seen, Vector2(44, y + 40), 48)
	Goth.serif(_big, c["name"], Vector2(76, y + 26), Style.fit(c["name"], 25, r.size.x - 190, Goth.SERIF), Goth.PALE, 0)
	Style.write(_big, c["text"], Vector2(76, y + 54), Style.fit(c["text"], 14, r.size.x - 100, Style.TEXT), Color("d6cdb6"), 0, 0, Style.TEXT)
	var level := Words.of("레벨 %d") % _me.castle_level(_seen)
	Style.write(_big, level, Vector2(r.size.x - 26, y + 26), 18, Color("ffe27a"), 1)


func _paint_facts() -> void:
	var level := _me.castle_level(_seen)
	var k := Castles.strong(level)
	var more := Castles.strong(level + 1) if level < Castles.most() else 0.0
	var need := Castles.copies(level)
	var extra := maxi(0, int(_me.castles.get(_seen, 0)) - 1)
	var rows: Array[Array] = [["heart", "체력", _rules.deck["hp"] / 10.0], [SHOTS[_seen], "한 발의 공격", _rules.deck["dmg"] / 10.0]]
	var wide := (_facts.size.x - 8) / 2
	for i in 2:
		var r := Rect2(i * (wide + 8), 0, wide, 58)
		Goth.panel(_facts, r, 18, Color("2a3536"), Color("0f1617"), 0)
		Style.icon(_facts, rows[i][0], r.position + Vector2(28, 29), 24, Goth.PALE)
		Style.write(_facts, rows[i][1], r.position + Vector2(50, 18), Style.fit(rows[i][1], 13, wide - 60, Style.TEXT), Style.SOFT, 0, 0, Style.TEXT)
		var now := _of(rows[i][2] * k)
		Style.write(_facts, now, r.position + Vector2(50, 39), 20, Style.CREAM, 0)
		if more:
			Style.write(_facts, "+" + _of(rows[i][2] * (more - k)), r.position + Vector2(58 + Style.wide(now, 20), 40), 14, Style.MINT, 0)
	var shot := Words.of("쏘는 것: %s") % Words.of(Castles.data["list"][_seen]["shot"])
	Style.write(_facts, shot, Vector2(4, 74), Style.fit(shot, 14, _facts.size.x * 0.52), Color("ffe27a"), 0)
	var tell := Words.of("겹친 캐슬 %d/%d") % [extra, need] if need else Words.of("가장 높은 레벨입니다")
	Style.write(_facts, tell, Vector2(_facts.size.x - 4, 74), 14, Style.MINT if need and extra >= need else Style.CREAM, 1)
	if need:
		AccountView.gauge(_facts, Rect2(0, 92, _facts.size.x, 16), float(extra) / need, Color("d09a35"))


## Whole, or with one place while it is small
static func _of(n: float) -> String:
	return str(roundi(n)) if n >= 10 or is_equal_approx(n, roundf(n)) else "%.1f" % n


func _paint_tile(b: Button, key: String) -> void:
	var r := Rect2(Vector2.ZERO, b.size)
	var has := _me.has_castle(key)
	if key == _seen:
		Goth.light(b, r.get_center(), r.size.x * 0.95, 0.6)
	Goth.panel(b, r, 22, Color("6a4a1a") if key == _seen else Color("2a3536"), Color("1f1407") if key == _seen else Color("0f1617"), 0)
	var p := Rect2(7, 7, r.size.x - 14, r.size.y - 38)
	Style.picture(b, picture(key), p, 9, Color.WHITE if has else Color(0.25, 0.27, 0.3), 1, Vector2(0.5, 0.3))
	Goth.sign_(b, key, Vector2(p.position.x + 14, p.position.y + 14), 24)
	var name_ := Castles.name_of(key)
	Style.write(b, name_, Vector2(r.size.x / 2, r.size.y - 18), Style.fit(name_, 12, r.size.x - 12), Style.CREAM if has else Style.SOFT)
	if key == _me.castle:
		b.draw_circle(p.end - Vector2(12, 12), 10, Color("1f9a5c"), true, -1, true)
		Style.icon(b, "yes", p.end - Vector2(12, 12), 13)
	elif not has:
		Style.icon(b, "lock", p.get_center(), 22, Goth.PALE)
