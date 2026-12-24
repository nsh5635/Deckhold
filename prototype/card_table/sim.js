// Card-table prototype: the rules only, no drawing. 20 ticks a second,
// distances in points of a 440 wide field. Card costs, health, damage and
// attack timing are copied from game/data on claude/3d-battle.
// Team 0 = jade (player, bottom left), team 1 = rust (computer, top right).
const Sim = (() => {
  const TPS = 20, CAPTURE = 3 * TPS, MATCH = 180 * TPS, REST_PER_MANA = 3 * TPS;
  const MANA = {max: 10, start: 5, regen: 0.018, middle: 0.004}; // middle = bonus for holding land 3
  const DECK = {hp: 3000, dmg: 70, range: 120, cycle: 20, r: 40};
  // A side without any land makes a last stand until it takes one back.
  const LAST = {mana: 1.25, cycle: 14}; // mana speed, ticks between the deck's shots
  const SIGHT = 130, TAUNT = 72, PIERCE = 24, OUTER_SPEED = 0.5;

  // hits: [tick, damage, areaRadius, heavy]
  const CARDS = {
    swordsman: {name: '검사', mark: '검', tribe: 'human', cost: 3, hp: 600, range: 12, r: 15, speed: 24, show: 80,
      text: '세 번째 공격은 두 번 베고 밀어냅니다',
      attacks: [{len: 22, hits: [[8, 80]]}, {len: 22, hits: [[8, 80]]}, {len: 24, hits: [[7, 60], [14, 90, 0, 1]]}]},
    wall_archer: {name: '성벽 궁수', mark: '궁', tribe: 'human', cost: 3, hp: 300, range: 120, r: 13, speed: 24, show: 60, ranged: 1,
      text: '멀리서 쏩니다. 세 번째에는 두 발',
      attacks: [{len: 24, hits: [[14, 60]]}, {len: 24, hits: [[14, 60]]}, {len: 32, hits: [[14, 60], [22, 60]]}]},
    mace_knight: {name: '철퇴 기사', mark: '철', tribe: 'human', cost: 5, hp: 1050, range: 12, r: 16, speed: 18, show: 100, taunt: 1, rally: 2,
      text: '적의 공격을 끌어옵니다. 같은 땅에 인간 둘이면 광역 공격이 빨라집니다',
      attacks: [{len: 30, hits: [[12, 100]]}, {len: 30, hits: [[12, 100]]}, {len: 34, hits: [[14, 100, 42]]}]},
    pikeman: {name: '밀집 장창병', mark: '창', tribe: 'human', cost: 2, hp: 340, range: 12, r: 14, speed: 24, show: 60, formation: 30,
      text: '같은 땅에 다른 인간이 있으면 공격 +3',
      attacks: [{len: 24, hits: [[10, 60]]}]},
    goblin_knifer: {name: '고블린 칼잡이', mark: '칼', tribe: 'goblin', cost: 2, hp: 160, range: 9, r: 10, speed: 36, show: 40, count: 2, haste: 1,
      text: '두 명이 바로 튀어나와 빠르게 달립니다',
      attacks: [{len: 18, hits: [[6, 40]]}]},
    goblin_warrior: {name: '고블린 전사', mark: '고', tribe: 'goblin', cost: 2, hp: 360, range: 9, r: 14, speed: 24, show: 60,
      text: '빙글 돌며 주변을 때린 뒤 잠시 넘어집니다',
      attacks: [{len: 19, hits: [[9, 60]]}, {len: 19, hits: [[9, 70, 0, 1]]},
        {len: 24, spin: 1, fall: 54, hits: Array.from({length: 12}, (_, i) => [i * 2, 10, 32])}]},
    bone_ogre: {name: '뼈몽둥이 오우거', mark: '오', tribe: 'ogre', cost: 6, hp: 1160, range: 15, r: 21, speed: 18, show: 240, pierce: 1,
      text: '남은 피해가 뒤에 있는 적에게 이어집니다',
      attacks: [{len: 40, hits: [[16, 240]]}]},
    firestorm: {name: '불벼락', mark: '불', spell: 1, cost: 2, radius: 48, show: 100,
      text: '아무 땅에나 떨어뜨려 범위 안의 적을 태웁니다', dmg: 100},
  };
  const ALL = Object.keys(CARDS);

  const LANDS = {
    wheat: {name: '밀밭', text: '효과 없음'},
    forest: {name: '소나무 숲', text: '궁수 사거리 +25%', range: 1.25},
    canyon: {name: '붉은 협곡', text: '한쪽에 셋까지만 싸움', crowd: 3},
    ice: {name: '얼음 호수', text: '두 배로 밀려남', push: 2},
    swamp: {name: '보랏빛 늪', text: '걸음 40% 느려짐', speed: 0.6},
  };
  // lands: 1 and 2 are the player's, 3 the middle, 4 and 5 the opponent's
  const TABLES = [
    {name: '밀밭 들판', lands: ['wheat', 'forest', 'wheat', 'forest', 'wheat'],
      ai: {pause: 150, guard: false, front: false, deck: ['swordsman', 'goblin_warrior', 'wall_archer', 'pikeman']}},
    {name: '숲과 늪', lands: ['forest', 'wheat', 'swamp', 'wheat', 'forest'],
      ai: {pause: 130, guard: true, front: false, deck: ALL.filter(c => c !== 'bone_ogre' && c !== 'firestorm')}},
    {name: '얼음 협곡', lands: ['ice', 'swamp', 'canyon', 'swamp', 'ice'],
      ai: {pause: 40, guard: true, front: true, deck: ALL}},
  ];

  const D0 = 0, D1 = 6; // nodes: 0 own deck, 1..5 lands, 6 opponent's deck
  const NODES = [
    {x: 95, y: 607, w: 100, h: 66}, {x: 110, y: 487, w: 196, h: 140}, {x: 330, y: 487, w: 196, h: 140},
    {x: 220, y: 325, w: 210, h: 140}, {x: 110, y: 163, w: 196, h: 140}, {x: 330, y: 163, w: 196, h: 140},
    {x: 345, y: 43, w: 100, h: 66}];
  const EDGES = [[0, 1], [0, 2], [1, 3], [2, 3], [3, 4], [3, 5], [4, 6], [5, 6],
    [1, 4, 40], [2, 5, 400]]; // third number: x of the slow path outside the middle card
  const NEXT = NODES.map(() => []);
  for (const [a, b, via] of EDGES) {
    const d = Math.hypot(NODES[a].x - NODES[b].x, NODES[a].y - NODES[b].y) / (via ? OUTER_SPEED : 1);
    NEXT[a].push({to: b, via, d}); NEXT[b].push({to: a, via, d});
  }
  const home = t => t ? D1 : D0;
  const near = t => t ? [4, 5] : [1, 2]; // lands on that team's side
  const inside = (n, x, y, m = 0) => Math.abs(x - NODES[n].x) <= NODES[n].w / 2 - m && Math.abs(y - NODES[n].y) <= NODES[n].h / 2 - m;
  const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v));

  function rng(seed) {
    let s = seed >>> 0;
    return () => { s = s + 0x6D2B79F5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  }

  function create(table, seed = 1, decks = [ALL, table.ai.deck]) {
    const rand = rng(seed);
    const g = {tick: 0, table, units: [], events: [], winner: null, why: '', id: 1,
      mana: [MANA.start, MANA.start],
      hands: decks.map(d => d.map(card => ({card, ready: 0, rest: 1}))),
      decks: [0, 1].map(team => ({team, deck: 1, x: NODES[home(team)].x, y: NODES[home(team)].y, r: DECK.r, hp: DECK.hp, max: DECK.hp, wait: 0})),
      lands: [null, ...table.lands.map((kind, i) => ({n: i + 1, kind, ...LANDS[kind], owner: i < 2 ? 0 : i > 2 ? 1 : null, by: null, hold: 0}))],
      stats: {captures: 0, plays: [0, 0]}};
    const landless = team => !g.lands.some(l => l && l.owner === team);
    const active = u => u.hp > 0 && u.spawn <= 0;
    const land = u => u.at >= 1 && u.at <= 5 ? g.lands[u.at] : null;

    // Which node a card dropped at x, y would land on, or null
    function nodeAt(x, y) {
      for (let n = 1; n < 6; n++) if (inside(n, x, y, -6)) return n;
      for (const n of [D0, D1]) if (inside(n, x, y, -22)) return n; // easy to hit with a thumb
      return null;
    }
    const mayPlace = (team, n) => n === home(team) || !!(g.lands[n] && g.lands[n].owner === team);
    function problem(team, slot, x, y) {
      const h = g.hands[team][slot], c = CARDS[h.card];
      if (g.winner !== null) return '끝난 판이에요';
      if (h.ready > g.tick) return '아직 쉬는 카드예요';
      if (g.mana[team] < c.cost) return '마나가 모자라요';
      const n = nodeAt(x, y);
      if (n === null) return '땅 카드 위에 놓아 주세요';
      if (!c.spell && !mayPlace(team, n)) return '차지한 땅에만 놓을 수 있어요';
      return '';
    }
    function play(team, slot, x, y) {
      const why = problem(team, slot, x, y);
      if (why) return why;
      const h = g.hands[team][slot], c = CARDS[h.card];
      g.mana[team] -= c.cost;
      h.rest = c.cost * REST_PER_MANA; h.ready = g.tick + h.rest;
      g.stats.plays[team]++;
      if (c.spell) {
        for (const u of g.units) if (u.team !== team && u.hp > 0 && dist(u, {x, y}) <= c.radius + u.r) hurt(u, c.dmg);
        g.events.push({type: 'fire', x, y, r: c.radius});
        return '';
      }
      const n = nodeAt(x, y), N = NODES[n];
      for (let i = 0; i < (c.count || 1); i++) {
        const off = c.count ? (i - 0.5) * 24 : 0;
        g.units.push({id: g.id++, team, card: h.card, c, tribe: c.tribe, r: c.r, hp: c.hp, max: c.hp,
          x: clamp(x + off, N.x - N.w / 2 + c.r, N.x + N.w / 2 - c.r), y: clamp(y, N.y - N.h / 2 + c.r, N.y + N.h / 2 - c.r),
          at: n, to: null, via: null, spawn: c.haste ? 6 : 20, cycle: 0, atk: null, t: 0, down: 0, stun: 0, flash: 0,
          pick: rand(), spot: {x: (rand() - 0.5) * 70, y: (rand() - 0.5) * 50}});
      }
      g.events.push({type: 'summon', x, y, team, card: h.card});
      return '';
    }

    function hurt(e, dmg) {
      if (e.down > 0) dmg = Math.round(dmg * 1.5);
      const left = Math.max(0, dmg - e.hp);
      e.hp = Math.max(0, e.hp - dmg); e.flash = 4;
      return left;
    }

    // Two bodies can fight when they share a land, or the path that touches it
    const places = u => u.deck ? [home(u.team)] : u.to === null ? [u.at] : [u.at, u.to];
    const reach = (u, e) => {
      const l = land(u);
      return u.c.range * (u.c.ranged && l && l.range || 1) + u.r + e.r;
    };
    function canFight(u, e) {
      if (e.hp <= 0 || !e.deck && e.spawn > 0) return false;
      if (dist(u, e) <= reach(u, e)) return true;
      const p = places(e);
      return dist(u, e) <= SIGHT + (e.deck ? 60 : 0) && places(u).some(n => p.includes(n));
    }
    const mayHitDeck = team => near(1 - team).some(n => g.lands[n].owner === team);

    function findTarget(u) {
      const foes = g.units.filter(e => e.team !== u.team && active(e) && canFight(u, e)).sort((a, b) => dist(u, a) - dist(u, b));
      const bait = foes.find(e => e.c.taunt && dist(u, e) <= TAUNT);
      if (bait || foes[0]) return bait || foes[0];
      const d = g.decks[1 - u.team];
      return mayHitDeck(u.team) && canFight(u, d) ? d : null;
    }

    // Canyon: only the first few of a team fight, the rest wait behind
    function crowded(u) {
      const l = land(u);
      if (!l || !l.crowd) return false;
      return g.units.filter(v => v !== u && v.team === u.team && v.at === u.at && v.to === null && v.atk).length >= l.crowd;
    }
    const mates = (u, tribe) => g.units.filter(v => v !== u && v.team === u.team && v.at === u.at && active(v) && v.tribe === tribe).length;

    // Next step of the cheapest way to a land this team lacks, or to the deck
    function route(u) {
      const cost = NODES.map(() => Infinity), first = NODES.map(() => null), done = new Set();
      cost[u.at] = 0;
      for (;;) {
        let n = -1;
        for (let i = 0; i < 7; i++) if (!done.has(i) && cost[i] < Infinity && (n < 0 || cost[i] < cost[n])) n = i;
        if (n < 0) return null;
        done.add(n);
        const goal = n === home(1 - u.team) ? mayHitDeck(u.team) : n >= 1 && n <= 5 && g.lands[n].owner !== u.team;
        if (goal) return first[n];
        if (n === home(1 - u.team)) continue;
        for (const e of NEXT[n]) {
          if (e.to === home(1 - u.team) && !mayHitDeck(u.team)) continue;
          // each body leans to one side a little, so that ties split up
          const c = cost[n] + e.d + (NODES[e.to].x > 220 ? u.pick : 1 - u.pick) * 30;
          if (c < cost[e.to]) { cost[e.to] = c; first[e.to] = first[n] || e; }
        }
      }
    }

    function walk(u, x, y) {
      const l = u.to === null ? land(u) : null;
      let s = u.c.speed / TPS * (l && l.speed || 1) * (u.via ? OUTER_SPEED : 1);
      const d = Math.hypot(x - u.x, y - u.y);
      if (d < 0.5) return true;
      s = Math.min(s, d);
      u.x += (x - u.x) / d * s; u.y += (y - u.y) / d * s;
      return d - s < 1;
    }

    function strike(u, hit) {
      const [, base, area, heavy] = hit;
      let dmg = base + (u.c.formation && mates(u, 'human') ? u.c.formation : 0);
      const t = u.target;
      if (area) {
        for (const e of g.units) if (e.team !== u.team && active(e) && dist(u, e) <= area + e.r) hurt(e, dmg);
        const d = g.decks[1 - u.team];
        if (t && t.deck && dist(u, d) <= area + d.r) hurt(d, dmg);
        g.events.push({type: 'area', x: u.x, y: u.y, r: area, team: u.team});
        return;
      }
      if (!t || t.hp <= 0 || dist(u, t) > reach(u, t) + 14) return;
      if (u.c.ranged) g.events.push({type: 'arrow', x: u.x, y: u.y, tx: t.x, ty: t.y, team: u.team});
      const left = hurt(t, dmg);
      if (heavy && !t.deck && t.hp > 0 && t.c.r < 20) {
        const l = land(t), push = 16 * (l && l.push || 1), d = dist(u, t) || 1;
        t.x += (t.x - u.x) / d * push; t.y += (t.y - u.y) / d * push; t.stun = 6; t.atk = null;
      }
      if (u.c.pierce && left > 0 && !t.deck) {
        const back = g.units.filter(e => e !== t && e.team !== u.team && active(e) && dist(e, t) <= PIERCE + e.r + t.r &&
          (e.x - t.x) * (t.x - u.x) + (e.y - t.y) * (t.y - u.y) > 0).sort((a, b) => dist(a, t) - dist(b, t))[0];
        if (back) hurt(back, left);
      }
    }

    function stepUnit(u) {
      if (u.flash > 0) u.flash--;
      if (u.spawn > 0) { u.spawn--; return; }
      if (u.stun > 0) { u.stun--; return; }
      if (u.down > 0) { u.down--; return; }
      if (u.atk) {
        for (const h of u.atk.hits) if (h[0] === u.t) strike(u, h);
        if (++u.t >= u.atk.len) { u.down = u.atk.fall || 0; u.atk = null; }
        return;
      }
      const t = u.target = findTarget(u);
      if (t) {
        if (crowded(u)) return;
        if (dist(u, t) <= reach(u, t)) {
          const list = u.c.attacks;
          if (u.c.rally && u.cycle === 1 && mates(u, 'human') >= u.c.rally) u.cycle = 2;
          u.atk = list[u.cycle]; u.t = 0; u.cycle = (u.cycle + 1) % list.length;
        } else walk(u, t.x, t.y);
        return;
      }
      if (u.to !== null) {
        const N = NODES[u.to];
        if (u.via && Math.abs(u.y - N.y) > N.h / 2 - 12) walk(u, u.via, N.y);
        else { const k = u.to === D0 || u.to === D1 ? 0.4 : 1; walk(u, N.x + u.spot.x * k, N.y + u.spot.y * k); }
        if (inside(u.to, u.x, u.y, 14)) { u.at = u.to; u.to = u.via = null; }
        return;
      }
      const l = land(u);
      if (l && l.owner !== u.team) { walk(u, NODES[u.at].x + u.spot.x, NODES[u.at].y + u.spot.y); return; }
      const next = route(u);
      if (next) { u.to = next.to; u.via = next.via || null; }
    }

    function separate() {
      const us = g.units.filter(u => u.hp > 0);
      for (let i = 0; i < us.length; i++) for (let j = i + 1; j < us.length; j++) {
        const a = us[i], b = us[j], d = dist(a, b), gap = (a.r + b.r) * 0.9 - d;
        if (gap <= 0) continue;
        const nx = d ? (b.x - a.x) / d : 1, ny = d ? (b.y - a.y) / d : 0, wa = b.r * b.r / (a.r * a.r + b.r * b.r);
        // a small sideways part lets two walkers slip past each other
        const p = gap * 0.35;
        a.x -= (nx - ny * 0.3) * p * wa; a.y -= (ny + nx * 0.3) * p * wa;
        b.x += (nx - ny * 0.3) * p * (1 - wa); b.y += (ny + nx * 0.3) * p * (1 - wa);
      }
      for (const u of us) {
        if (u.to === null) {
          const N = NODES[u.at], m = u.r * 0.6;
          u.x = clamp(u.x, N.x - N.w / 2 + m, N.x + N.w / 2 - m); u.y = clamp(u.y, N.y - N.h / 2 + m, N.y + N.h / 2 - m);
        } else { u.x = clamp(u.x, u.r, 440 - u.r); u.y = clamp(u.y, u.r, 640 - u.r); }
      }
    }

    function stepLands() {
      for (const l of g.lands.slice(1)) {
        const on = [0, 1].map(t => g.units.some(u => u.team === t && u.at === l.n && u.to === null && active(u)));
        const by = on[0] !== on[1] ? (on[0] ? 0 : 1) : null;
        if (by === null || by === l.owner) { l.by = null; l.hold = 0; continue; }
        if (l.by !== by) { l.by = by; l.hold = 0; }
        if (++l.hold >= CAPTURE) {
          const before = l.owner;
          l.owner = by; l.by = null; l.hold = 0; g.stats.captures++;
          g.events.push({type: 'capture', n: l.n, team: by});
          if (before !== null && landless(before)) g.events.push({type: 'last', team: before});
        }
      }
    }

    function stepDecks() {
      for (const d of g.decks) {
        if (d.wait > 0) { d.wait--; continue; }
        const t = g.units.filter(u => u.team !== d.team && active(u) && dist(u, d) <= DECK.range + u.r).sort((a, b) => dist(a, d) - dist(b, d))[0];
        if (!t) continue;
        hurt(t, DECK.dmg); d.wait = landless(d.team) ? LAST.cycle : DECK.cycle;
        g.events.push({type: 'arrow', x: d.x, y: d.y - 10, tx: t.x, ty: t.y, team: d.team});
      }
    }

    function finish() {
      const [a, b] = g.decks;
      if (a.hp <= 0 || b.hp <= 0) { g.winner = a.hp > 0 ? 0 : b.hp > 0 ? 1 : 2; g.why = 'deck'; }
      else if (g.tick >= MATCH) {
        const n = t => g.lands.filter(l => l && l.owner === t).length;
        const lead = a.hp - b.hp || n(0) - n(1);
        g.winner = lead > 0 ? 0 : lead < 0 ? 1 : 2; g.why = a.hp !== b.hp ? 'time' : 'lands';
      }
    }

    g.step = () => {
      if (g.winner !== null) return;
      g.tick++;
      for (const t of [0, 1]) g.mana[t] = Math.min(MANA.max, g.mana[t] + MANA.regen * (landless(t) ? LAST.mana : 1) + (g.lands[3].owner === t ? MANA.middle : 0));
      // alternate the order, so that neither side always strikes first
      const order = g.tick % 2 ? g.units : [...g.units].reverse();
      for (const u of order) if (u.hp > 0) stepUnit(u);
      stepDecks(); separate();
      for (const u of g.units) if (u.hp <= 0) g.events.push({type: 'death', x: u.x, y: u.y, team: u.team, r: u.r});
      g.units = g.units.filter(u => u.hp > 0);
      stepLands(); finish();
    };
    g.play = play; g.problem = problem; g.nodeAt = nodeAt; g.mayPlace = mayPlace; g.landless = landless; g.rand = rand;
    return g;
  }

  // Computer player. It follows the same rules as a person.
  function bot(g, team, skill) {
    let next = 30, wish = -1;
    return () => {
      if (g.tick < next || g.winner !== null) return;
      const hand = g.hands[team], foes = g.units.filter(u => u.team !== team && u.hp > 0);
      const fire = hand.findIndex(h => h.card === 'firestorm');
      if (fire >= 0 && hand[fire].ready <= g.tick && g.mana[team] >= 2) {
        const worth = f => foes.filter(u => dist(u, f) <= 48 + u.r).length;
        const best = foes.filter(f => g.nodeAt(f.x, f.y) !== null).sort((a, b) => worth(b) - worth(a))[0];
        if (best && worth(best) >= 3 && !g.play(team, fire, best.x, best.y)) { next = g.tick + skill.pause; return; }
      }
      const mine = g.lands.filter(l => l && l.owner === team);
      if (g.rand() < 0.5) mine.reverse(); // no favourite among lands that are equally far
      const depth = l => team ? -NODES[l.n].y : NODES[l.n].y; // large = close to home
      const threat = skill.guard && mine.filter(l => foes.some(u => u.at === l.n || u.to === l.n)).sort((a, b) => depth(b) - depth(a))[0];
      if (wish < 0 || hand[wish].ready > g.tick) {
        const can = hand.map((h, i) => i).filter(i => hand[i].ready <= g.tick && !CARDS[hand[i].card].spell);
        if (!can.length) return;
        wish = can[Math.floor(g.rand() * can.length)];
      }
      if (g.mana[team] < CARDS[hand[wish].card].cost) return;
      const front = [...mine].sort((a, b) => depth(a) - depth(b));
      const spot = threat || (skill.front ? front[0] : mine[Math.floor(g.rand() * mine.length)]);
      const N = NODES[spot ? spot.n : home(team)], back = CARDS[hand[wish].card].ranged ? 40 : 0;
      const x = N.x + (g.rand() - 0.5) * N.w * 0.5, y = N.y + (g.rand() - 0.5) * N.h * 0.3 + (team ? -back : back) * (spot ? 1 : 0);
      if (!g.play(team, wish, x, y)) { wish = -1; next = g.tick + skill.pause; }
    };
  }
  return {LAST, TPS, CARDS, LANDS, TABLES, NODES, EDGES, ALL, MANA, DECK, MATCH, CAPTURE, create, bot, home};
})();
if (typeof module !== 'undefined') module.exports = Sim;
