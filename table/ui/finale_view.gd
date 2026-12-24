class_name FinaleView
extends Control
## The words over the last scene: a great title, how it was decided, and the two ways on.

const TITLES: Array[String] = ["승리", "패배", "무승부"]
const PX := 104
const TOP := 176.0 ## the foot of the letters
var _fight: FightView
var _shade := ColorRect.new() ## colours the scene
var _words := Control.new()
var _metal := ShaderMaterial.new()
var _fill := Control.new()
var _buttons := VBoxContainer.new()
var _again: Button
var _t: float ## seconds since the winners came
var _title: String
var _how: String
var _small: String


func _init(fight: FightView, again: Callable, menu: Callable) -> void:
	_fight = fight
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	_shade.set_anchors_preset(PRESET_FULL_RECT)
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	var dye := CanvasItemMaterial.new()
	dye.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_shade.material = dye
	add_child(_shade)
	_words.set_anchors_preset(PRESET_FULL_RECT)
	_words.mouse_filter = MOUSE_FILTER_IGNORE
	_words.draw.connect(_draw_words)
	add_child(_words)
	_metal.shader = preload("res://shaders/title.gdshader")
	_metal.set_shader_parameter("tall", float(PX))
	_fill.material = _metal
	_fill.mouse_filter = MOUSE_FILTER_IGNORE
	_fill.draw.connect(func() -> void:
		_fill.draw_string(Style.BOLD, Vector2(0, PX * 0.86), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, PX))
	add_child(_fill)
	_buttons.add_theme_constant_override("separation", 10)
	_again = Style.button("다시 하기", again, 18, 56, Style.JADE)
	_buttons.add_child(_again)
	_buttons.add_child(Style.button("상대 바꾸기", menu, 15, 48))
	add_child(_buttons)


## Called while the last blow still falls
func open() -> void:
	var g := _fight.game
	_title = TITLES[g.winner]
	_again.text = "다시 도전" if g.winner == 1 else "한 판 더"
	var lands := "땅 %d 대 %d" % [g.count(0), g.count(1)]
	match g.why:
		"deck":
			_how = ["상대 성을 무너뜨렸습니다", "우리 성이 무너졌습니다", "두 성이 함께 무너졌습니다"][g.winner]
		"lands":
			_how = "연장 끝에 " + lands if g.extra else "2분 종료, " + lands
		_:
			_how = "땅이 같아 성 체력으로 정했습니다" if g.winner < 2 else "땅도 성 체력도 같습니다"
	_small = "%s   성 체력 %d 대 %d   시간 %s" % [lands, TopBar.points(g.decks[0]), TopBar.points(g.decks[1]), TopBar.clock(g.tick)]
	_metal.set_shader_parameter("high", [Color("fff6c8"), Color("f0e4ea"), Color("f6f0e0")][g.winner])
	_metal.set_shader_parameter("low", [Color("f0a01e"), Color("8a5a72"), Color("a08c68")][g.winner])
	_t = -1
	visible = true
	run()


func close() -> void:
	visible = false


func run() -> void:
	if not visible or not _fight.finale:
		return
	_t = _fight.finale.t - Finale.TURN
	var won := _fight.game.winner == 0
	var dark := smoothstep(0, 0.4, _t) # after the change of the picture
	_shade.color = Color.WHITE.lerp(Color("fff0d8") if won else Color("9aa2c8"), dark)
	_buttons.visible = _t > 1.1
	_buttons.size = Vector2(minf(340, size.x - 60), 0)
	var rise := 1 - pow(1 - clampf((_t - 1.1) / 0.45, 0, 1), 3)
	_buttons.position = Vector2((size.x - _buttons.size.x) / 2, size.y - 170 + (1 - rise) * 190)
	var w := Style.BOLD.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x
	var k := clampf((_t - 0.15) / 0.34, 0, 1)
	var big := lerpf(2.6, 1.0, 1 - pow(1 - k, 3)) if won else 1.0 # strikes like a stamp; a lost one sinks down
	var drop := 0.0 if won else -170 * pow(1 - k, 2)
	var shake := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 7 * maxf(0, 1 - absf(_t - 0.52) / 0.16)
	_fill.visible = k > 0
	_fill.modulate.a = k
	_fill.scale = Vector2.ONE * big
	_fill.position = Vector2(size.x / 2 - w * big / 2, TOP - PX * 0.86 * (0.6 + 0.4 * big) + drop) + shake
	_metal.set_shader_parameter("gleam", fmod(maxf(0, _t - 0.7) * 260, 900.0) - 60 if _t > 0.7 else -200.0)
	_fill.queue_redraw()
	_words.queue_redraw()


func _draw_words() -> void:
	var won := _fight.game.winner == 0
	var c := Vector2(size.x / 2, TOP - 36)
	if _t > 0.3:
		_draw_light(c, won, smoothstep(0.3, 0.9, _t))
	if _fill.visible: # the rim of the letters
		_words.draw_set_transform(_fill.position, 0, _fill.scale)
		var at := Vector2(0, PX * 0.86)
		_words.draw_string_outline(Style.BOLD, at + Vector2(0, 6), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, PX, 26, Color(0.05, 0.01, 0.06, 0.55 * _fill.modulate.a))
		_words.draw_string_outline(Style.BOLD, at, _title, HORIZONTAL_ALIGNMENT_LEFT, -1, PX, 22, Color(Color("4a1c06") if won else Color("1c1226"), _fill.modulate.a))
		_words.draw_string_outline(Style.BOLD, at, _title, HORIZONTAL_ALIGNMENT_LEFT, -1, PX, 9, Color(Color("ffdf8a") if won else Color("5c4a6a"), _fill.modulate.a))
		_words.draw_set_transform(Vector2.ZERO)
	var open_ := 1 - pow(1 - clampf((_t - 0.6) / 0.35, 0, 1), 3)
	if open_ > 0:
		_draw_ribbon(open_, won)
	var cover := smoothstep(-0.28, -0.04, _t) * smoothstep(0.45, 0.02, _t) # the picture changes behind it
	if cover > 0:
		_words.draw_rect(Rect2(Vector2.ZERO, size), Color(Color("fff4d4") if won else Color("0a0610"), cover))


func _draw_light(c: Vector2, won: bool, k: float) -> void:
	if not won: # a dark cloud behind the words
		_words.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, 300), Vector2(0, 300)]),
			PackedColorArray([Color(0.04, 0.02, 0.08, 0.85 * k), Color(0.04, 0.02, 0.08, 0.85 * k), Color(0.04, 0.02, 0.08, 0), Color(0.04, 0.02, 0.08, 0)]))
		return
	for i in 14: # rays that turn slowly
		var a := i * TAU / 14 + _t * 0.22
		var wide := 0.10 + 0.05 * (i % 2)
		var far := (330.0 if i % 2 else 260.0) * k
		_words.draw_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - wide) * far, c + Vector2.from_angle(a + wide) * far]),
			PackedColorArray([Color(1, 0.86, 0.45, 0.5 * k), Color(1, 0.8, 0.35, 0), Color(1, 0.8, 0.35, 0)]))


func _draw_ribbon(k: float, won: bool) -> void:
	var y := TOP + 24
	var half := (size.x / 2 - 40) * k
	var mid := size.x / 2
	var color := Color("1c7a5e") if won else Color("5a2436") if _fight.game.winner == 1 else Color("4a4058")
	for s: float in [-1, 1]:
		var x := mid + s * half
		_words.draw_colored_polygon(PackedVector2Array([Vector2(x - s * 14, y + 10), Vector2(x + s * 26, y + 10), Vector2(x + s * 14, y + 28), Vector2(x + s * 26, y + 46), Vector2(x - s * 14, y + 46)]), color.darkened(0.45))
	_words.draw_rect(Rect2(mid - half, y, half * 2, 38), color)
	for dy: float in [3.5, 34.5]:
		_words.draw_line(Vector2(mid - half, y + dy), Vector2(mid + half, y + dy), Color("f0cd76"), 1.4, true)
	if k > 0.8:
		_line(_how, 19, y + 26, Color("fff6dd"))
		_line(_small, 13, y + 64, Color("f6e6c0"))


func _line(text: String, px: int, y: float, color: Color) -> void:
	var w := Style.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while w > size.x - 100 and px > 10:
		px -= 1
		w = Style.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := Vector2((size.x - w) / 2, y)
	_words.draw_string_outline(Style.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.55))
	_words.draw_string(Style.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
