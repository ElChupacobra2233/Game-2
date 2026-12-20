"""Bake large and small contact shadows into a room-space volume in ~4s.

Run `godot --headless --path game --script ../tools/station/trace.gd` first.
Runtime needs neither light baking support nor screen-space ambient occlusion.
"""
from pathlib import Path
import json
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

HOME = Path(__file__).resolve().parents[2]
VOLUMES = HOME / 'build/station/volumes.json'
FINISHES = HOME / 'game/world/finishes'
ORIGIN = np.array([-4,-.0625,-1.875])
RESOLUTION = np.array([256,96,320])
SCALE = 32.

mask = np.zeros(RESOLUTION, dtype='float32')
for limits in json.loads(VOLUMES.read_text()):
    lo,hi = (np.array(limits).reshape((2,3))-ORIGIN)*SCALE
    low = np.clip(np.round(lo).astype(int),0,RESOLUTION)
    high = np.clip(np.round(hi).astype(int),0,RESOLUTION)
    mask[tuple(slice(a,b) for a,b in zip(low,high))]=1.

# Combine three cone widths. Thin hardware makes local contact, while wall
# geometry and furniture influence the indirect illumination of the next metre.
broad = gaussian_filter(mask,8.,mode='nearest')
medium = gaussian_filter(mask,3.,mode='nearest')
fine = gaussian_filter(mask,1.25,mode='nearest')
occupied = .34*fine+.40*medium+.26*broad
occlusion = np.clip((occupied-.216)*1.51,0,.68)
atlas = np.round((1.-occlusion)*255).astype('uint8').transpose(1,2,0)
flat = atlas.reshape(8,12,320,256).transpose(0,2,1,3).reshape(2560,3072)
Image.fromarray(flat).save(FINISHES/'contact_volume.png',optimize=True)
