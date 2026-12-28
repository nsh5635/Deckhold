#!/usr/bin/env python3
"""Makes the gothic frames, packs, wares, painted icons and tribe signs small enough for a phone: art/goth and art/ui/altar.jpg.

  python3 table/tools/goth_art.py <drafts of the shop> <drafts of the pack opening> <drafts of the icons>

The three folders are in the project folder, not in git. Needs Pillow, numpy and Playwright's Chromium.
"""
import os, subprocess, sys, tempfile
import numpy as np
from PIL import Image, ImageFilter

TABLE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = f"{TABLE}/art/goth"
SHOP, OPEN, ICONS = (os.path.abspath(p) for p in sys.argv[1:4])
W = f"{SHOP}/만든방법/w"
SIGNS = f"{OPEN}/만든방법/signs.svg"
HUE = {"any": "#8f8f96", "human": "#4f78b4", "elf": "#2f8a4a", "goblin": "#b63a24", "dark": "#7443b8"}
SHOOT = """const {chromium}=require('playwright');(async()=>{const b=await chromium.launch({args:['--allow-file-access-from-files']});
const p=await b.newPage({viewport:{width:1000,height:1000}});await p.goto('file://'+process.argv[2]+'/a.html');await p.waitForLoadState('networkidle');await p.evaluate(()=>document.fonts.ready);
for(const e of await p.$$('[id]'))if(await e.getAttribute('class')==='shot')await e.screenshot({path:process.argv[2]+'/'+await e.getAttribute('id')+'.png',omitBackground:true});await b.close()})()"""


def keep(im, name, quality=88):
    im.save(f"{OUT}/{name}.webp", quality=quality, method=6)


def small(path, name, wide=0, high=0):
    im = Image.open(path)
    k = min(wide / im.width if wide else 9, high / im.height if high else 9, 1)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    keep(im, name)
    return im


def painted():
    """The packs and the signs, drawn by the browser from the same parts as in the draft"""
    sign = lambda n, s, at: f'<svg style="position:absolute;{at};filter:drop-shadow(0 2px 3px #000a)" width="{s}" height="{s}"><use href="#s_{n}"/></svg>'
    page = f"""<meta charset=utf8><style>@font-face{{font-family:L;src:url({W}/almendra_bold.ttf)}}body{{margin:0;background:transparent}}.shot{{position:relative;display:inline-block;overflow:hidden}}
.shot>*{{position:absolute}}.shot>img{{left:0;top:0;width:100%;height:100%}}.p{{width:450px;height:690px;isolation:isolate}}.tint{{inset:0;mix-blend-mode:color;opacity:.92;-webkit-mask:url({W}/pack.png) 0 0/100% 100%}}
.arch{{inset:0;-webkit-mask:url({W}/pack_in.png) 0 0/100% 100%;opacity:.85}}em{{font:39.600px L;left:0;right:0;text-align:center;top:77.500%;color:#ffe6a8;letter-spacing:.04em;text-shadow:0 2px 4px #000}}.s{{width:200px;height:200px}}</style>{open(SIGNS).read()}"""
    for k, hue in HUE.items():
        inner = sign(k, 234, "left:24%;top:42%") if k != "any" else "".join(sign(n, 121.5, f"left:{x}%;top:{y}%") for n, x, y in
            (("human", 21.5, 37), ("elf", 51.5, 37), ("goblin", 21.5, 57), ("dark", 51.5, 57)))
        tint = "" if k == "any" else f'<i class="tint" style="background:{hue}"></i>'
        page += f'''<div class="shot" id="pack_{k}"><div class="p"><img style="position:absolute;width:100%;height:100%" src="{W}/pack.png">{tint}<i class="arch" style="position:absolute;background:radial-gradient(ellipse at 50% 45%,{hue},#0b0a10 95%)"></i>
<img style="position:absolute;width:100%;height:100%" src="{W}/pack_gold.png">{inner}<em style="position:absolute">DECKHOLD</em></div></div>'''.replace('class="p"', 'class="p" style="position:relative"').replace('class="tint" style="', 'class="tint" style="position:absolute;')
        if k != "any":
            page += f'<div class="shot" id="sign_{k}"><div class="s" style="position:relative">{sign(k, 192, "left:4px;top:4px")}</div></div>'
    with tempfile.TemporaryDirectory() as tmp:
        open(f"{tmp}/a.html", "w").write(page)
        open(f"{tmp}/a.cjs", "w").write(SHOOT)
        subprocess.run(["node", f"{tmp}/a.cjs", tmp], check=True)
        for k in HUE:
            keep(Image.open(f"{tmp}/pack_{k}.png"), f"pack_{k}")
            if k != "any":
                keep(Image.open(f"{tmp}/sign_{k}.png").resize((144, 144), Image.LANCZOS), f"sign_{k}")


def icon(korean, name):
    im = small(f"{ICONS}/아이콘/{korean}.png", f"nav_{name}", 192, 192)
    # soft light round the outline, white, for the pressed icon: drawn under it, a third larger
    wide = Image.new("L", (256, 256))
    wide.paste(im.getchannel("A"), ((256 - im.width) // 2, (256 - im.height) // 2))
    glow = wide.filter(ImageFilter.MaxFilter(13)).filter(ImageFilter.GaussianBlur(13)).resize((128, 128), Image.LANCZOS)
    keep(Image.merge("RGBA", [Image.new("L", (128, 128), 255)] * 3 + [glow]), f"glow_{name}", 80)


def light(path, name, size):
    """A grey picture as white light: how bright it is becomes how much of it is seen"""
    g = Image.open(path).convert("L").resize(size, Image.LANCZOS)
    keep(Image.merge("RGBA", [Image.new("L", size, 255)] * 3 + [g]), name, 80)


def petal():
    """Old hand-made glass: waves, seeds and streaks, brighter towards one side"""
    rng = np.random.default_rng(7)
    w, h = 128, 256
    y, x = np.mgrid[0:h, 0:w]
    noise = lambda blur: np.asarray(Image.fromarray(rng.integers(0, 255, (h, w), np.uint8)).filter(ImageFilter.GaussianBlur(blur)), float)
    even = lambda a: (a - a.min()) / (a.max() - a.min())
    v = 0.56 + 0.24 * (even(noise(9)) - 0.5) * 2 + 0.1 * np.sin(y / 9 + 5 * even(noise(12)) + x / 40) + 0.16 * (1 - x / w)
    v += 0.3 * np.exp(-((x - 34 - 7 * np.sin(y / 37)) / 5.0) ** 2) + 0.12 * np.exp(-((x - 88 - 5 * np.sin(y / 23)) / 3.0) ** 2)
    for _ in range(26):
        cx, cy, r = rng.integers(0, w), rng.integers(0, h), rng.uniform(1.4, 3.6)
        d = np.hypot(x - cx, y - cy)
        v += 0.35 * np.exp(-((d - r) / 0.9) ** 2) - 0.12 * (d < r)
    keep(Image.fromarray((np.clip(v, 0.2, 1) * 255).astype(np.uint8)).convert("RGB"), "petal")


def light_dot():
    """Soft light round a point that is quite gone before the edge"""
    y, x = np.mgrid[0:128, 0:128]
    k = np.clip(1 - np.hypot(x - 63.5, y - 63.5) / 62, 0, 1)
    a = 0.55 * k ** 2 + 0.45 * k ** 5
    keep(Image.fromarray(np.dstack([np.full((128, 128, 3), 255), a * 255]).astype(np.uint8), "RGBA"), "light", 95)


os.makedirs(OUT, exist_ok=True)
light_dot()
small(f"{W}/frame.png", "frame", 406)
small(f"{W}/plate_f.png", "plate", 305)
small(f"{W}/button_f.png", "button", 305)
small(f"{W}/round.png", "round", 192)
small(f"{W}/pass.png", "pass", 230)
Image.open(f"{W}/nav.jpg").resize((880, 238), Image.LANCZOS).point(lambda v: min(255, max(0, round((v * 0.74 - 128) * 1.08 + 128)))).save(f"{OUT}/nav.webp", quality=88, method=6)
for ware in ("gem1", "gem2", "gem3", "coin1", "coin3"):
    small(f"{W}/{ware}.png", ware, 312, 252)
light(f"{W}/glass.png", "glass", (194, 265))
for korean, name in (("상점", "shop"), ("컬렉션", "army"), ("전투", "battle"), ("시즌", "season"), ("소셜", "social")):
    icon(korean, name)
painted()
petal()
Image.open(f"{W}/altar.jpg").resize((880, 1912), Image.LANCZOS).save(f"{TABLE}/art/ui/altar.jpg", quality=86)
Image.open(f"{OPEN}/카드뒷면.png").save(f"{TABLE}/art/card_back.png")
