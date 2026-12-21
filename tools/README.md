# Deckhold 그림 규격 도구

팔레트: `game/data/palette/` (master64 = 예전 B맵 팔레트 59색 + 팀 색 5개, 64색). 다시 만들기: `python3 tools/build_palette.py`

## spec_check.py — 규격 검사

```
python3 tools/spec_check.py <png 또는 폴더> --kind unit|tile|building|fx
```
파일마다 PASS/FAIL 과 이유를 보여 줌. FAIL 이 하나라도 있으면 종료 코드 1.

| 종류 | 규칙 |
|---|---|
| unit | 48×48 프레임(시트 가로·세로 48의 배수), master64 색만, 16색 이하(외곽선 포함), 투명도 0/255만, 첫 프레임 캐릭터 키 28~36px, 테두리 픽셀의 90% 이상이 그 그림에서 가장 어두운 색(1px 외곽선) |
| tile | 24px 배수, master64 색만, 투명도 0/255 |
| building | 72×96 또는 96×128, master64 색만, 투명도 0/255 |
| fx | 32·48·96 정사각 프레임의 배수, bright16(가장 밝은 16색)만, 투명도 자유 |

## quantize_to_master.py — master64로 색 맞추기

```
python3 tools/quantize_to_master.py 입력.png 출력.png [--dither] [--no-team]
```
OKLab 에서 가장 가까운 색으로 바꿈. 투명도 128 이상은 불투명, 미만은 투명. 기본은 디더링 없음.
지형·타일에는 `--no-team` 을 붙여 팀 색(파랑·빨강)이 섞이지 않게 함.

## selftest_spec.py — 도구 자체 시험

`python3 tools/selftest_spec.py` : 가짜 그림(정상/팔레트 밖 색/17색/반투명)과 예전 맵 조각으로 검사 결과가 맞는지 확인.
