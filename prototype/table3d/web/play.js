// The hand, the mana, the buttons and the words of the card table: everything a person touches.
// scene.js draws the table and gives `t`; the rules are in sim.js. Laid out like the 2D prototype (../../card_table/ui.js).
/* global Sim */
const $ = id => document.getElementById(id), { CARDS, TPS } = Sim;
const OWN = { name: '3D 캐릭터', text: '3D로 움직이는 네 명이 모두 있는 섞은 덱', cards: ['mace_knight', 'elf_archer', 'bone_ogre', 'vampire', 'pikeman', 'scout', 'zombie', 'firestorm', 'ward', 'longshot', 'leech'] };
const LAND = { wheat: '#8f7434', forest: '#33604a', canyon: '#8e4732', ice: '#4d7f94', swamp: '#5b4a78' }, TRIBE = { human: '#3f5f86', elf: '#1d6f62', goblin: '#6d6a14', dark: '#5c4191' };
const HAND = Sim.HAND, CARD_W = 84, STEP = 62;
const time = n => { const s = Math.max(0, Math.floor(n / TPS)); return `${s / 60 | 0}:${String(s % 60).padStart(2, '0')}`; };

export function people(t) {
  const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
  let picked = 'own', tableNo = 0, dial = 0, dialTo = 0, chosen = -1, press = null, note = null, noteT = 0, bannerT = 0, cards = [], slots = [], running = false, last = 0;
  const screens = ['start', 'pause', 'end'], show = id => { for (const s of screens) $(s).hidden = s !== id; $('dock').hidden = $('top').hidden = !t.playing; $('views').hidden = t.playing || id !== null; };
  const open = () => screens.some(s => !$(s).hidden), say = text => { note = text; noteT = 1.8; };
  const banner = (team, big, small) => { $('banner').dataset.team = team; $('banner').innerHTML = `<b>${big}</b><span>${small}</span>`; $('banner').hidden = false; bannerT = 2.6; };

  // ---- before the match
  const deckOf = id => id === 'own' ? OWN.cards : Sim.READY[id], bond = id => { const B = Sim.BONDS[id]; return `${B.name}: ${B.text} ${B.gain.map(v => (id === 'human' ? '-' : '+') + Math.round(v * 100) + '%').join(', ')}`; };
  function choose() {
    $('decks').innerHTML = ['own', ...Object.keys(Sim.TRIBES)].map(id => `<button id="deck-${id}" data-d="${id}" aria-pressed="${id === picked}">${id === 'own' ? OWN.name : Sim.TRIBES[id]}</button>`).join('');
    $('deckinfo').innerHTML = `<b>${picked === 'own' ? OWN.text : `${Sim.TRIBES[picked]}이 모이면 ${bond(picked)}`}</b><br>${deckOf(picked).map(id => CARDS[id].name).join(', ')}. 땅은 소나무 숲, 밀밭, 보랏빛 늪.`;
  }
  $('decks').onclick = e => { const b = e.target.closest('button'); if (b) { picked = b.dataset.d; choose(); $(b.id).focus({ preventScroll: true }); } };
  $('foes').innerHTML = Sim.TABLES.map((q, i) => `<button data-n="${i}"><b>${q.name}</b><span>${['쉬움', '보통', '어려움'][i]}, 상대는 ${Sim.TRIBES[q.ai.foe]}</span></button>`).join('');
  function begin(n) { tableNo = n; t.freeze(false); t.start(Sim.TABLES[n], [...deckOf(picked).slice(0, HAND), 'land_forest', 'land_wheat', 'land_swamp', ...deckOf(picked).slice(HAND)]); running = true; deal(); show(null); t.refit(); t.recall(); }
  $('foes').onclick = e => { const b = e.target.closest('button'); if (b) begin(+b.dataset.n); };
  $('watch').onclick = () => { show(null); t.refit(); };
  function menu() { running = false; t.freeze(false); if (t.playing) t.start(); show('start'); t.refit(); }
  $('again').onclick = () => begin(tableNo); for (const b of document.querySelectorAll('.menu')) b.onclick = menu;
  const pause = () => { if (!running || !$('pause').hidden) return; drop(); running = false; t.freeze(true); show('pause'); };
  $('stop').onclick = () => { if ($('range').hidden) pause(); }; $('resume').onclick = () => { running = true; t.freeze(false); show(null); };
  $('speed').onclick = () => { t.pace = 3 - t.pace; $('speed').textContent = t.pace === 1 ? '속도: 보통' : '속도: 2배'; };
  $('home').onclick = () => { t.home(); $('eye').textContent = '싸움 보기'; $('resume').onclick(); };
  // ---- how far the camera may go: a bar for the highest and the lowest view, the table behind it shows that limit
  const deg = v => Math.round(v * 180 / Math.PI) + '°', LIMITS = { high: ['가장 위로', .06, .8, deg], low: ['가장 아래로', .85, 1.45, deg] };
  $('bars').innerHTML = Object.entries(LIMITS).map(([k, [name, a, b]]) => `<label>${name}<input type="range" id="limit-${k}" min="${a}" max="${b}" step="0.01"><output id="now-${k}"></output></label>`).join('');
  const bars = () => { for (const k in LIMITS) { $('limit-' + k).value = t.range[k]; $('now-' + k).textContent = LIMITS[k][3](t.range[k]); } }, HINT = $('rangenote').textContent;
  $('limits').onclick = () => { show(null); $('eye').textContent = '싸움 보기'; $('rangenote').textContent = HINT; $('range').hidden = false; t.tryRange({}); bars(); };
  $('bars').oninput = e => { const k = e.target.id.slice(6); t.tryRange({ [k]: +e.target.value }, k); bars(); };
  $('rangefirst').onclick = () => { t.tryRange({ ...t.RANGE }); bars(); };
  const leave = async save => { if (await t.setRange(save)) { $('range').hidden = true; show('pause'); } else { t.tryRange({}); bars(); $('rangenote').textContent = '저장하지 못했습니다. 탁자 주인만 범위를 바꿀 수 있습니다.'; } };
  $('rangeback').onclick = () => leave(null); $('range').onsubmit = e => { e.preventDefault(); leave(true); };
  $('eye').onclick = () => { if (!$('range').hidden) return; const on = t.view !== 'fight'; t.place(on ? 'fight' : 'game'); $('eye').textContent = on ? '전체 보기' : '싸움 보기'; };
  document.addEventListener('visibilitychange', () => { if (document.hidden) pause(); });

  // ---- the hand: eight cards on a wheel, the middle one is the chosen one; lands and enchantments lie in a row above it
  function deal() {
    const hand = t.game.hands[0]; dial = dialTo = 0; chosen = -1; press = null; noteT = bannerT = 0; $('banner').hidden = true; $('eye').textContent = '싸움 보기';
    $('fan').replaceChildren(...cards = hand.slice(0, HAND).map((h, i) => { const el = document.createElement('div'), c = document.createElement('canvas'), k = Math.min(1, CARD_W * 1.3 * Math.min(3, devicePixelRatio || 1) / 300); c.width = 300 * k; c.height = 420 * k; const x = c.getContext('2d'); x.imageSmoothingQuality = 'high'; x.drawImage(t.FACE[h.card].image, 0, 0, c.width, c.height); el.className = 'card'; el.id = 'card-' + i; el.append(c); el.insertAdjacentHTML('beforeend', '<i></i><b></b>'); return el; }));
    $('slots').replaceChildren(...slots = hand.slice(HAND).map((h, i) => { const el = document.createElement('div'), c = CARDS[h.card]; el.className = 'slot'; el.id = 'slot-' + (HAND + i); el.style.setProperty('--c', c.land ? LAND[c.land] : TRIBE[c.tribe]); el.innerHTML = `<small>${c.land ? '땅' : `마나 ${Sim.AURA_COST.join('·')}`}</small><span${c.name.length > 6 ? ' class="long"' : ''}>${c.name}</span><i></i>`; return el; }));
  }
  const turn = i => { const d = ((i - dial) % HAND + HAND) % HAND; return d > HAND / 2 ? d - HAND : d; }, middle = () => ((Math.round(dialTo) % HAND) + HAND) % HAND;
  function layout() {
    const wide = $('fan').clientWidth;
    cards.forEach((el, i) => { const d = turn(i), a = Math.abs(d), h = t.game.hands[0][i], k = 1 + Math.max(0, 1 - a) * .3, gone = press?.mode === 'card' && press.card === i; el.style.visibility = a > 3.7 || gone && press.over ? 'hidden' : 'visible'; el.style.zIndex = gone ? 60 : 40 - Math.round(a * 4);
      el.style.transform = gone ? `translate(${press.x - CARD_W / 2}px,${press.y - $('fan').getBoundingClientRect().top - 90}px)` : `translate(${wide / 2 - CARD_W / 2 + d * STEP}px,${a * a * 4.5}px) rotate(${d * .11}rad) scale(${k})`; wear(el, h, t.game.mana[0] < CARDS[h.card].cost); });
    slots.forEach((el, n) => { const h = t.game.hands[0][HAND + n]; wear(el, h, t.game.mana[0] < CARDS[h.card].cost); el.classList.toggle('on', chosen === HAND + n || press?.mode === 'card' && press.card === HAND + n); });
  }
  function wear(el, h, poor) { const rest = Math.max(0, h.ready - t.game.tick), n = rest ? Math.ceil(rest / TPS) : ''; el.classList.toggle('poor', poor); el.classList.toggle('rest', !!rest); if (el.dataset.n !== String(n)) { el.dataset.n = n; const b = el.querySelector('b'); if (b) b.textContent = n; } el.style.setProperty('--r', rest ? rest / h.rest : 0); }

  // ---- fingers
  const aim = (x, y) => t.point(x, y - 34), hold = (i, x, y) => { const card = t.game.hands[0][i].card, p = x === null ? null : aim(x, y); t.hold(p ? { card, x: p.x, y: p.y, ok: !t.game.problem(0, i, p.x, p.y) } : { card, x: null }); return p; };
  function put(i, p) { if (!p) return; const why = t.game.play(0, i, p.x, p.y); if (why) say(why); else { navigator.vibrate?.(10); chosen = -1; } }
  function drop() { press = null; t.steady = false; dialTo = Math.round(dialTo); t.hold(chosen >= 0 && t.playing ? { card: t.game.hands[0][chosen].card, x: null } : null); }
  const dockTop = () => $('dock').getBoundingClientRect().top;
  addEventListener('pointerdown', e => {
    if (press?.table) press.mode = 'none'; // a second finger: the camera, not a tap
    if (!running || press || open() || e.target.closest('button') || e.button) return; const slot = e.target.closest('.slot'), y0 = e.clientY; let card = slot ? +slot.id.slice(5) : -1;
    if (!slot && y0 > dockTop()) { let best = 46; const mid = $('fan').getBoundingClientRect(); cards.forEach((_, i) => { const d = Math.abs(e.clientX - mid.left - mid.width / 2 - turn(i) * STEP); if (d < best) { best = d; card = i; } }); }
    press = { id: e.pointerId, x: e.clientX, y: y0, x0: e.clientX, y0, dial0: dialTo, card, slot: !!slot, table: y0 <= dockTop(), mode: '' }; t.steady = !press.table;
  });
  addEventListener('pointermove', e => {
    if (!press || e.pointerId !== press.id) return; const p = press, dx = e.clientX - p.x0, dy = e.clientY - p.y0; p.x = e.clientX; p.y = e.clientY;
    if (!p.mode && Math.hypot(dx, dy) > 9) p.mode = p.table ? 'none' : p.slot || p.card >= 0 && -dy > Math.abs(dx) ? 'card' : 'turn'; if (p.mode === 'turn' && -dy > 60 && p.card >= 0) p.mode = 'card';
    if (p.mode === 'card') chosen = -1; if (p.mode === 'turn') dial = dialTo = p.dial0 - dx / STEP; if (p.mode === 'card') { p.over = p.y < dockTop() + 6; p.at = p.over ? hold(p.card, p.x, p.y) : hold(p.card, null); }
  });
  addEventListener('pointerup', e => {
    if (!press || e.pointerId !== press.id) return; const p = press; if (!running) return drop();
    if (p.mode === 'card') { if (p.over) put(p.card, aim(p.x, p.y)); } else if (!p.mode && p.slot) chosen = chosen === p.card ? -1 : p.card; else if (!p.mode && p.table) { t.still(); put(chosen >= 0 ? chosen : middle(), t.point(p.x, p.y)); } else if (!p.mode && p.card >= 0) { chosen = -1; dialTo += turn(p.card); } drop();
  });
  addEventListener('pointercancel', e => { if (press && e.pointerId === press.id) drop(); });

  // ---- what changes while the match runs
  $('mana').innerHTML = '<b></b>' + '<i><u></u></i>'.repeat(10); const pips = [...$('mana').querySelectorAll('u')], number = $('mana').querySelector('b');
  function words() {
    const g = t.game; if (noteT > 0) return note; const p = press?.mode === 'card' ? press : null, i = p ? p.card : chosen >= 0 ? chosen : middle(), c = CARDS[g.hands[0][i].card];
    if (p?.over && p.at) { const u = c.aura && g.auraAt(0, p.at.x, p.at.y); if (u) return `${u.c.name}에게 ${c.name}, 마나 ${g.price(c, u)}`; const why = g.problem(0, i, p.at.x, p.at.y); if (why) return why; }
    if (!g.stats.lays[0] && !p && chosen < 0) return '땅 카드를 빈 자리로 끌어 길을 이으세요'; return `${c.name}: ${c.text}`;
  }
  const bondsOf = team => Object.entries(Sim.TRIBES).map(([id, label]) => { const n = t.game.bonds[team][id] || 0, lv = t.game.level(team, id); return lv ? `<em style="--c:${TRIBE[id]}">${label} ${n} ${Sim.BONDS[id].name}${lv > 1 ? ' 2단계' : ''}</em>` : ''; }).join('');
  let shown = {}; const text = (id, v, html) => { if (shown[id] !== v) { shown[id] = v; $(id)[html ? 'innerHTML' : 'textContent'] = v; } };
  function frame(ms) {
    requestAnimationFrame(frame); const dt = Math.min(.1, (ms - last) / 1000 || 0); last = ms; draw(dt);
  }
  function draw(dt) {
    if (!t.playing || !cards.length) return; const g = t.game; dial += (dialTo - dial) * (calm ? 1 : Math.min(1, dt * 14)); noteT -= dt; if (running && bannerT > 0 && (bannerT -= dt) <= 0) $('banner').hidden = true; layout();
    pips.forEach((u, i) => { u.style.transform = `scaleX(${Math.max(0, Math.min(1, g.mana[0] - i))})`; u.classList.toggle('full', g.mana[0] >= i + 1); }); if (shown.mana !== Math.floor(g.mana[0])) number.textContent = '마나 ' + (shown.mana = Math.floor(g.mana[0]));
    text('info', words()); $('info').classList.toggle('bad', noteT > 0); text('clock', time(Sim.MATCH - g.tick)); $('clock').classList.toggle('late', g.tick >= Sim.MATCH - Sim.RUSH.time); g.decks.forEach((d, i) => text('hp' + i, String(Math.ceil(Math.max(0, d.hp) / 10)))); text('bonds0', bondsOf(0), true); text('bonds1', bondsOf(1), true);
    if (press?.mode === 'card' && press.over) press.at = hold(press.card, press.x, press.y);
  }
  requestAnimationFrame(frame); choose(); show('start');
  return {
    open, draw, done: false, room: () => ({ top: $('stop').getBoundingClientRect().bottom + 6, bottom: dockTop() - 6 }),
    fresh() { this.done = false; shown = {}; },
    event(e) {
      if (e.type === 'link') banner(0, '길이 이어졌습니다', '이제 유닛이 상대 땅으로 건너갑니다'); else if (e.type === 'rush') banner(1, '마지막 1분', '덱이 받는 피해가 3배가 됩니다');
      else if (e.type === 'last') banner(e.team, e.team ? '상대가 땅을 모두 잃었습니다' : '마지막 땅을 잃었습니다', e.team ? '상대 덱이 더 빨리 쏩니다. 조심하세요' : '덱 위에 유닛을 놓아 막고 땅을 되찾으세요');
    },
    finish() {
      this.done = true; running = false; drop(); chosen = -1; t.hold(null); const g = t.game, hp = d => Math.ceil(Math.max(0, d.hp) / 10); $('result').textContent = ['이겼습니다', '졌습니다', '비겼습니다'][g.winner];
      $('detail').textContent = `${g.why === 'deck' ? '덱을 무너뜨려 끝났습니다.' : g.why === 'time' ? '3분이 지나 덱 체력으로 정했습니다.' : '3분이 지나 차지한 땅 수로 정했습니다.'} 걸린 시간 ${time(g.tick)}, 남은 덱 체력 ${hp(g.decks[0])} 대 ${hp(g.decks[1])}.`; show('end');
    },
  };
}
