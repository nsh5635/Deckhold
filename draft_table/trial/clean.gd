extends "res://tests/shots.gd"
## clean:<five lands> : the table alone
func _shot_clean(name_: String) -> void:
	_shot_board(name_)
	_main.hud.visible = false
	_main.fight._bars.visible_instance_count = 0
	for b: Variant in _main.fight._lands._beds:
		if b:
			b.sign_.visible = false
			b.alarm.visible = false
	_main.fight._lands._pile.visible = false
	if OS.has_environment("LOOK"):
		load(OS.get_environment("LOOK")).new().apply(_main)
