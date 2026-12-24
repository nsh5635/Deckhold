// The knight as he moves now beside a wooden figure with the pack's own moves, to choose from before anything is made.
import * as T from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
const $ = id => document.getElementById(id), V = (x = 0, y = 0, z = 0) => new T.Vector3(x, y, z);
// name on the button, the knight's clip now, the pack's clips: [clip, from, to, what to look at]
const MOVES = [
  ['서 있기', 'idle', [['Idle_Shield_Loop', 0, 0, '방패를 앞에 세우고 무릎을 낮춘 자세'], ['Sword_Idle', 0, 0, '몸을 옆으로 틀고 무기를 든 자세']]],
  ['걷기', 'walk', [['Walk_Fwd_Loop', 0, 0, '보통 걸음'], ['Walk_Formal_Loop', 0, 0, '가슴을 편 반듯한 걸음']]],
  ['내려치기', 'atk1', [['Sword_Attack', 0, 1.3, '한 발 나가며 비스듬히 크게 내려침'], ['Sword_Heavy_D', .2, 2.1, '머리 위로 넘겨 세로로 내려찍음']]],
  ['연속 공격', 'atk2', [['Sword_Regular_Combo', 0, 0, '여러 번 이어 휘두르다 한 바퀴 돎'], ['Sword_Heavy_Combo', 0, 0, '크게 돌며 여러 번 휘두르고 내려찍음']]],
  ['방패 공격', 'ready', [['Shield_OneShot', 0, 0, '방패를 바깥으로 후려침'], ['Shield_Dash', 0, 0, '방패를 앞세워 밀고 들어감']]],
  ['막기', 'block', [['Sword_Block', 0, 0, '무기를 들어 막음'], ['Idle_Shield_Break', 0, 0, '방패로 막다가 자세가 무너짐']]],
  ['맞기', 'hit', [['Hit_Chest', 0, 0, '가슴을 맞고 짧게 움찔함'], ['Hit_Head', 0, 0, '머리를 맞고 고개가 돌아감'], ['Hit_Knockback', 0, 0, '세게 맞고 뒤로 나가떨어짐']]],
  ['쓰러지기', 'fall', [['Death01', 0, 0, '힘이 풀리며 쓰러짐 (묶음에 하나뿐)']]],
];
const LOOP = ['idle', 'walk'];
const renderer = new T.WebGLRenderer({ canvas: $('c'), antialias: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2)); renderer.shadowMap.enabled = true; renderer.toneMapping = T.ACESFilmicToneMapping;
const scene = new T.Scene(), camera = new T.PerspectiveCamera(30, 1, .1, 60); scene.background = new T.Color('#43294a');
{ const p = new T.PMREMGenerator(renderer); scene.environment = p.fromScene(new RoomEnvironment(), .04).texture; p.dispose(); }
scene.environmentIntensity = .7;
const lamp = new T.DirectionalLight('#ffe3b8', 2.6); lamp.position.set(-3, 6, 4); lamp.castShadow = true; lamp.shadow.mapSize.set(1024, 1024); lamp.shadow.normalBias = .02;
Object.assign(lamp.shadow.camera, { left: -3, right: 3, top: 3, bottom: -3 }); scene.add(lamp);
const floor = new T.Mesh(new T.CircleGeometry(30, 48), new T.MeshStandardMaterial({ color: '#5d3b62', roughness: 1 })); floor.rotation.x = -Math.PI / 2; floor.receiveShadow = true; scene.add(floor);

const men = [];
function man(root, x) {
  const box = new T.Box3().setFromObject(root), hold = new T.Group(), turn = new T.Group();
  root.scale.multiplyScalar(1.8 / (box.max.y - box.min.y)); hold.position.x = x; turn.add(root); hold.add(turn); scene.add(hold);
  root.traverse(o => { if (o.isMesh) { o.castShadow = true; o.frustumCulled = false; } });
  const m = { root, turn, hold, mix: new T.AnimationMixer(root), clips: {}, act: null, from: 0, to: 1, t: 0 }; men.push(m); return m;
}
const steel = new T.MeshStandardMaterial({ color: '#c9ccd2', metalness: .9, roughness: .35 }), wood = new T.MeshStandardMaterial({ color: '#7a4a2a', roughness: .8 }), blue = new T.MeshStandardMaterial({ color: '#1f7f86', roughness: .6 });
function mace() {
  const g = new T.Group(), rod = new T.Mesh(new T.CylinderGeometry(.016, .018, .62, 10), wood), ball = new T.Mesh(new T.IcosahedronGeometry(.075, 1), steel); rod.position.y = .2; ball.position.y = .54; g.add(rod, ball);
  for (const [x, y, z] of [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, 0, 1], [0, 0, -1], [.6, .6, .5], [-.6, .6, .5], [.6, .6, -.5], [-.6, .6, -.5]]) { const s = new T.Mesh(new T.ConeGeometry(.018, .06, 6), steel), d = V(x, y, z).normalize(); s.position.copy(d).multiplyScalar(.095).add(ball.position); s.quaternion.setFromUnitVectors(V(0, 1, 0), d); g.add(s); }
  return g;
}
function shield() { // faces +z, its point down
  const s = new T.Shape(); s.moveTo(-.24, .3); s.lineTo(.24, .3); s.quadraticCurveTo(.26, -.12, 0, -.42); s.quadraticCurveTo(-.26, -.12, -.24, .3);
  const g = new T.Group(), rim = new T.Mesh(new T.ExtrudeGeometry(s, { depth: .02, bevelSize: .015, bevelThickness: .01, bevelSegments: 2 }), steel), face = new T.Mesh(new T.ShapeGeometry(s), blue); face.scale.setScalar(.88); face.position.z = .034; g.add(rim, face); return g;
}
// puts a thing in a bone: `up` and `out` are directions of the bone's own space
function fix(bone, thing, at, up, out) {
  const y = up.clone().normalize(), z = out.clone().addScaledVector(y, -out.dot(y)).normalize(), x = y.clone().cross(z), s = 1 / bone.getWorldScale(V()).x;
  thing.quaternion.setFromRotationMatrix(new T.Matrix4().makeBasis(x, y, z)); thing.position.copy(at); thing.scale.setScalar(s); bone.add(thing);
  thing.traverse(o => { if (o.isMesh) o.castShadow = true; });
}
function arm(root) {
  const b = n => root.getObjectByName(n), hand = b('hand_r'), i = b('index_01_r').position, p = b('pinky_01_r').position, mid = i.clone().add(p).multiplyScalar(.5);
  const way = i.clone().sub(p).normalize().addScaledVector(mid.clone().normalize(), .25);
  fix(hand, mace(), mid.clone().multiplyScalar(1.15), way, mid);
  const l = b('hand_l'), li = b('index_01_l').position, lp = b('pinky_01_l').position, lm = li.clone().add(lp).multiplyScalar(.5), thumb = li.clone().sub(lp), back = lm.clone().cross(thumb).normalize().multiplyScalar(SIDE);
  fix(l, shield(), lm.clone().multiplyScalar(-.3).addScaledVector(back, .06 / l.getWorldScale(V()).x), thumb, back);
}
const SIDE = -1;
function play(m, clip, from, to) { m.mix.stopAllAction(); m.act = m.mix.clipAction(m.clips[clip]); m.act.play(); m.from = from; m.to = to || m.clips[clip].duration; m.t = 0; }

let move = 0, pick = 0, slow = false, spin = .5;
function show() {
  const [name, now, list] = MOVES[move], [clip, from, to, note] = list[pick];
  play(men[0], now, 0, 0); play(men[1], clip, from, to);
  $('note').textContent = `${name} ${pick + 1}번: ${note}`; $('tag1').textContent = `후보 ${pick + 1}번`;
  $('picks').innerHTML = list.map((_, i) => `<button id="pick-${i}" aria-pressed="${i === pick}">${i + 1}번</button>`).join('') + `<button id="slow" aria-pressed="${slow}">느리게</button>`;
  $('moves').innerHTML = MOVES.map((m, i) => `<button id="move-${i}" aria-pressed="${i === move}">${m[0]}</button>`).join('');
}
$('dock').addEventListener('click', e => {
  const b = e.target.closest('button'); if (!b) return; const [kind, n] = b.id.split('-');
  if (kind === 'slow') slow = !slow; else if (kind === 'pick') pick = +n; else { move = +n; pick = 0; }
  if (kind === 'slow') b.setAttribute('aria-pressed', slow); else { show(); $(b.id)?.focus({ preventScroll: true }); }
});
let grab = null; const c = $('c');
c.addEventListener('pointerdown', e => { grab = e.clientX; c.setPointerCapture(e.pointerId); });
c.addEventListener('pointermove', e => { if (grab !== null) { spin += (e.clientX - grab) * .011; grab = e.clientX; } });
for (const k of ['pointerup', 'pointercancel']) c.addEventListener(k, () => grab = null);

function size() {
  const w = innerWidth, h = innerHeight, dock = $('dock').offsetHeight; renderer.setSize(w, h, false); camera.aspect = w / h;
  const half = Math.tan(camera.fov * Math.PI / 360), free = (h - dock) / h, d = Math.max(2.75 / (2 * half * free), 3.3 / (2 * half * camera.aspect));
  camera.position.set(0, 1.5, d); camera.lookAt(0, .95, 0); camera.setViewOffset(w, h, 0, dock / 2, w, h); camera.updateProjectionMatrix(); camera.updateMatrixWorld();
}
function tick(dt) {
  for (const m of men) { if (!m.act) continue; m.t += dt * (slow ? .3 : 1); const long = m.to - m.from, loop = LOOP.includes(MOVES[move][1]); if (m.t > long + (loop ? 0 : .6)) m.t = loop ? m.t % long : 0;
    m.act.time = m.from + Math.min(m.t, long - 1e-4); m.mix.update(0); m.turn.rotation.y = spin; }
  men.forEach((m, i) => { const p = V(m.hold.position.x, 2.12, 0).project(camera), t = $('tag' + i); t.style.transform = `translate(${(p.x + 1) / 2 * innerWidth}px,${(1 - p.y) / 2 * innerHeight}px) translate(-50%,-50%)`; });
  renderer.render(scene, camera);
}
try {
  const load = new GLTFLoader(), pic = (f, color) => new T.TextureLoader().loadAsync(f).then(t => { t.flipY = false; t.anisotropy = 4; if (color) t.colorSpace = T.SRGBColorSpace; return t; });
  const [k, a, b, map, orm, normal] = await Promise.all([load.loadAsync('human.glb'), load.loadAsync('pack1.glb'), load.loadAsync('pack2.glb'), pic('human.webp', true), pic('human_orm.webp'), pic('human_normal.webp')]);
  k.scene.traverse(o => { if (o.isMesh) o.material = new T.MeshStandardMaterial({ map, roughnessMap: orm, metalnessMap: orm, normalMap: normal, normalScale: new T.Vector2(1, -1), metalness: 1, roughness: 1, side: T.DoubleSide, envMapIntensity: 1.3 }); });
  a.scene.traverse(o => { if (o.isMesh) o.material = new T.MeshStandardMaterial({ color: o.material.name === 'M_Joints' ? '#6b4a34' : '#d9b483', roughness: .65 }); });
  const one = man(k.scene, -.78), two = man(a.scene, .78); scene.updateMatrixWorld(true); arm(a.scene);
  for (const x of k.animations) one.clips[x.name] = x; for (const x of [...a.animations, ...b.animations]) two.clips[x.name] = x;
  show(); size(); addEventListener('resize', size); $('wait').hidden = true;
  window.page = { tick, men, set: (m, p, s) => { move = m; pick = p; if (s !== undefined) spin = s; show(); } };
  let last = 0; if (location.hash !== '#still') requestAnimationFrame(function run(ms) { tick(Math.min(.05, (ms - last) / 1000)); last = ms; requestAnimationFrame(run); });
} catch (e) { $('wait').textContent = '화면을 불러오지 못했습니다. 새로 고쳐 주세요.'; console.error(e); }
