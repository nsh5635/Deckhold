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
var fly: bool ## only who shoots or flies can hit it, the ground does nothing to it, and it takes a land only when nobody stands on it
var guard: float ## friends close by take so much less, 0.2 = a fifth
var splash: float ## an arrow of his hurts so far around, with 60%
var parry: bool ## the first blow he gets misses, and he strikes back
var first: float ## so many times harder is his first blow
var thorns: float ## who strikes him gets this share of it back
var tempo: float ## friends on his land strike so much faster, 0.3 = a third
var cheer: float ## friends on his land strike so much harder, 0.2 = a fifth
var jolt: float ## the blows of friends on his land leap on to one foe more with this share
var sip: float ## friends on his land heal themselves with this share of the damage they do
var hurry: float ## friends on his land walk so much faster
var again: bool ## he gets up once
var calls: String ## a card that comes to his side while he fights, every CALLS ticks
var feast: float ## health he takes from every foe who dies close by; he grows stronger too
var hunts: String ## whom he looks for: "far" or "weak"
var chill: int ## who is hit by him walks half as fast for so many ticks
var venom: int ## who is hit by him is sick so long
var curse: int ## who is hit by him strikes a third weaker so long
var dull: int ## who is hit by him strikes slower so long
var shields: float ## every SHIELDS ticks a friend close by gets a shield that takes so much
var veils: int ## every so many ticks a friend close by gets a veil that takes the next blow whole
var steals: float ## mana for whom he slays
var dive: bool ## his only blow is his end, see blast
var stone: float ## share of the damage that he does not feel while he rests after a blow
var reap: float ## who has not more than this share of his health left after his blow dies

var follow: float ## who dies by his blow lets him spring to the next foe so close, and strike again
var hides: int ## unseen for so many ticks when he comes and after every foe he slays; springs behind the weakest
var wall: float ## friends so close behind him are not hit by those who shoot
var nets: int ## a flyer he hits lies on the ground for so many ticks
var webs: int ## who is hit by her is held for so many ticks, and hatches a spider when he dies in it
var blight: int ## who is hit by him cannot heal for so many ticks
var returns: int ## his casket stands for so many ticks when he falls, then he is back
var fury: float ## strikes so much harder after every goblin of his land that falls
var twin: bool ## every blow falls on two
var pure: bool ## friends on his land are never slowed, held or poisoned
var gift: String ## what he does by himself from time to time, see MatchSim._give

var spell: bool
var radius: float
var damage: float
var aura: int
var land: String
var once: bool ## a legend, or magic: it comes only once in a match
var element: String ## of a spell: what it does to its card and to the table, for the eye
var slow: int ## whom the spell hits is half as fast, walking and striking, for so many ticks
var stun: int ## stands still for so many ticks
var root: int ## is held in his place for so many ticks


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
	c.splash = float(d.get("splash", 0))
	c.parry = bool(d.get("parry", false))
	c.first = float(d.get("first", 0))
	c.thorns = float(d.get("thorns", 0))
	c.tempo = float(d.get("tempo", 0))
	c.cheer = float(d.get("cheer", 0))
	c.jolt = float(d.get("jolt", 0))
	c.sip = float(d.get("sip", 0))
	c.hurry = float(d.get("hurry", 0))
	c.again = bool(d.get("again", false))
	c.calls = d.get("calls", "")
	c.feast = float(d.get("feast", 0))
	c.hunts = d.get("hunts", "")
	c.chill = int(d.get("chill", 0))
	c.venom = int(d.get("venom", 0))
	c.curse = int(d.get("curse", 0))
	c.dull = int(d.get("dull", 0))
	c.shields = float(d.get("shields", 0))
	c.veils = int(d.get("veils", 0))
	c.steals = float(d.get("steals", 0))
	c.dive = bool(d.get("dive", false))
	c.stone = float(d.get("stone", 0))
	c.reap = float(d.get("reap", 0))
	c.follow = float(d.get("follow", 0))
	c.hides = int(d.get("hides", 0))
	c.wall = float(d.get("wall", 0))
	c.nets = int(d.get("nets", 0))
	c.webs = int(d.get("webs", 0))
	c.blight = int(d.get("blight", 0))
	c.returns = int(d.get("returns", 0))
	c.fury = float(d.get("fury", 0))
	c.twin = bool(d.get("twin", false))
	c.pure = bool(d.get("pure", false))
	c.gift = d.get("gift", "")
	c.spell = bool(d.get("spell", false))
	c.radius = float(d.get("radius", 0))
	c.damage = float(d.get("dmg", 0))
	c.aura = int(d.get("aura", 0))
	c.land = d.get("land", "")
	c.element = d.get("element", "")
	c.slow = int(d.get("slow", 0))
	c.stun = int(d.get("stun", 0))
	c.root = int(d.get("root", 0))
	c.set_attacks(d.get("attacks", []))
	return c


func set_attacks(rows: Array) -> void:
	attacks.clear()
	for row: Dictionary in rows:
		attacks.append(AttackDef.parse(row))


func is_unit() -> bool:
	return hp > 0


func is_magic() -> bool:
	return spell or aura > 0


## Attack magic, not an enchantment
func is_attack() -> bool:
	return spell and not aura
