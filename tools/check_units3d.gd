extends SceneTree
const Pose = preload("res://game/view3d/unit_pose.gd")
var errors := 0

func _initialize():
	for id in Pose.PROFILES:
		var rig := Pose.new(id)
		var count := 0
		var hits := 0
		var grip_error := 0.
		_check(rig.model.tris()<=8000,"triangle budget")
		for action in rig.timing:
			var t:Dictionary = rig.timing[action]
			for i in range(t.total*4):
				var sample := rig.pose(action,i*.25)
				for joint in sample: _check(joint.is_finite(),action)
				_check(sample==rig.pose(action,i*.25),"repeatability")
				if rig.ogre:
					var free:bool = action=="sweep" and i*.25>0. and i*.25<Pose.OgreMotion.CATCH[1]
					for hand in ([8] if free else [5,8]): # the sweep holds the bone in the right hand
						var anchor:Vector3 = sample[16]*(Vector3.RIGHT*rig.model.GRIP*(1 if hand==5 else -1))
						grip_error = maxf(grip_error,anchor.distance_to(sample[hand].origin))
						_check(grip_error<.00001,"ogre grip "+action)
				count += 1
			for h in t.hit_ticks:
				if rig.profile.bow:
					var release:float = h-Pose.ArcherMotion.FLIGHT
					_check(Pose.ArcherMotion.loaded(t,release-.01) and not Pose.ArcherMotion.loaded(t,release),"release")
					var drawn := rig.pose(action,release-.01)
					_check(drawn[16].origin.distance_to(drawn[8].origin)<.001,"nock")
					hits += 1
					continue
				var tip := _tip(rig,action,h)
				var angle:float = TAU*h/t.period if action=="spin" else 0.
				var forward := Vector3.BACK.rotated(Vector3.UP,angle)
				var offset := absf(tip.dot(forward.cross(Vector3.UP)))
				print(action," @",h," ",tip)
				if rig.mace and action=="slam":
					_check(offset<.035 and tip.z>.62 and absf(tip.y-.173)<.04,"spike touches ground")
				else:
					_check(offset<.035 and tip.dot(forward)>.62 and tip.y>.27 and tip.y<.56,"contact")
				hits += 1
		if rig.ogre: print("max grip error=",grip_error)
		var slip := 0.
		for s in 2:
			var origin := Vector3.ZERO
			for step in 55:
				var phase := step*.01-.05-.5*s
				var foot:Transform3D = rig.pose("walk",phase*rig.timing.walk.total)[11+s*3]
				var sole:Vector3 = foot*Vector3(0,-rig.J[11+s*3].y+rig.profile.sole,.04)
				sole.z += phase*rig.stride
				if step==0: origin = sole
				slip = maxf(slip,origin.distance_to(sole)*Pose.PX_PER_UNIT)
		_check(slip<.001,"planted foot")
		print(id," samples=",count," contacts=",hits," slip_px=",slip," tris=",rig.model.tris())
	print("failures=",errors)
	quit(int(errors>0))

func _tip(rig:Pose,key:String,tick:float)->Vector3:
	if rig.ogre: return rig.pose(key,tick)[16].origin
	var hand := 5 if rig.mace or rig.pike else 8
	return rig.pose(key,tick)[hand]*(rig.blade_b-rig.J[hand])

func _check(ok:bool,reason:String):
	if not ok:
		errors += 1
		if errors<10: push_error(reason)
