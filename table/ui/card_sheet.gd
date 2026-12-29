class_name CardSheet
extends ColorRect
## One card, as large as the screen allows, with all its words, its level and the way to raise it. A tap beside the button closes it.

const SHAPE := 750.0 / 1050
const FOOT := 236.0 ## kept free below the card
var _glint: Glint
var raise: GoldButton
var _rules: Rules
var _faces: CardFaces
var _card: CardDef
var _face: Texture2D
var _packs: Packs
var _growth: Growth
var _me: Profile
var _glow: float ## 1 when it has just grown


func _init(rules: Rules, faces: CardFaces, packs: Packs, growth: Growth, me: Profile) -> void:
	_rules = rules
	_packs = packs
	_growth = growth
	_me = me
	_faces = faces
	color = Color(Style.COAL, 0.92)
	set_anchors_preset(PRESET_FULL_RECT)
	visible = false
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	raise = GoldButton.new("레벨 올리기", "", _raise)
	add_child(raise)
	resized.connect(_place)


func _ready() -> void:
	set_process(false)


func open(card: String) -> void:
	_card = _rules.cards[card]
	_face = null
	_glow = 0
	_faces.ask(card, "full")
	if _glint:
		_glint.queue_free()
	_glint = Glint.of(card, _frame().size)
	if _glint:
		add_child(_glint)
		_glint.visible = false
	visible = true
	set_process(true)
	_place()


func _process(dt: float) -> void:
	_glow = maxf(0, _glow - dt * 1.1)
	if not _face:
		_face = _faces.got(_card.id, "full")
	if _face and _glint:
		_glint.visible = true
	if _face and _glow <= 0:
		set_process(false)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		_face = null
		set_process(false)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and not e.pressed:
		visible = false


## Where the card lies
func _frame() -> Rect2:
	var room := size.y - ScreenFit.top - FOOT + 30
	var wide := minf(size.x - 40, room * SHAPE)
	return Rect2((size.x - wide) / 2, ScreenFit.top - 24 + maxf(0, room - wide / SHAPE) / 2, wide, wide / SHAPE)


func _place() -> void:
	if not _card:
		return
	if _glint:
		_glint.fit(_frame())
	Page.lay(raise, Rect2(size.x / 2 - 130, _frame().end.y + 116, 260, 60))
	var level := _me.level_of(_card.id)
	raise.visible = _me.count(_card.id) > 0 and level < _growth.most
	raise.disabled = not _growth.can(_me, _card.id)
	raise.modulate = Color(0.6, 0.6, 0.65) if raise.disabled else Color.WHITE
	raise.note = Words.of("금화 %s") % Profile.number(_growth.gold(level))
	raise.queue_redraw()
	queue_redraw()


func _raise() -> void:
	if not _growth.raise(_me, _card.id):
		return
	Tally.note("card_raise", {"card": _card.id, "level": _me.level_of(_card.id)})
	_glow = 1
	set_process(true)
	Sound.play("pack_epic" if _me.level_of(_card.id) % 2 == 0 else "pack_rare")
	if _me.buzz:
		Input.vibrate_handheld(120, 1.0)
	_place()


## What the next level brings, measured from the first
func _gain(level: int) -> String:
	var c := _card
	var text := "다음 레벨: 공격과 체력 +%d%%" if c.is_unit() else "다음 레벨: 깔 때 받는 마나 +%d%%" if c.land else "다음 레벨: 효과 시간 +%d%%" if c.aura else "다음 레벨: 피해 +%d%%"
	return Words.of(text) % roundi(_rules.level_gain * level * 100)


func _draw() -> void:
	if not _face:
		return
	var r := _frame()
	if _glow > 0:
		Goth.light(self, r.get_center(), r.size.y * 0.8, _glow)
	draw_texture_rect(_face, r, false, Color.WHITE.lerp(Color(1.7, 1.6, 1.2), _glow * _glow))
	var grade: Dictionary = _packs.grades[_packs.grade(_card.id)]
	var n := _me.count(_card.id)
	var mid := size.x / 2
	var y := r.end.y + 20
	var level := _me.level_of(_card.id)
	Style.write(self, "%s · %s" % [Words.of(grade["name"]), Words.of("레벨 %d") % level if n else Words.of("아직 없는 카드")], Vector2(mid, y), 18, Color(grade["color"]))
	if n:
		Goth.stars(self, Vector2(mid, y + 25), _growth.stars(level), 9 + 5 * _glow, _growth.most / 2)
		var need := _growth.copies(_card.id, level)
		var tell := Words.of("겹친 카드 %d/%d") % [n - 1, need] if need else Words.of("가장 높은 레벨입니다")
		Style.write(self, tell, Vector2(mid, y + 53), 15, Style.MINT if need and n - 1 >= need else Style.CREAM)
		if need:
			var gain := _gain(level)
			Style.write(self, gain, Vector2(mid, y + 76), Style.fit(gain, 14, size.x - 40, Style.TEXT), Style.SOFT, 0.5, 0, Style.TEXT)
	else:
		Style.write(self, "상점의 카드팩에서 나옵니다", Vector2(mid, y + 30), 15, Style.SOFT, 0.5, 0, Style.TEXT)
	var low := "아무 곳이나 누르면 닫힙니다"
	if _card.aura:
		low = Words.of("%s 유닛에게는 마나 %d, 다른 세력에게는 %d") % [Words.of(_rules.tribes[_card.tribe]), _rules.aura_cost[0], _rules.aura_cost[1]]
	if _card.is_unit():
		var bond := Words.of("시너지 %s") % Words.of(_rules.bonds[_card.tribe]["name"])
		var line := "%s: %s" % [bond, Boons.bond_line(_rules, _card.tribe)]
		var px := Style.fit(line, 14, size.x - 74)
		var from := mid - Style.wide(line, px) / 2 + 15
		Goth.sign_(self, _card.tribe, Vector2(from - 18, r.end.y + 188), 28)
		Style.write(self, line, Vector2(from, r.end.y + 188), px, Crest.INK[_card.tribe], 0)
		var blow := Boons.blow_line(_card, 1 + _rules.level_gain * (maxi(level, 1) - 1))
		Style.write(self, blow, Vector2(mid, r.end.y + 212), Style.fit(blow, 13, size.x - 24, Style.TEXT), Style.CREAM, 0.5, 0, Style.TEXT)
		return
	Style.write(self, low, Vector2(mid, r.end.y + 194), Style.fit(low, 13, size.x - 24, Style.TEXT), Style.SOFT, 0.5, 0, Style.TEXT)
