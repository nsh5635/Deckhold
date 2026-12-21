# 고블린 전사 걷기 (walk) — 요약

자세한 기록(속도·다리 한계·미끄러짐 수치·생성 기록·평가)은 `art_src/units/swordsman/notes.md` 아래쪽 "고블린 전사 걷기" 절에 있음.

- 30 바닥도트/초, 8장 × 2틱(0.8초), 뛰기 박자(8장 중 3장 디딤 + 공중 2장), 디딘 발 ±3.0 바닥도트(다리 19°/15°, 한계 25°).
- 원본: UAL1 Jog_Fwd_Loop(박자·윗몸 흔들림), 발목은 식으로, 무릎은 3D IK. 몽둥이는 어깨 위·바깥으로 들어 발을 안 가림.
- 생성: 남서 seed 5201(3생성), 북동 seed 5202(3생성), 장 버림 없음.
- 밑창 미끄러짐(걸음당 왼/오른): 남서 0.53 / 1.94, 북동 0.78 / 1.57 px. 보낸 뼈대 0.001.
- 게임 파일: game/art/units/goblin_warrior/walk_{sw,ne}_{red,blue}.png + unit.json(walk, walk_speed_px_per_s 30, walk_step_every_ticks 2, todo 에서 walk 뺌).
