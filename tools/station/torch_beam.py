"""The beam of the station's flashlight, traced through its own reflector.

A krypton bulb sits a little off the focus of a pressed steel mirror. Its coil
is imaged many times over by a surface that was never smooth, which is why such
a beam has a bright knot, uneven rings and a wide dim skirt with a hard rim
where the bulb is seen directly past the edge of the mirror.

Writes game/world/finishes/torch_beam.png. The middle of the picture is the axis.
Distance from it is the square root of the tangent of the angle, WIDE at the
border, and the value is the square root of the intensity, 1 at the knot.
torch.gdshaderinc reads it back.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

OUT = Path(__file__).resolve().parents[2] / 'game/world/finishes/torch_beam.png'
SIZE = 256
WIDE = .72				# Tangent of the widest angle in the map.
FOCUS = 5.0				# Millimetres. The mirror is 50 mm wide and 31 mm deep.
DEPTH = 31.
SOCKET = 5.2
rng = np.random.default_rng(1961)
# The dents that a press leaves, a few millimetres apart, as waves of slope.
WAVES = 22
_bearing = rng.uniform(0., 2.*np.pi, WAVES)
_number = 2.*np.pi/rng.uniform(3.4, 11., WAVES)
_phase = rng.uniform(0., 2.*np.pi, WAVES)
_tilt = rng.uniform(.5, 1., WAVES)*.0062


def ripple(x, y):
	"""Slopes of the mirror's surface towards x and y: lathe rings and dents."""
	r = np.hypot(x, y)+1e-6
	ring = .0105*np.sin(r*1.35+.5)+.0060*np.sin(r*3.3+1.3)
	sx, sy = ring*x/r, ring*y/r
	for b, k, f, t in zip(_bearing, _number, _phase, _tilt):
		wave = t*np.cos(k*(np.cos(b)*x+np.sin(b)*y)+f)
		sx += wave*np.cos(b)
		sy += wave*np.sin(b)
	return sx, sy


def trace(count):
	# A coil 3 mm long, across the axis, burnt a little out of true.
	at = rng.uniform(-1.5, 1.5, count)
	wind = rng.uniform(0., 2.*np.pi, count)
	p = np.stack([.18+at, .10+.22*np.cos(wind)+.10*at*at, FOCUS+.80+.22*np.sin(wind)+.09*at], 1)
	z = rng.uniform(-1., 1., count)
	a = rng.uniform(0., 2.*np.pi, count)
	s = np.sqrt(1.-z*z)
	d = np.stack([s*np.cos(a), s*np.sin(a), z], 1)
	weight = np.sqrt(np.maximum(0., 1.-d[:, 0]**2))		# A wire shines across itself.
	# Meet the paraboloid x*x+y*y = 4*f*z.
	qa = d[:, 0]**2+d[:, 1]**2
	qb = 2.*(p[:, 0]*d[:, 0]+p[:, 1]*d[:, 1])-4.*FOCUS*d[:, 2]
	qc = p[:, 0]**2+p[:, 1]**2-4.*FOCUS*p[:, 2]
	root = np.sqrt(np.maximum(0., qb*qb-4.*qa*qc))
	t = (-qb+root)/np.maximum(2.*qa, 1e-9)
	hit = p+d*t[:, None]
	bounced = (hit[:, 2] < DEPTH) & (np.hypot(hit[:, 0], hit[:, 1]) > SOCKET)
	free = (hit[:, 2] >= DEPTH) & (d[:, 2] > 0.)
	n = np.stack([-hit[:, 0], -hit[:, 1], np.full(count, 2.*FOCUS)], 1)
	n /= np.linalg.norm(n, axis=1)[:, None]
	n[:, :2] += np.stack(ripple(hit[:, 0], hit[:, 1]), 1)+rng.normal(0., .0048, (count, 2))
	n /= np.linalg.norm(n, axis=1)[:, None]
	out = d-2.*np.sum(d*n, 1)[:, None]*n
	out = np.where(free[:, None], d, out)
	power = weight*np.where(free, .92, .92*.74)*(bounced | free)
	good = (out[:, 2] > .05) & (power > 0.)
	return out[good], power[good]


def main():
	total = np.zeros((SIZE, SIZE))
	for _ in range(20):
		out, power = trace(1_500_000)
		x, y = out[:, 0]/out[:, 2], out[:, 1]/out[:, 2]
		r = np.hypot(x, y)
		k = np.sqrt(r/WIDE)/np.maximum(r, 1e-9)
		u, v = .5+.5*x*k, .5+.5*y*k
		h, _, _ = np.histogram2d(v, u, SIZE, [[0, 1], [0, 1]], weights=power)
		total += h
	# Solid angle of each cell of the map.
	c = (np.arange(SIZE)+.5)/SIZE*2.-1.
	cx, cy = np.meshgrid(c, c)
	m = np.maximum(np.hypot(cx, cy), 1./SIZE)
	tangent = m*m*WIDE
	area = 2.*WIDE*WIDE*m*m*(2./SIZE)**2/(1.+tangent**2)**1.5
	beam = total/area
	# The lens has been in a drawer with keys. It spreads a little of the light.
	beam = gaussian_filter(beam, .8)
	beam = .90*beam+.06*gaussian_filter(beam, 5.)+.04*gaussian_filter(beam, 18.)
	knot = np.percentile(beam[m < .28], 97.)
	beam = np.clip(beam/knot, 0., 1.)
	# Nothing beyond the rim, and no edge of the picture in the skirt.
	beam *= np.clip((1.-m)/.03, 0., 1.)
	Image.fromarray(np.uint8(np.sqrt(beam)*255.+.5), 'L').save(OUT, optimize=True)
	for degrees in (0, 1, 2, 3, 5, 8, 12, 18, 25, 30, 34):
		at = np.sqrt(np.tan(np.radians(degrees))/WIDE)
		ring = beam[np.abs(m-at) < .02]
		print(f'{degrees:3d} deg  mean {ring.mean():.4f}  lo {ring.min():.4f}  hi {ring.max():.4f}')
	flux = float((beam*area).sum())
	print('flux per unit of the knot', round(flux, 4))


main()
