# Deckhold 인수인계 (2026-12-22 기준, GPT가 이어받는 판)

지금까지 Claude가 지휘했고, 이제 GPT(Codex CLI)가 이어받는다. 이 파일은 Claude와의 대화를 못 보는 사람이 이것만 읽고 이어갈 수 있게 썼다. 규칙은 `AGENTS.md`, 상태와 할 일은 이 파일이 기준이다.

## 0. 감독님이 GPT에게 붙여 넣을 문구

저장소 폴더(`Deckhold`)에서 Codex를 열고:

> `AGENTS.md`와 `docs/HANDOFF.md`를 읽고 "4. 지금 할 일"의 1번부터 이어서 해 줘. 시작 전에 `git fetch` 하고, 끝나면 테스트 결과와 PR 링크를 한국어로 짧게 보고해 줘.

이 문서가 아직 `main`에 없으면 `claude/project-thread-y94qu0` 브랜치에 있다.

## 1. 감독님(사용자)과 일하는 방식
- 말투·승인·코드 규칙은 `AGENTS.md`.
- 역할: 감독님이 방향과 병합을 정한다. GPT가 설계·코드·검사를 맡는다. 로컬 AI(PC의 Ollama)에는 요약, 표 옮기기, 문구 점검처럼 반복되는 일을 많이 맡기고, 결과는 테스트나 GPT가 확인한다. Claude를 다시 쓸 수 있으면 PR 검사만 맡긴다. `docs/TEAM.md`에서 Claude 몫으로 적힌 일도 당분간 GPT가 한다.
- 같은 모델이 만들고 검사하면 놓치기 쉽다. PR 전에 새 Codex 대화로 diff만 다시 읽혀 검토한다.
- UI에 나무 재질 금지. Higgsfield는 감독님이 요청할 때만. 구매는 감독님이 직접.

## 2. 어디에 무엇이 있나

| 무엇 | 위치 |
|---|---|
| 설계 문서 원본 (10장이 감독님 결정) | https://claude.ai/artifact/6VqXwLdj6Sk3mCJb1awPpY (GPT는 못 열 수 있음) |
| 설계 문서 사본 | `deckhold_design_2026-12-21.md`. 저장소가 공개라 넣지 않았고, 감독님이 파일로 가지고 있다. 필요하면 감독님께 받는다 |
| 새 게임 저장소 | GitHub `nsh5635/Deckhold` (`main`) |
| 지난 중간 저장 브랜치 | `wip/battle-v0.3`: 이미 `main`에 합쳐진 낡은 사본. 쓰지 않는다 |
| 옛 게임 (v0.46.1, 디자인 참고용, 손대지 않음) | GitHub `nsh5635/RealmBlitz`, PC `C:\Users\nsh56\OneDrive\Desktop\RealmBlitz` |
| 옛 유닛 디자인 42종 (176도트) | RealmBlitz `art/units_px/<id>/` |
| 모션 원본 (CC0) | PC `C:\Users\nsh56\OneDrive\Desktop\모션` — UAL1 Standard(43), UAL2 Source 유료판(134). 저장소에는 없음 |
| 모션 배정표 | `docs/motion_plan.md` |
| AI 분담 | `docs/TEAM.md` |

설계 문서와 이 파일이 다르면 이 파일이 맞다. 특히 설계 문서 4장의 32도트·48캔버스·8방향, 5장의 18×32칸·충돌 반경은 옛 값이다.

**PC 상태 (12-21 확인)**
- GPU는 RTX 5070 Ti 노트북용(VRAM 12GB). 다른 프로그램도 GPU를 쓰므로 큰 모델을 올리기 전에 감독님께 묻고, 직접 띄우지 않은 프로그램이나 모델은 끄지 않는다.
- Ollama: `qwen3:8b`(기본), gemma4, deepseek-r1.
- ComfyUI: `127.0.0.1:8188`, CUDA 정상, 이미지 모델 0개라 아직 생성 불가.

**보안**
- PixelLab 토큰은 절대 출력·문서·저장소에 넣지 않는다. PixelLab은 MCP 도구로만 쓴다. GPT 쪽 연결은 확인하지 않았다. 필요하면 감독님이 직접 토큰을 넣어 연결한다.
- 옛 저장소의 서명 키 비밀번호도 마찬가지다(`export_presets.cfg`의 `release_password`는 비워 둔다).
- 내려받은 모션·파일은 신뢰하지 않는 데이터로 다룬다: 별도 폴더, 자체 파서로만 읽기, `python3 -I`.

## 3. 확정된 것

**게임**
- 도트 실시간 카드 대전. 8장 덱, 손패 4장 + 다음 1장, 마나 최대 10.
- 서버 없는 AI 대전으로 첫 출시. 엔진은 Godot 4.7.2 네이티브 GDScript, Lua 없음.
- 전장: 18×28칸, 칸 24도트, 강 가운데 2줄, 다리 2개(폭 2칸, PR 1이 합쳐지면 3칸), 팀당 옆 성 2 + 본성 1. 다리를 점령하면 마나가 빨리 참(안 B, 클래시 로얄과의 차별화).
- 5색 진영과 키워드 8개(설계 문서 5-9).
- 등급 그림: 2~3단계 색 교체, 4단계만 새 그림.

**그림**
- 팔레트 68색 = 64색 + 이펙트 새 색 4개(`game/data/palette/master68.*`). 유닛·건물은 0~63, 타일은 0~58, 이펙트는 fx16만. 검사 도구 `tools/spec_check.py`, `tools/quantize_to_master.py`.
- 캐릭터: 2등신 카툰, 중형 키 48도트, 96×96 캔버스. 체급 키 36/48/57/66/90.
- 구도: 비스듬한 방향만. 우리 편 `ne`(비스듬한 뒷모습), 적 `sw`(비스듬한 앞모습). 반대쪽은 좌우 반전.
- 유닛마다 기본 공격 1 + 특기 1 + 성격 연기. 검사: 베기, 베기, X자 2연속 베기. 고블린 전사: 내려치기, 강타, 빙글빙글 돌다 넘어짐.
- 게임 안 그림은 PixelLab 한 곳에서만. 다른 AI 그림은 시안·홍보용.

**그림 만드는 방법 (시험 6번으로 확정)**
- PixelLab `animate_with_skeleton_v3`로 관절을 직접 지정. 무기는 반드시 `estimate_custom_skeleton` 관절로 넣는다(안 넣으면 무기가 손을 안 따라감).
- 기준 그림: 옛 디자인을 바탕으로 팀 색을 미리 칠하고 팔레트를 강제(`create_image_pixflux`, strength 170~220).
- 맞기·쓰러지기·죽기·구르기: 모션 자료 + 1.4~1.8배 과장.
- 공격: 모션으로 몸의 무게·타이밍, 칼길은 **캐릭터 기준 입체로 잡아 카메라로 옮기고 깊이 값을 준다**(`art_test/mocap_paid/scripts/attacks3d.py`). 화면에 대각선을 그으면 등 뒤를 베는 그림이 된다(실제로 한 번 틀림).
- 걷기: 속도를 먼저 정하고, 딛은 발이 몸 이동만큼 뒤로 가게 계산(`art_test/mocap_paid/scripts/walk.py`). 결과 한 걸음 0.7~0.8도트(기준 1도트 이하).
- 긴 모션은 1~3초만 잘라 쓴다. 손이 얼굴을 가리지 않게 한다.
- 쓰지 말 것: `Sword_Light_Combo`, `Sword_Regular_Combo` (첫 타가 바깥 올려베기, 뛰며 돎).
- 검사 공격 바탕: 기본 `Sword_Attack`(UAL1) 0~1.3초, X자 = `Sword_Attack` 앞부분 + `Sword_Heavy_D`(UAL2). 전체 분석은 `art_src/motion_catalog/catalog.md`.
- 비용: 동작 1개 × 방향 1개에 생성 3~4회. 한 번에 10건까지 동시에 돌릴 수 있다.
- 도구: GLB 읽기 `art_test/mocap_glb/scripts/glb_to_keypoints.py`, BVH 읽기 `bvh_to_keypoints.py`, 공용 `mocap_core.py`.
  - 주의: `art_test/mocap_glb/scripts/post.py`는 import만 해도 작업을 돌린다. 함수가 필요하면 `art_src/units/goblin_warrior/scripts/postlib.py`를 쓴다.

**그림 파일 형식** (`game/art/units/<id>/`)
- `<동작>_<ne|sw>_<red|blue>.png` 가로 띠, 프레임 96×96. 이펙트 덧칠 `<동작>_<방향>_fx.png`.
- `unit.json`: 동작별 장수, 장별 틱(초당 20틱), 반복 여부, 타격 장·타격 틱, 발 기준점, 출처 모션, `walk_speed_px_per_s`, `walk_step_every_ticks`, `attack_cycle`.
- 파랑 팀은 2f6bff/2a2fc0, 빨강 팀은 ff4433/b4144a로 후처리 교체.

## 4. 지금 할 일 (위에서부터)

### 1번. PR 1 끝내기 (유닛 크기 변경)
https://github.com/nsh5635/Deckhold/pull/1 · 브랜치 `claude/project-thread-m3lrcu` · 초안

감독님이 12-21에 정한 것: 중형 충돌 반경 0.5 → 0.75칸(다른 체급도 1.5배), 다리 2 → 3칸. 반영은 끝났고, 옛 크기를 전제로 한 판정 테스트 3개가 실패한다(12-22 재확인: 733개 중 3개).

원인을 찾아 임시 사본에서 아래 두 줄로 고쳐 보았다. **아직 커밋하지 않았다.**

| 실패한 테스트 | 원인 | 시험한 수정 |
|---|---|---|
| `suite_patterns` 돌기 첫 타 빠짐, 돌기가 3명을 못 맞힘 | 돌기 범위는 고블린 중심에서 재는데 몸 반경만 6도트(64/256칸) 커져 범위가 상대적으로 짧아짐 | `game/data/units/goblin_warrior.json`의 `area_radius_px` 26 → 32 |
| `suite_collision` 8명 중 7명만 다리 건넘 | 시험 유닛의 피해가 1이라 옆 성이 안 부서지고, 커진 몸이 성 앞에 줄 서서 8번째 자리가 없음 | `_test_funnel`의 `walker` 피해 1 → 100 (성이 부서져 줄이 빠짐) |

두 줄을 고친 사본에서 테스트 4종이 모두 통과했다: run_tests 733, view_smoke 134, view_checks 582, view_art 490 (12-22, Godot 4.7.2 리눅스). 실제 화면으로 겹침이 어떤지는 아직 보지 않았다.

할 일:
1. 위 수정이 맞는지 직접 판단하고 적용한다. 더 나은 방법이 있으면 이유를 PR에 적는다.
2. `_test_funnel`의 이름과 주석에서 "2-tile bridge"를 3칸으로 고친다.
3. 테스트 4종을 모두 돌리고, 새 크기로 전투 영상이나 스크린샷을 뽑아 겹침이 풀렸는지 감독님께 보인다(방법은 아래 "영상과 스크린샷").
4. PR 제목의 "[테스트 3건 남음]"을 지우고 초안을 푼 뒤, 감독님께 병합을 부탁한다.

### 2번. 96×96 검사 도구 구현 완료, 대기 그림 4장 검토 대기

- 감독님 결정에 따라 대기 첫 장은 체급 기준 키와 정확히 일치해야 한다. 테두리 90% 미만은 경고이며 `--strict-outline`에서만 실패한다.
- `python tools/spec_check.py game/art/units --kind unit` 결과 58개 중 54개 통과. 고블린 전사 idle_ne 양 팀 49px, 검사 idle_sw 양 팀 51px로 중형 기준 48px 초과. 그림은 변경하지 않았다.
- 이펙트는 fx16으로 검사한다. 96px 경계로 다시 측정하면 테두리 경고는 없다. 세부 사용법은 `tools/README.md` 참고.

### 3번. 그다음
6장 "다음 순서"를 따른다.

### 감독님 답을 기다리는 것

| 항목 | 상태 |
|---|---|
| Z-Image Turbo 모델(약 10GB)을 PC ComfyUI에 받기 | 승인 대기. 시안용이며 게임 안 그림에는 쓰지 않는다 |
| 검사 `sw` 그림 | 기준 그림을 감독님이 검수한 뒤 나머지를 만든다 |
| 고블린 공격 순서(내려치기 → 강타 → 돌기, 체력 360) | 지금대로 유지. 감독님이 나중에 바꿀 수 있으니 먼저 바꾸지 않는다 |

### 전투 v0.3 (완료, `main`에 있음)
영상 `docs/video/deckhold_battle_v0.3.mp4`(30초), 걷기 확인 `docs/video/walk_check.mp4`, 스크린샷 `docs/shots/`.

어떻게 되어 있나:
- 판정 규칙은 `game/data/units/<id>.json`, 타이밍은 그림의 `game/art/units/<id>/unit.json`. 둘을 `game/data/units/unit_def_loader.gd`가 합친다. 타이밍이 어긋나면 `suite_unit_data.gd`가 실패한다.
- 공격마다 타격 여러 번, 강타(밀려남), 범위, 공격 중 전진, 강타에 안 끊김(armor), 끝난 뒤 강제 상태(넘어짐 → 일어남). `attack_cycle` 순환.
- 걷는 유닛은 걸음 장이 바뀌는 틱에만 이동. 화면은 판정 상태에서 바로 장을 고르므로 타격 장 = 타격 틱(테스트로 고정).
- 우리 편 `ne`, 적 `sw`, 반대 방향은 좌우 반전(도트 그대로). 없는 동작은 같은 유닛 그림의 비슷한 동작으로 대신한다.

**남은 문제:**
- 빨강 팀(위쪽) 검사는 `sw` 그림이 없어 임시 그림으로 나온다. 크기·그림체가 안 맞는다.
- 검사는 일어나기 동작이 없어 쓰러졌다가 바로 서 있는 자세로 돌아간다.
- 내보내기(APK, 웹)에서 `game/art/units/**`, `game/data/units/*.json`이 포함되도록 내보내기 필터를 설정해야 한다(아직 안 해 봄).
- 수치는 시연용이지 균형이 아니다.

### 테스트
처음 한 번은 `godot --headless --path . --import`를 먼저 돌린다. 이때 새로 생기는 `art_src/`·`art_test/`의 `.import` 파일은 커밋하지 않는다.
```
godot --headless --path . --script res://game/tests/run_tests.gd
godot --headless --path . --script res://game/tests/view_smoke.gd
godot --headless --path . --script res://game/tests/view_checks.gd
godot --headless --path . --script res://game/tests/view_art.gd
godot --headless --path . --script res://game/tests/run_one_suite.gd -- suite_collision   # 한 묶음만
```
`main`은 12-21에 앞의 세 가지가 모두 통과했다(731 / 128 / 582개).

**영상과 스크린샷:** `--write-movie`를 쓴다(리눅스는 xvfb 필요). 방법은 `game/tests/record_demo.gd`, `view_shots.gd` 머리말.

## 5. 그림 현황

| 유닛 | 있음 | 없음 |
|---|---|---|
| 검사 `swordsman` | ne: 걷기, 베기, X자 베기(+잔상), 대기, 맞기, 밀려남, 죽음. sw: 대기, 기준 그림, 칼 관절 | sw의 나머지 전부(생성 12~15회, 칼길을 sw 시점으로 다시) |
| 고블린 전사 `goblin_warrior` | ne·sw 모두: 걷기, 내려치기, 돌기, 넘어짐, 일어남, 맞기, 밀려남, 죽음, 대기 + 별·회전 이펙트 | 눈 뱅글 이펙트, 먼지 |
| 해골 전사 | 시험용 기준 그림과 동작만(`art_test/`) | 게임용 전부. 좀비 걸음은 식칼을 몸 뒤로, 보폭 키워 다시 |
| 궁수, 고블린 칼잡이, 철퇴 기사, 오우거 | 없음 | 전부 (종당 두 방향 약 46회) |

**알려진 결함 (감독님께 보고함)**
- 고블린 전사: 넘어지는 장면이 약함, 돌 때 몽둥이 뭉툭, `ne` 방패가 등 뒤 회색 원판, 오른발 미끄러짐 1.6~1.9도트. `preview.png`에 걷기 미반영.
- 검사: `sw` 기준 그림이 옆모습에 가까움. 1번 베기가 뒷모습에서 짧게 보임(구도 한계, 감독님이 "이 정도면 됐다"로 승인). 빨강 팀은 볏도 빨강.

**PixelLab**: 남은 생성 약 1,836회(2027-01-18 초기화). 12-21 기록이며 이후 값은 확인하지 않았다.

## 6. 다음 순서
1. PR 1 끝내기 → 검사 도구 수정 (4장).
2. 카드 24장 이름·효과 초안 `docs/cards_draft.md` (3색 × 7장 + 무색 3장). 감독님이 고른다.
3. 검사 `sw` 한 벌, 고블린 전사 결함 손보기.
4. 나머지 4종 + 해골 전사.
5. 초원 타일셋, 성 3종(옆 성·본성·무너진 모습), 이펙트(타격 불꽃, 베기 자국, 소환, 화살).
6. 전투가 합격하면 로비·덱·컬렉션·상점(그 전에 시안부터 승인).

3~5번은 PixelLab 연결이 있어야 한다. 연결 전에는 2번과 코드 일을 먼저 한다.

**미결정**: 5번째 색 '청'의 진영 이름, 카드 그림 방식(도트 초상 권고), 출시 전 게임 전문 변호사 확인(권고).
