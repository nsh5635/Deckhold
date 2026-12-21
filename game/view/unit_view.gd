extends Node2D
## Draws one sim unit: feet-anchored sprite (node origin = feet, the parent
## Y-sorts by it), clip picked by unit_anim.gd from sim state, team facing
## (team 0 "ne", team 1 "sw") mirrored when the unit heads the other way,
## fx overlay (spin swirl, fall stars), dithered shadow, HP bar, hit feel,
## dust on landing, death clip then blink. Reads its sim entity only.

const Layout = preload("layout.gd")
const C = preload("view_colors.gd")
const HpBar = preload("hp_bar.gd")
const HitFeel = preload("hit_feel.gd")
const UnitAnim = preload("unit_anim.gd")
const Dither = preload("art/dither.gd")
const SpriteProvider = preload("art/sprite_provider.gd")

const HP_BAR_Y := -54
const BODY_Y := -20
const DEATH_LINGER_TICKS := 12 # last death frame held, then blinks
const DEATH_BLINKS := 4 # off/on pairs of 2 ticks each
const LAND_FRAMES := {"fall": 3, "knockback": 5} # frame where the body hits the ground
const STAR_FRAMES := [5, 6, 7] # fall fx frames looped while the unit stays down
const STAR_TICKS := 3
const TURN_PX := 0.5 # sideways motion per tick that turns the sprite

var entity # sim entity, read-only
var provider
var on_landed: Callable # func(feet: Vector2) — dust puff
var _facing := "ne"
var _heading_left := false
var _sprite := Sprite2D.new()
var _fx := Sprite2D.new()
var _shadow := Sprite2D.new()
var _hp := HpBar.new()
var _feel := HitFeel.new()
var _flash_mat: Material
var _ghost: Texture2D
var _prev := Vector2.ZERO
var _cur := Vector2.ZERO
var _max_hp := 1
var _death_tick := -1
var _hit_tick := -1
var _last_pose := {}
var _last_frame := -1
var _clip


func setup(e, p_provider, shadow_tex: Texture2D, flash_mat: Material) -> void:
	entity = e
	provider = p_provider
	_flash_mat = flash_mat
	_max_hp = maxi(1, e.def.get("hp", e.hp))
	_cur = Layout.fx_to_screen(e.pos)
	_prev = _cur
	_facing = SpriteProvider.TEAM_FACING[e.team]
	_heading_left = e.pos.x * 2 > Layout.cols * Layout.TILE_FX # start facing the middle
	_shadow.texture = shadow_tex
	_shadow.centered = false
	_shadow.position = Vector2(-shadow_tex.get_width() / 2, -shadow_tex.get_height() / 2 - 1)
	_shadow.z_index = -1
	add_child(_shadow)
	for s in [_sprite, _fx]:
		s.centered = false
		add_child(s)
	var idle = _clip_for("idle", {})
	_ghost = Dither.checker(idle.frames[0])
	_hp.setup(16, C.TEAM[e.team], false)
	_hp.position = Vector2(0, HP_BAR_Y)
	_hp.z_index = 5
	add_child(_hp)
	position = Layout.snap(_cur)


## After every sim tick while the unit is alive.
func on_tick() -> void:
	_prev = _cur
	_cur = Layout.fx_to_screen(entity.pos)
	var dx := _cur.x - _prev.x
	if entity.phase == 0 and entity.status == 0 and absf(dx) >= TURN_PX:
		_heading_left = dx < 0.0
	_hp.set_ratio(float(entity.hp) / _max_hp)


func on_attack_start(_tick: int, target_screen: Vector2) -> void:
	if absf(target_screen.x - _cur.x) >= 2.0:
		_heading_left = target_screen.x < _cur.x


func on_attack_cancel() -> void:
	pass # the sim state already says what to show


func on_hit_dealt() -> void:
	_feel.hit_stop()


func on_hit_taken(from_screen: Vector2, hp_left: int, tick: int) -> void:
	_feel.got_hit(_cur - from_screen)
	_hp.set_ratio(float(hp_left) / _max_hp)
	_hit_tick = tick


func on_death(tick: int) -> void:
	_death_tick = tick
	_hp.visible = false


func current_texture() -> Texture2D:
	return _sprite.texture


## {"name", "t", "frame", "clip"} of what is on screen (tests).
func current_pose() -> Dictionary:
	var p := _last_pose.duplicate()
	p["frame"] = _last_frame
	p["clip"] = _clip
	return p


func body_center() -> Vector2:
	return position + Vector2(0, BODY_Y)


func feet_screen() -> Vector2:
	return _cur


func flipped() -> bool:
	return _heading_left == (_facing == "ne")


## One display frame. Returns false when the view should be removed.
func frame_update(last_tick: int, alpha: float) -> bool:
	if _feel.frozen() and not _feel.refresh_pending:
		_end_frame()
		return true
	_feel.refresh_pending = false
	if _death_tick >= 0:
		return _death_frame(last_tick)
	var a := 1.0 if UnitAnim.steps(entity) else alpha
	position = Layout.snap(_prev.lerp(_cur, a)) + _feel.knock_offset()
	var p: Dictionary = UnitAnim.pose(entity, last_tick)
	if p["kind"] == "idle" and _hit_tick >= 0:
		var hit = _clip_for("hit", {})
		if last_tick - _hit_tick < hit.total_ticks():
			p = {"name": "hit", "t": last_tick - _hit_tick, "spec": {}, "kind": "hit"}
	_show(p)
	if p["kind"] == "deploy":
		_sprite.texture = _ghost
		_fx.texture = null
	_end_frame()
	return true


func _show(p: Dictionary) -> void:
	_clip = _clip_for(p["name"], p["spec"])
	var t: int = p["t"]
	var f: int = _clip.frame_at(t)
	_sprite.texture = _clip.frames[mini(f, _clip.frames.size() - 1)]
	_sprite.offset = _clip.offset
	_fx.offset = _clip.offset
	_fx.texture = _clip.fx_at_frame(f)
	if p["name"] == "fall" and t >= _clip.total_ticks() and _clip.fx.size() > STAR_FRAMES.back():
		var k: int = ((t - _clip.total_ticks()) / STAR_TICKS) % STAR_FRAMES.size()
		_fx.texture = _clip.fx[STAR_FRAMES[k]] # stars keep circling while down
	var land: int = LAND_FRAMES.get(p["name"], -1)
	if land >= 0 and on_landed.is_valid() and _last_pose.get("name") == p["name"] \
			and _last_frame < land and f >= land:
		on_landed.call(_cur)
	_last_pose = p
	_last_frame = f


func _death_frame(last_tick: int) -> bool:
	var t := last_tick - _death_tick
	var c = _clip_for("death", {})
	var end: int = c.total_ticks() + DEATH_LINGER_TICKS
	if t < end:
		_show({"name": "death", "t": t, "spec": {}, "kind": "death"})
		_end_frame()
		return true
	var blink := (t - end) / 2
	visible = blink % 2 == 1
	_shadow.visible = false
	_end_frame()
	return blink < DEATH_BLINKS * 2


func _clip_for(name: String, spec: Dictionary):
	return provider.clip(entity.card_id, entity.team, _facing, name, flipped(), spec)


func _end_frame() -> void:
	_sprite.material = _flash_mat if _feel.flashing() else null
	_feel.advance()
