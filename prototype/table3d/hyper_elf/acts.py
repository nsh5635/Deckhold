"""How the elf moves. Key poses only; rig.py plants the feet, bends the bow, and lets hair and cape swing by themselves.
Directions are (to her own left, forward, up). Places are thousandths of .9, angles degrees.
  hip: where the weight is.  body, chest, head: (lean forward, turn left, tip left).  R, L: upper arm, forearm.  fR, fL: a foot from its plain place (out, forward, up, heel raised).  toes: how far each foot (right, left) points outward.
  w: where the upper limb of the bow points, and on which side the string lies.  f: what the right fingers close round.  aim: where the bow looks once hold is 1.  pull: how far the string is drawn.  on: right hand on the string.
  arrow: (there, turned about the fingers, held how far from its nock).  shaft: where a free arrow points."""
import math
def move(st, keys, hit=(), loop=False, stop=()): return {'keys': [(t, {**st, **k}) for t, k in keys], 'hit': list(hit), 'loop': loop, 'stop': stop}
QUIVER = (.10, -.52, -.85)  # the way an arrow points while it sits in the quiver
NO = (0, 0, .12); LOW = dict(w=((-.16, .72, .67), (.0, .68, -.73)), aim=(0, 1, 0), pull=(0,), hold=(0,), on=(0,), buzz=(0,), arrow=NO, shaft=QUIVER, f=(.2, .95, -.2))
# at rest: straight and proud, weight on one leg, a hand on her hip, chin up
S = dict(LOW, root=(0, 0, 0), hip=(-14, 0, -4), body=(-1, 10, 2.5), chest=(-6, -6, -4), head=(-3, -4, 2), toes=(24, 14), fR=(-8, -14, 0, 0), fL=(6, 46, 0, 0),
         R=((-.56, -.34, -.76), (.60, .34, -.72)), L=((.34, .02, -.94), (.24, .30, -.92)))
WALK = dict(S, hip=(0, 0, -10), body=(0, 0, 0), chest=(-5, 0, 0), head=(-2, 0, 0), toes=(5, 5), R=((-.24, -.06, -.97), (-.06, .22, -.97)), L=((.36, .0, -.93), (.26, .22, -.94)))
# bow ready before her, an arrow on the string, side on
K = dict(root=(0, 0, 0), hip=(0, -8, -24), body=(1, -44, 0), chest=(-3, -20, 0), head=(0, 60, 0), toes=(62, 8), fR=(16, -92, 0, 0), fL=(4, 84, 0, 0), R=((-.7, -.3, -.6), (.2, .8, -.3)), L=((.4, .7, -.6), (.1, .9, -.4)),
         w=((0, 0, 1), (0, -1, 0)), aim=(-.06, .84, -.50), pull=(.16,), hold=(1,), on=(1,), buzz=(0,), arrow=(1, 0, 0), shaft=(0, 1, 0), f=(0, 0, 1))
AIM = dict(K, hip=(0, -14, -20), body=(-1, -44, 0), chest=(-3, -10, 0), head=(-1, 50, -5), aim=(0, 1, .0), pull=(1,), fR=(18, -108, 0, 0), fL=(4, 100, 0, 0))
TAKE = dict(R=((-.56, -.52, -.64), (.16, -.10, -.98)), f=QUIVER, shaft=QUIVER, on=(0,))  # fingers at the quiver
def course(pts, u): # a smooth closed curve through (phase, value)
    n = len(pts); u %= 1; k = max([i for i in range(n) if pts[i][0] <= u], default=n - 1); p = lambda i: (pts[i % n][0] + i // n, pts[i % n][1])
    if u < pts[0][0]: u += 1
    (x0, y0), (x1, y1), (x2, y2), (x3, y3) = (p(k + d) for d in (-1, 0, 1, 2)); h = x2 - x1; t = (u - x1) / h
    def slope(xa, ya, xb, yb, xc, yc): a, b = (yb - ya) / (xb - xa), (yc - yb) / (xc - xb); return 0 if a * b <= 0 else 2 * a * b / (a + b)
    m1, m2 = slope(x0, y0, x1, y1, x2, y2), slope(x1, y1, x2, y2, x3, y3); return y1 * (1 + 2 * t) * (1 - t) ** 2 + m1 * h * t * (1 - t) ** 2 + y2 * t * t * (3 - 2 * t) + m2 * h * t * t * (t - 1)
STRIDE, STAND = 600, .62 # both steps together; how much of the time a foot is on the ground
HEEL = [(.0, -13), (.07, 0), (.32, 0), (.42, 12), (.52, 34), (.62, 60), (.67, 62), (.76, 38), (.86, 8), (.94, -11)]  # heel first, flat, rolling off the toes
LIFT = [(.0, 5), (.07, 0), (.34, 0), (.60, 0), (.70, 20), (.80, 26), (.92, 16)]
def walk(st, n): # a real stride: the leg swings through from behind her, lands on the heel, straightens, and pushes off the toes
    out = []; front = 160; back = front - STRIDE * STAND
    def foot(u):
        u %= 1
        if u < STAND: x = front - STRIDE * u
        else: t = (u - STAND) / (1 - STAND); h = 1 - STAND; x = back * (1 + 2 * t) * (1 - t) ** 2 + -STRIDE * .5 * h * t * (1 - t) ** 2 + front * t * t * (3 - 2 * t) - STRIDE * .6 * h * t * t * (t - 1)
        return (-27, x, course(LIFT, u), course(HEEL, u))
    swing = lambda a, k, bend: ((a[0][0], a[0][1] + k, a[0][2]), (a[1][0], a[1][1] + k * 1.1 + bend, a[1][2]))
    for i in range(n + 1):
        u = i / n; w = 2 * math.pi; c, s, bob = math.cos(w * (u - .02)), math.sin(w * (u - .06)), math.cos(2 * w * (u - .31)); arm = math.cos(w * (u - .05))
        out.append((i, dict(hip=(13 * s, 0, -14 + 4.5 * bob), body=(3, -8 * c, -3.6 * s), chest=(-5 + .8 * bob, 14 * c, 4.6 * s), head=(1 - .8 * bob, -6 * c, -1 * s), fL=foot(u), fR=foot(u + .5), R=swing(st['R'], .0 + .36 * arm, .12 + .10 * arm), L=swing(st['L'], .02 - .27 * arm, -.05 * arm), w=((-.16, .74 - .06 * arm, .65 + .06 * arm), (0, .66, -.75)))))
    return {**move(st, out, loop=True), 'wind': 2.3}
up = lambda a, k: tuple((v[0], v[1], v[2] + k) for v in a)
REST = dict(TAKE, hold=(1,), arrow=NO, aim=(0, .97, -.24), pull=(0,))
ACTS = {
 'idle': move(S, [(0, {}), (26, dict(hip=(-16, 0, -5), chest=(-7.5, -7, -4.4), head=(-4, -12, 3), R=up(S['R'], .02), L=up(S['L'], .012))), (44, dict(hip=(-15, 0, -4), chest=(-6, -5, -4), head=(-2, 2, 1))), (68, dict(hip=(-12, 0, -3), chest=(-7.5, -4, -3.4), head=(-4, 16, 0), R=up(S['R'], .02), L=up(S['L'], .012), w=((-.14, .69, .70), (.0, .70, -.71)))), (90, {})], loop=True),
 'walk': walk(WALK, 34),
 'guard': move(K, [(0, {}), (18, dict(hip=(8, 0, -27), chest=(-4.5, -21, 1), head=(-1, 62, 0), aim=(-.05, .86, -.46), pull=(.19,))), (38, dict(hip=(-8, -14, -23), chest=(-2.5, -18, -1), head=(0, 57, 0), aim=(-.08, .82, -.54), pull=(.14,))), (56, {})], loop=True),
 # out of the quiver, twice round the fingers, and onto the string
 'ready': move(K, [(0, S), (8, dict(S, **{**TAKE, 'arrow': NO}, hip=(-6, 0, -8), body=(0, 0, 0), chest=(-4, -22, -2), head=(-2, 22, 0))), (9, dict(S, **{**TAKE, 'arrow': (1, 0, .12)}, hip=(-6, 0, -8), body=(0, -2, 0), chest=(-4, -22, -2), head=(-2, 24, 0))),
    (15, dict(S, hip=(2, 0, -2), body=(-2, -10, 0), chest=(-8, -12, 2), head=(-4, 24, -2), R=((-.84, .20, -.50), (-.46, .74, .48)), f=(-.20, .95, .18), shaft=(-.94, .0, -.30), arrow=(1, 0, .30), fL=(6, 50, 0, 0))),
    (21, dict(S, hip=(4, 0, 0), body=(-2, -14, 0), chest=(-8, -14, 2), head=(-4, 28, -3), R=((-.86, .30, -.42), (-.44, .78, .44)), f=(-.10, .99, .10), shaft=(-.94, .10, -.30), arrow=(1, 330, .52))), (27, dict(S, hip=(4, 6, 0), body=(-2, -20, 0), chest=(-8, -16, 1), head=(-4, 36, -3), R=((-.82, .38, -.42), (-.26, .86, .44)), f=(.05, .99, .10), shaft=(-.94, .10, -.30), arrow=(1, 720, .52), w=((-.2, .5, .84), (0, .2, -.6)), fL=(6, 60, 0, 0))),
    (32, dict(K, hip=(2, 14, -8), body=(0, -30, 0), chest=(-6, -16, 0), head=(-3, 44, -2), fL=(4, 92, 46, -6), fR=(16, -50, 0, 14), hold=(.7,), aim=(0, .95, -.30), pull=(0,), on=(0,), R=((-.66, .48, -.55), (.62, .74, .10)), f=(.2, .3, .9), shaft=(.35, .93, -.1), arrow=(1, 720, .10))), (37, dict(K, hip=(0, 0, -30), fL=(4, 90, 0, 0), aim=(0, .94, -.36), pull=(0,), on=(1,), arrow=(1, 720, 0))), (42, dict(K, chest=(-6, -22, 0), head=(-4, 62, -3), pull=(.22,), arrow=(1, 720, 0))), (52, dict(arrow=(1, 720, 0)))], hit=[37]),
 # drawn to the cheek in one breath, held, and let go
 'atk1': move(K, [(0, {}), (4, dict(hip=(0, 4, -30), chest=(-1, -16, 0), aim=(0, .92, -.38), pull=(.10,))), (12, dict(AIM, pull=(.86,), hip=(0, -20, -16), aim=(0, 1, .05), head=(-1, 50, -4))), (16, dict(AIM)), (20, dict(AIM, hip=(0, -17, -21), chest=(-4, -11, 0))), (21, dict(AIM, pull=(0,), on=(0,), arrow=NO, buzz=(1,), R=((-.42, -.88, .06), (.62, .30, .55)), f=(0, .3, .9), chest=(-5, -12, 0))), (22, dict(AIM, pull=(0,), on=(0,), arrow=NO, buzz=(-1,), R=((-.42, -.88, .06), (.52, .10, .62)), f=(0, .3, .9), chest=(-7, -24, 0), head=(-1, 64, -4))),
    (24, dict(AIM, pull=(0,), on=(0,), arrow=NO, buzz=(.6,), R=((-.36, -.92, -.05), (-.10, -.62, .62)), f=(0, .3, .9), hip=(0, -24, -16), chest=(-9, -28, 0), head=(-1, 68, -4), aim=(.03, 1, .03))), (26, dict(AIM, pull=(0,), on=(0,), arrow=NO, buzz=(-.35,), R=((-.36, -.92, -.10), (-.18, -.70, .52)), f=(0, .3, .9), chest=(-9, -28, 0), head=(-1, 68, -4), aim=(.03, 1, .02))), (29, dict(AIM, pull=(0,), on=(0,), arrow=NO, R=((-.40, -.88, -.24), (-.16, -.60, .30)), f=(0, .3, .8), chest=(-7, -24, 0), head=(-1, 64, -4), aim=(.02, 1, -.03))),
    (35, dict(REST, chest=(-3, -34, -3), head=(0, 72, 0))), (36, dict(REST, arrow=(1, 0, .12), chest=(-3, -34, -3), head=(0, 72, 0))), (42, dict(on=(0,), pull=(0,), hold=(1,), aim=(0, .93, -.36), R=((-.80, .10, -.48), (.40, .84, .20)), f=(.1, .2, .95), shaft=(.25, .95, -.05), arrow=(1, 0, .10), chest=(-5, -20, 0))), (47, dict(pull=(0,), on=(1,), aim=(0, .90, -.42))), (54, {})], hit=[20]),
 # she whirls once round on her toes, cape flying, and shoots out of the turn
 'atk2': move(K, [(0, {}), (5, dict(root=(0, -26, 0), hip=(0, 6, -58), body=(5, -40, 0), chest=(4, -26, 0), head=(2, 74, 0), pull=(.06,), fR=(16, -70, 0, 8), fL=(4, 70, 0, 10))), (10, dict(root=(0, 100, 0), hip=(0, 0, 16), body=(-3, -20, 0), chest=(-6, -10, 0), head=(-2, 40, 0), toes=(20, 10), fR=(-10, -26, 60, 40), fL=(-6, 30, 40, 36), aim=(.1, .86, -.50), pull=(.16,))), (15, dict(root=(0, 270, 0), hip=(0, 0, 20), body=(-3, -24, 0), chest=(-6, -16, 0), head=(-2, 66, 0), toes=(20, 10), fR=(-10, -30, 60, 40), fL=(-6, 34, 50, 30), aim=(0, .94, -.30), pull=(.45,))),
    (19, dict(AIM, root=(0, 360, 0), hip=(0, -10, -56), pull=(.94,), aim=(0, 1, .0), fL=(10, 128, 0, 0), fR=(22, -122, 0, 0))), (22, dict(AIM, root=(0, 360, 0), hip=(0, -16, -48), fL=(10, 128, 0, 0), fR=(22, -122, 0, 0))), (23, dict(AIM, root=(0, 360, 0), hip=(0, -16, -48), pull=(0,), on=(0,), R=((-.42, -.88, .06), (.62, .30, .55)), f=(0, .3, .9), arrow=NO, buzz=(1,), fL=(10, 128, 0, 0), fR=(22, -122, 0, 0))), (24, dict(AIM, root=(0, 360, 0), hip=(0, -18, -46), pull=(0,), on=(0,), arrow=NO, buzz=(-1,), R=((-.42, -.88, .06), (.42, -.10, .62)), f=(0, .3, .9), chest=(-7, -24, 0), head=(-1, 64, -4), fL=(10, 128, 0, 0), fR=(22, -122, 0, 0))),
    (27, dict(AIM, root=(0, 360, 0), hip=(0, -24, -40), pull=(0,), on=(0,), arrow=NO, buzz=(.5,), R=((-.36, -.92, -.05), (-.18, -.68, .55)), f=(0, .3, .9), chest=(-9, -28, 0), head=(-1, 68, -4), fL=(10, 128, 0, 0), fR=(22, -122, 0, 0))), (31, dict(AIM, root=(0, 360, 0), hip=(0, -20, -34), pull=(0,), on=(0,), arrow=NO, R=((-.40, -.88, -.24), (-.16, -.60, .30)), f=(0, .3, .8), chest=(-7, -24, 0), head=(-1, 64, -4), fL=(8, 118, 0, 0), fR=(20, -114, 0, 0))), (37, dict(REST, root=(0, 360, 0), chest=(-3, -34, -3), head=(0, 72, 0))), (38, dict(REST, root=(0, 360, 0), arrow=(1, 0, .12), chest=(-3, -34, -3), head=(0, 72, 0))),
    (44, dict(root=(0, 360, 0), on=(0,), pull=(0,), hold=(1,), aim=(0, .93, -.36), R=((-.80, .10, -.48), (.40, .84, .20)), f=(.1, .2, .95), shaft=(.25, .95, -.05), arrow=(1, 0, .10), chest=(-5, -20, 0))), (49, dict(root=(0, 360, 0), pull=(0,), on=(1,), aim=(0, .90, -.42))), (56, dict(root=(0, 360, 0)))], hit=[22]),
 'hit': move(K, [(0, {}), (2, dict(hip=(-8, -56, -50), body=(-12, -26, -5), chest=(-20, 4, -8), head=(-18, 34, -10), aim=(.30, .80, -.40), pull=(.04,))), (6, dict(hip=(-8, -84, -74), body=(4, -34, -2), chest=(12, -8, 4), head=(14, 48, 4), fR=(26, -170, 0, 14), aim=(.14, .80, -.62), pull=(.05,))), (15, {})]),
 # the knees give, she sinks, and lies back into her cape
 'fall': move(K, [(0, {}), (3, dict(hip=(0, -46, -40), body=(-12, -20, 4), chest=(-24, 6, 8), head=(-26, 24, 8), hold=(0,), on=(0,), pull=(0,), arrow=NO, R=((-.80, .10, .10), (-.40, .40, .80)), L=((.80, .30, .10), (.50, .50, .70)), w=((.2, .5, .8), (0, -.8, .5)))), (12, dict(root=(-20, 0, 6), hip=(0, -56, -170), body=(8, -4, 6), chest=(18, 4, 6), head=(26, 4, 6), toes=(16, 10), hold=(0,), on=(0,), pull=(0,), arrow=NO, fR=(10, -120, 0, 50), fL=(6, 60, 0, 0), R=((-.60, .20, -.70), (-.30, .50, -.70)), L=((.66, .30, -.60), (.50, .50, -.50)), w=((.3, .9, .2), (0, .2, -.9)))),
    (20, dict(root=(-68, 0, 44), hip=(0, -36, -110), body=(-2, 0, 4), chest=(-4, 4, 4), head=(12, 4, 6), toes=(16, 14), hold=(0,), on=(0,), pull=(0,), arrow=NO, fR=(20, -30, 16, 14), fL=(18, 0, 60, 12), R=((-.82, .30, .40), (-.60, .50, .60)), L=((.80, .40, .30), (.70, .50, .40)), w=((.5, .1, .85), (.8, .1, -.4)))), (25, dict(root=(-88, 0, 82), hip=(0, -8, -50), body=(0, 0, 0), chest=(-4, 4, 2), head=(-8, 14, 6), toes=(24, 20), hold=(0,), on=(0,), pull=(0,), arrow=NO, fR=(24, -48, 16, 6), fL=(24, -46, 74, 4), R=((-.94, -.02, .34), (-.50, .06, .86)), L=((.95, .02, .20), (.80, .10, .55)), w=((.5, .05, .86), (.86, .0, -.5)))),
    (29, dict(root=(-85, 0, 90), hip=(0, -8, -46), body=(0, 0, 0), chest=(1, 4, 2), head=(4, 18, 6), toes=(24, 20), hold=(0,), on=(0,), pull=(0,), arrow=NO, fR=(24, -52, 14, 6), fL=(24, -50, 72, 4), R=((-.94, .04, .34), (-.50, .12, .86)), L=((.95, .06, .20), (.80, .14, .55)), w=((.5, .05, .86), (.86, .0, -.5)))), (36, dict(root=(-88, 0, 82), hip=(0, -8, -46), body=(0, 0, 0), chest=(-1, 4, 2), head=(-3, 24, 6), toes=(24, 20), hold=(0,), on=(0,), pull=(0,), arrow=NO, fR=(24, -52, 14, 6), fL=(24, -50, 72, 4), R=((-.94, -.02, .34), (-.50, .05, .86)), L=((.95, .02, .20), (.80, .10, .55)), w=((.5, .05, .86), (.86, .0, -.5)))) ]),
}
