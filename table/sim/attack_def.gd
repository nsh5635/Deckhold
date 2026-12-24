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
var root: int ## ticks the one who is hit cannot walk
var spin: bool


static func parse(d: Dictionary) -> AttackDef:
	var a := AttackDef.new()
	a.length = int(d["len"])
	a.fall = int(d.get("fall", 0))
	a.mend = float(d.get("mend", 0))
	a.root = int(d.get("root", 0))
	a.spin = bool(d.get("spin", false))
	for row: Array in d["hits"]:
		var h := Hit.new()
		h.tick = int(row[0])
		h.damage = float(row[1])
		h.area = float(row[2]) if row.size() > 2 else 0.0
		h.heavy = row.size() > 3 and bool(row[3])
		a.hits.append(h)
	return a
