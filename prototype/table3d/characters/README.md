# 네 캐릭터 3D (철퇴 기사, 명사수, 오우거, 뱀파이어)

- `art/`: 앞, 오른쪽 옆, 뒤 설정화
- `people.py`: 그림에서 잰 몸의 치수, `model.py`: 치수로 몸을 만들고 세 방향 그림을 입힘
- `moves.py`: 동작의 주요 자세, `build.py`: 블렌더에서 모델, 뼈대, 동작을 만들어 `.glb`와 `.blend`로 저장

```
pip install bpy opencv-python-headless shapely
python build.py <폴더> human   # elf, ogre, vampire
```

`.glb`와 `<이름>.json`의 동작 길이를 `../duel/`로 옮기면 화면에 나온다. `../duel/index.html`이 넷이 싸우는 화면이다.
동작: idle, walk, ready(처음 마주칠 때), atk1, atk2, hit, block(기사 막기, 명사수 피하기), fall.
