"""markdown table of every analysed clip.  python3 -I make_table.py analysis.json > table.md"""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from combos import sA, sB

ARROW = {'→': '→', '↘': '↘', '↓': '↓', '↙': '↙', '←': '←', '↖': '↖', '↑': '↑', '↗': '↗'}
C = json.load(open(sys.argv[1], encoding='utf-8'))

def xscore(c):
    hits = [s for s in c['strokes'] if s['hit']]; best = None
    for i in range(len(hits) - 1):
        a, b = hits[i], hits[i + 1]
        if b['t1'] - a['t0'] > 2.2: continue
        jumps = max(a['jump_during'], b['jump_during'])
        grounded = 1.0 if jumps < 0.12 else (0.5 if jumps < 0.3 else 0.0)
        tot = min(c['dur'], b['t1'] + 0.35) - max(0, a['t0'] - 0.3)
        dur_ok = 1.0 if 1.2 <= tot <= 2.5 else max(0.0, 1 - min(abs(tot - 1.2), abs(tot - 2.5)))
        nospin = 1.0 if c['yaw_range'] < 120 else (0.6 if c['yaw_range'] < 180 else 0.2)
        sc = 60 * (sA(a) + sB(b)) / 2 + 10 + 10 * grounded + 10 * dur_ok + 5 * nospin + 5
        best = sc if best is None else max(best, sc)
    return best

rows = []
for c in C:
    hits = [s for s in c['strokes'] if s['hit']]
    st = '<br>'.join(f"{s['t_peak']:.2f}초 {s['label']} {s['screen_label'].split(' ')[0]}" + ('' if s['hit'] else ' (타격 아님)') for s in c['strokes']) or '-'
    a = max([sA(s) for s in hits], default=0); b = max([sB(s) for s in hits], default=0); x = xscore(c)
    body = ', '.join(c['body_tags']) or '-'
    kind = '칼' if c['name'].startswith('Sword_') else ('방패' if c['name'].startswith('Shield_') else '맨손/기타')
    rows.append((x or 0, f"| {c['name']} | {c['src']} | {kind} | {c['dur']:.2f}초 | {c['grip']}{'' if c['weapon_hand']=='r' else '(왼손·좌우 뒤집어 계산)'} | {len(hits)} | {st} | {body} | {a * 100:.0f} | {b * 100:.0f} | {'-' if x is None else f'{x:.0f}'} |"))
print('| 클립 | 파일 | 종류 | 길이 | 한손/양손 | 타수 | 각 타(칼끝 가장 빠른 시각 · 방향 · 화면 방향) | 몸 | 1타감 | 2타감 | X(한 클립) |')
print('|---|---|---|---|---|---|---|---|---|---|---|')
for _, r in sorted(rows, key=lambda t: t[1]): print(r)
