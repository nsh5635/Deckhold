// The new ogre and vampire (not moving yet) beside a wooden figure with the motion pack's own moves, to choose from before anything is put on them.
import * as T from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
const $ = id => document.getElementById(id), V = (x = 0, y = 0, z = 0) => new T.Vector3(x, y, z);
// name on the button, its key, the pack's clips: [clip, from, to, what to look at]. The first of each is the one recommended.
const HIT = [['Hit_Chest', 0, 0, '가슴을 맞고 짧게 움찔함'], ['Hit_Head', 0, 0, '머리를 맞고 고개가 돌아감'], ['Hit_Knockback', 0, 0, '세게 맞고 뒤로 나가떨어짐']], FALL = [['Death01', 0, 0, '힘이 풀리며 쓰러짐 (묶음에 하나뿐)']];
const CAST = {
  ogre: ['뼈몽둥이 오우거', [
    ['서 있기', 'idle', [['Idle_No_Loop', 0, 0, '고개를 저으며 버티고 섬'], ['Idle_Loop', 0, 0, '편하게 똑바로 섬'], ['Sword_Idle', 0, 0, '무기를 들고 몸을 옆으로 튼 자세']]],
    ['걷기', 'walk', [['Walk_Fwd_Loop', 0, 0, '묵직한 보통 걸음'], ['Walk_Loop', 0, 0, '팔을 흔드는 편한 걸음'], ['Zombie_Walk_Fwd_Loop', 0, 0, '몸을 숙인 괴물 걸음']]],
    ['처음 만남', 'ready', [['MonsterTransformation', 0, 0, '온몸을 떨며 힘을 끌어올림'], ['Surprise', 0, 0, '깜짝 놀라며 돌아봄']]],
    ['내려치기', 'atk1', [['Sword_Heavy_D', .2, 2.1, '머리 위로 넘겨 세로로 내려찍음'], ['TreeChopping_Loop', 0, 0, '두 손으로 도끼질하듯 찍음'], ['Sword_GroundPound', 0, 0, '몸을 낮추며 땅을 내려찍음']]],
    ['휘두르기', 'atk2', [['Sword_Heavy_A', 0, 0, '옆으로 크게 휘두름'], ['Sword_Heavy_C', 0, 0, '반대쪽으로 크게 휘두름'], ['Sword_Attack', 0, 1.3, '한 발 나가며 비스듬히 내려침']]],
    ['맞기', 'hit', HIT], ['쓰러지기', 'fall', FALL]]],
  vampire: ['뱀파이어', [
    ['서 있기', 'idle', [['Idle_Loop', 0, 0, '편하게 똑바로 섬'], ['Idle_FoldArms_Loop', 0, 0, '팔짱을 끼고 거만하게 섬'], ['Sword_Idle', 0, 0, '검을 들고 몸을 옆으로 튼 자세']]],
    ['걷기', 'walk', [['Walk_Formal_Loop', 0, 0, '가슴을 편 반듯한 걸음'], ['Walk_Loop', 0, 0, '팔을 흔드는 편한 걸음']]],
    ['처음 만남', 'ready', [['Spell_Simple_Shoot', 0, 0, '한 손을 앞으로 뻗어 기운을 쏨'], ['LiftAir', 0, 0, '몸이 떠오름']]],
    ['베기', 'atk1', [['Sword_Light_Combo', 0, 0, '가볍고 빠르게 이어 벰'], ['Sword_Regular_Combo', 0, 0, '이어 휘두르다 한 바퀴 돎'], ['Sword_Dash', 0, 0, '앞으로 파고들며 벰']]],
    ['흡혈', 'atk2', [['Zombie_Bite', 0, 0, '달려들어 물어뜯음'], ['Zombie_Scratch', 0, 0, '두 손톱으로 할큄']]],
    ['맞기', 'hit', HIT], ['쓰러지기', 'fall', FALL]]],
};
const LOOP = ['idle', 'walk'];
const renderer = new T.WebGLRenderer({ canvas: $('c'), antialias: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2)); renderer.shadowMap.enabled = true; renderer.toneMapping = T.ACESFilmicToneMapping;
const scene = new T.Scene(), camera = new T.PerspectiveCamera(30, 1, .1, 60); scene.background = new T.Color('#43294a');
{ const p = new T.PMREMGenerator(renderer); scene.environment = p.fromScene(new RoomEnvironment(), .04).texture; p.dispose(); }
scene.environmentIntensity = .7;
const lamp = new T.DirectionalLight('#ffe3b8', 2.6); lamp.position.set(-3, 6, 4); lamp.castShadow = true; lamp.shadow.mapSize.set(1024, 1024); lamp.shadow.normalBias = .02;
Object.assign(lamp.shadow.camera, { left: -3, right: 3, top: 3, bottom: -3 }); scene.add(lamp);
const floor = new T.Mesh(new T.CircleGeometry(30, 48), new T.MeshStandardMaterial({ color: '#5d3b62', roughness: 1 })); floor.rotation.x = -Math.PI / 2; floor.receiveShadow = true; scene.add(floor);

const men = [], bodies = {};
function man(root, x) {
  const box = new T.Box3().setFromObject(root), hold = new T.Group(), turn = new T.Group();
  root.scale.multiplyScalar(1.8 / (box.max.y - box.min.y)); root.position.y -= box.min.y * 1.8 / (box.max.y - box.min.y); hold.position.x = x; turn.add(root); hold.add(turn); scene.add(hold);
  root.traverse(o => { if (o.isMesh) { o.castShadow = true; o.frustumCulled = false; } });
  const m = { root, turn, hold, mix: new T.AnimationMixer(root), clips: {}, act: null, from: 0, to: 1, t: 0 }; men.push(m); return m;
}
const bone = new T.MeshStandardMaterial({ color: '#e9dcc0', roughness: .7 }), steel = new T.MeshStandardMaterial({ color: '#c9ccd2', metalness: .9, roughness: .35 }), wood = new T.MeshStandardMaterial({ color: '#7a4a2a', roughness: .8 }), blue = new T.MeshStandardMaterial({ color: '#1f7f86', roughness: .6 });
const piece = (g, geo, mat, x, y, z) => { const o = new T.Mesh(geo, mat); o.position.set(x, y, z); g.add(o); return o; };
function club() { const g = new T.Group(); piece(g, new T.CylinderGeometry(.05, .026, .78, 12), bone, 0, .28, 0); for (const [x, z] of [[.055, .02], [-.055, .02], [0, -.05]]) piece(g, new T.SphereGeometry(.075, 14, 10), bone, x, .7, z); return g; }
function sword() { const g = new T.Group(); piece(g, new T.CylinderGeometry(.014, .014, .16, 8), wood, 0, 0, 0); piece(g, new T.BoxGeometry(.2, .025, .035), steel, 0, .09, 0); const b = piece(g, new T.CylinderGeometry(.008, .032, .86, 4), steel, 0, .53, 0); b.scale.z = .3; return g; }
// puts a thing in a bone: `up` and `out` are directions of the bone's own space
function fix(bone, thing, at, up, out) {
  const y = up.clone().normalize(), z = out.clone().addScaledVector(y, -out.dot(y)).normalize(), x = y.clone().cross(z), s = 1 / bone.getWorldScale(V()).x;
  thing.quaternion.setFromRotationMatrix(new T.Matrix4().makeBasis(x, y, z)); thing.position.copy(at); thing.scale.setScalar(s); bone.add(thing);
  thing.traverse(o => { if (o.isMesh) o.castShadow = true; });
}
const arms = {};
function arm(root) {
  const b = n => root.getObjectByName(n), hand = b('hand_r'), i = b('index_01_r').position, p = b('pinky_01_r').position, mid = i.clone().add(p).multiplyScalar(.5);
  const way = i.clone().sub(p).normalize().addScaledVector(mid.clone().normalize(), .25);
  // 'swing': through the fist, as the weapon clips hold it; 'hang': down beside the leg, for clips made with empty hands
  const out = mid.clone().cross(way);
  for (const [k, make] of [['ogre', club], ['vampire', sword]]) { arms[k] = { swing: make(), hang: make() }; fix(hand, arms[k].swing, mid.clone().multiplyScalar(1.15), way, mid); fix(hand, arms[k].hang, mid.clone().multiplyScalar(1.05), mid.clone().normalize().multiplyScalar(1.5).add(way.clone().normalize().multiplyScalar(.35)), out); }
}
function play(m, clip, from, to) { m.mix.stopAllAction(); m.act = m.mix.clipAction(m.clips[clip]); m.act.play(); m.from = from; m.to = to || m.clips[clip].duration; m.t = 0; }

let who = 'ogre', move = 0, pick = 0, slow = false, spin = .5;
const row = (id, list, on) => { $(id).innerHTML = list.map(([k, name], i) => `<button id="${k}" aria-pressed="${on(i)}">${name}</button>`).join(''); };
function show() {
  const [title, moves] = CAST[who], [name, , list] = moves[move], [clip, from, to, note] = list[pick];
  play(men.at(-1), clip, from, to); const how = /^(Sword|Tree)/.test(clip) ? 'swing' : 'hang';
  for (const k in arms) { for (const h in arms[k]) arms[k][h].visible = k === who && h === how; bodies[k].hold.visible = k === who; }
  $('note').textContent = `${name} ${pick + 1}번${pick ? '' : ' (추천)'}: ${note}`; $('tag0').textContent = title; $('tag1').textContent = `후보 ${pick + 1}번`;
  row('who', Object.keys(CAST).map(k => ['who-' + k, CAST[k][0]]), i => Object.keys(CAST)[i] === who);
  row('picks', [...list.map((_, i) => ['pick-' + i, i ? `${i + 1}번` : '1번 추천']), ['slow', '느리게']], i => i === list.length ? slow : i === pick);
  row('moves', moves.map((m, i) => ['move-' + i, m[0]]), i => i === move);
}
$('dock').addEventListener('click', e => {
  const b = e.target.closest('button'); if (!b) return; const [kind, n] = b.id.split('-');
  if (kind === 'slow') slow = !slow; else if (kind === 'who') { who = n; move = pick = 0; } else if (kind === 'pick') pick = +n; else { move = +n; pick = 0; }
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
  for (const m of men) { m.turn.rotation.y = spin; if (!m.act) continue; m.t += dt * (slow ? .3 : 1); const long = m.to - m.from, loop = LOOP.includes(CAST[who][1][move][1]); if (m.t > long + (loop ? 0 : .6)) m.t = loop ? m.t % long : 0;
    m.act.time = m.from + Math.min(m.t, long - 1e-4); m.mix.update(0); }
  [men[0], men.at(-1)].forEach((m, i) => { const p = V(m.hold.position.x, 2.12, 0).project(camera), t = $('tag' + i); t.style.transform = `translate(${(p.x + 1) / 2 * innerWidth}px,${(1 - p.y) / 2 * innerHeight}px) translate(-50%,-50%)`; });
  renderer.render(scene, camera);
}
try {
  const load = new GLTFLoader(), [o, v, a, b] = await Promise.all(['bone_ogre.glb', 'vampire.glb', 'pack1.glb', 'pack2.glb'].map(f => load.loadAsync(f)));
  a.scene.traverse(o => { if (o.isMesh) o.material = new T.MeshStandardMaterial({ color: o.material.name === 'M_Joints' ? '#6b4a34' : '#d9b483', roughness: .65 }); });
  bodies.ogre = man(o.scene, -.78); bodies.vampire = man(v.scene, -.78); const two = man(a.scene, .78); scene.updateMatrixWorld(true); arm(a.scene);
  for (const x of [...a.animations, ...b.animations]) two.clips[x.name] = x;
  show(); size(); addEventListener('resize', size); $('wait').hidden = true;
  window.page = { tick, men, set: (w, m, p, s) => { who = w; move = m; pick = p; if (s !== undefined) spin = s; show(); } };
  let last = 0; if (location.hash !== '#still') requestAnimationFrame(function run(ms) { tick(Math.min(.05, (ms - last) / 1000)); last = ms; requestAnimationFrame(run); });
} catch (e) { $('wait').textContent = '화면을 불러오지 못했습니다. 새로 고쳐 주세요.'; console.error(e); }
