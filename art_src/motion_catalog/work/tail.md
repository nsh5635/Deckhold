
## 파일
- `catalog_sheet.png` — 후보 6개(440×956 → 3배 1320×2868). 줄마다 키 포즈 8장, 테두리 = 타격 장, 노랑/하늘/주황 화살표 = 1·2·3번째 타의 칼끝 길(작은 네모 = 시작). 시각은 창 시작 기준. 1배 원본 `work/catalog_sheet_1x.png`.
  1. ◎ 조합 Sword_Attack + Heavy_D (X베기 추천) 2. ◎ Sword_Attack (기본 공격) 3. ○ Sword_Heavy_D (2타감) 4. ○ 조합 Heavy_Combo 0.7~1.3 + Heavy_D 5. △ Sword_Heavy_Combo 0.7~3.0 (한 클립에 두 타, 사이에 회전 올려베기) 6. △ Sword_Regular_Combo (지난번 것)
- gif(실제 속도 30fps, 3배, 칼 잔상 4장): `combo_x_assembled.gif`(X베기 조합), `gif_2_sword_attack.gif`, `gif_3_heavy_d.gif`, `gif_4_heavy_b_plus_d.gif`. 확인용 낱장 `work/chk_*.png`.
- `analysis.json`(모든 클립·모든 타 수치), `ranking.json`(1타감·2타감 순위, 조합 순위, 한 클립 쌍 순위).
- `scripts/`: `analyse_clips.py`(분석), `combos.py`(조합·순위), `candidates.py`(시트 6개 정의·이어 붙이기), `figs.py`(북동 막대 인형), `build_sheet.py`, `build_gifs.py`, `make_table.py`, `debug_strip.py`·`debug_seq.py`(확인 그림). 읽기 코드는 `art_test/mocap_glb/scripts/` 의 `glb_to_keypoints.py`·`mocap_core.py` 를 가져다 씀(복사 안 함).

## 한계
- 칼은 무기 뼈가 없어서 손 방향으로 만든 것(손목 각도가 조금만 달라도 칼끝 길이 바뀜). 방향 이름은 칼끝 길 기준이라 실제 생성 그림에선 칼 각도 손질이 필요할 수 있음.
- 이어 붙이기는 막대 인형에서만 확인. UAL1(Sword_Attack)과 UAL2(Heavy_D)는 준비 자세가 달라 섞는 0.2초 동안 다리가 움직임(몸 평균 0.7 m 차이 — 대부분 런지 다리와 칼). 리그로 옮길 때 발 고정 규칙(`feet='pin'`)이 받아 줄 것으로 보이지만 아직 생성해 보지 않음.
- 타격 시각은 "칼끝이 가장 빠른 장" 또는 "칼이 허리 높이를 지나는 장" 기준. 게임 판정 틱은 ±1틱 조정 여지.
