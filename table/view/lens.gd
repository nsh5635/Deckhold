class_name Lens
extends SubViewport
## The table lying on its side: what the camera sees is drawn here, wide, while the screen itself stands upright.
## The hud lays the picture turned over the screen (ui/board.gd).

var _eye := Camera3D.new()


func _init() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_eye)
	add_child(Focus.new(_eye))


func open(root: Viewport, wide: Vector2i) -> void:
	size = wide
	msaa_3d = root.msaa_3d
	anisotropic_filtering_level = root.anisotropic_filtering_level
	mesh_lod_threshold = root.mesh_lod_threshold
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_eye.make_current()


func rest() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED


func follow(rig: Camera3D, high: float, offset: Vector2) -> void:
	scaling_3d_scale = rig.get_viewport().scaling_3d_scale
	_eye.global_transform = rig.global_transform
	_eye.set_frustum(high, offset, rig.near, rig.far)
