#!/usr/bin/env python3
"""Paints every card in the frame of 12-23: full.webp (750x1050, all its words) and face.webp (384x536, for the hand).

  python3 table/tools/cards/make_cards.py <folder with the fonts> [tongue=en] [card ...]

With tongue=en, ja, zh_CN, zh_TW, fr, es or de it paints them with the words of words.<tongue>.json and keeps only the strips that hold
words, in art/cards/<tongue>/; view/worded_face.gd lays them over the Korean pictures. Paint the Korean ones first.

Units go to units/<card>/ and stay out of git like their other pictures; lands and magic go to art/cards/<card>_full.webp
and _face.webp. Numbers, names and rules come from data/rules.json, the short words and the stories from words.json.
Fonts, all OFL, from github.com/google/fonts: songmyung.ttf, notoserifkr.ttf, notosanskr.ttf, and for the others
notosans{jp,sc,tc}.ttf and notoserif{jp,sc,tc}.ttf. Needs Playwright's Chromium.
"""
import json, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

import grades

HERE = os.path.dirname(os.path.abspath(__file__))
TABLE = os.path.dirname(os.path.dirname(HERE))
TRIBE = {"human": ("#8494aa", "#62738b"), "goblin": ("#9a5245", "#7b3c32"), "elf": ("#6c9568", "#4a7049"),
         "dark": ("#75639a", "#514272"), "land": ("#a08555", "#765f39")}
# where a unit stands in the picture of its full card, when half a body from the middle is not right
STAND = {"elf_archer": "height:600px;top:-1px;bottom:auto;left:47%", "bat": "height:400px;bottom:14px"}
STAND_SMALL = {"elf_archer": "height:640px;top:0;bottom:auto", "bat": "height:300px;bottom:130px"}
# units/<card>/art.webp is a whole painting that needs no back: which part of it the full card and the small one show
ART = {"dragon_human": ("70% 0%/112%", "88% 30%/cover"), "dragon_elf": ("54% 10%/112%", "60% 30%/cover"),
       "dragon_goblin": ("62% 20%/112%", "70% 30%/cover"), "dragon_dark": ("60% 10%/108%", "62% 30%/cover"),
       "falcon": ("50% 40%/105%", "50% 30%/cover"),
       "balloon": ("50% 40%/105%", "50% 30%/cover"),
       "owl": ("50% 40%/105%", "50% 30%/cover"),
       "sprite": ("50% 40%/105%", "50% 30%/cover"),
       "glider": ("50% 40%/105%", "50% 30%/cover"),
       "vulture": ("50% 40%/105%", "50% 30%/cover"),
       "raven": ("50% 40%/105%", "50% 30%/cover"),
       "wisp": ("50% 40%/105%", "50% 30%/cover"),
       "paladin": ("70% 10%/115%", "50% 30%/cover"),
       "cannoneer": ("70% 5%/115%", "50% 30%/cover"),
       "duelist": ("50% 20%/115%", "50% 30%/cover"),
       "moon_priestess": ("50% 20%/115%", "50% 30%/cover"),
       "moss_bear": ("50% 20%/115%", "50% 30%/cover"),
       "thorn_lancer": ("50% 20%/115%", "50% 30%/cover"),
       "boar_rider": ("50% 20%/115%", "50% 30%/cover"),
       "tinkerer": ("50% 20%/115%", "50% 30%/cover"),
       "drummer": ("50% 20%/115%", "50% 30%/cover"),
       "headless": ("50% 20%/115%", "50% 30%/cover"),
       "necromancer": ("50% 20%/115%", "50% 30%/cover"),
       "gravekeeper": ("50% 20%/115%", "50% 30%/cover"),
       "pegasus": ("50% 30%/104%", "50% 30%/cover"),
       "ornithopter": ("50% 30%/104%", "50% 30%/cover"),
       "guardian_angel": ("50% 30%/104%", "50% 30%/cover"),
       "moth_rider": ("50% 30%/104%", "50% 30%/cover"),
       "winged_stag": ("50% 30%/104%", "50% 30%/cover"),
       "wind_elemental": ("50% 30%/104%", "50% 30%/cover"),
       "wasp_rider": ("50% 30%/104%", "50% 30%/cover"),
       "harpy": ("50% 30%/104%", "50% 30%/cover"),
       "rocket_goblin": ("50% 30%/104%", "50% 30%/cover"),
       "gargoyle": ("50% 30%/104%", "50% 30%/cover"),
       "reaper": ("50% 30%/104%", "50% 30%/cover"),
       "night_witch": ("50% 30%/104%", "50% 30%/cover"),
       "storm_mage": ("50% 0%/100%", "34% 12%/125%"),
       "butterfly_mage": ("50% 6%/100%", "50% 14%/125%"),
       "petal_queen": ("50% 2%/100%", "50% 10%/125%"),
       "rose_countess": ("50% 4%/100%", "50% 12%/125%")}
# the sixteen of 12-31 were painted wide: the full card shows all, the small one the part where the face is
ART.update({card: ("50% 0%/100%", f"{at}% 0%/cover") for card, at in {
    "sword_master": 38, "lich": 47, "rune_smith": 44, "gate_golem": 48, "net_hunter": 46, "moon_assassin": 50,
    "star_seer": 52, "crystal_unicorn": 62, "sleep_harpist": 52, "goblin_boss": 46, "two_head_troll": 50, "swamp_toad": 52,
    "trap_goblin": 50, "mask_mirror": 56, "spider_queen": 52, "plague_doctor": 50}.items()})
# title and story, rules; the kinds of cards; between the kind and the people; the end of a sentence
TONGUES = {
    "ko": ("songmyung", "notosanskr", ("땅", "유닛", "부여마법", "공격 마법"), "."),
    "en": ("songmyung", "notosanskr", ("Land", "Unit", "Enchantment", "Attack magic"), "."),
    "ja": ("notoserifjp", "notosansjp", ("土地", "ユニット", "エンチャント", "攻撃魔法"), "。"),
    "zh_CN": ("notoserifsc", "notosanssc", ("土地", "单位", "附魔", "攻击魔法"), "。"),
    "zh_TW": ("notoseriftc", "notosanstc", ("土地", "單位", "附魔", "攻擊魔法"), "。"),
    "fr": ("songmyung", "notosanskr", ("Terrain", "Unité", "Enchantement", "Magie d'attaque"), "."),
    "es": ("songmyung", "notosanskr", ("Tierra", "Unidad", "Encantamiento", "Magia de ataque"), "."),
    "de": ("songmyung", "notosanskr", ("Land", "Einheit", "Verzauberung", "Angriffszauber"), ".")}
# the strips that hold words, as [y, height]: the same as in view/worded_face.gd
CUT = {"full": [(34, 110), (586, 378)], "face": [(384, 146)]}
OTHER = """
.full .tx{word-break:normal;overflow-wrap:anywhere}.full .nm{-webkit-text-stroke-width:.6px}
.face .nm span{letter-spacing:-1px}.face .nm i{letter-spacing:0}
"""
CSS = """
body{margin:0;background:transparent;width:3100px}.full,.face{position:relative;display:inline-block;overflow:hidden;color:#241f1a;vertical-align:top}
.full{width:750px;height:1050px}.face{width:496px;height:692px}.full *,.face *{position:absolute;box-sizing:border-box}.fr{left:0;top:0;width:100%}
.bg{inset:0;background-size:cover;background-position:50% 40%}.hero{left:50%;bottom:-10px;transform:translateX(-50%);filter:drop-shadow(0 6px 14px rgba(0,0,0,.45))}
.full .nm{left:30px;top:41px;width:682px;height:94px;border-radius:10px 26px 26px 10px;background:linear-gradient(#efe9d9,#d9d0ba);border:4px solid rgba(60,50,40,.75);font:52px N;-webkit-text-stroke:1.6px #241f1a}
.full .nm span{left:126px;top:12px;white-space:nowrap;line-height:62px}.nocost.full .nm span{left:34px}
.full .art{left:46px;top:148px;width:660px;height:444px;border-radius:40px 40px 0 0;overflow:hidden;box-shadow:inset 0 0 0 3px rgba(40,30,25,.6)}.full .hero{height:432px}
.full .ty{left:32px;top:591px;width:686px;height:68px;border-radius:12px;border:4px solid rgba(50,40,35,.7);color:#fff4df;font:700 31px S;line-height:58px;padding-left:28px}.ty em{right:24px;top:9px;width:42px;height:42px;color:#fff4df}.ty svg{width:42px;height:42px}
.full .bx{left:47px;top:671px;width:656px;height:282px;border-radius:12px;background:linear-gradient(#f0ebdd,#e9dfcb);border:4px solid rgba(60,50,40,.7)}
.full .tx{left:30px;right:26px;top:14px;height:160px;display:flex;flex-direction:column;justify-content:center;font:400 34px/46px S;word-break:keep-all}.tx *{position:static!important}
.full .fl{left:30px;right:30px;top:178px;border-top:2px solid rgba(70,55,40,.35);text-align:center;font:28px/50px N;transform:skewX(-10deg);color:#5a4c3e;white-space:nowrap}.fl span{position:static!important}
.cost b,.atk b,.hp b{inset:0;display:flex;align-items:center;justify-content:center;color:#fff;font:900 62px D;paint-order:stroke;-webkit-text-stroke:11px #1a1d2a;padding-bottom:6px;letter-spacing:-2px}.cost img,.atk img,.hp img{width:100%}
.full .cost{left:12px;top:17px;width:136px;height:136px}.full .atk{left:16px;top:898px;width:140px;height:140px}.full .hp{left:594px;top:898px;width:140px;height:140px}.full .n3{font-size:52px}
.face .art{left:17px;top:17px;width:462px;height:545px;border-radius:32px 32px 6px 6px;overflow:hidden}.face .hero{height:530px;bottom:-34px}.face .bg{background-position:50% 50%}
.face .nm{left:16px;top:500px;width:464px;height:176px;border-radius:16px;background:linear-gradient(#f5f0e3,#e2dac6);border:4px solid rgba(60,50,40,.55);color:#17120d}.face .nm span{left:50%;top:6px;transform:translateX(-50%);white-space:nowrap;letter-spacing:-3px;font:900 84px/92px S}.face .nm i{left:50%;top:99px;transform:translateX(-50%);white-space:nowrap;letter-spacing:-1px;font:800 58px/64px S;color:#6d2413}
.full .sg{right:20px;top:20px;width:136px;height:136px;filter:drop-shadow(0 3px 4px rgba(0,0,0,.6))}.face .sg{right:6px;top:6px;width:132px;height:132px;filter:drop-shadow(0 3px 4px rgba(0,0,0,.6))}
.face .cost{left:-2px;top:-2px;width:178px;height:178px}.face .atk{left:0;top:330px;width:178px;height:178px}.face .hp{right:0;top:330px;width:178px;height:178px}.face b{font-size:88px;-webkit-text-stroke-width:16px}.face .n3{font-size:74px;letter-spacing:-5px}
"""
# long names grow smaller until they fit; a rule or a story that does not fit is an error, not a cut
FIT = """document.fonts.ready.then(()=>{
const shrink=(q,px,wide)=>document.querySelectorAll(q).forEach(s=>{while(s.offsetWidth>wide&&px>20)s.style.fontSize=--px+'px'});
document.querySelectorAll('.signed .nm span').forEach(s=>{let f=52;while(s.offsetWidth>432)s.style.fontSize=--f+'px'});
document.querySelectorAll('.face .nm span').forEach(s=>{let f=84;while(s.offsetWidth>444)s.style.fontSize=--f+'px'});
document.querySelectorAll('.face .nm i').forEach(s=>{let f=58;while(s.offsetWidth>444)s.style.fontSize=--f+'px'});
document.querySelectorAll('.fl span').forEach(s=>{let f=28;while(s.offsetWidth>586)s.parentNode.style.fontSize=--f+'px'});
document.querySelectorAll('.other .tx').forEach(t=>{let f=34;while(t.scrollHeight>t.clientHeight+1&&f>25){t.style.fontSize=--f+'px';t.style.lineHeight=Math.round(f*1.3)+'px'}});
window.bad=[...document.querySelectorAll('.full')].filter(c=>{const t=c.querySelector('.tx');return t.scrollHeight>t.clientHeight+1}).map(c=>c.id);window.ok=1})"""
SHOOT = """const {chromium}=require('playwright');(async()=>{const b=await chromium.launch({args:['--allow-file-access-from-files']});
const p=await b.newPage({viewport:{width:3100,height:1200}});await p.goto('file://'+process.argv[2]+'/cards.html');await p.waitForFunction('window.ok');
const bad=await p.evaluate(()=>window.bad);if(bad.length)console.log('TOO LONG '+bad);
for(const e of await p.$$('.full,.face'))await e.screenshot({path:process.argv[2]+'/'+await e.getAttribute('id')+'.png',omitBackground:true});await b.close()})()"""

SHOP = json.load(open(f"{TABLE}/data/shop.json"))
SAID = json.load(open(f"{TABLE}/data/tongues/words.json"))


def grade(card):
    return 3 if card in SHOP["legend"] else 2 if card in SHOP["epic"] else 1 if card in SHOP["rare"] else 0


def one(card, rules, words, tongue):
    land = card.startswith("land_")
    d = rules["cards"][card]
    unit, aura = bool(d.get("hp")), bool(d.get("aura"))
    tribe = "land" if land else d.get("tribe") or "goblin"
    ground, body, charm, spell = TONGUES[tongue][2]
    people = "" if land else rules["tribes"][tribe]
    if tongue != "ko":
        people = SAID.get(people, [""] * 7)[list(TONGUES).index(tongue) - 1]
    kind = ground if land else f"{body if unit else charm} — {people}" if unit or aura else spell
    if d.get("fly"):
        kind += " · " + ("공중" if tongue == "ko" else SAID["공중"][list(TONGUES).index(tongue) - 1])
    text = d["text"]
    if aura and tongue == "ko":
        text = text.split("부여마법, ")[1].replace("초: ", "초 동안 ", 1)
    text = words[card].get("text", text)
    text += "" if text[-1] in ".%。" else TONGUES[tongue][3]
    name = d["name"] if tongue == "ko" else words[card]["name"]
    other = "" if tongue == "ko" else " other"
    sign = open(f"{TABLE}/art/icons/{'land' if land else tribe if unit or aura else 'fire'}.svg").read()
    # units and enchantments carry the sign of their people at the top right; the others keep the small one beside their kind
    badge = f'<svg class="sg"><use href="#s_{tribe}"/></svg>' if unit or aura else ""
    small = "" if badge else f"<em>{sign}</em>"
    if unit:
        back, hero = f"{HERE}/frame/back_{tribe}.jpg", f'<img class="hero" style="%s" src="{TABLE}/units/{card}/hero.webp">'
    else:
        back, hero = f"{TABLE}/art/cards/{card}.jpg", ""
    art = small_art = f'<div class="bg" style="background-image:url({back})"></div>'
    whole = f"{TABLE}/units/{card}/art.webp"
    if unit and os.path.exists(whole):
        hero = ""
        art, small_art = (f'<div class="bg" style="background:url({whole}) {at}"></div>' for at in ART[card])
        if grade(card) == 3:  # its picture runs on under the name: the painting begins below it, so that no head is hidden
            across, large = ART[card][0].split(" ")[0], ART[card][0].split("/")[1]
            art = f'<div class="bg" style="background:url({whole}) {across} 132px/{large} no-repeat,url({whole}) 50% 0%/cover"></div>'
        if os.path.exists(f"{TABLE}/units/{card}/wide.webp"):  # the same painting made broad: head to waist fits the full card's low window
            art = f'<div class="bg" style="background:url({TABLE}/units/{card}/wide.webp) 50% 0%/cover"></div>'
            small_art = art.replace("50% 0%", ART[card][1].split("/")[0])
    cost = "" if land else f'<div class="cost"><img src="{HERE}/frame/hex.svg"><b>{d["cost"]}</b></div>'
    stats = f'<div class="atk"><img src="{HERE}/frame/atk.png"><b>{round(d["show"] / 10)}</b></div>' if d.get("show") else ""
    if unit:
        hp = round(d["hp"] / 10)
        stats += f'<div class="hp"><img src="{HERE}/frame/hp.png"><b class="n{len(str(hp))}">{hp}</b></div>'
    w = words[card]
    key = f'<b>{w["key"]}</b>' if "key" in w else ""
    frame = f"{HERE}/frame/{'full' if unit else 'spell' if d.get('show') else 'magic'}_{tribe}.webp"
    g = grade(card)
    full = f'''<div class="full g{g}{other}{" nocost" if land else " signed" if badge else ""}" id="full_{card}"><img class="fr" src="{frame}"><div class="art">{art}{hero % STAND.get(card, "") if hero else ""}</div>{grades.deco(g, True)}<div class="nm"><span>{name}</span></div>
<div class="ty" style="background:linear-gradient({TRIBE[tribe][0]},{TRIBE[tribe][1]})">{kind}{small}</div>
<div class="bx"><div class="tx">{key}<p style="margin:0">{text}</p></div><div class="fl"><span>{w["story"]}</span></div></div>{cost}{stats}{badge}</div>'''
    face = f'''<div class="face g{g}" id="face_{card}"><img class="fr" src="{HERE}/frame/small_{tribe}.webp"><div class="art">{small_art}{hero % STAND_SMALL.get(card, "") if hero else ""}</div>{grades.deco(g, False)}
<div class="nm"><span>{name}</span><i>{w["short"]}</i></div>{cost}{stats}{badge}</div>'''
    return full + face


def main():
    fonts = os.path.abspath(sys.argv[1])
    rules = json.load(open(f"{TABLE}/data/rules.json"))
    rest = sys.argv[2:]
    tongue = rest.pop(0).split("=")[1] if rest and rest[0].startswith("tongue=") else "ko"
    words = json.load(open(f"{HERE}/words.json" if tongue == "ko" else f"{HERE}/words.{tongue}.json"))
    cards = rest or list(rules["cards"])
    faces = "".join(f"@font-face{{font-family:{n};src:url({fonts}/{f}.ttf);font-weight:{w}}}" for n, f, w in
                    (("N", TONGUES[tongue][0], "400" if TONGUES[tongue][0] == "songmyung" else "200 900"), ("D", "notoserifkr", "200 900"), ("S", TONGUES[tongue][1], "100 900")))
    faces += f"@font-face{{font-family:N;src:url({TABLE}/fonts/lat_serif.otf);unicode-range:U+A0-24F}}" if TONGUES[tongue][0] == "songmyung" else ""
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(lambda some: paint(some, rules, words, faces, tongue), filter(None, (cards[i::4] for i in range(4)))))
    # what stands on each picture, so that tests/run_tests.gd can tell when a card changed and its picture did not
    file = f"{TABLE}/art/cards/painted.json" if tongue == "ko" else f"{TABLE}/art/cards/{tongue}/painted.json"
    painted = json.load(open(file)) if os.path.exists(file) else {}
    painted.update({c: said(rules["cards"][c]) + ("" if tongue == "ko" else "|" + "|".join(words[c][k] for k in ("name", "short", "story", "text"))) for c in cards})
    with open(file, "w") as f:
        f.write("{\n" + ",\n".join(f"{json.dumps(c)}: {json.dumps(painted[c], ensure_ascii=False)}" for c in rules["cards"] if c in painted) + "\n}\n")
    print(len(cards), "cards")


def said(d):
    return "|".join([d["name"], str(d["cost"]), str(round(d.get("show", 0) / 10)), str(round(d.get("hp", 0) / 10)), d["text"]])


def paint(cards, rules, words, faces, tongue):
    from PIL import Image
    with tempfile.TemporaryDirectory() as tmp:
        with open(f"{tmp}/cards.html", "w") as f:
            f.write(f"<meta charset=utf8><style>{faces}{CSS}{grades.CSS}{"" if tongue == "ko" else OTHER}</style>{open(HERE + '/frame/signs.svg').read()}" + "".join(one(c, rules, words, tongue) for c in cards) + f"<script>{FIT}</script>")
        with open(f"{tmp}/shoot.cjs", "w") as f:
            f.write(SHOOT)
        out = subprocess.run(["node", f"{tmp}/shoot.cjs", tmp], check=True, capture_output=True, text=True).stdout
        if out:
            sys.exit(out)
        for c in cards:
            unit = bool(rules["cards"][c].get("hp"))
            for kind in ("full", "face"):
                im = Image.open(f"{tmp}/{kind}_{c}.png")
                if kind == "face":
                    im = im.resize((384, 536), Image.LANCZOS)
                if tongue != "ko":
                    strips = Image.new("RGBA", (im.width, sum(high for _, high in CUT[kind])))
                    at = 0
                    for y, high in CUT[kind]:
                        strips.paste(im.crop((0, y, im.width, y + high)), (0, at))
                        at += high
                    os.makedirs(f"{TABLE}/art/cards/{tongue}", exist_ok=True)
                    strips.save(f"{TABLE}/art/cards/{tongue}/{c}_{kind}.webp", quality=88, method=6)
                    continue
                im.save(f"{TABLE}/units/{c}/{kind}.webp" if unit else f"{TABLE}/art/cards/{c}_{kind}.webp", quality=90, method=6)


main()
