extends Node2D
## Draws one sim unit: interpolated feet position, walk/attack frames synced
## to sim attack events, dithered drop shadow, HP bar, hit feel, death
## blinks, and a checkerboard ghost while deploying.
## Reads its sim entity only; never writes to it.
## Node origin = feet. The parent layer Y-sorts by this origin.

const Layout = preload("layout.gd")
const C = preload("view_colors.gd")
const HpBar = preload("hp_bar.gd")
const HitFeel = preload("hit_feel.gd")
const SpriteProvider = preload("art/sprite_provider.gd")
const Entity = preload("res://game/sim/sim_entity.gd")

const WALK_TICKS_PER_FRAME := 2.5 # 8 fps
const RECOVER_TICKS_PER_FRAME := 2.0
const DEATH_BLINK_FRAMES := 6
const DEATH_FRAMES := 24 # off, on, off, on -> removed

var entity # sim entity, read-only
var _frames: Dictionary
var _ghost: Texture2D # checkerboard copy shown while deploying (no alpha)
var _sprite := Sprite2D.new()
var _shadow := Sprite2D.new()
var _hp := HpBar.new()
var _feel := HitFeel.new()
var _flash_mat: Material
var _prev := Vector2.ZERO
var _cur := Vector2.ZERO
var _attack_start := -1
var _windup := 1
var _max_hp := 1
var _death_age := -1
var _face_left := false


func setup(e, frames: Dictionary, feet_offset: Vector2, shadow_tex: Texture2D,
		flash_mat: Material, ghost: Texture2D) -> void:
	entity = e
	_frames = frames
	_ghost = ghost
	_flash_mat = flash_mat
	_max_hp = maxi(1, e.def.get("hp", e.hp))
	_cur = Layout.fx_to_screen(e.pos)
	_prev = _cur
	_face_left = e.team == 1
	_shadow.texture = shadow_tex
	_shadow.centered = false
	_shadow.position = Vector2(-shadow_tex.get_width() / 2, -shadow_tex.get_height() / 2 - 1)
	_shadow.z_index = -1
	add_child(_shadow)
	_sprite.centered = false
	_sprite.offset = feet_offset
	_sprite.texture = frames["walk"][0]
	add_child(_sprite)
	_hp.setup(16, C.TEAM[e.team], false)
	_hp.position = Vector2(0, -42)
	_hp.z_index = 5
	add_child(_hp)
	position = Layout.snap(_cur)


## After every sim tick while the unit is alive.
func on_tick() -> void:
	_prev = _cur
	_cur = Layout.fx_to_screen(entity.pos)
	if _cur.x < _prev.x - 0.01:
		_face_left = true
	elif _cur.x > _prev.x + 0.01:
		_face_left = false
	_hp.set_ratio(float(entity.hp) / _max_hp)


func on_attack_start(tick: int, target_screen: Vector2) -> void:
	_attack_start = tick
	_windup = maxi(1, entity.def["windup_ticks"])
	if absf(target_screen.x - _cur.x) >= 1.0:
		_face_left = target_screen.x < _cur.x


func on_attack_cancel() -> void:
	_attack_start = -1


func on_hit_dealt() -> void:
	_feel.hit_stop()


func on_hit_taken(from_screen: Vector2, hp_left: int) -> void:
	_feel.got_hit(_cur - from_screen)
	_hp.set_ratio(float(hp_left) / _max_hp)


func on_death() -> void:
	_death_age = 0
	_hp.visible = false


## Texture currently shown (tests use it to check attack-frame sync).
func current_texture() -> Texture2D:
	return _sprite.texture


func frames() -> Dictionary:
	return _frames


func body_center() -> Vector2:
	return position + Vector2(0, -14)


func feet_screen() -> Vector2:
	return _cur


## One display frame. Returns false when the view should be removed.
func frame_update(last_tick: int, alpha: float) -> bool:
	if _feel.frozen() and not _feel.refresh_pending:
		_end_frame()
		return true
	if _death_age >= 0 and not _feel.refresh_pending:
		_death_age += 1
		visible = (_death_age / DEATH_BLINK_FRAMES) % 2 == 1
		_end_frame()
		return _death_age < DEATH_FRAMES
	_feel.refresh_pending = false
	position = Layout.snap(_prev.lerp(_cur, alpha)) + _feel.knock_offset()
	if entity.state == Entity.State.DEPLOYING and _ghost != null:
		_sprite.texture = _ghost
	else:
		_sprite.texture = _pick_frame(last_tick + alpha)
	_sprite.flip_h = _face_left
	_end_frame()
	return true


func _end_frame() -> void:
	_sprite.material = _flash_mat if _feel.flashing() else null
	_feel.advance()


## Attack: frames 0-1 spread over the windup, frame 2 (contact) from the hit
## tick on, then 3-5 at RECOVER_TICKS_PER_FRAME. Otherwise walk or idle.
func _pick_frame(t: float) -> Texture2D:
	if _attack_start >= 0:
		var ft := t - _attack_start
		var idx: int
		if ft < _windup:
			idx = mini(1, int(ft * 2.0 / _windup))
		else:
			idx = SpriteProvider.HIT_FRAME + int((ft - _windup) / RECOVER_TICKS_PER_FRAME)
		if idx < SpriteProvider.ATTACK_FRAMES:
			return _frames["attack"][maxi(0, idx)]
	if entity.is_active() and _cur.distance_squared_to(_prev) > 0.0001:
		return _frames["walk"][int(t / WALK_TICKS_PER_FRAME + entity.id) % SpriteProvider.WALK_FRAMES]
	return _frames["walk"][0]
