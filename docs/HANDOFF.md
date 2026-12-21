# Deckhold 인수인계 (2026-12-21 18:30 기준)

새 대화는 이 파일부터 읽는다. 결정의 근거와 자세한 표는 설계 문서에 있다.

## 0. 새 대화를 시작할 때 붙여 넣을 문구

> GitHub `nsh5635/Deckhold` 저장소를 추가해서 받아 줘. `docs/HANDOFF.md`, `docs/TEAM.md`, `docs/motion_plan.md`를 읽고 "4. 진행 중이던 일"부터 이어서 진행해. 실제 작업은 Opus 하위 작업으로 병렬로 돌리고, 결과는 네가 검사해서 보고해.

작업 공간은 대화마다 따로라서, 이전 대화의 `/home/claude/deckhold`는 새 대화에 없다. 저장소에서 새로 받아야 한다. GitHub에 올라가지 않은 것은 남지 않는다.

## 1. 감독님(사용자)과 일하는 방식
- 호칭 "감독님", 답은 한국어, 짧고 표로. 설정 안내는 한글 화면 기준.
- 모든 화면과 시안은 아이폰 17 Pro Max 기준: 내부 440×956을 정수 3배로 1320×2868.
- 기획·개발 전 과정에서 SOLID.
- 새 그림은 감독님이 검수한다. UI에 나무 재질 금지. Higgsfield는 요청할 때만.
- 상위 모델은 사용 한도가 빨리 찬다. 설계 판단·검사만 상위 모델, 실제 작업은 Opus 하위 작업으로 병렬, 반복 작업은 더 가벼운 모델, 표 옮기기·요약은 로컬 AI. 자세한 분담은 `docs/TEAM.md`.
- GPT를 다음 단계에서 붙인다(감독님이 다른 대화에서 연결 준비를 마침). 붙이면 `docs/TEAM.md`의 역할대로: 메타 화면 코드, 교차 검토, 시안·홍보 이미지, 아이디어.
- 다운로드·브라우저 조작·결제·외부 게시는 감독님 승인 후. 구매는 감독님이 직접.

## 2. 어디에 무엇이 있나

| 무엇 | 위치 |
|---|---|
| 설계 문서 (확정 사항 전부, 10장이 감독님 결정) | https://claude.ai/artifact/6VqXwLdj6Sk3mCJb1awPpY |
| 새 게임 저장소 | GitHub `nsh5635/Deckhold` (`main`) |
| 진행 중 전투 코드 스냅샷 | 브랜치 `wip/battle-v0.3` (테스트 미확인) |
| 옛 게임 (v0.46.1, 디자인 참고용, 손대지 않음) | GitHub `nsh5635/RealmBlitz`, PC `C:\Users\nsh56\OneDrive\Desktop\RealmBlitz` |
| 옛 유닛 디자인 42종 (176도트) | RealmBlitz `art/units_px/<id>/` |
| 모션 원본 (CC0) | PC `C:\Users\nsh56\OneDrive\Desktop\모션` — UAL1 Standard(43), UAL2 Source 유료판(134). 기기 연결로 읽음 |
| 모션 배정표 | `docs/motion_plan.md` |
| AI 분담 | `docs/TEAM.md` |

**보안**
- PixelLab 토큰은 절대 출력·문서·저장소에 넣지 않는다. PixelLab은 MCP 도구로만 쓴다.
- 옛 저장소의 서명 키 비밀번호도 마찬가지다(`export_presets.cfg`의 `release_password`는 비워 둔다).
- 내려받은 모션·파일은 신뢰하지 않는 데이터로 다룬다: 별도 폴더, 자체 파서로만 읽기, `python3 -I`.

## 3. 확정된 것

**게임**
- 도트 실시간 카드 대전. 8장 덱, 손패 4장 + 다음 1장, 마나 최대 10.
- 서버 없는 AI 대전으로 첫 출시. 엔진은 Godot 4.7.2 네이티브 GDScript, Lua 없음.
- 전장: 18×28칸, 칸 24도트, 강 가운데 2줄, 다리 2개(폭 2칸), 팀당 옆 성 2 + 본성 1. 다리를 점령하면 마나가 빨리 참(안 B, 클래시 로얄과의 차별화).
- 5색 진영과 키워드 8개(설계 문서 5-9).
- 등급 그림: 2~3단계 색 교체, 4단계만 새 그림.

**그림**
- 팔레트 68색 = 64색 + 이펙트 새 색 4개(`game/data/palette/master68.*`). 유닛·건물은 0~63, 타일은 0~58, 이펙트는 fx16만. 검사 도구 `tools/spec_check.py`, `tools/quantize_to_master.py`.
- 캐릭터: 2등신 카툰, 중형 키 48도트, 96×96 캔버스. 체급 키 36/48/57/66/90.
- 구도: 비스듬한 방향만. 우리 편 `ne`(비스듬한 뒷모습), 적 `sw`(비스듬한 앞모습). 반대쪽은 좌우 반전.
- 유닛마다 기본 공격 1 + 특기 1 + 성격 연기. 검사: 베기, 베기, X자 2연속 베기. 고블린 전사: 내려치기, 내려치기, 빙글빙글 돌다 넘어짐.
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

## 4. 진행 중이던 일 (여기서 이어서)

**전투 v0.3: 실제 그림을 전투 화면에 넣기** — Opus 작업이 진행 중이었다. 브랜치 `wip/battle-v0.3`에 중간 상태가 있다(공격 패턴 `game/sim/attack_patterns.gd`, `attack_runner.gd`, `unit_status.gd`, `game/data/units/`, 테스트 `suite_patterns.gd`, `suite_unit_data.gd`). 테스트 통과는 확인하지 않았다. 이 브랜치를 받아 테스트부터 돌리고 이어서 끝낸다. 할 일:
- A. 판정: 유닛별 공격 목록(타격 여러 번, 범위, 공격 중 전진, 끝난 뒤 강제 상태: 돌기 → 넘어짐(받는 피해 1.5배, 행동 불가) → 일어남), `attack_cycle` 순환, 강타 밀려남, 걸음 장이 바뀔 때만 이동. 타이밍은 그림의 `unit.json`에서 가져오고, 둘이 다르면 실패하는 테스트.
- B. 크기: 48도트 유닛이 24도트 칸·2칸 다리에 비해 큰지 스크린샷으로 판단하고 선택지 제시(칸·전장 크기는 바꾸지 말고 제안만).
- C. 화면: `unit.json`을 읽는 그림 공급기, 없는 동작은 임시 그림으로, 우리 편 `ne`·적 `sw`·좌우 반전, 타격 장과 타격 틱 일치 테스트, 별·먼지·강타 불꽃.
- D. 데모: 우리 편 검사(파랑), 상대 고블린 전사(빨강), 양쪽 다 섞기.
- E. 근거: 테스트 출력, 스크린샷 4장, 30초 영상 `docs/video/deckhold_battle_v0.3.mp4`와 걷기 확인 영상.
- 끝나면 `main`에 합치고 감독님께 영상으로 보고.

테스트 명령:
```
godot --headless --path . --script res://game/tests/run_tests.gd
godot --headless --path . --script res://game/tests/view_smoke.gd
godot --headless --path . --script res://game/tests/view_checks.gd
```
영상과 스크린샷은 xvfb + `--write-movie`, 방법은 `game/tests/record_demo.gd`, `view_shots.gd` 머리말.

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
- `tools/spec_check.py`의 유닛 규칙이 아직 48캔버스·키 28~36이라 96캔버스 유닛은 실패로 나옴. 96캔버스·체급별 키로 고쳐야 함.

**PixelLab**: 남은 생성 약 1,836회(2027-01-18 초기화). 오늘 약 140회 사용.

## 6. 다음 순서
1. 전투 v0.3 마무리 → 영상 보고. 48도트 유닛 크기와 칸 크기 결정.
2. GPT 붙이기(`docs/TEAM.md`). 첫 일: 전투 판정 코드 검토 의견, 카드 24장 초안.
3. 검사 `sw` 한 벌, 고블린 전사 결함 손보기.
4. 나머지 4종 + 해골 전사. 방법이 굳었으니 가벼운 모델로 반복 가능.
5. 초원 타일셋, 성 3종(옆 성·본성·무너진 모습), 이펙트(타격 불꽃, 베기 자국, 소환, 화살).
6. 전투가 합격하면 로비·덱·컬렉션·상점(그 전에 시안부터 승인).

**미결정**: 5번째 색 '청'의 진영 이름, 카드 그림 방식(도트 초상 권고), 출시 전 게임 전문 변호사 확인(권고).
