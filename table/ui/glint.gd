class_name Glint
extends ColorRect
## Light that runs over a card of a high grade: weak over the violet ones, strong over the golden ones.
## Lies over the card's picture and asks for no redrawing.

const SHADER := preload("res://ui/glint.gdshader")
const STRONG: Array[float] = [0.0, 0.0, 0.34, 0.75]
const LIGHT: Array[Color] = [Color.WHITE, Color.WHITE, Color("e9c2ff"), Color("fff0b8")]


## null for a card that does not shine
static func of(card: String, room: Vector2) -> Glint:
	var g := Packs.grade_of(card)
	if STRONG[g] <= 0:
		return null
	var glint := Glint.new()
	glint.mouse_filter = MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("strong", STRONG[g])
	m.set_shader_parameter("light", LIGHT[g])
	m.set_shader_parameter("start", card.hash() % 420 / 100.0) # not all at once
	glint.material = m
	glint.fit(Rect2(Vector2.ZERO, room))
	return glint


func fit(r: Rect2) -> void:
	position = r.position
	size = r.size
	var m := material as ShaderMaterial
	m.set_shader_parameter("room", r.size)
	m.set_shader_parameter("corner", r.size.x * 0.06)
