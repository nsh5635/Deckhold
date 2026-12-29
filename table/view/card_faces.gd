class_name CardFaces
extends Node
## The front of every card, painted beforehand by tools/cards/make_cards.py: "full", and "mid", the same halved
## (tools/cards/small.py) for where many are seen. The card looks the same everywhere, in the lobby and in the match:
## the simple "face" with large letters is no longer shown. Pictures are large, so they are
## loaded when they are needed, in the background if someone asks early. Units whose pictures are not here (they are
## not in the public repository) get a plain card with their name.

const PLAIN := Vector2i(220, 300)
const PER_ROW := 6
var _rules: Rules
var _held: Dictionary[String, Texture2D] = {} ## faces of the match
var _asked: Dictionary[String, bool] = {} ## paths on their way
var _plain: Dictionary[String, Texture2D] = {}


func _init(rules: Rules) -> void:
	_rules = rules


func _path(card: String, kind: String) -> String:
	if kind == "mid" and not ResourceLoader.exists(_file(card, kind)):
		kind = "full"
	return _file(card, kind)


func _file(card: String, kind: String) -> String:
	return ("%s/%s/%s.webp" % [UnitLibrary.FOLDER, card, kind]) if _rules.cards[card].is_unit() else "res://art/cards/%s_%s.webp" % [card, kind]


func has(card: String) -> bool:
	return ResourceLoader.exists(_path(card, "full"))


## Begins to load a picture that will be wanted soon
func ask(card: String, kind: String) -> void:
	for path: String in [_path(card, kind), _strips(card, kind)]:
		if path and not _asked.has(path) and not ResourceLoader.has_cached(path) and ResourceLoader.exists(path):
			_asked[path] = ResourceLoader.load_threaded_request(path) == OK


## The picture, or null while it is still on its way. Who gets it holds it
func got(card: String, kind: String) -> Texture2D:
	for path: String in [_path(card, kind), _strips(card, kind)]:
		if _asked.get(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return null
	return _take(card, kind)


## The strips with its words in the language of now, or null when it is Korean or has none
func _strips(card: String, kind: String) -> String:
	if kind == "mid" and not ResourceLoader.exists(_file(card, kind)):
		kind = "full"
	var path := "res://art/cards/%s/%s_%s.webp" % [Words.now, card, kind]
	return path if Words.now != Words.HOME and ResourceLoader.exists(path) and has(card) else ""


func _take(card: String, kind: String) -> Texture2D:
	var picture := _fetch(card, _path(card, kind))
	var words := _strips(card, kind)
	return WordedFace.new(picture, _fetch(card, words), "mid" if words.ends_with("_mid.webp") else "full") if words else picture


func _fetch(card: String, path: String) -> Texture2D:
	if _asked.has(path):
		var early := _asked[path]
		_asked.erase(path)
		if early:
			return ResourceLoader.load_threaded_get(path)
	return load(path) if ResourceLoader.exists(path) else _plain.get(card)


## The whole card, small, at once, and kept until the match is over
func face(card: String) -> Texture2D:
	if not _held.has(card):
		_held[card] = _take(card, "mid")
	return _held[card]


func forget() -> void:
	_held.clear()


func token(card: String) -> Texture2D:
	return _plain.get(card)


## The picture of a land, a spell or an enchantment, or null
static func picture(card: String) -> Texture2D:
	var file := "res://art/cards/%s.jpg" % card
	return load(file) if ResourceLoader.exists(file) else null


## The painted unit alone, or null
static func portrait(unit: String) -> Texture2D:
	var file := "%s/%s/card.jpg" % [UnitLibrary.FOLDER, unit]
	return load(file) if ResourceLoader.exists(file) else null


## Paints the plain cards, for units without pictures or without a body
func bake() -> void:
	var bodies := UnitLibrary.read_all()
	var cards := _rules.units.filter(func(id: String) -> bool: return _rules.cards[id].is_unit() and not (bodies.has(id) and has(id)))
	if not cards:
		return
	var view := SubViewport.new()
	view.size = Vector2i(PER_ROW * PLAIN.x, ceili(cards.size() / float(PER_ROW)) * PLAIN.y)
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	for i in cards.size():
		var c := Control.new()
		c.position = Vector2(i % PER_ROW * PLAIN.x, i / PER_ROW * PLAIN.y)
		c.size = PLAIN
		c.draw.connect(_paint.bind(c, _rules.cards[cards[i]]))
		view.add_child(c)
	await RenderingServer.frame_post_draw
	var sheet := view.get_texture().get_image()
	view.queue_free()
	if not sheet: # no screen: a test
		return
	for i in cards.size():
		var one := sheet.get_region(Rect2i(i % PER_ROW * PLAIN.x, i / PER_ROW * PLAIN.y, PLAIN.x, PLAIN.y))
		one.generate_mipmaps()
		_plain[cards[i]] = ImageTexture.create_from_image(one)


static func _paint(c: Control, d: CardDef) -> void:
	c.draw_style_box(Style.box(Shapes.TRIBE_DARK[d.tribe], 26), Rect2(0, 0, 220, 300))
	c.draw_style_box(Style.box(Shapes.TRIBE_LIGHT[d.tribe], 16), Rect2(12, 12, 196, 276))
	_words(c, d.mark, Vector2(110, 116), 130)
	_words(c, d.name, Vector2(110, 238), 40)


static func _words(c: Control, text: String, at: Vector2, px: int) -> void:
	while px > 12 and Style.wide(text, px, Shapes.TEXT) > 184:
		px -= 1
	Style.write(c, text, at, px, Color("241a2b"), 0.5, 0, Shapes.TEXT)
