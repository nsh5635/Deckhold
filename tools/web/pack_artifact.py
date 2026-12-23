#!/usr/bin/env python3
"""Turns a build.sh folder into one that a claude.ai artifact can serve.

Usage: pack_artifact.py <build folder> <output folder>
Artifacts limit each file to 32 MiB and do not know .wasm/.pck, so those are
cut into .bin parts that the page joins again. Sound is off (the game has none).
"""
import json
import pathlib
import shutil
import sys

PART = 16 * 1024 * 1024
SEARCH = ("Deckhold, a portrait card and castle battle game in 3D that runs in the browser. "
          "Drag cards from the fan at the bottom onto the field to send units at the enemy castle. "
          "A test build with a frame-rate read-out at the top; tap it to change picture quality.")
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


def swap(text, old, new):
    if text.count(old) != 1:
        sys.exit(f"the Godot page changed: expected one {old!r}")
    return text.replace(old, new)


def main():
    src, out = map(pathlib.Path, sys.argv[1:])
    out.mkdir(parents=True)
    names = {}
    for name in ("index.wasm", "index.pck"):
        data = (src / name).read_bytes()
        names[name] = []
        for i in range(0, len(data), PART):
            part = f"{name.replace('.', '-')}-{i // PART}.bin"
            (out / part).write_bytes(data[i:i + PART])
            names[name].append(part)
    for name in ("index.js", "index.png", "index.icon.png", "index.apple-touch-icon.png"):
        shutil.copy(src / name, out / name)
    page = (src / "index.html").read_text()
    page = swap(page, "<title>Deckhold</title>",
                f'<title>덱홀드</title>\n<meta name="claude:search" content="{SEARCH}">\n' + SHIM % json.dumps(names))
    page = swap(page, "content+=', viewport-fit=cover'", "content+=''")
    page = swap(page, '"args":[]', '"args":["--audio-driver","Dummy"]')
    (out / "index.html").write_text(page)


main()
