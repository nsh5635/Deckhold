// node check.js [games]: plays whole matches without a screen and checks them.
const S = require('./sim.js'), N = +process.argv[2] || 60;
const best = {pause: 40, guard: true, front: true, rush: true}, mid = {pause: 80, guard: true, front: false, rush: true};
let bad = 0;
const fail = m => { bad++; console.log('FAIL', m); };
function game(table, seed, skills, decks) {
  const g = S.create(table, seed, decks), bots = skills.map((s, t) => S.bot(g, t, s));
  let most = 0, stuck = new Map(), worst = 0;
  while (g.winner === null) {
    for (const b of seed % 2 ? bots : [...bots].reverse()) b();
    g.step(); g.events.length = 0;
    most = Math.max(most, g.units.length);
    for (const u of g.units) {
      if (!(u.x >= 0 && u.x <= 440 && u.y >= -10 && u.y <= 650 && u.hp <= u.max)) fail(`unit out of place ${u.card} ${u.x} ${u.y}`);
      const p = stuck.get(u.id);
      if (p && !u.atk && !u.target && Math.hypot(u.x - p.x, u.y - p.y) < 6) { p.t++; worst = Math.max(worst, p.t); }
      else stuck.set(u.id, {x: u.x, y: u.y, t: 0});
    }
    if (g.mana.some(m => m < 0 || m > 10)) fail('mana ' + g.mana);
    if (g.tick > S.MATCH) fail('match too long');
  }
  return {g, most, worst};
}
function series(label, table, skills, decks) {
  const r = {win: [0, 0, 0], deck: 0, ticks: 0, cap: 0, most: 0, plays: 0, worst: 0, link: []};
  for (let s = 1; s <= N; s++) {
    const {g, most, worst} = game(table, s, skills, decks);
    r.win[g.winner]++; r.deck += g.why === 'deck'; r.ticks += g.tick; r.cap += g.stats.captures;
    r.link.push(g.stats.linked ? g.stats.linked / S.TPS : 999); r.plays += g.stats.plays[0] + g.stats.plays[1]; r.most = Math.max(r.most, most); r.worst = Math.max(r.worst, worst);
  }
  const f = v => (v / N).toFixed(1);
  console.log(`${label}: win ${r.win.join('/')} deck ${r.deck}/${N} secs ${f(r.ticks / S.TPS)} captures ${f(r.cap)} plays ${f(r.plays)} most units ${r.most} longest idle ${(r.worst / S.TPS).toFixed(1)}s linked by ${Math.max(...r.link).toFixed(0)}s`);
  return r;
}
for (const t of S.TABLES) series('even   ' + t.name, t, [best, best], [S.START, S.START]);
series('nobody lays', S.TABLES[0], [best, best], [S.ALL, S.ALL]);
for (const t of S.TABLES) series('player ' + t.name, t, [mid, t.ai]);
const a = game(S.TABLES[2], 7, [best, best]).g, b = game(S.TABLES[2], 7, [best, best]).g;
if (a.tick !== b.tick || a.decks[0].hp !== b.decks[0].hp) fail('same seed, different match');
const g = S.create(S.TABLES[0], 1);
if (!g.problem(0, 0, 330, 163)) fail('unit placed on enemy land');
if (g.play(0, 0, 110, 487)) fail('own land refused');
if (!g.problem(0, 0, 110, 487)) fail('resting card played');
if (g.problem(0, S.START.indexOf('firestorm'), 330, 163)) fail('spell refused');
{ // a side that lost every land can still play at its deck and take land back
  const g = S.create(S.TABLES[0], 3); g.lands[1].owner = 1;
  if (!g.landless(0) || g.play(0, 0, 95, 625)) fail('no last stand at the deck');
  for (let i = 0; i < 400; i++) g.step();
  if (g.landless(0)) fail('land not taken back');
}
{ // laying lands
  const P = S.NODES, at = k => S.START.indexOf(k), forest = at('land_forest'), wheat = at('land_wheat');
  const g = S.create(S.TABLES[0], 5), mana = g.mana[0], lay = (i, n) => g.play(0, i, P[n].x, P[n].y);
  for (const h of g.hands[0]) h.ready = 0;
  if (g.lands.filter(l => l && l.kind).length !== 2 || g.linked()) fail('not one land each at the start');
  if (!lay(0, 3)) fail('unit placed on an empty place');
  if (!lay(forest, 4) || !lay(forest, 5)) fail('laid on the enemy side');
  g.play(0, 0, P[1].x, P[1].y);
  for (let k = 0; k < 90; k++) g.step();
  if (g.units[0].at !== 1 || g.units[0].to !== null) fail('unit left without a path');
  if (!lay(forest, 3)) fail('middle laid with one land');
  if (lay(wheat, 2)) fail('second land refused');
  for (const h of g.hands[0]) h.ready = 0;
  g.mana[0] = mana;
  if (lay(forest, 3) || g.mana[0] !== Math.min(10, mana + S.MANA.gift)) fail('no mana for a new land');
  if (g.lands[3].owner !== null || !g.linked()) fail('middle wrong after laying');
  if (!lay(wheat, 2)) fail('two lands in one turn');
  for (let k = 0; k < 260; k++) { g.step(); g.units[0].hp = 600; }
  if (g.lands[3].owner !== 0) fail('middle not taken');
  g.lands[1].by = 1; g.lands[1].hold = 50; g.hands[0][forest].ready = 0;
  if (lay(forest, 1) || g.lands[1].hold || g.lands[1].kind !== 'forest') fail('laying does not stop a capture');
  g.hands[0][wheat].ready = 0; g.lands[3] = {...g.lands[3], kind: null, owner: null}; g.lands[1].owner = 1;
  if (!lay(wheat, 3)) fail('middle laid without an own land beside it');
  g.lands[2] = {...g.lands[2], kind: null, owner: null}; g.hands[0][wheat].ready = 0;
  if (lay(wheat, 2) || g.landless(0)) fail('no land back from the deck');
}
{ // the middle: taken with two lands, kept with one, not taken with one
  const g = S.create(S.TABLES[0], 4), P = S.NODES, put = n => ({n, kind: 'wheat', name: '', owner: null, by: null, hold: 0});
  g.lands[3] = put(3); g.play(0, 0, P[1].x, P[1].y); Object.assign(g.units[0], {spawn: 0, at: 3, x: P[3].x, y: P[3].y});
  const u = g.units[0], stay = secs => { for (let i = 0; i < secs * S.TPS; i++) { Object.assign(u, {at: 3, to: null, x: P[3].x, y: P[3].y, hp: 600}); g.step(); } };
  stay(5); if (g.lands[3].owner !== null) fail('middle taken with one land');
  g.lands[2] = {...put(2), owner: 0}; stay(4); if (g.lands[3].owner !== 0) fail('middle not taken with two lands');
  g.lands[2].owner = 1; stay(1); if (g.lands[3].owner !== 0) fail('middle lost with the second land');
}
{ // enchantments
  const P = S.NODES;
  const fresh = () => { // a sturdy unit of ours and an enemy beside it
    const g = S.create(S.TABLES[0], 9, [[...S.ALL, ...Object.keys(S.AURAS)], S.ALL]);
    g.mana = [10, 10]; g.play(0, S.ALL.indexOf('bone_ogre'), P[1].x, P[1].y);
    g.units[0].spawn = 0; return g;
  };
  const cast = (g, id) => g.play(0, S.ALL.length + Object.keys(S.AURAS).indexOf(id), g.units[0].x, g.units[0].y);
  const foe = (g, card) => { g.play(1, S.ALL.indexOf(card), P[5].x, P[5].y); const f = g.units[1]; Object.assign(f, {spawn: 0, at: 1, x: P[1].x + 34, y: P[1].y}); return f; };
  const run = (g, secs) => { for (let i = 0; i < secs * S.TPS; i++) g.step(); };
  const lost = (id, card, secs = 4) => { const g = fresh(); foe(g, card); if (id) { g.mana[0] = 10; cast(g, id); } run(g, secs); return g.units[0].max - g.units[0].hp; };
  if (lost('ward', 'wall_archer') !== 0 || !lost(null, 'wall_archer')) fail('ward');
  { const g = fresh(); g.mana[0] = 10; cast(g, 'ward'); run(g, 5); if (g.units[0].auras.ward > g.tick) fail('ward lasts too long'); }
  { const g = fresh(); g.mana[0] = 10; cast(g, 'nullify'); g.play(1, S.ALL.indexOf('firestorm'), P[1].x, P[1].y); if (g.units[0].hp !== g.units[0].max) fail('nullify'); }
  { const g = fresh(); g.units[0].hp = 20; g.mana[0] = 10; cast(g, 'breath'); foe(g, 'swordsman'); run(g, 3); if (!g.units[0] || g.units[0].team) fail('breath'); }
  { const g = fresh(), x = g.units[0]; x.hp = 300; g.mana[0] = 10; cast(g, 'leech'); foe(g, 'mace_knight'); run(g, 2); if (x.hp <= 300) fail('leech'); }
  { const g = fresh(); g.mana[0] = 10; const e = g.play(0, S.ALL.length, P[2].x, P[2].y); if (!e) fail('enchantment on nothing'); }
  { const g = fresh(); g.mana[0] = 10; cast(g, 'cloak'); const f = foe(g, 'wall_archer'); g.units[0].stun = 40; run(g, 1); if (f.target === g.units[0]) fail('cloak'); }
}
{ // tribes: prices, traits, coming back
  const P = S.NODES, g = S.create(S.TABLES[0], 2, [[...S.UNITS, 'ward', 'undying'], S.ALL]), at = k => [...S.UNITS, 'ward', 'undying'].indexOf(k);
  const put = k => { g.mana[0] = 10; if (g.play(0, at(k), P[1].x, P[1].y)) fail('cannot place ' + k); };
  put('swordsman'); g.mana[0] = 10; g.play(0, at('ward'), g.units[0].x, g.units[0].y); if (g.mana[0] !== 8) fail('own tribe does not cost 2');
  g.hands[0][at('ward')].ready = 0; g.units = []; put('zombie'); g.mana[0] = 3;
  if (!g.play(0, at('ward'), g.units[0].x, g.units[0].y)) fail('other tribe cast with 3 mana');
  g.mana[0] = 10; g.play(0, at('ward'), g.units[0].x, g.units[0].y); if (g.mana[0] !== 6) fail('other tribe does not cost 4');
  g.mana[0] = 10; g.play(0, at('undying'), g.units[0].x, g.units[0].y); g.units[0].spawn = 0; g.units[0].hp = 0; g.step();
  if (!g.units.length || g.units[0].hp !== 300) fail('undying'); g.units[0].hp = 0; g.step(); if (g.units.length) fail('undying twice');
  put('goblin_knifer'); g.step(); if (g.level(0, 'goblin')) fail('two of one card make a tribe');
  put('bomber'); g.step(); if (g.level(0, 'goblin') !== 1) fail('two kinds do not gather');
  put('spiker'); g.step(); if (g.level(0, 'goblin') !== 2) fail('three kinds do not gather');
  g.units = []; put('elf_tree'); g.units[0].hp = 0; g.step(); if (g.units.length) fail('the dead tree heals');
}
for (const t in S.TRIBES) if (S.UNITS.filter(k => S.CARDS[k].tribe === t).length !== 6 || Object.values(S.AURAS).filter(a => a[0] === t).length !== 5) fail('cards of ' + t);
console.log(bad ? bad + ' failures' : 'all checks pass'); process.exit(bad ? 1 : 0);
