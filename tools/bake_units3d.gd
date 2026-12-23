extends SceneTree
const FPS := 30.0
const SRC := ["pelvis","spine_03","Head","upperarm_l","lowerarm_l","hand_l","upperarm_r","lowerarm_r","hand_r","thigh_l","calf_l","foot_l","thigh_r","calf_r","foot_r"]
var clips := {}
var rest := {}


const INPUT = "res://art_src/units/goblin_warrior/input/"

func _initialize():
	call_deferred("_bake")

func _bake():
	if "bow" in OS.get_cmdline_user_args():
		_read(root, INPUT+"UAL2.glb", {"notch":["Bow_Notch",-1.],"aim":["Bow_Aim_Neutral",-1.],"shoot":["Bow_Shoot",-1.],"rapid":["Bow_RapidShoot_Loop",-1.]})
		for k in clips:
			clips[k].loop = k=="rapid"
			print(k," ",clips[k].dur)
		var bow := Resource.new()
		bow.set_meta("clips",clips)
		quit(ResourceSaver.save(bow,"res://game/art/units3d/bow.res",ResourceSaver.FLAG_COMPRESS))
		return
	_read(root, INPUT+"UAL1_Standard.glb", {"walk":["Walk_Loop",-1.0],"attack":["Sword_Attack",1.3],"hit":["Hit_Chest",.33],"death":["Death01",1.35]})
	_read(root, INPUT+"UAL2.glb", {"heavy":["Sword_Heavy_B",.5],"cross":["Sword_Heavy_D",2.3],"knockback":["Hit_Knockback",.75]})
	var data := Resource.new()
	data.set_meta("clips",clips)
	data.set_meta("rest",rest)
	print(clips.keys(),rest.thigh_l.origin, rest.pelvis.origin)
	var result := ResourceSaver.save(data,"res://game/art/units3d/motion.res",ResourceSaver.FLAG_COMPRESS)
	quit(result)

func _read(host: Node, path: String, want: Dictionary) -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(path), st)
	assert(err == OK)
	var model := doc.generate_scene(st)
	host.add_child(model)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	var base := sk.global_transform
	var basis_rest := {}
	for n in range(sk.get_bone_count()):
		basis_rest[sk.get_bone_name(n)] = base * sk.get_bone_global_rest(n)
		if not sk.get_bone_name(n) in SRC+["index_01_l","index_01_r","pinky_01_l","pinky_01_r"]: continue
		if rest.has(sk.get_bone_name(n)): continue
		rest[sk.get_bone_name(n)] = base * sk.get_bone_global_rest(n)
	for key in want:
		var nm: String = want[key][0]
		var a := ap.get_animation(nm)
		var dur: float = a.length if want[key][1] < 0 else want[key][1]
		var frames := []
		ap.play(nm)
		for f in range(int(round(dur * FPS)) + 1):
			ap.seek(minf(f / FPS, a.length), true)
			var q := []
			for b in SRC:
				var g: Transform3D = base * sk.get_bone_global_pose(sk.find_bone(b))
				q.append((g.basis.orthonormalized() * basis_rest[b].basis.orthonormalized().inverse()).get_rotation_quaternion())
			frames.append({"q": q, "p": (base * sk.get_bone_global_pose(sk.find_bone("pelvis"))).origin})
		clips[key] = {"dur": dur, "f": frames, "loop": want[key][1] < 0}
	model.queue_free()