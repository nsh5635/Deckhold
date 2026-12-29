class_name CardCell
extends Button
## A card that lies on a page. Its picture comes in the background when the page opens, and goes when it closes.

const FACE := Vector2(94, 131.6)
const WHOLE := Vector2(130, 182) ## the card with its frame and all its words
var _faces: CardFaces
var _card: CardDef
var _face: Texture2D
var _me: Profile
var _packs: Packs ## then a card that is not owned stands there as a black shape in the light of its grade
var _growth: Growth
var _shape: Texture2D
var _glint: Glint
var _kind := "face"


func _init(card: CardDef, faces: CardFaces, on: Callable, me: Profile = null, packs: Packs = null, growth: Growth = null, whole: bool = false) -> void:
	Style.strip(self)
	mouse_filter = MOUSE_FILTER_PASS # so that a finger can also move the page there
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = WHOLE if whole else FACE
	_kind = "mid" if whole else "face"
	pressed.connect(on.bind(card.id))
	_faces = faces
	_card = card
	_me = me # then it also shows how many are owned
	_packs = packs
	_growth = growth


static func picture_of(card: CardDef) -> Texture2D:
	return CardFaces.portrait(card.id) if card.is_unit() else CardFaces.picture(card.id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _glint:
		_glint.fit(Rect2(Vector2.ZERO, size))
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_READY:
		_face = null
		_shape = null
		var hidden := _packs and not _me.count(_card.id)
		set_process(is_visible_in_tree() and not hidden)
		if is_visible_in_tree():
			if hidden:
				_shape = shape_of(_card)
				queue_redraw()
			else:
				_faces.ask(_card.id, _kind)


func _process(_dt: float) -> void:
	_face = _faces.got(_card.id, _kind)
	if _face:
		set_process(false)
		queue_redraw()
		if not _glint and (not _me or _me.count(_card.id)):
			_glint = Glint.of(_card.id, size)
			if _glint:
				add_child(_glint)


## A unit without its background, else the painting of the card
static func shape_of(card: CardDef) -> Texture2D:
	var file := "%s/%s/hero.webp" % [UnitLibrary.FOLDER, card.id]
	return load(file) if card.is_unit() and ResourceLoader.exists(file) else picture_of(card)


func _draw_shape(r: Rect2) -> void:
	var grade: Dictionary = _packs.grades[_packs.grade(_card.id)]
	var light := Color(grade["color"])
	draw_style_box(Style.box(Color("10161a"), 7, Color(light, 0.55), 1), r)
	var c := Vector2(r.size.x / 2, r.size.y * 0.42)
	draw_style_box(Style.box(Color(light, 0.16), 6), r.grow(-3))
	for far: float in [0.8, 0.5]:
		Goth.light(self, c, r.size.x * far, 1.0 if is_pressed() else 0.85, light)
	if _shape and _card.is_unit():
		var room := Rect2(6, 8, r.size.x - 12, r.size.y - 48)
		var s := _shape.get_size()
		var k := minf(room.size.x / s.x, room.size.y / s.y)
		draw_texture_rect(_shape, Rect2(room.position + Vector2((room.size.x - s.x * k) / 2, room.size.y - s.y * k), s * k), false, Color(0.01, 0.012, 0.02))
	elif _shape:
		Style.picture(self, _shape, Rect2(c - Vector2.ONE * r.size.x * 0.3, Vector2.ONE * r.size.x * 0.6), r.size.x * 0.299, Color(0.2, 0.2, 0.23))
		Style.write(self, "?", c, 34, Color(light, 0.8))
	Style.write(self, _card.name, Vector2(c.x, r.size.y - 30), Style.fit(_card.name, 13, r.size.x - 10), Style.CREAM)
	Style.write(self, grade["name"], Vector2(c.x, r.size.y - 13), Style.fit(grade["name"], 11, r.size.x - 10), light)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if _packs and not _me.count(_card.id):
		_draw_shape(r)
		return
	if _face:
		var none := _me and not _me.count(_card.id)
		draw_texture_rect(_face, r, false, Color(0.3, 0.32, 0.36) if none else Color(0.8, 0.8, 0.8) if is_pressed() else Color.WHITE)
	else:
		draw_style_box(Style.box(Color(1, 1, 1, 0.08), 7), r)
	if _me and _me.count(_card.id):
		var n := _me.level_of(_card.id)
		if n > 1:
			var level := Rect2(size.x - 34, -5, 38, 21)
			Goth.plate(self, level, Purse.NIGHT, Purse.DUSK)
			Style.write(self, "Lv %d" % n, level.get_center(), 11, Goth.PALE)
		if _growth:
			Goth.stars(self, Vector2(size.x / 2, size.y * 0.55), _growth.stars(n), 5)
			if _growth.can(_me, _card.id): # it can grow now
				draw_circle(Vector2(8, 6), 11, Color("0b1a1c"), true, -1, true)
				draw_circle(Vector2(8, 6), 9.5, Color("1f9a5c"), true, -1, true)
				Style.icon(self, "up", Vector2(8, 6), 13)
	if _me and _me.count(_card.id) > 1:
		var tag := Rect2(size.x / 2 - 21, size.y - 13, 42, 22)
		Goth.plate(self, tag, Purse.NIGHT, Purse.DUSK)
		Style.write(self, "×%d" % _me.count(_card.id), tag.get_center(), 12, Goth.PALE)


static func frame(on: CanvasItem, t: Texture2D, r: Rect2, corner: float, tint: Color = Color.WHITE) -> void:
	on.draw_style_box(Style.box(Style.CARD, corner), r)
	if t:
		Style.picture(on, t, r.grow(-1), corner - 1, tint, 1.05, Vector2(0.5, 0.1))
	on.draw_style_box(Style.box(Color.TRANSPARENT, corner, Style.SAND, 2), r)
