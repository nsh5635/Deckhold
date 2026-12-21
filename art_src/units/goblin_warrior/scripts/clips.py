"""Clip specs for gob_poses.py. Club angles: screen degrees, 0 = down, 90 = right, 180 = up, -90 = left.
rw = right wrist offset from the right shoulder (px) set by hand (overrides the mocap arm)."""
import os
D = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/'
UAL1, UAL2 = D + 'input/UAL1_Standard.glb', D + 'input/UAL2.glb'
ATK_T = [0.0, 0.10, 0.17, 0.23, 0.30, 0.33, 0.37, 0.43, 0.50]
B = {'club_hilt': 0, 'club_mid': 0, 'club_tip': 0}          # club behind the head
CLIPS = {
 'attack': {
  'sw': [('m', UAL2, 'Sword_Heavy_B', ATK_T, dict(feet='pin', keep_travel=1.0, exag=1.4, body_exag=1.3, spine_max=40, step_clamp=4,
           rw=[(-5, 7), (-2, -10), (-3, -14), (0, -14), (-8, -10), (-12, -2), (-12, 7), (-11, 5), (-9, 6)],
           club=[-105, 165, 178, 150, -130, -95, -45, -60, -75],
           zover=[None, B, B, B, B, None, None, None, None])),
         ('h', [dict(name='rest', club=None)])],
 },
}

# ---- spin pose (hand): arms flung wide, club held straight out -> rotate_image makes the 8 facings
SPIN_SW = [dict(name='spin_out', club=-90, rw=(-13, -1), lw=(11, -1), knees=1, feet={'RIGHT': (-2, 0), 'LEFT': (2, 0)}),
           dict(name='spin_out_lean', lean=-8, club=-100, rw=(-13, -3), lw=(11, 1), knees=1, feet={'RIGHT': (-2, 0), 'LEFT': (2, 0)}),
           dict(name='spin_out_low', club=-70, rw=(-12, 2), lw=(11, -2), knees=2, dy=1, sq=0.95, feet={'RIGHT': (-2, 0), 'LEFT': (2, 0)})]
CLIPS['spinpose'] = {'sw': [('h', SPIN_SW)]}

# ---- fall (dizzy wobble -> plop on the bottom -> dazed sit) + getup (KipUp roll-and-spring)
WOB_SW = [dict(name='wobble_R', lean=12, head_tilt=14, dx=1, club=-20, rw=(-6, 9), lw=(9, 3), knees=1),
          dict(name='wobble_L', lean=-14, head_tilt=-18, dx=-2, club=-40, rw=(-8, 8), lw=(8, 5), knees=1),
          dict(name='wobble_R2', lean=18, head_tilt=22, dx=2, dy=1, club=-10, rw=(-5, 10), lw=(10, 0), knees=2)]
FALL_T = [0.75, 1.15, 1.45, 1.75]
GET_T = [0.58, 0.62, 0.70, 0.82, 0.98]
CLIPS['fallget'] = {'sw': [('h', WOB_SW),
    ('m', UAL2, 'IdleToLay', FALL_T, dict(feet='free', keep_travel=1.0, exag=1.2, body_exag=1.0, spine_max=18, travel_clamp=16, travel_exag=1.25, base_z=True)),
    ('m', UAL2, 'KipUp', GET_T, dict(feet='free', keep_travel=1.0, exag=1.3, body_exag=1.2, head_follow_spine=True, travel_clamp=16, ref=66, base_z=True))]}

# ---- hit (Hit_Chest x2.0) + knockback (Hit_Knockback, ends lying + a hand-made flat lying frame)
HIT_T = [0.04, 0.09, 0.15, 0.24, 0.33]
KB_T = [0.06, 0.12, 0.18, 0.24, 0.30, 0.40, 0.55, 0.75]
CLIPS['hitknock'] = {'sw': [
    ('m', UAL1, 'Hit_Chest', HIT_T, dict(feet='pin', keep_travel=1.0, exag=2.0, body_exag=2.0, spine_max=30, base_z=True)),
    ('m', UAL2, 'Hit_Knockback', KB_T, dict(feet='free', keep_travel=1.0, exag=1.4, body_exag=1.0, line_gain=0.6, line_max=50, head_follow_spine=True, travel_clamp=16, base_z=True))]}
DEATH_T = [0.0, 0.3, 0.5, 0.7, 0.85, 1.0, 1.15, 1.35, 1.8]
CLIPS['death'] = {'sw': [('m', UAL1, 'Death01', DEATH_T, dict(feet='free', keep_travel=1.0, exag=1.4, body_exag=1.1, head_follow_spine=True, travel_clamp=16, base_z=True))]}

# ================= NORTH-EAST (three-quarter back) =================
F4 = {'club_hilt': 4, 'club_mid': 4, 'club_tip': 4}
CLIPS['attack']['ne'] = [('m', UAL2, 'Sword_Heavy_B', ATK_T, dict(feet='pin', keep_travel=1.0, exag=1.4, body_exag=1.3, spine_max=40, step_clamp=4, base_z=True,
           rw=[(3, 8), (1, -10), (0, -14), (-2, -14), (5, -12), (10, -5), (10, 10), (9, 9), (7, 9)],
           club=[130, 175, -175, -150, 160, 120, 110, 120, 128],
           zover=[None, F4, F4, F4, F4, None, None, None, None])),
         ('h', [dict(name='rest', club=None)])]
WOB_NE = [dict(name='wobble_R', lean=12, head_tilt=14, dx=1, club=20, rw=(6, 9), lw=(-9, 3), knees=1),
          dict(name='wobble_L', lean=-14, head_tilt=-18, dx=-2, club=40, rw=(8, 8), lw=(-8, 5), knees=1),
          dict(name='wobble_R2', lean=18, head_tilt=22, dx=2, dy=1, club=10, rw=(5, 10), lw=(-10, 0), knees=2)]
CLIPS['fallget']['ne'] = [('h', WOB_NE),
    ('m', UAL2, 'IdleToLay', FALL_T, dict(feet='free', keep_travel=1.0, exag=1.2, body_exag=1.0, spine_max=18, travel_clamp=16, travel_exag=1.25, base_z=True)),
    ('m', UAL2, 'KipUp', GET_T, dict(feet='free', keep_travel=1.0, exag=1.3, body_exag=1.2, head_follow_spine=True, travel_clamp=16, ref=66, base_z=True))]
CLIPS['hitknock']['ne'] = [
    ('m', UAL1, 'Hit_Chest', HIT_T, dict(feet='pin', keep_travel=1.0, exag=2.0, body_exag=2.0, spine_max=30, base_z=True)),
    ('m', UAL2, 'Hit_Knockback', KB_T, dict(feet='free', keep_travel=1.0, exag=1.4, body_exag=1.0, line_gain=0.6, line_max=50, head_follow_spine=True, travel_clamp=16, base_z=True, fit_ramp=True))]
CLIPS['death']['ne'] = [('m', UAL1, 'Death01', DEATH_T[:8], dict(feet='free', keep_travel=1.0, exag=1.4, body_exag=1.1, head_follow_spine=True, travel_clamp=16, base_z=True, fit_ramp=True))]

# ---- getup by hand (KipUp mocap made the model turn the goblin round to its back in all 5 frames -> replaced):
#      deep squat spring -> airborne 'ta-da' with the club up -> landing squat (then the base pose)
GET_SW = [dict(name='spring', dy=5, sq=0.85, knees=3, rw=(-9, 2), lw=(9, 2), club=-80),
          dict(name='tada_air', dy=-7, sq=1.08, head_tilt=-8, rw=(-6, -11), lw=(7, -10), club=178, feet={'RIGHT': (-1, -6), 'LEFT': (1, -6)}),
          dict(name='land', dy=2, sq=0.92, knees=2, rw=(-8, 5), lw=(8, 3), club=-100)]
GET_NE = [dict(name='spring', dy=5, sq=0.85, knees=3, rw=(9, 2), lw=(-9, 2), club=80),
          dict(name='tada_air', dy=-7, sq=1.08, head_tilt=8, rw=(6, -11), lw=(-7, -10), club=178, feet={'RIGHT': (1, -6), 'LEFT': (-1, -6)}),
          dict(name='land', dy=2, sq=0.92, knees=2, rw=(8, 5), lw=(-8, 3), club=110)]
CLIPS['getup'] = {'sw': [('h', GET_SW)], 'ne': [('h', GET_NE)]}
CLIPS['fallget']['ne'] = CLIPS['fallget']['ne'][:2] + [('h', GET_NE)]
