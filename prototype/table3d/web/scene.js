// The 3D card table. The lands, roads and castles come from Blender (model.js, tex/), the four
// characters from ../characters (units/), and the fight itself from the rules of the 2D prototype
// (sim.js), twenty steps a second: a person against the computer (play.js holds the hand and the buttons),
// or two computer players to look at. This file only shows what happens there.
import * as T from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { clone } from 'three/addons/utils/SkeletonUtils.js';
import MODEL, { GROUND } from './model.js';
import { MOVES } from './units/moves.js';
import { effects, paper, rnd, pick, V } from './fx.js';
import { people } from './play.js';

/* global Sim */
const $ = id => document.getElementById(id), calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
const S = .74; // a character is about one unit tall; on the table it is this much
const mix = (a, b, t) => a + (b - a) * t, clamp = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v)), ease = t => { t = clamp(t); return t * t * (3 - 2 * t); }, wrap = a => Math.atan2(Math.sin(a), Math.cos(a));
const DOWN = [0, -1, 0], TEAM = ['#2fae8c', '#e0683a'];
const KIND = { // tip: from the hand to the end of the weapon
  mace_knight: { model: 'human', name: '철퇴 기사', size: 1, color: '#ffb52e', tip: .242, way: [.015, .122, .993], pace: .549, parts: { '': {} } }, // way: where the weapon points in the hand; pace: how far a second of walking goes; parts: metal, leather and cloth of their own for each mesh of the model whose name begins so (units/<model>_<part>.webp, _orm, _normal; '' is all the rest)
  elf_archer: { model: 'elf', name: '엘프 명사수', size: 1, color: '#8fdc3c', tip: 0, pace: .588, hand: 'bow', mirror: .7, parts: { '': {}, cloth: { alphaTest: .5, forceSinglePass: true }, bow: {} } },
  bone_ogre: { model: 'ogre', name: '뼈몽둥이 오우거', size: 1.22, color: '#ff8a2a', tip: .46 },
  vampire: { model: 'vampire', name: '뱀파이어', size: 1, color: '#e8203c', tip: .5 } };
const LANDS = ['wheat', 'forest', 'canyon', 'swamp', 'ice'];

const renderer = new T.WebGLRenderer({ canvas: $('c'), antialias: true, powerPreference: 'high-performance' });
let sharp = Math.min(2, devicePixelRatio || 1); renderer.setPixelRatio(sharp);
renderer.shadowMap.enabled = true; renderer.shadowMap.type = T.PCFShadowMap; renderer.toneMapping = T.NoToneMapping;
const scene = new T.Scene(); scene.background = new T.Color('#43294a'); scene.fog = new T.Fog('#43294a', 15, 30);
const camera = new T.PerspectiveCamera(30, 1, .1, 60); scene.add(camera);
const clock = { now: 0, dt: 0, shake: 0 }, wind = { value: 0 }, nearby = { value: 0 }, tall = { value: 1 };

// ---- light: a warm lamp from the upper left, soft violet from everywhere else
scene.add(new T.HemisphereLight('#fff3e2', '#a58aa8', 2.0));
const lamp = new T.DirectionalLight('#ffdca6', 2.35); lamp.position.set(-4.4, 7, 1.6); lamp.castShadow = true; lamp.shadow.mapSize.set(2048, 2048); lamp.shadow.bias = -.0008; lamp.shadow.normalBias = .012; lamp.shadow.radius = 3;
Object.assign(lamp.shadow.camera, { left: -4.2, right: 4.2, top: 4.4, bottom: -4.4, near: 1, far: 16 }); scene.add(lamp, lamp.target);

// ---- the table and what lies on it
const pictures = new T.TextureLoader(), bytes = s => Uint8Array.from(atob(s), c => c.charCodeAt(0)).buffer;
const picture = async file => { const t = await pictures.loadAsync(file); t.colorSpace = T.SRGBColorSpace; t.anisotropy = 8; return t; };
const SWAY = { land_wheat: [.03, -.6, -.38, .34], land_forest: [.016, .72, -.4, .3], land_swamp: [.018, 9, 9, .1] }; // how far, and round which building nothing moves
async function piece(name) {
  const m = MODEL[name], geo = new T.BufferGeometry();
  geo.setAttribute('position', new T.BufferAttribute(new Int16Array(bytes(m.position)), 4, true)); geo.setAttribute('normal', new T.BufferAttribute(new Int8Array(bytes(m.normal)), 4, true)); geo.setAttribute('uv', new T.BufferAttribute(new Uint16Array(bytes(m.uv)), 2, true));
  geo.setIndex(new T.BufferAttribute(m.wide ? new Uint32Array(bytes(m.index)) : new Uint16Array(bytes(m.index)), 1));
  const map = await picture(`tex/${name}.jpg`); map.flipY = false;
  const mat = new T.MeshLambertMaterial({ map }), sway = !calm && SWAY[name];
  mat.onBeforeCompile = s => { s.uniforms.near = nearby; s.uniforms.tall = tall; s.vertexShader = 'varying float vUp;\n' + s.vertexShader.replace('#include <project_vertex>', '#include <project_vertex>\n vUp = (modelMatrix * vec4(transformed, 1.)).y;'); // tall things between the eye and the fight are thinned out
    s.fragmentShader = 'uniform float near; uniform float tall; varying float vUp;\n' + s.fragmentShader.replace('#include <clipping_planes_fragment>', '#include <clipping_planes_fragment>\n if (vUp > .13 && (near - vViewPosition.z) * 3. * smoothstep(.3, .44, gl_FragCoord.y / tall) > fract(52.98 * fract(dot(gl_FragCoord.xy, vec2(.0671, .00584))))) discard;');
    if (!sway) return; s.uniforms.wind = wind; s.uniforms.still = { value: new T.Vector4(...sway) };
    s.vertexShader = 'uniform float wind; uniform vec4 still;\n' + s.vertexShader.replace('#include <begin_vertex>', `#include <begin_vertex>
      { vec3 w = transformed * float(${m.size}); float k = smoothstep(.1, .5, w.y) * still.x * smoothstep(still.w, still.w + .1, distance(w.xz, still.yz)); float gust = .6 + .4 * sin(wind * .5 + w.x);
        transformed.x += sin(wind * 1.9 + w.x * 3. + w.z * 2.) * k * gust / float(${m.size}); transformed.z += cos(wind * 1.4 + w.z * 3.) * k * .5 / float(${m.size}); }`); }; mat.customProgramCacheKey = () => sway ? name : 'still';
  const mesh = new T.Mesh(geo, mat); mesh.scale.setScalar(m.size); mesh.position.fromArray(m.at); mesh.quaternion.fromArray(m.turn); mesh.castShadow = mesh.receiveShadow = true; mesh.frustumCulled = false; return mesh;
}
const TW = {};

// ---- the world of the characters: a group measured in body heights. Field points of the rules -> this group
const world = new T.Group(); world.scale.setScalar(S); scene.add(world);
const wx = x => (x - 220) / 100 / S, wz = y => (y - 325) / 100 / S;
let ground = GROUND; // how high it is, every 5 points of the field, for the lands as they lie now
function height(x, z) { const u = clamp((x * S * 100 + 220) / 5, 0, 87.99), v = clamp((z * S * 100 + 325) / 5, 0, 129.99), i = u | 0, j = v | 0, a = u - i, b = v - j, g = (p, q) => ground[q * 89 + p] / 1000; return mix(mix(g(i, j), g(i + 1, j), a), mix(g(i, j + 1), g(i + 1, j + 1), a), b) / S; }
const fx = effects(world, camera, clock), { spark, burst, dust, blow, mark, Sweep, PUFF, STAR, LEAF, RING, ringArt, crackArt } = fx;
const spot = (x, y) => { const p = V(wx(x), 0, wz(y)); p.y = height(p.x, p.z); return p; };
const later = []; const after = (t, f) => later.push({ t, f });
const shake = k => { if (!calm) clock.shake = Math.max(clock.shake, k); };

/* ---------- characters ---------- */
const STOCK = {}; // model name -> {scene, clips, skin}
// the knight's steel mirrors a small sky of its own: warm lamp, violet room, dark table
const mirror = (() => {
  const s = new T.Scene(), g = new T.SphereGeometry(10, 32, 24), c = new Float32Array(g.attributes.position.count * 3), k = new T.Color(), low = new T.Color('#6b5040'), mid = new T.Color('#d6c0ac'), top = new T.Color('#e9e2e0');
  for (let i = 0; i < c.length / 3; i++) { const y = g.attributes.position.getY(i) / 10; k.copy(mid).lerp(y < 0 ? low : top, Math.min(1, Math.abs(y) * 2.2)).toArray(c, i * 3); }
  g.setAttribute('color', new T.BufferAttribute(c, 3)); s.add(new T.Mesh(g, new T.MeshBasicMaterial({ vertexColors: true, side: T.BackSide })));
  const light = (x, y, z, w, h, color, e) => { const m = new T.Mesh(new T.PlaneGeometry(w, h), new T.MeshBasicMaterial({ color: new T.Color(color).multiplyScalar(e), side: T.DoubleSide })); m.position.set(x, y, z); m.lookAt(0, 0, 0); s.add(m); };
  light(-5, 6, 3, 4, 4, '#ffe0ac', 7); light(6, 4, 2, 2, 5, '#dccbff', 3); light(1, 4, -7, 6, 2, '#ffd9a0', 3.5);
  const p = new T.PMREMGenerator(renderer), t = p.fromScene(s, .03).texture; p.dispose(); return t; })();
const shadeArt = paper(128, 128, g => { const f = g.createRadialGradient(64, 64, 6, 64, 64, 62); f.addColorStop(0, '#fff'); f.addColorStop(.62, '#fff9'); f.addColorStop(.8, '#fff'); f.addColorStop(.92, '#ffff'); f.addColorStop(1, '#fff0'); g.fillStyle = f; g.fillRect(0, 0, 128, 128); });
const discGeo = new T.PlaneGeometry(1, 1).rotateX(-Math.PI / 2);
class Actor {
  constructor(card) {
    const k = this.k = KIND[card], s = STOCK[k.model]; Object.assign(this, { card, moves: MOVES[k.model], root: clone(s.scene), pos: V(), push: V(), vel: V(), last: V() });
    this.mix = new T.AnimationMixer(this.root); this.act = {}; world.add(this.root);
    for (const c of s.clips) { const a = this.act[c.name] = this.mix.clipAction(c); if (!this.moves[c.name].loop) { a.setLoop(T.LoopOnce); a.clampWhenFinished = true; } }
    this.flash = { value: 0 };
    this.root.traverse(o => { if (!o.isMesh) return; o.castShadow = o.receiveShadow = true; o.frustumCulled = false;
      const part = k.parts && (Object.keys(k.parts).find(p => p && o.name.startsWith(p)) || ''), q = k.parts && s.skins[part];
      o.material = q ? new T.MeshStandardMaterial({ map: q.color, roughnessMap: q.orm, metalnessMap: q.orm, normalMap: q.normal, normalScale: new T.Vector2(1, -1), metalness: 1, roughness: 1, envMap: mirror, envMapIntensity: k.mirror || 1.35, side: T.DoubleSide, ...k.parts[part] }) : new T.MeshLambertMaterial({ map: s.skin, side: T.DoubleSide, alphaTest: k.model === 'ogre' ? .5 : 0, emissive: '#ffffff', emissiveMap: s.skin, emissiveIntensity: .2 }); o.material.shadowSide = T.FrontSide;
      o.material.onBeforeCompile = q => { q.uniforms.flash = this.flash; q.fragmentShader = 'uniform float flash;\n' + q.fragmentShader.replace('#include <opaque_fragment>', 'outgoingLight = mix(outgoingLight, vec3(1., .96, .86), flash);\n#include <opaque_fragment>'); }; });
    const bone = n => this.root.getObjectByName(n); this.weapon = bone(k.hand || 'weapon'); this.foot = bone('footR'); this.head = bone('head'); this.shield = bone('shield'); this.sweep = new Sweep(k.color);
    this.disc = new T.Mesh(discGeo, new T.MeshBasicMaterial({ map: shadeArt, transparent: true, depthWrite: false, opacity: .55, polygonOffset: true, polygonOffsetFactor: -3 })); this.disc.renderOrder = 1; world.add(this.disc);
  }
  begin(u) {
    this.u = u; this.id = u.id; this.team = u.team; this.pos.copy(spot(u.x, u.y)); this.last.copy(this.pos); this.push.set(0, 0, 0); this.face = this.want = u.team ? 0 : Math.PI; this.hp = this.show = u.hp / u.max;
    Object.assign(this, { met: false, bat: false, dead: 0, hold: 0, age: 0, plan: [], swing: 0, atk: null, tick: 0, far: 0, cue: null, side: rnd(6), gone: false, auraT: 0 });
    this.disc.material.color.set(TEAM[u.team]); this.root.visible = this.disc.visible = true; this.mix.stopAllAction(); this.now = null; this.play('idle'); return this;
  }
  end() { this.root.visible = this.disc.visible = this.sweep.o.visible = false; this.sweep.p.length = 0; this.u = null; this.gone = true; }
  play(n, fade = .1, speed = 1) {
    const a = this.act[n]; if (this.now === a && this.moves[n].loop) { a.timeScale = speed; return; }
    if (this.now && this.now !== a) this.now.fadeOut(fade); a.reset(); a.timeScale = speed; if (this.now) a.fadeIn(this.now === a ? .04 : fade); a.play();
    this.now = a; this.clip = n; this.t = 0; this.done = this.moves[n].loop ? Infinity : this.moves[n].len / speed; this.hits = this.moves[n].hit.map(h => h / speed);
  }
  get busy() { return this.t < this.done && this.done < 1e9; }
  get striking() { return this.busy && this.clip.startsWith('atk'); }
  mid(up = .62) { return V(this.pos.x, this.pos.y + up * this.k.size, this.pos.z); }
  tip(out, k = 1) { (this.k.tip ? out.fromArray(this.k.way || DOWN).multiplyScalar(this.k.tip * k).applyMatrix4(this.weapon.matrixWorld) : out.setFromMatrixPosition(this.foot.matrixWorld)); return out.divideScalar(S); }
}
// A card without a body of its own yet: a small standing card with its mark. Same calls as an Actor, so that the fight does not care.
const tokenArt = {};
class Token {
  constructor(card) {
    const c = Sim.CARDS[card], tall = .42 + c.r * .016, w = tall * .72; this.card = card; this.k = { model: 'token', size: tall + .12, color: LOOK[c.tribe].light }; this.moves = {}; this.hits = []; this.flash = { value: 0 };
    Object.assign(this, { pos: V(), push: V(), vel: V(), last: V(), root: new T.Group(), body: new T.Group(), sweep: { o: {}, p: [] } });
    const map = tokenArt[card] ||= paper(220, 300, x => { x.fillStyle = LOOK[c.tribe].dark; x.beginPath(); x.roundRect(0, 0, 220, 300, 26); x.fill(); x.fillStyle = LOOK[c.tribe].light; x.beginPath(); x.roundRect(12, 12, 196, 276, 16); x.fill(); x.textAlign = 'center'; x.textBaseline = 'middle'; x.fillStyle = '#241a2b'; x.font = `800 130px ${FONT}`; x.fillText(c.mark, 110, 118); fit(x, c.name, 110, 238, 184, 40); });
    this.face3 = new T.MeshLambertMaterial({ map, transparent: true, emissive: '#ffffff', emissiveMap: map, emissiveIntensity: .35 }); const front = new T.Mesh(plate(w, tall, .05), this.face3), back = new T.Mesh(front.geometry, new T.MeshLambertMaterial({ color: LOOK[c.tribe].dark, side: T.BackSide })); front.position.y = back.position.y = tall / 2 + .05; back.position.z = -.012; back.castShadow = true;
    this.base = new T.Mesh(new T.CylinderGeometry(.17 + c.r * .004, .19 + c.r * .004, .06, 28), new T.MeshLambertMaterial()); this.base.position.y = .03; this.base.castShadow = this.base.receiveShadow = true; this.body.add(front, back); this.root.add(this.base, this.body); world.add(this.root);
  }
  begin(u) { this.u = u; this.id = u.id; this.team = u.team; this.pos.copy(spot(u.x, u.y)); this.last.copy(this.pos); this.push.set(0, 0, 0); this.off = V(); this.hp = this.show = u.hp / u.max; this.base.material.color.set(TEAM[u.team]); this.body.rotation.set(0, 0, 0); this.root.visible = true; Object.assign(this, { met: false, bat: false, dead: 0, hold: 0, age: 0, plan: [], atk: null, clip: '', t: 0, gone: false, hop: 0, step: rnd(6), auraT: 0 }); return this; }
  end() { this.root.visible = false; this.u = null; this.gone = true; }
  play() {}
  get busy() { return false; }
  get striking() { return false; }
  mid(up = .62) { return V(this.pos.x, this.pos.y + up * this.k.size, this.pos.z); }
  greet() { this.met = true; this.hop = 1; this.u.stun = 18; }
  act(dt, f) {
    const a = this, u = a.u; a.age += dt; a.flash.value *= Math.exp(-14 * dt); a.hop = Math.max(0, a.hop - dt * 1.6); let lean = 0, thrust = 0, up = Math.abs(Math.sin(a.hop * Math.PI * 2)) * .12;
    if (u) {
      const k = 1 - Math.exp(-13 * dt); a.pos.x += (wx(mix(u.px, u.x, f)) - a.pos.x) * k; a.pos.z += (wz(mix(u.py, u.y, f)) - a.pos.z) * k; const speed = Math.hypot(a.pos.x - a.last.x, a.pos.z - a.last.z) / Math.max(dt, .001); a.last.copy(a.pos);
      if (speed > .08) { a.step += dt * 9; up += Math.abs(Math.sin(a.step)) * .07; lean = Math.sin(a.step) * .09; }
      if (u.target) a.want = Math.atan2(wx(u.target.x) - a.pos.x, wz(u.target.y) - a.pos.z);
      if (u.atk && !u.stun) for (const h of u.atk.hits) { const q = (u.t + f - h[0]) / 20; if (q > -.25 && q < .2) thrust = Math.max(thrust, q < 0 ? 1 + q * 4 : 1 - q * 5); }
      if (u.atk && u.atk.spin && !u.stun) lean = 0;
      const foe = actorOf(u.target); if (foe && !a.met && u.spawn <= 0 && !u.atk && Math.hypot(u.target.x - u.x, u.target.y - u.y) < (u.c.ranged ? 150 : 100)) { a.greet(); if (!foe.met && !foe.u.atk && foe.u.spawn <= 0) greet(foe, a); }
      shimmer(a, dt);
    } else { a.dead += dt; if (a.dead > .75) { for (let i = 0; i < 8; i++) spark(V(a.pos.x + rnd(-.2, .2), a.pos.y + .1, a.pos.z + rnd(-.2, .2)), { pic: STAR, color: pick(['#fff0b8', TEAM[a.team]]), size: rnd(.06, .12), life: .8, vy: rnd(.4, 1.1), drag: .6, spin: 4 }); a.end(); return; } }
    a.push.multiplyScalar(Math.exp(-7 * dt)); a.off.addScaledVector(a.push, dt).multiplyScalar(Math.exp(-3.5 * dt)); const far = u && u.c.ranged ? -.05 : .16, x = a.pos.x + a.off.x + Math.sin(a.want || 0) * thrust * far, z = a.pos.z + a.off.z + Math.cos(a.want || 0) * thrust * far; a.pos.y = mix(a.pos.y, height(x, z), 1 - Math.exp(-12 * dt));
    const rise = clamp((a.age - .5) / .35); a.root.position.set(x, a.pos.y + up, z); a.root.scale.setScalar(a.age < .5 && u ? .001 : .4 + .6 * ease(rise) + Math.sin(rise * Math.PI) * .12); a.root.rotation.y = Math.atan2(camera.position.x / S - x, camera.position.z / S - z);
    a.body.rotation.x = -.22 + thrust * .3 - (a.dead ? ease(a.dead / .4) * 1.35 : u && u.down > 0 ? .9 : 0); a.body.rotation.z = lean; a.face3.emissiveIntensity = .35 + a.flash.value * 5; a.face3.opacity = u && u.auras.cloak > game.tick ? .45 : 1;
  }
}
const actors = [], spare = {}; // on the table; resting
const actorOf = u => u && !u.deck ? actors.find(a => a.id === u.id && !a.dead) : null;
function enter(u) { const a = spare[u.card]?.pop() || (KIND[u.card] ? new Actor(u.card) : new Token(u.card)); actors.push(a.begin(u)); return a; }

function toBats(a, on) {
  if (a.bat === on) return; a.bat = on; a.root.visible = !on; const p = a.mid();
  burst(p, 12, 1.3, { color: ['#3a2336', '#5a2b44', '#7c2f45'], size: .3, grow: .6, life: .5, drag: 3, alpha: .75 }); spark(p, { pic: RING, color: '#d8405a', size: .2, grow: 3, life: .3, floor: false });
}
function leaves(a, n) { for (let i = 0; i < n; i++) spark(V(0, a.pos.y + rnd(.05, .3), 0), { pic: LEAF, color: pick(['#8fbf58', '#c8e08a', '#e3c65c']), size: rnd(.08, .14), life: rnd(.8, 1.3), vy: rnd(.4, .9), drag: .3, spin: rnd(-6, 6), orbit: { p: a.pos, a: rnd(6.28), r: rnd(.25, .45), w: rnd(5, 8), dr: rnd(0, .12) } }); }

// two who meet for the first time do not strike at once: each shows who it is
function greet(a, foe) { if (a.greet) return a.greet(); a.met = true; if (a.bat) toBats(a, false); a.cue = {}; a.play('ready', .12, 1.12); a.u.stun = Math.ceil(a.done * 20); if (foe) a.want = Math.atan2(foe.pos.x - a.pos.x, foe.pos.z - a.pos.z); }
const A = V(), B = V();
function greetFx(a) { // the knight strikes out with his shield
  const c = a.cue, at = (k, t) => !c[k] && a.t > t && (c[k] = true), m = a.k.model;
  if (m === 'human') a.hits.forEach((h, i) => { if (at('h' + i, h)) { const p = V().setFromMatrixPosition(a.shield.matrixWorld).divideScalar(S); spark(p, { pic: STAR, color: '#fff3c4', size: .5, grow: 1, life: .14, floor: false }); spark(p, { pic: RING, color: '#ffe3a0', size: .12, grow: 3, life: .3, floor: false }); burst(p, 8, 2, { pic: STAR, color: ['#fff3c4', '#ffb84d'], size: .07, life: .4, g: 5 }); } });
  if (m === 'ogre' && a.t > a.hits[0] && a.t < a.hits[0] + .6 && (c.r = (c.r || 0) - clock.dt) <= 0) { c.r = .13; const p = V().setFromMatrixPosition(a.head.matrixWorld).divideScalar(S); p.y += .08; mark(p, ringArt, .15, 3.4, .36, '#fff0c8', true); shake(.012); dust(a.pos, 3, 1.1); }
  if (m === 'elf') { if (at('a', .05)) leaves(a, 14); if (at('b', .45)) leaves(a, 10); }
  if (m === 'vampire' && at('v', a.hits[0])) { burst(a.mid(), 10, 1.6, { color: ['#7c2f45', '#3a2336'], size: .2, grow: .5, life: .5, drag: 3, alpha: .7 }); mark(a.pos, ringArt, .4, 3, .4, '#d8405a'); }
}

// a blow of the rules begins: choose a move and start it so that it lands on the same tick (her string sings as the arrow of the rules flies)
function swing(a) {
  const u = a.u, k = a.k.model, due = Math.max(.05, (u.atk.hits[0][0] - u.t) / 20) + (k === 'elf' ? .07 : 0), left = (u.atk.len - u.t) / 20, clip = k === 'elf' ? 'atk1' : k === 'human' ? (u.atk.hits.length > 1 ? 'atk2' : 'atk1') : 'atk' + (a.swing++ % 2 + 1), h = MOVES[k][clip].hit[0], sp = clamp(h / due, 1, 2.4);
  a.plan = [{ t: Math.max(0, due - h / sp), clip, sp, real: true }];
  const end = a.plan[0].t + MOVES[k][clip].len / sp, other = clip === 'atk1' ? 'atk2' : 'atk1'; // time to spare: a second cut, which the other one parries
  if (k === 'vampire' && !u.target?.deck && left - end > MOVES[k][other].len / 1.35 - .3) a.plan.push({ t: end - .18, clip: other, sp: 1.35, real: false });
}
function contact(a, i) { // the weapon arrives, in the picture
  const foe = actorOf(a.u?.target), fwd = V(Math.sin(a.face), 0, Math.cos(a.face));
  if (a.k.model === 'ogre' && a.clip === 'atk2') { const g = a.pos.clone().addScaledVector(fwd, .95); g.y = height(g.x, g.z); mark(g, crackArt, 1.5, .25, 2.4); mark(g, ringArt, .5, 5, .4, '#f3dfb2'); dust(g, 16, 1.6); burst(g.clone().add(V(0, .05, 0)), 10, 2.6, { color: ['#a88a63', '#8a6e50', '#cbb288'], size: .09, life: .8, g: 6, drag: .4, y0: g.y }); shake(.035); }
  if (a.real && (!i || a.k.model === 'human')) return; // what a true hit does is shown by the one who is hit
  if (foe && !foe.bat) { const p = foe.mid(.7).addScaledVector(fwd, -.36); spark(p, { pic: STAR, color: '#fffbe6', size: .4, grow: 1.4, life: .12, floor: false }); burst(p, 8, 2.4, { pic: STAR, color: ['#fff', '#ffe9a8'], size: .07, life: .35, g: 4 }); foe.push.addScaledVector(fwd, .5); if (!foe.busy && foe.moves.block) foe.play('block', .05, 1.1); }
}
function wound(a, share, by, arrow) { // a has lost this share of its health
  const dir = by ? V(a.pos.x - by.pos.x, 0, a.pos.z - by.pos.z).normalize() : V(rnd(-1, 1), 0, rnd(-1, 1)).normalize(), heavy = share > .16, p = a.mid(rnd(.55, .8)).addScaledVector(dir, -.22);
  if (a.bat) toBats(a, false); a.flash.value = .17; blow(p, by ? by.k.color : '#ffd873', heavy && !arrow); a.push.addScaledVector(dir, (arrow ? .5 : heavy ? 1.9 : 1.1) * (a.k.model === 'ogre' ? .5 : 1)); a.hold = by && !arrow ? .06 : 0; if (by && !arrow) by.hold = heavy ? .09 : .05; if (heavy) shake(.02); dust(a.pos, 3);
  if (a.clip === 'ready' && a.busy && a.u) a.u.stun = 0; // a hit ends the greeting
  if (by?.k.model === 'vampire') for (let i = 0; i < 7; i++) { const q = p.clone().add(V(rnd(-.15, .15), rnd(-.15, .15), rnd(-.15, .15))), v = by.mid().sub(q).multiplyScalar(1.9); spark(q, { color: '#e0334d', size: rnd(.06, .12), life: .5, vx: v.x, vy: v.y, vz: v.z, drag: 0, floor: false }); }
  if (!a.dead && !a.striking && !a.plan.some(q => q.t < .3)) { if (!heavy && a.moves.block && Math.random() < .3) a.play('block', .05, 1.1); else if (a.clip !== 'hit' || a.t > .2) a.play('hit', .05, 1.15); }
}
function fall(a, dir) { if (a.bat) toBats(a, false); a.dead = .001; a.u = null; a.plan = []; a.hold = .1; a.play('fall', .06); if (dir) a.push.addScaledVector(dir, 1.3); }

const arrowGeo = new T.CylinderGeometry(.009, .009, .4, 5).rotateX(Math.PI / 2), arrowMat = new T.MeshBasicMaterial({ color: '#fff3c0' }), shots = [];
function loose(from, to, time, tint, bend = .12) { const o = new T.Mesh(arrowGeo, arrowMat); world.add(o); o.position.copy(from); shots.push({ o, from, to, t: 0, time, tint, bend: bend * from.distanceTo(to) }); }
function runShots(dt) { for (let i = shots.length; i--;) { const s = shots[i]; s.t += dt; const k = s.t / s.time, at = q => V().lerpVectors(s.from, s.to, q).add(V(0, Math.sin(Math.PI * clamp(q)) * s.bend, 0)); if (k >= 1) { world.remove(s.o); shots.splice(i, 1); continue; }
  s.o.position.copy(at(k)); s.o.lookAt(at(k + .05).multiplyScalar(S)); spark(s.o.position, { color: pick(s.tint), size: .09, life: .24, alpha: .75, floor: false }); if (Math.random() < .3 && s.tint[0] === '#f2ffd0') spark(s.o.position, { pic: LEAF, color: '#a5cc66', size: .08, life: .5, vy: -.2, vx: rnd(-.3, .3), spin: 5 }); } }

function shimmer(a, dt) { // an enchantment shows as sparks of its tribe
  const u = a.u; if ((a.auraT -= dt) >= 0) return; a.auraT = .09; const on = Object.keys(u.auras).find(n => u.auras[n] > game.tick); if (!on) return;
  const c = AURA[Sim.CARDS[on].tribe], r = .34 * a.k.size, w = rnd(6.28); spark(V(a.pos.x + Math.cos(w) * r, a.pos.y + .05, a.pos.z + Math.sin(w) * r), { pic: pick([PUFF, STAR]), color: pick(c), size: rnd(.07, .15), life: .9, vy: rnd(.6, 1.1), drag: .4, spin: 3 });
}
function act(a, dt, f) { // one character, one frame. f: how far between two steps of the rules
  if (a.act instanceof Function) return a.act(dt, f);
  const u = a.u; a.age += dt; a.flash.value *= Math.exp(-14 * dt); const still = a.hold > 0; a.hold -= dt; const step = still ? dt * .08 : dt;
  if (u) {
    const foe = actorOf(u.target), tx = wx(mix(u.px, u.x, f)), tz = wz(mix(u.py, u.y, f)), k = 1 - Math.exp(-13 * dt); a.pos.x += (tx - a.pos.x) * k; a.pos.z += (tz - a.pos.z) * k;
    a.vel.set(a.pos.x - a.last.x, 0, a.pos.z - a.last.z).divideScalar(Math.max(dt, .001)); a.last.copy(a.pos); const speed = a.vel.length(), goal = u.target; a.speed = mix(a.speed || 0, speed, 1 - Math.exp(-10 * dt));
    if (goal) a.want = Math.atan2(wx(goal.x) - a.pos.x, wz(goal.y) - a.pos.z); else if (a.speed > .08) a.want = Math.atan2(a.vel.x, a.vel.z);
    const away = goal ? Math.hypot(goal.x - u.x, goal.y - u.y) : 1e3;
    if (goal && !goal.deck && foe && !a.met && u.spawn <= 0 && !u.atk && away < (u.c.ranged ? 150 : 100)) { greet(a, foe); if (!foe.met && !foe.u.atk && foe.u.spawn <= 0) greet(foe, a); }
    // the vampire crosses the table as a cloud of bats
    if (a.k.model === 'vampire') { a.far = a.speed > .2 && away > 85 && u.spawn <= 0 && !a.busy ? a.far + dt : 0; if (a.far > .25) toBats(a, true); else if (a.bat && (away < 70 || a.speed < .1 || u.atk)) { toBats(a, false); a.play('idle', .02); } }
    if (u.atk && (a.atk !== u.atk || u.t < a.tick)) swing(a); a.atk = u.atk; a.tick = u.t; if (!u.atk && u.stun > 0) a.plan = a.plan.filter(q => !q.real);
    for (const q of a.plan) q.t -= dt; const q = a.plan[0]; if (q && q.t <= 0) { a.plan.shift(); a.real = q.real; a.play(q.clip, .09, q.sp); }
    if (!a.busy && !a.bat) { if (a.speed > .1) a.play('walk', .15, clamp(a.speed / (a.k.pace || .62), .7, 1.8)); else a.play(a.moves.guard && a.met && u.target ? 'guard' : 'idle', .2); }
    if (a.speed > .15 && !a.bat) { if (a.k.model === 'ogre' && (a.stepT = (a.stepT || 0) - dt) < 0) { a.stepT = .5; dust(a.pos, 4, 1); } else if (a.k.model === 'elf' && Math.random() < dt * 7) spark(V(a.pos.x, a.pos.y + .05, a.pos.z), { pic: LEAF, color: pick(['#8fbf58', '#c8e08a']), size: .1, life: .9, vy: rnd(.3, .7), vx: rnd(-.4, .4), vz: rnd(-.4, .4), drag: 1, spin: 6 }); else if (Math.random() < dt * 4) dust(a.pos, 1, .7); }
    shimmer(a, dt);
  } else { a.dead += dt; if (a.dead > 1.9) { for (let i = 0; i < 10; i++) spark(V(a.pos.x + rnd(-.4, .4), a.pos.y + .1, a.pos.z + rnd(-.4, .4)), { pic: STAR, color: pick(['#fff0b8', '#ffd873', TEAM[a.team]]), size: rnd(.06, .13), life: rnd(.6, 1.1), vy: rnd(.4, 1.2), drag: .6, spin: 4 }); a.end(); return; } }
  a.push.multiplyScalar(Math.exp(-7 * dt)); a.off = (a.off || V()).addScaledVector(a.push, dt).multiplyScalar(Math.exp(-3.5 * dt)); // pushed, then back in place
  const before = a.t; a.t += step; if (a.clip.startsWith('atk')) a.hits.forEach((h, i) => { if (before < h && a.t >= h) contact(a, i); }); if (a.clip === 'ready' && a.busy) greetFx(a); if (a.clip === 'fall' && before < .72 && a.t >= .72) { dust(a.pos, 12, 1.3); if (a.k.model === 'ogre') shake(.03); }
  const h0 = a.hits?.[0] || 1, lunge = a.clip.startsWith('atk') && a.k.model !== 'elf' && a.busy ? Math.sin(Math.PI * clamp(a.t / (h0 * 2))) * .13 : 0, circle = u && u.target && !calm ? Math.sin(clock.now * .9 + a.side) * .09 : 0;
  a.face += wrap(a.want - a.face) * (1 - Math.exp(-10 * dt)); const s = Math.sin(a.face), c = Math.cos(a.face), x = a.pos.x + a.off.x + s * lunge + c * circle, z = a.pos.z + a.off.z + c * lunge - s * circle; a.pos.y = mix(a.pos.y, height(x, z), 1 - Math.exp(-12 * dt));
  const rise = u ? clamp((a.age - .55) / .45) : 1, grow = u && a.age < 1.05 ? rise <= 0 ? .001 : 1 + Math.sin(rise * Math.PI) * .16 - (1 - ease(rise)) : 1, sink = a.dead > 1.4 ? (a.dead - 1.4) * .5 : 0;
  a.root.position.set(x, a.pos.y - sink * .5, z); a.root.rotation.y = a.face; a.root.scale.set(a.k.size * (.35 + .65 * grow), a.k.size * Math.max(.001, grow), a.k.size * (.35 + .65 * grow)); if (!a.bat) a.root.visible = grow > .01;
  a.disc.position.set(a.pos.x + a.off.x, a.pos.y + .012, a.pos.z + a.off.z); a.disc.scale.setScalar(.78 * a.k.size * Math.min(1, grow) * (a.dead ? clamp(1 - a.dead) : 1)); a.disc.visible = a.disc.scale.x > .01;
  a.mix.update(step); if (a.root.visible) a.root.updateMatrixWorld(true);
  const on = a.striking && a.k.model !== 'elf' && a.hits.some(h => a.t > h - .13 && a.t < h + .1); a.sweep.add(a.tip(A, .35), a.tip(B), on && a.root.visible, dt);
}
const AURA = { human: ['#ffe39a', '#fff6d8'], elf: ['#a9dd6b', '#e3f7b5'], goblin: ['#ff8a3c', '#ffd07a'], dark: ['#c0426a', '#8c4fc0'] };

/* ---------- health bars: small ribbons that face the eye ---------- */
const BARS = 64, barGeo = new T.InstancedBufferGeometry().copy(new T.PlaneGeometry(1, 1)), barAt = new T.InstancedBufferAttribute(new Float32Array(BARS * 4), 4), barIs = new T.InstancedBufferAttribute(new Float32Array(BARS * 3), 3); barGeo.setAttribute('at', barAt); barGeo.setAttribute('is', barIs);
const bars = new T.Mesh(barGeo, new T.ShaderMaterial({ transparent: true, depthTest: false, depthWrite: false, vertexShader: 'attribute vec4 at; attribute vec3 is; varying vec3 k; varying vec2 p; void main(){ k = is; p = position.xy + .5; vec4 m = viewMatrix * vec4(at.xyz, 1.); m.xy += position.xy * vec2(at.w, .07) * clamp(-m.z / 9., .38, 1.); gl_Position = projectionMatrix * m; }',
  fragmentShader: `varying vec3 k; varying vec2 p; void main(){ vec2 r = vec2(.07 / k.z, 1.); vec2 e = min(p, 1. - p) / vec2(r.x, 1.); float d = min(e.x, e.y); vec2 c = max(vec2(.5) - e, 0.); if (length(c) > .5) discard; vec3 col = vec3(.13, .08, .11); if (length(c) < .3 && d > .16) { col = p.x < k.x ? (k.y < .5 ? vec3(.25, .78, .55) : vec3(.93, .42, .25)) : vec3(.3, .2, .24); if (p.y > .58 && p.x < k.x) col += .16; } gl_FragColor = vec4(col, .95); }` })); bars.frustumCulled = false; bars.renderOrder = 9; scene.add(bars);
function showBars() { let n = 0; const put = (x, y, z, w, v, t) => { if (n < BARS) { barAt.setXYZW(n, x, y, z, w); barIs.setXYZ(n++, v, t, w); } };
  for (const a of actors) { if (!a.u || a.age < 1) continue; a.show += (a.u.hp / a.u.max - a.show) * .15; put((a.pos.x + a.off.x) * S, (a.pos.y + 1.2 * a.k.size) * S, (a.pos.z + a.off.z) * S, .36 * a.k.size, a.show, a.team); }
  game.decks.forEach((d, i) => { deckShow[i] += (Math.max(0, d.hp / d.max) - deckShow[i]) * .1; const m = MODEL[i ? 'deck_rust' : 'deck_jade'].at; put(m[0], playing ? .2 : i ? 1.62 : 1.5, m[2] + (playing ? (i ? .66 : .3) : 0), .8, deckShow[i], i); });
  barGeo.instanceCount = n; barAt.needsUpdate = barIs.needsUpdate = true; }
const deckShow = [1, 1], LOOK = { human: { light: '#cfdcec', dark: '#3f5f86' }, elf: { light: '#8fe0c4', dark: '#1d6f62' }, goblin: { light: '#dcd765', dark: '#6d6a14' }, dark: { light: '#cfaaea', dark: '#5c4191' }, spell: { light: '#f0b45c', dark: '#6a3a2a' } };

/* ---------- whose land it is: a glowing hem and a flag ---------- */
const hems = [];
function hem(n) {
  const m = MODEL['land_' + LANDS[n - 1]], g = new T.Group(); g.position.fromArray(m.at); g.quaternion.fromArray(m.turn); scene.add(g); hems[n] = { g };
  const round = (P, w, h, r) => { P.moveTo(-w + r, -h); P.lineTo(w - r, -h); P.quadraticCurveTo(w, -h, w, -h + r); P.lineTo(w, h - r); P.quadraticCurveTo(w, h, w - r, h); P.lineTo(-w + r, h); P.quadraticCurveTo(-w, h, -w, h - r); P.lineTo(-w, -h + r); P.quadraticCurveTo(-w, -h, -w + r, -h); return P; };
  const shape = round(new T.Shape(), .975, .695, .09); shape.holes.push(round(new T.Path(), .945, .665, .07)); const rim = new T.Mesh(new T.ShapeGeometry(shape, 5).rotateX(-Math.PI / 2), new T.MeshBasicMaterial({ transparent: true, polygonOffset: true, polygonOffsetFactor: -2 })); rim.position.y = .032; g.add(rim);
  const pole = new T.Mesh(new T.CylinderGeometry(.011, .014, .5, 7).translate(0, .25, 0), new T.MeshLambertMaterial({ color: '#8d6547' })), knob = new T.Mesh(new T.SphereGeometry(.022, 9, 7).translate(0, .51, 0), new T.MeshLambertMaterial({ color: '#f0c95c' }));
  const cloth = new T.Mesh(new T.PlaneGeometry(.26, .16, 10, 3).translate(.13, 0, 0), new T.MeshLambertMaterial({ side: T.DoubleSide, emissive: '#ffffff', emissiveIntensity: .12 })); cloth.material.onBeforeCompile = s => { s.uniforms.wind = wind; s.vertexShader = 'uniform float wind;\n' + s.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\n transformed.z += sin(position.x * 24. - wind * 5.) * position.x * .16; transformed.y -= position.x * position.x * .5; transformed.y *= 1. - position.x * 1.4;'); };
  const f = new T.Group(); f.add(pole, knob, cloth); f.position.set(n % 2 ? -.86 : .86, .04, n === 3 ? .58 : n < 3 ? .6 : -.58); for (const o of [pole, knob, cloth]) o.castShadow = true; g.add(f); Object.assign(hems[n], { rim, cloth, up: 1, glow: 0, team: null });
}
function runHems(dt) { for (let n = 1; n < 6; n++) { const h = hems[n], l = game.lands[n]; h.g.visible = !!l.kind; if (!l.kind) continue; const c = l.owner === null ? '#f4e6c2' : TEAM[l.owner]; if (h.team !== l.owner) { h.team = l.owner; h.cloth.material.color.set(c); h.cloth.material.emissive.set(c); h.rim.material.color.set(c); }
  const goal = l.by === null ? 1 : 1 - l.hold / Sim.CAPTURE; h.up += (goal - h.up) * Math.min(1, dt * 6); h.cloth.position.y = .12 + .29 * h.up; h.glow *= Math.exp(-1.4 * dt); h.rim.material.opacity = clamp((lit(n) ? .3 + .7 * Math.abs(Math.sin(clock.now * 4)) : .72) + h.glow + (l.by === null ? 0 : Math.sin(clock.now * 9) * .25)); } }
function captured(n, team) { const N = Sim.NODES[n], c = TEAM[team]; hems[n].glow = 1; hems[n].up = 0; const p = spot(N.x, N.y); mark(p, ringArt, .6, 3.6, .8, c); for (let i = 0; i < 46; i++) { const q = spot(N.x + rnd(-80, 80), N.y + rnd(-55, 55)); spark(q, { pic: pick([LEAF, STAR]), color: pick([c, '#fff3c4', '#ffd873']), size: rnd(.09, .18), life: rnd(.8, 1.5), vy: rnd(1, 2.6), vx: rnd(-.3, .3), g: 1.4, drag: .6, spin: rnd(-6, 6), y0: q.y }); } }

/* ---------- cards ---------- */
const FONT = '"Apple SD Gothic Neo","Noto Sans KR","Malgun Gothic",sans-serif';
function fit(x, words, at, y, wide, px, weight = 800) { do x.font = `${weight} ${px--}px ${FONT}`; while (px > 12 && x.measureText(words).width > wide); x.fillText(words, at, y); }
function face(card, art) { // art: its picture, if there is one yet
  const c = Sim.CARDS[card], look = LOOK[c.spell ? 'spell' : c.tribe] || LOOK.spell, t = paper(300, 420, x => {
    const box = (a, b, w, h, r, f) => { x.beginPath(); x.roundRect(a, b, w, h, r); x.fillStyle = f; x.fill(); }; x.textAlign = 'center'; x.textBaseline = 'middle';
    box(0, 0, 300, 420, 22, '#3a2a26'); box(10, 10, 280, 400, 14, '#ecdfbd'); x.save(); x.beginPath(); x.roundRect(24, 24, 252, 264, 9); x.clip(); if (art) x.drawImage(art, 18, 24, 264, 264); else { x.fillStyle = look.dark; x.fillRect(18, 24, 264, 264); x.beginPath(); x.arc(150, 164, 88, 0, 7); x.fillStyle = look.light; x.fill(); x.fillStyle = '#241a2b'; x.font = `800 104px ${FONT}`; x.fillText(c.mark, 150, 169); } x.restore(); x.strokeStyle = '#5b4433'; x.lineWidth = 3; x.beginPath(); x.roundRect(24, 24, 252, 264, 9); x.stroke();
    if (c.hp) { box(182, 32, 86, 42, 12, look.dark); x.fillStyle = '#fff'; x.font = `700 28px ${FONT}`; x.fillText(Sim.TRIBES[c.tribe], 225, 54); }
    box(16, 296, 268, 54, 9, '#f8efd6'); x.strokeStyle = '#a98a4c'; x.lineWidth = 2; x.stroke(); x.fillStyle = '#2b1d2c'; fit(x, c.name, 150, 324, 252, 36);
    x.font = `800 34px ${FONT}`; x.fillStyle = '#8a3416'; if (c.show) x.fillText('공 ' + c.show / 10, c.hp ? 84 : 150, 382); x.fillStyle = '#1c5a46'; if (c.hp) x.fillText('체 ' + c.hp / 10, 212, 382);
    x.beginPath(); x.arc(48, 48, 34, 0, 7); x.fillStyle = '#2f5f9e'; x.fill(); x.strokeStyle = '#e8c469'; x.lineWidth = 4; x.stroke(); x.fillStyle = '#fff'; x.font = `800 44px ${FONT}`; x.fillText(c.cost, 48, 51); });
  t.anisotropy = 8; return t; }
const plate = (w, h, r) => { const s = new T.Shape(), a = w / 2, b = h / 2; s.moveTo(-a + r, -b); s.lineTo(a - r, -b); s.quadraticCurveTo(a, -b, a, -b + r); s.lineTo(a, b - r); s.quadraticCurveTo(a, b, a - r, b); s.lineTo(-a + r, b); s.quadraticCurveTo(-a, b, -a, b - r); s.lineTo(-a, -b + r); s.quadraticCurveTo(-a, -b, -a + r, -b); const g = new T.ShapeGeometry(s, 5), p = g.attributes.position, uv = g.attributes.uv; for (let i = 0; i < p.count; i++) uv.setXY(i, p.getX(i) / w + .5, p.getY(i) / h + .5); return g; };
const fan = new T.Group(), slips = [], FACE = {};
async function hand() {
  await Promise.all(Sim.UNITS.map(async card => { FACE[card] = face(card, KIND[card] && (await picture(`tex/card_${KIND[card].model}.jpg`)).image); }));
  const geo = plate(.3, .42, .022), show = ['bone_ogre', 'mace_knight', 'elf_archer', 'vampire'];
  show.forEach((c, i) => { const d = i - 1.5, m = new T.Mesh(geo, new T.MeshBasicMaterial({ map: FACE[c], side: T.DoubleSide, transparent: true, depthTest: false, depthWrite: false })); m.renderOrder = 20 + i; m.position.set(d * .262, -(Math.abs(d) ** 1.7) * .034, d * .004); m.rotation.z = -d * .12; fan.add(m); }); camera.add(fan);
  const lay = plate(.42, .588, .03).rotateX(-Math.PI / 2); for (let i = 0; i < 6; i++) { const m = new T.Mesh(lay, new T.MeshLambertMaterial({ side: T.DoubleSide, transparent: true })); m.visible = false; m.castShadow = true; scene.add(m); slips.push({ m, t: 9 }); }
}
function deal(card, team, x, y) { const s = slips.reduce((a, b) => a.t > b.t ? a : b), p = spot(x, y); s.m.material.map = FACE[card]; s.m.material.needsUpdate = true; Object.assign(s, { t: 0, team, x: p.x * S, y: p.y * S + .02, z: p.z * S, p, done: false }); }
function runSlips(dt) { for (const s of slips) { if (s.t > 2) { s.m.visible = false; continue; } s.t += dt; const k = ease(s.t / .5), from = s.team ? -4.4 : 4.6; s.m.visible = true; s.m.position.set(mix(s.team ? .8 : -.4, s.x, k), mix(1.7, s.y, k) + Math.sin(k * Math.PI) * .3, mix(from, s.z, k)); s.m.rotation.set((1 - k) * (s.team ? -.9 : .9), (1 - k) * 1.4, 0); s.m.material.opacity = 1 - ease((s.t - 1.05) / .35);
  if (!s.done && s.t > .5) { s.done = true; const c = TEAM[s.team]; mark(s.p, ringArt, .4, 3.2, .5, c); dust(s.p, 10, 1.2); for (let i = 0; i < 26; i++) { const q = s.p.clone().add(V(rnd(-.34, .34), .03, rnd(-.46, .46))); spark(q, { pic: pick([STAR, PUFF]), color: pick(['#fff3c4', '#ffd873', c]), size: rnd(.06, .14), life: rnd(.6, 1.2), vy: rnd(.8, 2.2), drag: 1, spin: 4 }); } } } }

/* ---------- the match ---------- */
const DECKS = [['mace_knight', 'elf_archer', 'mace_knight', 'elf_archer', 'firestorm', 'ward', 'banner', 'renew'], ['bone_ogre', 'vampire', 'vampire', 'bone_ogre', 'firestorm', 'rage', 'leech', 'undying']];
let game, brains, seed = 3, acc = 0, over = 0, playing = false, frozen = false, pace = 1; // playing: a person holds the jade cards
function rules() { // the same rules; blows reach a little farther, because these bodies hold long weapons, and nobody walks into the trees at the edge
  Sim.CARDS.elf_archer.attacks = [{ len: 30, hits: [[16, 60]] }]; // she draws the bow all the way: fewer arrows (36 every 18 steps before), as much harm in the same time
  Sim.CARDS.mace_knight.attacks = [{ len: 30, hits: [[12, 100]] }, { len: 30, hits: [[12, 100]] }, { len: 68, hits: [[6, 50], [21, 50], [42, 110, 42]] }]; // the third is a row of blows (34 steps, 100 before): as much harm in the same time
  for (const c of Object.values(Sim.CARDS)) if (c.hp && !c.ranged) c.range += 26; for (let n = 1; n < 6; n++) { Sim.NODES[n].w -= 36; Sim.NODES[n].h -= 38; } }
function match(table = null, deck = null) { // without a table: two computer players on five lands, to look at
  for (const a of actors.splice(0)) { a.end(); (spare[a.card] ||= []).push(a); } for (const s of shots.splice(0)) world.remove(s.o); for (const s of slips) s.t = 9; later.length = 0; over = 0; acc = 0; deckShow.fill(1); playing = !!table; held3 = null;
  if (playing) { game = Sim.create(table, Math.random() * 2 ** 31 | 0, [deck, table.ai.deck]); brains = [Sim.bot(game, 1, table.ai)]; }
  else { game = Sim.create(Sim.TABLES[0], seed++, DECKS); LANDS.forEach((kind, i) => { game.lands[i + 1] = { n: i + 1, kind, name: '', owner: i < 2 ? 0 : i > 2 ? 1 : null, by: null, hold: 0 }; }); game.stats.linked = 1; game.mana = [8, 8]; brains = [0, 1].map(t => Sim.bot(game, t, { pause: 50, guard: true, front: true, rush: true })); }
  controls.enabled = true; arrange(); hud?.fresh(); if (playing) place('game', true);
}
function stepRules() {
  const was = new Map(); for (const u of game.units) { u.px = u.x; u.py = u.y; was.set(u, { hp: u.hp, due: u.atk && u.stun <= 0 && u.atk.hits.some(h => h[0] === u.t || h[0] === u.t + 1) ? u.target : null, ranged: u.c.ranged }); }
  for (const b of brains) b(); game.step();
  for (const u of game.units) { u.px ??= u.x; u.py ??= u.y; if (!actors.some(a => a.id === u.id)) enter(u); }
  for (const [u, w] of was) { const a = actorOf(u), lost = w.hp - u.hp; if (!a) continue; const by = [...was].find(([, v]) => v.due === u), who = by && actorOf(by[0]), arrow = !by || by[1].ranged;
    if (lost > u.max * .012) { const share = lost / u.max; if (arrow) after(by ? .16 : .24, () => a.gone || wound(a, share, who, true)); else wound(a, share, who, false); }
    if (u.hp <= 0) { const d = who ? V(a.pos.x - who.pos.x, 0, a.pos.z - who.pos.z).normalize() : null; if (arrow) { a.u = null; a.dead = .001; after(.17, () => a.gone || fall(a, d)); } else fall(a, d); } }
  for (const e of game.events.splice(0)) event(e);
}
function event(e) {
  if (e.type === 'lay') { arrange(); const N = Sim.NODES[e.n], p = spot(N.x, N.y); drops.push({ m: beds[e.n].m, t: 0 }); after(.32, () => { mark(p, ringArt, 1, 4.4, .6, e.team === null ? '#fff3c4' : TEAM[e.team]); for (let i = 0; i < 18; i++) dust(spot(N.x + rnd(-100, 100), N.y + pick([-72, 72])), 1, 1); shake(.02); }); }
  if (e.type === 'block') spark(spot(e.x, e.y).add(V(0, .5, 0)), { pic: RING, color: '#e6d6ff', size: .3, grow: 2, life: .35, floor: false });
  if (playing) hud?.event(e);
  if (e.type === 'summon') deal(e.card, e.team, e.x, e.y);
  if (e.type === 'arrow') { const by = actors.find(a => a.team === e.team && a.u && a.u.c.ranged && Math.hypot(a.u.x - e.x, a.u.y - e.y) < 3), to = spot(e.tx, e.ty); to.y += .65;
    if (by && !by.weapon) loose(by.mid(.7), to, .2, [by.k.color, '#fff3c4'], .06);
    else if (by) { const from = V().setFromMatrixPosition(by.weapon.matrixWorld).divideScalar(S); loose(from, to, .17, ['#f2ffd0', '#cdf59a'], .03); spark(from, { pic: RING, color: '#e6ffc0', size: .1, grow: 2.4, life: .2, floor: false }); }
    else if (Math.hypot(game.decks[e.team].x - e.x, game.decks[e.team].y - 10 - e.y) > 3) loose(spot(e.x, e.y).add(V(0, .4, 0)), to, .2, ['#d8d8e0', '#ffffff'], .02); // the hook
    else { const m = MODEL[e.team ? 'deck_rust' : 'deck_jade'].at; loose(V(m[0] / S, 1.15 / S, m[2] / S), to, .24, ['#ffe3a0', '#ffb84d']); } }
  if (e.type === 'area') { const p = spot(e.x, e.y); mark(p, ringArt, .4, 4.4, .4, '#ffe3a0'); dust(p, 10, 1.2); }
  if (e.type === 'fire') { const p = spot(e.x, e.y), r = e.r / 100 / S; mark(p, crackArt, r * 1.9, .1, 3); mark(p, ringArt, .5, r * 5, .45, '#ffb45a'); shake(.05);
    for (let i = 0; i < 46; i++) { const a = rnd(6.28), d = Math.sqrt(rnd()) * r; spark(V(p.x + Math.cos(a) * d, p.y + .1, p.z + Math.sin(a) * d), { color: pick(['#ff7a2a', '#ffb43c', '#ffe08a', '#e0482a']), size: rnd(.16, .42), grow: -.2, life: rnd(.35, .9), vy: rnd(1, 3.4), drag: 1.4, spin: 3 }); }
    for (let i = 0; i < 14; i++) spark(V(p.x + rnd(-r, r) * .6, p.y + .3, p.z + rnd(-r, r) * .6), { color: pick(['#6b5560', '#8a7078']), size: .3, grow: .7, life: rnd(.8, 1.5), vy: rnd(.7, 1.5), drag: 1, alpha: .45 }); for (let i = 0; i < 18; i++) spark(V(p.x + i * .05, p.y + i * .3, p.z - i * .03), { color: pick(['#ffb43c', '#fff0b0']), size: .34 - i * .012, life: .3, floor: false }); }
  if (e.type === 'capture') captured(e.n, e.team);
  if (e.type === 'aura') { const p = spot(e.x, e.y); mark(p, ringArt, 1.6, -2, .5, '#fff0b8'); burst(p.add(V(0, .4, 0)), 14, 1.4, { pic: STAR, color: ['#fff3c4', '#ffd873'], size: .11, life: .8, drag: 2 }); }
}

/* ---------- the lands as they lie: any kind on any place, planks between them ---------- */
const HOME = Object.fromEntries(LANDS.map((k, i) => [k, i + 1])), beds = [], drops = [], steps = {};
const WORDS = { width: 640, height: 66 };
function signs(n) { // an empty place, and the strip with the name of a land and what it does
  const N = [0, [110, 487], [330, 487], [220, 325], [110, 163], [330, 163]][n], b = beds[n] = { x: (N[0] - 220) / 100, z: (N[1] - 325) / 100, key: '' }, flat = (w, h, cw, ch) => { const t = paper(cw, ch, () => {}), m = new T.Mesh(new T.PlaneGeometry(w, h).rotateX(-Math.PI / 2), new T.MeshBasicMaterial({ map: t, transparent: true, depthWrite: false })); m.userData = { t, x: t.image.getContext('2d') }; m.renderOrder = 1; scene.add(m); return m; };
  b.lot = flat(1.98, 1.42, 660, 474); b.lot.position.set(b.x, .012, b.z); b.sign = flat(1.94, .2, WORDS.width, WORDS.height); b.sign.position.set(b.x, n === 1 ? .014 : .1, b.z + .82); b.sign.material.depthTest = n !== 1; // the castle would hide that one
}
function arrange() { // after a land is laid, or for a new match
  TW.links.visible = TW.sails.visible = !playing;
  for (let n = 1; n < 6; n++) { const l = game.lands[n], b = beds[n]; if (b.kind === l.kind) continue; if (b.m) scene.remove(b.m); b.m = b.sails = null; b.kind = l.kind; if (!l.kind) continue;
    const src = TW['land_' + l.kind], g = b.m = new T.Group(), m = src.clone(); m.position.set(0, 0, 0); g.add(m); g.position.set(b.x, 0, b.z); if (l.kind === 'wheat') { b.sails = TW.sails.clone(); b.sails.position.sub(src.position); b.sails.visible = true; g.add(b.sails); } m.visible = true; scene.add(g); }
  if (!playing) { ground = GROUND; for (const k in steps) steps[k].visible = false; return; }
  const near = [0, 1, 2, 3, 4, 5, 6].map(n => n && n < 6 ? [beds[n].x * 100 + 220, beds[n].z * 100 + 325, 102, 74] : n ? [345, 43, 52, 48] : [95, 612, 52, 48]); ground = new Float32Array(GROUND.length);
  for (let j = 0; j < 131; j++) for (let i = 0; i < 89; i++) { const x = i * 5, y = j * 5, n = near.findIndex(q => Math.abs(x - q[0]) <= q[2] && Math.abs(y - q[1]) <= q[3]); if (n < 0) continue; if (n === 0 || n === 6) { ground[j * 89 + i] = GROUND[j * 89 + i]; continue; } const kind = game.lands[n].kind; if (!kind) continue; const h = beds[HOME[kind]], p = clamp(Math.round((h.x * 100 + 220 + x - near[n][0]) / 5), 0, 88), q = clamp(Math.round((h.z * 100 + 325 + y - near[n][1]) / 5), 0, 130); ground[j * 89 + i] = GROUND[q * 89 + p]; }
  for (const [a, b, via] of Sim.EDGES) { const key = a + '-' + b, on = [a, b].every(n => n === 0 || n === 6 || game.lands[n].kind); if (on && !steps[key]) steps[key] = planks(near[a], near[b], via); if (steps[key]) steps[key].visible = on; if (on && !via) under(near[a], near[b]); }
}
const ends = (a, b) => { const dy = Math.sign(b[1] - a[1]), y0 = a[1] + dy * (a[3] - 6), y1 = b[1] + dy * -(b[3] - 6), x = Math.max(Math.max(a[0] - a[2], b[0] - b[2]) + 26, Math.min(Math.min(a[0] + a[2], b[0] + b[2]) - 26, (a[0] + b[0]) / 2)); return [x, y0, y1]; };
function under([...a], [...b]) { const [x, y0, y1] = ends(a, b); for (let y = Math.min(y0, y1); y <= Math.max(y0, y1); y += 5) for (let d = -15; d <= 15; d += 5) { const i = Math.round(y / 5) * 89 + Math.round((x + d) / 5); ground[i] = Math.max(ground[i], 66); } }
const wood = new T.MeshLambertMaterial({ color: '#a9794a' }), stone = new T.MeshLambertMaterial({ color: '#b9a996' });
function planks(a, b, via) { // a small bridge, or stepping stones on the long way round
  const g = new T.Group(), put = (geo, mat, x, y, h, turn) => { const m = new T.Mesh(geo, mat); m.position.set((x - 220) / 100, h, (y - 325) / 100); m.rotation.y = turn; m.castShadow = m.receiveShadow = true; g.add(m); };
  if (via) { const geo = new T.CylinderGeometry(.075, .09, .03, 9); for (let y = Math.min(a[1], b[1]) + 88; y <= Math.max(a[1], b[1]) - 88; y += 24) put(geo, stone, via + rnd(-6, 6), y, .015, rnd(3)); }
  else { const [x, y0, y1] = ends(a, b), n = Math.max(3, Math.round(Math.abs(y1 - y0) / 8.5)), geo = new T.BoxGeometry(.36, .02, .068); for (let i = 0; i <= n; i++) put(geo, wood, x + rnd(-1, 1), mix(y0, y1, i / n), .062 + Math.sin(i / n * Math.PI) * .012, rnd(-.05, .05)); const rail = new T.BoxGeometry(.03, .035, Math.abs(y1 - y0) / 100 + .06); for (const d of [-16, 16]) put(rail, wood, x + d, (y0 + y1) / 2, .05, 0); }
  scene.add(g); return g;
}
function runLands(dt) {
  for (let i = drops.length; i--;) { const d = drops[i]; d.t += dt; const k = clamp(d.t / .34); if (d.m) { d.m.position.y = (1 - k * k) * 1.1; d.m.rotation.x = (1 - k) * .5; } if (k === 1) drops.splice(i, 1); }
  for (let n = 1; n < 6; n++) { const b = beds[n], l = game.lands[n], on = lit(n); b.sails?.rotateZ(-dt * .9); b.lot.visible = playing && !l.kind; b.sign.visible = playing && !!l.kind && view === 'game'; if (!playing) continue; b.sign.rotation.x = controls.getPolarAngle() * .85 * Math.max(0, Math.cos(controls.getAzimuthalAngle())); b.sign.position.y = (n === 1 ? .014 : .1) + Math.sin(b.sign.rotation.x) * .1; b.lot.material.opacity = on ? .7 + .3 * Math.sin(clock.now * 5) : .75;
    const may = game.mayTake(0, n), key = [l.kind, l.owner, on, may, may ? 0 : game.held(0)].join(); if (key === b.key) continue; b.key = key;
    if (!l.kind) { const { t, x } = b.lot.userData; x.clearRect(0, 0, 660, 474); x.fillStyle = on ? '#d8ffef3a' : '#00000038'; x.strokeStyle = on ? '#d8ffef' : '#eadcb8a0'; x.lineWidth = on ? 9 : 5; x.setLineDash([30, 24]); x.beginPath(); x.roundRect(10, 10, 640, 454, 32); x.fill(); x.stroke(); x.textAlign = 'center'; x.textBaseline = 'middle'; x.fillStyle = on ? '#e6fff4' : '#eadcb8'; x.font = `800 46px ${FONT}`; const lock = n === 3 && !may; x.fillText(n > 3 ? '상대 빈 자리' : lock ? '아직 못 까는 가운데' : '땅을 깔 자리', 330, lock ? 205 : 237); if (lock) { x.fillStyle = '#ffcf9a'; x.fillText(`우리 땅 2장부터 (지금 ${game.held(0)}장)`, 330, 272); } t.needsUpdate = true; }
    else { const { t, x } = b.sign.userData, L = Sim.LANDS[l.kind], { width: w, height: h } = WORDS; x.clearRect(0, 0, w, h); x.fillStyle = l.owner === 0 ? '#1f5f4b' : l.owner === 1 ? '#8a3a1a' : '#4a3a54'; x.beginPath(); x.roundRect(4, 4, w - 8, h - 8, 18); x.fill(); x.fillStyle = '#fffaf0'; x.textAlign = 'center'; x.textBaseline = 'middle'; fit(x, l.owner === null ? (may ? `${L.name}: 3초 머물면 차지` : `${L.name}: 우리 땅 2장부터 차지`) : `${L.name}: ${l.owner ? L.theirs : L.ours}`, w / 2, h / 2 + 2, w - 40, 42); t.needsUpdate = true; } }
}

/* ---------- a card in the hand of the person: where it may go, where it would land ---------- */
let held3 = null, hud = null; // held3: { card, x, y, ok } in points of the rules; x is null while the card is not over the table
const lit = n => { if (!playing || !held3) return false; const c = Sim.CARDS[held3.card]; return !c.spell && !c.aura && (c.land ? game.mayLay(0, n) : game.mayPlace(0, n)); };
const aimRing = new T.Mesh(new T.RingGeometry(.86, 1, 48).rotateX(-Math.PI / 2), new T.MeshBasicMaterial({ transparent: true, depthTest: false, depthWrite: false })), aimDisc = new T.Mesh(new T.CircleGeometry(.86, 40).rotateX(-Math.PI / 2), new T.MeshBasicMaterial({ transparent: true, depthTest: false, depthWrite: false, opacity: .3 })), homeRing = new T.Mesh(new T.RingGeometry(.6, .68, 48).rotateX(-Math.PI / 2), new T.MeshBasicMaterial({ color: '#d8ffef', transparent: true, depthTest: false, depthWrite: false }));
for (const m of [aimRing, aimDisc, homeRing]) { m.renderOrder = 8; m.visible = false; scene.add(m); }
function runAim() {
  const h = held3, c = h && Sim.CARDS[h.card]; aimRing.visible = aimDisc.visible = !!h && h.x !== null; homeRing.visible = playing && (!!h && lit(0) || game.landless(0)); homeRing.position.set(-1.25, .5, 2.95); homeRing.material.opacity = .45 + .45 * Math.sin(clock.now * 5); if (!h || h.x === null) return;
  const u = c.aura && game.auraAt(0, h.x, h.y), p = spot(u ? u.x : h.x, u ? u.y : h.y), r = c.spell ? c.radius / 100 : c.land ? .5 : u ? u.r / 100 + .14 : c.aura ? .2 : .26; for (const m of [aimRing, aimDisc]) { m.position.set(p.x * S, p.y * S + .03, p.z * S); m.scale.setScalar(r); m.material.color.set(h.ok ? '#a8ffd8' : '#ff7a5a'); }
}
const ray = new T.Raycaster(), PLANE = new T.Plane(V(0, 1, 0), -.06), FLOOR = new T.Plane(V(0, 1, 0), 0);
function under3(px, py) { // a place on the screen -> points of the rules; anywhere on a land counts as inside it
  ray.setFromCamera({ x: px / innerWidth * 2 - 1, y: 1 - py / innerHeight * 2 }, camera); const p = ray.ray.intersectPlane(PLANE, V()); if (!p) return null; let x = p.x * 100 + 220, y = p.z * 100 + 325;
  for (let n = 1; n < 6; n++) { const N = Sim.NODES[n]; if (Math.abs(x - N.x) < 102 && Math.abs(y - N.y) < 76) { x = clamp(x, N.x - N.w / 2, N.x + N.w / 2); y = clamp(y, N.y - N.h / 2, N.y + N.h / 2); } } return { x, y };
}

/* ---------- small life of the lands ---------- */
let airT = 0; function air(dt) {
  if (calm || (airT -= dt) > 0) return; airT = .05; const some = p => Math.random() < p;
  for (const l of game.lands) { if (!l || !l.kind) continue; const N = Sim.NODES[l.n], at = y => V(wx(N.x + rnd(-92, 92)), y / S, wz(N.y + rnd(-64, 64)));
    if (l.kind === 'ice' && some(.8)) spark(at(1.1), { color: '#ffffff', size: rnd(.035, .07), life: 3.6, vy: -.42, vx: rnd(-.2, .1), drag: 0, alpha: .9, y0: .08 });
    if (l.kind === 'forest') { if (some(.16)) spark(at(rnd(.12, .5)), { color: '#ffe98a', size: .08, life: 2.6, vx: rnd(-.12, .12), vy: rnd(-.03, .1), vz: rnd(-.12, .12), drag: 0, floor: false }); if (some(.1)) spark(at(.8), { pic: LEAF, color: pick(['#8fbf58', '#d9c65c']), size: .09, life: 3, vx: rnd(.1, .35), vy: -.3, spin: 2, drag: 0 }); }
    if (l.kind === 'wheat' && some(.2)) spark(at(rnd(.2, .5)), { color: '#ffe7a0', size: rnd(.03, .06), life: 2.2, vx: rnd(.15, .4), vy: rnd(-.05, .1), drag: 0, floor: false, alpha: .8 });
    if (l.kind === 'swamp') { if (some(.22)) spark(at(rnd(.08, .3)), { color: pick(['#a7f0c0', '#c79bf0']), size: rnd(.05, .09), life: 2.4, vy: rnd(.05, .2), drag: 0, floor: false, alpha: .8 }); if (some(.1)) spark(at(.1), { color: '#b9a7d6', size: .5, grow: .22, life: 3, vx: .1, drag: 0, alpha: .13 }); }
    if (l.kind === 'canyon' && some(.12)) spark(at(.1), { color: '#f0cfa2', size: .22, grow: .3, life: 1.8, vx: rnd(.2, .6), vy: .1, drag: .3, alpha: .28 }); }
  game.decks.forEach((d, i) => { const m = MODEL[i ? 'deck_rust' : 'deck_jade'].at, bad = 1 - d.hp / d.max; if (bad > .3 && some(bad * .7)) spark(V((m[0] + rnd(-.25, .25)) / S, .8 / S, (m[2] + rnd(-.2, .2)) / S), { color: pick(['#5a4652', '#7a6068', bad > .6 ? '#ff8a3c' : '#6b5560']), size: .22, grow: .35, life: 1.6, vy: rnd(.6, 1), vx: .15, drag: .3, alpha: .6, floor: false }); });
}

// ---- things somebody left on the table: a candle, coins, two dice, a little pile of cards
const flame = [];
function props() {
  const put = (g, color, x, y, z, more) => { const m = new T.Mesh(g, new T.MeshLambertMaterial({ color, ...more })); m.position.set(x, y, z); m.castShadow = m.receiveShadow = true; scene.add(m); return m; }, turned = (q, n = 28) => new T.LatheGeometry(q.map(p => new T.Vector2(...p)), n);
  const cx = -.95, cz = -3.35; put(turned([[0, 0], [.34, 0], [.38, .03], [.36, .06], [.16, .05], [.14, .09], [.17, .13], [0, .13]]), '#c9954a', cx, 0, cz); put(turned([[.13, .1], [.135, .5], [.12, .53], [.09, .5], [0, .5]]), '#f6e8c8', cx, 0, cz, { emissive: '#ffb65c', emissiveIntensity: .25 });
  for (const [a, h] of [[.4, .2], [2.2, .3], [4.1, .15]]) put(new T.CapsuleGeometry(.024, h, 4, 8), '#f6e8c8', cx + Math.cos(a) * .128, .5 - h / 2, cz + Math.sin(a) * .128); put(new T.CylinderGeometry(.008, .008, .08, 6), '#4a3226', cx, .54, cz);
  const f = new T.Mesh(turned([[0, 0], [.035, .03], [.045, .07], [.03, .13], [0, .21]], 12), new T.MeshBasicMaterial({ color: '#ffd873' })); f.position.set(cx, .55, cz); scene.add(f);
  const glow = new T.Mesh(new T.PlaneGeometry(4.6, 4.6).rotateX(-Math.PI / 2), new T.MeshBasicMaterial({ map: paper(128, 128, g => { const q = g.createRadialGradient(64, 64, 0, 64, 64, 64); q.addColorStop(0, '#ffc873'); q.addColorStop(.4, '#7a4a2c'); q.addColorStop(1, '#000'); g.fillStyle = q; g.fillRect(0, 0, 128, 128); }), blending: T.AdditiveBlending, transparent: true, depthWrite: false, fog: false, opacity: .5 })); glow.position.set(cx, .008, cz); scene.add(glow); flame.push(f, glow);
  for (const [x, y, z, a] of [[.45, 0, 2.95, 0], [.47, .035, 2.93, .4], [.74, 0, 3.12, 1], [.33, 0, 3.25, 2]]) { const c = put(turned([[0, 0], [.1, 0], [.11, .008], [.11, .026], [.1, .034], [.085, .034], [.08, .028], [0, .028]], 24), '#e8b84c', x, y, z); c.rotation.y = a; }
  const dots = n => paper(96, 96, g => { g.fillStyle = '#f4e8cc'; g.fillRect(0, 0, 96, 96); g.fillStyle = '#8a2f35'; for (const [x, y] of { 1: [[48, 48]], 2: [[26, 26], [70, 70]], 3: [[24, 24], [48, 48], [72, 72]], 4: [[26, 26], [70, 26], [26, 70], [70, 70]], 5: [[24, 24], [72, 24], [48, 48], [24, 72], [72, 72]], 6: [[26, 22], [70, 22], [26, 48], [70, 48], [26, 74], [70, 74]] }[n]) { g.beginPath(); g.arc(x, y, 9, 0, 7); g.fill(); } }), sides = [3, 4, 5, 2, 6, 1].map(n => new T.MeshLambertMaterial({ map: dots(n) }));
  for (const [x, z, a, t] of [[1.72, 3.2, .5, 0], [1.46, 3.42, 1.2, Math.PI / 2]]) { const d = new T.Mesh(new T.BoxGeometry(.17, .17, .17), sides); d.position.set(x, .085, z); d.rotation.set(t, a, 0, 'YXZ'); d.castShadow = true; scene.add(d); }
  const back = paper(150, 210, g => { g.fillStyle = '#ecdfbd'; g.fillRect(0, 0, 150, 210); g.fillStyle = '#256b59'; g.beginPath(); g.roundRect(9, 9, 132, 192, 9); g.fill(); g.strokeStyle = '#e8c469'; g.lineWidth = 3; g.beginPath(); g.roundRect(17, 17, 116, 176, 7); g.stroke(); for (let i = 0; i < 3; i++) { g.beginPath(); g.ellipse(75, 105, 14 + i * 13, 24 + i * 20, 0, 0, 7); g.stroke(); } }), sheet = plate(.5, .7, .04).rotateX(-Math.PI / 2);
  for (let i = 0; i < 12; i++) { const m = new T.Mesh(sheet, new T.MeshLambertMaterial({ map: back, side: T.DoubleSide })); m.position.set(1.15 + rnd(-.012, .012), .012 + i * .012, 3.05 + rnd(-.012, .012)); m.rotation.y = -.3 + rnd(-.05, .05); m.castShadow = m.receiveShadow = true; scene.add(m); }
}
function flicker() { const k = calm ? 1 : 1 + Math.sin(clock.now * 11) * .06 + Math.sin(clock.now * 17.3) * .05; flame[0].scale.set(1 / k, k, 1 / k); flame[1].material.opacity = .42 * k; }

/* ---------- views ---------- */
const controls = new OrbitControls(camera, renderer.domElement); Object.assign(controls, { enableDamping: true, dampingFactor: .08, enablePan: false, screenSpacePanning: false, minDistance: 1.6, maxDistance: 26, minPolarAngle: .15, maxPolarAngle: 1.42 });
const VIEWS = { game: { at: [0, 0, .5], polar: .52, turn: 0, dist: 0 }, fight: { polar: 1.02, turn: .2, dist: 4.1 }, low: { at: [0, .1, .1], polar: 1.12, turn: .42, dist: 7.6 }, castle: { at: [-1.0, .35, 2.5], polar: 1.02, turn: -.42, dist: 4.3 } };
let view = 'game', glide = null, handUp = 1; const eye = V(), focus = V(0, .3, 0);
const press = () => { for (const b of $('views').children) if (b.dataset.v) b.setAttribute('aria-pressed', b.dataset.v === view); };
// Where the person left the camera, kept as a change from "the whole table just fits", so that one setting suits a phone and a wide screen.
const FOV = 38, STAND = { polar: .82, turn: 0, zoom: 1, dx: 0, dz: 0, t: 0 }; let cam = STAND, steer = 0, shared = null;
const sound = c => c && ['polar', 'turn', 'zoom', 'dx', 'dz', 't'].every(k => Number.isFinite(c[k])) && c.polar > .05 && c.polar < 1.5 && c.zoom > .05 && c.zoom < 4 ? Object.fromEntries(Object.keys(STAND).map(k => [k, c[k]])) : null;
try { cam = sound(JSON.parse(localStorage.getItem('camera'))) || STAND; } catch { /* no storage here */ }
function keep() { try { localStorage.setItem('camera', JSON.stringify(cam)); } catch { /* no storage here */ } shared?.set(cam).catch(() => {}); }
async function recall() { // the camera another device of the same person was left at
  try { shared ||= (await window.claude?.use('db'))?.doc('settings/camera'); if (!shared) return; const got = await shared.get(), c = got.exists && sound(got.data()); if (c && c.t > cam.t) { if (steer) return; cam = c; try { localStorage.setItem('camera', JSON.stringify(c)); } catch { /* no storage here */ } if (playing && view === 'game') place('game'); } else if (cam.t && (!c || cam.t > c.t) && !got.metadata?.fromCache) shared.set(cam).catch(() => {}); } catch { /* signed out: this device alone remembers */ }
}
// How far players may move the camera: nearest and farthest (parts of the distance that shows the whole table), steepest and flattest, and how far round (not at all: only up and down).
const RANGE = { near: .6, far: 1.2, high: .25, low: 1.2, side: 0, t: 0 }; let range = RANGE, trying = false, rules3 = null;
const fair = q => q && Object.keys(RANGE).every(k => Number.isFinite(q[k])) && q.near >= .25 && q.near <= 1 && q.far >= 1 && q.far <= 2.5 && q.high >= .05 && q.high < q.low && q.low <= 1.46 && q.side >= 0 && q.side <= 3.15 ? Object.fromEntries(Object.keys(RANGE).map(k => [k, q[k]])) : null;
const store = q => { try { localStorage.setItem('range', JSON.stringify(q)); } catch { /* no storage here */ } };
try { range = fair(JSON.parse(localStorage.getItem('range'))) || RANGE; } catch { /* no storage here */ }
async function recallRange() { try { rules3 ||= (await window.claude?.use('db'))?.doc('settings/range'); if (!rules3) return; const got = await rules3.get(), q = got.exists && fair(got.data()); if (q && !trying && q.t !== range.t) { range = q; store(q); if (playing && view === 'game' && !steer) place('game'); } } catch { /* signed out: the last known range */ } }
function tryRange(q, key) { // while the range is being set, the camera goes to the limit that is being moved
  trying = true; steer = 0; range = { ...range, ...q }; const c = cam; cam = { ...STAND, ...(key ? { polar: range[key] } : c) }; place('game', true); cam = c;
}
async function setRange(q) { // null leaves everything as it was
  const old = tryRange.old; trying = false; steer = 0; tryRange.old = null; if (q) { range = { ...range, t: Date.now() }; try { rules3 ||= (await window.claude?.use('db'))?.doc('settings/range'); await rules3?.set(range); store(range); } catch { range = old; q = null; place('game', true); return false; } } else range = old; place('game', true); return true;
}
function remember() { // the camera has stopped: this is the angle from now on
  steer = 0; if (trying) return; const s = new T.Spherical().setFromVector3(eye.clone().sub(controls.target)), f = whole(); cam = { polar: s.phi, turn: s.theta, zoom: s.radius / f.s.radius, dx: controls.target.x - f.at.x, dz: controls.target.z - f.at.z, t: Date.now() }; keep();
}
function stand() { steer = 0; cam = { ...STAND, t: Date.now() }; keep(); place('game'); }
const RIM = [[-2.16, 2.36], [2.16, 2.36], [-2.12, -2.36], [2.12, -2.36], [-1.8, 3.42], [1.7, -3.2]].map(([x, z]) => V(x, 0, z)).concat(V(1.25, .95, -2.95));
const HUB = V(); // the middle of the picture when the whole table shows; only from nearer can it be moved aside
const middle = () => { const room = hud.room(); return innerHeight / 2 - (room.top + room.bottom) / 2; };
function whole() { // the whole table between the clock above and the hand below, from the first angle: the measure for every other
  const room = hud.room(), at = V(), s = new T.Spherical(9, STAND.polar, STAND.turn), c = new T.PerspectiveCamera(FOV, innerWidth / innerHeight, .1, 60), high = (room.bottom - room.top) / innerHeight, seen = () => { c.position.setFromSpherical(s).add(at); c.lookAt(at); c.updateMatrixWorld(); const q = RIM.map(p => p.clone().project(c)), x = q.map(p => p.x), y = q.map(p => p.y); return [Math.min(...x), Math.max(...x), Math.min(...y), Math.max(...y)]; };
  for (let n = 0; n < 8; n++) { let lo = 3, hi = 40; for (let i = 0; i < 18; i++) { s.radius = (lo + hi) / 2; const [a, b, d, e] = seen(); if (b - a < 1.97 && e - d < high * 2) hi = s.radius; else lo = s.radius; }
    const [a, b, d, e] = seen(); ray.setFromCamera({ x: (a + b) / 2, y: (d + e) / 2 }, c); const p = ray.ray.intersectPlane(FLOOR, V()); if (p) at.copy(p); }
  HUB.copy(at); return { at, s };
}
function fitPlay() { const f = whole(); f.at.x += cam.dx; f.at.z += cam.dz; f.s.radius *= clamp(cam.zoom, range.near, range.far); f.s.phi = clamp(cam.polar, range.high, range.low); f.s.theta = clamp(cam.turn, -range.side, range.side); return { ...f, fov: FOV }; }
function pose(name) { if (playing && name === 'game') return fitPlay(); const v = VIEWS[name], aspect = innerWidth / innerHeight, half = Math.tan(Math.PI / 12); return { fov: 30, at: v.at ? V(...v.at) : focus.clone(), s: new T.Spherical(v.dist ? v.dist * Math.max(1, .62 / aspect) : Math.max(2.12 / (half * aspect) + .9, 4.15 / half * .9), v.polar, v.turn) }; }
function zoom(fov) { if (camera.fov === fov) return; camera.fov = fov; camera.updateProjectionMatrix(); fx.pm.uniforms.high.value = innerHeight * renderer.getPixelRatio() / (2 * Math.tan(fov * Math.PI / 360)); }
function place(name, now) { if (steer) remember(); controls.enableDamping = !playing; controls.enablePan = playing && name === 'game'; controls.maxPolarAngle = playing && name === 'game' ? range.low : 1.42; controls.minPolarAngle = playing && name === 'game' ? range.high : .15; controls.maxAzimuthAngle = playing && name === 'game' ? range.side : Infinity; controls.minAzimuthAngle = -controls.maxAzimuthAngle; if (playing) { const far = whole().s.radius; controls.minDistance = name === 'game' ? far * range.near : 1.6; controls.maxDistance = far * range.far; } else { controls.minDistance = 1.6; controls.maxDistance = 26; } view = name; press(); const to = pose(name), slid = camera.view?.enabled ? camera.view.offsetY : 0; lens(); if (now || calm) { glide = null; zoom(to.fov); controls.target.copy(to.at); eye.setFromSpherical(to.s).add(to.at); camera.position.copy(eye); return; } glide = { t: 0, fov: camera.fov, slid, slide: camera.view?.enabled ? camera.view.offsetY : 0, a: controls.target.clone(), s: new T.Spherical().setFromVector3(camera.position.clone().sub(controls.target)), to }; }
let from = null; // where the camera stood before the hand touched the table
controls.addEventListener('start', () => { if (playing && view === 'game') { from = { p: eye.clone(), at: controls.target.clone() }; if (glide) { zoom(FOV); lens(); } glide = null; steer = 9; return; } glide = null; if (view !== 'fight') view = ''; else held = 1e9; press(); }); controls.addEventListener('end', () => { held = 1; if (steer) steer = .4; });
function still() { if (from && steer) { controls.target.copy(from.at); eye.copy(from.p); camera.position.copy(eye); steer = 0; } } // it was a tap, not a drag
 let held = 0;
$('views').onclick = e => { const b = e.target.closest('button'); if (b?.dataset.v) place(b.dataset.v); };
function size() { renderer.setSize(innerWidth, innerHeight, false); camera.aspect = innerWidth / innerHeight; camera.updateProjectionMatrix(); tall.value = innerHeight * renderer.getPixelRatio(); fx.pm.uniforms.high.value = innerHeight * renderer.getPixelRatio() / (2 * Math.tan(camera.fov * Math.PI / 360)); const d = 2, half = Math.tan(camera.fov * Math.PI / 360) * d, k = Math.min(1, half * camera.aspect / .56) * (camera.aspect > 1 ? .55 : 1); fan.position.set(0, -half + .15 * k, -d); fan.scale.setScalar(k); if (view) place(view, true); lens(); }
function lens() { if (playing) { if (view === 'game') camera.setViewOffset(innerWidth, innerHeight, 0, middle(), innerWidth, innerHeight); else camera.setViewOffset(innerWidth, innerHeight, 0, (innerHeight - hud.room().bottom) / 2, innerWidth, innerHeight); } else camera.clearViewOffset(); }
addEventListener('resize', size);
function hottest(dt) { // the eye goes where the most blows fall, and does not jump about
  let best = null, top = -1; for (const a of actors) { if (!a.u) continue; let s = a === hottest.on ? 1.2 : 0; for (const b of actors) if (b.u) s += (b.team === a.team ? .4 : 1) * Math.exp(-a.pos.distanceTo(b.pos) * .8) * (b.u.atk ? 1.6 : 1); if (s > top) { top = s; best = a; } }
  hottest.on = best; if (!best) return; const p = V(), foe = actorOf(best.u.target); p.copy(best.pos); if (foe && foe.pos.distanceTo(p) < 3) p.lerp(foe.pos, .5); p.multiplyScalar(S); p.y = .26; focus.lerp(p, 1 - Math.exp(-1.7 * dt)); }
function look(dt) {
  if (!steer) camera.position.copy(eye); // the hand moves the camera itself, between two pictures
  hottest(dt); if (glide) { if (view === 'fight') glide.to.at.copy(focus); glide.t = Math.min(1, glide.t + dt / 1.1); const k = ease(glide.t), q = glide.to, s = new T.Spherical(mix(glide.s.radius, q.s.radius, k), mix(glide.s.phi, q.s.phi, k), mix(glide.s.theta, q.s.theta, k)); controls.target.lerpVectors(glide.a, q.at, k); camera.position.setFromSpherical(s).add(controls.target); zoom(mix(glide.fov, q.fov, k)); if (camera.view?.enabled) camera.setViewOffset(innerWidth, innerHeight, 0, mix(glide.slid, glide.slide, k), innerWidth, innerHeight); if (glide.t === 1) glide = null; }
  else if (view === 'fight') { const d = focus.clone().sub(controls.target); controls.target.add(d); camera.position.add(d); if ((held -= dt) < 0) { const s = new T.Spherical().setFromVector3(camera.position.clone().sub(controls.target)); s.theta += calm ? 0 : dt * .045 * Math.cos(clock.now * .12); camera.position.setFromSpherical(s).add(controls.target); } }
  nearby.value = view === 'fight' && !glide ? camera.position.distanceTo(controls.target) - .55 : 0; if (playing) { const a = controls.target, free = view === 'game' ? clamp((1 - camera.position.distanceTo(a) / (controls.maxDistance / range.far)) / .4) : 1, x = clamp(a.x, -1.6 * free, 1.6 * free), z = clamp(a.z, HUB.z - 2.4 * free, HUB.z + 2.4 * free); camera.position.x += x - a.x; camera.position.z += z - a.z; a.x = x; a.z = z; } controls.update(dt); eye.copy(camera.position); if (steer && steer < 9 && (steer -= dt) <= 0) remember(); if (clock.shake > .001 && !steer) { camera.position.x += rnd(-1, 1) * clock.shake; camera.position.y += rnd(-1, 1) * clock.shake; clock.shake *= Math.exp(-9 * dt); }
  handUp += ((view === 'game' && !playing && !hud.open() ? 1 : 0) - handUp) * Math.min(1, dt * 6); fan.visible = handUp > .02; fan.rotation.x = (1 - handUp) * -1.2;
}

/* ---------- frame ---------- */
function tick(dt, draw = true) {
  if (frozen) { if (trying) { runLands(0); look(dt); showBars(); } if (draw) renderer.render(scene, camera); return; }
  clock.dt = dt; clock.now += dt; wind.value += dt; acc += dt * (playing ? pace : 1); while (acc >= .05) { acc -= .05; if (game.winner === null) stepRules(); }
  for (let i = later.length; i--;) if ((later[i].t -= dt) <= 0) later.splice(i, 1)[0].f();
  if (game.winner !== null) { if (!over) { const lost = game.decks[1 - game.winner] || game.decks[0], m = MODEL[lost.team ? 'deck_rust' : 'deck_jade'].at; for (let i = 0; i < 5; i++) after(i * .28, () => { const p = V((m[0] + rnd(-.3, .3)) / S, rnd(.5, .9) / S, (m[2] + rnd(-.3, .3)) / S); blow(p, '#ffb43c', true); burst(p, 20, 2.6, { color: ['#ff7a2a', '#ffb43c', '#6b5560'], size: .35, grow: .5, life: .9, drag: 1.6 }); shake(.05); }); for (const a of actors) if (a.u && a.team === game.winner && !a.bat) { a.plan = []; a.cue = {}; a.want = 0; a.play('ready', .15); } } over += dt; if (!playing && over > 5) match(); if (playing && over > 2 && !hud.done) hud.finish(); }
  for (let i = actors.length; i--;) { const a = actors[i]; act(a, dt, clamp(acc / .05)); if (a.gone) { actors.splice(i, 1); (spare[a.card] ||= []).push(a); } }
  fx.flyAll(actors.filter(a => a.bat).map(a => ({ p: a.pos, face: a.want }))); air(dt); runShots(dt); fx.runSparks(dt); fx.runMarks(dt); runSlips(dt); runHems(dt); flicker(); TW.sails.rotateZ(-dt * .9); runLands(dt); runAim(); look(dt); showBars(); if (draw) renderer.render(scene, camera);
}
let last = 0, slowly = 0, frames = 0;
function frame(ms) { const gap = ms - last; last = ms; tick(Math.min(.05, gap / 1000 || 0)); if (gap < 200) { slowly += gap; if (++frames === 90) { if (slowly / 90 > 24 && sharp > 1.1) { sharp = Math.max(1, sharp - .35); renderer.setPixelRatio(sharp); renderer.setSize(innerWidth, innerHeight, false); fx.pm.uniforms.high.value *= sharp / (sharp + .35); tall.value = innerHeight * sharp; } slowly = frames = 0; } } } // a phone that cannot keep up gets a slightly softer picture

async function build() {
  rules(); const load = new GLTFLoader(), names = Object.keys(MODEL);
  const [cloth, meshes] = await Promise.all([picture('tex/cloth.jpg'), Promise.all(names.map(piece)), hand(), ...Object.values(KIND).map(async ({ model, parts }) => { const [g, skin] = await Promise.all([load.loadAsync(`./units/${model}.glb`), picture(`units/${model}.webp`)]); skin.flipY = false; const st = STOCK[model] = { scene: g.scene, clips: g.animations, skin, skins: {} };
    await Promise.all(Object.keys(parts || {}).map(async p => { const file = `units/${model}${p && '_' + p}`, own = async k => { const t = await pictures.loadAsync(`${file}_${k}.webp`); t.flipY = false; t.anisotropy = 4; return t; }, [color, orm, normal] = await Promise.all([p ? picture(`${file}.webp`) : skin, own('orm'), own('normal')]); color.flipY = false; st.skins[p] = { color, orm, normal }; })); })]);
  cloth.wrapS = cloth.wrapT = T.MirroredRepeatWrapping; cloth.repeat.set(5, 4); cloth.offset.set(-2.2, -1.6); const table = new T.Mesh(new T.PlaneGeometry(44, 60).rotateX(-Math.PI / 2), new T.MeshLambertMaterial({ map: cloth, color: new T.Color(1.75, 1.6, 2.1) })); table.receiveShadow = true; scene.add(table);
  names.forEach((n, i) => { TW[n] = meshes[i]; scene.add(meshes[i]); }); for (let n = 1; n < 6; n++) { hem(n); signs(n); TW['land_' + LANDS[n - 1]].visible = false; } props();
  hud = people({ get game() { return game; }, FACE, start: match, place, home: stand, recall() { recall(); recallRange(); }, get range() { return range; }, RANGE, tryRange(q, key) { tryRange.old ||= range; tryRange(q, key); }, setRange, still, set steady(on) { controls.enabled = !on; }, get view() { return view; }, get playing() { return playing; }, freeze(on) { frozen = on; }, set pace(v) { pace = v; }, get pace() { return pace; }, point: under3, hold(h) { held3 = h; }, refit: () => view && place(view, true) });
  size(); place('game', true); match(); for (let i = 0; i < 20 * 16; i++) tick(.05, false); clock.shake = 0; hottest(9); // begin in the middle of it
}
build().then(() => { $('wait').hidden = true; window.table = { under3, get range() { return range; }, controls, get cam() { return cam; }, tick, place, actors, camera, get game() { return game; }, get hud() { return hud; }, spot, S, info: renderer.info }; if (!location.hash.includes('still')) renderer.setAnimationLoop(frame); else renderer.render(scene, camera); })
  .catch(e => { console.error(e); $('wait').textContent = '3D 장면을 열지 못했습니다. 새로 고쳐 주세요. (' + e.message + ')'; });
