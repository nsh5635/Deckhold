class_name AccountView
extends MenuView
## The account: its picture, which can be changed, and what was reached so far.

const FACE := 60.0
var picks: Dictionary[String, Button] = {}
var _me: Profile
var _faces: Dictionary[String, Texture2D] = {} ## only while the page is seen
var _top := Control.new()
var _facts := Control.new()


func _init(me: Profile, rules: Rules) -> void:
	super("계정 정보", "battle")
	_me = me
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_top.custom_minimum_size.y = 96
	_top.draw.connect(_paint_top)
	column.add_child(_top)
	head("flag", "기록")
	_facts.custom_minimum_size.y = 132
	_facts.draw.connect(_paint_facts)
	column.add_child(_facts)
	for c: Control in [_top, _facts]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
	head("one", "캐릭터 얼굴")
	var g := grid(6)
	for c: CardDef in rules.cards.values():
		if c.is_unit():
			var b := Style.bare(_pick.bind(c.id))
			b.mouse_filter = MOUSE_FILTER_PASS
			b.custom_minimum_size = Vector2.ONE * FACE
			b.draw.connect(func() -> void:
				LobbyHead.round_picture(b, _faces.get(c.id), b.size / 2, b.size.x / 2, Style.GOLD if _me.face == c.id else Color("3a5a55")))
			picks[c.id] = b
			g.add_child(b)
	me.changed.connect(_fresh)


func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_faces.clear()
		if visible:
			for unit in picks:
				_faces[unit] = CardFaces.portrait(unit)


func _fresh() -> void:
	for c: Control in [_top, _facts] + picks.values():
		c.queue_redraw()


func _pick(unit: String) -> void:
	_me.face = unit
	_me.keep()


func _paint_top() -> void:
	_top.draw_texture_rect(Goth.ROUND, Rect2(-2, 0, 96, 96), false)
	LobbyHead.round_picture(_top, _faces.get(_me.face), Vector2(46, 48), 33)
	Style.write(_top, Words.who(_me.name), Vector2(108, 34), 24, Style.CREAM, 0)
	Style.write(_top, Words.of("레벨 %d, 다음 레벨까지 경험치 %d") % [_me.level, _me.goal() - _me.experience], Vector2(108, 64), 14 if Words.now != Words.HOME else 15, Style.SAND, 0, 0, Style.TEXT)


func _paint_facts() -> void:
	var all: Array[Array] = [["승리", _me.wins], ["패배", _me.losses], ["무승부", _me.draws], ["연승", _me.streak], ["트로피", _me.trophies], ["최고 트로피", _me.best]]
	var wide := (_facts.size.x - 16) / 3
	for i in all.size():
		var r := Rect2(i % 3 * (wide + 8), i / 3 * 68, wide, 60)
		Goth.panel(_facts, r, 18, Color("2a3536"), Color("0f1617"), 0)
		Style.write(_facts, Profile.number(all[i][1]), Vector2(r.get_center().x, r.position.y + 22), 20, Style.CREAM)
		Style.write(_facts, all[i][0], Vector2(r.get_center().x, r.position.y + 45), Style.fit(all[i][0], 13, wide - 12, Style.TEXT), Style.SOFT, 0.5, 0, Style.TEXT)
