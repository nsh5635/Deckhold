class_name DustBox
extends Control
## In the collection: how much dust there is, and the button that draws one card for it, with the odds beside it.

signal drawn(card: String)
signal shut

const TINT := Color("d9a8ff")
var take := GoldButton.new("한 장 뽑기", "", _take)
var _dust: Dust
var _packs: Packs
var _me: Profile
var _dice := RandomNumberGenerator.new()


func _init(dust: Dust, packs: Packs, me: Profile) -> void:
	_dust = dust
	_packs = packs
	_me = me
	_dice.randomize()
	custom_minimum_size.y = 104
	mouse_filter = MOUSE_FILTER_PASS
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var sign := Control.new() # above the gold: its picture instead of its name
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.set_anchors_preset(Control.PRESET_FULL_RECT)
	sign.draw.connect(func() -> void:
		var c := Vector2(sign.size.x / 2 - Style.wide(take.note, 14) / 2 - 15, sign.size.y / 2 + 11)
		sign.draw_circle(c, 10, Color("2a1540"), true, -1, true)
		heap(sign, c + Vector2(0, -1), 7))
	take.add_child(sign)
	take.mouse_filter = MOUSE_FILTER_PASS
	add_child(take)
	resized.connect(_place)
	me.changed.connect(_place)


func _place() -> void:
	Page.lay(take, Rect2(size.x - 150, 12, 140, 56))
	take.note = Profile.number(_dust.price)
	take.disabled = _me.dust < _dust.price
	take.modulate = Color(0.6, 0.6, 0.65) if take.disabled else Color.WHITE
	take.queue_redraw()
	queue_redraw()


func _take() -> void:
	if Gate.stage(_me, "craft"): # the collection is only to be looked at
		shut.emit()
		return
	var card := _dust.draw(_me, _dice)
	if card:
		Tally.note("dust_draw", {"card": card})
		drawn.emit(card)


## A heap of glittering dust
static func heap(on: CanvasItem, c: Vector2, r: float) -> void:
	Goth.light(on, c, r * 1.5, 0.55, TINT)
	for i in 34:
		var x := (Sparks.dice(i, 1) + Sparks.dice(i, 2) - 1) * r
		var y := r * 0.55 - Sparks.dice(i, 3) * (r - absf(x)) * 0.95
		Sparks.dot(on, c + Vector2(x, y), r * (0.2 + 0.2 * Sparks.dice(i, 4)), [TINT, Color("ffd98a"), Color("9fd8ff")][i % 3], 0.9)


func _draw() -> void:
	Goth.panel(self, Rect2(Vector2.ZERO, size), 16, Color("33264a"), Color("120c1c"), 0.1)
	heap(self, Vector2(42, 38), 26)
	var n := Profile.number(_me.dust)
	Style.write(self, "페어리 가루", Vector2(82, 20), Style.fit("페어리 가루", 14, size.x - 320), Color("d9cba6"), 0)
	Style.write(self, n, Vector2(82 + Style.wide("페어리 가루", Style.fit("페어리 가루", 14, size.x - 320)) + 8, 20), 18, Style.CREAM, 0)
	for i in 2:
		var line: String = ["남는 카드를 분해하면 모여요", "모아서 새 카드를 뽑으세요"][i]
		Style.write(self, line, Vector2(82, 42 + i * 18), Style.fit(line, 13, size.x - 82 - 158, Style.TEXT), Style.CREAM, 0, 0, Style.TEXT)
	var odds := _packs.odds()
	var tell := " · ".join(range(odds.size()).map(func(i: int) -> String: return "%s %s" % [Words.of(_packs.grades[i]["name"]), OddsSheet.part(odds[i])]))
	Style.write(self, tell, Vector2(size.x / 2, 86), Style.fit(tell, 13, size.x - 24, Style.TEXT), Style.SOFT, 0.5, 0, Style.TEXT)
