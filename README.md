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
| `game/data/` | 카드·유닛·맵 등 정적 데이터 정의 |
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
