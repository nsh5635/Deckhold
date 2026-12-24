// node worth.js [games] [card]: how much is a land card or an enchantment worth?
// Lands: one side has them beside its eight cards, the other has none.
// Enchantments: one side has it on top, both have the same cards and lands.
const S = require('./sim.js'), N = +process.argv[2] || 100;
const best = {pause: 40, guard: true, front: true, rush: true};
const kinds = Object.keys(S.LANDS).map(k => 'land_' + k);
function rate(deck, label, theirs = []) {
  let won = 0, played = 0, late = 0, ticks = 0, lays = 0;
  for (const table of S.TABLES) for (let s = 1; s <= N; s++) {
    const me = s % 2, decks = me ? [[...S.ALL, ...theirs], deck(s)] : [deck(s), [...S.ALL, ...theirs]];
    const g = S.create(table, s, decks), b = [S.bot(g, 0, best), S.bot(g, 1, best)];
    while (g.winner === null) { for (const x of s % 4 > 1 ? b : [...b].reverse()) x(); g.step(); g.events.length = 0; }
    played++; won += g.winner === me; late += g.why !== 'deck'; ticks += g.tick; lays += g.stats.lays[me];
  }
  console.log(`${label}: win ${(100 * won / played).toFixed(0)}%  time ran out ${(100 * late / played).toFixed(0)}%  ${(ticks / played / S.TPS).toFixed(0)}s  laid ${(lays / played).toFixed(1)}`);
}
const only = process.argv[3];
if (!only || only === 'none') rate(() => S.ALL, 'no land card');
for (const k of kinds) if (!only || only === k) rate(() => [...S.ALL, k], k);
if (!only || only === 'three') rate(s => [...S.ALL, ...kinds.filter((_, i) => i !== s % 5 && i !== (s + 1 + s % 4) % 5)], 'three land cards');
const land = S.START.filter(c => S.CARDS[c].land);
if (!only || only === 'even') rate(() => [...S.ALL, ...land], 'no enchantment', land);
for (const k in S.AURAS) if (!only || only === k) rate(() => [...S.ALL, ...land, k], k, land);
