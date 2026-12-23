extends SceneTree
# 아레나별 승률: 감독님과 같은 카드 8장을 든 기준 상대(보통, 좋은 솜씨)가 아래쪽에서 얼마나 이기는지.
# 사용: godot --headless --path . --script res://tools/climb.gd -- <초> [시작 아레나]
const Sim = preload("res://game/sim/sim.gd")
const Ladder = preload("res://game/match/ladder.gd")
const Foe = preload("res://game/match/arena_opponent.gd")
const Pool = preload("res://game/match/map_pool.gd")
const Demo = preload("res://game/view/demo/demo_units.gd")
const Defs = preload("res://game/data/cards/card_def_loader.gd")
const D = ["swordsman","goblin_warrior","wall_archer","goblin_knifer","mace_knight","bone_ogre","firestorm","pikeman"]
const ME := [{"pause":120,"save":0,"guard":true,"aim":false,"deck":D},{"pause":60,"save":0,"guard":true,"aim":true,"deck":D}]
func _initialize():
	var a := OS.get_cmdline_user_args(); var secs := int(a[0]); var from := int(a[1]) if a.size()>1 else 1
	var cards := Defs.load_all(256,24)
	var began := Time.get_ticks_msec(); var t := {}; var g := 0
	while Time.get_ticks_msec()-began<secs*1000:
		for arena in range(from,Ladder.top()+1):
			for k in 2:
				var skill := Ladder.info(arena); var o := Pool.overrides(skill.map); o["cards"] = cards
				var sim := Sim.new(Demo.config(o),7)
				var me := Foe.new(sim,ME[k],900+g*7+k,0); var foe := Foe.new(sim,skill,100+g)
				while sim.winner()==-1:
					me.before_step(sim.tick); foe.before_step(sim.tick); sim.step()
				var key := [k,arena]
				if not t.has(key): t[key] = [0,0,0,0]
				t[key][sim.winner()] += 1; t[key][3] += sim.tick
		g += 1
	for arena in range(from,Ladder.top()+1):
		var line := "climb %d (%d판)" % [arena,g]
		for k in 2:
			var r:Array = t[[k,arena]]
			line += "  %s 승%d 패%d 무%d %d초" % [["보통","좋음"][k],r[0],r[1],r[2],r[3]/20/g]
		print(line)
	quit()
