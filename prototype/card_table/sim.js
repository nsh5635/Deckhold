// Card-table prototype: the rules only, no drawing. 20 ticks a second,
// distances in points of a 440 wide field. Card costs, health, damage and
// attack timing are copied from game/data on claude/3d-battle.
// Team 0 = jade (player, bottom left), team 1 = rust (computer, top right).
const Sim = (() => {
  const TPS = 20, CAPTURE = 3 * TPS, MATCH = 180 * TPS, REST_PER_MANA = 3 * TPS;
  const MANA = {max: 10, start: 5, regen: 0.018, gift: 3, middle: 0.002}; // gift = for a new land, middle = bonus for holding land 3
  const DECK = {hp: 3000, dmg: 70, range: 120, cycle: 20, r: 40};
  // A side without any land makes a last stand until it takes one back.
  const LAST = {mana: 1.7, cycle: 12, behind: 1.4}; // mana speed, ticks between the deck's shots
  const RUSH = {time: 60 * TPS, deck: 3}; // the last minute: blows on a deck count threefold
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
    bone_ogre: {name: '뼈몽둥이 오우거', mark: '오', tribe: 'goblin', cost: 6, hp: 1160, range: 15, r: 21, speed: 18, show: 240, pierce: 1,
      text: '남은 피해가 뒤에 있는 적에게 이어집니다',
      attacks: [{len: 40, hits: [[16, 240]]}]},
    firestorm: {name: '불벼락', mark: '불', spell: 1, cost: 2, radius: 48, show: 100,
      text: '아무 땅에나 떨어뜨려 범위 안의 적을 태웁니다', dmg: 100},
  };

  // What a land does helps its owner alone, and changes sides with the land.
  // text = on the card, ours / theirs = on the table
  const LANDS = {
    forest: {name: '소나무 숲', range: 1.25, cover: 0.9,
      text: '우리 유닛 피해 -10%, 궁수 사거리 +25%', ours: '우리 피해 -10%, 사거리 +25%', theirs: '상대 피해 -10%, 사거리 +25%'},
    canyon: {name: '붉은 협곡', crowd: 1,
      text: '적은 한 번에 하나만 싸웁니다', ours: '적은 하나씩만 싸움', theirs: '우리는 하나씩만 싸움'},
    ice: {name: '얼음 호수', push: 2, slip: 1, // every hit pushes
      text: '우리가 때릴 때마다 적이 밀려납니다', ours: '맞은 적이 밀려남', theirs: '맞은 우리가 밀려남'},
    swamp: {name: '보랏빛 늪', speed: 0.6, daze: 8,
      text: '적의 걸음과 공격이 느려집니다', ours: '적이 느려짐', theirs: '우리가 느려짐'},
    wheat: {name: '밀밭', mana: 0.0018,
      text: '우리 마나가 10% 더 빨리 찹니다', ours: '우리 마나 회복 +10%', theirs: '상대 마나 회복 +10%'},
  };
  // One land a turn: after laying one, all land cards of that side rest
  const MIDDLE_NEEDS = 2; // lands a side must hold before it can lay or take the middle
  const LAND_REST = 15 * TPS, LAND_FIRST = 5 * TPS;
  const LINK_BY = 30 * TPS; // no way across by then: the table itself lays the middle
  const ALL = Object.keys(CARDS); // the cards that are not lands
  // From the card document, not in the game yet
  Object.assign(CARDS, {
    healer: {name: '백의 치유사', mark: '치', tribe: 'human', cost: 4, hp: 460, range: 70, r: 13, speed: 24, show: 40, ranged: 1,
      text: '세 번째 공격마다 곁의 우리 유닛을 9 회복합니다',
      attacks: [{len: 24, hits: [[12, 40]]}, {len: 24, hits: [[12, 40]]}, {len: 28, mend: 90, hits: [[14, 40]]}]},
    hook: {name: '쇠갈고리 용병', mark: '갈', tribe: 'human', cost: 4, hp: 660, range: 12, r: 15, speed: 24, show: 100, hook: 130,
      text: '첫 싸움에서 가장 먼 적을 끌어당깁니다',
      attacks: [{len: 26, hits: [[10, 100]]}]},
    spiker: {name: '가시투구 돌격병', mark: '돌', tribe: 'goblin', cost: 4, hp: 640, range: 11, r: 15, speed: 32, show: 100, horde: 20, charge: 1,
      text: '달려와 첫 공격이 두 배. 같은 땅 고블린마다 공격 +2',
      attacks: [{len: 26, hits: [[10, 100]]}]},
    shaman: {name: '불씨 주술사', mark: '주', tribe: 'goblin', cost: 3, hp: 280, range: 96, r: 12, speed: 24, show: 50, ranged: 1, spark: 40,
      text: '맞은 적이 2초 안에 쓰러지면 터집니다',
      attacks: [{len: 22, hits: [[12, 50]]}]},
    bones: {name: '해골 활잡이', mark: '해', tribe: 'dark', cost: 3, hp: 270, range: 120, r: 12, speed: 24, show: 70, ranged: 1, pierce: 1,
      text: '멀리서 쏘고, 남은 피해가 뒤로 이어집니다',
      attacks: [{len: 28, hits: [[14, 70]]}]},
    warden: {name: '녹슨 방패 파수꾼', mark: '녹', tribe: 'dark', cost: 5, hp: 960, range: 12, r: 17, speed: 18, show: 80, heir: 'zombie',
      text: '쓰러지면 좀비 하나를 남깁니다',
      attacks: [{len: 28, hits: [[12, 80]]}]},
    bat: {name: '흡혈박쥐', mark: '박', tribe: 'dark', cost: 3, hp: 230, range: 9, r: 10, speed: 40, show: 50, count: 2, haste: 1, drain: 0.3,
      text: '두 마리가 빠르게 날며 피를 빱니다',
      attacks: [{len: 18, hits: [[7, 50]]}]},
  });
  // New ones, to fill each tribe up to six
  Object.assign(CARDS, {
    bomber: {name: '고블린 폭탄꾼', mark: '폭', tribe: 'goblin', cost: 3, hp: 320, range: 9, r: 12, speed: 34, show: 40, blast: 200,
      text: '쓰러지면 터져 둘레의 적에게 피해 20',
      attacks: [{len: 20, hits: [[8, 40]]}]},
    elf_archer: {name: '엘프 명사수', mark: '명', tribe: 'elf', cost: 3, hp: 240, range: 150, r: 12, speed: 28, show: 40, ranged: 1,
      text: '아주 멀리서 빠르게 쏩니다',
      attacks: [{len: 18, hits: [[10, 40]]}]},
    elf_blade: {name: '엘프 칼춤꾼', mark: '춤', tribe: 'elf', cost: 3, hp: 460, range: 12, r: 13, speed: 36, show: 60,
      text: '빨리 걷고 두 번씩 벱니다',
      attacks: [{len: 20, hits: [[6, 60], [12, 60]]}]},
    elf_tree: {name: '나무 파수꾼', mark: '나', tribe: 'elf', cost: 5, hp: 1000, range: 14, r: 19, speed: 15, show: 100, taunt: 1, regen: 20,
      text: '적의 공격을 끌어오고 1초에 2씩 회복합니다',
      attacks: [{len: 34, hits: [[16, 100]]}]},
    druid: {name: '덩굴 드루이드', mark: '드', tribe: 'elf', cost: 4, hp: 380, range: 100, r: 13, speed: 24, show: 50, ranged: 1,
      text: '세 번째 공격은 적의 발을 1.5초 묶습니다',
      attacks: [{len: 24, hits: [[12, 50]]}, {len: 24, hits: [[12, 50]]}, {len: 26, root: 30, hits: [[12, 70]]}]},
    scout: {name: '바람 정찰병', mark: '정', tribe: 'elf', cost: 2, hp: 360, range: 10, r: 12, speed: 44, show: 60, haste: 1,
      text: '바로 나와 가장 빨리 달립니다',
      attacks: [{len: 20, hits: [[8, 60]]}]},
    rider: {name: '사슴 기수', mark: '사', tribe: 'elf', cost: 5, hp: 860, range: 14, r: 17, speed: 38, show: 130, charge: 1,
      text: '달려와 첫 공격이 두 배입니다',
      attacks: [{len: 26, hits: [[10, 130]]}]},
    zombie: {name: '좀비', mark: '좀', tribe: 'dark', cost: 2, hp: 600, range: 10, r: 14, speed: 15, show: 60,
      text: '느리지만 싸고 질깁니다',
      attacks: [{len: 28, hits: [[12, 60]]}]},
    vampire: {name: '뱀파이어', mark: '뱀', tribe: 'dark', cost: 4, hp: 600, range: 12, r: 14, speed: 26, show: 100, drain: 0.6,
      text: '준 피해의 60%만큼 체력을 채웁니다',
      attacks: [{len: 22, hits: [[9, 100]]}]},
    werewolf: {name: '늑대인간', mark: '늑', tribe: 'dark', cost: 4, hp: 780, range: 12, r: 16, speed: 32, show: 90, wild: 1,
      text: '체력이 절반 아래면 공격이 1.5배 빨라집니다',
      attacks: [{len: 20, hits: [[8, 90]]}]},
  });
  // A tribe gathers: with two, then three different units of it alive on the
  // table, all of them gain. Two units of one card count once.
  const BONDS = {need: [2, 3],
    human: {gain: [0.07, 0.14], name: '방진', text: '받는 피해'}, elf: {gain: [0.15, 0.3], name: '바람결', text: '공격 속도'},
    goblin: {gain: [0.1, 0.2], name: '떼거리', text: '공격력'}, dark: {gain: [0.08, 0.16], name: '피의 갈증', text: '피해만큼 회복'}};
  const UNITS = Object.keys(CARDS); // everything the hand can hold

  // Enchantments: each goes on one own unit and wears off after a few seconds.
  // On a unit of their own tribe they cost AURA_COST[0], on any other AURA_COST[1].
  const TRIBES = {human: '인간', elf: '엘프', goblin: '고블린', dark: '어둠'};
  const AURA_COST = [2, 4];
  const AURAS = {
    // people: hold the line together
    ward: ['human', '화살막이', '막', 5, '활 공격이 통하지 않습니다'],
    nullify: ['human', '마법막이', '마', 10, '주문 피해를 받지 않고, 다른 피해도 35% 줄어듭니다'],
    steady: ['human', '굳센 방패', '방', 6, '밀리거나 느려지지 않고 피해가 40% 줄어듭니다'],
    banner: ['human', '지휘 깃발', '깃', 8, '같은 땅의 우리 유닛 모두 공격이 50% 세집니다'],
    breath: ['human', '마지막 숨', '숨', 6, '체력이 1 아래로 떨어지지 않습니다'],
    // elves: far, fast, hard to catch
    longshot: ['elf', '매의 눈', '매', 8, '더 멀리 닿고 공격이 60% 세집니다'],
    vines: ['elf', '덩굴 화살', '덩', 8, '공격이 40% 세지고, 맞은 적이 1.5초 걷지 못합니다'],
    renew: ['elf', '숲의 숨결', '숲', 5, '1초마다 체력을 12% 채웁니다'],
    boots: ['elf', '바람의 신발', '바', 8, '2배 빨리 걷고 공격도 60% 빨라집니다'],
    cloak: ['elf', '그림자 망토', '그', 4, '적이 노리지 못합니다. 풀리는 첫 공격은 3배입니다'],
    // goblins: more damage at a risk
    rage: ['goblin', '광전사의 분노', '광', 7, '2배 빨리 때리고 피해는 20% 더 받습니다'],
    flame: ['goblin', '불타는 무기', '불', 6, '때릴 때 옆의 적도 똑같이 다칩니다'],
    bomb: ['goblin', '화약통', '화', 4, '시간이 끝나거나 쓰러지면 터져 둘레에 피해 16'],
    double: ['goblin', '패거리', '패', 6, '체력이 절반인 똑같은 유닛이 하나 더 나옵니다'],
    loot: ['goblin', '약탈', '약', 8, '적을 쓰러뜨릴 때마다 마나 2를 얻습니다'],
    // the dark: live off the enemy, and do not stay dead
    leech: ['dark', '흡혈의 칼날', '흡', 6, '준 피해만큼 체력을 채웁니다'],
    thorns: ['dark', '가시 갑옷', '가', 6, '맞은 피해의 70%를 되돌려줍니다'],
    undying: ['dark', '되살아남', '되', 8, '쓰러지면 체력 절반으로 한 번 일어납니다'],
    moon: ['dark', '보름달', '달', 5, '공격이 60% 세지고 빨리 걷습니다'],
    plague: ['dark', '썩은 손길', '썩', 6, '맞은 적이 4초 동안 계속 다칩니다'],
  };
  for (const id in AURAS) {
    const [tribe, name, mark, secs, text] = AURAS[id];
    CARDS[id] = {name, mark, tribe, cost: AURA_COST[0], aura: secs * TPS, show: 0, text: `${TRIBES[tribe]} 부여마법, ${secs}초: ${text}`};
  }
  // Ready decks, one for each tribe
  const READY = {
    human: ['swordsman', 'wall_archer', 'mace_knight', 'pikeman', 'healer', 'hook', 'goblin_knifer', 'firestorm', 'ward', 'banner', 'steady'],
    elf: ['elf_archer', 'elf_blade', 'elf_tree', 'druid', 'scout', 'rider', 'pikeman', 'firestorm', 'longshot', 'vines', 'renew'],
    goblin: ['goblin_warrior', 'goblin_knifer', 'bone_ogre', 'spiker', 'shaman', 'bomber', 'wall_archer', 'firestorm', 'rage', 'flame', 'double'],
    dark: ['zombie', 'vampire', 'werewolf', 'bones', 'warden', 'bat', 'swordsman', 'firestorm', 'leech', 'undying', 'moon'],
  };
  for (const kind in LANDS) CARDS['land_' + kind] = {name: LANDS[kind].name, mark: '땅', land: kind, cost: 0, show: 0, text: LANDS[kind].text};
  const LAND_DECK = 3; // land cards wait beside the deck, apart from the eight cards of the hand
  const AURA_DECK = 3; // enchantments, a third deck of their own
  const HAND = 8, START = [...READY.human, 'land_forest', 'land_wheat', 'land_swamp']; // the player's first decks
  // Five places: 1 and 2 on the player's side, 3 the middle, 4 and 5 on the
  // opponent's side. A match starts with one land each, on 1 and 5; start = its kind
  const TABLES = [
    {name: '밀밭 들판', start: 'wheat',
      ai: {pause: 130, guard: false, front: false, foe: 'goblin', deck: ['goblin_warrior', 'goblin_knifer', 'spiker', 'shaman', 'swordsman', 'land_forest']}},
    {name: '숲과 늪', start: 'forest',
      ai: {pause: 145, guard: true, front: false, foe: 'elf', deck: [...READY.elf, 'land_swamp', 'land_forest', 'land_canyon']}},
    {name: '얼음 협곡', start: 'ice',
      ai: {pause: 78, guard: true, front: false, rush: true,
        foe: 'dark', deck: [...READY.dark, 'land_ice', 'land_forest', 'land_swamp']}},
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

  function create(table, seed = 1, decks = [START, table.ai.deck]) {
    const rand = rng(seed);
    const g = {tick: 0, table, units: [], events: [], winner: null, why: '', id: 1,
      mana: [MANA.start, MANA.start], bonds: [{}, {}],
      hands: decks.map(d => d.map(card => CARDS[card].land ? {card, ready: LAND_FIRST, rest: LAND_FIRST} : {card, ready: 0, rest: 1})),
      decks: [0, 1].map(team => ({team, deck: 1, x: NODES[home(team)].x, y: NODES[home(team)].y, r: DECK.r, hp: DECK.hp, max: DECK.hp, wait: 0})),
      lands: [null],
      stats: {captures: 0, plays: [0, 0], lays: [0, 0], linked: 0}};
    const landless = team => !g.lands.some(l => l && l.owner === team);
    const make = (n, kind, owner) => ({n, kind, name: kind && LANDS[kind].name, owner, by: null, hold: 0}); // no kind = an empty place
    for (let n = 1; n < 6; n++) g.lands.push(n === 1 || n === 5 ? make(n, table.start, n === 5 ? 1 : 0) : make(n, null, null));
    const open = n => n === D0 || n === D1 || !!g.lands[n].kind;
    // Can a unit walk from one side's lands to the other's?
    function linked() {
      const seen = new Set(near(0).filter(open)), todo = [...seen];
      for (const n of todo) for (const e of NEXT[n]) if (e.to !== D0 && e.to !== D1 && open(e.to) && !seen.has(e.to)) { seen.add(e.to); todo.push(e.to); }
      return near(1).some(n => seen.has(n));
    }
    const noteLink = () => { if (!g.stats.linked && linked()) { g.stats.linked = g.tick; g.events.push({type: 'link'}); } };
    // What a land does to a team's units: `good` helps them, otherwise it hampers them
    const power = (l, key, team, good) => l && l.kind && l.owner !== null && (l.owner === team) === good && LANDS[l.kind][key] || 0;
    const active = u => u.hp > 0 && u.spawn <= 0;
    const land = u => u.at >= 1 && u.at <= 5 ? g.lands[u.at] : null;

    // The land under a body's feet: what it does counts from the first step onto it
    const under = u => g.lands.find(l => l && l.kind && inside(l.n, u.x, u.y)) || null;

    // Which node a card dropped at x, y would land on, or null
    function nodeAt(x, y) {
      for (let n = 1; n < 6; n++) if (inside(n, x, y, -6)) return n;
      for (const n of [D0, D1]) if (inside(n, x, y, -22)) return n; // easy to hit with a thumb
      return null;
    }
    // The unit an enchantment dropped at x, y would go on
    const auraAt = (team, x, y) => g.units.filter(u => u.hp > 0 && u.team === team && Math.hypot(u.x - x, u.y - y) < u.r + 26)
      .sort((a, b) => Math.hypot(a.x - x, a.y - y) - Math.hypot(b.x - x, b.y - y))[0];
    const has = (u, aura) => u.auras[aura] > g.tick;
    const held = team => g.lands.filter(l => l && l.n !== 3 && l.owner === team).length;
    // Once taken, the middle stays with its owner even if their lands grow fewer
    const mayTake = (team, n) => n !== 3 || held(team) >= MIDDLE_NEEDS;
    // Pushed back: one land or none while the other side has the middle
    const behind = team => held(team) < MIDDLE_NEEDS && g.lands[3].owner === 1 - team;
    const mayPlace = (team, n) => n === home(team) || !!(g.lands[n] && g.lands[n].owner === team);
    // Lands go on the own side, or on the middle
    const mayLay = (team, n) => {
      const l = g.lands[n];
      if (!l || near(1 - team).includes(n)) return false;
      return l.kind ? l.owner === team : mayTake(team, n);
    };
    const price = (c, u) => c.aura ? AURA_COST[u && u.tribe === c.tribe ? 0 : 1] : c.cost;
    function problem(team, slot, x, y) {
      const h = g.hands[team][slot], c = CARDS[h.card];
      if (g.winner !== null) return '끝난 판이에요';
      if (h.ready > g.tick) return '아직 쉬는 카드예요';
      const on = c.aura ? auraAt(team, x, y) : null, need = price(c, on);
      if (c.aura && !on) return '우리 유닛 위에 놓아 주세요';
      if (g.mana[team] < need) return c.aura && need > c.cost ? `다른 종족이라 마나 ${need}가 들어요` : '마나가 모자라요';
      if (c.aura) return '';
      const n = nodeAt(x, y);
      if (n === null) return '땅 카드 위에 놓아 주세요';
      if (c.land) {
        if (!mayLay(team, n)) return n === 3 && !g.lands[3].kind ? '가운데는 우리 땅이 2장일 때부터 깔 수 있어요' : '우리 쪽이나 가운데 빈 자리에 깔아 주세요';
        return g.lands[n].kind === c.land ? '이미 같은 땅이에요' : '';
      }
      if (!c.spell && !mayPlace(team, n)) return '차지한 땅에만 놓을 수 있어요';
      return '';
    }
    function add(team, card, at, more) {
      const c = CARDS[card];
      g.units.push({id: g.id++, team, card, c, tribe: c.tribe, r: c.r, hp: c.hp, max: c.hp,
        auras: {}, at, to: null, via: null, root: 0, sick: 0, run: 0, spawn: c.haste ? 6 : 20, cycle: 0, atk: null, t: 0, down: 0, stun: 0, flash: 0,
        pick: rand(), spot: {x: (rand() - 0.5) * 70, y: (rand() - 0.5) * 50}, ...more});
    }
    function play(team, slot, x, y) {
      const why = problem(team, slot, x, y);
      if (why) return why;
      const h = g.hands[team][slot], c = CARDS[h.card];
      const need = price(c, c.aura && auraAt(team, x, y));
      g.mana[team] -= need;
      h.rest = need * REST_PER_MANA; h.ready = g.tick + h.rest;
      g.stats.plays[team]++;
      if (c.aura) {
        const u = auraAt(team, x, y);
        u.auras[h.card] = g.tick + c.aura;
        if (h.card === 'double') g.units.push({...u, id: g.id++, x: u.x + 16, y: u.y + 10, hp: Math.ceil(u.hp / 2), auras: {}, atk: null, t: 0, cycle: 0,
          spot: {x: -u.spot.x, y: -u.spot.y}, leaves: g.tick + c.aura});
        g.events.push({type: 'aura', x: u.x, y: u.y, r: u.r, team});
        return '';
      }
      if (c.spell) {
        for (const u of g.units) if (u.team !== team && u.hp > 0 && dist(u, {x, y}) <= c.radius + u.r) hurt(u, c.dmg, 'spell');
        g.events.push({type: 'fire', x, y, r: c.radius});
        return '';
      }
      const n = nodeAt(x, y), N = NODES[n];
      if (c.land) {
        if (!g.lands[n].kind) g.mana[team] = Math.min(MANA.max, g.mana[team] + MANA.gift); // a new land, not a cover
        // the middle belongs to nobody until someone stays on it
        g.lands[n] = make(n, c.land, g.lands[n].kind ? team : n === 3 ? null : team);
        for (const card of g.hands[team]) if (CARDS[card.card].land) { card.rest = LAND_REST; card.ready = g.tick + LAND_REST; }
        g.stats.lays[team]++;
        noteLink();
        g.events.push({type: 'lay', n, team});
        return '';
      }
      for (let i = 0; i < (c.count || 1); i++) {
        const off = c.count ? (i - 0.5) * 24 : 0;
        add(team, h.card, n, {x: clamp(x + off, N.x - N.w / 2 + c.r, N.x + N.w / 2 - c.r), y: clamp(y, N.y - N.h / 2 + c.r, N.y + N.h / 2 - c.r)});
      }
      g.events.push({type: 'summon', x, y, team, card: h.card});
      return '';
    }

    const gathered = (team, tribe) => new Set(g.units.filter(u => u.team === team && u.tribe === tribe && u.hp > 0).map(u => u.card)).size;
    const level = (team, tribe) => BONDS.need.filter(n => g.bonds[team][tribe] >= n).length;
    const bond = (u, tribe) => u.tribe === tribe && level(u.team, tribe) ? BONDS[tribe].gain[level(u.team, tribe) - 1] : 0;
    // kind: 'arrow', 'spell' or nothing for a plain blow; by = the unit that did it
    function hurt(e, dmg, kind, by) {
      if (e.deck) { e.hp = Math.max(0, e.hp - dmg * (g.tick >= MATCH - RUSH.time ? RUSH.deck : 1)); return 0; }
      if (kind === 'arrow' && has(e, 'ward') || kind === 'spell' && has(e, 'nullify')) {
        g.events.push({type: 'block', x: e.x, y: e.y, r: e.r, team: e.team});
        return 0;
      }
      dmg = Math.round(dmg * (power(under(e), 'cover', e.team, true) || 1) * (has(e, 'rage') ? 1.2 : 1) * (1 - bond(e, 'human')) * (has(e, 'steady') ? 0.6 : 1) * (has(e, 'nullify') ? 0.65 : 1) * (e.down > 0 ? 1.5 : 1));
      const low = has(e, 'breath') ? Math.min(e.hp, 10) : 0, done = Math.min(dmg, e.hp - low);
      e.hp -= done; e.flash = 4;
      if (by) {
        if (by.hp > 0) by.hp = Math.min(by.max, by.hp + done * ((by.c.drain || 0) + (has(by, 'leech') ? 1 : 0) + bond(by, 'dark')));
        if (has(by, 'vines')) e.root = g.tick + 30;
        if (has(by, 'plague')) e.sick = g.tick + 80;
        if (e.hp <= 0 && has(by, 'loot')) g.mana[by.team] = Math.min(MANA.max, g.mana[by.team] + 2);
      }
      if (by && done && has(e, 'thorns')) hurt(by, done * 0.7);
      return low ? 0 : dmg - done; // what is left can go on to the next one
    }

    // Two bodies can fight when they share a land, or the path that touches it
    const places = u => u.deck ? [home(u.team)] : u.to === null ? [u.at] : [u.at, u.to];
    const reach = (u, e) => {
      const l = under(u);
      return (has(u, 'longshot') ? u.c.range * 1.3 + 8 : u.c.range) * (u.c.ranged && power(l, 'range', u.team, true) || 1) + u.r + e.r;
    };
    function canFight(u, e) {
      if (e.hp <= 0 || !e.deck && e.spawn > 0) return false;
      if (dist(u, e) <= reach(u, e)) return true;
      const p = places(e);
      return dist(u, e) <= SIGHT + (e.deck ? 60 : 0) && places(u).some(n => p.includes(n));
    }
    const mayHitDeck = team => near(1 - team).some(n => g.lands[n].owner === team);

    function findTarget(u) {
      const foes = g.units.filter(e => e.team !== u.team && active(e) && !has(e, 'cloak') && canFight(u, e)).sort((a, b) => dist(u, a) - dist(u, b));
      const bait = foes.find(e => e.c.taunt && dist(u, e) <= TAUNT);
      if (bait || foes[0]) return bait || foes[0];
      const d = g.decks[1 - u.team];
      return mayHitDeck(u.team) && canFight(u, d) ? d : null;
    }

    // Canyon: only the first few of a team fight, the rest wait behind
    function crowded(u) {
      const l = under(u);
      const most = power(l, 'crowd', u.team, false);
      if (!most) return false;
      return g.units.filter(v => v !== u && v.team === u.team && v.atk && under(v) === l).length >= most;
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
        const goal = n === home(1 - u.team) ? mayHitDeck(u.team) : n >= 1 && n <= 5 && g.lands[n].kind && g.lands[n].owner !== u.team && mayTake(u.team, n);
        if (goal) return first[n];
        if (n === home(1 - u.team) && n !== u.at) continue; // no way through, but a way back
        for (const e of NEXT[n]) {
          if (!open(e.to)) continue;
          if (e.to === home(1 - u.team) && !mayHitDeck(u.team)) continue;
          // each body leans to one side a little, so that ties split up
          const c = cost[n] + e.d + (NODES[e.to].x > 220 ? u.pick : 1 - u.pick) * 30;
          if (c < cost[e.to]) { cost[e.to] = c; first[e.to] = first[n] || e; }
        }
      }
    }

    function walk(u, x, y) {
      if (u.root > g.tick) return false;
      const l = under(u);
      let s = u.c.speed / TPS * (!has(u, 'steady') && power(l, 'speed', u.team, false) || 1) * (has(u, 'boots') ? 2 : has(u, 'moon') ? 1.5 : 1) * (u.via ? OUTER_SPEED : 1);
      const d = Math.hypot(x - u.x, y - u.y);
      if (d < 0.5) return true;
      s = Math.min(s, d);
      u.run += s;
      u.x += (x - u.x) / d * s; u.y += (y - u.y) / d * s;
      return d - s < 1;
    }

    function strike(u, hit) {
      const [, base, area, heavy] = hit;
      let dmg = base + (u.c.formation && mates(u, 'human') ? u.c.formation : 0);
      if (u.c.horde) dmg += Math.min(3, mates(u, 'goblin')) * u.c.horde;
      if (u.c.charge && u.run >= 48) dmg *= 2;
      u.run = 0;
      if (u.atk && u.atk.mend) for (const v of g.units) if (v !== u && v.team === u.team && v.hp > 0 && dist(u, v) <= 60 + v.r) v.hp = Math.min(v.max, v.hp + u.atk.mend);
      if (has(u, 'longshot')) dmg *= 1.6;
      if (has(u, 'moon')) dmg *= 1.6;
      if (has(u, 'vines')) dmg *= 1.4;
      dmg *= 1 + bond(u, 'goblin');
      if (g.units.some(v => v.team === u.team && v.at === u.at && has(v, 'banner'))) dmg *= 1.5;
      if (has(u, 'cloak')) dmg *= 3;
      delete u.auras.cloak; // the first blow gives it away
      const t = u.target;
      if (area) {
        for (const e of g.units) if (e.team !== u.team && active(e) && dist(u, e) <= area + e.r) hurt(e, dmg, null, u);
        const d = g.decks[1 - u.team];
        if (t && t.deck && dist(u, d) <= area + d.r) hurt(d, dmg);
        g.events.push({type: 'area', x: u.x, y: u.y, r: area, team: u.team});
        return;
      }
      if (!t || t.hp <= 0 || dist(u, t) > reach(u, t) + 14) return;
      if (u.c.ranged) g.events.push({type: 'arrow', x: u.x, y: u.y, tx: t.x, ty: t.y, team: u.team});
      const left = hurt(t, dmg, u.c.ranged ? 'arrow' : null, u);
      if (!t.deck && u.atk && u.atk.root) t.root = g.tick + u.atk.root;
      if (!t.deck && u.c.spark) t.spark = g.tick + u.c.spark;
      if (has(u, 'flame')) {
        for (const e of g.units) if (e !== t && e.team !== u.team && active(e) && dist(e, t) <= 34 + e.r) hurt(e, dmg, null, u);
        g.events.push({type: 'area', x: t.x, y: t.y, r: 34, team: u.team});
      }
      const slip = !t.deck && power(under(t), 'slip', u.team, true); // on laid ice every hit pushes
      if ((heavy || slip) && !t.deck && t.hp > 0 && t.c.r < 20 && !has(t, 'steady')) {
        const l = under(t), push = (heavy ? 16 : 5) * (power(l, 'push', u.team, true) || 1), d = dist(u, t) || 1;
        t.x += (t.x - u.x) / d * push; t.y += (t.y - u.y) / d * push; t.stun = 6; if (heavy) t.atk = null;
      }
      if (u.c.pierce && left > 0 && !t.deck) {
        const back = g.units.filter(e => e !== t && e.team !== u.team && active(e) && dist(e, t) <= PIERCE + e.r + t.r &&
          (e.x - t.x) * (t.x - u.x) + (e.y - t.y) * (t.y - u.y) > 0).sort((a, b) => dist(a, t) - dist(b, t))[0];
        if (back) hurt(back, left, null, u);
      }
    }

    // Ticks of an attack that pass in one tick of the match
    function pace(u) {
      const k = (has(u, 'rage') ? 2 : 1) * (has(u, 'boots') ? 1.6 : 1) * (1 + bond(u, 'elf')) * (u.c.wild && u.hp < u.max / 2 ? 1.5 : 1);
      return Math.floor(g.tick * k) - Math.floor((g.tick - 1) * k);
    }
    // What works on a unit by itself, even while it is stunned
    function wear(u) {
      if (u.hp > 0 && u.c.regen) u.hp = Math.min(u.max, u.hp + u.c.regen / TPS);
      if (u.hp > 0 && has(u, 'renew')) u.hp = Math.min(u.max, u.hp + u.max * 0.12 / TPS);
      if (u.sick > g.tick && g.tick % 10 === 0) hurt(u, 20);
      if (u.leaves <= g.tick) u.hp = 0;
      if (u.auras.bomb && (u.hp <= 0 || u.auras.bomb <= g.tick)) {
        delete u.auras.bomb;
        for (const e of g.units) if (e.team !== u.team && active(e) && dist(u, e) <= 50 + e.r) hurt(e, 160);
        const d = g.decks[1 - u.team];
        if (dist(u, d) <= 50 + d.r) hurt(d, 160);
        g.events.push({type: 'fire', x: u.x, y: u.y, r: 50});
      }
      const burst = (dmg, r, team) => {
        for (const e of g.units) if (e.team !== team && e !== u && active(e) && dist(u, e) <= r + e.r) hurt(e, dmg);
        g.events.push({type: 'fire', x: u.x, y: u.y, r});
      };
      if (u.hp <= 0 && u.c.blast && !u.burst) { u.burst = true; burst(u.c.blast, 45, u.team); }
      if (u.hp <= 0 && u.spark > g.tick) { u.spark = 0; burst(50, 30, 1 - u.team); }
      if (u.hp <= 0 && u.c.heir && !u.leaves && !has(u, 'undying')) add(u.team, u.c.heir, u.at, {x: u.x, y: u.y, to: u.to, via: u.via});
      if (u.hp <= 0 && has(u, 'undying')) {
        delete u.auras.undying; u.hp = u.max / 2; u.atk = null; u.stun = 10;
        g.events.push({type: 'aura', x: u.x, y: u.y, r: u.r, team: u.team});
      }
    }

    function stepUnit(u) {
      if (u.flash > 0) u.flash--;
      if (u.spawn > 0) { u.spawn--; return; }
      if (u.stun > 0) { u.stun--; return; }
      if (u.down > 0) { u.down--; return; }
      if (u.atk) {
        for (let n = pace(u); n > 0 && u.atk; n--) {
          for (const h of u.atk.hits) if (h[0] === u.t) strike(u, h);
          if (++u.t >= u.atk.len) { u.down = u.atk.fall || 0; u.atk = null; }
        }
        return;
      }
      const t = u.target = findTarget(u);
      if (t) {
        if (u.c.hook && !u.hooked && !t.deck) { // once: the farthest foe in reach comes to him
          const far = g.units.filter(e => e.team !== u.team && active(e) && !has(e, 'cloak') && dist(u, e) <= u.c.hook + e.r).sort((a, b) => dist(u, b) - dist(u, a))[0];
          if (far) {
            const d = dist(u, far) || 1, k = has(far, 'steady') ? 0 : Math.max(0, Math.min(60, d - u.r - far.r)) / d;
            g.events.push({type: 'arrow', x: far.x, y: far.y, tx: u.x, ty: u.y, team: u.team});
            far.x += (u.x - far.x) * k; far.y += (u.y - far.y) * k; far.stun = 6; far.atk = null; u.hooked = true;
          }
        }
        if (crowded(u)) return;
        if (dist(u, t) <= reach(u, t)) {
          const list = u.c.attacks;
          if (u.c.rally && u.cycle === 1 && mates(u, 'human') >= u.c.rally) u.cycle = 2;
          u.atk = list[u.cycle]; u.t = -(!has(u, 'steady') && power(under(u), 'daze', u.team, false) || 0); u.cycle = (u.cycle + 1) % list.length;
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
      if (l && l.owner !== u.team && mayTake(u.team, l.n)) { walk(u, NODES[u.at].x + u.spot.x, NODES[u.at].y + u.spot.y); return; }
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
        if (by === null || by === l.owner || !mayTake(by, l.n)) { l.by = null; l.hold = 0; continue; }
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
        const t = g.units.filter(u => u.team !== d.team && active(u) && !has(u, 'cloak') && dist(u, d) <= DECK.range + u.r).sort((a, b) => dist(a, d) - dist(b, d))[0];
        if (!t) continue;
        hurt(t, DECK.dmg, 'arrow'); d.wait = landless(d.team) ? LAST.cycle : DECK.cycle;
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
      for (const t of [0, 1]) for (const tribe in TRIBES) g.bonds[t][tribe] = gathered(t, tribe);
      if (g.tick === MATCH - RUSH.time) g.events.push({type: 'rush'});
      if (g.tick === LINK_BY && !g.stats.linked && !g.lands[3].kind) {
        g.lands[3] = make(3, table.start, null);
        g.events.push({type: 'lay', n: 3, team: null}); noteLink();
      }
      for (const t of [0, 1]) g.mana[t] = Math.min(MANA.max, g.mana[t] + MANA.regen * (landless(t) ? LAST.mana : behind(t) ? LAST.behind : 1) + (g.lands[3].owner === t ? MANA.middle : 0) +
        g.lands.reduce((sum, l) => sum + power(l, 'mana', t, true), 0));
      // alternate the order, so that neither side always strikes first
      const order = g.tick % 2 ? g.units : [...g.units].reverse();
      for (const u of order) if (u.hp > 0) stepUnit(u);
      stepDecks(); separate();
      for (const u of [...g.units]) wear(u);
      for (const u of g.units) if (u.hp <= 0) g.events.push({type: 'death', x: u.x, y: u.y, team: u.team, r: u.r});
      g.units = g.units.filter(u => u.hp > 0);
      stepLands(); finish();
    };
    g.play = play; g.problem = problem; g.nodeAt = nodeAt; g.mayPlace = mayPlace; g.mayLay = mayLay; g.auraAt = auraAt; g.price = price; g.level = level; g.mayTake = mayTake; g.held = held; g.linked = linked; g.landless = landless; g.rand = rand;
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
      // Enchantments, each where it does its work
      const ours = g.units.filter(u => u.team === team && u.hp > 0), shot = u => foes.some(f => f.c.ranged && f.target === u) || Math.hypot(u.x - NODES[home(1 - team)].x, u.y - NODES[home(1 - team)].y) < DECK.range;
      const fighting = u => u.atk && u.target && u.hp > u.max * 0.4;
      const hitters = u => foes.filter(f => f.atk && f.target === u).length, big = u => u.max >= 450;
      const crowd = u => u.target && !u.target.deck && foes.filter(f => dist(f, u.target) < 44).length >= 2;
      const wants = {
        ward: u => u.hp >= 200 && shot(u), nullify: u => fighting(u) && big(u), steady: u => hitters(u) >= 2 && big(u),
        banner: u => fighting(u) && ours.filter(v => v.at === u.at && v.atk).length >= 2, breath: u => u.atk && u.hp < 250 && big(u),
        longshot: u => fighting(u) && u.c.ranged, vines: u => u.atk && u.c.ranged && hitters(u) === 0, renew: u => u.hp < u.max * 0.5 && u.max >= 700,
        boots: u => fighting(u) && big(u), cloak: u => !u.atk && u.target && u.c.show >= 80,
        rage: u => fighting(u) && u.max >= 300, flame: u => fighting(u) && crowd(u), bomb: u => u.atk && crowd(u),
        double: u => u.hp >= 500 && u.target, loot: u => u.atk && u.target && u.target.hp < 200,
        leech: u => u.atk && u.hp < u.max * 0.6 && big(u), thorns: u => hitters(u) >= (u.max > 900 ? 1 : 2), undying: u => u.atk && u.hp < 250 && big(u),
        moon: u => fighting(u) && big(u), plague: u => fighting(u) && !u.target.deck,
      };
      for (let i = 0; i < hand.length; i++) {
        const c = CARDS[hand[i].card];
        if (!c.aura || hand[i].ready > g.tick) continue;
        const u = ours.filter(u => g.mana[team] >= g.price(c, u) + 4 && !(u.auras[hand[i].card] > g.tick) && wants[hand[i].card](u)) // units come first
          .sort((a, b) => g.price(c, a) - g.price(c, b) || b.hp - a.hp)[0];
        if (u && !g.play(team, i, u.x, u.y)) return;
      }
      const mine = g.lands.filter(l => l && l.owner === team);
      if (g.rand() < 0.5) mine.reverse(); // no favourite among lands that are equally far
      const depth = l => team ? -NODES[l.n].y : NODES[l.n].y; // large = close to home
      const threat = skill.guard && mine.filter(l => foes.some(u => u.at === l.n || u.to === l.n)).sort((a, b) => depth(b) - depth(a))[0];
      // Lay a land to stop a capture, else on an empty place
      for (let i = 0; i < hand.length; i++) {
        const kind = CARDS[hand[i].card].land;
        if (!kind || hand[i].ready > g.tick) continue;
        const save = mine.find(l => l.by !== null && l.hold > CAPTURE / 2 && l.kind !== kind);
        const l = save || (skill.rush ? [3, ...near(team)] : [...near(team), 3]).map(n => g.lands[n]).find(l => !l.kind && g.mayLay(team, l.n));
        if (l && !g.play(team, i, NODES[l.n].x, NODES[l.n].y)) return;
      }
      if (wish < 0 || hand[wish].ready > g.tick) {
        const can = hand.map((h, i) => i).filter(i => hand[i].ready <= g.tick && CARDS[hand[i].card].hp);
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
  return {BONDS, RUSH, UNITS, TRIBES, READY, HAND, AURA_COST, AURAS, AURA_DECK, START, LAND_DECK, LAST, LAND_REST, TPS, CARDS, LANDS, TABLES, NODES, EDGES, ALL, MANA, DECK, MATCH, CAPTURE, create, bot, home};
})();
if (typeof module !== 'undefined') module.exports = Sim;
