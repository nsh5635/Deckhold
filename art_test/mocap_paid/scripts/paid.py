"""Test 6 (paid UAL2 pack): shared helpers. Imports the test-5 modules from mocap_glb/scripts (not copied).
Camera: same 32 deg low top-down, facing vectors from mocap_core."""
import sys, os, json, math
MG = '/home/claude/deckhold/art_test/mocap_glb/scripts'
sys.path.insert(0, MG)
import numpy as np
import mocap_core as mc, glb_to_keypoints as gk, make_poses as mp

D = '/home/claude/deckhold/art_test/mocap_paid/'
GLB = D + 'input/UAL2.glb'
SZ = 96; FPS = 60; TPS = 20
PITCH = 32.0
S32, C32 = math.sin(math.radians(PITCH)), math.cos(math.radians(PITCH))

def ground_to_screen(facing):
    """screen px per ground px along the facing (x right, y down), and per ground px to the character's left."""
    fx, fy, lx, ly = mc.facing_vectors(facing)
    return np.array([fx, fy * S32]), np.array([lx, ly * S32])
UP = np.array([0.0, -C32])           # screen px per world px of height

def load(anims):
    """one or more clips (concatenated in time) -> motion dict like gk.load_motion, plus per-frame (clip, t)."""
    Ms = [gk.load_motion(GLB, a, FPS) for a in anims]
    M = dict(Ms[0]); M['P'] = np.concatenate([m['P'] for m in Ms]); M['Rrel'] = np.concatenate([m['Rrel'] for m in Ms])
    M['src'] = [(a, float(t)) for a, m in zip(anims, Ms) for t in m['times']]
    off = 0.0; tt = []
    for m in Ms: tt += list(m['times'] + off); off += m['dur'] + 1.0 / FPS
    M['times'] = np.array(tt); M['dur'] = off
    return M

def to_json_frame(kp):
    return [{'label': j['label'], 'x': round(j['x'], 4), 'y': round(j['y'], 4), 'z_index': j['z_index']} for j in kp]

def weapon_z_fix(kp, sp):
    """same rule as mocap_glb/scripts/mk_send.py: weapon rides the hand's z; a blade over the head goes behind it."""
    P = {j['label']: np.array([j['x'] * SZ, j['y'] * SZ]) for j in kp}; Z = {j['label']: j['z_index'] for j in kp}
    wr, wj = sp['weapon']; zw = Z[wr]; a, b = P[wj[0]], P[wj[2]]
    if min(np.linalg.norm(a + (b - a) * t - P['head']) for t in np.linspace(0, 1, 20)) < sp['head_r']: zw = max(Z['head'] - 1, 0)
    return [dict(j, z_index=zw if j['label'] in wj else j['z_index']) for j in kp]

def first_frame(sp, z0):
    order = sp['order']
    first = [{'label': j['label'], 'x': j['x'], 'y': j['y'], 'z_index': z0[j['label']]} for j in sp['est']]
    return sorted(first, key=lambda j: order.index(j['label']))

def kp_xy(kp): return {j['label']: np.array([j['x'] * SZ, j['y'] * SZ]) for j in kp}
