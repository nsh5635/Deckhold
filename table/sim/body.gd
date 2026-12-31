class_name Body
extends RefCounted
## A unit on the table, or a deck (is_deck). Plain state; MatchSim moves it.

const NEVER := 1 << 40

var id: int
var team: int
var is_deck: bool
var card: String
var c: CardDef
var r: float
var x: float
var y: float
var hp: float
var max_hp: float
var wait: int ## a deck: ticks to its next shot

var at: int
var to: int = -1
var via: float
var auras: Dictionary[String, int] = {} ## name -> tick it ends
var rooted: int
var sick: int
var marked: int ## until this tick it bursts when it falls
var slowed: int ## until this tick he walks half as fast,
var cursed: int ## strikes weaker,
var dulled: int ## and strikes slower
var shield: float ## takes the next blows
var veil: bool ## butterflies around him: the next blow does nothing
var parried: bool
var struck: bool
var edge: float ## what he strikes harder with every blow: a whetted blade, or fury
var netted: int ## until this tick a flyer lies on the ground
var webbed: int ## who dies until this tick leaves a small spider
var blighted: int ## until this tick nothing heals him
var asleep: int ## until this tick, or until somebody hurts him
var egg: int ## until this tick only his casket is there, then he gets up
var leapt: bool ## has sprung behind his foe
var held: Body ## whom the toad has swallowed,
var inside: Body ## and in whom he sits
var young: bool ## a small one of its kind
var copy: bool ## made by the mirror
var rose: bool ## has got up once
var fed: int ## foes who died beside him
var due: int ## the tick of his next call or shield
var leaves: int = NEVER ## a copy goes away at this tick
var run: float
var spawn: int
var cycle: int
var atk: AttackDef
var t: int
var down: int
var stun: int
var flash: int
var hit_by: int ## who hurt him last, 0: nobody of the units; with how and when only told to the view
var hit_kind: String
var hit_tick: int = -1
var hooked: bool
var burst: bool
var might: float = 1 ## how much harder he strikes at his level
var greeted: bool ## has met his first foe
var greets: int ## stands and shows who he is until this tick
var whom: Body ## in front of whom
var fallen: bool ## what his death does has happened
var target: Body
var pick: float
var spot_x: float
var spot_y: float


func twin() -> Body:
	var b := Body.new()
	for p: String in ["team", "card", "c", "r", "x", "y", "max_hp", "at", "to", "via", "might", "greeted", "rooted", "sick", "marked", "slowed", "cursed", "dulled",
			"parried", "struck", "rose", "fed", "edge", "netted", "webbed", "blighted", "asleep", "leapt", "young", "copy", "run", "spawn", "down", "stun", "flash", "hooked", "burst", "target", "pick"]:
		b.set(p, get(p))
	return b


func alive() -> bool:
	return hp > 0
