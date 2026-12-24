// node lands.js [games]: is a land card worth its place in a deck?
// One side swaps cards for land cards, the other keeps the eight cards without land.
const S = require('./sim.js'), N = +process.argv[2] || 100;
const best = {pause: 40, guard: true, front: true};
const kinds = Object.keys(S.LAY).map(k => 'land_' + k);
function rate(deck, label) {
  let won = 0, played = 0, late = 0, ticks = 0, lays = 0;
  for (const table of S.TABLES) for (let s = 1; s <= N; s++) {
    const me = s % 2, decks = me ? [S.ALL, deck(s)] : [deck(s), S.ALL];
    const g = S.create(table, s, decks), b = [S.bot(g, 0, best), S.bot(g, 1, best)];
    while (g.winner === null) { for (const x of s % 4 > 1 ? b : [...b].reverse()) x(); g.step(); g.events.length = 0; }
    played++; won += g.winner === me; late += g.why !== 'deck'; ticks += g.tick; lays += g.stats.lays[me];
  }
  console.log(`${label}: win ${(100 * won / played).toFixed(0)}%  time ran out ${(100 * late / played).toFixed(0)}%  ${(ticks / played / S.TPS).toFixed(0)}s  laid ${(lays / played).toFixed(1)}`);
}
const only = process.argv[3], swap = n => (s, ...lands) => S.ALL.filter((c, i) => ![...Array(n).keys()].map(j => (s + j * 3) % 8).includes(i)).concat(lands);
if (!only || only === 'none') { rate(() => S.ALL, 'no land card'); rate(s => swap(1)(s), 'one card fewer'); }
for (const k of kinds) if (!only || only === k) rate(s => swap(1)(s, k), k);
if (!only || only === 'two') rate(s => swap(2)(s, kinds[s % 5], kinds[(s + 1 + s % 4) % 5]), 'two land cards');
