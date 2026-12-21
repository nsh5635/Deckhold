extends RefCounted
## Read-only access to master68 (game/data/palette/master68.hex) for the view:
## membership checks, nearest colour, and greyed colours for dimmed card art.

const HEX_PATH := "res://game/data/palette/master68.hex"

static var _colors: Array[Color] = []
static var _keys: Dictionary = {} # "rrggbb" -> true


static func colors() -> Array[Color]:
	if _colors.is_empty():
		var text := FileAccess.get_file_as_string(HEX_PATH)
		for line in text.split("\n"):
			var hex := line.strip_edges().split("#")[0].strip_edges()
			if hex.length() == 6:
				_colors.append(Color(hex))
				_keys[hex.to_lower()] = true
	return _colors


static func has(c: Color) -> bool:
	colors()
	return _keys.has(c.to_html(false).to_lower())


## Palette colour nearest to `c` (plain RGB distance), excluding fx 64-67.
static func nearest(c: Color) -> Color:
	var best := Color.BLACK
	var best_d := INF
	var pal := colors()
	for i in mini(64, pal.size()):
		var p: Color = pal[i]
		var d := (p.r - c.r) ** 2 + (p.g - c.g) ** 2 + (p.b - c.b) ** 2
		if d < best_d:
			best_d = d
			best = p
	return best


## Greyed-out stand-in for `c` (unaffordable cards): a dark palette grey
## picked by brightness, so the picture stays readable but clearly "off".
const DIM_RAMP := ["1e1c24", "3c3c46", "504c51", "5e626b", "787882"] # 51, 50, 20, 18, 52


static func dimmed(c: Color) -> Color:
	var lum := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
	var i := clampi(int(lum * DIM_RAMP.size() * 1.1), 0, DIM_RAMP.size() - 1)
	return Color(DIM_RAMP[i])
