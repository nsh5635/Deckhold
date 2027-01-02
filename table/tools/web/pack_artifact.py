#!/usr/bin/env python3
"""Turns a Godot web export into files that a claude.ai artifact can serve.

Usage: pack_artifact.py <export folder> <output folder> [opening film.mp4]
Artifacts limit each file to 32 MiB and do not know .wasm/.pck, so those are
cut into .bin parts that the page joins again.
"""
import json
import pathlib
import shutil
import sys

PART = 16 * 1024 * 1024
SEARCH = ("A portrait card and land battle on a 3D table, playable in the browser. Drag cards from the hand onto your "
          "lands to send units at the other side's deck; drag the table to tilt the camera, pinch to come closer. "
          "Painted storybook lands, a candle, a knight, an elf archer, an ogre and a vampire.")
SHIM = """<script>
{ // index.wasm and index.pck are stored in parts: join them as one download
const parts = %s, real = window.fetch.bind(window);
window.fetch = (what, options) => {
	const name = String(what.url || what).split('/').pop().split('?')[0];
	if (!parts[name]) return real(what, options);
	const list = parts[name].slice();
	let reader = null;
	return Promise.resolve(new Response(new ReadableStream({
		async pull(out) {
			for (;;) {
				if (!reader) {
					if (!list.length) return out.close();
					const file = list.shift(), got = await real(file);
					if (!got.ok) throw new Error(file + ' ' + got.status);
					reader = got.body.getReader();
				}
				const { done, value } = await reader.read();
				if (!done) return out.enqueue(value);
				reader = null;
			}
		},
	}), { status: 200, headers: { 'content-type': name.endsWith('.wasm') ? 'application/wasm' : 'application/octet-stream' } }));
};
}
</script>"""


NOTE = """<p id="wait" style="position:fixed;left:0;right:0;bottom:12%;margin:0;text-align:center;color:#e9dcc0;font:16px/1.5 sans-serif;pointer-events:none">게임을 받는 중입니다</p>
<script>
{ // goes away with Godot's own bar
const wait = document.getElementById('wait'), bar = document.getElementById('status');
const look = setInterval(() => {
	if (!bar.isConnected || bar.style.visibility === 'hidden') { clearInterval(look); wait.remove(); }
}, 200);
}
</script>
"""


def swap(text, old, new):
    if text.count(old) != 1:
        sys.exit(f"the Godot page changed: expected one {old!r}")
    return text.replace(old, new)


def main():
    src, out = map(pathlib.Path, sys.argv[1:3])
    film = pathlib.Path(sys.argv[3]) if len(sys.argv) > 3 else None
    out.mkdir(parents=True)
    names = {}
    if film:  # whole and under its own name: artifacts take no film in parts
        if film.stat().st_size > 32 * 1024 * 1024:
            sys.exit(f"{film} is over 32 MiB")
        shutil.copy(film, out / "opening.mp4")
    for name in ("index.wasm", "index.pck"):
        data = (src / name).read_bytes()
        names[name] = []
        for i in range(0, len(data), PART):
            part = f"{name.replace('.', '-')}-{i // PART}.bin"
            (out / part).write_bytes(data[i:i + PART])
            names[name].append(part)
    for name in ("index.js", "index.audio.worklet.js", "index.audio.position.worklet.js", "index.png", "index.icon.png", "index.apple-touch-icon.png"):
        shutil.copy(src / name, out / name)
    page = (src / "index.html").read_text()
    page = swap(page, "<title>Deckhold Table</title>",
                f'<title>DECKHOLD</title>\n<meta name="claude:search" content="{SEARCH}">\n' + SHIM % json.dumps(names)
                + (f"\n<script>\n{(pathlib.Path(__file__).parent / 'film.js').read_text()}</script>" if film else ""))
    page = swap(page, "</body>", NOTE + "</body>")
    (out / "index.html").write_text(page)


main()
