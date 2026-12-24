#!/usr/bin/env python3
"""Turns a finished character into a unit folder. Nothing else in the game has to change (units/README.md).

    python3 tools/add_unit.py <character.glb> <card id> [--card picture.jpg] [--size 1.0] [key=value ...]
    e.g. python3 tools/add_unit.py druid.glb druid --card druid.jpg --size 0.98 greet=leaves mirror=0.8

The glb holds the model, skeleton, moves and pictures named <x>_color, <x>_orm, <x>_normal. Beside it lies a .json of
the same name with the length and moments of contact of every move, "pace", "blows", "thud" and "late".
A unit.json that is already in the folder keeps what was written there by hand; only the measured numbers are renewed.
"""
import argparse, io, json, pathlib
import numpy as np
from PIL import Image
from glb import Glb

UNITS = pathlib.Path(__file__).resolve().parent.parent / 'units'
WIDTH = {'color': 1024, 'orm': 512, 'normal': 512}


def lines(value, deep=0):
    """JSON with one move or attack to a line"""
    if deep < 2 and value and isinstance(value, (dict, list)) and any(isinstance(v, dict) for v in (value.values() if isinstance(value, dict) else value)):
        tab, named = '\t' * (deep + 1), isinstance(value, dict)
        rows = [f'{json.dumps(k)}: {lines(v, deep + 1)}' for k, v in value.items()] if named else [lines(v, 2) for v in value]
        a, b = '{}' if named else '[]'
        return f'{a}\n{tab}' + f',\n{tab}'.join(rows) + '\n' + '\t' * deep + b
    return json.dumps(value, ensure_ascii=False)


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument('glb', type=pathlib.Path)
    ask.add_argument('card')
    ask.add_argument('--card', dest='picture', type=pathlib.Path)
    ask.add_argument('--size', type=float)
    ask.add_argument('more', nargs='*', metavar='key=value', help='anything else for unit.json')
    a = ask.parse_args()
    card = json.loads((UNITS.parent / 'data/rules.json').read_text())['cards'].get(a.card)
    if not card:
        ask.error(f'data/rules.json has no card named {a.card}')
    out = UNITS / a.card
    out.mkdir(exist_ok=True)

    body = Glb(a.glb.read_bytes())
    for name, data in body.pictures().items():
        kind = name.rsplit('_', 1)[1]
        side = WIDTH[kind]
        Image.open(io.BytesIO(data)).convert('RGB').resize((side, side), Image.LANCZOS).save(out / f'{kind}.webp', quality=88, method=6)
    body.drop_pictures()
    (out / 'body.glb').write_bytes(body.pack())
    if a.picture:
        Image.open(a.picture).convert('RGB').save(out / 'card.jpg', quality=90)

    said = json.loads(a.glb.with_suffix('.json').read_text())
    file = out / 'unit.json'
    unit = json.loads(file.read_text()) if file.exists() else {'size': 1, 'color': '#ffd873', 'weapon': 'weapon'}
    if a.size:
        unit['size'] = a.size
    end = None if card.get('ranged') else body.far_end('weapon')
    unit['weapon'] = 'weapon' if any(n.get('name') == 'weapon' for n in body.doc['nodes']) else ''
    unit['tip'] = 0 if end is None else round(float(np.linalg.norm(end)), 3)  # archers leave no trail
    unit['way'] = [0, -1, 0] if end is None else [round(float(v), 3) for v in end / np.linalg.norm(end)]
    pace = said.get('pace', said['walk'].get('pace'))
    if pace:
        unit['pace'] = round(pace * unit['size'], 3)
    for key in ('thud', 'late'):
        if key in said:
            unit[key] = said[key]
    moves = {k: {q: v[q] for q in ('len', 'hit', 'loop')} for k, v in said.items() if isinstance(v, dict) and 'len' in v}
    blows = [k for k in moves if k.startswith('atk')]
    unit.setdefault('blows', said.get('blows', {'one': blows, 'many': blows}))
    for word in a.more:
        key, value = word.split('=', 1)
        try:
            unit[key] = json.loads(value)
        except ValueError:
            unit[key] = value
    unit.pop('moves', None)  # last in the file
    unit['moves'] = moves
    file.write_text(lines(unit) + '\n')


main()
