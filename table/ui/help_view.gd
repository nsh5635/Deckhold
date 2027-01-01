class_name HelpView
extends Control
## What the chosen card does, in signs: a row, each a sign with a word or a number.

const RED := Style.CORAL ## harms
const GREEN := Style.MINT ## helps
const BLUE := Style.SKY ## moves, holds
const GOLD := Style.SAND ## gains
const VIOLET := Color("cdb4ff") ## time, magic

const OF := {
	"swordsman": [["sword", "세 번째 두 번", RED], ["push", "밀기", BLUE]],
	"wall_archer": [["bow", "멀리", RED], ["magic", "세 번째 두 발", GOLD]],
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
	"dragon_human": [["magic", "빛의 숨결", RED], ["shield", "곁을 지킴", GREEN]],
	"dragon_elf": [["snare", "덩굴 숨결", BLUE], ["plus", "곁을 회복", GREEN]],
	"dragon_goblin": [["fire", "불의 숨결", RED], ["burst", "불탄 땅이 남음", RED]],
	"dragon_dark": [["magic", "밤의 숨결", RED], ["skull", "쓰러진 적이 우리 편", VIOLET]],
	"paladin": [["sword", "가까이", RED], ["burst", "세 번째 빛 폭발", GOLD]],
	"cannoneer": [["bow", "멀리", RED], ["burst", "둘레까지", RED]],
	"duelist": [["shield", "첫 공격 피함", GREEN], ["sword", "되받아 찌르기", RED]],
	"moon_priestess": [["magic", "멀리", VIOLET], ["plus", "다친 아군 +4", GREEN]],
	"moss_bear": [["shield", "대신 맞기", GREEN], ["heart", "질김", GREEN]],
	"thorn_lancer": [["through", "뒤까지", RED], ["shield", "때린 적도 다침", RED]],
	"boar_rider": [["fast", "첫 공격 2배", RED], ["push", "밀기", BLUE]],
	"tinkerer": [["shield", "단단함", GREEN], ["two", "고블린이 내려서 싸움", GOLD]],
	"drummer": [["flag", "같은 땅 모두", GOLD], ["sword", "30% 빨리", RED]],
	"headless": [["sword", "가까이", RED], ["skull", "한 번 일어남", VIOLET]],
	"storm_mage": [["flag", "같은 땅 모두", GOLD], ["magic", "번개 튐", RED]],
	"petal_queen": [["flag", "같은 땅 모두", GOLD], ["sword", "공격력 25% 더", RED]],
	"butterfly_mage": [["shield", "한 번 막기", GREEN], ["magic", "멀리", VIOLET]],
	"rose_countess": [["flag", "같은 땅 모두", GOLD], ["drop", "피해 25% 회복", GREEN]],
	"necromancer": [["magic", "멀리", VIOLET], ["skull", "해골 부르기", VIOLET]],
	"gravekeeper": [["heart", "적이 쓰러지면 +8", GREEN], ["up", "점점 세짐", RED]],
	"falcon": [["fast", "빠름", BLUE], ["eye", "멀리 있는 적부터", GOLD]],
	"balloon": [["slow", "느림", BLUE], ["burst", "돌 떨어뜨리기", RED]],
	"owl": [["fast", "빠름", BLUE], ["sword", "첫 공격 2배", RED]],
	"sprite": [["two", "두 명", GOLD], ["magic", "멀리", VIOLET]],
	"glider": [["sword", "첫 공격 2배", RED], ["two", "떨어지면 걸어서 싸움", GOLD]],
	"vulture": [["fast", "빠름", BLUE], ["eye", "가장 약한 적부터", GOLD]],
	"raven": [["two", "세 마리", GOLD], ["fast", "빠름", BLUE]],
	"wisp": [["magic", "멀리", VIOLET], ["slow", "적이 느려짐", BLUE]],
	"pegasus": [["fast", "빠름", BLUE], ["sword", "첫 공격 2배", RED]],
	"ornithopter": [["burst", "폭탄 한 줄", RED]],
	"guardian_angel": [["shield", "곁에 방패 8", GREEN]],
	"moth_rider": [["magic", "멀리", VIOLET], ["slow", "적 공격 느리게", BLUE]],
	"winged_stag": [["flag", "같은 땅 모두", GOLD], ["fast", "걸음 +40%", BLUE]],
	"wind_elemental": [["burst", "둘레 치기", RED], ["push", "적 모으기", BLUE]],
	"wasp_rider": [["fast", "빠름", BLUE], ["skull", "4초 계속 아픔", RED]],
	"harpy": [["skull", "쓰러뜨리면", RED], ["mana", "+1", GOLD]],
	"rocket_goblin": [["fast", "빠름", BLUE], ["burst", "부딪쳐 펑 40", RED]],
	"gargoyle": [["sword", "가까이", RED], ["shield", "돌이 되면 -45%", GREEN]],
	"reaper": [["sword", "가까이", RED], ["skull", "30% 아래면 끝", VIOLET]],
	"night_witch": [["magic", "멀리", VIOLET], ["sword", "적 공격 -35%", BLUE]],
	"sword_master": [["sword", "가까이", RED], ["fast", "쓰러뜨리면 한 번 더", GOLD]],
	"rune_smith": [["plus", "5초마다 공격 +3", GOLD], ["shield", "단단함", GREEN]],
	"gate_golem": [["shield", "뒤를 지킴", GREEN], ["slow", "느림", BLUE]],
	"net_hunter": [["bow", "멀리", RED], ["snare", "나는 적 끌어내림", BLUE]],
	"moon_assassin": [["hide", "안 보임", VIOLET], ["eye", "가장 약한 적부터", GOLD]],
	"star_seer": [["magic", "멀리", VIOLET], ["burst", "6초마다 별똥별", RED]],
	"crystal_unicorn": [["flag", "같은 땅 모두", GOLD], ["fast", "안 묶이고 안 느려짐", BLUE]],
	"sleep_harpist": [["magic", "멀리", VIOLET], ["clock", "2초 재우기", BLUE]],
	"goblin_boss": [["sword", "가까이", RED], ["up", "점점 세짐", RED]],
	"two_head_troll": [["two", "둘을 한꺼번에", RED], ["heart", "질김", GREEN]],
	"swamp_toad": [["hook", "작은 적 삼키기", BLUE], ["shield", "단단함", GREEN]],
	"trap_goblin": [["snare", "곰덫 2초", BLUE], ["fast", "빠름", BLUE]],
	"lich": [["magic", "멀리", VIOLET], ["skull", "6초 뒤 되살아남", VIOLET]],
	"mask_mirror": [["magic", "멀리", VIOLET], ["two", "가장 센 적 베끼기", GOLD]],
	"spider_queen": [["snare", "거미줄 1초", BLUE], ["two", "새끼 거미", VIOLET]],
	"plague_doctor": [["magic", "멀리", VIOLET], ["drop", "적 회복 막기", RED]],
	"firestorm": [["fire", "모든 적 20", RED]], "blizzard": [["fire", "모든 적 10", RED], ["slow", "8초 느리게", BLUE]],
	"thunderstorm": [["bolt", "모든 적 12", VIOLET], ["clock", "2초 멈춤", BLUE]], "quake": [["burst", "모든 적 15", RED], ["snare", "4초 묶기", BLUE]],
	"tornado": [["burst", "모든 적 10", RED], ["clock", "3초 멈춤", BLUE]],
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
	"land_lava": [["fire", "적이 1초 -2", RED]], "land_crystal": [["plus", "우리 1초 +2", GREEN]], "land_storm": [["bolt", "4초마다 벼락", VIOLET]],
	"land_wind": [["fast", "우리 걸음 +40%", BLUE], ["sword", "공격 +15% 빨리", RED]], "land_fort": [["shield", "빼앗기는 데 두 배", GREEN]],
	"land_thorn": [["shield", "때린 적에게 30%", RED]], "land_worldtree": [["heart", "쓰러지면 되살아남", GREEN]],
	"land_dragon": [["fire", "5초마다 모두 불길", RED]],
}

const GAP := 14.0

var _name: String
var _pills: Array


## What a card does; an enchantment also says for how long
static func of(c: CardDef) -> Array:
	var all: Array = (OF.get(c.id, [["magic", c.text, GOLD]]) as Array).duplicate()
	if c.once:
		all.append(["one", "한 판에 한 번", GOLD])
	if c.aura:
		all.push_front(["flag", "우리 모두", GOLD])
		all.append(["clock", Words.of("%d초") % (c.aura / Rules.TPS), VIOLET])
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
	var px := 15
	var wide := 0.0
	while px > 10: # smaller letters if the row is too long
		wide = Style.wide(_name, px) + GAP if _name else 0.0
		for p: Array in _pills:
			wide += _wide(p, px) + GAP
		if wide - GAP <= size.x:
			break
		px -= 1
	var x := (size.x - wide + GAP) / 2
	var mid := size.y / 2
	if _name:
		Style.write(self, _name, Vector2(x, mid), px, Style.INK, 0)
		x += Style.wide(_name, px) + GAP
	for p: Array in _pills:
		Style.icon(self, p[0], Vector2(x + px * 0.6, mid), px * 1.25, p[2])
		Style.write(self, p[1], Vector2(x + px * 1.45, mid), px, Color(1, 1, 1, 0.86), 0, 0, Style.TEXT)
		x += _wide(p, px) + GAP


func _wide(p: Array, px: int) -> float:
	return px * 1.45 + Style.wide(p[1], px, Style.TEXT)
