# game/match — 판 진행 규칙 (뷰가 아닌 순수 로직)

| 파일 | 책임 |
|---|---|
| `deck_cycle.gd` | 덱 순환: 손패 4장 + 다음 카드 1장 + 대기열. 쓴 카드는 대기열 맨 뒤로, 다음 카드가 그 칸에 들어옴 |

Node·렌더링을 쓰지 않는다 (`extends RefCounted`). 테스트: `game/tests/suite_deck.gd`.
