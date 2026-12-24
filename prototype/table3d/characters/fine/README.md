# 새 기사 (영화풍 입체 모델)
- `knight.py` 모양과 재질, `kit.py` 도구, `mesh.py` 한 덩어리로 합치기와 그늘 굽기, `rig.py` 뼈대·다리·천, `acts.py` 동작 9개.
- 만들기: `python build.py <폴더>` (bpy 5.3.1, numpy, opencv, 약 30초) → `knight.glb`, `knight_color/orm/normal.webp`, `knight.json`(동작 길이와 맞는 순간), `knight.blend`.
- 화면: `../../knight/` (지금 기사와 나란히 비교). `knight.json`의 숫자는 `knight/moves.js`에 옮겨 적음.
- 그림 AI나 유료 도구를 쓰지 않고 모두 코드로 만듦.
