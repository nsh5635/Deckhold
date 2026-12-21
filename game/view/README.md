# game/view — 보기(렌더링)

**단일 책임:** sim 상태를 읽어 화면(스프라이트·타일·이펙트·사운드 재생)으로 그린다. 게임 규칙을 결정하지 않는다. sim을 읽기만 하고 직접 수정하지 않는다.

## 의존 방향 규칙

```
ui -> view -> sim -> data
```

- 화살표 방향으로만 참조한다. 거꾸로(예: sim -> view) 참조 금지.
- `sim`은 `Node`, 렌더링, 오디오를 절대 참조하지 않는다 (순수 로직, 헤드리스 테스트 가능).

## 파일 지도 (첫 전투 화면, 임시 도트)

| 파일 | 책임 |
|---|---|
| `layout.gd` | 화면 배치(440x956, 경기장 18x32칸 x24px, x=4, y=88) · 고정소수점↔픽셀 변환 |
| `view_colors.gd` | view가 쓰는 색 상수 (팔레트 파일은 아직 읽지 않음) |
| `battle_clock.gd` | sim을 20Hz 고정 틱으로 돌림, 보간용 `alpha` 제공 (화면 효과와 무관) |
| `battle_view.gd` | 레이어 구성 + sim 이벤트(`tick_finished`) 분배. sim을 절대 수정하지 않음 |
| `arena_view.gd` / `bridge_flags_view.gd` | 지형(잔디·강·다리·배치 구역 표시) / 다리 소유 깃발 |
| `unit_view.gd` / `tower_view.gd` / `hp_bar.gd` | 유닛(보간·걷기·공격 프레임 동기·그림자·Y정렬) / 탑 / 체력 막대 |
| `hit_feel.gd` / `hit_spark.gd` / `screen_shake.gd` / `flash.gdshader` | 타격감: 히트스톱·흰 번쩍임·밀림 / 불꽃 / 화면 흔들림 |
| `art/sprite_provider.gd` | **교체 지점**: `get_frames(unit_kind, team)` 인터페이스 |
| `art/procedural_sprite_provider.gd` + `*_painter.gd`, `tower_art.gd`, `fx_art.gd` | 코드로 그린 임시 도트 |
| `hud/hud_view.gd`, `hud/pixel_font.gd` | 상단 틱·시간·다리 소유, 하단 마나 10칸 (Galmuri 12px) |
| `demo/` | **데모 전용**: 임시 유닛 수치, 정해진 패턴으로 고블린을 내는 상대 (AI 아님) |

공격 동기: `attack_start` 틱을 0으로, 준비(windup) 동안 0~1번 프레임, `hit` 틱에 2번(세 번째) 프레임, 이후 3~5번.

```bash
godot --headless --path . --script res://game/tests/view_smoke.gd   # view가 sim 해시를 바꾸지 않는지 + 프레임 동기
xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://game/tests/view_shots.gd  # docs/shots/ 스크린샷
```
