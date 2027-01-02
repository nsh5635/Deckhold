// The opening film of the browser version: an mp4 that the browser itself plays over the game's canvas, far sharper than the
// Theora which is all that Godot can play. Silent: its sound comes from the game, with the game's own volume, and a silent film may start without a touch.
// ui/web_film.gd speaks with it. state: idle, loading, ready, playing, over, broken
{
	const v = document.createElement('video'), word = document.createElement('p');
	v.muted = true; v.playsInline = true; v.setAttribute('playsinline', ''); v.preload = 'auto';
	const all = 'position:fixed;inset:0;width:100%;height:100%;background:#000;pointer-events:none;transition:opacity .9s;';
	v.style.cssText = all + 'display:none';
	word.style.cssText = 'position:fixed;left:0;right:0;bottom:36px;margin:0;text-align:center;font:600 16px/1.5 sans-serif;color:#f3e6c8;text-shadow:0 0 5px #000,0 0 5px #000;pointer-events:none;display:none';
	const film = window.deckFilm = {
		state: 'idle',
		load() {
			if (film.state !== 'idle') return;
			film.state = 'loading';
			fetch('opening.mp4').then(r => r.ok ? r.blob() : Promise.reject(r.status)).then(b => {
				v.src = URL.createObjectURL(new Blob([b], { type: 'video/mp4' }));
				v.load();
			}).catch(() => { v.src = 'opening.mp4'; v.load(); }); // the page may not fetch it: then the player may
		},
		show(most) { // most: how much slimmer or wider than the film the screen may be before dark bars are better than cut edges
			const a = innerWidth / 1080, b = innerHeight / 1920;
			v.style.objectFit = Math.max(a, b) / Math.min(a, b) <= most ? 'cover' : 'contain';
			v.style.opacity = 1; v.style.display = 'block'; v.currentTime = 0;
			v.play().then(() => { film.state = 'playing'; }, () => { film.state = 'broken'; film.hide(); });
		},
		sound: { looks: 0, off: 0, most: 0 },
		late(by) { const s = film.sound; s.looks++; s.most = Math.max(s.most, Math.abs(by)); if (Math.abs(by) > 0.12) s.off++; },
		at() { return v.currentTime; },
		say(text, strong) { word.textContent = text; word.style.opacity = strong; word.style.display = strong > 0.01 ? 'block' : 'none'; },
		hide() { // the last picture melts into what the game shows by now
			v.pause(); word.style.display = 'none'; v.style.opacity = 0;
			setTimeout(() => { if (v.paused) v.style.display = 'none'; }, 950);
			if (film.state !== 'broken') film.state = 'ready';
		},
	};
	v.addEventListener('canplay', () => { if (film.state === 'loading') film.state = 'ready'; });
	v.addEventListener('ended', () => { film.state = 'over'; });
	v.addEventListener('error', () => { film.state = 'broken'; film.hide(); });
	document.addEventListener('DOMContentLoaded', () => document.body.append(v, word));
}
