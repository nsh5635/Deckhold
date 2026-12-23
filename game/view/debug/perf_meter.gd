extends CanvasLayer
## Frame-rate read-out for device tests (on by itself in the web build, or
## `-- perf` on a PC). Tap it to step through the 3D picture sizes; the
## numbers start again after each step. Shows only; changes no game state.

const PixelFont = preload("../hud/pixel_font.gd")
const SCALES := [1.0, 0.667, 0.5]
const NAMES := ["화질 높음", "화질 중간", "화질 낮음"]
const AREA := Rect2(100, 86, 240, 36) # below the HUD row: the phone's camera cut-out hides anything higher up
const WARM_UP := 1.0 # seconds left out after a start or a change (shader compiles)
const KEEP := 7200 # frames kept: two minutes at 60 Hz
const REFRESH := 0.5

var viewport_3d: Viewport
var _mode := 0
var _frames: Array[float] = []
var _skip := WARM_UP
var _since := 0.0
var _count := 0
var _label: Label
var _last := 0


func setup(p_viewport: Viewport) -> void:
	viewport_3d = p_viewport
	layer = 100
	_label = PixelFont.label("", Color.WHITE, AREA.position)
	_label.size = AREA.size
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)
	_restart()


static func wanted() -> bool:
	return OS.has_feature("web") or "perf" in OS.get_cmdline_user_args()


## Average and slowest-1% frame rate of `frames` (seconds each).
static func summary(frames: Array[float]) -> Dictionary:
	if frames.is_empty():
		return {"average": 0.0, "low": 0.0}
	var sorted := frames.duplicate()
	sorted.sort()
	sorted.reverse()
	var n := maxi(1, sorted.size() / 100)
	var slow := 0.0
	for i in n:
		slow += sorted[i]
	var total := 0.0
	for f in sorted:
		total += f
	return {"average": sorted.size() / total, "low": n / slow}


## Measured with the wall clock: `delta` is smoothed and capped by the engine.
func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var took := (now - _last) / 1e6
	_last = now
	if _skip > 0.0:
		_skip -= minf(took, 0.1)
		return
	_frames.append(took)
	if _frames.size() > KEEP:
		_frames.pop_front()
	_since += took
	_count += 1
	if _since >= REFRESH:
		_show(_count / _since)
		_since = 0.0
		_count = 0


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT and AREA.has_point(event.position):
		_mode = (_mode + 1) % SCALES.size()
		viewport_3d.scaling_3d_scale = SCALES[_mode]
		_restart()
		get_viewport().set_input_as_handled()


func _restart() -> void:
	_frames.clear()
	_skip = WARM_UP
	_since = 0.0
	_count = 0
	_last = Time.get_ticks_usec()
	_label.text = "%s\n재는 중" % NAMES[_mode]


func _show(now: float) -> void:
	var s := summary(_frames)
	_label.text = "%s  지금 %d\n평균 %d  느릴 때 %d" % [NAMES[_mode], roundi(now),
			roundi(s["average"]), roundi(s["low"])]
