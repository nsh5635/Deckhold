# game/view — 보기(렌더링)

**단일 책임:** sim 상태를 읽어 화면(스프라이트·타일·이펙트·사운드 재생)으로 그린다. 게임 규칙을 결정하지 않는다. sim을 읽기만 하고 직접 수정하지 않는다.

## 의존 방향 규칙

```
ui -> view -> sim -> data
```

- 화살표 방향으로만 참조한다. 거꾸로(예: sim -> view) 참조 금지.
- `sim`은 `Node`, 렌더링, 오디오를 절대 참조하지 않는다 (순수 로직, 헤드리스 테스트 가능).
- 색은 전부 master68 팔레트 안에서만 (`view_colors.gd`, 검사: `tests/view_checks.gd`). 반투명 없음: 유령·그림자는 체크무늬 디더.

## 화면 배치 (440x956, 아이폰 17 Pro Max 1/3)

| y | 내용 |
|---|---|
| 0~61 | 상태 표시줄·다이내믹 아일랜드 (중요한 것 없음) |
| 62~85 | 위 HUD 한 줄: 남은 시간, 적 마나, 다리 주인, 틱 |
| 86~757 | 경기장 18x28칸 x 24px = 432x672 (칸 수는 sim 설정에서 읽음) |
| 758~921 | 손패: 다음 카드 + 카드 4장 + 마나 10칸 |
| 922~955 | 홈 인디케이터 영역 (누를 것 없음) |

## 파일 지도

| 파일 | 책임 |
|---|---|
| `layout.gd` | 화면 배치, 고정소수점↔픽셀 변환. 칸 수는 `configure(sim.config)` |
| `view_colors.gd` / `palette.gd` | view가 쓰는 색 이름(모두 master68) / master68 읽기·회색 처리 |
| `battle_clock.gd` | sim을 20Hz 고정 틱으로 돌림, 보간용 `alpha` 제공 |
| `battle_view.gd` | 레이어 구성 + sim 이벤트(`tick_finished`) 분배. sim을 절대 수정하지 않음 |
| `arena_view.gd` / `bridge_flags_view.gd` / `deploy_area_view.gd` | 지형 / 다리 소유 깃발 / 카드 선택 중 소환 가능 구역 점선 |
| `unit_view.gd` / `unit_anim.gd` | 유닛 그리기(발 기준점, 팀 방향 ne/sw + 좌우 뒤집기, fx 겹침, 별, 먼지, 죽음 동작) / sim 상태 → (동작 이름, 틱) 고르기 |
| `tower_view.gd` / `hp_bar.gd` | 탑(옆탑 72x96, 왕성 96x128) / 체력 막대 |
| `hit_feel.gd` / `hit_spark.gd` / `tower_shot.gd` / `screen_shake.gd` / `flash.gdshader` | 타격감 / 한 번 재생 효과(불꽃·먼지) / 탑 사격 선 / 화면 흔들림 / 흰 번쩍임(f5f5eb) |
| `art/sprite_provider.gd` | **교체 지점**: `clip(종류, 팀, 방향, 동작, 뒤집기, 공격정의)`, `portrait()` 인터페이스 |
| `art/file_sprite_provider.gd` + `art/unit_clip.gd` | 실제 그림: `game/art/units/<id>/unit.json` + 띠 PNG를 잘라 씀, 뒤집기는 Image.flip_x(픽셀 그대로). 없는 동작은 같은 그림 안의 대체(넉백→맞기→대기 등), 방향 전체가 모자라면 코드 그림. 한 번만 기록 |
| `art/procedural_sprite_provider.gd` + `*_painter.gd`, `tower_art.gd`, `fx_art.gd`, `dither.gd` | 코드로 그린 임시 도트, 디더 유령·그림자, 회색 카드 그림 |
| `hud/hud_view.gd` | 위 HUD + 아래 영역 배경, 결과 띠 연결 |
| `hud/hand_layout.gd` / `hud/card_hand_view.gd` / `hud/mana_bar_view.gd` | 손패 배치 / 카드 4장 + 다음 카드(밀려 들어오는 움직임, 마나 부족 시 회색) / 마나 10칸 |
| `hud/result_banner.gd` / `hud/pixel_font.gd` | 승리·패배·무승부 띠 (Galmuri 4배 정수 확대) / Galmuri 12px |
| `debug/collision_overlay.gd` / `debug/step_marker_overlay.gd` | 디버그: sim 충돌 원 / 걸음마다 땅에 남기는 표시 (증거용, 평소엔 안 씀) |
| `demo/` | **데모 전용**: `game/data/units` 로더로 만든 유닛 정의·덱, 정해진 패턴으로 유닛을 내는 상대 (AI 아님) |

동작 동기: 그림은 sim 상태에서 바로 고른다 (`unit_anim.gd`). 공격 = 공격 동작의 `phase_elapsed` 틱, 쓰러짐/일어남/넉백 = `status_elapsed`, 걷기 = `walk_elapsed - 1`. 프레임은 `unit.json`의 장별 틱 길이로 찾으므로 타격 장은 항상 sim 타격 틱에 화면에 있다 (`tests/view_art.gd`, `tests/view_smoke.gd`). 걸음 단위로 움직이는 유닛은 보간하지 않는다(발 미끄러짐 없음).

방향: 아래 플레이어(팀 0, 파랑) = `ne`, 위(팀 1, 빨강) = `sw`. 진행 방향이 반대쪽이면 좌우 뒤집은 그림.

```bash
godot --headless --path . --script res://game/tests/view_smoke.gd    # view가 sim 해시를 바꾸지 않는지 + 프레임 동기 + 카드 입력
godot --headless --path . --script res://game/tests/view_checks.gd   # 배치·안전 영역·팔레트(실제 그림 포함)·하드코딩 검사·결과 띠
godot --headless --path . --script res://game/tests/view_art.gd      # 모든 공격의 타격 장 = 타격 틱, 걷기 장 = 걸음 틱, 뒤집기 픽셀 일치, 방향·대체
xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://game/tests/view_stage_shots.gd  # 연출 근접 샷 + 크기 비교(scale_*)
xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://game/tests/view_shots.gd  # docs/shots/
```
