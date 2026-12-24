// Four fighters made in Blender (see ../characters) meet, size each other up and fight without pause.
import * as T from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { MOVES } from './moves.js';

const $ = id => document.getElementById(id), rnd = (a = 1, b) => b === undefined ? Math.random() * a : a + Math.random() * (b - a), pick = a => a[Math.random() * a.length | 0], V = (x, y, z) => new T.Vector3(x, y, z);
const NAMES = { human: '기사', elf: '명사수', ogre: '오우거', vampire: '뱀파이어' };
const KIND = { // reach: how close it fights; speed: units a second; rest: pause between blows
  human: { team: 0, hp: 205, reach: .98, speed: .85, dmg: [13, 9], rest: [.1, .45], color: '#ffe9b0', tip: .29, size: 1, block: .32 },
  elf: { team: 0, hp: 145, reach: 3.1, speed: 1.15, dmg: [12, 7], rest: [.05, .3], color: '#cdf59a', tip: 0, size: 1, block: .3 },
  ogre: { team: 1, hp: 205, reach: 1.22, speed: .72, dmg: [15, 21], rest: [.25, .7], color: '#ffcf8a', tip: .46, size: 1.13, block: 0 },
  vampire: { team: 1, hp: 140, reach: 1.05, speed: 1.05, dmg: [11, 7], rest: [.05, .35], color: '#ff6a72', tip: .5, size: 1, block: .22 } };
const HOME = { human: [-.9, -.3], elf: [-1.6, .5], ogre: [.95, .3], vampire: [1.45, -.6] };

const renderer = new T.WebGLRenderer({ canvas: $('c'), antialias: true, powerPreference: 'high-performance' });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2)); renderer.shadowMap.enabled = true; renderer.shadowMap.type = T.PCFShadowMap; renderer.toneMapping = T.NoToneMapping;
const scene = new T.Scene(), camera = new T.PerspectiveCamera(32, 1, .1, 60), view = new OrbitControls(camera, renderer.domElement);
scene.background = new T.Color('#ecdcb6'); scene.fog = new T.Fog('#ecdcb6', 13, 27);
view.enablePan = false; view.minPolarAngle = .55; view.maxPolarAngle = 1.46; view.enableDamping = true;
scene.add(new T.HemisphereLight('#fffaf0', '#cdbfae', 2.35));
const sun = new T.DirectionalLight('#ffedc9', 2.0); sun.position.set(-3.2, 6, 3.6); sun.castShadow = true; sun.shadow.mapSize.set(1024, 1024); Object.assign(sun.shadow.camera, { left: -4.2, right: 4.2, top: 4.2, bottom: -4.2, near: 1, far: 14 }); sun.shadow.bias = -.002; sun.shadow.normalBias = .02; scene.add(sun);
const clock = { now: 0, slow: 0, shake: 0 }, wind = { value: 0 }, nearby = { value: 5 };

/* ---------- a glade drawn like a picture book ---------- */
function paper(w, h, draw) { const c = document.createElement('canvas'); c.width = w; c.height = h; draw(c.getContext('2d'), w, h); const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.anisotropy = 4; return t; }
let seed = 7; const sr = (a = 1, b) => { seed = (seed * 16807) % 2147483647; const v = seed / 2147483647; return b === undefined ? v * a : a + v * (b - a); };
function glade() {
  const art = paper(1024, 1024, (g, w) => {
    g.fillStyle = '#a9b66a'; g.fillRect(0, 0, w, w);
    const wash = (n, cols, r0, r1, alpha, x = 0, R = w * .5) => { for (let i = 0; i < n; i++) { const a = sr(6.28), d = Math.sqrt(sr()) * R, r = sr(r0, r1), cx = w / 2 + Math.cos(a) * d + x, cy = w / 2 + Math.sin(a) * d, f = g.createRadialGradient(cx, cy, r * .2, cx, cy, r); const c = cols[sr(cols.length) | 0]; g.globalAlpha = alpha; f.addColorStop(0, c); f.addColorStop(.85, c); f.addColorStop(1, c + '00'); g.fillStyle = f; g.beginPath(); g.arc(cx, cy, r, 0, 7); g.fill(); } g.globalAlpha = 1; };
    wash(240, ['#8ea653', '#c0c67c', '#93ab5c', '#d3cf8c', '#7f9a50'], 20, 90, .35);
    wash(90, ['#dcbf86', '#cfae74', '#e6cf9a'], 24, 80, .4, 0, w * .19); wash(50, ['#b89562', '#e6cf9a'], 8, 26, .3, 0, w * .2);
    g.lineCap = 'round';
    for (let i = 0; i < 2600; i++) { const a = sr(6.28), d = Math.sqrt(sr()) * w * .5, x = w / 2 + Math.cos(a) * d, y = w / 2 + Math.sin(a) * d, l = sr(4, 12), dirt = d < w * .19; g.strokeStyle = dirt ? '#8a6a45' : pick(['#5f7a3c', '#6f8a44', '#e3dfa0']); g.globalAlpha = dirt ? .22 : .38; g.lineWidth = sr(.8, 2); g.beginPath(); g.moveTo(x, y); g.quadraticCurveTo(x + sr(-3, 3), y - l * .6, x + sr(-5, 5), y - l); g.stroke(); }
    g.globalAlpha = 1;
  });
  const ground = new T.Mesh(new T.CircleGeometry(9, 64).rotateX(-Math.PI / 2), new T.MeshLambertMaterial({ map: art })); ground.receiveShadow = true; scene.add(ground);
  const sway = m => { m.onBeforeCompile = s => { s.uniforms.wind = wind; s.vertexShader = 'uniform float wind;\n' + s.vertexShader.replace('#include <begin_vertex>', `#include <begin_vertex>
      #ifdef USE_INSTANCING
      float ph = instanceMatrix[3].x * 1.7 + instanceMatrix[3].z * 1.3; transformed.x += sin(wind * 1.7 + ph) * .16 * position.y * position.y; transformed.z += cos(wind * 1.3 + ph) * .08 * position.y * position.y;
      #endif`); }; return m; };
  // grass, ferns and flowers: drawn tufts on crossed cards
  const tuft = (draw, n, size, near, far) => {
    const t = paper(128, 128, draw), a = new T.PlaneGeometry(1, 1).translate(0, .5, 0), b = a.clone().rotateY(Math.PI / 2), g = new T.BufferGeometry(); const join = k => new T.BufferAttribute(new Float32Array([...a.attributes[k].array, ...b.attributes[k].array]), a.attributes[k].itemSize);
    g.setAttribute('position', join('position')); g.setAttribute('uv', join('uv')); g.setAttribute('normal', new T.BufferAttribute(new Float32Array(24).map((_, i) => i % 3 === 1 ? 1 : 0), 3)); g.setIndex([...a.index.array, ...[...b.index.array].map(i => i + 4)]);
    const m = new T.InstancedMesh(g, sway(new T.MeshLambertMaterial({ map: t, alphaTest: .4, side: T.DoubleSide })), n), M = new T.Matrix4(), q = new T.Quaternion();
    for (let i = 0; i < n; i++) { const an = sr(6.28), d = sr(near, far), k = size * sr(.7, 1.35); m.setMatrixAt(i, M.compose(V(Math.cos(an) * d, -.01, Math.sin(an) * d), q.setFromAxisAngle(V(0, 1, 0), sr(3)), V(k, k, k))); } m.receiveShadow = true; scene.add(m); };
  const blade = (g, x, h, lean, w, c) => { g.fillStyle = c; g.strokeStyle = '#5b7440'; g.lineWidth = 1.6; g.beginPath(); g.moveTo(x - w, 128); g.quadraticCurveTo(x - w + lean * .3, 128 - h * .6, x + lean, 128 - h); g.quadraticCurveTo(x + w + lean * .5, 128 - h * .5, x + w, 128); g.fill(); g.stroke(); };
  tuft(g => { for (let i = 0; i < 13; i++) blade(g, 30 + i * 5.6, sr(50, 115), sr(-34, 34), 4, pick(['#8fab55', '#a9bd68', '#78964a'])); }, 230, .24, 2.7, 8.2);
  tuft(g => { for (let i = 0; i < 6; i++) blade(g, 44 + i * 8, sr(30, 60), sr(-20, 20), 3, '#8fab55'); for (const [x, y, c] of [[40, 40, '#f4efe0'], [70, 26, '#e98f7d'], [92, 52, '#f0c95c']]) { g.strokeStyle = '#5f7a3c'; g.lineWidth = 3; g.beginPath(); g.moveTo(64, 128); g.lineTo(x, y); g.stroke(); g.fillStyle = c; g.strokeStyle = '#5a4030'; g.lineWidth = 1.6; for (let k = 0; k < 6; k++) { g.beginPath(); g.ellipse(x + Math.cos(k * 1.05) * 8, y + Math.sin(k * 1.05) * 8, 6, 5, k, 0, 7); g.fill(); g.stroke(); } g.fillStyle = '#d9962f'; g.beginPath(); g.arc(x, y, 5, 0, 7); g.fill(); } }, 70, .3, 2.6, 7.5);
  // round old trees and rocks round the edge, with painted bark and leaf dabs
  const leaf = paper(256, 256, g => { g.fillStyle = '#7f9d55'; g.fillRect(0, 0, 256, 256); for (let i = 0; i < 620; i++) { g.globalAlpha = .75; g.fillStyle = pick(['#6b8a47', '#94b063', '#b3c67a', '#5c7a41', '#d3cf83']); g.beginPath(); g.ellipse(sr(256), sr(256), sr(4, 9), sr(2.5, 5), sr(3), 0, 7); g.fill(); g.globalAlpha = .3; g.strokeStyle = '#33452a'; g.stroke(); } }); leaf.wrapS = leaf.wrapT = T.RepeatWrapping;
  const bark = paper(128, 256, g => { g.fillStyle = '#94714f'; g.fillRect(0, 0, 128, 256); for (let i = 0; i < 90; i++) { g.globalAlpha = .5; g.strokeStyle = pick(['#5e4433', '#b8936a', '#4c372c']); g.lineWidth = sr(1, 4); const x = sr(128), y = sr(256); g.beginPath(); g.moveTo(x, y); g.quadraticCurveTo(x + sr(-9, 9), y + 25, x + sr(-6, 6), y + sr(30, 70)); g.stroke(); } });
  const clear = m => { m.onBeforeCompile = s => { s.uniforms.near = nearby; s.fragmentShader = 'uniform float near;\n' + s.fragmentShader.replace('#include <clipping_planes_fragment>', '#include <clipping_planes_fragment>\n if (vViewPosition.z < near) discard;'); }; return m; }; // what stands between the eye and the fight is left out
  const lm = clear(new T.MeshLambertMaterial({ map: leaf })), bm = clear(new T.MeshLambertMaterial({ map: bark })), blob = new T.IcosahedronGeometry(1, 4), p = blob.attributes.position; for (let i = 0; i < p.count; i++) { const v = V().fromBufferAttribute(p, i), k = 1 + .09 * Math.sin(v.x * 6 + v.y * 4) + .07 * Math.sin(v.z * 7 - v.y * 5); p.setXYZ(i, v.x * k, v.y * k * .86, v.z * k); } blob.computeVertexNormals();
  const trunk = new T.LatheGeometry([[.3, 0], [.2, .12], [.14, .5], [.13, 1], [.17, 1.5]].map(q => new T.Vector2(...q)), 10), crowns = [], trunks = [];
  for (let i = 0; i < 17; i++) { const a = i / 17 * 6.283 + sr(-.12, .12), d = sr(5.4, 7.6), k = sr(.85, 1.35), x = Math.cos(a) * d, z = Math.sin(a) * d; trunks.push([x, 0, z, k]); for (const [ox, oy, oz, r] of [[0, 1.75, 0, .78], [.5, 1.45, .2, .5], [-.48, 1.5, -.1, .54], [.05, 2.2, .1, .52]]) crowns.push([x + ox * k, oy * k, z + oz * k, r * k]); }
  const many = (g, m, list, shade) => { const o = new T.InstancedMesh(g, m, list.length), M = new T.Matrix4(), q = new T.Quaternion(); list.forEach(([x, y, z, k], i) => { o.setMatrixAt(i, M.compose(V(x, y, z), q.setFromAxisAngle(V(0, 1, 0), sr(6)), V(k, k, k))); o.setColorAt(i, new T.Color().setHSL(sr(.0, .12), .25, sr(.82, 1))); }); o.frustumCulled = false; o.receiveShadow = shade; scene.add(o); };
  many(trunk, bm, trunks); many(blob, lm, crowns);
  const rocks = []; for (let i = 0; i < 22; i++) { const a = sr(6.28), d = sr(3.1, 6.5), k = sr(.08, .3); rocks.push([Math.cos(a) * d, k * .3, Math.sin(a) * d, k]); } many(blob, new T.MeshLambertMaterial({ color: '#b3a68f' }), rocks, true);
}
glade();

/* ---------- effects: one pool of painted sprites ---------- */
const MAX = 520, P = { list: [], i: 0, pos: new Float32Array(MAX * 3), dat: new Float32Array(MAX * 4), col: new Float32Array(MAX * 3) }; // dat: size, alpha, turn, picture
const sprites = paper(512, 128, g => {
  const at = (i, f) => { g.save(); g.translate(64 + i * 128, 64); f(); g.restore(); }; g.fillStyle = '#fff'; g.strokeStyle = '#fff';
  at(0, () => { const f = g.createRadialGradient(0, 0, 4, 0, 0, 58); f.addColorStop(0, '#fff'); f.addColorStop(.55, '#fffc'); f.addColorStop(.8, '#fff5'); f.addColorStop(1, '#fff0'); g.fillStyle = f; for (const [x, y, r] of [[0, 0, 46], [-16, 10, 30], [18, 8, 28], [2, -16, 30]]) { g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); } });
  at(1, () => { g.beginPath(); for (let i = 0; i < 16; i++) { const r = i % 2 ? 17 : i % 4 ? 42 : 60; g.lineTo(Math.cos(i * .3927) * r, Math.sin(i * .3927) * r); } g.fill(); });
  at(2, () => { g.beginPath(); g.moveTo(-54, 0); g.quadraticCurveTo(-8, -36, 54, 0); g.quadraticCurveTo(-8, 36, -54, 0); g.fill(); g.globalCompositeOperation = 'destination-out'; g.lineWidth = 4; g.beginPath(); g.moveTo(-54, 0); g.lineTo(38, 0); g.stroke(); });
  at(3, () => { g.lineWidth = 9; g.beginPath(); g.arc(0, 0, 50, 0, 7); g.stroke(); });
}); sprites.colorSpace = T.NoColorSpace; sprites.generateMipmaps = false; sprites.minFilter = T.LinearFilter;
const pg = new T.BufferGeometry(); pg.setAttribute('position', new T.BufferAttribute(P.pos, 3)); pg.setAttribute('dat', new T.BufferAttribute(P.dat, 4)); pg.setAttribute('tint', new T.BufferAttribute(P.col, 3));
const pm = new T.ShaderMaterial({ transparent: true, depthWrite: false, uniforms: { map: { value: sprites }, high: { value: 900 } }, vertexShader: 'attribute vec4 dat; attribute vec3 tint; varying vec4 vD; varying vec3 vC; uniform float high; void main(){ vD = dat; vC = tint; vec4 p = modelViewMatrix * vec4(position, 1.); gl_Position = projectionMatrix * p; gl_PointSize = dat.x * high / -p.z; }',
  fragmentShader: 'uniform sampler2D map; varying vec4 vD; varying vec3 vC; void main(){ vec2 q = gl_PointCoord - .5; float c = cos(vD.z), s = sin(vD.z); q = mat2(c, s, -s, c) * q + .5; if (q.x < 0. || q.x > 1. || q.y < 0. || q.y > 1.) discard; float a = texture2D(map, vec2((q.x * .98 + .01 + vD.w) / 4., q.y)).a * vD.y; if (a < .01) discard; gl_FragColor = vec4(vC, a); }' });
const points = new T.Points(pg, pm); points.frustumCulled = false; points.renderOrder = 5; scene.add(points); for (let i = 0; i < MAX; i++) P.list.push({ life: 0 });
const PUFF = 0, STAR = 1, LEAF = 2, RING = 3, tint = new T.Color();
function spark(p, o) { const q = P.list[P.i = (P.i + 1) % MAX]; Object.assign(q, { x: p.x, y: p.y, z: p.z, vx: 0, vy: 0, vz: 0, g: 0, drag: 1, life: .5, size: .1, grow: 0, turn: rnd(6), spin: 0, pic: PUFF, alpha: 1, orbit: null, floor: true }, o); q.max = q.life; tint.set(o.color || '#fff').convertLinearToSRGB(); q.r = tint.r; q.gr = tint.g; q.b = tint.b; }
function burst(p, n, speed, o) { for (let i = 0; i < n; i++) { const a = rnd(6.28), e = rnd(-.4, 1), s = speed * rnd(.35, 1); spark(p, { ...o, color: Array.isArray(o.color) ? pick(o.color) : o.color, size: o.size * rnd(.6, 1.3), life: o.life * rnd(.6, 1.2), vx: Math.cos(a) * s * (1 - e * .4), vz: Math.sin(a) * s * (1 - e * .4), vy: s * (e * .8 + .25), spin: rnd(-7, 7) }); } }
const dust = (p, n = 6, k = 1) => burst(V(p.x, .04, p.z), n, .7 * k, { color: ['#ecdcb8', '#dfca9c', '#f4e8cc'], size: .22 * k, grow: .5 * k, life: .65, drag: 3.2, alpha: .6, g: -.25 });
function blow(p, color, heavy) { // the moment of contact: a star, chips, a ring
  spark(p, { pic: STAR, color: '#fffbe6', size: heavy ? .62 : .42, grow: 1.4, life: .13, floor: false }); spark(p, { pic: STAR, color, size: heavy ? .85 : .58, grow: 1.2, life: .17, alpha: .8, floor: false }); spark(p, { pic: RING, color: '#fff4d2', size: .2, grow: heavy ? 4.2 : 2.8, life: .24, alpha: .8, floor: false });
  burst(p, heavy ? 16 : 10, 2.3, { pic: STAR, color: ['#fff3c4', color, '#ffb84d'], size: .075, life: .42, g: 5, drag: 1.4 }); burst(p, 4, .7, { color: '#efe2c4', size: .16, grow: .5, life: .4, drag: 3, alpha: .5 }); }
function runSparks(dt) {
  for (let i = 0; i < MAX; i++) { const q = P.list[i], j = i * 3, k = i * 4; if (q.life <= 0) { P.dat[k + 1] = 0; P.dat[k] = 0; P.pos[j + 1] = -9; continue; }
    q.life -= dt; const d = Math.exp(-q.drag * dt); q.vx *= d; q.vy = q.vy * d - q.g * dt; q.vz *= d; q.x += q.vx * dt; q.y += q.vy * dt; q.z += q.vz * dt; if (q.floor && q.y < .02) { q.y = .02; q.vy *= -.3; } q.turn += q.spin * dt; q.size += q.grow * dt;
    if (q.orbit) { const o = q.orbit; o.a += o.w * dt; o.r += o.dr * dt; q.x = o.p.x + Math.cos(o.a) * o.r; q.z = o.p.z + Math.sin(o.a) * o.r; }
    P.pos[j] = q.x; P.pos[j + 1] = q.y; P.pos[j + 2] = q.z; P.dat[k] = q.size; P.dat[k + 1] = q.alpha * Math.min(1, q.life / q.max * 2.2); P.dat[k + 2] = q.turn; P.dat[k + 3] = q.pic; P.col[j] = q.r; P.col[j + 1] = q.gr; P.col[j + 2] = q.b; }
  for (const k in pg.attributes) pg.attributes[k].needsUpdate = true; }
// cracks and rings that lie on the ground
const crackArt = paper(256, 256, g => { g.translate(128, 128); g.strokeStyle = '#4a3226'; g.lineCap = 'round'; for (let i = 0; i < 11; i++) { let a = i / 11 * 6.28 + sr(.3), r = 10; g.beginPath(); g.moveTo(Math.cos(a) * r, Math.sin(a) * r); while (r < 118) { r += sr(12, 26); a += sr(-.22, .22); g.lineWidth = Math.max(1, 8 - r / 17); g.lineTo(Math.cos(a) * r, Math.sin(a) * r); } g.stroke(); } const f = g.createRadialGradient(0, 0, 0, 0, 0, 90); f.addColorStop(0, '#4a3226aa'); f.addColorStop(1, '#4a322600'); g.fillStyle = f; g.fillRect(-128, -128, 256, 256); });
const ringArt = paper(256, 256, g => { g.translate(128, 128); const f = g.createRadialGradient(0, 0, 70, 0, 0, 124); f.addColorStop(0, '#fff0'); f.addColorStop(.7, '#fffc'); f.addColorStop(.86, '#fff'); f.addColorStop(1, '#fff0'); g.fillStyle = f; g.beginPath(); g.arc(0, 0, 126, 0, 7); g.fill(); });
const marks = []; function mark(p, art, size, grow, life, color = '#fff', up = false) { let m = marks.find(q => q.life <= 0); if (!m) { m = { o: new T.Mesh(new T.PlaneGeometry(1, 1), new T.MeshBasicMaterial({ transparent: true, depthWrite: false, side: T.DoubleSide, polygonOffset: true, polygonOffsetFactor: -2 })), life: 0 }; scene.add(m.o); marks.push(m); } m.o.material.map = art; m.o.material.color.set(color); m.o.material.needsUpdate = true; Object.assign(m, { life, max: life, size, grow, up }); m.o.visible = true; m.o.position.set(p.x, up ? p.y : .012, p.z); m.o.rotation.set(-Math.PI / 2, 0, up ? 0 : rnd(6)); }
function runMarks(dt) { for (const m of marks) { if (m.life <= 0) continue; m.life -= dt; m.size += m.grow * dt; m.o.scale.setScalar(m.size); m.o.material.opacity = Math.min(1, m.life / m.max * 1.8) * .9; if (m.up) m.o.quaternion.copy(camera.quaternion); m.o.visible = m.life > 0; } }
const bow = (p, q, c, k) => { const m = p.clone().lerp(q, k), r = p.distanceTo(c) * (1 - k) + q.distanceTo(c) * k; return m.sub(c).setLength(r).add(c); }; // between two places, on the arc round c
// the sweep a weapon leaves in the air
class Sweep { constructor(color) { this.n = 30; this.p = []; const g = new T.BufferGeometry(); this.pos = new Float32Array(this.n * 6); this.al = new Float32Array(this.n * 2); g.setAttribute('position', new T.BufferAttribute(this.pos, 3)); g.setAttribute('al', new T.BufferAttribute(this.al, 1)); const ix = []; for (let i = 0; i < this.n - 1; i++) ix.push(i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2); g.setIndex(ix);
    this.o = new T.Mesh(g, new T.ShaderMaterial({ transparent: true, depthWrite: false, side: T.DoubleSide, uniforms: { c: { value: new T.Color(color).convertLinearToSRGB() } }, vertexShader: 'attribute float al; varying float a; void main(){ a = al; gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.); }', fragmentShader: 'uniform vec3 c; varying float a; void main(){ if (a < .01) discard; gl_FragColor = vec4(mix(c, vec3(1.), a * .6), a * .85); }' })); this.o.frustumCulled = false; scene.add(this.o); }
  add(a, b, on, dt) { for (const q of this.p) q.t -= dt; this.p = this.p.filter(q => q.t > 0); if (on) { const l = this.p[0]; if (l && l.t > .08) for (const k of [.33, .67]) this.p.unshift({ a: l.a.clone().lerp(a, k), b: bow(l.b, b, a, k), t: .15 }); this.p.unshift({ a: a.clone(), b: b.clone(), t: .16 }); } if (this.p.length > this.n) this.p.length = this.n; for (let i = 0; i < this.n; i++) { const q = this.p[Math.min(i, this.p.length - 1)]; if (!q) { this.al[i * 2] = this.al[i * 2 + 1] = 0; continue; } q.a.toArray(this.pos, i * 6); q.b.toArray(this.pos, i * 6 + 3); const f = i >= this.p.length ? 0 : q.t / .16; this.al[i * 2] = f * .05; this.al[i * 2 + 1] = f; } this.o.visible = this.p.length > 1; this.o.geometry.attributes.position.needsUpdate = this.o.geometry.attributes.al.needsUpdate = true; } }
// bats: two wings each
const BATS = 24, wing = new T.BufferGeometry(); wing.setAttribute('position', new T.BufferAttribute(new Float32Array([0, 0, .05, 0, 0, -.06, .07, .01, .06, .06, 0, -.025, .115, 0, -.07, .14, .01, .045, .13, 0, -.015, .2, 0, -.04]), 3)); wing.setIndex([0, 2, 1, 0, 3, 2, 3, 4, 2, 3, 5, 4, 5, 6, 4, 5, 7, 6]);
const batM = new T.MeshBasicMaterial({ color: '#43263a', side: T.DoubleSide }), body = new T.SphereGeometry(.03, 7, 5).scale(.8, .8, 1.5), bats = [new T.InstancedMesh(wing, batM, BATS), new T.InstancedMesh(wing, batM, BATS), new T.InstancedMesh(body, batM, BATS)]; bats.forEach(b => { b.frustumCulled = false; b.visible = false; b.castShadow = true; scene.add(b); }); const flock = Array.from({ length: BATS }, () => ({ a: rnd(6.28), r: rnd(.1, .48), y: rnd(.25, 1.15), w: rnd(4, 8), f: rnd(9), k: rnd(.5, .85) }));
const M1 = new T.Matrix4(), M2 = new T.Matrix4(), Q1 = new T.Quaternion(), E1 = new T.Euler();
function fly(p, face, spread) { flock.forEach((b, i) => { const a = b.a + clock.now * b.w * .5, r = b.r * spread, x = p.x + Math.cos(a) * r, z = p.z + Math.sin(a) * r * .8, y = b.y + Math.sin(clock.now * b.w + b.f) * .08, fl = Math.sin(clock.now * 26 + b.f) * .85; M1.compose(V(x, y, z), Q1.setFromEuler(E1.set(0, face, Math.sin(a) * .3)), V(b.k, b.k, b.k)); bats[2].setMatrixAt(i, M1); bats[0].setMatrixAt(i, M2.makeRotationZ(fl).premultiply(M1)); bats[1].setMatrixAt(i, M2.makeRotationZ(-fl).multiply(new T.Matrix4().makeScale(-1, 1, 1)).premultiply(M1)); }); bats.forEach(b => b.instanceMatrix.needsUpdate = true); }

/* ---------- fighters ---------- */
class Fighter {
  constructor(name, gltf) {
    Object.assign(this, { name, k: KIND[name], moves: MOVES[name], root: gltf.scene, pos: V(), push: V(), face: 0 }); this.mix = new T.AnimationMixer(this.root); this.act = {}; this.root.scale.setScalar(this.k.size); scene.add(this.root);
    for (const c of gltf.animations) { const a = this.act[c.name] = this.mix.clipAction(c); if (!this.moves[c.name].loop) { a.setLoop(T.LoopOnce); a.clampWhenFinished = true; } }
    this.flash = { value: 0 }; this.root.traverse(o => { if (o.isMesh) { const old = o.material; o.castShadow = true; o.receiveShadow = true; o.frustumCulled = false; o.material = new T.MeshLambertMaterial({ map: old.map, side: T.DoubleSide, alphaTest: name === 'ogre' ? .5 : 0, emissive: '#ffffff', emissiveMap: old.map, emissiveIntensity: .16 }); o.material.shadowSide = T.FrontSide; o.material.onBeforeCompile = s => { s.uniforms.flash = this.flash; s.fragmentShader = 'uniform float flash;\n' + s.fragmentShader.replace('#include <opaque_fragment>', 'outgoingLight = mix(outgoingLight, vec3(1., .96, .86), flash);\n#include <opaque_fragment>'); }; this.body = o; } });
    this.bone = n => this.root.getObjectByName(n); this.weapon = this.bone('weapon'); this.foot = this.bone('footR'); this.head = this.bone('head'); this.arrow = this.bone('arrow'); this.sweep = new Sweep(this.k.color);
    this.bar = document.createElement('div'); this.bar.className = 'bar' + (this.k.team ? ' foe' : ''); this.bar.innerHTML = '<i></i>'; $('bars').append(this.bar); }
  play(n, fade = .1, speed = 1) { const a = this.act[n]; if (this.now === a && a.loop === T.LoopRepeat) { a.timeScale = speed; return; } if (this.now && this.now !== a) this.now.fadeOut(fade); a.reset(); a.timeScale = speed; if (this.now) a.fadeIn(this.now === a ? .04 : fade); a.play(); this.now = a; this.clip = n; this.t = 0; this.done = this.moves[n].loop ? Infinity : this.moves[n].len / speed; this.hits = this.moves[n].hit.map(h => h / speed); this.speed = speed; }
  start(x, z, face) { this.pos.set(x, 0, z); this.push.set(0, 0, 0); this.face = this.want = face; this.hp = this.show = this.k.hp; this.dead = false; this.met = false; this.wait = 0; this.bat = false; this.root.visible = true; this.combo = 0; this.guard = 0; this.mix.stopAllAction(); this.now = null; this.play('idle'); this.mix.setTime(rnd(1)); }
  get busy() { return this.t < this.done && this.done < 1e9; }
  tipPos(out = V(), k = 1) { return this.k.tip ? out.set(0, -this.k.tip * k, 0).applyMatrix4(this.weapon.matrixWorld) : out.setFromMatrixPosition(this.foot.matrixWorld); }
  mid() { return V(this.pos.x, .62 * this.k.size, this.pos.z); }
}
const F = {}, shots = []; let mode = 'fight', stage = 'enter', stageT = 0, solo = null;
const foes = f => Object.values(F).filter(o => o.k.team !== f.k.team && !o.dead), dist = (a, b) => Math.hypot(a.pos.x - b.pos.x, a.pos.z - b.pos.z);
function turnBats(f, on) { if (f.bat === on) return; f.bat = on; f.root.visible = !on; if (!on) f.wait = 0; bats.forEach(b => b.visible = on); const p = f.mid(); burst(p, 14, 1.3, { color: ['#3a2336', '#5a2b44', '#7c2f45'], size: .3, grow: .6, life: .5, drag: 3, alpha: .75 }); spark(p, { pic: RING, color: '#d8405a', size: .2, grow: 3, life: .3, floor: false }); }

function strike(f, i) { // the blow of a move lands now
  const t = f.target, kick = f.name === 'elf' && f.clip === 'atk2', heavy = f.name === 'ogre' && f.clip === 'atk2'; if (f.name === 'elf' && !kick) return shoot(f);
  const fwd = V(Math.sin(f.face), 0, Math.cos(f.face)), at = f.tipPos();
  if (heavy) { const g = V(f.pos.x + fwd.x * .95, 0, f.pos.z + fwd.z * .95); mark(g, crackArt, 1.5, .25, 2.6); mark(g, ringArt, .5, 5, .4, '#f3dfb2'); dust(g, 18, 1.7); burst(V(g.x, .05, g.z), 12, 2.6, { color: ['#a88a63', '#8a6e50', '#cbb288'], size: .075, life: .8, g: 6, drag: .4 }); clock.shake = .16; }
  for (const o of mode === 'solo' ? [] : foes(f)) { const d = dist(f, o), a = Math.abs(wrap(Math.atan2(o.pos.x - f.pos.x, o.pos.z - f.pos.z) - f.face)); if (o.bat || d > f.k.reach + (heavy ? .45 : .4) || a > (f.clip === 'atk1' && f.name === 'ogre' ? 1.25 : .8)) continue; if (o !== t && !(f.name === 'ogre')) continue;
    hurt(o, f, f.k.dmg[f.clip === 'atk2' ? 1 : 0], fwd, heavy ? 1.9 : kick ? 2.6 : f.name === 'ogre' ? 1.7 : f.clip === 'atk2' && i === 0 ? 1.4 : 1, heavy); } }
function hurt(o, by, dmg, dir, power, heavy, at) {
  const p = at || o.mid().addScaledVector(dir, -.2).add(V(0, rnd(-.05, .2), 0)), free = !o.busy || o.clip === 'ready';
  if (!heavy && free && Math.random() < o.k.block) {
    if (o.name === 'vampire') { turnBats(o, true); o.batT = rnd(.35, .5); o.wait = 0; o.pos.addScaledVector(dir, .1); return; }
    o.play('block', .05); o.want = Math.atan2(by.pos.x - o.pos.x, by.pos.z - o.pos.z);
    if (o.name === 'elf') { o.push.addScaledVector(dir, 2.6); dust(o.pos, 5); leaves(o, 8); return; }
    const s = V(o.pos.x - dir.x * .42, .74, o.pos.z - dir.z * .42); blow(s, '#bfe6df'); burst(s, 12, 2.6, { pic: STAR, color: ['#fff', '#ffe9a8'], size: .06, life: .35, g: 4 }); o.push.addScaledVector(dir, .9); by.push.addScaledVector(dir, -.7); clock.slow = .05; return; }
  dmg *= rnd(.85, 1.15); o.hp -= dmg; o.flash.value = .34; blow(p, by.k.color, heavy || power > 1.5); o.push.addScaledVector(dir, power * (o.name === 'ogre' ? .55 : 1.15)); clock.slow = heavy ? .11 : power > 1.5 ? .075 : .045; clock.shake = Math.max(clock.shake, heavy ? .16 : power > 1.5 ? .07 : .035); dust(o.pos, 3);
  if (by.name === 'vampire') { by.hp = Math.min(by.k.hp, by.hp + dmg * .3); for (let i = 0; i < 7; i++) { const q = p.clone().add(V(rnd(-.15, .15), rnd(-.15, .15), rnd(-.15, .15))), v = by.mid().sub(q).multiplyScalar(1.9); spark(q, { color: '#e0334d', size: rnd(.05, .1), life: .5, vx: v.x, vy: v.y, vz: v.z, drag: 0, floor: false }); } }
  if (o.hp <= 0) { o.dead = true; o.play('fall', .06); o.push.addScaledVector(dir, 1.2); clock.slow = .16; if (o.bat) turnBats(o, false); return; }
  const steady = o.name === 'ogre' && o.busy && o.clip.startsWith('atk'); if (!steady && !(o.busy && o.clip === 'hit' && o.t < .12)) { o.play('hit', .05, heavy ? .85 : 1.15); o.met = true; o.wait = rnd(0, .15); } }
function shoot(f) { const from = V().setFromMatrixPosition(f.weapon.matrixWorld), t = f.target && !f.target.dead ? f.target : null, to = t ? t.mid().add(V(0, .12, 0)) : from.clone().add(V(Math.sin(f.face) * 5, -.2, Math.cos(f.face) * 5)); if (!shoot.g) { shoot.g = new T.CylinderGeometry(.007, .007, .36, 5).rotateX(Math.PI / 2); shoot.m = new T.MeshBasicMaterial({ color: '#fff3c0' }); } const o = new T.Mesh(shoot.g, shoot.m), d = to.sub(from).normalize(); o.position.copy(from); o.lookAt(from.clone().add(d)); scene.add(o); shots.push({ o, d, t, by: f, life: 1.1 }); spark(from, { pic: RING, color: '#e6ffc0', size: .08, grow: 2.4, life: .2, floor: false }); burst(from, 6, .9, { pic: LEAF, color: ['#8fbf58', '#c8e08a'], size: .08, life: .5, drag: 2, g: .6 }); }
function runShots(dt) { for (let i = shots.length; i--;) { const s = shots[i]; s.life -= dt; const step = 8.5 * dt; s.o.position.addScaledVector(s.d, step); spark(s.o.position, { color: pick(['#f2ffd0', '#cdf59a']), size: .07, life: .22, alpha: .7, floor: false }); if (Math.random() < .35) spark(s.o.position, { pic: LEAF, color: '#a5cc66', size: .06, life: .5, vy: -.2, vx: rnd(-.3, .3), spin: 5 });
    let hit = false; if (mode === 'fight') for (const o of foes(s.by)) if (!o.bat && Math.hypot(o.pos.x - s.o.position.x, o.pos.z - s.o.position.z) < .22) { hurt(o, s.by, s.by.k.dmg[0], V(s.d.x, 0, s.d.z).normalize(), .8, false, s.o.position.clone()); hit = true; break; } if (hit || s.life <= 0) { scene.remove(s.o); shots.splice(i, 1); } } }
function leaves(f, n) { for (let i = 0; i < n; i++) spark(V(0, rnd(.05, .3), 0), { pic: LEAF, color: pick(['#8fbf58', '#c8e08a', '#e3c65c']), size: rnd(.07, .12), life: rnd(.8, 1.3), vy: rnd(.4, .9), drag: .3, spin: rnd(-6, 6), orbit: { p: f.pos, a: rnd(6.28), r: rnd(.25, .45), w: rnd(5, 8), dr: rnd(0, .12) } }); }
function ready(f) { f.met = true; f.play('ready', .12, f.name === 'ogre' ? 1.05 : 1.15); f.cue = {}; }
function readyFx(f) { // what goes with each greeting, in time with it
  const c = f.cue || {}, at = (k, t) => !c[k] && f.t > t && (c[k] = true); f.cue = c;
  if (f.name === 'human') f.hits.forEach((h, i) => { if (at('h' + i, h)) { const p = f.tipPos(); spark(p, { pic: STAR, color: '#fff3c4', size: .45, grow: 1, life: .14, floor: false }); spark(p, { pic: RING, color: '#ffe3a0', size: .12, grow: 3, life: .3, floor: false }); burst(p, 9, 2, { pic: STAR, color: ['#fff3c4', '#ffb84d'], size: .06, life: .4, g: 5 }); clock.shake = Math.max(clock.shake, .02); } });
  if (f.name === 'ogre' && f.t > f.hits[0] && f.t < f.hits[0] + .6) { c.r = (c.r || 0) - clock.dt; if (c.r <= 0) { c.r = .13; const p = V().setFromMatrixPosition(f.head.matrixWorld); p.x += Math.sin(f.face) * .15; p.z += Math.cos(f.face) * .15; p.y += .08; mark(p, ringArt, .15, 3.4, .36, '#fff0c8', true); clock.shake = Math.max(clock.shake, .045); dust(f.pos, 3, 1.1); } }
  if (f.name === 'elf') { if (at('a', .05)) leaves(f, 16); if (at('b', .45)) leaves(f, 12); if (f.t > .85 && f.arrow) { const p = V(0, -.2, 0).applyMatrix4(f.arrow.matrixWorld); if (Math.random() < .5) spark(p, { pic: STAR, color: '#f4ffd0', size: rnd(.1, .2), life: .16, floor: false }); } }
  if (f.name === 'vampire' && at('v', f.hits[0])) { const p = f.mid(); burst(p, 12, 1.6, { color: ['#7c2f45', '#3a2336'], size: .2, grow: .5, life: .5, drag: 3, alpha: .7 }); mark(f.pos, ringArt, .4, 3, .4, '#d8405a'); } }
const wrap = a => Math.atan2(Math.sin(a), Math.cos(a));

function think(f, dt) {
  if (f.dead) return; let t = f.target; if (!t || t.dead || (f.retarget = (f.retarget || 0) - dt) < 0) { t = f.target = foes(f).sort((a, b) => dist(f, a) - dist(f, b))[0]; f.retarget = rnd(1.2, 2.2); } if (!t) { if (!f.busy) f.play('idle', .2); return; }
  const dx = t.pos.x - f.pos.x, dz = t.pos.z - f.pos.z, d = Math.hypot(dx, dz), aim = Math.atan2(dx, dz);
  if (f.bat) { f.batT -= dt; f.want = aim; const goal = f.batGoal, gx = goal ? goal.x - f.pos.x : -dx, gz = goal ? goal.z - f.pos.z : -dz, g = Math.hypot(gx, gz) || 1, side = Math.sin(clock.now * 3) * .5; if (g > .12) { f.pos.x += (gx / g + gz / g * side) * 2.1 * dt; f.pos.z += (gz / g - gx / g * side) * 2.1 * dt; } if (f.batT <= 0 || (goal && g < .15)) { turnBats(f, false); f.face = aim; f.batGoal = null; if (!f.met && stage === 'enter') ready(f); else if (d < 1.3) { f.play('atk' + (Math.random() < .5 ? 1 : 2), .03, 1.1); } else f.play('idle', .02); } return; }
  if (f.busy) { if (f.clip.startsWith('atk') && f.t < (f.hits[0] || 0) * .8) { f.want = aim; if (f.name !== 'elf' && d > f.k.reach * .85) { f.pos.x += dx / d * dt * 1.5; f.pos.z += dz / d * dt * 1.5; } } return; }
  f.want = aim; f.wait -= dt; const near = f.name === 'elf' ? .8 : f.k.reach;
  if (f.name === 'elf') { if (d < near) return f.play('atk2', .08, 1.1); if (f.wait <= 0 && d < f.k.reach) { f.play('atk1', .1, 1.12); f.wait = rnd(...f.k.rest); return; } if (d < 1.7 && Math.hypot(f.pos.x, f.pos.z) < 1.6) return step(f, -dx / d, -dz / d, dt, -1); if (d > f.k.reach) return step(f, dx / d, dz / d, dt, 1); return step(f, -dz / d * f.side(), dx / d * f.side(), dt, .7); }
  if (f.name === 'vampire' && d > 1.7) { const a = aim + rnd(-1, 1) * .9 + Math.PI; f.batGoal = V(t.pos.x + Math.sin(a) * .85, 0, t.pos.z + Math.cos(a) * .85); f.batT = 1.6; turnBats(f, true); return; }
  if (d > near) return step(f, dx / d, dz / d, dt, 1);
  if (f.wait <= 0) { f.combo++; const n = f.name === 'ogre' ? (f.combo % 2 ? 1 : 2) : Math.random() < .55 ? 1 : 2; f.play('atk' + n, .09, f.name === 'ogre' ? 1.05 : 1.15); f.wait = rnd(...f.k.rest); return; }
  step(f, -dz / d * f.side(), dx / d * f.side(), dt, .5); } // circles while it waits
Fighter.prototype.side = function () { if ((this.sideT = (this.sideT || 0) - clock.dt) < 0) { this.sideT = rnd(.8, 1.8); this.sideV = Math.random() < .5 ? -1 : 1; } const out = Math.hypot(this.pos.x, this.pos.z) > 1.4; return out && !this.turned ? (this.turned = true, this.sideV *= -1) : (out || (this.turned = false), this.sideV); };
function step(f, x, z, dt, k) { const v = f.k.speed * Math.abs(k); f.pos.x += x * v * dt; f.pos.z += z * v * dt; f.play('walk', .16, k < 0 ? -1 : Math.max(.6, k)); if (f.name === 'ogre') { f.stepT = (f.stepT || 0) - dt; if (f.stepT < 0) { f.stepT = .53; dust(f.pos, 4, 1); clock.shake = Math.max(clock.shake, .012); } } if (f.name === 'elf' && Math.random() < dt * 9) spark(V(f.pos.x, .05, f.pos.z), { pic: LEAF, color: pick(['#8fbf58', '#c8e08a']), size: .08, life: .9, vy: rnd(.3, .7), vx: rnd(-.4, .4), vz: rnd(-.4, .4), drag: 1, spin: 6 }); }

function begin() { stage = 'enter'; stageT = 0; for (const n in F) { const f = F[n], [x, z] = HOME[n]; f.start(x * 1.62, z * 1.4, x < 0 ? Math.PI / 2 : -Math.PI / 2); f.target = null; f.cue = null; f.wait = 0; } turnBats(F.vampire, true); F.vampire.batGoal = V(HOME.vampire[0], 0, HOME.vampire[1]); F.vampire.batT = 3; if (held < 1) for (let i = 0; i < 3; i++) aim(0, true); }
function direct(dt) {
  stageT += dt; const all = Object.values(F);
  if (stage === 'enter') { for (const f of all) { const [x, z] = HOME[f.name], dx = x - f.pos.x, dz = z - f.pos.z, d = Math.hypot(dx, dz); if (f.bat || f.clip === 'hit') { think(f, dt); continue; } f.target = foes(f)[0]; if (d > .06 && !f.met) { step(f, dx / d, dz / d, dt, 1.15); f.want = Math.atan2(dx, dz); } else if (!f.met) { const t = foes(f).sort((a, b) => dist(f, a) - dist(f, b))[0]; f.want = Math.atan2(t.pos.x - f.pos.x, t.pos.z - f.pos.z); ready(f); } } if (all.every(f => f.met && !f.busy) || stageT > 5) { stage = 'fight'; stageT = 0; } }
  else if (stage === 'fight') { for (const f of all) think(f, dt); if ([0, 1].some(k => all.every(f => f.k.team !== k || f.dead))) { stage = 'end'; stageT = 0; } }
  else { for (const f of all) if (!f.dead && !f.bat && !f.busy) { if (!f.cheer && stageT > .5) { f.cheer = true; ready(f); f.want = Math.atan2(camera.position.x - f.pos.x, camera.position.z - f.pos.z); } else f.play('idle', .2); } else if (f.bat) turnBats(f, false); if (stageT > 4.2) { all.forEach(f => f.cheer = false); begin(); } } }

const A = V(), Bv = V();
function update(dt) {
  clock.dt = dt; clock.now += dt; wind.value += dt; const all = Object.values(F);
  if (mode === 'fight') direct(dt); else if (solo) { if (!solo.busy && (solo.wait -= dt) < 0) solo.play('idle', .2); }
  for (const f of all) {
    f.t += dt; const before = f.t - dt; if (f.clip.startsWith('atk')) f.hits.forEach((h, i) => { if (before < h && f.t >= h) strike(f, i); }); if (f.clip === 'ready' && f.busy) readyFx(f);
    f.pos.addScaledVector(f.push, dt); f.push.multiplyScalar(Math.exp(-6.5 * dt)); const out = Math.hypot(f.pos.x, f.pos.z); if (mode === 'fight' && stage !== 'enter' && out > 1.75) f.pos.multiplyScalar(1.75 / out);
    if (!f.dead) for (const o of all) if (o !== f && !o.dead && !f.bat && !o.bat && f.root.visible && o.root.visible) { const dx = f.pos.x - o.pos.x, dz = f.pos.z - o.pos.z, d = Math.hypot(dx, dz) || .01, gap = .62; if (d < gap) { const k = (gap - d) * .5 * (f.name === 'ogre' ? .6 : 1); f.pos.x += dx / d * k; f.pos.z += dz / d * k; } }
    if (!f.dead) f.face += wrap(f.want - f.face) * (1 - Math.exp(-11 * dt)); f.root.position.copy(f.pos); f.root.rotation.y = f.face; f.mix.update(dt);  if (f.root.visible) f.root.updateMatrixWorld(true);
    if (f.clip === 'fall' && before < .72 && f.t >= .72) { dust(f.pos, 14, 1.4); clock.shake = Math.max(clock.shake, f.name === 'ogre' ? .1 : .05); }
    const w = f.moves[f.clip], on = f.clip.startsWith('atk') && !(f.name === 'elf' && f.clip === 'atk1') && f.hits.some(h => f.t > h - .13 && f.t < h + .1); f.sweep.add(f.tipPos(A, .35), f.tipPos(Bv), on && f.root.visible, dt); if (!f.k.tip && on) f.sweep.p[0]?.a.y > 0 && (f.sweep.p[0].a.y -= .12);
    if (f.bat) fly(f.pos, f.want, 1); }
  runShots(dt); runSparks(dt); runMarks(dt); }

/* ---------- camera, buttons, frame ---------- */
const look = V(0, .5, 0); let orbit = .32, held = 0; view.addEventListener('start', () => held = 1e9); view.addEventListener('end', () => held = 2.5);
function aim(dt, snap) { const yaw0 = Math.atan2(camera.position.x - view.target.x, camera.position.z - view.target.z), all = Object.values(F).filter(f => mode === 'solo' ? f === solo : !f.dead || stage === 'end'), goal = V(); { const c = Math.cos(yaw0), n = Math.sin(yaw0), a = [9, -9, 9, -9]; for (const f of all) { const s = f.pos.x * c - f.pos.z * n, d = f.pos.x * n + f.pos.z * c; a[0] = Math.min(a[0], s); a[1] = Math.max(a[1], s); a[2] = Math.min(a[2], d); a[3] = Math.max(a[3], d); } const s = (a[0] + a[1]) / 2, d = (a[2] + a[3]) / 2; if (all.length) goal.set(s * c + d * n, 0, d * c - s * n); } goal.y = mode === 'solo' ? .5 : .42; const k = snap ? 1 : 1 - Math.exp(-2.2 * dt), off = camera.position.clone().sub(view.target); look.lerp(goal, k); held -= dt; view.target.copy(look);
  if (held < 0) { const tall = camera.aspect < .8; orbit += dt * .05; const yaw = mode === 'solo' ? .55 : (tall ? -1.08 : -.25) + Math.sin(orbit) * .24, el = mode === 'solo' ? .22 : tall ? .5 : .36, hw = Math.tan(camera.fov * Math.PI / 360) * camera.aspect, hv = Math.tan(camera.fov * Math.PI / 360) * .8; let r = mode === 'solo' ? (tall ? 4.9 : 3.4) : tall ? 5.6 : 4.2;
    if (mode !== 'solo') for (const f of all) { const dx = f.pos.x - goal.x, dz = f.pos.z - goal.z, side = Math.abs(dx * Math.cos(yaw) - dz * Math.sin(yaw)), deep = dx * Math.sin(yaw) + dz * Math.cos(yaw); r = Math.max(r, (side + .5) / hw + deep * Math.cos(el), (Math.abs(deep) * Math.sin(el) + .75) / hv + deep * Math.cos(el)); } r = Math.min(r, 10.5);
    const to = V(Math.sin(yaw) * Math.cos(el), Math.sin(el), Math.cos(yaw) * Math.cos(el)).multiplyScalar(r); off.lerp(to, snap ? 1 : 1 - Math.exp(-1.6 * dt)); } camera.position.copy(view.target).add(off); view.update(dt); nearby.value = off.length() - .6;
  if (clock.shake > .002) { camera.position.x += rnd(-1, 1) * clock.shake; camera.position.y += rnd(-1, 1) * clock.shake; clock.shake *= Math.exp(-9 * dt); } }
function bars() { const w = innerWidth, h = innerHeight; for (const n in F) { const f = F[n], p = A.copy(f.pos).setY(1.32 * f.k.size).project(camera), on = mode === 'fight' && !f.dead && p.z < 1; f.bar.style.display = on ? '' : 'none'; if (!on) continue; f.show += (Math.max(0, f.hp) - f.show) * .2; f.bar.style.transform = `translate(${(p.x * .5 + .5) * w}px,${(.5 - p.y * .5) * h}px)`; f.bar.firstChild.style.transform = `scaleX(${f.show / f.k.hp})`; } }
function size() { const w = innerWidth, h = innerHeight; renderer.setSize(w, h, false); camera.aspect = w / h; camera.setViewOffset(w, h, 0, h * .035, w, h); camera.updateProjectionMatrix(); pm.uniforms.high.value = h * renderer.getPixelRatio() / (2 * Math.tan(camera.fov * Math.PI / 360)); } addEventListener('resize', size);
const LABEL = { ready: '준비', atk1: '공격 1', atk2: '공격 2', block: '막기', hit: '맞기', fall: '쓰러지기', walk: '걷기' };
function show(n) { mode = n ? 'solo' : 'fight'; solo = F[n] || null; for (const b of $('who').children) b.setAttribute('aria-pressed', (b.dataset.n || '') === (n || '')); $('moves').replaceChildren(); shots.splice(0).forEach(s => scene.remove(s.o)); if (F.vampire.bat) turnBats(F.vampire, false); held = 0;
  if (!n) { for (const k in F) F[k].root.visible = true; begin(); return; } for (const k in F) { F[k].start(0, 0, 0); F[k].root.visible = k === n; }
  for (const m in LABEL) if (m in solo.moves) { const b = document.createElement('button'); b.textContent = m === 'block' && n === 'elf' ? '피하기' : LABEL[m]; b.onclick = () => act(m); $('moves').append(b); } if (n === 'vampire') { const b = document.createElement('button'); b.textContent = '박쥐 변신'; b.onclick = () => { turnBats(solo, true); setTimeout(() => { if (solo === F.vampire && solo.bat) { turnBats(solo, false); act('ready'); } }, 1300); }; $('moves').append(b); } act('ready'); }
function act(m) { if (!solo) return; if (solo.bat) turnBats(solo, false); solo.cue = {}; solo.play(m, .1); solo.wait = m === 'fall' ? 1.4 : 0; }
for (const [n, t] of [['', '전투 보기'], ...Object.entries(NAMES)]) { const b = document.createElement('button'); b.textContent = t; b.dataset.n = n; b.onclick = () => show(n); $('who').append(b); }
let last = 0; function frame(ms) { requestAnimationFrame(frame); const dt = Math.min(.05, (ms - last) / 1000 || 0); last = ms; tick(dt); }
function tick(dt) { let k = dt; for (const n in F) F[n].flash.value *= Math.exp(-15 * dt); if (clock.slow > 0) { clock.slow -= dt; k = dt * .08; } update(k); aim(dt); bars(); if (!window.duel?.dry) renderer.render(scene, camera); }
const load = new GLTFLoader(); Promise.all(Object.keys(KIND).map(async n => { F[n] = new Fighter(n, await load.loadAsync(`./${n}.glb`)); })).then(() => { $('note').remove(); size(); show(''); aim(0, true); window.duel = { F, tick, show, act, clock, info: renderer.info, get stage() { return stage; }, camera }; if (!location.hash.includes('still')) requestAnimationFrame(frame); }).catch(e => { $('note').textContent = '불러오지 못했어요. 새로고침해 주세요.'; console.error(e); });
