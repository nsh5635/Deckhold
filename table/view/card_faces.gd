class_name CardFaces
extends Node
## The front of every card: for the hand, for cards that fly to the table, and for the small standing cards of units
## without a body. While we work on the game they are painted once, when it opens. An app brings them along as
## pictures (tools/bake_cards.gd): a phone then neither paints them nor reads them back from its graphics chip,
## and holds only those that were seen.

const BAKED := "res://art/baked/"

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
	return _brought(_faces, card, "face")


func has(card: String) -> bool:
	return _faces.has(card) or ResourceLoader.exists(BAKED + "face_%s.png" % card)


func token(card: String) -> Texture2D:
	return _brought(_tokens, card, "token")


func _brought(from: Dictionary[String, Texture2D], card: String, kind: String) -> Texture2D:
	if not from.has(card):
		var file := BAKED + "%s_%s.png" % [kind, card]
		if not ResourceLoader.exists(file):
			return _empty
		from[card] = load(file)
	return from[card]


## The picture of a land, a spell or an enchantment, or null
static func picture(card: String) -> Texture2D:
	var file := "res://art/cards/%s.jpg" % card
	return load(file) if ResourceLoader.exists(file) else null


## The painted unit alone, or null: the pictures are not in the public repository
static func portrait(unit: String) -> Texture2D:
	var file := "%s/%s/card.jpg" % [UnitLibrary.FOLDER, unit]
	return load(file) if ResourceLoader.exists(file) else null


func bake(anew: bool = false) -> void:
	if not anew and not OS.has_feature("editor") and ResourceLoader.exists(BAKED + "face_%s.png" % _rules.units[0]):
		return
	for id in _rules.units:
		var art := portrait(id) if _rules.cards[id].is_unit() else picture(id)
		if art:
			_art[id] = art
	var units := _rules.units.filter(func(id: String) -> bool: return _rules.cards[id].is_unit())
	_faces = await _bake(_rules.units, FACE, _paint_face)
	_tokens = await _bake(units, TOKEN, _paint_token)
	_art.clear()


## Writes what was painted into a folder, for an app
func save(folder: String) -> void:
	for card in _faces:
		_faces[card].get_image().save_png("%s/face_%s.png" % [folder, card])
	for card in _tokens:
		_tokens[card].get_image().save_png("%s/token_%s.png" % [folder, card])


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
	print_verbose("deckhold: %s cards laid out" % size)
	await RenderingServer.frame_post_draw
	print_verbose("deckhold: drawn")
	var sheet := view.get_texture().get_image()
	print_verbose("deckhold: read back")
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


## The picture fills the card and sinks into the dark below, where the name and the two numbers stand
func _paint_face(c: Control, d: CardDef) -> void:
	var all := Rect2(Vector2.ZERO, FACE)
	var corner := FACE.x * CardView.CORNER / CardView.SIZE.x
	_box(c, all, roundi(corner), Style.CARD)
	if _art.has(d.id):
		Style.picture(c, _art[d.id], Rect2(0, 0, FACE.x, 330), corner, Color.WHITE, 1.02, Vector2(0.5, 0.1))
	else:
		_words(c, d.mark, Vector2(150, 164), 104, Style.SOFT)
	Style.fade(c, Rect2(0, 215, FACE.x, 100), Color(Style.CARD, 0), Style.CARD)
	c.draw_rect(Rect2(0, 314, FACE.x, 40), Style.CARD)
	_box(c, all, roundi(corner), Color.TRANSPARENT, Color(1, 1, 1, 0.16), 2)
	var at := Vector2(24, 50)
	for q: Array in [[26, 0.22], [14, 0.45]]:
		c.draw_string_outline(Shapes.TEXT, at + Vector2(0, 22), str(d.cost), HORIZONTAL_ALIGNMENT_LEFT, -1, 66, q[0], Color(Style.COAL, q[1]))
	c.draw_string(Shapes.TEXT, at + Vector2(0, 22), str(d.cost), HORIZONTAL_ALIGNMENT_LEFT, -1, 66)
	if d.is_unit():
		c.draw_circle(Vector2(256, 45), 27, Color(Style.COAL, 0.62), true, -1, true)
		Crest.paint(c, d.tribe, Vector2(256, 45), 34)
	_words(c, d.name, Vector2(150, 322), 38, Color.WHITE, 262)
	var x := 34.0 if d.is_unit() else 104.0
	if d.show:
		Style.icon(c, "sword", Vector2(x + 14, 379), 36, Style.CORAL)
		Style.write(c, str(roundi(d.show / 10)), Vector2(x + 40, 379), 35, Color.WHITE, 0)
	if d.is_unit():
		var text := str(roundi(d.hp / 10))
		var w := Style.wide(text, 35)
		Style.write(c, text, Vector2(268, 379), 35, Color.WHITE, 1)
		Style.icon(c, "heart", Vector2(268 - w - 24, 379), 36, Style.MINT)


static func _paint_token(c: Control, d: CardDef) -> void:
	_box(c, Rect2(0, 0, 220, 300), 26, Shapes.TRIBE_DARK[d.tribe])
	_box(c, Rect2(12, 12, 196, 276), 16, Shapes.TRIBE_LIGHT[d.tribe])
	_words(c, d.mark, Vector2(110, 116), 130, Color("241a2b"))
	_words(c, d.name, Vector2(110, 238), 40, Color("241a2b"), 184)
