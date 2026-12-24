class_name CardFaces
extends Node
## Paints the front of every card once, when the game opens: for the hand, for cards that fly to the table,
## and for the small standing cards of units without a body.

const FACE := Vector2i(300, 420)
const TOKEN := Vector2i(220, 300)
const PER_ROW := 6

var _faces: Dictionary[String, Texture2D] = {}
var _tokens: Dictionary[String, Texture2D] = {}
var _rules: Rules
var _empty := PlaceholderTexture2D.new()
var _art: Dictionary[String, Texture2D] = {} ## kept until everything is painted


func _init(rules: Rules) -> void:
	_rules = rules


func face(card: String) -> Texture2D:
	return _faces.get(card, _empty)


func token(card: String) -> Texture2D:
	return _tokens.get(card, _empty)


## The picture of a land, a spell or an enchantment, or null
static func picture(card: String) -> Texture2D:
	var file := "res://art/cards/%s.jpg" % card
	return load(file) if ResourceLoader.exists(file) else null


func bake() -> void:
	for id in _rules.units:
		var file := "%s/%s/card.jpg" % [UnitLibrary.FOLDER, id]
		if ResourceLoader.exists(file):
			_art[id] = load(file)
	var units := _rules.units.filter(func(id: String) -> bool: return _rules.cards[id].is_unit())
	_faces = await _bake(_rules.units, FACE, _paint_face)
	_tokens = await _bake(units, TOKEN, _paint_token)
	_art.clear()


func _bake(cards: Array, size: Vector2i, paint: Callable) -> Dictionary[String, Texture2D]:
	var out: Dictionary[String, Texture2D] = {}
	var view := SubViewport.new()
	view.size = Vector2i(PER_ROW * size.x, ceili(cards.size() / float(PER_ROW)) * size.y)
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	for i in cards.size():
		var c := Control.new()
		c.position = Vector2(i % PER_ROW * size.x, i / PER_ROW * size.y)
		c.size = size
		c.draw.connect(paint.bind(c, _rules.cards[cards[i]]))
		view.add_child(c)
	await RenderingServer.frame_post_draw
	var sheet := view.get_texture().get_image()
	view.queue_free()
	if not sheet: # no screen: a test
		return out
	for i in cards.size():
		var one := sheet.get_region(Rect2i(i % PER_ROW * size.x, i / PER_ROW * size.y, size.x, size.y))
		one.generate_mipmaps()
		out[cards[i]] = ImageTexture.create_from_image(one)
	return out


static func _box(c: Control, r: Rect2, corner: int, color: Color, edge: Color = Color.TRANSPARENT, line: int = 0) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(corner)
	b.corner_detail = 8
	b.border_color = edge
	b.set_border_width_all(line)
	c.draw_style_box(b, r)


## Words round a middle point, made smaller until they fit
static func _words(c: Control, text: String, at: Vector2, px: int, color: Color, wide: float = 9999) -> void:
	var f := Shapes.TEXT
	while px > 12 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
		px -= 1
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	c.draw_string(f, at + Vector2(-w / 2, px * 0.355), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _paint_face(c: Control, d: CardDef) -> void:
	var dark: Color = Shapes.TRIBE_DARK["" if d.spell else d.tribe]
	var light: Color = Shapes.TRIBE_LIGHT["" if d.spell else d.tribe]
	var ink := Color("2b1d2c")
	_box(c, Rect2(0, 0, 300, 420), 22, Color("3a2a26"))
	_box(c, Rect2(10, 10, 280, 400), 14, Color("ecdfbd"))
	_box(c, Rect2(24, 24, 252, 264), 9, dark)
	if _art.has(d.id):
		var art := _art[d.id]
		var s := art.get_size()
		c.draw_texture_rect_region(art, Rect2(26, 26, 248, 260), Rect2(s.x * 0.03, s.y * 0.008, s.x * 0.94, s.y * 0.985))
	else:
		c.draw_circle(Vector2(150, 164), 88, light, true, -1, true)
		_words(c, d.mark, Vector2(150, 166), 104, Color("241a2b"))
	_box(c, Rect2(24, 24, 252, 264), 9, Color.TRANSPARENT, Color("5b4433"), 3)
	if d.is_unit():
		_box(c, Rect2(182, 32, 86, 42), 12, dark)
		_words(c, {"human": "인간", "elf": "엘프", "goblin": "고블린", "dark": "어둠"}[d.tribe], Vector2(225, 53), 28, Color.WHITE, 78)
	_box(c, Rect2(16, 296, 268, 54), 9, Color("f8efd6"), Color("a98a4c"), 2)
	_words(c, d.name, Vector2(150, 323), 36, ink, 252)
	if d.show:
		_words(c, "공 %d" % roundi(d.show / 10), Vector2(84 if d.is_unit() else 150, 380), 34, Color("8a3416"))
	if d.is_unit():
		_words(c, "체 %d" % roundi(d.hp / 10), Vector2(212, 380), 34, Color("1c5a46"))
	c.draw_circle(Vector2(48, 48), 36, Color("e8c469"), true, -1, true)
	c.draw_circle(Vector2(48, 48), 32, Color("2f5f9e"), true, -1, true)
	_words(c, str(d.cost), Vector2(48, 49), 44, Color.WHITE)


static func _paint_token(c: Control, d: CardDef) -> void:
	_box(c, Rect2(0, 0, 220, 300), 26, Shapes.TRIBE_DARK[d.tribe])
	_box(c, Rect2(12, 12, 196, 276), 16, Shapes.TRIBE_LIGHT[d.tribe])
	_words(c, d.mark, Vector2(110, 116), 130, Color("241a2b"))
	_words(c, d.name, Vector2(110, 238), 40, Color("241a2b"), 184)
