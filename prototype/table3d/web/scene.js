// The 3D card table: shows the models made in Blender (model.js, tex/) and plays
// a short scene again and again: a summoning, a walk, a fight.
import * as THREE from 'three';
import {OrbitControls} from 'three/addons/controls/OrbitControls.js';
import MODEL from './model.js';

const $ = id => document.getElementById(id), calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
const JADE = '#2a7f6a', RUST = '#a8492a', TOP = 0.055; // TOP = the ground of a land card
const V = (x, y, z) => new THREE.Vector3(x, y, z);
const mix = (a, b, t) => a + (b - a) * t, clamp = t => Math.max(0, Math.min(1, t)), ease = t => { t = clamp(t); return t * t * (3 - 2 * t); };

const renderer = new THREE.WebGLRenderer({canvas: $('c'), antialias: true});
renderer.setPixelRatio(Math.min(2, devicePixelRatio || 1));
renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFShadowMap;
renderer.toneMapping = THREE.ACESFilmicToneMapping; renderer.toneMappingExposure = 1.08;
const scene = new THREE.Scene(); scene.background = new THREE.Color('#231427'); scene.fog = new THREE.Fog('#231427', 21, 36);
const camera = new THREE.PerspectiveCamera(30, 1, 0.1, 60); scene.add(camera);

// ---- light: one warm lamp from the upper left, violet dusk from everywhere else
scene.add(new THREE.HemisphereLight('#cdbfe6', '#5b3a4a', 1.5));
const lamp = new THREE.DirectionalLight('#ffdfae', 3.3); lamp.position.set(-4.2, 7, -2.6); scene.add(lamp, lamp.target);
lamp.castShadow = true; lamp.shadow.mapSize.set(2048, 2048); lamp.shadow.radius = 4; lamp.shadow.bias = -0.0006; lamp.shadow.normalBias = 0.012;
Object.assign(lamp.shadow.camera, {left: -4, right: 4, top: 5, bottom: -5, near: 1, far: 18});
const front = new THREE.DirectionalLight('#ffeedd', 0.9); front.position.set(1.5, 4, 7); scene.add(front); // so that the standing paper reads

// ---- models
const pictures = new THREE.TextureLoader();
const picture = async name => { const t = await pictures.loadAsync(`tex/${name}.jpg`); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; return t; };
const bytes = s => Uint8Array.from(atob(s), c => c.charCodeAt(0)).buffer;
async function piece(name) {
  const m = MODEL[name], geo = new THREE.BufferGeometry();
  for (const [key, n] of [['position', 3], ['normal', 3], ['uv', 2]]) geo.setAttribute(key, new THREE.BufferAttribute(new Float32Array(bytes(m[key])), n));
  geo.setIndex(new THREE.BufferAttribute(m.wide ? new Uint32Array(bytes(m.index)) : new Uint16Array(bytes(m.index)), 1));
  const map = await picture(name); map.flipY = false;
  const mesh = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({map, roughness: 0.93}));
  mesh.position.fromArray(m.at); mesh.quaternion.fromArray(m.turn); mesh.castShadow = mesh.receiveShadow = true;
  return mesh;
}

// ---- the paper units
class Figure {
  constructor(mesh, team, size) {
    this.root = new THREE.Group(); this.hinge = new THREE.Group(); this.mesh = mesh; this.size = size;
    mesh.position.set(0, 0.03, 0);
    const disc = new THREE.Mesh(new THREE.CylinderGeometry(0.17 * size, 0.185 * size, 0.035, 28), new THREE.MeshStandardMaterial({color: team, roughness: 0.8}));
    disc.position.y = 0.017; disc.castShadow = disc.receiveShadow = true;
    this.hinge.add(mesh); this.root.add(disc, this.hinge); this.disc = disc; scene.add(this.root);
    this.reset();
  }
  reset() { this.x = this.z = 0; this.up = 1; this.lean = 0; this.push = 0; this.hop = 0; this.roll = 0; this.fade = 1; this.shake = 0; }
  // up: 0 lies on the card, 1 stands
  show(t, turn) {
    const r = this.root; r.visible = this.fade > 0.01;
    r.position.set(this.x + this.push, TOP + this.hop, this.z); r.rotation.y = turn; r.scale.setScalar(this.fade);
    const sway = calm ? 0 : Math.sin(t * 1.7 + this.size * 9) * 0.022;
    this.hinge.rotation.x = -Math.PI / 2 * (1 - this.up) * 0.98 - 0.24 * this.up; // leans back a little, toward the eye above
    this.hinge.rotation.z = (this.roll + sway + this.shake * Math.sin(t * 55) * 0.09) * this.up;
  }
}

const TW = {}; // everything the scene needs, by name
async function build() {
  const cloth = await picture('cloth'); cloth.wrapS = cloth.wrapT = THREE.MirroredRepeatWrapping; cloth.repeat.set(5, 4); cloth.offset.set(-2.2, -1.6);
  const table = new THREE.Mesh(new THREE.PlaneGeometry(44, 60), new THREE.MeshStandardMaterial({map: cloth, color: new THREE.Color(1.7, 1.95, 2.7), roughness: 1}));
  table.rotation.x = -Math.PI / 2; table.receiveShadow = true; scene.add(table);
  const names = Object.keys(MODEL), meshes = await Promise.all(names.map(piece));
  names.forEach((n, i) => { TW[n] = meshes[i]; if (!n.startsWith('figure_')) scene.add(meshes[i]); });
  TW.knight = new Figure(TW.figure_human, JADE, 1); TW.elf = new Figure(TW.figure_elf, JADE, 0.95);
  TW.ogre = new Figure(TW.figure_goblin, RUST, 1.25); TW.vampire = new Figure(TW.figure_dark, RUST, 1.05);
  threads(); extras(); await hand();
}

// ---- golden threads from land to land, with a spark running along
const PATHS = [[[-1.1, 1.62], [0, 0]], [[1.1, 1.62], [0, 0]], [[0, 0], [-1.1, -1.62]], [[0, 0], [1.1, -1.62]], [[-1.25, 2.6], [-1.1, 1.62]], [[1.1, -1.62], [1.25, -2.55]]];
const sparks = [];
function threads() {
  const gold = new THREE.MeshStandardMaterial({color: '#e8bd5a', emissive: '#d8962c', emissiveIntensity: 0.75, roughness: 0.4});
  PATHS.forEach(([a, b], i) => {
    const s = i % 2 ? 0.16 : -0.16;
    const c = new THREE.CatmullRomCurve3([V(a[0], 0.07, a[1]), V(mix(a[0], b[0], 0.35) + s, 0.13, mix(a[1], b[1], 0.35)), V(mix(a[0], b[0], 0.65) - s, 0.13, mix(a[1], b[1], 0.65)), V(b[0], 0.07, b[1])]);
    // only the stretch between the cards
    const from = 0.24, to = 0.76, line = new THREE.CatmullRomCurve3(Array.from({length: 14}, (_, k) => c.getPoint(mix(from, to, k / 13))));
    const tube = new THREE.Mesh(new THREE.TubeGeometry(line, 40, 0.011, 6), gold); tube.castShadow = true; scene.add(tube);
    const dot = new THREE.Mesh(new THREE.SphereGeometry(0.018, 10, 8), new THREE.MeshBasicMaterial({color: '#fff3c4'})); scene.add(dot); sparks.push({dot, line, at: i * 0.17});
  });
}

// ---- small things of the play: the arrow, scraps of paper, the card a unit rises from
const scraps = [];
function extras() {
  const arrow = new THREE.Group(), wood = new THREE.MeshStandardMaterial({color: '#6b4a2f'});
  const shaft = new THREE.Mesh(new THREE.BoxGeometry(0.34, 0.014, 0.014), wood), tip = new THREE.Mesh(new THREE.ConeGeometry(0.03, 0.08, 4), new THREE.MeshStandardMaterial({color: '#dfe3e6'}));
  tip.rotation.z = -Math.PI / 2; tip.position.x = 0.2; arrow.add(shaft, tip); arrow.visible = false; scene.add(arrow); TW.arrow = arrow;
  const geo = new THREE.PlaneGeometry(0.05, 0.035);
  for (let i = 0; i < 26; i++) {
    const m = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({color: ['#efe2c0', '#e8bd5a', '#d9c79c'][i % 3], side: THREE.DoubleSide})); m.visible = false; scene.add(m);
    scraps.push({m, a: i * 2.4, v: 0.35 + (i * 37 % 10) / 12, h: 0.9 + (i * 53 % 10) / 9});
  }
}
function burst(x, z, t) { // t: seconds since the blow
  const on = t >= 0 && t < 1.1;
  for (const s of scraps) {
    if (on) s.m.visible = true; else continue;
    s.m.position.set(x + Math.cos(s.a) * s.v * t, Math.max(TOP + 0.01, 0.4 + s.h * t * 1.3 - 2.6 * t * t), z + Math.sin(s.a) * s.v * t);
    s.m.rotation.set(s.a + t * 9, s.a * 2 + t * 7, t * 5); s.m.scale.setScalar(1 - ease((t - 0.7) / 0.4));
  }
  return on;
}

// ---- cards: the fan in the hand, and the one a summoning starts from
function face(name, cost, art) {
  const c = document.createElement('canvas'); c.width = 300; c.height = 420; const x = c.getContext('2d');
  const box = (a, b, w, h, r, f) => { x.beginPath(); x.roundRect(a, b, w, h, r); x.fillStyle = f; x.fill(); };
  box(0, 0, 300, 420, 22, '#2b221f'); box(10, 10, 280, 400, 14, '#e5d8b6'); box(22, 22, 256, 268, 8, '#b9a77f');
  x.save(); x.beginPath(); x.roundRect(24, 24, 252, 264, 7); x.clip();
  if (art) { const k = Math.max(252 / art.width, 264 / art.height), w = art.width * k, h = art.height * k; x.drawImage(art, 150 - w / 2, 156 - h / 2, w, h); }
  x.restore(); x.strokeStyle = '#4b3a2c'; x.lineWidth = 3; x.strokeRect(23, 23, 254, 266);
  box(16, 298, 268, 44, 8, '#f2e8cc'); x.strokeStyle = '#8a7348'; x.lineWidth = 2; x.stroke();
  x.fillStyle = '#241a2b'; x.font = '700 28px "Apple SD Gothic Neo","Noto Sans KR",sans-serif'; x.textAlign = 'center'; x.textBaseline = 'middle'; x.fillText(name, 150, 321);
  x.strokeStyle = '#b8a67c'; for (let i = 0; i < 2; i++) { x.beginPath(); x.moveTo(40, 364 + i * 20); x.lineTo(260 - i * 50, 364 + i * 20); x.stroke(); }
  x.beginPath(); x.arc(40, 40, 26, 0, 7); x.fillStyle = '#2f5f9e'; x.fill(); x.strokeStyle = '#e8c469'; x.lineWidth = 4; x.stroke(); x.fillStyle = '#fff'; x.fillText(cost, 40, 42);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; return t;
}
const plate = (w, h, r) => { // a flat card with round corners, picture on it
  const s = new THREE.Shape(), a = w / 2, b = h / 2;
  s.moveTo(-a + r, -b); s.lineTo(a - r, -b); s.quadraticCurveTo(a, -b, a, -b + r); s.lineTo(a, b - r); s.quadraticCurveTo(a, b, a - r, b); s.lineTo(-a + r, b); s.quadraticCurveTo(-a, b, -a, b - r); s.lineTo(-a, -b + r); s.quadraticCurveTo(-a, -b, -a + r, -b);
  const g = new THREE.ShapeGeometry(s, 5), p = g.attributes.position, uv = g.attributes.uv;
  for (let i = 0; i < p.count; i++) uv.setXY(i, p.getX(i) / w + 0.5, p.getY(i) / h + 0.5);
  return g;
};
const fan = new THREE.Group();
async function hand() {
  const art = n => TW['figure_' + n].material.map.image, knight = (await picture('card_mace_knight')).image;
  const cards = [['뼈몽둥이 오우거', 6, art('goblin')], ['뱀파이어', 4, art('dark')], ['철퇴 기사', 5, knight], ['엘프 명사수', 3, art('elf')], ['검사', 3, art('human')]];
  const geo = plate(0.30, 0.42, 0.022);
  cards.forEach(([n, c, a], i) => {
    const d = i - 2, m = new THREE.Mesh(geo, new THREE.MeshBasicMaterial({map: face(n, c, a), color: d ? '#c3b7bd' : '#fff', toneMapped: false, side: THREE.DoubleSide}));
    m.position.set(d * 0.235, -(Math.abs(d) ** 1.7) * 0.034 + (d ? 0 : 0.05), -Math.abs(d) * 0.012); m.rotation.z = -d * 0.13; if (!d) m.scale.setScalar(1.22); fan.add(m);
  });
  camera.add(fan);
  TW.slip = new THREE.Mesh(plate(0.42, 0.588, 0.03), new THREE.MeshStandardMaterial({map: face('엘프 명사수', 3, art('elf')), roughness: 0.85, side: THREE.DoubleSide}));
  TW.slip.castShadow = true; scene.add(TW.slip);
}

// ---- the play, 17 seconds long
const LONG = 17, LAND = {wheat: [-1.1, 1.62], forest: [1.1, 1.62], canyon: [0, 0], swamp: [-1.1, -1.62], ice: [1.1, -1.62]};
function walk(f, from, to, t0, t1, t) { // hops along
  const k = clamp((t - t0) / (t1 - t0)); f.x = mix(from[0], to[0], k); f.z = mix(from[1], to[1], k);
  if (k > 0 && k < 1) { const n = (t - t0) * 2.6; f.hop = Math.abs(Math.sin(n * Math.PI)) * 0.09; f.roll = Math.sin(n * Math.PI) * 0.13; }
}
const blow = (t, at) => { const d = t - at; return d < -0.45 || d > 0.45 ? 0 : d < 0 ? -ease((d + 0.45) / 0.35) * (d > -0.1 ? -d / 0.1 : 1) : 1 - ease(d / 0.45); }; // -1 drawn back, 1 struck
const hurt = (t, at) => t >= at && t < at + 0.4 ? 1 - (t - at) / 0.4 : 0;
function play(t) {
  const {knight, elf, ogre, vampire, slip, arrow} = TW;
  for (const f of [knight, elf, ogre, vampire]) f.reset();
  // the elf: its card flies to the forest, lies down, and the figure rises from it
  const e = [1.02, 1.72], down = ease((t - 0.6) / 0.9), rise = clamp((t - 1.7) / 0.7);
  elf.x = e[0]; elf.z = e[1]; elf.fade = t < 1.7 ? 0 : 1; elf.up = rise < 1 ? 1 - Math.cos(rise * 7.5) * Math.exp(-rise * 4.5) * (1 - rise) - (1 - ease(rise * 1.6)) * 0.35 : 1;
  slip.visible = t > 0.6 && t < 3.1; slip.position.set(mix(0, e[0], down), mix(1.9, TOP + 0.012, down) + Math.sin(down * Math.PI) * 0.4, mix(4.4, e[1], down));
  slip.rotation.set(-Math.PI / 2 * ease((down - 0.2) / 0.8) - 0.4 * (1 - down), 0, (1 - down) * 0.5); slip.scale.setScalar(1 - ease((t - 2.5) / 0.6));
  elf.push = -0.05 * hurt(t, 9);
  // the knight and the ogre meet on the middle land
  const kn = [-0.34, 0.1], og = [0.36, 0.02];
  walk(knight, [-1.02, 1.7], kn, 3, 5.4, t); walk(ogre, [1.02, -1.5], og, 3, 5.7, t);
  for (const at of [6.6, 10.2]) { const b = blow(t, at); if (b) { knight.push = b * 0.13; knight.roll = -b * 0.34; } ogre.shake += hurt(t, at); ogre.push += hurt(t, at) * 0.07; }
  { const b = blow(t, 8); if (b) { ogre.push = -b * 0.14; ogre.roll = b * 0.36; } knight.shake += hurt(t, 8); knight.push -= hurt(t, 8) * 0.1; }
  ogre.shake += hurt(t, 9.35);
  const fly = (t - 9) / 0.35; arrow.visible = fly > 0 && fly < 1;
  if (arrow.visible) { const a = V(e[0] - 0.1, 0.5, e[1]), b = V(og[0], 0.45, og[1]); arrow.position.lerpVectors(a, b, fly); arrow.position.y += Math.sin(fly * Math.PI) * 0.25; arrow.rotation.set(0, Math.atan2(-(b.z - a.z), b.x - a.x), Math.cos(fly * Math.PI) * 0.35); }
  // it falls flat, like the paper it is, and is gone
  if (t > 10.4) { ogre.up = 1 - ease((t - 10.4) / 0.55); ogre.fade = 1 - ease((t - 11.6) / 0.6); }
  walk(vampire, [-1.05, -1.5], [0.3, -0.12], 10.6, 13.2, t);
  // everyone lies down before it starts again
  const end = ease((t - 15.6) / 0.6), gone = 1 - ease((t - 16.3) / 0.5), begin = ease(t / 0.5);
  for (const f of [knight, vampire, elf]) { f.up *= 1 - end; f.fade *= gone; }
  for (const f of [knight, vampire, ogre]) { f.fade *= begin; f.up *= begin; }
  for (const s of scraps) s.m.visible = false;
  burst(0.3, 0.05, t - 6.62) || burst(-0.3, 0.1, t - 8.02) || burst(0.3, 0.05, t - 10.22) || burst(e[0], e[1], t - 1.75);
}

// ---- views
const controls = new OrbitControls(camera, renderer.domElement);
Object.assign(controls, {enableDamping: true, dampingFactor: 0.08, enablePan: false, minDistance: 2.2, maxDistance: 26, minPolarAngle: 0.15, maxPolarAngle: 1.42});
const VIEWS = {game: {at: [0, 0, 0.42], polar: 0.64, turn: 0, dist: 0}, low: {at: [0, 0.1, 0.2], polar: 1.12, turn: 0.42, dist: 8.2}, castle: {at: [-1.25, 0.5, 2.9], polar: 1.0, turn: -0.35, dist: 4.4}, fight: {at: [0, 0.3, 0], polar: 1.05, turn: 0.12, dist: 4.4}};
let view = 'game', glide = null, handUp = 1;
function place(name, now) {
  view = name; const v = VIEWS[name], aspect = innerWidth / innerHeight, half = Math.tan(camera.fov * Math.PI / 360);
  const dist = v.dist ? v.dist * Math.max(1, 0.62 / aspect) : Math.max(2.12 / (half * aspect) + 0.9, 4.15 / half * 0.9); // the whole table fits
  const to = {at: V(...v.at), s: new THREE.Spherical(dist, v.polar, v.turn)};
  for (const b of $('views').children) b.setAttribute('aria-pressed', b.dataset.v === name);
  if (now || calm) { controls.target.copy(to.at); camera.position.setFromSpherical(to.s).add(to.at); return; }
  glide = {t: 0, a: controls.target.clone(), s: new THREE.Spherical().setFromVector3(camera.position.clone().sub(controls.target)), to};
}
controls.addEventListener('start', () => { glide = null; if (view) { view = ''; for (const b of $('views').children) b.setAttribute('aria-pressed', false); } });
$('views').onclick = e => { const b = e.target.closest('button'); if (b) place(b.dataset.v); };
function size() {
  renderer.setSize(innerWidth, innerHeight, false); camera.aspect = innerWidth / innerHeight; camera.updateProjectionMatrix();
  const d = 2, half = Math.tan(camera.fov * Math.PI / 360) * d, k = Math.min(1, half * camera.aspect / 0.52);
  fan.position.set(0, -half + 0.17 * k, -d); fan.scale.setScalar(k);
  if (view) place(view, true);
}
addEventListener('resize', size);

let last = 0, clock = 0, held = null;
function frame(now) {
  const dt = Math.min(0.05, (now - last) / 1000 || 0); last = now; clock += dt;
  if (glide) {
    glide.t = Math.min(1, glide.t + dt / 1.1); const k = ease(glide.t), s = new THREE.Spherical(mix(glide.s.radius, glide.to.s.radius, k), mix(glide.s.phi, glide.to.s.phi, k), mix(glide.s.theta, glide.to.s.theta, k));
    controls.target.lerpVectors(glide.a, glide.to.at, k); camera.position.setFromSpherical(s).add(controls.target); if (glide.t === 1) glide = null;
  }
  controls.update();
  handUp += ((view === 'game' ? 1 : 0) - handUp) * Math.min(1, dt * 6); fan.visible = handUp > 0.02; fan.children.forEach(c => { c.position.z = c.userData.z ??= c.position.z; }); fan.rotation.x = (1 - handUp) * -1.2;
  const t = held ?? (calm ? 5.9 : clock % LONG); play(t);
  const turn = Math.atan2(camera.position.x - controls.target.x, camera.position.z - controls.target.z) * 0.75; // the figures turn after the eye, not all the way
  for (const f of [TW.knight, TW.elf, TW.ogre, TW.vampire]) f.show(clock, turn);
  for (const s of sparks) s.dot.position.copy(s.line.getPoint((clock * 0.22 + s.at) % 1));
  renderer.render(scene, camera);
}
build().then(() => {
  size(); place('game', true); $('wait').hidden = true; renderer.setAnimationLoop(frame);
  window.table = {hold: t => { held = t; }, place, info: renderer.info}; // for the screen check
}).catch(e => { $('wait').textContent = '3D 장면을 열지 못했습니다. 새로 고쳐 주세요. (' + e.message + ')'; });
