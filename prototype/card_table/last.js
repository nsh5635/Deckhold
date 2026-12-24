// node last.js [games]: what happens after a side loses its last own land.
const S = require('./sim.js'), N = +process.argv[2] || 200;
const best = {pause: 40, guard: true, front: true, rush: true};
for (const table of S.TABLES) {
  let games = 0, back = 0, won = 0, over = 0; const secs = [], hp = [];
  for (let s = 1; s <= N; s++) {
    const g = S.create(table, s, [S.START, S.START]), b = [S.bot(g, 0, best), S.bot(g, 1, best)];
    let loser = null, since = 0, returned = false;
    while (g.winner === null) {
      for (const x of s % 2 ? b : [...b].reverse()) x();
      g.step(); g.events.length = 0;
      const none = [0, 1].map(t => !g.lands.some(l => l && l.owner === t));
      if (loser === null && (none[0] || none[1])) { loser = none[0] ? 0 : 1; since = g.tick; hp.push(g.decks[loser].hp); }
      if (loser !== null && !none[loser]) returned = true;
    }
    over += g.why !== 'deck';
    if (loser === null) continue;
    games++; back += returned; won += g.winner === loser;
    if (!returned) secs.push((g.tick - since) / S.TPS);
  }
  secs.sort((a, b) => a - b); hp.sort((a, b) => a - b);
  const mid = a => a.length ? a[a.length >> 1] : 0;
  console.log(`${table.name}: lost all lands in ${games}/${N}; took one back ${(100 * back / games).toFixed(0)}%, still won ${(100 * won / games).toFixed(0)}%; else over after ${mid(secs).toFixed(0)}s (median), deck at that moment ${mid(hp)}; time ran out ${over}`);
}
