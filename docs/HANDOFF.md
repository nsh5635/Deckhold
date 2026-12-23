# Deckhold 인수인계 (2026-12-23)

## 3D 전투 검수 현황

2026-12-23 감독님이 직접 해 보고 정한 것. (1) 상대 방어탑이 무너지면 그 탑 쪽 적 땅에도 유닛을 놓는다(강에서 6줄까지, `arena.gd`의 `opened_by`, `commands.gd`의 `open_lane`, 두 편 모두, 컴퓨터 상대도 쓴다). 그렇게 놓은 유닛은 무너진 쪽 길로 본성에 간다. 테스트는 `suite_ground.gd`. (2) 경계 초소를 플레이어와 상대 덱에서 뺐다. 코드와 그림은 남아 있고 그 자리에 밀집 장창병이 들어가 덱은 8장이다. (3) 불벼락 반지름 1칸에서 2칸, 피해는 그대로. (4) 전투 시작 연출: 우리 진영 뒤에서 적 쪽을 보다가 3.2초 동안 세로 화면으로 선다(`battle_view.gd`의 `intro`, `main3d.gd`의 `play_intro`). 그동안 시간과 마나는 멈추고, 화면을 누르면 건너뛴다. (5) 카드 소환(감독님 B안, `game/view3d/summon.gd`): 카드가 바닥에 눕고 유닛이 그림에서 일어선다. 원래 있던 등장 대기 시간 안에서 그리므로 규칙은 그대로다. (6) 밀집 장창병(`pike_mesh.gd`, `pike_motion.gd`, 24틱 중 10틱에 명중)을 규칙과 함께 넣었다. (7) 아레나 상대도 칼잡이(3번부터), 장창병(3번부터), 철퇴 기사(6번부터), 오우거(7번)를 쓴다. `tools/climb.gd`로 91판씩 잰 기준 상대의 승률은 보통과 좋음을 합쳐 2번 96%, 3번 94%, 4번 83%, 5번 65%, 6번 53%, 7번 41%이고 1번은 앞선 값에서 100%다. 사람이 느끼는 난이도는 따로 확인해야 한다. 커밋 a717a24에서 전체 검사 통과(클라우드): run_tests 42422, view_smoke 134, view_checks 588, view_art 490, view3d_checks 5118, 실패 0. check_units3d 실패 0(PC). 커밋 1459213의 "before tests" 표시는 그때 상태이고 지금은 해소됐다.

2026-12-23 밀집 장창병(`pikeman`, W4) 규칙, 브랜치 `claude/pikeman-rules`. **검사 전: 이 커밋에서는 테스트를 한 번도 돌리지 않았다.** 명중하는 순간 2칸 안에 다른 아군 인간(다른 장창병 포함)이 하나라도 있으면 피해 +30. 여럿이어도 한 번만 더하고, 경계 초소의 오라와는 따로 더한다(`card_rules.gd`의 `formation`, `card_effects.gd`의 `formation_damage`). 키워드 `anti_air`는 비행 유닛이 생길 때까지 효과가 없다. 공격 시간(24틱 중 10틱 명중), 사거리, 걷는 속도, 크기는 임시 값이다(`game/data/units/pikeman.json`). 플레이어 덱과 상대 덱에는 넣지 않았다. 테스트는 `suite_cards.gd`의 `_test_formation`.

2026-12-23 고블린 칼잡이(`goblin_knifer`)를 넣어 덱 8장을 모두 낼 수 있다. Claude가 직접 만들었다(6078 삼각형). `knifer_mesh.gd`가 외형(팀 색은 목도리와 두건 띠), `knifer_motion.gd`가 거꾸로 쥔 단검의 찌르기를 정한다. 18틱 중 6틱에 명중하고, 카드 한 장에 나온 두 마리는 발이 엇갈리게 걷는다. 오우거는 한 손 휘두르기(`ogre_motion.gd`의 `sweep`)와 두 손 내려치기를 번갈아 한다. 규칙에서는 둘 다 같은 `attack`이라 속도와 피해가 같고, 순서는 화면(`battle_view.gd`의 `_pair`)만 센다. 10틱 넘게 쉬면 휘두르기부터 다시 시작한다. 준비 안 된 카드 시험은 칼잡이를 잠시 빼고 그대로 한다. 기존 네 유닛 자세 차이 0건. view3d_checks 3688, check_units3d 실패 0. 녹화는 ../3d_test/out2/knifer_record.gd, combo_record.gd.

2026-12-23 뼈몽둥이 오우거(`bone_ogre`)를 3D 손패에서 쓸 수 있다. `ogre_mesh.gd`가 외형(눈은 튀어나오지 않게 납작하게, 팀 색은 멜빵과 허리띠)을, `ogre_motion.gd`가 양손과 뼈의 위치를 정한다. 40틱 중 16틱에 명중한다. `battle_view.gd`는 같은 틱에 관통 이벤트가 있을 때만 두 적 사이에 궤적을 그린다. 기존 네 유닛 자세 차이 0건. view3d_checks 2872, run_tests 6535, view_smoke 134, view_checks 588, view_art 490 모두 통과. 검수 기록은 ../3d_test/REPORT_OGRE.md, 녹화 스크립트는 ../3d_test/out2/ogre_record.gd에 있다.

2026-12-23 철퇴 기사(`mace_knight`)를 3D 손패에서 쓸 수 있다. 외형은 감독님이 고른 "A+C"(평평한 투구, 팀 색 깃털과 앞치마 천, 큰 철퇴. 눈은 감독님 지시로 뺐으니 넣지 않는다)이고 설정화보다 우선한다. `mace_mesh.gd`에서 수정한다. `mace_motion.gd`는 왼손 일반 공격 12틱, 내리치기 14틱에 맞춘다. `battle_view.gd`는 `attack_name()`이 slam인 명중 틱에 `slam_wave.gd`로 반지름 42px의 충격파를 한 번 그린다. 검사·고블린·궁수의 기존 자세 차이 0건. view3d_checks 2250, run_tests 6535, view_smoke 134, view_checks 588, view_art 490 모두 통과. 검수 자료는 ../3d_test/REPORT_MACE.md에 있다.

2026-12-23 성벽 궁수(`wall_archer`)를 3D 손패에서 쓸 수 있다. `archer_mesh.gd`, `archer_motion.gd`, `arrow_flight.gd`가 외형, 사격, 화살을 맡는다. `tools/bake_units3d.gd -- bow`로 활 동작을 다시 굽는다. 기존 데이터대로 14틱에 명중하고 세 번째 공격은 22틱에도 명중한다. 화살은 4틱 전부터 화면에서만 날아간다. 검사·고블린의 기존 자세 차이 0건. view3d_checks 1720, run_tests 1482, view_smoke 134, view_checks 588, view_art 490 모두 통과. 아레나 저장 2건은 쓰기 가능한 APPDATA에서 재검사했다. 검수 자료는 ../3d_test/REPORT_ARCHER.md에 있다.

감독님이 3D 진행을 결정했다. A단계 검수 통과 후 팀 색, 고블린 강타와 일어나기를 보완했다. B단계 검수 씬은 `game/main3d.tscn`이다. 기존 2D 시작 씬과 규칙은 유지한다. 아래 도트 작업 순서는 이전 계획이며 3D 검수가 먼저다.

2026-12-23 추가: 걷는 방향 떨림과 피격 밀림 제거(`battle_view.gd`의 `_face`), 걸을 때 허리와 팔 움직임(`unit_pose.gd`의 `_stride_body`), 유닛 크기 2.0에서 2.5로(`SCALE`), 팀 색 테두리와 발밑 고리. 손패는 돌아가는 부채꼴이다: 상태와 배치 `game/input/card_dial.gd`, 조작 `game/input/fan_play_input.gd`, 그리기 `game/view/hud/fan_hand_view.gd`, 카드 앞면 `game/view/hud/card_face.gd`(카드 디자인이 정해지면 이 파일만 교체), 규칙 `game/match/deck_ring.gd`. 시연 상대도 같은 덱과 쉬는 시간을 따른다. 테스트: view3d_checks 894, run_tests 746, view_smoke 134, view_checks 587, view_art 490, 실패 0. 휴대폰 실기 터치는 확인하지 않았다. 카드 앞면은 새 그림 8장(`game/art/cards/`, 밉맵 설정이 든 `.import`도 함께 커밋)이고, 3D 유닛이 없는 6장은 "준비 중"으로 보이며 낼 수 없다. 유닛이 생겨 sim 설정의 `cards`에 들어가면 자동으로 풀린다. 플레이어 덱은 `main3d.gd`의 `DECK`. 부채꼴 간격은 13도. 이때 view3d_checks 915, 실패 0. 3D 맵은 화면 전체(440×956)에 그려 카드 뒤와 상태 표시줄까지 이어진다. 경기장 위치는 카메라 `lens_y`로 그대로 맞추고, 바깥 숲은 `meadow.gd`의 `_outskirts`, 어둡게 누르는 정도는 `hud_view.gd`의 `_shade`다. 성과 방어탑은 지붕이 없고(감독님 A안) 방어탑에는 궁수, 본성에는 왕이 선다: `game/view3d/garrison.gd`가 모델과 동작을 맡고, 탑의 공격 시간(windup, cycle)을 그대로 따라 활을 당겨 피해가 들어가는 틱에 쏜다. 건물은 맞을수록 부서진다(감독님 B안, `game/view3d/wreck.gd`): 체력 3분의 2에서 벽돌과 구멍, 3분의 1에서 불과 연기(본성은 왼쪽 옆 탑이 무너짐), 0에서 무너져 돌무더기가 남고 사람은 튕겨 나간다. 경기가 끝난 뒤에도 마지막 본성이 끝까지 무너지도록 `battle_view.gd`의 `after`가 화면 시간만 더 흘린다. 전투 규칙은 그대로다. 이때 view3d_checks 1212, 실패 0. 맵은 7개이고 `game/match/map_pool.gd`에 있다: 기본, 외다리, 강 없는 들판, 대각선, 큰 다리 작은 다리, 앞에 선 본성, 세 갈래 길. 다리와 탑 위치(sim 설정 `bridge_cols`, `towers`)만 다르고 규칙 코드는 그대로다. 강 없는 들판은 다리 둘이 강 전체를 덮는 설정이고 화면에서 물과 다리를 그리지 않는다. 탑은 칸 중심이 발자국 가장자리에 걸리지 않는 자리에 세워야 한다(걸리면 두 편이 카드를 놓을 수 있는 칸이 달라진다. 테스트가 검사한다). 아레나는 `game/match/ladder.gd`(감독님 결정: 무작위가 아니라 올라갈수록 어려움): 이기면 한 단계 위로, 지거나 비기면 그대로, 저장은 `user://ladder.cfg`. 상대는 `arena_opponent.gd`이고 규칙은 사람과 같으며 판단 간격, 마나 모으기, 막기, 약한 길 노리기, 덱(`deck`)만 다르다. 궁수는 2번, 경계 초소는 4번, 불벼락은 6번 아레나부터 쓴다. 초소는 막을 때만, 불벼락은 둘 이상 맞거나 하나를 쓰러뜨릴 때만 낸다. 새 카드를 열면 `deck`에 더하고 승률을 다시 잰다. `-- arena=5`는 저장하지 않고 그 아레나를 연다. 테스트와 녹화는 기본 맵과 예전 연습 상대. 카드를 0.35초 누르고 있으면 전체 카드(`game/art/cards/full/`)가 뜨고 손을 떼면 닫힌다. 카드 숫자는 `card_face.gd`의 `NUMBERS`. 이때 view3d_checks 1367, run_tests 1142, 실패 0.

**먼저 넣을 카드 8장의 규칙 (2026-12-23, 브랜치 `claude/card-effects`).** 감독님이 확정한 카드 효과와 숫자(`docs/cards_draft.md`, PR 4)를 전투 규칙에 넣었다. `claude/3d-battle`에 합쳤고, 3D 게임(`main3d.gd`의 `READY`)에서는 검사, 고블린 전사, 경계 초소(`game/view3d/post_model.gd`), 불벼락(`battle_view.gd`의 `_bolt`)을 낼 수 있다. 나머지 넷은 3D 모델이 생기면 `READY`에 더한다. 합치면서 고친 것: 다리 앞 건물을 돌아가던 유닛이 강물에 들어가던 문제(`movement.gd`의 `_dry`, `tower_avoidance.gd`). 폭 3칸 이하 다리 바로 앞 두 칸에는 건물을 못 세운다(`commands.gd`의 `_blocks_bridge`, 거절 이유 `bridge`; 코디네이터가 고른 규칙이라 감독님이 바꾸실 수 있음). 건물이 여럿 겹치면 `tower_avoidance.gd`의 `_around_all`이 전체를 돌아가는 가장 짧은 길을 찾는다. 남은 점: 큰 유닛(오우거)을 초소, 탑, 맵 끝 사이 좁은 자리에 놓으면 초소가 사라질 때까지 갇힌다. 이때 view3d_checks 1376, run_tests 1361, 실패 0.
- 데이터: 카드의 비용·종류·종족·키워드·효과는 `game/data/cards/cards.json`, 몸과 공격은 `game/data/units/<id>.json`. `card_def_loader.gd`의 `load_card(id, ...)`가 둘을 합친다. 규칙은 `game/sim/card_rules.gd`(필드와 검사), `card_effects.gd`(도발, 대열, 오라, 관통, 주문).
- 임시 값: 새 유닛 다섯의 공격 시간, 걷는 속도, 크기와 경계 초소의 체력 700, 피해 50. 모션이 생기면 `prototype` 대신 그림의 시간을 쓴다.
- 읽는 기준: "곁"은 2칸. 싸우던 적은 하던 공격을 마친 뒤 도발에 끌린다. 성은 도발에 끌리지 않는다. 초소가 둘이어도 공격 +2는 한 번만 붙는다. 비행은 아직 규칙에 없다.
- 화면 연결: `DemoUnits.cards()`에서 `CardDefLoader.load_card`를 쓴다. 카드를 놓을 수 있는지는 `arena.is_deploy_tile` 대신 `sim.play_problem(team, card_id, x, y)`로 묻는다(주문은 어디든, 건물은 다른 건물과 겹치면 `occupied`). 새 이벤트는 `spell`(x, y, radius), `expired`(초소 수명 끝), 관통으로 넘어간 `hit`의 `pierce`. 주문의 `hit`은 `attacker`가 0이다. 칼잡이는 `spawn`이 두 번 온다. 건물은 `entity.building`이다. 테스트(맵 4종 위에서): run_tests 1147(새 묶음 `suite_cards.gd`), view_smoke 134, view_checks 587, view_art 490, view3d_checks 1289, 실패 0. 검사와 고블린 전사만 싸운 6판은 바꾸기 전과 이벤트까지 같다.

- `game/view3d/`가 실제 sim 좌표와 상태를 읽는다. 440×956 HUD 안에 1320×2016 전장을 표시한다. 기본은 고정 카메라, 실행 인자 `-- low`는 낮은 각도, 디버그 `-- orbit`은 우클릭 드래그다.
- 실행은 Git Bash에서 `bash ../3d_test/godot.sh 150 --log-file ../3d_test/out2/logs/play.log res://game/main3d.tscn`. 검사는 같은 실행기로 `--headless --script res://game/tests/view3d_checks.gd`를 사용한다.
- `tools/record_battle3d.gd`의 game / low / bench / proof로 시연 프레임, 부하 측정, 배치와 승패 화면을 확인한다. 결과는 저장소 밖 `../3d_test/out2/`와 `REPORT_B.md`. 아이폰 실기 성능은 미확인이다. 12-23 검사 결과: view3d_checks 873, run_tests 733, view_smoke 134, view_checks 583, view_art 490 모두 통과.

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
- 도트 실시간 카드 대전. 8장 덱, 덱 8장이 모두 손에 있고 돌아간다. 낸 카드는 자리를 지키며 비용 1당 3초(60틱) 쉰 뒤 다시 쓴다(8장 회전은 12-23 감독님 결정, 3초는 시험값으로 `game/match/deck_ring.gd`의 `TICKS_PER_MANA` 한 곳에서 바꾼다), 마나 최대 10. 3D 전투에만 적용했고, 예전 2D 시작 화면(`game/main.tscn`)은 손패 4장 + 다음 1장 그대로다.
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

### 1번. [PR #1](https://github.com/nsh5635/Deckhold/pull/1) 구현·검증 완료, 감독님 병합 대기

- 중형 반경 0.75칸, 다리 폭 3칸. 고블린 돌기는 공격자 중심에서 재므로 몸 반경 증가분 6도트를 더해 32도트로 보정했다.
- 다리 시험에서만 피해를 1 → 100으로 바꿔 옆 성 앞 대기열을 해소했다. 249틱에 8명 모두 건넜고 물 침범은 없었다.
- Windows Godot 4.7.2에서 run_tests 733, view_smoke 134, view_checks 582, view_art 490 모두 통과. 일부 실행 종료 시 ObjectDB 누수와 리소스 3개 사용 중 메시지가 남는다.
- [다리 충돌 원](shots/02b_crowd_collision_rings.png) 101틱에 다리 주변 6명, 판정 겹침 0. 그림 일부는 가려지며 209틱에는 판정 겹침 14/256칸(약 1.3도트)이 관측됐다.
- 병합 후 2번부터 진행한다.

### 2번. `tools/spec_check.py`를 96캔버스 기준으로 (시작 안 함)
- 지금은 48캔버스·키 28~36 규칙이라 게임에 쓰는 유닛 그림이 전부 실패한다.
- 96×96 프레임, 체급별 키 36/48/57/66/90(중형 48)으로 바꾼다. 색 규칙(유닛 0~63, 이펙트 fx16)은 유지한다.
- 숫자만 바꿔서는 통과하지 않는다. 걸리는 점이 두 가지 더 있다.
  - "테두리의 90% 이상이 가장 어두운 색" 규칙에도 걸린다(지금 측정으로 검사 약 74%, 고블린 약 59%). 그림은 이미 감독님이 본 것이니 그림을 고치지 말고, 규칙을 어떻게 할지 안을 내어 감독님께 묻는다.
  - 유닛 폴더의 `*_fx.png`는 이펙트라 `fx` 규칙으로 검사해야 한다.
- 웅크린 동작은 첫 장의 키가 작을 수 있으니 키를 어느 동작에서 잴지도 정한다(대기 그림 권고).
- `tools/selftest_spec.py`와 `tools/README.md`도 같이 고친다.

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
- `tools/spec_check.py`의 유닛 규칙이 아직 48캔버스·키 28~36이라 96캔버스 유닛은 실패로 나옴. 96캔버스·체급별 키로 고쳐야 함(4장 2번).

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
