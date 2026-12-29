# 덱홀드 카드 탁자 (Godot 4.7)

웹 시험판(`prototype/table3d`, 규칙 `prototype/card_table/sim.js`)을 고도로 옮긴 게임입니다.
위 폴더의 옛 게임과는 따로 열리는 프로젝트입니다. 화면 기준은 아이폰 17 프로맥스 세로(440×956)이고, 다른 폰과 접는 폰과 패드는 `ui/screen_fit.gd`가 맞춥니다.

    godot --headless --path table --import     # 처음 한 번
    godot --path table                         # 하기

| 폴더 | 내용 |
|---|---|
| `sim/` | 규칙. 화면을 모름. 1초에 20번 |
| `data/` | 카드, 땅, 숫자. `tools/export_rules.cjs`가 웹 규칙에서 뽑음 |
| `view/` | 탁자, 땅, 유닛, 효과, 카메라 |
| `ui/` | 손패, 단추, 창. 전투 전 화면은 `title_view`(첫 화면), `lobby_view`(로비), `versus_view`(상대), `deck_view`(덱), `book_view`(캐릭터, 도감), `menu_view`(아래 메뉴). 로비는 `hall_scene`(움직이는 배경), `fan_view`(돌아가는 덱), `lobby_head`(레벨, 금화, 보석), `nav_bar`(아래 메뉴)로 나뉨. 고른 덱과 상대는 `choice`, 레벨과 금화와 기록과 가진 카드는 `profile`이 기억함. 상점은 `shop_view`, 팩 여는 장면은 `pack_view`(빛 가루 `sparks`, 장미창 `rose_window`), 확률표는 `odds_sheet`, 내 덱의 카드 바꾸기는 `swap_sheet`. 고딕 틀과 금빛 단추는 모두 `goth`가 그림 |
| `units/` | 캐릭터. **폴더만 넣으면 들어감** ([units/README.md](units/README.md)) |
| `shaders/`, `art/`, `fonts/` | 빛과 재질, 그림, 글꼴(Pretendard, 제목의 Almendra, 머리말의 Song Myung, 셋 다 OFL) |

- 빛은 `shaders/light.gdshaderinc`에서 직접 셈합니다. 이 렌더러는 화면 색으로 빛을 더해서, 그대로 두면 하얗게 뜹니다.
- 카메라 범위(위아래 10°~66°, 좌우 15°, 거리 0.6~1.2배)는 `view/camera_rig.gd` 맨 위에 있습니다.

- 지금 규칙: 2분, 마지막 40초 마나 2배, 땅이 많으면 승리, 같으면 1분 연장(마나 3배). 땅은 열 가지, 덱마다 다섯 장. 땅 한 장마다 마나가 15% 빨리 차고, 가운데 땅은 먼저 놓는 쪽이 가짐. 웹 규칙에 없는 것은 `tools/export_rules.cjs`에 따로 적혀 있고, 30판 검사에는 쓰이지 않습니다.

## 그림과 모델 만들기

| 도구 | 만드는 것 |
|---|---|
| `tools/models.py` (`prop_models.py`, `land_models.py`) | 성, 다리, 탁자 물건, 새 땅 다섯 가지 (Blender의 bpy) |
| `tools/painted_lands.py <콘셉트 그림>` | 시작 화면 그림과 땅 카드 그림. 감독님이 고르신 "마법 카드 탁자" 그림에서 오림 |
| `tools/cards/make_cards.py <글꼴 폴더>` | 카드 55장의 완성 그림. 큰 것(`full`)은 로비와 카드 보기, 작은 것(`face`)은 손패와 목록에 씀. 이름과 숫자는 `data/rules.json`, 짧은 말과 이야기는 `tools/cards/words.json`. **카드 숫자나 설명을 바꾸면 다시 뽑아야 하고**, 잊으면 검사가 알려 줌 |
| `tools/goth_art.py` | 고딕 틀, 아래 메뉴 아이콘과 그 빛, 카드팩, 종족 문양 `art/goth`, 제단 배경, 카드 뒷면. 문양의 원본은 `tools/cards/frame/signs.svg` |
| `tools/icons.py` | 화면의 선 아이콘 `art/icons` |
| `tools/card_paintings.py` | 마법과 부여마법 카드 그림의 바탕 |
| `tools/cut_heroes.py` | 승리와 패배 장면에 쓰는 캐릭터 그림 `units/<카드>/hero.webp` (저장소에 넣지 않음) |

## 바꾸기 쉬운 곳

| 파일 | 내용 |
|---|---|
| `data/rewards.json` | 처음 가진 것, 이기고 질 때 받는 금화, 경험치, 보석, 트로피, 레벨마다 필요한 경험치 |
| `data/shop.json` | 카드 등급, 등급이 나올 확률, 팩 값, 보석과 금화 상품, 처음 받는 덱. **등급, 확률, 값은 모두 초안이고 실제 결제는 없음** |
| `data/blows.json` | 맞는 느낌: 무기마다 나는 소리, 밀리는 거리, 기우는 각도, 하얗고 붉게 물드는 정도, 때린 쪽의 반동 (보이는 것만, 규칙의 자리는 그대로) |
| `data/sounds.json` | 소리마다 어느 파일을, 얼마나 크게, 한꺼번에 몇 개까지 내는지 |
| `data/buzz.json` | 팩을 열 때의 진동: 언제, 얼마나 길고 세게 |
| `data/menus.json` | 컬렉션, 시즌, 소셜, 출석, 이벤트, 트로피 길에 놓인 줄. `go`가 없으면 "준비 중" |
| `data/news.json` | 뉴스와 공지, 새 것이 위 |

소리는 `ui/sound.gd`가 냅니다. `Sound.play("이름")`은 효과음, `Sound.tune("이름")`은 음악이고, 단추 소리는 저절로 납니다. `audio/`의 파일은 `tools/sounds.py <원본 폴더>`로 만듭니다(예전 게임 RealmBlitz의 `sfx`, `music`, Higgsfield로 만든 것). 유튜브 오디오 라이브러리 곡인 `intro_bgm`, `loading_bgm`, `battle_bgm`은 넣지 않습니다. 로비 음악 `hall`은 새 고딕 음악이 나올 때까지 쓰는 임시입니다.

진동은 안드로이드의 `VIBRATE` 권한을 쓰고, 설정에서 끌 수 있습니다.

## 언어

한국어, 영어, 일본어, 중국어 간체와 번체(대만)로 할 수 있고, 처음에는 휴대폰의 언어를 따릅니다. 설정의 "언어"에서 바꿉니다. 코드와 데이터는 모두 한국어로 쓰고, `ui/words.gd`가 `data/tongues/words.json`에서 다른 언어의 말을 찾습니다.

- **화면의 말을 새로 쓰거나 고치면** `words.json`에 같은 한국어를 열쇠로 네 언어의 말을 적습니다: `"한국어": [영어, 일본어, 간체, 번체]`. 숫자가 들어가는 말은 코드에서 `Words.of("카드 %d장") % n`처럼 씁니다. 빠뜨리면 검사가 알려 줍니다.
- 그다음 `tools/fonts.py <Noto 글꼴 폴더>`를 다시 돌립니다. 게임에 쓰인 글자만 담은 글꼴 `fonts/{ja,cn,tw}_*.otf`을 만듭니다.
- 카드 그림의 말은 `tools/cards/words.<언어>.json`에 있고 `tools/cards/make_cards.py <글꼴 폴더> tongue=en`처럼 언어마다 뽑습니다. 그림 전체가 아니라 글자가 있는 띠만 `art/cards/<언어>/`에 저장해 한국어 카드 위에 겹칩니다(언어마다 약 2.4MB). 새 띠의 `.import`에서는 `lossy_quality`를 0.75로 둡니다.
- 화면 확인: `tests/shots.gd -- <폴더> tongue=ja lobby shop …`

번역은 Claude가 한 것이고 원어민이 보지 않았습니다.

## 검사

    for i in 0 1 2 3; do godot --headless --path table -s tests/run_tests.gd -- $i/4 & done; wait
    xvfb-run -s "-screen 0 880x1912x24" godot --path table --rendering-driver opengl3 --resolution 880x1912 -s tests/shots.gd -- <폴더>

첫 줄은 웹 규칙으로 둔 30판을 똑같이 두어 매 순간이 같은지 봅니다. 웹 규칙이 바뀌면
`node table/tools/export_rules.cjs <sim.js>`로 숫자와 30판을 다시 뽑고 `sim/match_sim.gd`를 맞춥니다.

## 안드로이드 앱

    DECKHOLD_KEY=<열쇠 파일> DECKHOLD_KEY_USER=<이름> DECKHOLD_KEY_PASS=<암호> table/tools/android/build.sh <저장소 밖 새 폴더>

`DECKHOLD.apk`는 휴대폰(arm64)용입니다. 끝에 `emulator`를 붙이면 컴퓨터의 가상 폰(x86_64)용 `DECKHOLD_emulator.apk`가 나옵니다. 서명 열쇠는 저장소에 넣지 않습니다.
모델이 들어 있으니 누구나 받는 곳에는 올리지 않습니다.

### 노트북에서 바로 해 보기

    table/tools/windows/build.sh <저장소 밖 새 폴더>

가상 폰 없이 창으로 켜지는 `DECKHOLD.exe` 하나가 나옵니다. 같은 게임이고, 폰에서 어떻게 도는지는 안드로이드 앱으로 봐야 합니다.

### 무게

    xvfb-run -s "-screen 0 440x956x24" godot --path table --rendering-driver opengl3 --resolution 440x956 -s tests/weight.gd

화면마다 메모리, 그림 메모리, 삼각형 수, 걸린 시간을 적습니다. 가볍게 지키는 법:

- 탁자 위 3D 그림은 `compress/mode=2`(그래픽 칩이 바로 읽는 압축)로 들여옵니다. `mode=1`은 파일은 작아도 메모리를 8배 쓰고, 여는 데 오래 걸립니다.
- 새 모델은 `tools/slim.mjs`로 삼각형을 줄입니다. 캐릭터 하나에 7천~1만 개면 충분합니다.
- 첫 화면이나 로비 같은 큰 그림은 `preload`하지 않고 `Page.art()`로, 그 화면이 보일 때만 불러옵니다.

## 아이폰에서 열기

    table/tools/web/build.sh <저장소 밖 새 폴더>

`site/` 안의 파일을 감독님만 열리는 아티팩트에 올립니다. 모델이 들어 있으니 누구나 보는 곳에는 올리지 않습니다.

`xvfb-run -s "-screen 0 440x956x24" godot --path table --rendering-driver opengl3 --resolution 440x956 -s tests/taps.gd`는
첫 화면에서 로비, 덱, 상대, 전투, 다시 상대까지, 그리고 상점과 팩 열기와 덱 짜기의 단추를 실제로 눌러 봅니다. 끝에 `-- pages`, `-- cards`, `-- match`를 붙이면 한 부분만 봅니다(동시에 돌릴 때는 `XDG_DATA_HOME`을 따로 줍니다).

캐릭터를 넣은 뒤에는 `tests/cast.gd`로 모든 동작을 한 장에 늘어놓아 봅니다(빨간 점이 무기 끝).
