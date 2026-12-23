# Deckhold

별 스튜디오(Byeol Studio)의 세로형 모바일 카드·디펜스 게임. **Godot 4.7.2**, 순수 GDScript.

- 화면 기준: 아이폰 17 Pro Max(1320x2868)의 정확히 1/3인 **440x956** 내부 해상도, 정수 배율 픽셀 퍼펙트.
- 렌더러: GL Compatibility (웹·저사양 안드로이드 대응).
- **이 저장소에는 Lua 코드가 없다.** Lua·변환기·이전 프로젝트(realmblitz) 코드 복사 금지. 모든 로직은 네이티브 GDScript로 새로 작성한다.

## 폴더 지도

| 폴더 | 책임 |
|---|---|
| `game/main.tscn`, `main.gd` | 진입 씬 (현재는 18x32 격자 점검 화면) |
| `game/sim/` | 순수 게임 규칙·시뮬레이션 (Node/렌더링/오디오 금지) |
| `game/data/` | 카드·유닛·맵 등 정적 데이터 정의 (`data/units/<id>.json` + `unit_def_loader.gd`: 타이밍은 그림의 `unit.json`에서. 카드의 비용·종류·종족·키워드·효과는 `data/cards/cards.json` + `card_def_loader.gd`) |
| `game/view/` | sim 상태를 화면으로 그리기 |
| `game/input/` | 입력 → 명령 데이터 변환 |
| `game/ai/` | 적 AI (명령 결정) |
| `game/ui/` | HUD·메뉴·폰트 |
| `game/meta/` | 저장·덱·해금 등 판 바깥 진행 |
| `game/tests/` | 헤드리스 테스트 |
| `tools/` | 개발 보조 스크립트 |

의존 방향: `ui -> view -> sim -> data`. `sim`은 `Node`·렌더링·오디오를 절대 참조하지 않는다.

## 실행

```bash
godot --headless --path . --import      # 최초 1회 리소스 임포트
godot --path .                          # 실행 (창 440x956)
godot --headless --path . --quit-after 5  # 스모크 테스트
```

## 테스트

```bash
godot --headless --path . --script res://game/tests/run_tests.gd        # sim + 매치 + 공격 패턴 + 그림/데이터 타이밍 잠금
godot --headless --path . --script res://game/tests/run_one_suite.gd -- suite_patterns   # 한 묶음만
godot --headless --path . --script res://game/tests/view_smoke.gd
godot --headless --path . --script res://game/tests/view_checks.gd
godot --headless --path . --script res://game/tests/view_art.gd
```

## 유닛 데이터 (공격 패턴)

`game/data/units/<id>.json`에는 체력·사거리·피해·공격 순환·넉백 거리처럼 **규칙**만 쓴다. 전체 틱, 타격 틱, 쓰러짐·일어남·넉백 길이, 걸음 간격·속도 같은 **타이밍은 쓰지 않는다**: `unit_def_loader.gd`가 `game/art/units/<id>/unit.json`에서 가져와 합친다(같은 값을 다시 적으면 그림과 같아야 하고, 다르면 오류). `suite_unit_data.gd`가 그림 파일에서 직접 다시 계산해 정의와 비교하므로 그림과 sim이 어긋나면 테스트가 실패한다.

- `attacks.<이름>`: `clip`(그림 동작), `damage`(타격마다 또는 하나), `heavy_hits`(넉백 타격 번호), `loops`(반복 동작, 예: 회전 3바퀴), `area_radius_px`(주변 적 모두 타격), `drift_px_per_tick`(공격 중 앞으로 이동), `armor`(강타에 끊기지 않음), `follow_up`(끝난 뒤 강제 상태: `fall`(받는 피해 `damage_taken_pct`, `hold_ticks`만큼 더 누움) → `getup`)
- `attack_cycle`: 공격마다 차례로 쓸 공격 (검사 `attack, attack, special`, 고블린 전사 `attack, smash, spin`) — 난수 없음
- `knockback`: 이 유닛의 강타가 미는 거리(px)와 틱. 상대가 더 크면(반지름) 밀리지 않음
- `states.knockback`: 밀려난 쪽의 넉백 상태 길이(그림의 knockback 동작), 이어지는 상태(`then`)
