extends SceneTree
## Paints all cards into art/baked/ for an app; tools/android/build.sh does it by itself. Needs a screen:
##   xvfb-run godot --path table --rendering-driver opengl3 -s tools/bake_cards.gd
## art/baked/ is not in git: it holds the pictures of the units, and it is only right for the rules of that moment.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var folder := ProjectSettings.globalize_path(CardFaces.BAKED)
	DirAccess.make_dir_recursive_absolute(folder)
	var faces := CardFaces.new(Rules.open(UnitLibrary.read_blows()))
	root.add_child(faces)
	await faces.bake(true)
	faces.save(folder)
	print("%d pictures in %s" % [DirAccess.get_files_at(folder).size(), folder])
	quit()
