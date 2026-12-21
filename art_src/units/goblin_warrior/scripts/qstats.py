"""quantise every raw frame to master68 (unit) and print unit-wide colour counts."""
import sys, os, glob
sys.path.insert(0, '/home/claude/deckhold/tools')
import numpy as np
from PIL import Image
from palette_lib import load_palette, allowed_colors, palette_rgb
from quantize_to_master import quantize
PAL = palette_rgb(allowed_colors(load_palette(), 'unit'))
from collections import Counter
c = Counter()
files = sorted(glob.glob('raw/*/f*.png')) + ['base/sw.png', 'base/ne.png']
for f in files:
    q = quantize(np.array(Image.open(f).convert('RGBA')), PAL)
    for p in q[q[..., 3] > 0][:, :3]: c['%02x%02x%02x' % tuple(p)] += 1
print(len(c)); print(c.most_common())
