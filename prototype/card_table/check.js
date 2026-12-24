// node check.js [games]: plays whole matches without a screen and checks them.
const S = require('./sim.js'), N = +process.argv[2] || 60;
const best = {pause: 40, guard: true, front: true}, mid = {pause: 80, guard: true, front: false};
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
  const r = {win: [0, 0, 0], deck: 0, ticks: 0, cap: 0, most: 0, plays: 0, worst: 0};
  for (let s = 1; s <= N; s++) {
    const {g, most, worst} = game(table, s, skills, decks);
    r.win[g.winner]++; r.deck += g.why === 'deck'; r.ticks += g.tick; r.cap += g.stats.captures;
    r.plays += g.stats.plays[0] + g.stats.plays[1]; r.most = Math.max(r.most, most); r.worst = Math.max(r.worst, worst);
  }
  const f = v => (v / N).toFixed(1);
  console.log(`${label}: win ${r.win.join('/')} deck ${r.deck}/${N} secs ${f(r.ticks / S.TPS)} captures ${f(r.cap)} plays ${f(r.plays)} most units ${r.most} longest idle ${(r.worst / S.TPS).toFixed(1)}s`);
  return r;
}
for (const t of S.TABLES) series('even   ' + t.name, t, [best, best], [S.ALL, S.ALL]);
for (const t of S.TABLES) series('player ' + t.name, t, [mid, t.ai]);
const a = game(S.TABLES[2], 7, [best, best]).g, b = game(S.TABLES[2], 7, [best, best]).g;
if (a.tick !== b.tick || a.decks[0].hp !== b.decks[0].hp) fail('same seed, different match');
const g = S.create(S.TABLES[0], 1);
if (!g.problem(0, 0, 330, 163)) fail('unit placed on enemy land');
if (g.play(0, 0, 110, 487)) fail('own land refused');
if (!g.problem(0, 0, 110, 487)) fail('resting card played');
if (g.problem(0, S.ALL.indexOf('firestorm'), 330, 163)) fail('spell refused');
{ // a side that lost every land can still play at its deck and take land back
  const g = S.create(S.TABLES[0], 3); g.lands[1].owner = g.lands[2].owner = 1;
  if (!g.landless(0) || g.play(0, 0, 95, 625)) fail('no last stand at the deck');
  for (let i = 0; i < 400; i++) g.step();
  if (g.landless(0)) fail('land not taken back');
}
console.log(bad ? bad + ' failures' : 'all checks pass'); process.exit(bad ? 1 : 0);
