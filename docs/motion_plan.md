# 모션 배정표 (2026-12-21)

모션 원본은 PC의 `Desktop\모션` 폴더에 있다. 저장소에는 원본을 넣지 않는다.

| 묶음 | 파일 | 동작 수 | 조건 |
|---|---|---|---|
| Universal Animation Library 1 (Standard) | `UAL1_Standard.glb` | 43 | CC0 |
| Universal Animation Library 2 (Source, 유료판) | `UAL2.glb` | 134 | CC0 |

읽는 도구: `art_test/mocap_glb/scripts/glb_to_keypoints.py` (`list`, `coco`).

## 유닛별 배정

| 유닛 | 걷기 | 기본 공격 | 특기 | 그 밖의 연기 |
|---|---|---|---|---|
| 검사 | Walk_Fwd_Loop | Sword_Light_A (+_Rec) | X자 2연속 베기: Sword_Light_Combo의 몸 동작 + 칼 각도는 손으로 지정 | 대기 Sword_Idle |
| 궁수 | Walk_Fwd_Loop | Bow_Notch → Bow_Aim_Neutral → Bow_Shoot | Bow_RapidShoot_Loop | 쏜 뒤 반동: Walk_Bwd_Loop 한 걸음 |
| 철퇴 기사 | Walk_Fwd_Loop (느리게) | Sword_Heavy_A (+_Rec) | Sword_Heavy_Combo, Sword_GroundPound | 방패 Idle_Shield_Loop |
| 고블린 칼잡이 | Jog_Fwd_Loop | Sword_Light_B (콕 찌르기) | Sword_Aerial_A (폴짝 뛰어 찌르기) | 맞으면 Roll (데굴데굴) |
| 고블린 전사 | Jog_Fwd_Loop | Sword_Heavy_B (몽둥이 내려치기) | 빙글빙글 돌기: 손으로 자세 지정(Turn180_L/R 참고) → 넘어짐 IdleToLay → 일어남 KipUp | 돌진 Sword_Dash |
| 오우거 | Walk_Fwd_Loop (느리게, 보폭 크게) | Sword_GroundPound (두 손 내려찍기) | Sword_Heavy_D | 박힌 뼈다귀 뽑기: Mining_Loop 참고 |
| 해골 전사 | Zombie_Walk_Fwd_Loop | TreeChopping_Loop (내려찍기) | Zombie_Bite | 등장 Zombie_Spawn |

## 공통

| 쓰임 | 동작 |
|---|---|
| 가볍게 맞기 | Hit_Chest, Hit_Head |
| 강타에 밀려나기 | Hit_Knockback |
| 공중에 떠서 맞기 | LiftAir_Hit_L/R, LiftAir_Fall_Impact |
| 쓰러지기 / 일어나기 | IdleToLay, LayToIdle, KipUp |
| 죽기 | Death01 |
| 놀람 | Surprise |
| 승리 | Dance_Loop |

## 아직 원본이 없는 것

- 몽둥이를 들고 빙글빙글 도는 동작 자체 (손으로 잡는다)
- X자로 엇갈려 베는 칼 궤적 (몸은 모션, 칼은 손으로)

## 만드는 방법 (시험 결과 기준)

- 맞기, 밀려나기, 쓰러지기, 죽기, 구르기: 모션을 바탕으로 1.4~1.8배 과장.
- 공격: 모션으로 무게와 타이밍, 칼 각도는 손으로 고침. 무기는 반드시 관절로 넣는다.
- 걷기: 발 미끄러짐(시험에서 한 걸음 4.7도트)을 1도트 이하로 줄이는 방법을 먼저 확정한다.
- 긴 동작은 1~3초 구간만 잘라 쓴다. 손이 얼굴을 가리지 않게 한다.
- 비용: 동작 1개 × 방향 1개에 생성 3~4회.
