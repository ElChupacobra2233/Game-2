"""What lies where on the ground of Kit's lane and yard, for air.ground().

    python tools/town/kit/lane.py

Writes game/town/kit/lane_stuff.png, lane_lie.png and lane_light.png, sixteen
pixels to a metre over x -22..20 and z -5.5..44 of the place. What the channels mean
stands in game/town/air/ground.gdshaderinc. The heights are place.gd, _high().
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

OUT = Path(__file__).resolve().parents[3]/"game/town/kit"
X0, X1, Z0, Z1, PX = -22., 20., -5.5, 44., 16
rng = np.random.default_rng(2252)
W, H = int((X1-X0)*PX), int((Z1-Z0)*PX)
x, z = np.meshgrid(X0+(np.arange(W)+.5)/PX, Z0+(np.arange(H)+.5)/PX)


def cloud(metres):
    a = nd.gaussian_filter(rng.standard_normal((H, W)), metres*PX, mode="reflect")
    return np.clip(.5+a/a.std()*.22, 0, 1)


def step(a, b, v):
    t = np.clip((v-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def save(name, *channels):
    Image.fromarray((np.clip(np.dstack(channels), 0, 1)*255+.5).astype(np.uint8), "RGBA").save(OUT/f"lane_{name}.png")


rough, fine, broad = cloud(.35), cloud(.18), cloud(1.6)
weave = .16*np.sin(z*.31)+.07*np.sin(z*.9+1)
rut = np.maximum(np.exp(-((x-weave+.78)/.23)**2), np.exp(-((x-weave-.80)/.23)**2))
rut *= step(-1.5, 2.5, z)
blade = cloud(.055)
lane = 1-step(1.72, 2.42, np.abs(x)+.75*(rough-.5)+.60*(blade-.5)+.35*(fine-.5))
# The weeds between the wheels: ragged, thin where somebody has stepped, never quite gone.
crown = step(.30, .62, np.exp(-((x-weave)/.34)**2)*(.55+.9*(rough-.2))+.55*(blade-.5)+.3*(fine-.5))*step(1.5, 6., z+2*rough)
end = 1-step(-3.3, -1.8, z+rough)                       # Where everybody has turned round and stood.
path = np.exp(-((z-.95-.08*np.sin(x*2))/.46)**4)*step(-6.7, -6.0, x)*(1-step(-2.6, -2.0, x))
yard = step(-8.8, -8.0, x)*(1-step(-2.7, -2.3, x))*step(-3.9, -3.4, z)*(1-step(3.4, 3.9, z))
bank = 1-step(-4.1, -3.4, z+.5*(rough-.5))

gravel = lane*(1-.85*crown)*(1-rut*(.62+.30*step(.3, .6, broad)))
gravel = np.maximum(gravel, path*step(.25, .5, rough))*(1-bank)
mud = np.clip(lane*rut*(.55+.45*step(.3, .6, broad))+.6*end*lane+.55*path*(1-step(.3, .6, rough))+yard*.35*step(.55, .75, broad)+bank, 0, 1)
grass = np.clip(1-lane-path, 0, 1)*(1-.5*yard*step(.55, .75, broad))*(1-bank*.7)
grass = np.maximum(grass, lane*crown*.9)
total = np.maximum(gravel+mud+grass, 1e-3)
save("stuff", 0*x, gravel/total, mud/total, grass/total)

water = .25+rut*(.10+.18*step(.32, .62, broad))+.20*end*lane*step(.4, .6, rough)+.10*yard*broad+.12*path*step(.5, .7, broad)
leaves = np.clip(step(2.0, 6.5, np.abs(x+2*(x < -8)))*step(.42, .7, fine)*.8+.35*step(.62, .8, rough)*(1-rut), 0, 1)
save("lie", water, .8*rut, leaves*(1-bank), 0*x)

# The porch and the house keep the sky off what lies under them.
near = np.clip(np.minimum(np.minimum(x+13.6, -5.8-x), np.minimum(z+3., 3.-z)), -3, 3)
sky = 1-.78*step(-.7, .5, near)
sky *= 1-.45*step(5., 14., np.abs(x+2))
save("light", sky, 0*x+1, 0*x+1, 0*x+1)
