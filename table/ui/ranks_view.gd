class_name RanksView
extends MenuView
## The levels of the account: how far the next one is, what each one brings, and what of it is worn.

signal won(packs: Array) ## to be opened

const TILE := Vector2(78, 104)
var takes: Dictionary[int, Button] = {}
var tiles: Dictionary[String, Button] = {} ## "back ruby" and so on
var _me: Profile
var _packs: Packs
var _dice := RandomNumberGenerator.new()
var _top := Control.new()
var _list := VBoxContainer.new()


func _init(me: Profile, packs: Packs) -> void:
	super("레벨 보상", "battle")
	_me = me
	_packs = packs
	_dice.randomize()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_top.custom_minimum_size.y = 84
	_top.mouse_filter = MOUSE_FILTER_IGNORE
	_top.draw.connect(_paint_top)
	column.add_child(_top)
	for row: Array in [["back", "카드 뒷면", "cards"], ["rim", "프로필 테두리", "one"], ["title", "칭호", "flag"]]:
		var what: String = row[0]
		head(row[2], row[1])
		var g := grid(3 if what == "title" else 4, 8, false)
		for key: String in Ranks.data[what]:
			var b := Style.bare(func() -> void:
				Ranks.wear(_me, what, key)
				Sound.play("lay"))
			b.mouse_filter = MOUSE_FILTER_PASS
			b.custom_minimum_size = Vector2(TILE.x if what != "title" else 128.0, TILE.y if what != "title" else 44.0)
			b.draw.connect(_paint_tile.bind(b, what, key))
			tiles["%s %s" % [what, key]] = b
			g.add_child(b)
	head("gift", "레벨마다 받는 보상")
	_list.add_theme_constant_override("separation", 7)
	column.add_child(_list)
	me.changed.connect(_fresh)


func open() -> void:
	super()
	_fill()


func _fill() -> void:
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	takes.clear()
	for level in range(2, maxi(Ranks.last(), _me.level + 1) + 1):
		var b := Style.bare(_take.bind(level))
		b.mouse_filter = MOUSE_FILTER_PASS
		b.custom_minimum_size.y = 62
		b.draw.connect(_paint_row.bind(b, level))
		takes[level] = b
		_list.add_child(b)


func _fresh() -> void:
	for c: Control in [_top] + takes.values() + tiles.values():
		c.queue_redraw()


func _take(level: int) -> void:
	var p := Ranks.take(_me, level)
	if not p:
		return
	Sound.play("medal")
	if _me.buzz:
		Input.vibrate_handheld(120, 1.0)
	Tally.note("rank_take", {"level": level})
	if p.has("pack"):
		won.emit(_packs.deal(_me, Packs.ANY, int(p["pack"]), _dice))


func _paint_top() -> void:
	var c := Vector2(38, 42)
	Goth.light(_top, c, 50, 0.6, Color("a884ff"))
	Goth.gem_of_level(_top, c, 32)
	Style.write(_top, str(_me.level), c, 24, Color.WHITE, 0.5, 1)
	Style.write(_top, Words.of("레벨 %d") % _me.level, Vector2(86, 26), 20, Style.CREAM, 0)
	Style.write(_top, Words.of("경험치 %d/%d") % [_me.experience, _me.goal()], Vector2(_top.size.x - 6, 27), 13, Style.SAND, 1, 0, Style.TEXT)
	AccountView.gauge(_top, Rect2(86, 42, _top.size.x - 90, 18), float(_me.experience) / _me.goal(), Color("9a5cf0"))


func _paint_row(b: Button, level: int) -> void:
	var ready_ := Ranks.ready(_me, level)
	var taken := Ranks.taken(_me, level)
	var far := not ready_ and not taken
	var r := Rect2(Vector2.ZERO, b.size)
	Goth.panel(b, r, 20, Color("6a4a1a") if ready_ else Color("2a3536"), Color("1f1407") if ready_ else Color("0f1617"), 0.1)
	Goth.gem_of_level(b, Vector2(32, 31), 19, 0.45 if far else 1.0)
	Style.write(b, str(level), Vector2(32, 31), 15, Color(1, 1, 1, 0.6 if far else 1.0), 0.5, 1)
	var tell := " · ".join(Ranks.lines(Ranks.prize(level)))
	var room := r.size.x - 62 - 104
	Style.write(b, tell, Vector2(62, 31), Style.fit(tell, 16, room), Style.CREAM if ready_ else Style.SOFT, 0)
	var right := Rect2(r.end.x - 98, 14, 86, 34)
	if ready_:
		Goth.gold(b, right, b.is_pressed())
		Style.write(b, "받기", right.get_center(), Style.fit("받기", 15, 66), Goth.INK)
	elif taken:
		Style.icon(b, "yes", right.get_center(), 22, Style.MINT)
	else:
		Style.icon(b, "lock", right.get_center(), 20, Color("8d8674"))


func _paint_tile(b: Button, what: String, key: String) -> void:
	var r := Rect2(Vector2.ZERO, b.size)
	var has := Ranks.has(_me, what, key)
	var on: bool = has and _me.get(what) == key
	if on:
		Goth.light(b, r.get_center(), r.size.x * 0.75, 0.5)
	Goth.panel(b, r, 16, Color("2c5a48") if on else Color("2a3536"), Color("0f2a20") if on else Color("0f1617"), 0.1)
	var dull := Color.WHITE if has else Color(0.4, 0.4, 0.45)
	var name_ := Ranks.name_of(what, key)
	var low := Words.of(name_) if has else Words.of("레벨 %d") % Ranks.level_for(what, key)
	if what == "title":
		var y := r.size.y / 2 - (0 if has else 8)
		Style.write(b, name_, Vector2(r.size.x / 2, y), Style.fit(name_, 15, r.size.x - 18), Style.CREAM if has else Style.SOFT)
		if not has:
			Style.write(b, low, Vector2(r.size.x / 2, y + 17), 11, Color("b9ae93"))
		return
	if what == "back":
		Style.picture(b, CardBack.of(key), Rect2(r.size.x / 2 - 25, 9, 50, 70), 3, dull)
	else:
		LobbyHead.rim(b, Rect2(r.size.x / 2 - 34, 10, 68, 68), key, dull)
		LobbyHead.round_picture(b, CardFaces.portrait(_me.face), Vector2(r.size.x / 2, 44), 23)
	Style.write(b, low, Vector2(r.size.x / 2, r.size.y - 13), Style.fit(low, 12, r.size.x - 10), Style.CREAM if has else Color("b9ae93"))
