class_name StartView
extends ScrollContainer
## The first page: the name over the painted table, the game in three pictures, the deck and whom to fight.

signal chosen(table: int)
signal watched

const EDGE := 20
const HEAD_LOW := 282.0
const LEVELS: Array[String] = ["쉬움", "보통", "어려움"]
const WAYS: Array[String] = ["내 덱 8장", "랜덤 덱 8장+1"]
const TELLS: Array[String] = ["내가 정한 덱으로 싸웁니다", "이번 판에만 쓰는 강한 카드를 한 장 더 받습니다"]
const FACES := {"goblin": "goblin_warrior", "elf": "elf_blade", "dark": "vampire", "human": "swordsman"}
const HEAD := preload("res://art/ui/head.jpg")

var chance := false ## plays with a deck of chance
var _column := VBoxContainer.new()
var _switch: Button
var _tell := Style.label("", 13, Style.SOFT, Style.TEXT)
var _slide: float ## where the white half of the switch is


func _init(rules: Rules) -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	vertical_scroll_mode = SCROLL_MODE_SHOW_NEVER
	mouse_filter = MOUSE_FILTER_STOP
	_column.size_flags_horizontal = SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", 0)
	add_child(_column)
	var head := Control.new()
	head.custom_minimum_size.y = HEAD_LOW
	var fit := func() -> void: # what is left of a tall screen goes to the picture
		head.custom_minimum_size.y = clampf(size.y - _column.get_combined_minimum_size().y + head.custom_minimum_size.y, HEAD_LOW, 370)
	resized.connect(fit)
	visibility_changed.connect(fit)
	head.mouse_filter = MOUSE_FILTER_IGNORE
	head.draw.connect(_paint_head.bind(head))
	_column.add_child(head)
	_put(StepsView.new())
	_gap(14)
	var facts := HelpView.new()
	facts.custom_minimum_size.y = 24
	facts.tell("", [["clock", "2분 승부", HelpView.BLUE], ["flag", "땅이 많으면 승리", HelpView.GOLD], ["land", "땅마다 마나 +15%", HelpView.GREEN]])
	_put(facts)
	_gap(14)
	_switch = Style.bare(_turn)
	_switch.custom_minimum_size.y = 52
	_switch.draw.connect(_paint_switch)
	_put(_switch)
	_gap(7)
	_tell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_put(_tell)
	_gap(8)
	for i in rules.tables.size():
		var t: Dictionary = rules.tables[i]
		var b := Style.bare(func() -> void: chosen.emit(i))
		b.custom_minimum_size.y = 78
		b.draw.connect(_paint_foe.bind(b, i, t["name"], rules.tribes[t["ai"]["foe"]], CardFaces.portrait(FACES[t["ai"]["foe"]])))
		_put(b)
	var w := Style.bare(func() -> void: watched.emit())
	w.custom_minimum_size.y = 58
	w.draw.connect(func() -> void:
		var text := "컴퓨터끼리 싸우는 것 보기"
		var x := w.size.x / 2 - Style.wide(text, 14, Style.TEXT) / 2
		w.draw_rect(Rect2(0, 0, w.size.x, 1), Style.FAINT)
		Style.icon(w, "eye", Vector2(x - 6, 30), 19, Style.SOFT)
		Style.write(w, text, Vector2(x + 12, 30), 14, Style.SOFT, 0, 0, Style.TEXT))
	_put(w)
	_say()


func _put(c: Control) -> void:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", EDGE)
	m.add_theme_constant_override("margin_right", EDGE)
	m.mouse_filter = MOUSE_FILTER_IGNORE
	if c is Button:
		c.mouse_filter = MOUSE_FILTER_PASS # so that a finger can also scroll the page there
	m.add_child(c)
	_column.add_child(m)


func _gap(high: int) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = high
	c.mouse_filter = MOUSE_FILTER_IGNORE
	_column.add_child(c)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Style.DEEP)


func _process(dt: float) -> void:
	var to := 1.0 if chance else 0.0
	if is_visible_in_tree() and _slide != to:
		_slide = move_toward(_slide, to, dt * 6)
		_switch.queue_redraw()


func _turn() -> void:
	chance = _switch.get_local_mouse_position().x > _switch.size.x / 2
	_say()


func _say() -> void:
	_tell.text = TELLS[1 if chance else 0]


func _paint_head(c: Control) -> void:
	var s := HEAD.get_size()
	var wide := maxf(c.size.x * 1.18, 520)
	c.draw_texture_rect_region(HEAD, Rect2(Vector2.ZERO, c.size), Rect2(Vector2((wide - c.size.x) / 2, 4) * s.x / wide, c.size * s.x / wide))
	Style.fade(c, Rect2(0, 0, c.size.x, 90), Color(Style.DEEP, 0.45), Color(Style.DEEP, 0))
	Style.fade(c, Rect2(0, 90, c.size.x, c.size.y - 90), Color(Style.DEEP, 0), Style.DEEP)
	_spread(c, "DECKHOLD", c.size.y - 79, 51, 3, Style.INK)
	_spread(c, "THE CARD TABLE", c.size.y - 39, 13, 6, Style.SOFT)


## Letters with air between them
func _spread(c: Control, text: String, y: float, px: int, air: float, color: Color) -> void:
	var wide := -air
	for l in text:
		wide += Style.wide(l, px) + air
	var x := (c.size.x - wide) / 2
	for pass_ in 2: # every shadow lies below every letter
		var at := x
		for l in text:
			if pass_:
				Style.write(c, l, Vector2(at, y), px, color, 0)
			else:
				c.draw_string_outline(Style.BOLD, Vector2(at, y + px * 0.36 + 2), l, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 14, Color(Style.DEEP, 0.16))
			at += Style.wide(l, px) + air


func _paint_switch() -> void:
	var r := Rect2(Vector2.ZERO, _switch.size)
	_switch.draw_style_box(Style.box(Color(1, 1, 1, 0.09), 15), r)
	var half := r.size.x / 2 - 4
	var k := smoothstep(0, 1, _slide)
	_switch.draw_style_box(Style.box(Style.INK, 11), Rect2(4 + half * k, 4, half, r.size.y - 8))
	for i in 2:
		var on := k if i else 1 - k
		Style.write(_switch, WAYS[i], Vector2(4 + half * (i + 0.5), r.size.y / 2), 16, Style.SOFT.lerp(Style.DEEP, on))


func _paint_foe(b: Button, i: int, land: String, people: String, face: Texture2D) -> void:
	var mid := b.size.y / 2
	if b.is_pressed():
		b.draw_style_box(Style.box(Color(1, 1, 1, 0.08), 14), Rect2(-8, 3, b.size.x + 16, b.size.y - 6))
	b.draw_rect(Rect2(0, 0, b.size.x, 1), Style.FAINT)
	if face:
		Style.picture(b, face, Rect2(0, mid - 29, 58, 58), 29, Color.WHITE, 1.25, Vector2(0.5, 0.05))
	Style.write(b, land, Vector2(74, mid - 10), 19, Style.INK, 0)
	Style.write(b, people, Vector2(74, mid + 13), 14, Style.SOFT, 0, 0, Style.TEXT)
	var x := b.size.x - 20
	Style.icon(b, "fast", Vector2(x + 8, mid), 18, Color(1, 1, 1, 0.4))
	Style.write(b, LEVELS[i], Vector2(x - 8, mid), 15, Color(1, 1, 1, 0.86), 1, 0, Style.TEXT)
	x -= 8 + Style.wide(LEVELS[i], 15, Style.TEXT) + 12
	for n in 3:
		b.draw_circle(Vector2(x - n * 11, mid), 3.4, Style.SKY if 2 - n <= i else Style.FAINT, true, -1, true)
