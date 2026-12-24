// The same elf twice on the card table: left a 2D puppet cut from the picture, right the 3D model.
// Both get the same move at the same moment, walk the same way and shoot at the same kind of target.
import * as T from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import MODEL, { GROUND } from './model.js';
import { ELF } from './unit/moves.js';
import { effects, paper, rnd, pick, V } from './fx.js';
import { Puppet } from './elf2d.js';

const $ = id => document.getElementById(id), S = .74, mix = (a, b, t) => a + (b - a) * t, clamp = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v)), ease = t => { t = clamp(t); return t * t * (3 - 2 * t); }, wrap = a => Math.atan2(Math.sin(a), Math.cos(a));
const renderer = new T.WebGLRenderer({ canvas: $('c'), antialias: true, powerPreference: 'high-performance' }); renderer.setPixelRatio(Math.min(2, devicePixelRatio || 1)); renderer.shadowMap.enabled = true; renderer.shadowMap.type = T.PCFShadowMap; renderer.toneMapping = T.NoToneMapping;
const scene = new T.Scene(); scene.background = new T.Color('#43294a'); scene.fog = new T.Fog('#43294a', 15, 30); const camera = new T.PerspectiveCamera(30, 1, .1, 60); scene.add(camera);
const clock = { now: 0, dt: 0, shake: 0 };

// ---- the table as in ../web/scene.js: the same light, lands and castles
scene.add(new T.HemisphereLight('#fff3e2', '#a58aa8', 2.0)); const lamp = new T.DirectionalLight('#ffdca6', 2.35); lamp.position.set(-4.4, 7, 1.6); lamp.castShadow = true; lamp.shadow.mapSize.set(2048, 2048); lamp.shadow.bias = -.0008; lamp.shadow.normalBias = .012; lamp.shadow.radius = 3; Object.assign(lamp.shadow.camera, { left: -4.2, right: 4.2, top: 4.4, bottom: -4.4, near: 1, far: 16 }); scene.add(lamp, lamp.target);
const pictures = new T.TextureLoader(), bytes = s => Uint8Array.from(atob(s), c => c.charCodeAt(0)).buffer, picture = async (file, color = true) => { const t = await pictures.loadAsync(file); if (color) t.colorSpace = T.SRGBColorSpace; t.anisotropy = 8; return t; };
async function piece(name) { const m = MODEL[name], geo = new T.BufferGeometry(); geo.setAttribute('position', new T.BufferAttribute(new Int16Array(bytes(m.position)), 4, true)); geo.setAttribute('normal', new T.BufferAttribute(new Int8Array(bytes(m.normal)), 4, true)); geo.setAttribute('uv', new T.BufferAttribute(new Uint16Array(bytes(m.uv)), 2, true)); geo.setIndex(new T.BufferAttribute(m.wide ? new Uint32Array(bytes(m.index)) : new Uint16Array(bytes(m.index)), 1));
  const map = await picture(`tex/${name}.jpg`); map.flipY = false; const o = new T.Mesh(geo, new T.MeshLambertMaterial({ map })); o.scale.setScalar(m.size); o.position.fromArray(m.at); o.quaternion.fromArray(m.turn); o.castShadow = o.receiveShadow = true; o.frustumCulled = false; scene.add(o); return o; }
function height(x, z) { const u = clamp((x * 100 + 220) / 5, 0, 87.99), v = clamp((z * 100 + 325) / 5, 0, 129.99), i = u | 0, j = v | 0, a = u - i, b = v - j, g = (p, q) => GROUND[q * 89 + p] / 1000; return mix(mix(g(i, j), g(i + 1, j), a), mix(g(i, j + 1), g(i + 1, j + 1), a), b); }

// ---- the world of the characters, measured in body heights
const world = new T.Group(); world.scale.setScalar(S); scene.add(world); const fx = effects(world, camera, clock), { spark, burst, dust, blow, LEAF, STAR } = fx;
const WAY = [[1, 0], [0, -1], [-1, 0], [0, 1]], PACE = .588, HOLD = .85, RANGE = .74, GAP = .56, MID = [1.1 / S, 1.68 / S]; // right, up, left, down; how fast she walks, how long; how far the target stands; half the distance between the two; the middle of the forest card
const home = (side, way) => { const [x, z] = WAY[way]; return V(MID[0] + side * GAP - x * .3, 0, MID[1] + (z < 0 ? .36 : z > 0 ? -.12 : 0)); }; // so that elf and target stand in the middle of the land together
const on = p => { p.y = height(p.x * S, p.z * S) / S; return p; };

const wood = new T.MeshLambertMaterial({ color: '#8d6547' }), straw = new T.MeshLambertMaterial({ color: '#d9b978' }), red = new T.MeshLambertMaterial({ color: '#c4503c' });
class Target { constructor() { const g = this.o = new T.Group(), d = this.d = new T.Group(), add = (geo, m, x, y, z, to = d) => { const o = new T.Mesh(geo, m); o.position.set(x, y, z); o.castShadow = o.receiveShadow = true; to.add(o); }; add(new T.CylinderGeometry(.022, .026, .62, 8), wood, 0, .31, 0); const disc = r => new T.CylinderGeometry(r, r, .07, 26).rotateX(Math.PI / 2); add(disc(.2), straw, 0, .56, 0); add(disc(.13), red, 0, .56, .006); add(disc(.06), straw, 0, .56, .012); g.add(d); g.scale.setScalar(.82); world.add(g); this.v = 0; this.a = 0; }
  put(p, way) { this.o.scale.y = way === 3 ? .5 : .82; this.o.position.copy(on(p)); this.o.rotation.y = Math.atan2(-WAY[way][0], -WAY[way][1]); }
  tick(dt) { this.v += (-this.a * 210 - this.v * 6) * dt; this.a += this.v * dt; this.d.rotation.x = clamp(-this.a, -.5, .3); } }

const shaft = (() => { const g = new T.Group(), add = (geo, c, z) => { const o = new T.Mesh(geo, new T.MeshLambertMaterial({ color: c, side: T.DoubleSide })); o.position.z = z; o.castShadow = true; g.add(o); }; add(new T.CylinderGeometry(.0055, .0055, .38, 6).rotateX(Math.PI / 2), '#a8703f', -.19); add(new T.ConeGeometry(.013, .04, 6).rotateX(Math.PI / 2), '#e8c86c', .01); for (let i = 0; i < 3; i++) add(new T.PlaneGeometry(.03, .08).rotateX(Math.PI / 2).translate(.015, 0, 0).rotateZ(i * 2.094 + .5), '#5f9a55', -.34); return g; })();
const arrows = [];
function loose(who, from, target) { const to = target.o.position.clone().add(V(0, .56 * target.o.scale.y, 0)), o = shaft.clone(); world.add(o); o.position.copy(from); arrows.push({ who, o, from, to, target, t: 0, time: from.distanceTo(to) / 7.5 }); burst(from, 3, .4, { pic: LEAF, color: ['#8fbf58', '#c8e08a'], size: .07, life: .7, drag: 1 }); }
function fly(dt) { for (const a of arrows) { if (a.stuck) continue; a.t += dt; const k = a.t / a.time, q = V().lerpVectors(a.from, a.to, Math.min(1, k)); a.o.position.copy(q); a.o.lookAt(a.to.clone().add(a.to.clone().sub(a.from)).multiplyScalar(S)); if (k >= 1) { a.stuck = true; a.target.d.updateMatrixWorld(true); a.target.d.attach(a.o); a.target.v += 6; blow(a.to, '#ffd873', false); } else spark(q, { color: '#f2ffd0', size: .07, life: .2, alpha: .6, floor: false }); } }
function clearArrows() { for (const a of arrows) a.o.removeFromParent(); arrows.length = 0; }

// ---- 3D
class Solid {
  constructor(gltf, mats) { this.root = new T.Group(); this.root.add(gltf.scene); world.add(this.root); this.mix = new T.AnimationMixer(gltf.scene); this.act = {}; for (const c of gltf.animations) { const a = this.act[c.name] = this.mix.clipAction(c); if (!ELF[c.name].loop) { a.setLoop(T.LoopOnce); a.clampWhenFinished = true; } } this.root.traverse(o => { if (o.isBone && o.name === 'arrow') this.arrow = o; if (o.isMesh) { o.castShadow = o.receiveShadow = true; o.frustumCulled = false; o.material = mats[o.name.split('_')[0]] || mats.body; } }); this.turn = null; this.play('idle'); }
  play(n, fade = .16) { const a = this.act[n]; if (this.act0 && this.act0 !== a) this.act0.fadeOut(fade); a.reset(); if (this.act0) a.fadeIn(this.act0 === a ? .05 : fade); a.play(); this.act0 = a; this.t = 0; this.hits = [...ELF[n].hit]; }
  place(p, way, dt) { const want = Math.atan2(WAY[way][0], WAY[way][1]); this.turn = this.turn === null ? want : this.turn + wrap(want - this.turn) * (1 - Math.exp(-10 * dt)); this.root.position.copy(p); this.root.rotation.y = this.turn; }
  tick(dt) { this.t += dt; this.mix.update(dt); this.root.updateMatrixWorld(true); }
  tip() { return V().setFromMatrixPosition(this.arrow.matrixWorld).divideScalar(S).add(V(Math.sin(this.turn), 0, Math.cos(this.turn)).multiplyScalar(.4)); } }
// ---- 2D: an upright card that always turns to the eye, stretched so that a high camera sees the whole picture
class Flat {
  constructor(map) { this.p = new Puppet(map, ELF); this.p.mesh.material.color.setRGB(1.17, 1.05, .93); /* the warm lamp of the table */ world.add(this.p.root); this.play('idle'); }
  play(n, fade) { this.p.play(n, fade); this.hits = [...ELF[n].hit]; }
  get t() { return this.p.t; }
  place(p, way, dt, target) { const r = this.p.root, eye = camera.position.clone().divideScalar(S).sub(p), flat = Math.hypot(eye.x, eye.z); r.position.copy(p); r.rotation.y = Math.atan2(eye.x, eye.z); this.tall = Math.min(2.4, Math.hypot(flat, eye.y - .5) / Math.max(.01, flat)); r.scale.set(1, this.tall, 1);
    // which picture, which way round, and how far the arms are raised: all follow from where she faces on the screen
    const a = p.clone().add(V(0, .55, 0)).multiplyScalar(S).project(camera), b = p.clone().add(V(WAY[way][0], .55, WAY[way][1])).multiplyScalar(S).project(camera), dx = (b.x - a.x) * camera.aspect, dy = b.y - a.y, side = Math.abs(dx) > Math.abs(dy) * .35; this.p.face(side ? Math.sign(dx) : way === 1 ? -1 : 1, dy > Math.abs(dx) * .7, clamp(Math.atan2(dy, Math.max(Math.abs(dx), 1e-4)) / Math.PI * 180, -58, 58)); }
  tick(dt) { this.p.tick(dt); this.p.root.updateMatrixWorld(true); }
  tip() { return V(this.p.tipAt[0], this.p.tipAt[1], 0).applyMatrix4(this.p.root.matrix); } }

let flat, solid, targets, way = 0, move = 'auto', wayMode = 'auto', now = 'idle', t = 0, slow = false, step = 0, wait = 0;
const SHOW = ['walk', 'ready', 'atk1', 'atk1', 'atk2', 'hit', 'atk1', 'fall'], ORDER = [0, 1, 2, 3];
const strolling = () => move === 'walk'; // walking alone: right past the usual place, on and on
function start(n) { now = n; if (n === 'walk') $('c').animate([{ opacity: 0 }, { opacity: 1 }], 260); for (const g of targets) g.o.visible = n !== 'walk'; t = 0; wait = 0; flat.play(n); solid.play(n); if (n === 'walk') clearArrows(); }
function turnTo(w) { way = w; clearArrows(); [-1, 1].forEach((s, i) => targets[i].put(home(s, w).add(V(WAY[w][0] * RANGE, 0, WAY[w][1] * RANGE)), w)); }
function next() { if (move === 'auto') { step = (step + 1) % SHOW.length; if (!step && wayMode === 'auto') turnTo(ORDER[(ORDER.indexOf(way) + 1) % 4]); start(SHOW[step]); } else { if (now === move && wayMode === 'auto') { turnTo(ORDER[(ORDER.indexOf(way) + 1) % 4]); } start(now === move && move !== 'walk' ? (move === 'fall' ? 'idle' : 'guard') : move); } }
const press = () => { for (const b of $('views').children) if (b.dataset.v) b.setAttribute('aria-pressed', b.dataset.v === view); for (const b of $('ways').children) b.setAttribute('aria-pressed', b.dataset.w === wayMode); for (const b of $('moves').children) b.setAttribute('aria-pressed', b.dataset.m === move); $('slow').setAttribute('aria-pressed', slow); };
const tap = (id, f) => { $(id).onclick = e => { const b = e.target.closest('button'); if (b) { f(b); press(); } }; };
tap('ways', b => { wayMode = b.dataset.w; if (wayMode !== 'auto') turnTo(+wayMode); step = 0; start(move === 'auto' ? 'walk' : move); }); tap('moves', b => { move = b.dataset.m; step = 0; start(move === 'auto' ? 'walk' : move); }); tap('views', b => { if (b.id === 'slow') slow = !slow; else place(b.dataset.v); });

// ---- views. "game" is the view of the real table page, whole table and same angle
const controls = new OrbitControls(camera, renderer.domElement); Object.assign(controls, { enableDamping: true, dampingFactor: .08, enablePan: false, minDistance: 1.6, maxDistance: 26, minPolarAngle: .15, maxPolarAngle: 1.45 });
const VIEWS = { game: { at: [0, 0, 0], polar: .52, wide: 0 }, near: { at: [1.1, .3, 1.42], polar: .95, wide: 2.16 }, low: { at: [1.1, .56, 1.68], polar: 1.3, wide: 2.16 } }; let view = 'near', high = 1, glide = null;
function spot(name) { const v = VIEWS[name], half = Math.tan(camera.fov * Math.PI / 360), dist = v.wide ? Math.max(v.wide / 2 / (half * camera.aspect), .95 / half) : Math.max(2.12 / (half * camera.aspect) + .9, 4.15 / half * .9); return { at: V(...v.at), s: new T.Spherical(dist, v.polar, 0) }; }
function place(name, quick) { view = name; const to = spot(name); if (quick) { controls.target.copy(to.at); camera.position.setFromSpherical(to.s).add(to.at); camera.lookAt(to.at); glide = null; } else glide = { t: 0, at: controls.target.clone(), s: new T.Spherical().setFromVector3(camera.position.clone().sub(controls.target)), to }; press(); }
controls.addEventListener('start', () => { glide = null; view = ''; press(); });
function size() { high = innerHeight - $('dock').offsetHeight; $('c').style.height = high + 'px'; renderer.setSize(innerWidth, high, false); camera.aspect = innerWidth / high; camera.updateProjectionMatrix(); fx.pm.uniforms.high.value = high * renderer.getPixelRatio() / (2 * Math.tan(camera.fov * Math.PI / 360)); place(view || 'near', true); }
function look(dt) { if (glide) { glide.t = Math.min(1, glide.t + dt / 1); const k = ease(glide.t), q = glide.to; let th = glide.s.theta; controls.target.lerpVectors(glide.at, q.at, k); camera.position.setFromSpherical(new T.Spherical(mix(glide.s.radius, q.s.radius, k), mix(glide.s.phi, q.s.phi, k), mix(th, 0, k))).add(controls.target); camera.lookAt(controls.target); if (glide.t === 1) glide = null; } else controls.update(dt); camera.updateMatrixWorld(); }
const tag = (el, p) => { const q = p.clone().multiplyScalar(S).project(camera); el.style.transform = `translate(${(q.x + 1) / 2 * innerWidth}px,${(1 - q.y) / 2 * high}px) translate(-50%,10px)`; };

function tick(real, draw = true) {
  const dt = real * (slow ? .3 : 1), hold = strolling() ? HOLD * 2 : HOLD, past = strolling() ? .4 : 0; clock.dt = dt; clock.now += dt; look(real); t += dt; const walking = now === 'walk', left = walking ? Math.max(0, hold - t) : 0, [dx, dz] = WAY[way], long = walking ? hold : ELF[now].loop ? 1.2 : ELF[now].len;
  [flat, solid].forEach((a, i) => { const p = home(i ? 1 : -1, way); p.x -= dx * (left * PACE - (walking ? past : 0)); p.z -= dz * (left * PACE - (walking ? past : 0)); if (now === 'fall') { const k = ease(t / .9) * (a === solid ? .42 : 0); p.x += dx * k; p.z += dz * k; } on(p); if (now === 'fall' && a === solid) for (const b of [.35, .7]) p.y = mix(p.y, Math.max(p.y, height((p.x - dx * b) * S, (p.z - dz * b) * S) / S), ease(t / .8)); // she falls on her back: not into the slope behind her
 if (a === flat) a.p.speed = walking && left > 0 ? PACE : 0; a.place(p, way, dt); a.tick(dt); while (a.hits.length && t >= a.hits[0]) { a.hits.shift(); if (now.startsWith('atk')) { if (a === flat) a.p.kick = 1; loose(a, a.tip(), targets[i]); } } if (now === 'fall' && !a.fell && t > .74) { a.fell = true; dust(p, 10, 1.1); } if (now !== 'fall') a.fell = false; if (walking && Math.random() < dt * 5) dust(p, 1, .6); if (now === 'hit' && t - dt <= 0) blow(V(p.x + dx * .12, p.y + .62, p.z + dz * .12), '#ff8a2a', false); });
  if (t >= long) { wait += dt; if (wait > (now === 'fall' ? 1.1 : 0)) next(); }
  for (const g of targets) g.tick(dt); fly(dt); fx.runSparks(dt); fx.runMarks(dt); if (!draw) return; renderer.render(scene, camera); tag($('tag2'), home(-1, way).setY(0)); tag($('tag3'), home(1, way).setY(0)); }
let last = 0; function frame(ms) { const d = Math.min(.05, (ms - last) / 1000 || 0); last = ms; tick(d); }

async function build() {
  const load = new GLTFLoader(), skin = async (n, more) => { const [map, orm, normalMap] = await Promise.all([picture(`unit/${n}_color.webp`), picture(`unit/${n}_orm.webp`, false), picture(`unit/${n}_normal.webp`, false)]); for (const q of [map, orm, normalMap]) q.flipY = false; return new T.MeshStandardMaterial({ map, roughnessMap: orm, metalnessMap: orm, normalMap, normalScale: new T.Vector2(1, -1), metalness: 1, roughness: 1, side: T.DoubleSide, shadowSide: T.FrontSide, envMap: mirror, envMapIntensity: .7, ...more }); };
  const s = new T.Scene(), g = new T.SphereGeometry(10, 32, 24), c = new Float32Array(g.attributes.position.count * 3), k = new T.Color(), low = new T.Color('#6b5040'), mid = new T.Color('#d6c0ac'), top = new T.Color('#e9e2e0'); for (let i = 0; i < c.length / 3; i++) { const y = g.attributes.position.getY(i) / 10; k.copy(mid).lerp(y < 0 ? low : top, Math.min(1, Math.abs(y) * 2.2)).toArray(c, i * 3); } g.setAttribute('color', new T.BufferAttribute(c, 3)); s.add(new T.Mesh(g, new T.MeshBasicMaterial({ vertexColors: true, side: T.BackSide }))); const pm = new T.PMREMGenerator(renderer), mirror = pm.fromScene(s, .03).texture; pm.dispose();
  const [cloth, art, model, body, cape, bow] = await Promise.all([picture('tex/cloth.jpg'), picture('elf2d.webp'), load.loadAsync('./unit/elf_moves.glb'), skin('elf'), skin('cloth', { alphaTest: .5 }), skin('bow'), ...Object.keys(MODEL).map(piece)]);
  art.flipY = false; cloth.wrapS = cloth.wrapT = T.MirroredRepeatWrapping; cloth.repeat.set(5, 4); cloth.offset.set(-2.2, -1.6); const table = new T.Mesh(new T.PlaneGeometry(44, 60).rotateX(-Math.PI / 2), new T.MeshLambertMaterial({ map: cloth, color: new T.Color(1.75, 1.6, 2.1) })); table.receiveShadow = true; scene.add(table);
  flat = new Flat(art); solid = new Solid(model, { body, cloth: cape, bow }); targets = [new Target(), new Target()]; size(); turnTo(0); start('walk'); addEventListener('resize', size);
}
build().then(() => { $('wait').hidden = true; window.pair = { tick, place, start, turnTo, renderer, set: (m, w) => { move = m; wayMode = w; }, get flat() { return flat; }, get solid() { return solid; } }; if (!location.hash.includes('still')) renderer.setAnimationLoop(frame); }).catch(e => { console.error(e); $('wait').textContent = '화면을 열지 못했습니다. 새로 고쳐 주세요.'; });
