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
| `ui/` | 손패, 단추, 창. 전투 전 화면은 `opening_view`(첫 튜토리얼 뒤 오프닝 영상, 그때는 건너뛸 수 없고 로비의 다시보기에서만 누르면 닫힘, art/scene/opening.ogv, 저장소에는 없고 없으면 건너뜀), `lobby_view`(로비), `seek_view`(상대 찾기), `deck_view`(덱), `album_view`(컬렉션: 덱과 종족 도감), `book_view`(이기는 법), `menu_view`(아래 메뉴). 로비는 `hall_scene`(움직이는 배경), `fan_view`(돌아가는 덱), `lobby_head`(레벨, 금화, 보석), `nav_bar`(아래 메뉴)로 나뉨. 고른 덱과 상대는 `choice`, 레벨과 금화와 기록과 가진 카드는 `profile`이 기억함. 상점은 `shop_view`, 팩 여는 장면은 `pack_view`(빛 가루 `sparks`, 장미창 `rose_window`), 확률표는 `odds_sheet`, 내 덱의 카드 바꾸기는 `swap_sheet`. 고딕 틀과 금빛 단추는 모두 `goth`가 그림 |
| `units/` | 캐릭터. **폴더만 넣으면 들어감** ([units/README.md](units/README.md)) |
| `shaders/`, `art/`, `fonts/` | 빛과 재질, 그림, 글꼴(Pretendard, 제목의 Almendra, 머리말의 Song Myung, 셋 다 OFL) |

- 빛은 `shaders/light.gdshaderinc`에서 직접 셈합니다. 이 렌더러는 화면 색으로 빛을 더해서, 그대로 두면 하얗게 뜹니다.
- 카메라 범위(위아래 10°~66°, 좌우 15°, 거리 0.6~1.2배)는 `view/camera_rig.gd` 맨 위에 있습니다.

- 지금 규칙: 2분, 마지막 40초 마나 2배, 땅이 많으면 승리, 같으면 1분 연장(마나 3배). 땅은 열다섯 가지, 덱은 16장(유닛과 주문 10, 부여마법 4, 땅 2). 땅 한 장마다 마나가 15% 빨리 차고, 가운데 땅은 먼저 놓는 쪽이 가짐. 웹 규칙에 없는 것은 `tools/export_rules.cjs`에 따로 적혀 있고, 30판 검사에는 쓰이지 않습니다.
- 마법은 두 가지다(2027-01-01): 공격 마법(불벼락, 눈보라, 번개 폭풍, 대지진, 회오리바람)은 전장의 적 모두에게, 부여마법은 우리 유닛 모두에게. 한 번 누르면 나가고 한 판에 한 번뿐이다(`data/rules.json`의 `whole`, `cast`). 카드가 사라지는 모습은 `ui/spent_view.gd`, 전장 효과는 `view/magic_show.gd`, 용이 카드를 찢고 나오는 모습은 `ui/dragon_rise.gd`(그림 `units/<용>/rise.webp`는 저장소에 없음).

## 그림과 모델 만들기

| 도구 | 만드는 것 |
|---|---|
| `tools/models.py` (`prop_models.py`, `land_models.py`) | 성, 다리, 탁자 물건, 아직 옛 모습인 땅 (Blender의 bpy) |
| `../prototype/gpt_land/` | 땅의 3D. GPT가 쓴 코드를 `bake_land.py`가 `art/land/`의 모양과 그림으로 굽습니다. 땅 뒤에서 싸움이 나면 높은 것들이 낮아집니다(`view/lands_view.gd`, `shaders/land.gdshader`의 bow) |
| `tools/painted_lands.py <콘셉트 그림>` | 시작 화면 그림과 땅 카드 그림. 감독님이 고르신 "마법 카드 탁자" 그림에서 오림 |
| `tools/cards/small.py` | 큰 카드를 반으로 줄인 `mid`. 컬렉션에서 카드 전체를 여러 장 보일 때 메모리를 아낌. 저장소에 없으므로 **유닛 그림을 넣은 뒤, 가져오기 전에 한 번 실행** |
| `tools/cards/make_cards.py <글꼴 폴더>` | 카드의 완성 그림. 큰 것(`full`)은 로비와 카드 보기, 작은 것(`face`)은 손패와 목록에 씀. 이름과 숫자는 `data/rules.json`, 짧은 말과 이야기는 `tools/cards/words.json`. **카드 숫자나 설명을 바꾸면 다시 뽑아야 하고**, 잊으면 검사가 알려 줌 |
| `tools/goth_art.py` | 고딕 틀, 아래 메뉴 아이콘과 그 빛, 카드팩, 종족 문양 `art/goth`, 제단 배경, 카드 뒷면. 문양의 원본은 `tools/cards/frame/signs.svg` |
| `tools/icons.py` | 화면의 선 아이콘 `art/icons` |
| `tools/card_paintings.py` | 마법과 부여마법 카드 그림의 바탕 |
| `tools/cut_heroes.py` | 승리와 패배 장면에 쓰는 캐릭터 그림 `units/<카드>/hero.webp` (저장소에 넣지 않음) |

## 바꾸기 쉬운 곳

| 파일 | 내용 |
|---|---|
| `data/rewards.json` | 처음 가진 것, 이기고 질 때 받는 금화, 경험치, 보석, 트로피, 레벨마다 필요한 경험치 |
| `data/foes.json` | 상대 찾기: 열 판에 일곱 판쯤 아슬아슬하게 이기도록, 이기면 다음 상대를 조금 세게 지면 약하게 함. 상대 덱의 전투력은 내 덱과 비슷하게, 계정 레벨 30 전에는 전설 없이 |
| `data/arena.json` | 연습 아레나 다섯 단계: 빌려주는 종족 덱, 상대, 전장(땅 3, 4, 5칸), 비슷하게 싸우다 이기게 하는 수(`close`), 첫 승리의 보상(금화, 페어리 가루)과 카드팩 두 개, 성문 수비대(`guard`), 도움 없이 싸우는 단계(`hard`), 일반 대전이 열리는 단계, 로비의 메뉴가 열리는 단계(`gates`, `ui/gate`가 잠금을 그림). 손을 놓고 있으면 `hand_view`가 카드를 추천하고 7초 뒤 저절로 냄. 난이도 재기: `tests/weigh_arena.gd` |
| `data/ads.json` | 경기 뒤 광고를 보면 금화 두 배: 배수, 시험용 광고 자리(`ui/ad_page.gd`)의 시간. 진짜 광고는 `ui/ads.gd`의 `service`에 붙임. 출시할 때 `test`는 false |
| `data/growth.json` | 카드 레벨: 등급별로 드는 겹친 카드, 금화, 별. 세지는 폭은 `rules.json`의 `level_gain`. **초안** |
| `data/tongues/names.json` | 찾는 상대의 지어낸 이름, 네 언어. 고치면 `tools/fonts.py`를 다시 돌림 |
| `data/shop.json` | 카드 등급, 등급이 나올 확률, 팩 값, 보석과 금화 상품, 처음 받는 덱. **등급, 확률, 값은 모두 초안이고 실제 결제는 없음** |
| `data/blows.json` | 맞는 느낌: 무기마다 나는 소리, 밀리는 거리, 기우는 각도, 하얗고 붉게 물드는 정도, 때린 쪽의 반동 (보이는 것만, 규칙의 자리는 그대로) |
| `data/sounds.json` | 소리마다 어느 파일을, 얼마나 크게, 한꺼번에 몇 개까지 내는지 |
| `data/buzz.json` | 팩을 열 때의 진동: 언제, 얼마나 길고 세게 |
| `data/menus.json` | 컬렉션, 시즌, 소셜, 출석, 이벤트, 트로피 길에 놓인 줄. `go`가 없으면 "준비 중" |
| `data/news.json` | 뉴스와 공지, 새 것이 위 |
| `data/castles.json` | 캐슬 네 개의 이름, 레벨 올리는 데 드는 것, 상점 값. **초안** |
| `data/omens.json` | 마나가 빨라질 때 하는 말과 바람의 색 |
| `data/lessons.json` | 처음 한 판의 튜토리얼: 빌려주는 덱, 두 성의 체력(`wall`), 세 걸음, 보상. 카드팩은 주지 않음 |
| `data/tips.json` | 로비에 가끔 나오는 도움말과 그 시간 |
| `data/deeds.json` | 업적과 메달, 보석 보상. **초안** |
| `data/trial.json` | 시험판 스위치. `true`면 금화와 보석이 끝없고 모든 카드와 캐슬이 열립니다. **출시 전에 반드시 `false`** 전투 중 프레임 숫자(`ui/frame_count.gd`)도 시험판에서만 보입니다. (켜져 있으면 `DECKHOLD_TRIAL=yes` 없이는 앱이 만들어지지 않습니다) |

희귀 이상 카드가 나오는 장면은 `ui/entrance.gd`, 땅 위의 표시와 점령 고리는 `ui/land_marks.gd`, 땅의 큰 알림은 `ui/land_sign.gd`, 유닛 위의 효과 글씨는 `view/boons.gd`입니다. 여럿이 싸울 때는 `view/flair.gd`가 가까이 겹친 불빛을 줄이고 같은 유닛의 숫자를 합치며, 유닛이 다섯 이상 선 땅의 긴 글씨는 잠시 숨습니다. 함성은 `tools/sounds.py`가 목소리 없이 계산해서 만듭니다.

저장은 `ui/keeper.gd`가 합니다. 새 파일을 다 쓰고 읽어 본 뒤에 바꾸고, 앞의 것을 하나 남겨 둡니다.

소리는 `ui/sound.gd`가 냅니다. `Sound.play("이름")`은 효과음, `Sound.tune("이름")`은 음악이고, 단추 소리는 저절로 납니다. `audio/`의 파일은 `tools/sounds.py <원본 폴더>`로 만듭니다(예전 게임 RealmBlitz의 `sfx`, `music`, Higgsfield로 만든 것). 유튜브 오디오 라이브러리 곡인 `intro_bgm`, `loading_bgm`, `battle_bgm`은 넣지 않습니다. 로비 음악 `hall1`, `hall2`는 PixelLab으로 만든 고딕 곡이고 로비에 들어올 때마다 번갈아 나옵니다. 끝(`tools/sounds.py`의 `CIRCLES`)에서 `sounds.json`의 `back`초로 돌아가 끊기지 않게 돕니다.

진동은 안드로이드의 `VIBRATE` 권한을 쓰고, 설정에서 끌 수 있습니다.

## 언어

한국어, 영어, 일본어, 중국어 간체와 번체(대만), 프랑스어, 스페인어, 독일어로 할 수 있고, 처음에는 휴대폰의 언어를 따릅니다. 설정의 "언어"에서 바꿉니다. 코드와 데이터는 모두 한국어로 쓰고, `ui/words.gd`가 `data/tongues/words.json`에서 다른 언어의 말을 찾습니다.

- **화면의 말을 새로 쓰거나 고치면** `words.json`에 같은 한국어를 열쇠로 일곱 언어의 말을 적습니다: `"한국어": [영어, 일본어, 간체, 번체, 프랑스어, 스페인어, 독일어]`. 숫자가 들어가는 말은 코드에서 `Words.of("카드 %d장") % n`처럼 씁니다. 빠뜨리면 검사가 알려 줍니다.
- 그다음 `tools/fonts.py <Noto 글꼴 폴더>`를 다시 돌립니다. 게임에 쓰인 글자만 담은 글꼴 `fonts/{ja,cn,tw}_*.otf`을 만듭니다. 악센트 글자(é, ñ, ß)는 세 유럽 언어가 함께 쓰는 `fonts/lat_*.otf`에 있습니다.
- 카드 그림의 말은 `tools/cards/words.<언어>.json`에 있고 `tools/cards/make_cards.py <글꼴 폴더> tongue=en`처럼 언어마다 뽑습니다. 그림 전체가 아니라 글자가 있는 띠만 `art/cards/<언어>/`에 저장해 한국어 카드 위에 겹칩니다(언어마다 앱에서 약 5.5MB). 새 띠의 `.import`에서는 `lossy_quality`를 0.75로 둡니다.
- 화면 확인: `tests/shots.gd -- <폴더> tongue=ja lobby shop …`

스페인어는 스페인과 중남미에서 모두 통하는 말로 골랐습니다. 번역은 Claude가 한 것이고 원어민이 보지 않았습니다.

## 로그인

로그인하면 `profile.json`이 인터넷(Firebase)에도 보관되어 다른 기기에서 이어집니다. 하지 않아도 게임은 같습니다. `ui/sign_in.gd`(창과 때), `ui/cloud.gd`(Firebase), `ui/google_door.gd`(구글에게 누구인지 묻기)로 나뉩니다. 화면은 `SignIn.ask("google")`, `SignIn.state()`, `SignIn.one.changed`만 씁니다.

- 이 기기가 보지 못한 기록은 덮어쓰지 않습니다. 양쪽이 모두 바뀌었으면 사람에게 묻습니다. 바뀌기 전 기록은 `user://profile_before.json`에 하나 남습니다.
- 진동, 소리, 글씨 크기, 언어(`Cloud.HERE`)는 기기마다 따로입니다. 프로필에 이런 설정을 새로 넣으면 그 목록에도 넣습니다.
- 더 새로운 버전의 기록은 받지 않고 업데이트하라고 말합니다. 그래서 프로필의 칸을 바꾸면 `config/version`도 올려야 합니다.
- 어디에 보관하는지는 `data/cloud.json`에 있고 **저장소에 넣지 않습니다**: `{"project", "key", "desktop_id", "desktop_secret", "web_id"}`. 없으면 버튼은 "준비 중"입니다.
- 보관소의 규칙은 `tools/cloud/firestore.rules`입니다. 자기 기록만 읽고 쓸 수 있습니다. 기록은 기기가 보내므로 금화를 속여 적는 것까지 막지는 못합니다.

### 안드로이드의 로그인과 애널리틱스

`tools/android/google/template.sh`가 Godot의 빈 앱에 자바 부품 하나(구글 계정 창, 애널리틱스)를 넣어 `deckhold_template.apk`를 만듭니다. 구글의 내려받기(dl.google.com)와 안드로이드 SDK가 있는 컴퓨터에서 Godot, 부품, `cloud.json`의 키가 바뀔 때만 다시 만들면 됩니다. 앱은 `DECKHOLD_TEMPLATE=<그 파일> tools/android/build.sh …`로 만듭니다. 주지 않으면 로그인과 애널리틱스가 없는 앱이 됩니다. 두 파일 모두 저장소에 넣지 않습니다.

게임이 알리는 것은 `Tally.note`에 있습니다: `lesson_begin`, `lesson_end`, `match_end`, `pack_open`, `card_raise`, `castle_gain`, `castle_raise`, `login`. 이름이나 메일 주소는 보내지 않습니다. 시험판의 것에는 `trial=1`이 붙습니다. PC에서는 아무것도 보내지 않습니다.

검사: `python3 table/tests/fake_cloud.py 8765 & godot --headless --path table -s tests/net.gd -- 8765`

## 검사

    for i in 0 1 2 3; do godot --headless --path table -s tests/run_tests.gd -- $i/4 & done; wait
    xvfb-run -s "-screen 0 880x1912x24" godot --path table --rendering-driver opengl3 --resolution 880x1912 -s tests/shots.gd -- <폴더>

첫 줄은 웹 규칙으로 둔 30판을 똑같이 두어 매 순간이 같은지 봅니다. 그 뒤에 생긴 규칙(범위 넓히기, 돌며 다가가기, 죽을 때 능력, 인사)은 그동안 꺼 두고 따로 검사합니다. 웹 규칙이 바뀌면
`node table/tools/export_rules.cjs <sim.js>`로 숫자와 30판을 다시 뽑고(덱, 땅 2장, 새 규칙의 숫자는 `rules.json`에서 손으로 고쳤으니 덮어쓴 뒤 되돌립니다) `sim/match_sim.gd`를 맞춥니다.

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

휴대폰 브라우저에서도 열리게 하려면 저장소가 아니라 복사본에서 만듭니다. 복사본에 `tools/web/light.py`를 돌리고, 다시 가져온 뒤(`--import`), 복사본의 `tools/web/build.sh`를 돌립니다. 약 160MB이고 로그인은 되지 않습니다.

`site/` 안의 파일을 감독님만 열리는 아티팩트에 올립니다. 모델이 들어 있으니 누구나 보는 곳에는 올리지 않습니다.

`xvfb-run -s "-screen 0 440x956x24" godot --path table --rendering-driver opengl3 --resolution 440x956 -s tests/taps.gd`는
첫 화면에서 로비, 덱, 상대, 전투, 다시 상대까지, 그리고 상점과 팩 열기와 덱 짜기의 단추를 실제로 눌러 봅니다. 끝에 `-- pages`, `-- cards`, `-- match`를 붙이면 한 부분만 봅니다(동시에 돌릴 때는 `XDG_DATA_HOME`을 따로 줍니다).

캐릭터를 넣은 뒤에는 `tests/cast.gd`로 모든 동작을 한 장에 늘어놓아 봅니다(빨간 점이 무기 끝).
