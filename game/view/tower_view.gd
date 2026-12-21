extends Node2D
## Placeholder tower: 72x96 sprite, shadow, always-visible HP bar, white
## flash when hit, rubble once destroyed. Origin = base (Y-sorted).

const Layout = preload("layout.gd")
const C = preload("view_colors.gd")
const HpBar = preload("hp_bar.gd")
const TowerArt = preload("art/tower_art.gd")
const FxArt = preload("art/fx_art.gd")

const BASE_BELOW_CENTER := 20 # px from the sim centre down to the sprite base

var entity
var _sprite := Sprite2D.new()
var _hp := HpBar.new()
var _flash_mat: Material
var _flash_left := 0
var _max_hp := 1
var _destroyed := false
var _rubble: Texture2D


func setup(e, flash_mat: Material) -> void:
	entity = e
	_flash_mat = flash_mat
	_max_hp = maxi(1, e.hp)
	position = Layout.snap(Layout.fx_to_screen(e.pos)) + Vector2(0, BASE_BELOW_CENTER)
	var shadow := Sprite2D.new()
	shadow.texture = FxArt.shadow(64, 10)
	shadow.centered = false
	shadow.position = Vector2(-32, -6)
	shadow.z_index = -1
	add_child(shadow)
	_sprite.texture = TowerArt.intact(e.team)
	_rubble = TowerArt.destroyed(e.team)
	_sprite.centered = false
	_sprite.offset = Vector2(-TowerArt.W / 2, -TowerArt.H)
	add_child(_sprite)
	_hp.setup(40, C.TEAM[e.team], true)
	_hp.position = Vector2(0, -TowerArt.H - 6)
	_hp.z_index = 5
	add_child(_hp)


func body_center() -> Vector2:
	return position + Vector2(0, -40)


func feet_screen() -> Vector2:
	return position


func on_hit_taken(_from: Vector2, hp_left: int) -> void:
	if _destroyed:
		return
	_flash_left = 2
	_hp.set_ratio(float(hp_left) / _max_hp)


func on_destroyed() -> void:
	_destroyed = true
	_sprite.texture = _rubble
	_hp.visible = false
	_flash_left = 0


func frame_update() -> void:
	_sprite.material = _flash_mat if _flash_left > 0 else null
	if _flash_left > 0:
		_flash_left -= 1
