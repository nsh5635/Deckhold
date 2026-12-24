# 덱홀드 카드 탁자 (Godot 4.7)

웹 시험판(`prototype/table3d`, 규칙 `prototype/card_table/sim.js`)을 고도로 옮긴 게임입니다.
위 폴더의 옛 게임과는 따로 열리는 프로젝트입니다. 화면 기준은 아이폰 17 프로맥스 세로(440×956).

    godot --headless --path table --import     # 처음 한 번
    godot --path table                         # 하기

| 폴더 | 내용 |
|---|---|
| `sim/` | 규칙. 화면을 모름. 1초에 20번 |
| `data/` | 카드, 땅, 숫자. `tools/export_rules.cjs`가 웹 규칙에서 뽑음 |
| `view/` | 탁자, 땅, 유닛, 효과, 카메라 |
| `ui/` | 손패, 단추, 창 |
| `units/` | 캐릭터. **폴더만 넣으면 들어감** ([units/README.md](units/README.md)) |
| `shaders/`, `art/`, `fonts/` | 빛과 재질, 그림, 글꼴(Pretendard, OFL) |

- 빛은 `shaders/light.gdshaderinc`에서 직접 셈합니다. 이 렌더러는 화면 색으로 빛을 더해서, 그대로 두면 하얗게 뜹니다.
- 카메라 범위(위아래 10°~66°, 좌우 15°, 거리 0.6~1.2배)는 `view/camera_rig.gd` 맨 위에 있습니다.

## 검사

    for i in 0 1 2 3; do godot --headless --path table -s tests/run_tests.gd -- $i/4 & done; wait
    xvfb-run -s "-screen 0 880x1912x24" godot --path table --rendering-driver opengl3 --resolution 880x1912 -s tests/shots.gd -- <폴더>

첫 줄은 웹 규칙으로 둔 30판을 똑같이 두어 매 순간이 같은지 봅니다. 웹 규칙이 바뀌면
`node table/tools/export_rules.cjs <sim.js>`로 숫자와 30판을 다시 뽑고 `sim/match_sim.gd`를 맞춥니다.

## 아이폰에서 열기

    table/tools/web/build.sh <저장소 밖 새 폴더>

`site/` 안의 파일을 감독님만 열리는 아티팩트에 올립니다. 모델이 들어 있으니 누구나 보는 곳에는 올리지 않습니다.

캐릭터를 넣은 뒤에는 `tests/cast.gd`로 모든 동작을 한 장에 늘어놓아 봅니다(빨간 점이 무기 끝).
