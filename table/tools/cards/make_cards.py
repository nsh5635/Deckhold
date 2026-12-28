#!/usr/bin/env python3
"""Paints every card in the frame of 12-23: full.webp (750x1050, all its words) and face.webp (384x536, for the hand).

  python3 table/tools/cards/make_cards.py <folder with the fonts> [card ...]

Units go to units/<card>/ and stay out of git like their other pictures; lands and magic go to art/cards/<card>_full.webp
and _face.webp. Numbers, names and rules come from data/rules.json, the short words and the stories from words.json.
Fonts, all OFL, from github.com/google/fonts: songmyung.ttf, notoserifkr.ttf, notosanskr.ttf. Needs Playwright's Chromium.
"""
import json, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
TABLE = os.path.dirname(os.path.dirname(HERE))
TRIBE = {"human": ("#8494aa", "#62738b"), "goblin": ("#9a5245", "#7b3c32"), "elf": ("#6c9568", "#4a7049"),
         "dark": ("#75639a", "#514272"), "land": ("#a08555", "#765f39")}
# where a unit stands in the picture of its full card, when half a body from the middle is not right
STAND = {"elf_archer": "height:600px;top:-1px;bottom:auto;left:47%", "bat": "height:400px;bottom:14px"}
STAND_SMALL = {"elf_archer": "height:640px;top:0;bottom:auto", "bat": "height:300px;bottom:130px"}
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
window.bad=[...document.querySelectorAll('.full')].filter(c=>{const t=c.querySelector('.tx');return t.scrollHeight>t.clientHeight+1}).map(c=>c.id);window.ok=1})"""
SHOOT = """const {chromium}=require('playwright');(async()=>{const b=await chromium.launch({args:['--allow-file-access-from-files']});
const p=await b.newPage({viewport:{width:3100,height:1200}});await p.goto('file://'+process.argv[2]+'/cards.html');await p.waitForFunction('window.ok');
const bad=await p.evaluate(()=>window.bad);if(bad.length)console.log('TOO LONG '+bad);
for(const e of await p.$$('.full,.face'))await e.screenshot({path:process.argv[2]+'/'+await e.getAttribute('id')+'.png',omitBackground:true});await b.close()})()"""


def one(card, rules, words):
    land = card.startswith("land_")
    d = rules["cards"][card]
    unit, aura = bool(d.get("hp")), bool(d.get("aura"))
    tribe = "land" if land else d.get("tribe") or "goblin"
    kind = "땅" if land else ("유닛 — " if unit else "부여마법 — ") + rules["tribes"][tribe] if unit or aura else "스킬"
    text = d["text"]
    if aura:
        text = text.split("부여마법, ")[1].replace("초: ", "초 동안 ", 1)
    text = words[card].get("text", text)
    text += "" if text[-1] in ".%" else "."
    sign = open(f"{TABLE}/art/icons/{'land' if land else tribe if unit or aura else 'fire'}.svg").read()
    # units and enchantments carry the sign of their people at the top right; the others keep the small one beside their kind
    badge = f'<svg class="sg"><use href="#s_{tribe}"/></svg>' if unit or aura else ""
    small = "" if badge else f"<em>{sign}</em>"
    if unit:
        back, hero = f"{HERE}/frame/back_{tribe}.jpg", f'<img class="hero" style="%s" src="{TABLE}/units/{card}/hero.webp">'
    else:
        back, hero = f"{TABLE}/art/cards/{card}.jpg", ""
    art = f'<div class="bg" style="background-image:url({back})"></div>'
    cost = "" if land else f'<div class="cost"><img src="{HERE}/frame/hex.svg"><b>{d["cost"]}</b></div>'
    stats = f'<div class="atk"><img src="{HERE}/frame/atk.png"><b>{round(d["show"] / 10)}</b></div>' if d.get("show") else ""
    if unit:
        hp = round(d["hp"] / 10)
        stats += f'<div class="hp"><img src="{HERE}/frame/hp.png"><b class="n{len(str(hp))}">{hp}</b></div>'
    w = words[card]
    key = f'<b>{w["key"]}</b>' if "key" in w else ""
    frame = f"{HERE}/frame/{'full' if unit else 'spell' if d.get('show') else 'magic'}_{tribe}.webp"
    full = f'''<div class="full{" nocost" if land else " signed" if badge else ""}" id="full_{card}"><img class="fr" src="{frame}"><div class="nm"><span>{d["name"]}</span></div>
<div class="art">{art}{hero % STAND.get(card, "") if hero else ""}</div><div class="ty" style="background:linear-gradient({TRIBE[tribe][0]},{TRIBE[tribe][1]})">{kind}{small}</div>
<div class="bx"><div class="tx">{key}<p style="margin:0">{text}</p></div><div class="fl"><span>{w["story"]}</span></div></div>{cost}{stats}{badge}</div>'''
    face = f'''<div class="face" id="face_{card}"><img class="fr" src="{HERE}/frame/small_{tribe}.webp"><div class="art">{art}{hero % STAND_SMALL.get(card, "") if hero else ""}</div>
<div class="nm"><span>{d["name"]}</span><i>{w["short"]}</i></div>{cost}{stats}{badge}</div>'''
    return full + face


def main():
    fonts = os.path.abspath(sys.argv[1])
    rules = json.load(open(f"{TABLE}/data/rules.json"))
    words = json.load(open(f"{HERE}/words.json"))
    cards = sys.argv[2:] or list(rules["cards"])
    faces = "".join(f"@font-face{{font-family:{n};src:url({fonts}/{f}.ttf);font-weight:{w}}}" for n, f, w in
                    (("N", "songmyung", "400"), ("D", "notoserifkr", "200 900"), ("S", "notosanskr", "100 900")))
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(lambda some: paint(some, rules, words, faces), filter(None, (cards[i::4] for i in range(4)))))
    # what stands on each picture, so that tests/run_tests.gd can tell when a card changed and its picture did not
    file = f"{TABLE}/art/cards/painted.json"
    painted = json.load(open(file)) if os.path.exists(file) else {}
    painted.update({c: said(rules["cards"][c]) for c in cards})
    with open(file, "w") as f:
        f.write("{\n" + ",\n".join(f"{json.dumps(c)}: {json.dumps(painted[c], ensure_ascii=False)}" for c in rules["cards"] if c in painted) + "\n}\n")
    print(len(cards), "cards")


def said(d):
    return "|".join([d["name"], str(d["cost"]), str(round(d.get("show", 0) / 10)), str(round(d.get("hp", 0) / 10)), d["text"]])


def paint(cards, rules, words, faces):
    from PIL import Image
    with tempfile.TemporaryDirectory() as tmp:
        with open(f"{tmp}/cards.html", "w") as f:
            f.write(f"<meta charset=utf8><style>{faces}{CSS}</style>{open(HERE + '/frame/signs.svg').read()}" + "".join(one(c, rules, words) for c in cards) + f"<script>{FIT}</script>")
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
                im.save(f"{TABLE}/units/{c}/{kind}.webp" if unit else f"{TABLE}/art/cards/{c}_{kind}.webp", quality=90, method=6)


main()
