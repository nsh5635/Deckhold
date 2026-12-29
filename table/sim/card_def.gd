class_name CardDef
extends RefCounted
## One card: a unit (hp > 0), a spell, an enchantment (aura > 0) or a land.

var id: String
var name: String
var mark: String
var text: String
var tribe: String
var cost: int
var show: float ## damage written on the card, in tenths

var hp: float
var reach: float
var r: float
var speed: float
var count: int
var attacks: Array[AttackDef] = []

var ranged: bool
var haste: bool
var taunt: bool
var pierce: bool
var charge: bool
var wild: bool
var rally: int
var formation: float
var horde: float
var hook: float
var spark: int
var blast: float
var drain: float
var regen: float
var heir: String
var fly: bool ## only who shoots or flies can hit it, the ground does nothing to it, and it takes no land
var guard: float ## friends close by take so much less, 0.2 = a fifth

var spell: bool
var radius: float
var damage: float
var aura: int
var land: String


static func parse(card_id: String, d: Dictionary) -> CardDef:
	var c := CardDef.new()
	c.id = card_id
	c.name = d["name"]
	c.mark = d["mark"]
	c.text = d["text"]
	c.tribe = d.get("tribe", "")
	c.cost = int(d["cost"])
	c.show = float(d.get("show", 0))
	c.hp = float(d.get("hp", 0))
	c.reach = float(d.get("range", 0))
	c.r = float(d.get("r", 0))
	c.speed = float(d.get("speed", 0))
	c.count = int(d.get("count", 0))
	c.ranged = bool(d.get("ranged", false))
	c.haste = bool(d.get("haste", false))
	c.taunt = bool(d.get("taunt", false))
	c.pierce = bool(d.get("pierce", false))
	c.charge = bool(d.get("charge", false))
	c.wild = bool(d.get("wild", false))
	c.rally = int(d.get("rally", 0))
	c.formation = float(d.get("formation", 0))
	c.horde = float(d.get("horde", 0))
	c.hook = float(d.get("hook", 0))
	c.spark = int(d.get("spark", 0))
	c.blast = float(d.get("blast", 0))
	c.drain = float(d.get("drain", 0))
	c.regen = float(d.get("regen", 0))
	c.heir = d.get("heir", "")
	c.fly = bool(d.get("fly", false))
	c.guard = float(d.get("guard", 0))
	c.spell = bool(d.get("spell", false))
	c.radius = float(d.get("radius", 0))
	c.damage = float(d.get("dmg", 0))
	c.aura = int(d.get("aura", 0))
	c.land = d.get("land", "")
	c.set_attacks(d.get("attacks", []))
	return c


func set_attacks(rows: Array) -> void:
	attacks.clear()
	for row: Dictionary in rows:
		attacks.append(AttackDef.parse(row))


func is_unit() -> bool:
	return hp > 0
