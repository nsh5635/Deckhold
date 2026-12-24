// node worth.js [games] [card]: how much is a land card or an enchantment worth?
// Lands: one side has them beside its eight cards, the other has none.
// Enchantments: one side has it on top, both have the hand of its tribe
// and the same lands.
const S = require('./sim.js'), N = +process.argv[2] || 100;
const best = {pause: 40, guard: true, front: true, rush: true};
const kinds = Object.keys(S.LANDS).map(k => 'land_' + k);
function rate(deck, label, theirs = S.ALL) {
  let won = 0, played = 0, late = 0, ticks = 0, lays = 0;
  for (const table of S.TABLES) for (let s = 1; s <= N; s++) {
    const me = s % 2, decks = me ? [theirs, deck(s)] : [deck(s), theirs];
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
const land = S.START.filter(c => S.CARDS[c].land), hand = t => S.READY[t].filter(c => !S.CARDS[c].aura);
for (const t in S.TRIBES) if (!only || only === t) rate(() => [...hand(t), ...land], 'no enchantment, ' + t, [...hand(t), ...land]);
for (const k in S.AURAS) if (!only || only === k) { const t = S.AURAS[k][0]; rate(() => [...hand(t), ...land, k], `${t} ${k}`, [...hand(t), ...land]); }
// Trial units: one takes the place of one of the eight cards in turn
for (const k of S.UNITS) if (!S.ALL.includes(k) && (!only || only === k)) rate(s => [...S.ALL.map((c, i) => i === (s >> 1) % 8 ? k : c), ...land], k, [...S.ALL, ...land]);
// Whole decks, enchantments included: each tribe against each other and against mixed ones
if (only === 'decks') {
  const PAIRS = [['human', 'elf'], ['human', 'goblin'], ['human', 'dark'], ['elf', 'goblin'], ['elf', 'dark'], ['goblin', 'dark']];
  const mix = s => { // two tribes: four units of one, three of the other, and their enchantments
    const [a, b] = PAIRS[s % 6][s % 4 > 1 ? 'slice' : 'toReversed'](), own = (t, n) => S.READY[t].filter(c => S.CARDS[c].hp && S.CARDS[c].tribe === t).slice(0, n);
    const [x, y] = [a, b].map(t => S.READY[t].filter(c => S.CARDS[c].aura));
    return [...own(a, 4), ...own(b, 3), 'firestorm', x[0], x[1], y[0], ...land];
  };
  const names = [...Object.keys(S.TRIBES), 'mixed'], deck = (n, s) => n === 'mixed' ? mix(s) : [...S.READY[n], ...land];
  let seen = 0, on = {}, time = {};
  for (const a of names) {
    let line = a.padEnd(7), sum = 0;
    for (const b of names) {
      let won = 0;
      for (let s = 1; s <= N; s++) {
        const me = s % 2, table = S.TABLES[s % 3], g = S.create(table, s, me ? [deck(b, s), deck(a, s)] : [deck(a, s), deck(b, s)]), bots = [S.bot(g, 0, best), S.bot(g, 1, best)];
        while (g.winner === null) {
          for (const x of s % 4 > 1 ? bots : [...bots].reverse()) x(); g.step(); g.events.length = 0;
          const l = a === 'mixed' ? Math.max(...Object.keys(S.TRIBES).map(t => g.level(me, t))) : g.level(me, a);
          time[a] = (time[a] || 0) + 1; (on[a] = on[a] || [0, 0, 0])[l]++;
        }
        won += g.winner === me;
      }
      line += ` ${b} ${(100 * won / N).toFixed(0)}%`; if (a !== b) sum += won;
    }
    console.log(`${line} | all others ${(100 * sum / N / 4).toFixed(0)}% | bond none/first/second ${on[a].map(v => (100 * v / time[a]).toFixed(0)).join('/')}%`);
  }
}
