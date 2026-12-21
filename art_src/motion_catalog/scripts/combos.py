"""rank: single-clip pairs and assembled A+B combos.  python3 -I combos.py analysis.json OUT.json"""
import json, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import figs

POSE_KEYS = ['chest', 'neck', 'head', 'sh_r', 'el_r', 'ha_r', 'sh_l', 'el_l', 'ha_l', 'hip_r', 'kn_r', 'ft_r', 'hip_l', 'kn_l', 'ft_l']

def strength(s): return min(1.0, s['speed'] / 30.0)
def sA(s): return s['score_in'] * (0.5 + 0.5 * strength(s))
def sB(s): return s['score_out'] * (0.5 + 0.5 * strength(s))

def pose_vec(c, f):
    p = c['pts']; v = [p[k][f] - p['pelvis'][f] * np.array([0, 0, 0]) for k in POSE_KEYS]   # body frame already pelvis-ground relative
    return np.concatenate(v + [0.5 * p['tip'][f]])

def pose_dist(ca, fa, cb, fb):
    a = pose_vec(ca, fa); b = pose_vec(cb, fb)
    return float(np.sqrt(np.mean(np.sum((a - b).reshape(-1, 3) ** 2, 1))))

def main(inp, out):
    C = json.load(open(inp, encoding='utf-8'))
    byname = {c['name']: c for c in C}
    sword = [c for c in C if c['name'].startswith(('Sword_', 'Shield_')) or c['name'] in ('TreeChopping_Loop',)]
    As, Bs = [], []
    for c in sword:
        if c['grip'] != '한손': continue
        for s in c['strokes']:
            if not s['hit']: continue
            if s['score_in'] >= 0.6: As.append((sA(s), c, s))
            if s['score_out'] >= 0.6: Bs.append((sB(s), c, s))
    As.sort(key=lambda x: -x[0]); Bs.sort(key=lambda x: -x[0])
    loaded = {}
    def L(c):
        k = (c['src'], c['name'])
        if k not in loaded: loaded[k] = figs.load(*k)
        return loaded[k]
    combos = []
    for sa, ca, a in As[:10]:
        for sb, cb, b in Bs[:12]:
            if ca['name'] == cb['name'] and b['t0'] < a['t1']: continue
            la, lb = L(ca), L(cb)
            # splice: A's frames after its stroke end (up to +0.35 s) x B's frames before its stroke start (back 0.6 s)
            fa_rng = range(a['f1'], min(a['f1'] + 11, len(la['times'])))
            fb_rng = range(max(0, b['f0'] - 24), b['f0'] + 1)
            best = None
            for fa in fa_rng:
                for fb in fb_rng:
                    d = pose_dist(la, fa, lb, fb)
                    dt = float(np.linalg.norm(la['pts']['tip'][fa] - lb['pts']['tip'][fb]))
                    # body + blade-tip gap; prefer splicing soon after A, and leave B at least 0.15 s of wind-up
                    cost = 0.5 * d / 0.6 + 0.5 * dt / 0.8 + 0.1 * (fa - a['f1']) / 10 + (0.3 if b['f0'] - fb < 4 else 0)
                    if best is None or cost < best[0]: best = (cost, d, fa, fb)
            cost, d, fa, fb = best
            ta = la['times'][fa]; tb = lb['times'][fb]
            a_lead0 = max(0.0, a['t0'] - 0.3)
            A_win = [round(a_lead0, 3), round(ta, 3)]
            b_end = min(cb['dur'], b['t1'] + 0.35)
            B_win = [round(tb, 3), round(b_end, 3)]
            total = (A_win[1] - A_win[0]) + (B_win[1] - B_win[0])
            onehand = 1.0
            jumps = max(a['jump_during'], b['jump_during'])
            grounded = 1.0 if jumps < 0.12 else (0.5 if jumps < 0.3 else 0.0)
            dur_ok = 1.0 if 1.2 <= total <= 2.5 else max(0.0, 1 - min(abs(total - 1.2), abs(total - 2.5)))
            ya = la['yaw'][int(round(A_win[0] * 30)):fa + 1]; yb = lb['yaw'][fb:int(round(B_win[1] * 30)) + 1]
            yr = max(float(ya.max() - ya.min()), float(yb.max() - yb.min()))
            nospin = 1.0 if yr < 120 else (0.6 if yr < 180 else 0.2)
            dtip = float(np.linalg.norm(la['pts']['tip'][fa] - lb['pts']['tip'][fb]))
            blend = max(0.0, 1 - 0.5 * d / 0.6 - 0.5 * dtip / 0.8)     # body rms and blade-tip gap at the splice
            score = 60 * (sa + sb) / 2 + 10 * blend + 10 * grounded + 10 * dur_ok + 5 * nospin + 5 * onehand
            combos.append(dict(A=dict(src=ca['src'], clip=ca['name'], win=A_win, hit=a['t_peak'], stroke=[a['t0'], a['t1']], label=a['label'], score=round(sa, 3)),
                               B=dict(src=cb['src'], clip=cb['name'], win=B_win, hit=b['t_peak'], stroke=[b['t0'], b['t1']], label=b['label'], score=round(sb, 3)),
                               splice_rms_m=round(d, 3), splice_tip_m=round(dtip, 3), yaw_win=round(yr),  total=round(total, 2), score=round(score, 1),
                               parts=dict(dir=round((sa + sb) / 2, 3), blend=round(blend, 2), grounded=grounded, dur_ok=round(dur_ok, 2), nospin=nospin)))
    combos.sort(key=lambda x: -x['score'])
    # single-clip pairs re-scored the same way (blend term = 1: no splice)
    singles = []
    for c in C:
        hits = [s for s in c['strokes'] if s['hit']]
        for i in range(len(hits) - 1):
            a, b = hits[i], hits[i + 1]
            if b['t1'] - a['t0'] > 2.2: continue
            span = [max(0.0, a['t0'] - 0.3), min(c['dur'], b['t1'] + 0.35)]
            jumps = max(s['jump_during'] for s in c['strokes'] if a['t0'] <= s['t0'] <= b['t1'])
            grounded = 1.0 if jumps < 0.12 else (0.5 if jumps < 0.3 else 0.0)
            tot = span[1] - span[0]
            dur_ok = 1.0 if 1.2 <= tot <= 2.5 else max(0.0, 1 - min(abs(tot - 1.2), abs(tot - 2.5)))
            yw = L(c)['yaw'][int(round(span[0] * 30)):int(round(span[1] * 30)) + 1]; yr = float(yw.max() - yw.min())
            nospin = 1.0 if yr < 120 else (0.6 if yr < 180 else 0.2)
            onehand = 1.0 if c['grip'] == '한손' else 0.0
            weapon = 1.0 if c['name'].startswith('Sword_') else 0.5
            score = 60 * (sA(a) + sB(b)) / 2 * weapon + 10 + 10 * grounded + 10 * dur_ok + 5 * nospin + 5 * onehand
            singles.append(dict(clip=c['name'], src=c['src'], win=[round(span[0], 3), round(span[1], 3)], A=a['t_peak'], B=b['t_peak'],
                                A_label=a['label'], B_label=b['label'], yaw_win=round(yr), dirA=round(sA(a), 3), dirB=round(sB(b), 3), score=round(score, 1)))
    singles.sort(key=lambda x: -x['score'])
    res = dict(best_A=[dict(clip=c['name'], src=c['src'], t_peak=s['t_peak'], stroke=[s['t0'], s['t1']], label=s['label'], screen=s['screen_label'], score=round(v, 3), speed=s['speed'], jump=s['jump_during'], yaw=c['yaw_range']) for v, c, s in As[:10]],
               best_B=[dict(clip=c['name'], src=c['src'], t_peak=s['t_peak'], stroke=[s['t0'], s['t1']], label=s['label'], screen=s['screen_label'], score=round(v, 3), speed=s['speed'], jump=s['jump_during'], yaw=c['yaw_range']) for v, c, s in Bs[:10]],
               combos=combos[:40], singles=singles[:15])
    json.dump(res, open(out, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print('A'); [print('  ', x) for x in res['best_A']]
    print('B'); [print('  ', x) for x in res['best_B']]
    print('combos'); [print('  ', x['score'], x['A']['clip'], x['A']['win'], x['B']['clip'], x['B']['win'], 'rms', x['splice_rms_m'], 'tip', x['splice_tip_m'], x['total'], 'yaw', x['yaw_win'], x['parts']) for x in res['combos'][:10]]
    print('singles'); [print('  ', x) for x in res['singles'][:8]]

if __name__ == '__main__':
    main(*sys.argv[1:3])
