// Every character of the table with its weapon and its own moves. A character is fetched when it is first chosen.
import * as T from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
const $ = id => document.getElementById(id);
// name, height against a man, names of the attacks
const CAST = {
  swordsman: ['검사', 1, '베기', '올려 베기', '두 번 베기'], wall_archer: ['성벽 궁수', .96, '쏘기', '두 발 쏘기'], pikeman: ['밀집 장창병', 1, '찌르기', '휘두르기'], healer: ['백의 치유사', .96, '빛 쏘기', '치유'], hook: ['쇠갈고리 용병', 1, '걸어 당기기', '갈고리 던지기'],
  goblin_knifer: ['고블린 칼잡이', .62, '찌르기', '긋기'], goblin_warrior: ['고블린 전사', .7, '내려치기', '땅 찍기', '빙글 돌기'], spiker: ['가시투구 돌격병', .82, '들이받기', '올려치기'], shaman: ['불씨 주술사', .72, '불씨 쏘기', '지팡이 들기'], bomber: ['고블린 폭탄꾼', .66, '던지기'], bone_ogre: ['뼈몽둥이 오우거', 1.5, '내려치기', '휘두르기'],
  bones: ['해골 활잡이', .98, '쏘기'], warden: ['녹슨 방패 파수꾼', 1.15, '방패 치기', '방패 돌진'], zombie: ['좀비', .98, '할퀴기', '물기'], werewolf: ['늑대인간', 1.25, '할퀴기', '후려치기'], bat: ['흡혈박쥐', .7, '물기', '발톱'], vampire: ['뱀파이어', 1, '연속 베기', '흡혈'],
  elf_blade: ['엘프 칼춤꾼', .98, '두 번 베기', '크게 베기'], elf_tree: ['나무 파수꾼', 1.55, '후려치기', '땅 찍기'], druid: ['덩굴 드루이드', .98, '마법 쏘기', '덩굴 심기'], scout: ['바람 정찰병', .95, '찌르기', '긋기'], rider: ['사슴 기수', 1.4, '창 찌르기', '뿔로 받기'],
};
const MOVES = [['idle', '서 있기'], ['walk', '이동'], ['ready', '적을 만남'], ['hit', '맞기'], ['fall', '쓰러지기']];
const movesOf = k => [MOVES[0], MOVES[1], MOVES[2], ...CAST[k].slice(2).map((n, i) => ['atk' + (i + 1), n]), MOVES[3], MOVES[4]];
const renderer = new T.WebGLRenderer({ canvas: $('c'), antialias: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2)); renderer.shadowMap.enabled = true; renderer.toneMapping = T.ACESFilmicToneMapping;
const scene = new T.Scene(), camera = new T.PerspectiveCamera(28, 1, .1, 60); scene.background = new T.Color('#43294a');
{ const p = new T.PMREMGenerator(renderer); scene.environment = p.fromScene(new RoomEnvironment(), .04).texture; p.dispose(); }
scene.environmentIntensity = .75;
const lamp = new T.DirectionalLight('#ffe9c8', 2.8); lamp.position.set(-2.5, 5, 4); lamp.castShadow = true; lamp.shadow.mapSize.set(1024, 1024); lamp.shadow.normalBias = .02;
Object.assign(lamp.shadow.camera, { left: -2, right: 2, top: 2, bottom: -2 }); scene.add(lamp);
const floor = new T.Mesh(new T.CircleGeometry(30, 48), new T.MeshStandardMaterial({ color: '#5d3b62', roughness: 1 })); floor.rotation.x = -Math.PI / 2; floor.receiveShadow = true; scene.add(floor);
const turn = new T.Group(); scene.add(turn);

const load = new GLTFLoader(), men = {}; let who = 'swordsman', move = 'atk1', slow = false, spin = .55, t = 0;
const fetchMan = k => men[k] ??= load.loadAsync(k + '.glb').then(g => {
  g.scene.traverse(o => { if (o.isMesh) { o.castShadow = o.receiveShadow = true; o.frustumCulled = false; } });
  const mix = new T.AnimationMixer(g.scene), acts = Object.fromEntries(g.animations.map(a => [a.name, mix.clipAction(a)])); return { root: g.scene, mix, acts };
}).catch(e => { delete men[k]; throw e; });
let now = null;
function begin() { if (!now) return; now.mix.stopAllAction(); now.act = now.acts[move]; now.act.play(); t = 0; }
function buttons() {
  $('moves').innerHTML = [...movesOf(who), ['slow', '느리게']].map(([k, n]) => `<button data-k="${k}" ${k === 'slow' ? 'id="slow"' : ''} aria-pressed="${k === 'slow' ? slow : k === move}">${n}</button>`).join('');
  const [n, h] = CAST[who]; $('name').innerHTML = `${n}<small>${Math.abs(h - 1) < .06 ? '사람 키' : `키는 사람의 ${h}배`}</small>`;
  for (const b of $('who').children) b.setAttribute('aria-pressed', b.dataset.k === who);
}
async function choose(k) {
  who = k; if (!movesOf(k).some(m => m[0] === move)) move = 'atk1'; buttons(); size(); $('wait').hidden = false; $('wait').textContent = '캐릭터를 불러오는 중입니다';
  try { const m = await fetchMan(k); if (who !== k) return; turn.clear(); turn.add(m.root); now = m; begin(); $('wait').hidden = true; }
  catch (e) { if (who === k) { $('wait').textContent = '불러오지 못했습니다. 얼굴을 다시 눌러 주세요.'; console.error(e); } }
}
$('who').innerHTML = Object.keys(CAST).map(k => `<button data-k="${k}" aria-label="${CAST[k][0]}" style="background-image:url(${k}.jpg)"></button>`).join('');
$('who').addEventListener('click', e => { const b = e.target.closest('button'); if (b) { choose(b.dataset.k); b.scrollIntoView({ inline: 'center', block: 'nearest', behavior: 'smooth' }); } });
$('moves').addEventListener('click', e => { const k = e.target.closest('button')?.dataset.k; if (!k) return; if (k === 'slow') slow = !slow; else { move = k; begin(); } buttons(); $('moves').querySelector(`[data-k=${k}]`).focus({ preventScroll: true }); });
let grab = null; const c = $('c');
c.addEventListener('pointerdown', e => { grab = e.clientX; c.setPointerCapture(e.pointerId); });
c.addEventListener('pointermove', e => { if (grab !== null) { spin += (e.clientX - grab) * .011; grab = e.clientX; } });
for (const k of ['pointerup', 'pointercancel']) c.addEventListener(k, () => grab = null);
function size() {
  const w = innerWidth, h = innerHeight, low = $('dock').offsetHeight, high = $('who').offsetHeight; renderer.setSize(w, h, false); camera.aspect = w / h;
  const half = Math.tan(camera.fov * Math.PI / 360), free = (h - low - high) / h, d = Math.max(1.42 / (2 * half * free), 1.45 / (2 * half * camera.aspect));
  camera.position.set(0, .56 + d * .2, d); camera.lookAt(0, .56, 0); camera.setViewOffset(w, h, 0, (low - high) / 2, w, h); camera.updateProjectionMatrix();
}
function tick(dt) {
  turn.rotation.y = spin;
  if (now) { const long = now.act.getClip().duration, loop = move === 'idle' || move === 'walk'; t += dt * (slow ? .3 : 1); if (t > long + (loop ? 0 : move === 'fall' ? 1 : .35)) t = loop ? t % long : 0; now.act.time = Math.min(t, long - 1e-4); now.mix.update(0); }
  renderer.render(scene, camera);
}
addEventListener('resize', size); choose(who);
window.page = { tick, choose, set: (m, s) => { move = m; spin = s ?? spin; begin(); buttons(); }, at: x => { t = x; tick(0); } };
let last = 0; if (location.hash !== '#still') requestAnimationFrame(function run(ms) { tick(Math.min(.05, (ms - last) / 1000)); last = ms; requestAnimationFrame(run); });
