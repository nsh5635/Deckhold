class_name AttackDef
extends RefCounted
## One blow of a unit's cycle. Times are ticks (20 a second).

class Hit:
	var tick: int
	var damage: float
	var area: float
	var heavy: bool

var length: int
var hits: Array[Hit] = []
var fall: int ## ticks on the ground afterwards
var mend: float ## health given to friends close by
var tends: float ## health given to the friend in reach who is hurt most
var pull: float ## with an area: so far everybody is drawn to him
var bombs: bool ## the line is a row of bombs, no breath
var root: int ## ticks the one who is hit cannot walk
var sleep: int ## ticks the one who is hit sleeps, unless he is hurt again
var chain: int ## so many foes close to the one who is hit get it too
var spin: bool
var line: float ## breath: so far it goes straight ahead, through everybody
var wide: float ## half as wide as the line, or half the angle of the fan in degrees
var fan: float ## breath: so far it sweeps before him
var burn: float ## damage a second of the fire it leaves on the ground
var burn_for: int ## ticks that the fire lasts
var raises: String ## who is slain by it rises as this card, on the side of the slayer


static func parse(d: Dictionary) -> AttackDef:
	var a := AttackDef.new()
	a.length = int(d["len"])
	a.fall = int(d.get("fall", 0))
	a.mend = float(d.get("mend", 0))
	a.tends = float(d.get("tends", 0))
	a.pull = float(d.get("pull", 0))
	a.bombs = bool(d.get("bombs", false))
	a.root = int(d.get("root", 0))
	a.sleep = int(d.get("sleep", 0))
	a.chain = int(d.get("chain", 0))
	a.spin = bool(d.get("spin", false))
	a.line = float(d.get("line", 0))
	a.wide = float(d.get("wide", 0))
	a.fan = float(d.get("fan", 0))
	a.burn = float(d.get("burn", 0))
	a.burn_for = int(d.get("burn_for", 0))
	a.raises = d.get("raises", "")
	for row: Array in d["hits"]:
		var h := Hit.new()
		h.tick = int(row[0])
		h.damage = float(row[1])
		h.area = float(row[2]) if row.size() > 2 else 0.0
		h.heavy = row.size() > 3 and bool(row[3])
		a.hits.append(h)
	return a
