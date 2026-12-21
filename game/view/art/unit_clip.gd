extends RefCounted
## One animation clip of one unit / team / facing, ready to draw:
## frames (already mirrored when `flipped`), per-frame tick durations, the
## feet anchor as a sprite offset, optional fx overlay frames.
## frame_at(t) maps "sim ticks since the clip started" to a frame index, so
## the hit frame is on screen exactly on the sim's hit tick.

var name := ""
var source := "" # "art", "alias:<clip>", "procedural"
var frames: Array[Texture2D] = []
var fx: Array[Texture2D] = [] # empty = no overlay
var durations: Array[int] = []
var hit_frames: Array[int] = []
var loop := false
var offset := Vector2.ZERO # node origin (feet) -> frame top-left
var _table: Array[int] = [] # tick -> frame, one cycle


static func make(p_name: String, p_frames: Array[Texture2D], p_durations: Array[int],
		p_loop: bool, anchor: Vector2i, p_hit_frames: Array[int] = []):
	var c = new()
	c.name = p_name
	c.frames = p_frames
	c.durations = p_durations
	c.loop = p_loop
	c.hit_frames = p_hit_frames
	c.offset = Vector2(-anchor.x, -anchor.y)
	for i in p_durations.size():
		for k in p_durations[i]:
			c._table.append(i)
	if c._table.is_empty():
		c._table.append(0)
	return c


## Same clip from an explicit tick -> frame table (procedural fallbacks).
static func from_table(p_name: String, p_frames: Array[Texture2D], table: Array[int],
		p_loop: bool, anchor: Vector2i, p_hit_frames: Array[int] = []):
	var c = make(p_name, p_frames, [], p_loop, anchor, p_hit_frames)
	c._table = table.duplicate()
	if c._table.is_empty():
		c._table.append(0)
	return c


func total_ticks() -> int:
	return _table.size()


## Frame index for `t` ticks since the clip started. Loops wrap; one-shot
## clips hold their last frame.
func frame_at(t: int) -> int:
	var n := _table.size()
	if loop:
		return _table[posmod(t, n)]
	return _table[clampi(t, 0, n - 1)]


func texture_at(t: int) -> Texture2D:
	return frames[mini(frame_at(t), frames.size() - 1)]


## Overlay for frame index `f`, or null.
func fx_at_frame(f: int) -> Texture2D:
	if f < 0 or f >= fx.size():
		return null
	return fx[f]


## First tick on which frame `f` shows (-1 if never).
func first_tick_of(f: int) -> int:
	return _table.find(f)
