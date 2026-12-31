class_name ScreenFit
extends RefCounted
## Fits the game to any screen: phones long and short, folded and unfolded, tablets, windows. A page is always at least
## LEAST points large and gets all that is left, so nothing is cut off and nothing stays empty.

const LEAST := Vector2(440, 860)
const SIZES: Array[float] = [1.14, 1.0, 0.94] ## small, as made, large: how many points the screen has
const NAMES: Array[String] = ["작게", "보통", "크게"]
const WIDE := 620.0 ## words and buttons do not run further apart than this
static var wide := false ## the match lies on its side; every page stands upright
static var side := 0.0 ## what a camera takes away at the left edge of a wide match
static var top := 58.0 ## how far below the upper edge the first line begins
static var cut := 0.0 ## what a camera takes away there


static func fit(w: Window, bigness: int) -> void:
	var least := LEAST * SIZES[clampi(bigness, 0, 2)]
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	if wide and not turned(w):
		least = Vector2(least.y, least.x)
	w.content_scale_size = Vector2i(least.round())
	var k := dots(w)
	var edge := DisplayServer.get_display_safe_area().position / k if OS.has_feature("mobile") else Vector2.ZERO
	side = (edge.y if turned(w) else edge.x) if wide else 0.0
	cut = 0.0 if wide else edge.y
	top = maxf(cut + 8, 58.0 if w.size.x < w.size.y * 0.5 else 20.0)


## Whether a wide match has to be drawn turned: the screen itself stands upright
static func turned(w: Window) -> bool:
	return wide and w.size.x < w.size.y


## Dots of the screen for one point
static func dots(w: Window) -> float:
	return minf(w.size.x / float(w.content_scale_size.x), w.size.y / float(w.content_scale_size.y))


## The column for words and buttons in the middle of a page: left edge and width
static func column(wide: float, edge: float = 0) -> Vector2:
	var all := minf(wide, WIDE) - edge * 2
	return Vector2((wide - all) / 2, all)
