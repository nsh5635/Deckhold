# 유닛 폴더

캐릭터 하나가 폴더 하나입니다. 폴더 이름은 카드 이름(`data/rules.json`의 `cards`, 예: `healer`)과 같아야 합니다.
폴더를 넣으면 그 카드는 3D 몸으로 싸우고, 폴더가 없는 카드는 이름이 적힌 작은 카드로 서 있습니다. 코드는 고치지 않습니다.

**저장소는 공개라서 모델과 그림은 올리지 않습니다.** 깃에는 `unit.json`만 들어가고, 나머지는
프로젝트 폴더 `/mnt/project-files/고도_카드탁자/units_가벼운/`에 있습니다. 새로 받은 저장소에서는 그 안의 것을 `.import` 파일까지 여기에 복사합니다.
`units/`에는 삼각형을 줄이기 전 원본이 있습니다. 새 캐릭터는 넣은 뒤 `tools/slim.mjs`로 줄이고, 그림 세 장의 `.import`에서 `compress/mode=2`로 바꿉니다. `color.webp`와 `card.jpg`의 `process/size_limit`은 512입니다(전설 유닛의 `color.webp`만 1024). 가장 가까이 보아도 차이가 보이지 않고 앱이 30MB쯤 가벼워집니다.

## 넣는 법

완성된 캐릭터(그림이 든 `이름.glb`와 길이, 맞는 때를 적은 `이름.json`)에서:

    python3 tools/add_unit.py /경로/healer.glb healer --card 카드그림.jpg --size 1 greet=leaves mirror=0.8
    godot --headless --path . --import

| 파일 | 내용 |
|---|---|
| `body.glb` | 모델, 뼈대, 동작. 그림은 뺌 |
| `color.webp`, `orm.webp`, `normal.webp` | 색 1024, 나머지 512 |
| `<부위>_color.webp` 등 | 따로 칠한 부위가 있을 때. 메시 이름이 부위 이름으로 시작해야 함 |
| `card.jpg` | 얼굴 그림(계정, 상대 고르기) |
| `hero.webp` | 배경 없는 큰 그림. 승리 장면과 카드에 씀 |
| `full.webp`, `face.webp` | 완성된 카드. `hero.webp`를 넣은 뒤 `python3 tools/cards/make_cards.py <글꼴 폴더> <카드>`로 뽑음. 없으면 글자 카드 |
| `unit.json` | 아래 표 |

## unit.json

| 이름 | 뜻 | 없으면 |
|---|---|---|
| `moves` | 동작마다 `len`(초), `hit`(맞는 때, 초), `loop`. **`idle` `walk` `hit` `fall` `ready` `atk1`** 이 있어야 함. `guard`는 있으면 씀 | 꼭 있어야 함 |
| `blows` | `one`: 한 번 때리는 공격에 쓸 동작들, `many`: 여러 번 때리는 공격, `ground`: 땅을 치는 동작 | `atk1` |
| `attacks` | 이 몸에 맞춘 공격. `len`과 맞는 때는 1/20초, `[때, 피해, 둘레]` | 카드의 원래 공격 |
| `size` | 키 배율. 오우거는 머리 높이가 사람의 1.5배가 되도록 1.63 | 1 |
| `pace` | 1초 걸을 때 나아가는 거리(크기까지 곱한 값, 도구가 곱해 줌) | 0.6 |
| `weapon`, `tip`, `way` | 무기를 든 뼈(맨손이면 빈칸), 손에서 무기 끝까지, 무기가 뻗은 방향(도구가 잼) | `weapon`, 0, 아래 |
| `color`, `tint`, `mirror` | 번쩍임 색, 몸 색에 곱하는 색, 쇠에 비치는 정도 | |
| `greet`, `greet_speed` | 처음 적을 볼 때: `shield` `leaves` `roar` `mist` | 동작만 |
| `step`, `travel`, `drinks`, `heavy` | 걸음에 `leaves`, 이동할 때 `bats`, 피를 빨아들임, 발걸음이 무거움 | 없음 |
| `butterflies` | 몸 둘레를 날아다니는 빛나는 나비의 수(8쯤). 걸으면 따라오고, 공격할 때 몇 마리가 앞으로 날아가고, 쓰러지면 사라짐 | 0 |
| `spirits` | 몸 둘레를 천천히 떠도는 작은 정령 빛의 묶음들. 묶음마다 `kind` 는 종류(`lights` 빛, `souls` 꼬리 달린 영혼, `sparks` 튀는 전기 불꽃, `petals` 떨어지는 꽃잎, `wind` 도는 바람; 없으면 빛), `count` 는 수(16쯤), `colors` 는 색들, `size` 는 크기(1), `tail` 은 빛 뒤에 끌리는 꼬리(1, 없애려면 0), `staff` 는 불꽃이 튈 지팡이의 아래끝과 위끝 자리(쉬는 자세, 몸 키 1 기준). 나비가 없는 유닛에도 쓸 수 있음. 공격할 때 조금 빨라지고, 쓰러지면 사라짐 | 없음 |
| `flare` | 휘두를 때 더해지는 빛: `crescent` 둘레를 가르는 금빛 초승달, `soul` 손에 모이는 청록 영혼 빛, `moon` 얇은 달빛 두 줄, `embers` 달군 망치의 불똥, `horn` 뿔을 따라 흐르는 빛 | 없음 |
| `shot` | 멀리 쏘는 유닛이 날리는 것: `souls` 서로 감기는 두 영혼, 나머지(`stars` `dreams` `plague` `shards` `net`)는 `view/fight_view.gd`의 `SHOTS` 표 | 제 색의 화살이나 마법 탄 |
| `late`, `thud` | 화살처럼 늦게 맞는 시간, 쓰러져 땅에 닿는 때(초) | 0, 0.72 |
| `parts` | 따로 칠한 부위와 `cutout`(그림의 빈 곳을 뚫음) | 없음 |

한 판에는 두 덱에 있는 캐릭터만 불러옵니다. 그래서 캐릭터가 늘어도 휴대폰이 쓰는 메모리는 거의 그대로입니다.

공격 시간이나 피해를 바꾸면 승부가 달라지니, `attacks`는 시간당 피해가 카드와 같게 적습니다.
