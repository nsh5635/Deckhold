class_name FrameCount
extends Control
## Only in the trial version: how many pictures a second the phone draws during a match, the fewest of this match, and how far
## the game has lowered its picture by itself to keep up. Taken from the clock, not from the time that the match is told.

const WARM := 2 ## seconds at the beginning of a match that do not count for the fewest
const LOW := 30
const GOOD := 50

static var lowered := 0 ## steps the picture was lowered (main.gd), of so many
static var steps := 1
var now := 0
var least := 0
var _me: Profile
var _from := 0 ## microseconds
var _drawn := 0
var _seconds := 0


func _init(me: Profile) -> void:
	_me = me
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


## A new match
func fresh() -> void:
	now = 0
	least = 0
	_seconds = 0
	_from = 0


func _process(_dt: float) -> void:
	visible = Trial.on and _me.frames
	if visible:
		count(Time.get_ticks_usec())


func count(at: int) -> void:
	if not _from or at - _from > 3000000: # the first picture, or the game was paused
		_from = at
		_drawn = 0
		return
	_drawn += 1
	if at - _from < 1000000:
		return
	now = roundi(_drawn * 1000000.0 / (at - _from))
	_seconds += 1
	if _seconds > WARM:
		least = mini(least, now) if least else now
	_from = at
	_drawn = 0
	queue_redraw()


func _draw() -> void:
	if not now:
		return
	var at := Vector2(14 + ScreenFit.side, 103)
	var text := Words.of("프레임 %d") % now
	Style.write(self, text, at, 15, Style.MINT if now >= GOOD else Style.GOLD if now >= LOW else Style.CORAL, 0, 1)
	if least:
		Style.write(self, Words.of("최저 %d") % least, at + Vector2(Style.wide(text, 15) + 10, 0), 15, Style.CREAM, 0, 1)
	if lowered:
		Style.write(self, Words.of("화질 자동 낮춤 %d/%d") % [lowered, steps], at + Vector2(0, 19), 12, Style.SAND, 0, 1)
