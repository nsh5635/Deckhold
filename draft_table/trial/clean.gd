extends "res://tests/shots.gd"
## clean:<five lands> : the table alone
func _shot_clean(name_: String) -> void:
	_bare(name_, false)


## people:<five lands>[:near] the same with fights
func _shot_people(name_: String) -> void:
	_bare(name_, true)


func _bare(name_: String, people: bool) -> void:
	name_ = "x:" + name_
	if people:
		_shot_crowd(name_)
	else:
		_shot_board(name_)
	_main.hud.visible = false
	_main.fight._bars.visible_instance_count = 0
	for b: Variant in _main.fight._lands._beds:
		if b:
			b.sign_.visible = false
			b.alarm.visible = false
	_main.fight._lands._pile.visible = false
	if OS.has_environment("LOOK"):
		var look: Variant = load(OS.get_environment("LOOK")).new()
		look.dir = OS.get_environment("LOOK").get_base_dir() + "/"
		look.apply(_main)
	if OS.has_environment("NEAR"):
		_main.fight.camera.look_at_from_position(Vector3(0.9, 2.6, 5.4), Vector3(0.1, 0.25, 0.9))
