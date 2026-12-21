extends Node2D
## One tower (side 72x96 over 3x3 tiles, keep 96x128 over 4x4 tiles):
## dithered shadow, always-visible HP bar, white flash when hit, rubble
## once destroyed. Origin = middle of the footprint's bottom edge (Y-sorted).
## Reads its sim entity only.

const Layout = preload("layout.gd")
const C = preload("view_colors.gd")
const HpBar = preload("hp_bar.gd")
const TowerArt = preload("art/tower_art.gd")
const FxArt = preload("art/fx_art.gd")

var entity
var kind := "side"
var _sprite := Sprite2D.new()
var _hp := HpBar.new()
var _flash_mat: Material
var _flash_left := 0
var _max_hp := 1
var _destroyed := false
var _rubble: Texture2D
var _size := Vector2i.ZERO


func setup(e, flash_mat: Material) -> void:
	entity = e
	kind = e.tower_kind
	_flash_mat = flash_mat
	_max_hp = maxi(1, e.hp)
	_size = TowerArt.size_of(kind)
	var foot: Rect2 = Layout.fx_rect(e.rect)
	position = Vector2(foot.position.x + foot.size.x / 2, foot.end.y)
	var shadow := Sprite2D.new()
	shadow.texture = FxArt.shadow(_size.x + 8, 12)
	shadow.centered = false
	shadow.position = Vector2(-_size.x / 2 - 2, -7)
	shadow.z_index = -1
	add_child(shadow)
	_sprite.texture = TowerArt.intact(kind, e.team)
	_rubble = TowerArt.destroyed(kind, e.team)
	_sprite.centered = false
	_sprite.offset = Vector2(-_size.x / 2, -_size.y)
	add_child(_sprite)
	_hp.setup(_size.x - 24, C.TEAM[e.team], true, 3)
	_hp.position = Vector2(0, -_size.y - 7)
	_hp.z_index = 5
	add_child(_hp)


func is_destroyed() -> bool:
	return _destroyed


func body_center() -> Vector2:
	return position + Vector2(0, -_size.x / 2)


func feet_screen() -> Vector2:
	return position


## Where shots leave the tower (top of the roof / donjon).
func muzzle() -> Vector2:
	return position + Vector2(0, -_size.y + (14 if kind == "keep" else 22))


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
