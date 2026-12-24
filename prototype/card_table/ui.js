// Drawing and touch input of the card-table prototype. Rules: sim.js.
{
  const {CARDS, NODES, EDGES, TABLES, TPS} = Sim, W = 440, H = 860;
  const $ = id => document.getElementById(id), cv = $('c'), cx = cv.getContext('2d');
  const TEAM = ['#49b48f', '#d9703f'], TEAM_DARK = ['#1f5f4b', '#7d3518'], CREAM = '#eadcb8', INK = '#241a2b', GOLD = '#d8b45a';
  const LAND = {wheat: '#a98d45', forest: '#3f6b50', canyon: '#9a5340', ice: '#6f9db0', swamp: '#665482'};
  const TRIBE = {human: '#cfdcec', elf: '#6fd3b4', goblin: '#d3cf4f', dark: '#c79be6', spell: '#e8a13c'};
  const TRIBE_DARK = {human: '#3f5f86', elf: '#1d6f62', goblin: '#6d6a14', dark: '#6b4fa0'};
  const FONT = '"Apple SD Gothic Neo","Noto Sans KR","Malgun Gothic",sans-serif';
  // Pictures; whatever is missing or still loading is drawn as a plain shape
  const CARD_ART = ['mace_knight'], UNIT_ART = [], ART = {};
  for (const n of ['cloth.jpg', 'castle0.png', 'castle1.png', ...Object.keys(LAND).map(k => `land_${k}.jpg`),
    ...CARD_ART.map(k => `card_${k}.jpg`), ...UNIT_ART.map(k => `unit_${k}.png`)]) {
    const im = new Image(); im.onload = () => { ART[n.split('.')[0]] = im; }; im.src = 'art/' + n;
  }
  const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
  let g = null, bot = null, tableNo = 0, running = false, speed = 1, scale = 1, last = 0, debt = 0;
  let dial = 0, dialTo = 0, press = null, note = {text: '', t: 0}, big = {text: '', sub: '', t: 0, team: 0}, fx = [];

  const size = () => {
    const b = $('game').getBoundingClientRect(), dpr = Math.min(3, devicePixelRatio || 1);
    scale = Math.min(b.width / W, b.height / H);
    cv.style.width = W * scale + 'px'; cv.style.height = H * scale + 'px';
    cv.width = Math.round(W * scale * dpr); cv.height = Math.round(H * scale * dpr);
    cx.setTransform(cv.width / W, 0, 0, cv.height / H, 0, 0);
  };
  new ResizeObserver(size).observe($('game'));

  function start(n) {
    tableNo = n;
    g = Sim.create(TABLES[n], Math.random() * 2 ** 31 | 0, [[...decks.units.picked, ...decks.lands.picked, ...decks.auras.picked], TABLES[n].ai.deck]);
    bot = Sim.bot(g, 1, TABLES[n].ai);
    dial = dialTo = 0; chosen = -1; fx = []; press = null; note.t = big.t = 0; debt = 0; running = true;
    for (const id of ['start', 'end', 'pause']) $(id).hidden = true;
  }
  function menu() {
    running = false; g = null;
    $('end').hidden = $('pause').hidden = true; $('start').hidden = false;
  }
  function finish() {
    running = false;
    $('result').textContent = ['이겼습니다', '졌습니다', '비겼습니다'][g.winner];
    const hp = d => Math.ceil(Math.max(0, d.hp) / 10);
    const how = g.why === 'deck' ? '덱을 무너뜨려 끝났습니다.' : g.why === 'time' ? '3분이 지나 덱 체력으로 정했습니다.' : '3분이 지나 차지한 땅 수로 정했습니다.';
    $('detail').textContent = `${how} 걸린 시간 ${clock(g.tick)}, 남은 덱 체력 ${hp(g.decks[0])} 대 ${hp(g.decks[1])}, 땅 주인이 ${g.stats.captures}번 바뀌었습니다.`;
    $('end').hidden = false;
  }
  $('tables').innerHTML = TABLES.map((t, i) => `<button data-n="${i}">${t.name}<small>${['쉬움', '보통', '어려움'][i]} · 상대는 ${Sim.TRIBES[t.ai.foe]}, 첫 땅은 ${Sim.LANDS[t.start].name}</small></button>`).join('');
  // Three decks, each chosen apart
  const all = Object.keys(CARDS), decks = {
    units: {size: Sim.HAND, all: Sim.UNITS},
    lands: {size: Sim.LAND_DECK, all: all.filter(id => CARDS[id].land)},
    auras: {size: Sim.AURA_DECK, all: Object.keys(Sim.AURAS)},
  };
  for (const d of Object.values(decks)) d.picked = Sim.START.filter(id => d.all.includes(id));
  const bondLine = t => `${Sim.BONDS[t].name}: ${Sim.BONDS[t].text} ${Sim.BONDS[t].gain.map(v => (t === 'human' ? '-' : '+') + Math.round(v * 100) + '%').join(' / ')}`;
  const detail = (id, c) => c.land ? c.text : c.aura ? `${c.aura / TPS}초: ${Sim.AURAS[id][4]}` : `마나 ${c.cost}, ${c.spell ? `피해 ${c.show / 10}` : `공 ${c.show / 10} 체 ${c.hp / 10}`}. ${c.text}`;
  function showDecks() {
    for (const [name, d] of Object.entries(decks)) {
      const button = id => {
        const c = CARDS[id];
        return `<button data-c="${id}" aria-pressed="${d.picked.includes(id)}" style="--land:${c.land ? LAND[c.land] : TRIBE_DARK[c.tribe] || '#6a3a2a'}">${c.name}<small>${detail(id, c)}</small></button>`;
      };
      const rest = d.all.filter(id => !CARDS[id].tribe);
      $(name).innerHTML = Object.entries(Sim.TRIBES).map(([t, label]) => {
        const own = d.all.filter(id => CARDS[id].tribe === t);
        return own.length ? `<h3 style="color:${TRIBE[t]}">${label} <span>${d.picked.filter(id => own.includes(id)).length}장${name === 'units' ? ' · ' + bondLine(t) : ''}</span></h3>${own.map(button).join('')}` : '';
      }).join('') + (rest.length ? (name === 'units' ? '<h3>주문</h3>' : '') + rest.map(button).join('') : '');
      const left = d.size - d.picked.length;
      $(name + '-count').textContent = left > 0 ? `${left}장 더 골라 주세요` : left < 0 ? `${-left}장 빼 주세요` : `${d.size}장을 골랐습니다`;
    }
    const bad = Object.values(decks).some(d => d.picked.length !== d.size);
    for (const b of $('tables').children) b.disabled = bad;
    $('fix').hidden = !bad;
    for (const b of $('ready').children) b.setAttribute('aria-pressed', Sim.READY[b.dataset.t].every(id => decks.units.picked.includes(id) || decks.auras.picked.includes(id)));
  }
  for (const [name, d] of Object.entries(decks)) $(name).onclick = e => {
    const b = e.target.closest('button'); if (!b) return;
    const id = b.dataset.c;
    d.picked = d.picked.includes(id) ? d.picked.filter(c => c !== id) : [...d.picked, id];
    showDecks(); $(name).querySelector(`[data-c="${id}"]`).focus({preventScroll: true});
  };
  $('ready').innerHTML = Object.entries(Sim.TRIBES).map(([t, label]) => `<button data-t="${t}" style="--land:${TRIBE_DARK[t]}">${label}</button>`).join('');
  $('ready').onclick = e => {
    const b = e.target.closest('button'); if (!b) return;
    for (const d of [decks.units, decks.auras]) d.picked = Sim.READY[b.dataset.t].filter(id => d.all.includes(id));
    showDecks();
  };
  showDecks();
  $('tables').onclick = e => { const b = e.target.closest('button'); if (b) start(+b.dataset.n); };
  $('again').onclick = () => start(tableNo);
  $('other').onclick = $('quit').onclick = menu;
  $('resume').onclick = () => { $('pause').hidden = true; running = true; };
  const showSpeed = () => { $('speed').textContent = speed === 1 ? '속도: 보통 (누르면 2배)' : '속도: 2배 (누르면 보통)'; };
  $('speed').onclick = () => { speed = 3 - speed; showSpeed(); };
  showSpeed();
  const pause = () => { if (running) { running = false; press = null; $('pause').hidden = false; } };
  document.addEventListener('visibilitychange', () => { if (document.hidden) pause(); });

  // ---- the hand: all cards on a wheel, the middle one is the chosen one
  // hands[0] = the cards of the fan, then the land cards, then the enchantments.
  // The last two lie in rows of three beside the deck.
  const count = () => Sim.HAND;
  const SLOT = {x: 180, y: 560, w: 78, h: 41, dx: 84, dy: 46};
  const slotSpot = i => { const n = i - count(); return {x: SLOT.x + n % 3 * SLOT.dx, y: SLOT.y + (n / 3 | 0) * SLOT.dy}; };
  const slotAt = (x, y) => {
    const n = Math.floor((x - SLOT.x + 3) / SLOT.dx), row = Math.floor((y - SLOT.y + 2) / SLOT.dy);
    return n >= 0 && n < 3 && (row === 0 || row === 1) ? count() + row * 3 + n : -1;
  };
  let chosen = -1; // a card beside the deck that was tapped and waits for a tap on the table
  const turn = i => { const n = count(); let d = ((i - dial) % n + n) % n; return d > n / 2 ? d - n : d; };
  const spot = i => { const d = turn(i), a = Math.abs(d); return {d, x: 220 + d * 66, y: 780 + a * a * 5, a: d * 0.11, k: 1 + Math.max(0, 1 - a) * 0.3}; };
  const middle = () => { const n = count(); return ((Math.round(dialTo) % n) + n) % n; };
  function cardAt(x, y) {
    if (y < 700) return -1;
    let best = -1, bd = 48;
    for (let i = 0; i < count(); i++) { const s = spot(i), d = Math.abs(x - s.x) / s.k; if (d < bd) { bd = d; best = i; } }
    return best;
  }
  const say = text => { note = {text, t: 1.6}; };
  function drop(i, x, y) {
    const why = g.play(0, i, x, y);
    if (why) say(why); else navigator.vibrate?.(10);
  }

  const at = e => { const b = cv.getBoundingClientRect(); return {x: (e.clientX - b.left) / scale, y: (e.clientY - b.top) / scale}; };
  $('game').onpointerdown = e => {
    if (!running || press) return;
    const p = at(e);
    if (p.x < 60 && p.y < 56) { pause(); return; }
    press = {id: e.pointerId, ...p, x0: p.x, y0: p.y, card: cardAt(p.x, p.y), slot: slotAt(p.x, p.y), dial0: dialTo, mode: ''};
    try { $('game').setPointerCapture(e.pointerId); } catch {}
  };
  $('game').onpointermove = e => {
    if (!press || e.pointerId !== press.id) return;
    const p = at(e), dx = p.x - press.x0, dy = p.y - press.y0;
    press.x = p.x; press.y = p.y;
    if (!press.mode && Math.hypot(dx, dy) > 9) press.mode = press.slot >= 0 ? 'card' : press.y0 < 700 ? 'none' : press.card >= 0 && -dy > Math.abs(dx) ? 'card' : 'turn';
    if (press.mode === 'card' && press.slot >= 0) { press.card = press.slot; chosen = -1; }
    if (press.mode === 'turn' && -dy > 60 && press.card >= 0) press.mode = 'card';
    if (press.mode === 'turn') dial = dialTo = press.dial0 - dx / 66;
  };
  $('game').onpointerup = e => {
    if (!press || e.pointerId !== press.id) return;
    const p = press; press = null;
    if (!running) return;
    if (p.mode === 'card') { if (p.y < 690 && slotAt(p.x, p.y) < 0) drop(p.card, p.x, p.y - 26); }
    else if (p.mode === 'turn') dialTo = Math.round(dialTo);
    else if (!p.mode && p.slot >= 0) chosen = chosen === p.slot ? -1 : p.slot;
    else if (!p.mode && p.card >= 0) { chosen = -1; dialTo = dialTo + turn(p.card); }
    else if (!p.mode && p.y < 660) { drop(chosen >= 0 ? chosen : middle(), p.x, p.y); chosen = -1; }
    dialTo = Math.round(dialTo);
  };
  $('game').onpointercancel = () => { press = null; dialTo = Math.round(dialTo); };

  // ---- drawing
  const box = (x, y, w, h, r) => { cx.beginPath(); cx.roundRect(x, y, w, h, r); };
  const text = (s, x, y, px, color, align = 'center', weight = 700) => {
    cx.font = `${weight} ${px}px ${FONT}`; cx.textAlign = align; cx.textBaseline = 'middle'; cx.fillStyle = color; cx.fillText(s, x, y);
  };
  const clock = t => { const s = Math.floor(t / TPS); return `${s / 60 | 0}:${String(s % 60).padStart(2, '0')}`; };

  function drawPaths() {
    for (const [a, b, via] of EDGES) {
      if ([a, b].some(n => g.lands[n] && !g.lands[n].kind)) continue; // no path to an empty place
      const A = NODES[a], B = NODES[b];
      cx.strokeStyle = GOLD; cx.lineWidth = via ? 3 : 4; cx.setLineDash(via ? [3, 8] : []); cx.lineCap = 'round';
      cx.beginPath(); cx.moveTo(via || A.x, A.y); cx.lineTo(via || B.x, B.y); cx.stroke();
    }
    cx.setLineDash([]);
  }

  const shadow = (blur = 0, y = 0) => { const k = cv.width / W; cx.shadowColor = blur ? '#0009' : '#0000'; cx.shadowBlur = blur * k; cx.shadowOffsetY = y * k; };
  function cover(im, x, y, w, h) { // fill the box, cutting what sticks out
    const k = Math.max(w / im.width, h / im.height), sw = w / k, sh = h / k;
    cx.drawImage(im, (im.width - sw) / 2, (im.height - sh) / 2, sw, sh, x, y, w, h);
  }

  function drawLand(l, lit) {
    const N = NODES[l.n], x = N.x - N.w / 2, y = N.y - N.h / 2;
    if (!l.kind) {
      box(x + 3, y + 3, N.w - 6, N.h - 6, 10); cx.fillStyle = lit ? '#d8ffef2e' : '#0003'; cx.fill();
      cx.setLineDash([8, 7]); cx.strokeStyle = lit ? '#d8ffef' : '#eadcb866'; cx.lineWidth = lit ? 3 : 2; cx.stroke(); cx.setLineDash([]);
      const locked = !g.mayTake(0, l.n);
      text(l.n > 3 ? '상대 빈 자리' : locked ? '아직 못 까는 가운데' : '땅을 깔 자리', N.x, N.y - (locked ? 10 : 0), 13, lit ? '#d8ffef' : '#eadcb8b0', 'center', locked ? 700 : 500);
      if (locked) text(`우리 땅 2장부터 (지금 ${g.held(0)}장)`, N.x, N.y + 12, 13, '#ffcf9a');
      return;
    }
    shadow(12, 5); box(x, y, N.w, N.h, 10); cx.fillStyle = CREAM; cx.fill(); shadow();
    box(x + 6, y + 6, N.w - 12, N.h - 12, 5); cx.fillStyle = LAND[l.kind]; cx.fill();
    if (ART['land_' + l.kind]) {
      cx.save(); cx.clip(); cover(ART['land_' + l.kind], x + 6, y + 6, N.w - 12, N.h - 12);
      cx.fillStyle = '#1a122066'; cx.fillRect(x + 6, y + 6, N.w - 12, 48); cx.restore(); // so that the words read
    }
    cx.strokeStyle = GOLD; cx.lineWidth = 1; cx.stroke();
    cx.lineWidth = l.owner === null ? 0 : 5;
    if (l.owner !== null) { box(x + 2.5, y + 2.5, N.w - 5, N.h - 5, 8); cx.strokeStyle = TEAM[l.owner]; cx.stroke(); }
    if (lit) { box(x + 6, y + 6, N.w - 12, N.h - 12, 5); cx.fillStyle = '#ffffff38'; cx.fill(); }
    text(l.name, x + 14, y + 20, 13, '#fffaf0', 'left');
    if (l.owner !== null) text(l.owner ? Sim.LANDS[l.kind].theirs : Sim.LANDS[l.kind].ours, x + 14, y + 40, 12, '#fffaf0', 'left', 500);
    if (l.n === 3) text('마나 회복 +', x + N.w - 14, y + 20, 12, '#fffaf0', 'right');
    if (l.owner === null) text(g.mayTake(0, l.n) ? '3초 머물면 차지' : '아직 주인 없음', x + 14, y + 40, 12, '#fffaf0', 'left', 500);
    if (l.owner !== 0 && !g.mayTake(0, l.n)) { // why our units pass by
      box(x + 6, y + N.h - 32, N.w - 12, 26, 5); cx.fillStyle = '#1a1220b0'; cx.fill();
      text(`우리 땅 2장부터 차지 (지금 ${g.held(0)}장)`, N.x, y + N.h - 18.5, 12, '#ffcf9a');
    }
    if (l.by !== null) {
      cx.beginPath(); cx.arc(N.x, N.y, 34, -Math.PI / 2, -Math.PI / 2 + l.hold / Sim.CAPTURE * Math.PI * 2);
      cx.strokeStyle = TEAM[l.by]; cx.lineWidth = 8; cx.stroke();
    }
  }

  function drawDeck(d, lit) {
    const N = NODES[Sim.home(d.team)], x = N.x - N.w / 2, y = N.y - N.h / 2, part = Math.max(0, d.hp / d.max);
    const im = ART['castle' + d.team];
    if (im) { // the pile under the castle gets thinner as it takes damage
      const w = d.team ? 74 : 94, k = w / im.width, sh = d.team ? 300 + 50 * part : 405 + 115 * part, h = sh * k, foot = N.y + N.h / 2;
      if (lit) { cx.shadowColor = '#d8ffef'; cx.shadowBlur = 40; }
      cx.drawImage(im, 0, 0, im.width, sh, N.x - w / 2, foot - h, w, h); shadow();
      box(N.x - 25, foot - 21, 50, 22, 6); cx.fillStyle = TEAM_DARK[d.team]; cx.fill();
      text(Math.ceil(Math.max(0, d.hp) / 10), N.x, foot - 9, 17, '#fffaf0');
      return;
    }
    const layers = Math.ceil(part * 6); // the pile gets thinner as it takes damage
    for (let i = 0; i < layers; i++) {
      box(x, y + 12 - i * 3, N.w, N.h - 14, 8); cx.fillStyle = i % 2 ? TEAM_DARK[d.team] : CREAM; cx.fill();
    }
    const top = y + 12 - Math.max(0, layers - 1) * 3;
    box(x + 3, top + 3, N.w - 6, N.h - 20, 6); cx.fillStyle = TEAM[d.team]; cx.fill();
    if (lit) { cx.fillStyle = '#ffffff50'; cx.fill(); }
    text(d.team ? '상대 덱' : '우리 덱', N.x, top + 16, 13, '#fffaf0');
    text(Math.ceil(Math.max(0, d.hp) / 10), N.x, top + 35, 20, '#fffaf0');
  }

  // A paper figure on a base in the team's colour. It leans into a blow and rocks as it walks.
  function drawFigure(u, im) {
    const h = u.r * 3.6, w = h * im.width / im.height, foot = u.y + u.r * 0.7;
    cx.beginPath(); cx.ellipse(u.x, foot, u.r * 1.15, u.r * 0.5, 0, 0, 7);
    cx.fillStyle = TEAM[u.team]; cx.fill(); cx.lineWidth = 2; cx.strokeStyle = TEAM_DARK[u.team]; cx.stroke();
    const t = u.target, aim = t ? t.x - u.x : u.to !== null ? NODES[u.to].x - u.x : 0;
    if (Math.abs(aim) > 4) u.face = Math.sign(aim);
    const face = u.face || (u.team ? -1 : 1);
    let lean = 0, push = 0;
    if (u.atk) {
      const hit = u.atk.hits.find(k => u.t <= k[0] + 3) || u.atk.hits[0], d = u.t - hit[0];
      if (d < 0) lean = -0.16 * Math.min(1, (u.t + 4) / 8); else { lean = 0.3 * Math.max(0, 1 - d / 7); push = 5 * Math.max(0, 1 - d / 7); }
      if (u.atk.spin) lean = 0;
    } else if (!calm && u.spawn <= 0 && !u.stun) lean = Math.sin(g.tick * 0.7 + u.id) * 0.07;
    cx.save(); cx.translate(u.x + push * face, foot);
    // rises from the lying card; turns about itself in a spin; lies down after a fall
    const rise = u.spawn > 0 ? Math.max(0.15, 1 - u.spawn / 20) : 1, spin = u.atk && u.atk.spin ? Math.cos(u.t * 1.05) : 1;
    cx.scale(face * (Math.abs(spin) < 0.15 ? 0.15 : spin), rise); cx.rotate(u.down > 0 ? 1.2 : lean);
    if (u.flash > 0) cx.filter = 'brightness(1.8)';
    cx.drawImage(im, -w / 2, -h, w, h); cx.filter = 'none'; cx.restore();
    const y = foot - h - 7;
    cx.fillStyle = INK; cx.fillRect(u.x - u.r - 1, y, u.r * 2 + 2, 6);
    cx.fillStyle = TEAM[u.team]; cx.fillRect(u.x - u.r, y + 1, u.r * 2 * u.hp / u.max, 4);
  }

  // Enchantments on a unit: a violet ring that runs out, and the mark of each
  function drawAuras(u) {
    Object.keys(u.auras).filter(id => u.auras[id] > g.tick).forEach((id, n) => {
      const part = (u.auras[id] - g.tick) / CARDS[id].aura, x = u.x + u.r + 9, y = u.y - u.r + n * 18;
      cx.beginPath(); cx.arc(u.x, u.y, u.r + 6 + n * 3, -Math.PI / 2, -Math.PI / 2 + part * Math.PI * 2);
      cx.strokeStyle = '#c9a8ff'; cx.lineWidth = 3; cx.stroke();
      cx.beginPath(); cx.arc(x, y, 9, 0, 7); cx.fillStyle = '#6b4fa0'; cx.fill(); cx.lineWidth = 1.5; cx.strokeStyle = '#e6d6ff'; cx.stroke();
      text(CARDS[id].mark, x, y + 0.5, 11, '#fff');
    });
  }

  function drawUnit(u) {
    cx.globalAlpha = u.spawn > 0 || u.auras.cloak > g.tick ? 0.45 : 1;
    const im = ART['unit_' + u.card];
    if (im) { drawFigure(u, im); cx.globalAlpha = 1; return; }
    cx.beginPath(); cx.arc(u.x, u.y, u.r, 0, 7); cx.fillStyle = u.flash > 0 ? '#ffffff' : TRIBE[u.tribe]; cx.fill();
    cx.lineWidth = 4; cx.strokeStyle = TEAM[u.team]; cx.stroke();
    cx.lineWidth = 1.5; cx.strokeStyle = INK; cx.beginPath(); cx.arc(u.x, u.y, u.r + 2.5, 0, 7); cx.stroke();
    text(u.c.mark, u.x, u.y + 1, u.r + 2, u.down > 0 ? '#7a7280' : INK);
    if (u.atk && u.target && !u.c.ranged) { // a short stroke toward the target around the hit
      const h = u.atk.hits.find(h => Math.abs(u.t - h[0]) <= 2), a = Math.atan2(u.target.y - u.y, u.target.x - u.x);
      if (h) { cx.beginPath(); cx.arc(u.x, u.y, u.r + 8, a - 0.7, a + 0.7); cx.strokeStyle = '#fff'; cx.lineWidth = 4; cx.stroke(); }
    }
    const w = u.r * 2;
    cx.fillStyle = INK; cx.fillRect(u.x - u.r - 1, u.y - u.r - 12, w + 2, 6);
    cx.fillStyle = TEAM[u.team]; cx.fillRect(u.x - u.r, u.y - u.r - 11, w * u.hp / u.max, 4);
    cx.globalAlpha = 1;
  }

  // Which tribes have gathered: a chip for each with at least one unit, bright once its trait works
  function drawBonds(team, x, y) {
    for (const [t, label] of Object.entries(Sim.TRIBES)) {
      const n = g.bonds[team][t] || 0; if (!n) continue;
      const lv = g.level(team, t), B = Sim.BONDS[t], goal = Sim.BONDS.need[Math.min(lv, 1)];
      const words = lv ? `${label} ${n} ${B.name}${lv > 1 ? ' II' : ' I'}` : `${label} ${n}/${goal}`;
      cx.font = `700 11px ${FONT}`; const w = cx.measureText(words).width + 12;
      box(x, y - 9, w, 18, 9); cx.fillStyle = lv ? TRIBE_DARK[t] : '#0006'; cx.fill();
      if (lv) { cx.strokeStyle = TRIBE[t]; cx.lineWidth = lv > 1 ? 2.5 : 1; cx.stroke(); }
      text(words, x + 6, y + 0.5, 11, lv ? '#fff' : TRIBE[t], 'left'); x += w + 5;
    }
  }

  function drawFx(dt) {
    for (const f of fx) {
      f.t += dt; const k = f.t / f.len;
      cx.globalAlpha = Math.max(0, 1 - k);
      if (f.type === 'arrow') {
        cx.strokeStyle = '#fff4d0'; cx.lineWidth = 3; cx.beginPath();
        const p = Math.min(1, k * 1.6), q = Math.max(0, p - 0.3);
        cx.moveTo(f.x + (f.tx - f.x) * q, f.y + (f.ty - f.y) * q); cx.lineTo(f.x + (f.tx - f.x) * p, f.y + (f.ty - f.y) * p); cx.stroke();
      } else if (f.type === 'capture' || f.type === 'lay') {
        const N = NODES[f.n]; box(N.x - N.w / 2 - k * 8, N.y - N.h / 2 - k * 8, N.w + k * 16, N.h + k * 16, 12);
        if (f.type === 'lay') { cx.fillStyle = CREAM; cx.fill(); }
        cx.strokeStyle = TEAM[f.team] || CREAM; cx.lineWidth = 6; cx.stroke();
      } else {
        const r = f.type === 'fire' ? f.r : f.type === 'area' ? f.r * Math.min(1, 0.5 + k) : f.type === 'summon' ? 10 + k * 26 : f.type === 'aura' ? f.r + 30 * (1 - k) : f.type === 'block' ? f.r + 7 : f.r * (1 + k);
        cx.beginPath(); cx.arc(f.x, f.y, r, 0, 7);
        if (f.type === 'fire') { cx.fillStyle = '#f08a2c'; cx.fill(); }
        cx.strokeStyle = f.type === 'fire' ? '#ffe08a' : f.type === 'death' ? '#f3e9d2' : f.type === 'aura' || f.type === 'block' ? '#e6d6ff' : TEAM[f.team]; cx.lineWidth = 3; cx.stroke();
      }
    }
    cx.globalAlpha = 1; fx = fx.filter(f => f.t < f.len);
  }

  // Land cards and enchantments lie sideways, unlike the cards of the fan
  function drawSlot(i, x, y) {
    const h = g.hands[0][i], c = CARDS[h.card], {w, h: t} = SLOT, rest = Math.max(0, h.ready - g.tick), poor = g.mana[0] < c.cost;
    shadow(8, 3); box(x, y, w, t, 7); cx.fillStyle = i === chosen ? '#d8ffef' : c.aura ? TRIBE[c.tribe] : CREAM; cx.fill(); shadow();
    box(x + 3, y + 3, w - 6, t - 6, 5); cx.fillStyle = c.aura ? TRIBE_DARK[c.tribe] : LAND[c.land]; cx.fill();
    cx.save(); cx.clip();
    if (c.land && ART['land_' + c.land]) cover(ART['land_' + c.land], x + 3, y + 3, w - 6, t - 6);
    cx.fillStyle = rest || poor ? '#241a2bb8' : c.land ? '#1a122080' : '#0000'; cx.fillRect(x + 3, rest || poor || c.aura ? y + 3 : y + t - 20, w - 6, t);
    if (rest) { cx.fillStyle = CREAM; cx.fillRect(x + 3, y + t - 6, (w - 6) * (1 - rest / h.rest), 3); }
    cx.restore();
    if (c.aura) { box(x + 5, y + 6, 27, 15, 7); cx.fillStyle = '#2f5f9e'; cx.fill(); text(Sim.AURA_COST.join('·'), x + 18.5, y + 14, 11, '#fff'); }
    if (rest) text(Math.ceil(rest / TPS), x + w / 2 + (c.aura ? 14 : 0), y + 14, 14, '#fff');
    else if (c.aura) text(Sim.TRIBES[c.tribe], x + w - 24, y + 14, 11, TRIBE[c.tribe]);
    text(c.name, x + w / 2, y + t - 12, c.name.length > 6 ? 10.5 : 11.5, '#fffaf0');
    if (i === chosen) { box(x - 2, y - 2, w + 4, t + 4, 9); cx.strokeStyle = '#d8ffef'; cx.lineWidth = 3; cx.stroke(); }
  }

  function drawCard(i, x, y, a, k) {
    const h = g.hands[0][i], c = CARDS[h.card], w = 84, t = 116, rest = Math.max(0, h.ready - g.tick), poor = g.mana[0] < c.cost;
    cx.save(); cx.translate(x, y); cx.rotate(a); cx.scale(k, k);
    shadow(10, 3); box(-w / 2 - 3, -t / 2 - 3, w + 6, t + 6, 9); cx.fillStyle = '#2b2420'; cx.fill(); shadow();
    box(-w / 2, -t / 2, w, t, 8); cx.fillStyle = CREAM; cx.fill();
    box(-w / 2 + 5, -t / 2 + 5, w - 10, 76, 5); cx.fillStyle = c.spell ? '#6a3a2a' : '#4a5560'; cx.fill();
    const im = ART['card_' + h.card];
    if (im) { cx.save(); cx.clip(); cover(im, -w / 2 + 5, -t / 2 + 5, w - 10, 76); cx.restore(); }
    cx.strokeStyle = '#4b3a2c'; cx.lineWidth = 1.5; cx.stroke();
    if (!im) { cx.beginPath(); cx.arc(0, -t / 2 + 40, c.spell ? 20 : 10 + c.r * 0.7, 0, 7); cx.fillStyle = TRIBE[c.tribe || 'spell']; cx.fill(); }
    if (!im) text(c.mark, 0, -t / 2 + 41, 20, INK);
    if (c.hp) { box(w / 2 - 37, -t / 2 + 7, 30, 14, 6); cx.fillStyle = TRIBE_DARK[c.tribe]; cx.fill(); text(Sim.TRIBES[c.tribe], w / 2 - 22, -t / 2 + 14.5, 10, '#fff'); }
    text(c.name, 0, t / 2 - 24, c.name.length > 6 ? 11 : 13, INK);
    cx.beginPath(); cx.arc(-w / 2 + 14, -t / 2 + 14, 12, 0, 7); cx.fillStyle = '#2f5f9e'; cx.fill();
    text(c.cost, -w / 2 + 14, -t / 2 + 15, 15, '#fff');
    text('공 ' + c.show / 10, c.spell ? 0 : -20, t / 2 - 9, 11, '#7d3518');
    if (!c.spell) text('체 ' + c.hp / 10, 20, t / 2 - 9, 11, '#1f5f4b');
    if (poor || rest) { box(-w / 2, -t / 2, w, t, 8); cx.fillStyle = rest ? '#241a2bb0' : '#241a2b70'; cx.fill(); }
    if (rest) {
      cx.beginPath(); cx.moveTo(0, -18); cx.arc(0, -18, 22, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * rest / h.rest); cx.closePath(); cx.fillStyle = INK; cx.fill();
      text(Math.ceil(rest / TPS), 0, -17, 20, '#fff');
    }
    cx.restore();
  }

  function draw(dt) {
    cx.fillStyle = '#35253f'; cx.fillRect(0, 0, W, H);
    if (ART.cloth) cover(ART.cloth, 0, 0, W, H);
    if (!g) return;
    const held = press && press.mode === 'card' ? press.card : -1, aim = held >= 0 ? {x: press.x, y: press.y - 26} : null;
    const now = held >= 0 ? held : chosen, heldCard = now >= 0 ? CARDS[g.hands[0][now].card] : null, lit = n => !!heldCard && !heldCard.spell && !heldCard.aura && (heldCard.land ? g.mayLay(0, n) : g.mayPlace(0, n));
    drawPaths();
    for (const l of g.lands) if (l) drawLand(l, lit(l.n));
    drawDeck(g.decks[1], false); drawDeck(g.decks[0], lit(0));
    for (const u of [...g.units].sort((a, b) => a.y - b.y)) { drawUnit(u); drawAuras(u); }
    if (heldCard && heldCard.aura) for (const u of g.units) if (u.team === 0) { // what it would cost on each unit
      const cost = g.price(heldCard, u), own = cost === heldCard.cost, dear = cost > g.mana[0];
      cx.beginPath(); cx.arc(u.x, u.y, u.r + 6, 0, 7); cx.strokeStyle = own ? '#a8ffd0' : '#ffcf9a'; cx.lineWidth = own ? 4 : 2; cx.stroke();
      box(u.x - 21, u.y + u.r + 6, 42, 17, 8); cx.fillStyle = dear ? '#5a5060' : own ? '#1f7a4b' : '#a2571c'; cx.fill();
      text(`마나 ${cost}`, u.x, u.y + u.r + 15, 11, '#fff');
    }
    drawFx(dt);
    if (g.landless(0)) { // the one place left to put units: point at it
      const N = NODES[0], k = calm ? 0.5 : 0.5 + 0.5 * Math.sin(g.tick / 4);
      box(N.x - N.w / 2 - 10, N.y - N.h / 2 - 12, N.w + 20, N.h + 20, 14);
      cx.strokeStyle = '#fff4d0'; cx.globalAlpha = 0.35 + 0.65 * k; cx.lineWidth = 4; cx.stroke(); cx.globalAlpha = 1;
      if (big.t <= 0) text('덱 위에 놓아 막기', 180, 546, 13, '#fff4d0', 'left');
    }
    if (big.t > 0) {
      cx.globalAlpha = Math.min(1, big.t * 2);
      box(30, 288, 380, 74, 12); cx.fillStyle = TEAM_DARK[big.team]; cx.fill();
      text(big.text, 220, 312, 20, '#fffaf0'); text(big.sub, 220, 340, 14, '#fffaf0', 'center', 500);
      cx.globalAlpha = 1;
    }
    drawBonds(0, 24, 404.5); drawBonds(1, 24, 244);
    // time and pause, in the empty corner beside the opponent's deck
    box(12, 12, 40, 40, 8); cx.fillStyle = '#4a3a54'; cx.fill();
    cx.fillStyle = '#f3e9d2'; cx.fillRect(25, 23, 5, 18); cx.fillRect(34, 23, 5, 18);
    text(clock(Sim.MATCH - g.tick), 64, 33, 24, g.tick >= Sim.MATCH - Sim.RUSH.time ? '#ff9b7a' : '#f3e9d2', 'left');
    for (let i = count(); i < g.hands[0].length; i++) if (i !== held) { const s = slotSpot(i); drawSlot(i, s.x, s.y); }
    // the chosen card's rule, then the fan
    const info = CARDS[g.hands[0][now >= 0 ? now : middle()].card];
    cx.fillStyle = '#150e1a8c'; cx.fillRect(0, 652, W, H - 652);
    // mana, along the top of the hand
    text(`마나 ${Math.floor(g.mana[0])}`, 22, 666, 15, '#f3e9d2', 'left');
    for (let i = 0; i < 10; i++) {
      const x = 84 + i * 34.5, part = Math.max(0, Math.min(1, g.mana[0] - i));
      box(x, 660, 30, 12, 4); cx.fillStyle = '#1a1220'; cx.fill();
      if (part > 0) { box(x, 660, 30 * part, 12, 4); cx.fillStyle = part === 1 ? '#6cb4ee' : '#3f6f99'; cx.fill(); }
    }
    text(note.t > 0 ? note.text : !g.stats.lays[0] && now < 0 ? '땅 카드를 빈 자리에 깔아 길을 이으세요' : info.text, 220, 688, 13, note.t > 0 ? '#ff9b7a' : '#eadcb8', 'center', note.t > 0 ? 700 : 500);
    const order = g.hands[0].slice(0, count()).map((_, i) => i).filter(i => i !== held).sort((a, b) => Math.abs(turn(b)) - Math.abs(turn(a)));
    for (const i of order) { const s = spot(i); if (Math.abs(s.d) < 3.9) drawCard(i, s.x, s.y, s.a, s.k); }
    if (aim) {
      const ok = !g.problem(0, held, aim.x, aim.y);
      if (heldCard.land && aim.y < 580) { // the land card itself, as it will lie
        cx.globalAlpha = 0.9; drawSlot(held, aim.x - SLOT.w / 2, aim.y - SLOT.h / 2); cx.globalAlpha = 1;
        box(aim.x - SLOT.w / 2 - 3, aim.y - SLOT.h / 2 - 3, SLOT.w + 6, SLOT.h + 6, 9); cx.strokeStyle = ok ? '#d8ffef' : '#ff7a5a'; cx.lineWidth = 3; cx.stroke();
      } else if (heldCard.aura && aim.y < 580) { // the mark over the unit it would go on
        const u = g.auraAt(0, aim.x, aim.y);
        if (u) { cx.beginPath(); cx.arc(u.x, u.y, u.r + 11, 0, 7); cx.strokeStyle = ok ? '#e6d6ff' : '#ff7a5a'; cx.lineWidth = 4; cx.stroke(); }
        cx.beginPath(); cx.arc(aim.x, aim.y, 15, 0, 7); cx.fillStyle = TRIBE_DARK[heldCard.tribe]; cx.fill(); cx.strokeStyle = ok ? '#e6d6ff' : '#ff7a5a'; cx.lineWidth = 3; cx.stroke();
        text(heldCard.mark, aim.x, aim.y + 1, 15, '#fff'); text(heldCard.name, aim.x, aim.y - 28, 14, '#fff');
      } else if (aim.y < 660 && !heldCard.land && !heldCard.aura) {
        cx.beginPath(); cx.arc(aim.x, aim.y, heldCard.radius || (heldCard.r || 20) + 5, 0, 7);
        cx.fillStyle = ok ? '#6fd0ae70' : '#ff7a5a70'; cx.fill(); cx.strokeStyle = ok ? '#d8ffef' : '#ffd0c4'; cx.lineWidth = 3; cx.stroke();
        text(heldCard.name, aim.x, aim.y - (heldCard.spell ? 60 : 38), 14, '#fff');
      } else if (heldCard.land || heldCard.aura) drawSlot(held, press.x - SLOT.w / 2, press.y - 50);
      else drawCard(held, press.x, press.y - 30, 0, 1);
    }
  }

  const LEN = {arrow: 0.28, fire: 0.6, area: 0.3, summon: 0.4, lay: 0.7, aura: 0.5, block: 0.35, death: 0.35, capture: 0.7};
  function frame(now) {
    const dt = Math.min(0.1, (now - last) / 1000 || 0); last = now;
    if (running && g) {
      for (debt += dt * TPS * speed; debt >= 1 && running; debt--) {
        bot(); g.step();
        for (const e of g.events) {
          if (e.type === 'link') big = {team: 0, t: 2, text: '길이 이어졌습니다', sub: '이제 유닛이 상대 땅으로 건너갑니다'};
          else if (e.type === 'rush') big = {team: 1, t: 2.5, text: '마지막 1분', sub: '덱이 받는 피해가 3배가 됩니다'};
          else if (e.type !== 'last') fx.push({...e, t: 0, len: LEN[e.type]});
          else big = {team: e.team, t: 2.5, text: e.team ? '상대가 땅을 모두 잃었습니다' : '마지막 땅을 잃었습니다',
            sub: e.team ? '상대 덱이 더 빨리 쏩니다. 조심하세요' : '덱 위에 유닛을 놓아 막고 땅을 되찾으세요'};
        }
        g.events.length = 0;
        if (g.winner !== null) finish();
      }
    }
    dial += (dialTo - dial) * (calm ? 1 : Math.min(1, dt * 14));
    note.t = Math.max(0, note.t - dt); if (running) big.t = Math.max(0, big.t - dt);
    draw(dt);
    requestAnimationFrame(frame);
  }
  requestAnimationFrame(frame);
  window.proto = {get g() { return g; }, spot, start}; // for the screen check
}
