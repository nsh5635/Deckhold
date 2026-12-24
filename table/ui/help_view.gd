class_name HelpView
extends Control
## What the chosen card does, in signs: a row of pills, each a sign with a word or a number.

const RED := Color("a8323e") ## harms
const GREEN := Color("2c7d52") ## helps
const BLUE := Color("2f629e") ## moves, holds
const GOLD := Color("9a6a1e") ## gains
const VIOLET := Color("6a3f8e") ## time, magic

const OF := {
	"swordsman": [["sword", "세 번째 두 번", RED], ["push", "밀기", BLUE]],
	"wall_archer": [["bow", "멀리", RED], ["star", "세 번째 두 발", GOLD]],
	"mace_knight": [["shield", "대신 맞기", GREEN], ["burst", "둘레 치기", RED]],
	"pikeman": [["sword", "가까이", RED], ["two", "함께면 +3", GOLD]],
	"goblin_knifer": [["two", "두 명", GOLD], ["fast", "빠름", BLUE]],
	"goblin_warrior": [["burst", "돌며 둘레 치기", RED], ["slow", "넘어짐", BLUE]],
	"bone_ogre": [["sword", "아주 셈", RED], ["through", "뒤까지", RED]],
	"healer": [["bow", "멀리", RED], ["plus", "곁을 +9", GREEN]],
	"hook": [["hook", "먼 적 끌기", BLUE], ["sword", "가까이", RED]],
	"spiker": [["fast", "달려와", BLUE], ["sword", "첫 공격 2배", RED]],
	"shaman": [["magic", "멀리", VIOLET], ["burst", "쓰러지면 펑", RED]],
	"bones": [["bow", "멀리", RED], ["through", "뒤까지", RED]],
	"warden": [["shield", "단단함", GREEN], ["skull", "좀비 남김", VIOLET]],
	"bat": [["two", "두 마리", GOLD], ["fast", "빠름", BLUE], ["drop", "피 빨기", GREEN]],
	"bomber": [["fast", "빠름", BLUE], ["burst", "쓰러지면 펑 20", RED]],
	"elf_archer": [["bow", "아주 멀리", RED], ["fast", "빠르게 쏨", BLUE]],
	"elf_blade": [["sword", "두 번씩", RED], ["fast", "빠름", BLUE]],
	"elf_tree": [["shield", "대신 맞기", GREEN], ["plus", "1초 +2", GREEN]],
	"druid": [["magic", "멀리", VIOLET], ["snare", "발 묶기 1.5초", BLUE]],
	"scout": [["fast", "가장 빠름", BLUE], ["sword", "가까이", RED]],
	"rider": [["fast", "달려와", BLUE], ["sword", "첫 공격 2배", RED]],
	"zombie": [["shield", "질김", GREEN], ["slow", "느림", BLUE]],
	"vampire": [["sword", "가까이", RED], ["drop", "피해 60% 회복", GREEN]],
	"werewolf": [["fast", "빠름", BLUE], ["heart", "절반 아래 1.5배", RED]],
	"firestorm": [["fire", "범위 피해 10", RED], ["hand", "눌러서 겨누기", BLUE]],
	"ward": [["bow", "활 막기", GREEN]], "nullify": [["fire", "주문 막기", GREEN], ["shield", "피해 -35%", GREEN]],
	"steady": [["shield", "피해 -40%", GREEN], ["push", "안 밀림", BLUE]], "banner": [["flag", "같은 땅 모두", GOLD], ["sword", "+50%", RED]],
	"breath": [["heart", "안 쓰러짐", GREEN]], "longshot": [["bow", "더 멀리", BLUE], ["sword", "+60%", RED]],
	"vines": [["sword", "+40%", RED], ["snare", "발 묶기", BLUE]], "renew": [["plus", "1초 +12%", GREEN]],
	"boots": [["fast", "2배 빠르게", BLUE], ["sword", "+60%", RED]], "cloak": [["hide", "안 보임", VIOLET], ["sword", "첫 공격 3배", RED]],
	"rage": [["sword", "2배 빠르게", RED], ["heart", "더 아픔 20%", BLUE]], "flame": [["fire", "옆까지", RED]],
	"bomb": [["burst", "펑! 둘레 16", RED]], "double": [["two", "하나 더", GOLD]], "loot": [["skull", "쓰러뜨리면", RED], ["mana", "+2", GOLD]],
	"leech": [["drop", "피해만큼 회복", GREEN]], "thorns": [["shield", "70% 되돌리기", RED]], "undying": [["skull", "한 번 일어남", VIOLET]],
	"moon": [["sword", "+60%", RED], ["fast", "빠름", BLUE]], "plague": [["skull", "4초 계속 아픔", RED]],
	"land_forest": [["shield", "우리 피해 -10%", GREEN], ["bow", "더 멀리", GOLD]], "land_canyon": [["one", "적은 하나씩만", BLUE]],
	"land_ice": [["push", "때리면 밀려남", BLUE]], "land_swamp": [["slow", "적이 느려짐", BLUE]], "land_wheat": [["mana", "마나 +10%", GOLD]],
	"land_desert": [["bow", "적의 활이 짧아짐", BLUE]], "land_graveyard": [["skull", "쓰러진 적이 우리 편", VIOLET]],
	"land_lava": [["fire", "적이 1초 -2", RED]], "land_crystal": [["plus", "우리 1초 +1.5", GREEN]], "land_storm": [["bolt", "4초마다 벼락", VIOLET]],
}

const HIGH := 27.0

var _name: String
var _pills: Array


## What a card does; an enchantment also says for how long
static func of(c: CardDef) -> Array:
	var all: Array = (OF.get(c.id, [["star", c.text, GOLD]]) as Array).duplicate()
	if c.aura:
		all.append(["clock", "%d초" % (c.aura / Rules.TPS), VIOLET])
	return all


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func tell(title: String, pills: Array) -> void:
	if title == _name and pills == _pills:
		return
	_name = title
	_pills = pills
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var px := 14
	var gap := 6.0
	var wide := 0.0
	while px > 9: # smaller letters if the row is too long
		wide = _wide(_name, px) + gap if _name else 0.0
		for p: Array in _pills:
			wide += _pill(p, px) + gap
		if wide - gap <= size.x:
			break
		px -= 1
	var x := (size.x - wide + gap) / 2
	var mid := size.y / 2
	if _name:
		_text(_name, Vector2(x, mid), px, Color("ffe9b8"))
		x += _wide(_name, px) + gap
	for p: Array in _pills:
		var w := _pill(p, px)
		var color: Color = p[2]
		var box := Style.box(color.darkened(0.25), int(HIGH / 2), Color(color.lightened(0.45), 0.9), 1)
		draw_style_box(box, Rect2(x, mid - HIGH / 2, w, HIGH))
		draw_circle(Vector2(x + HIGH / 2, mid), HIGH / 2 - 1.5, color.lightened(0.08), true, -1, true)
		Sign.paint(self, p[0], Vector2(x + HIGH / 2, mid), 0.98)
		_text(p[1], Vector2(x + HIGH + 3, mid), px, Color.WHITE)
		x += w + gap


func _wide(text: String, px: int) -> float:
	return Style.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func _pill(p: Array, px: int) -> float:
	return HIGH + 3 + _wide(p[1], px) + 10


func _text(text: String, at: Vector2, px: int, color: Color) -> void:
	at.y += px * 0.36
	draw_string_outline(Style.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0, 0, 0, 0.5))
	draw_string(Style.BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
