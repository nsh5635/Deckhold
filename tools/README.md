# Deckhold 그림 규격 도구

팔레트: `game/data/palette/` (master68 = 예전 B맵 팔레트 59색 + 팀 색 5개 + 이펙트 새 색 4개, 68색). 다시 만들기: `python3 tools/build_palette.py`

| 번호 | 내용 |
|---|---|
| 0~58 | 예전 B맵 팔레트 59색 (지형·유닛·건물 바탕) |
| 59~63 | 팀 색 5개 (`2f6bff 2a2fc0 ff4433 b4144a fff1b0`) |
| 64~67 | 이펙트 새 색 4개 (`ff8a1e` 불 주황 · `5ee0ff` 얼음 청록 · `c8f6ff` 얼음 밝음 · `b4f03c` 독 형광) — 이펙트 전용 |

파일: `master68.hex` · `master68.gpl`(GIMP/Aseprite) · `master68.png`(68×1) · `master68_preview.png`(그룹별 줄, 팀·fx 새 색 따로, 점 = fx16) · `palette.json`(색마다 `fx16` 참/거짓, 그룹 `fx` = 새 4색)

**fx16** (이펙트가 쓸 수 있는 16색, 예전 bright16 대신):
`4c2728 c83c3c ff4433 ff8a1e e6b43c aa7828 fff1b0 f5f5eb 184c95 3491cf 2f6bff 5ee0ff c8f6ff 6e3278 a0b94b b4f03c`

색 규칙은 `palette_lib.py` 의 `allowed_colors` 한 곳에만 있고, 모든 도구가 이것을 씀.

## spec_check.py — 규격 검사

```
python3 tools/spec_check.py <png 또는 폴더> --kind unit|tile|building|fx [--arena 이름]
```
파일마다 PASS/FAIL 과 이유를 보여 줌. FAIL 이 하나라도 있으면 종료 코드 1.

| 종류 | 규칙 |
|---|---|
| unit | 48×48 프레임(시트 가로·세로 48의 배수), master68 의 0~63번만(팀 색 가능, 64~67 이펙트 색 안 됨), 16색 이하(외곽선 포함), 투명도 0/255만, 첫 프레임 캐릭터 키 28~36px, 테두리 픽셀의 90% 이상이 그 그림에서 가장 어두운 색(1px 외곽선) |
| tile | 24px 배수, 0~58번만(팀 색 59~63 안 됨, 64~67 안 됨), 투명도 0/255 |
| building | 72×96 또는 96×128, 0~63번만(팀 색 가능, 64~67 안 됨), 투명도 0/255 |
| fx | 32·48·96 정사각 프레임의 배수, fx16 16색만, 투명도 자유 |

## quantize_to_master.py — master68로 색 맞추기

```
python3 tools/quantize_to_master.py 입력.png 출력.png [--dither] [--no-team] [--kind unit|tile|building|fx] [--arena 이름]
```
OKLab 에서 가장 가까운 색으로 바꿈. 투명도 128 이상은 불투명, 미만은 투명. 기본은 디더링 없음.
- 기본(= `--kind unit`) · `--kind building`: 0~63번만 나옴 (이펙트 색 64~67 은 절대 안 나옴)
- 지형·타일: `--no-team` (= `--kind tile`) → 0~58번만 나옴 (팀 색·이펙트 색 안 섞임)
- 이펙트: `--kind fx` → fx16 안에서만

## 전장 추가 색 (나중에: 눈·용암·사막)

전장마다 8색을 `game/data/palette/arena_<이름>.hex` 로 둘 수 있음 (한 줄에 hex 하나, `#` 뒤는 주석, 정확히 8색, master68 과 겹치면 안 됨). 아직 파일은 없음.
- 도구에 `--arena <이름>` 을 붙이면 그 8색이 68번부터 뒤에 붙음 (예: `--arena snow` → 68~75번).
- 전장 색은 tile·building 에만 허용, unit·fx 에는 안 됨 (유닛은 모든 전장에서 같은 색).
- 검사만: `python3 tools/build_palette.py --arena snow` (master68 파일은 안 바꾸고 가장 가까운 기존 색과 거리 출력)

## selftest_spec.py — 도구 자체 시험

`python3 tools/selftest_spec.py` : 가짜 그림과 예전 맵 조각으로 검사 결과가 맞는지 확인.
- 유닛: 정상 / 팔레트 밖 색 / 17색 / 반투명 / `ff8a1e` 사용(FAIL)
- 이펙트: 불꽃(`ff8a1e` 포함, PASS) / fx16 밖 풀색 섞임(FAIL)
- 타일: 정상 / 팀 색 섞임(FAIL) · 건물: 팀 색(PASS) / `ff8a1e`(FAIL)
- `--arena`: 임시 폴더의 시험용 전장 파일로 tile PASS·unit FAIL 확인 (저장소에는 전장 파일을 만들지 않음)
- quantize: 기본은 0~63, `--no-team` 은 0~58, `--kind fx` 는 fx16 안에서만 나오는지 확인
