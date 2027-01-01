extends Node
## The same table, now and as in the photo, to feel on a phone: look, closeness, speed
const LANDS := ["desert", "graveyard", "lava", "crystal", "storm"]
var _main: Node
var _look := preload("res://trial/look.gd").new()
var _words := Label.new()
var _real := true
var _near := false
var _lens := true
var _gone := 0.0
var _frames := 0
var _spread := 0.0
var _rows: Array[Button] = []

func _ready() -> void:
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(_main)
	while not _main.hud or not is_instance_valid(_main.hud) or _main.get_node_or_null("Wait"):
		await get_tree().process_frame
	_main.set_process(false)
	_main.hud.me.lessons = 99
	_main.hud.choice.foe = Foe.of_table(_main.fight.rules.tables[0])
	_main.hud.choice.deck = "own"
	_main.hud.begin()
	_main.hud.set_process(false)
	_main.hud.process_mode = PROCESS_MODE_DISABLED
	_main.hud.visible = false
	AudioServer.set_bus_mute(0, true)
	var g: MatchSim = _main.fight.game
	for n in range(1, 6):
		g.lands[n] = Land.new(n, LANDS[n - 1], 0 if n < 3 else 1 if n > 3 else -1)
	_main.fight._lands.arrange(g.lands, true)
	_main.fight._cast([["bones", "mace_knight", "elf_blade"]])
	_main.fight.run(0.05)
	_fill()
	_main.fight.run(0.05)
	_bar()
	_look.apply(_main)
	Engine.max_fps = 0
	_ready_now = true

var _ready_now := false

func _fill() -> void:
	var g: MatchSim = _main.fight.game
	for n in [1, 2, 3, 5]:
		var place: Rules.Place = g.rules.places[n]
		if g.units.filter(func(u: Body) -> bool: return u.at == n and u.hp > 0).size() < 2:
			for i in 2:
				g._add(i, ["mace_knight", "elf_blade", "bones"][(n + i) % 3], n, place.x - 30 + i * 60, place.y + 20 - 20 * i)

func _process(dt: float) -> void:
	if not _ready_now:
		return
	var g: MatchSim = _main.fight.game
	g.tick = mini(g.tick, 400)
	_main.fight.run(minf(dt, 0.1))
	_look.keep(_main)
	for b: Variant in _main.fight._lands._beds: # only the table is to be judged
		if b:
			b.sign_.visible = false
	_gone += dt
	_frames += 1
	_spread += dt
	if _spread > 3:
		_spread = 0
		_fill()
	if _near:
		_main.fight.camera.look_at_from_position(Vector3(0.9, 2.6, 5.4), Vector3(0.1, 0.25, 0.9))
	if _gone > 1:
		_words.text = "%s  1초에 %d장" % ["실사 탁자" if _real else "지금 탁자", roundi(_frames / _gone)]
		_gone = 0
		_frames = 0

func _bar() -> void:
	var top := CanvasLayer.new()
	top.layer = 120
	add_child(top)
	_words.position = Vector2(16, 50)
	_words.add_theme_font_size_override("font_size", 22)
	_words.add_theme_color_override("font_outline_color", Color.BLACK)
	_words.add_theme_constant_override("outline_size", 8)
	_words.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	top.add_child(_words)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_top = -96
	row.offset_bottom = -30
	row.offset_left = 10
	row.offset_right = -10
	top.add_child(row)
	for t: Array in [["지금 탁자로", _swap], ["가까이 보기", _come], ["흐림 끄기", _blur]]:
		var b := Button.new()
		b.text = t[0]
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(t[1])
		row.add_child(b)
		_rows.append(b)

func _swap() -> void:
	_real = not _real
	_look.turn(_real, _lens)
	_rows[0].text = "지금 탁자로" if _real else "실사 탁자로"
	_gone = 0
	_frames = 0

func _come() -> void:
	_near = not _near
	_rows[1].text = "전체 보기" if _near else "가까이 보기"

func _blur() -> void:
	_lens = not _lens
	_look.turn(_real, _lens)
	_rows[2].text = "흐림 끄기" if _lens else "흐림 켜기"
