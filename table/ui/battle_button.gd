class_name BattleButton
extends Button
## The way to the match: a painted plate of gold and stones, fire behind it, light that runs over it, the word cut in light.

## picture, its width on the screen, middle of its empty plate (part of the picture), room for the word, colours of the fire, the large stone: colour, place, size
const LOOKS := {
	"dragon_emerald": ["res://art/goth/battle_dragon_emerald.webp", 182.0, Vector2(0.5, 0.47), Vector2(112, 40), Color("e08a18"), Color("ffd860"), Color("ff9a30"), Vector2(0.5, 0.82), 0.20]}
static var look := "dragon_emerald" ## chosen on 12-29
static var frozen := -1.0 ## for pictures: the time that is shown
var note := "" ## the deck, on a small line under the word
var wish := "" ## what is asked for while it is locked, on a dark plate at its foot
var shut := false: ## locked: no fire, a dull plate and a lock
	set(on):
		shut = on
		_fire.visible = not on
		_plate.self_modulate = Color(0.45, 0.45, 0.5) if on else Color.WHITE
var _fire := ColorRect.new()
var _plate := TextureRect.new()
var _words := Control.new()


func _init(on: Callable) -> void:
	Style.strip(self)
	pressed.connect(on)
	for c: Control in [_fire, _plate, _words]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(c)
	var l: Array = LOOKS[look]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fire.gdshader")
	m.set_shader_parameter("low", l[4])
	m.set_shader_parameter("high", l[5])
	_fire.material = m
	_plate.texture = load(l[0])
	_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_plate.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var j := ShaderMaterial.new()
	j.shader = load("res://shaders/jewel.gdshader")
	j.set_shader_parameter("stone", l[6])
	j.set_shader_parameter("gem", l[7])
	j.set_shader_parameter("gem_size", l[8])
	j.set_shader_parameter("aspect", _plate.texture.get_size().aspect())
	_plate.material = j
	_words.draw.connect(_write)


func _process(_dt: float) -> void:
	if _words.size != size:
		_put()
	var t := frozen if frozen >= 0 else fmod(Time.get_ticks_msec() / 1000.0, 600)
	for c: Control in [_fire, _plate]:
		var m := c.material as ShaderMaterial
		m.set_shader_parameter("t", t)
		m.set_shader_parameter("press", 1.0 if is_pressed() else 0.0)
	_plate.scale = Vector2.ONE * (0.96 if is_pressed() else 1.0)
	_words.queue_redraw()


func _put() -> void:
	var l: Array = LOOKS[look]
	var wide: float = l[1]
	var s := Vector2(wide, wide / _plate.texture.get_size().aspect())
	_plate.size = s
	_plate.position = Vector2(size.x / 2 - s.x / 2, size.y + 1 - s.y) # it stands on the lower edge
	_plate.pivot_offset = s / 2
	var room := Vector2(s.x + 60, s.y + 76)
	_fire.size = room
	_fire.position = _plate.position + s / 2 - room / 2 - Vector2(0, 2)
	(_fire.material as ShaderMaterial).set_shader_parameter("aspect", room.aspect())
	(_fire.material as ShaderMaterial).set_shader_parameter("plate", Vector2((s.x - 16) / room.x, (s.y - 22) / room.y))
	_words.size = size


func _write() -> void:
	var l: Array = LOOKS[look]
	var c: Vector2 = _plate.position + _plate.size * l[2]
	var word := Words.of("전투")
	var px := Style.fit(word, 24 if note != "" else 29, l[3].x - (26 if shut else 0), Goth.SERIF)
	var mid := c + Vector2(0, -9 if shut else 0 if note == "" else -7)
	var gap := px * 0.3 if word.length() == 2 else 0.0 # two letters stand apart
	if shut:
		mid.x += 12
		Style.icon(_words, "lock", mid - Vector2((Style.wide(word, px, Goth.SERIF) + gap) / 2 + 14, 0), 19, Color("fff6d8"))
	if gap == 0:
		Goth.serif(_words, word, mid, px, Color("fff6d8"))
	else:
		var x := -(Style.wide(word, px, Goth.SERIF) + gap) / 2
		for letter in word:
			Goth.serif(_words, letter, mid + Vector2(x, 0), px, Color("fff6d8"), 0)
			x += Style.wide(letter, px, Goth.SERIF) + gap
	if note != "":
		Style.write(_words, note, c + Vector2(0, 11), Style.fit(note, 9, l[3].x, Style.TEXT), Color("ffe2b4"), 0.5, 0.6, Style.TEXT)
	if shut and wish:
		var small := Style.fit(wish, 14, size.x - 24)
		var wide := Style.wide(wish, small) + 24
		var r := Rect2((size.x - wide) / 2, size.y - 20, wide, 25)
		_words.draw_style_box(Style.box(Color("120c06", 0.94), 9, Goth.GILT, 1), r)
		Style.write(_words, wish, r.get_center(), small, Goth.LIGHT)
