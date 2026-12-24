// Brings the rules of the web prototype here: writes data/rules.json and the matches tests/golden.json that the
// Godot rules must repeat step by step.   node export_rules.cjs <path to prototype/card_table/sim.js>
const fs = require('fs'), path = require('path'), vm = require('vm');
const here = path.join(__dirname, '..'), src = fs.readFileSync(process.argv[2], 'utf8');
// Math.hypot may differ from a plain root in the last digit; Godot uses the plain root
const world = { module: {}, Math: Object.create(Math, Object.fromEntries(Object.getOwnPropertyNames(Math).map(k => [k, { value: k === 'hypot' ? (x, y) => Math.sqrt(x * x + y * y) : Math[k] }]))) };
const Sim = vm.runInNewContext(src.replace('dist(u, f) <= 48 +', 'dist(u, f) <= CARDS.firestorm.radius +').replace('const BONDS', 'const OUT = {SIGHT, TAUNT, PIERCE, OUTER_SPEED, REST_PER_MANA, LAND_FIRST, LINK_BY, MIDDLE_NEEDS}; const BONDS').replace('return {BONDS,', 'return {OUT, BONDS,') + ';Sim', world);
const { OUT } = Sim;

// Only here: two minutes, faster mana at the end, lands decide, overtime (numbers.match, rush, overtime); golden.json is played with the old clock
// What the 3D table changes in the rules: longer arms, nobody walks into the trees at the edge, a larger firestorm
Sim.CARDS.firestorm.radius = 74;
for (const c of Object.values(Sim.CARDS)) if (c.hp && !c.ranged) c.range += 26;
for (let n = 1; n < 6; n++) { Sim.NODES[n].w -= 36; Sim.NODES[n].h -= 38; }
const OWN = { name: '섞은 덱', text: '네 세력이 고루 든 덱', cards: ['mace_knight', 'elf_archer', 'bone_ogre', 'vampire', 'pikeman', 'scout', 'zombie', 'firestorm', 'ward', 'longshot', 'leech'] };
// The four peoples go by the names of their realms (the owner's choice, 12-25); the web prototype keeps the old words
const REALM = { human: '강철 왕국', elf: '은빛 숲', goblin: '붉은 송곳니', dark: '밤의 궁정' };
for (const k in REALM) for (const c of Object.values(Sim.CARDS)) if (c.text) c.text = c.text.replace(Sim.TRIBES[k] + ' 부여마법', REALM[k] + ' 부여마법');
Sim.CARDS.mace_knight.text = Sim.CARDS.mace_knight.text.replace('인간 둘', '강철 왕국 유닛 둘');
Sim.CARDS.pikeman.text = Sim.CARDS.pikeman.text.replace('다른 인간이', '다른 강철 왕국 유닛이');
Sim.CARDS.spiker.text = Sim.CARDS.spiker.text.replace('같은 땅 고블린마다', '같은 땅 붉은 송곳니마다');
Object.assign(Sim.TRIBES, REALM);
const data = {
  numbers: { capture: Sim.CAPTURE, match: 2400, rest_per_mana: OUT.REST_PER_MANA, land_rest: Sim.LAND_REST, land_first: OUT.LAND_FIRST, link_by: OUT.LINK_BY, rush: { time: 800, deck: Sim.RUSH.deck, mana: 2 }, overtime: { time: 1200, mana: 3 }, middle_needs: OUT.MIDDLE_NEEDS, middle_draw: 160,
    aura_cost: Sim.AURA_COST, hand: Sim.HAND, mana: Sim.MANA, deck: Sim.DECK, last: Sim.LAST, sight: OUT.SIGHT, taunt: OUT.TAUNT, pierce: OUT.PIERCE, outer_speed: 0.5 },
  places: Sim.NODES, edges: Sim.EDGES, cards: Sim.CARDS, units: Sim.UNITS, lands: Sim.LANDS, tribes: Sim.TRIBES, bonds: Sim.BONDS, ready: { own: OWN, ...Object.fromEntries(Object.entries(Sim.READY).map(([k, cards]) => [k, { name: Sim.TRIBES[k], cards }])) }, tables: Sim.TABLES,
};
const rows = (o, depth) => depth && o && typeof o === 'object' && !Array.isArray(o) ? '{\n' + Object.entries(o).map(([k, v]) => '\t'.repeat(3 - depth) + JSON.stringify(k) + ': ' + rows(v, depth - 1)).join(',\n') + '\n' + '\t'.repeat(2 - depth) + '}' : JSON.stringify(o);
fs.writeFileSync(path.join(here, 'data/rules.json'), rows(data, 2) + '\n');

// A unit's own folder may change its blows
for (const id of fs.readdirSync(path.join(here, 'units'))) { const f = path.join(here, 'units', id, 'unit.json'); if (!fs.existsSync(f)) continue; const u = JSON.parse(fs.readFileSync(f)); if (u.attacks) Sim.CARDS[id].attacks = u.attacks; }
const lands = ['land_forest', 'land_wheat', 'land_swamp'], full = d => [...d.slice(0, 8), ...lands, ...d.slice(8)];
const AURAS = Object.keys(Sim.AURAS), games = [];
for (let seed = 1; seed <= 30; seed++) {
  const table = Sim.TABLES[seed % 3], kinds = Object.keys(data.ready), deck = [...data.ready[kinds[seed % 5]].cards];
  if (seed > 15) for (let i = 8; i < 11; i++) deck[i] = AURAS[(seed * 3 + i) % AURAS.length]; // so that every enchantment is met
  const g = Sim.create(table, seed, [full(deck), table.ai.deck]), brains = [Sim.bot(g, 0, { pause: 60, guard: true, front: seed % 2 === 0, rush: seed % 4 === 0 }), Sim.bot(g, 1, table.ai)], snaps = [];
  while (g.winner === null) { for (const b of brains) b(); g.step(); if (g.tick % 60 === 0 || g.winner !== null) snaps.push([g.tick, g.units.length, ...[u => u.x, u => u.y, u => u.hp].map(f => g.units.reduce((s, u) => s + f(u), 0)), ...g.mana, ...g.decks.map(d => d.hp), g.lands.slice(1).map(l => (l.kind || '-')[0] + (l.owner ?? '-')).join('')].map(v => typeof v === 'number' ? +v.toFixed(6) : v)); }
  games.push({ seed, table: seed % 3, deck: full(deck), front: seed % 2 === 0, rush: seed % 4 === 0, winner: g.winner, why: g.why, plays: g.stats.plays, snaps });
}
fs.writeFileSync(path.join(here, 'tests/golden.json'), '[\n' + games.map(g => JSON.stringify(g)).join(',\n') + '\n]\n');
console.log(games.length, 'matches,', Object.keys(Sim.CARDS).length, 'cards; wins', [0, 1, 2].map(w => games.filter(g => g.winner === w).length).join('/'));
