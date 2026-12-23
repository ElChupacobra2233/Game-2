"""Softens the sharpest peaks in the old woman's breath: python tools/town/house/breath.py
Same recipe as tools/town/common/make.py, so run it again whenever that has made line/breath_old anew."""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"common"))
import make

recipe, rms, peak, loop, _, chance = make.SOUNDS["line/breath_old"]
make.d.seed(chance)
x = make.finish(recipe(), rms, peak, loop)
MOST = 10**(-15.5/20)			# The most from one sample to the next. The ear of hear.py took more for a click.
reach = round(.008*make.d.SR)	# 8 ms down and 8 ms up again
bell = .5+.5*np.cos(np.pi*np.arange(-reach, reach+1)/reach)
for _ in range(400):
    step = np.abs(np.diff(x)); at = int(step.argmax())
    if step[at] <= MOST: break
    dip = np.ones(len(x)+2*reach)
    dip[at:at+2*reach+1] -= (1-.97*MOST/step[at])*bell
    x = x*dip[reach:len(x)+reach]
make.d.write(make.OUT/"line/breath_old.ogg", x)
