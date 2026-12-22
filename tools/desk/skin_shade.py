"""How much of the room the writing hand takes from the paper around it.

Casts rays from the paper past hand, pencil, cuff and forearm and lays three
soft ellipses over what they find. Writes the numbers into
game/desk/pencil/contact.gdshaderinc. Run it after skin_build.py has changed
the pencil hold.
"""
import re
import numpy as np
from scipy.optimize import least_squares
import skin_glb
from skin_build import OUT, rays
from skin_hand import unit

# Cuff and forearm as writing.gd fastens them, with the elbow over the desk.
WRIST, ARM, ACROSS = np.array([.1285, .0261, .0500]), unit(np.array([.043, .012, .057])), np.array([-.030, .048, .021])
STEP, FAR, COUNT = .003, .4, 300
START = np.array([[.7, .070, -.005, .5, .06, .035], [.9, .118, .06, .9, .09, .035], [.7, .20, .13, .9, .14, .05]])


def scene():
	points, faces, base = [], [], 0
	for node in ("Grip", "Pencil", "Sleeve"):
		for part in skin_glb.surfaces(OUT/"pencil"/"writing.glb", node).values():
			p, f = part["POSITION"].astype(float), part["faces"].astype(int)
			if node == "Sleeve":
				across = unit(ACROSS-ARM*(ARM@ACROSS))
				p = p@np.column_stack((across, np.cross(ARM, across), ARM)).T+WRIST
				p[:, 1] = np.maximum(p[:, 1], .0006)
			points.append(p)
			faces.append(f+base)
			base += len(p)
	return rays(np.vstack(points), np.vstack(faces))


def openness(p):
	s, rng, free = scene(), np.random.default_rng(3), np.zeros(len(p))
	at = np.column_stack((p[:, 0], np.full(len(p), .00005), p[:, 1])).astype('f')
	for _ in range(COUNT):
		d = unit([0., 1., 0.]+unit(rng.normal(size=at.shape))*.999)
		d[:, 1] = np.abs(d[:, 1])
		free += s.run(at, d.astype('f'), query='DISTANCE') > FAR
	return free/COUNT


def lobes(t, p):
	out = np.ones(len(p))
	for much, x, z, turn, a, b in t.reshape(3, 6):
		d, way = p-[x, z], np.array([np.cos(turn), np.sin(turn)])
		out *= 1.-np.clip(much, 0., .96)*np.exp(-(d@way/a)**2-(d@[-way[1], way[0]]/b)**2)
	return out


if __name__ == "__main__":
	x, z = np.meshgrid(np.arange(-.06, .30, STEP), np.arange(-.13, .25, STEP))
	p = np.column_stack((x.ravel(), z.ravel()))
	free = openness(p)
	# What lies in the open beside the hand counts, not the darkness under it.
	weight = (free > .12)/(.25+free)
	fit = least_squares(lambda t: (lobes(t, p)-free)*weight, START.ravel(), x_scale=np.abs(START.ravel())+.02).x
	print("Off by %.3f beside the hand" % np.sqrt(((lobes(fit, p)-free)[free > .25]**2).mean()))
	path = OUT/"pencil"/"contact.gdshaderinc"
	text = path.read_text()
	lines = []
	for i, (much, a, b, turn, long_, wide) in enumerate(fit.reshape(3, 6)):
		lines.append("const float HAND_NEAR_%d = %.3f;" % (i, min(much, .96)))
		lines.append("const vec2 HAND_AT_%d = vec2(%.4f,%.4f), HAND_WAY_%d = vec2(%.4f,%.4f), HAND_SIZE_%d = vec2(%.4f,%.4f);" % (
			i, a, b, i, np.cos(turn), np.sin(turn), i, abs(long_), abs(wide)))
	block = "// Written by tools/desk/skin_shade.py.\n"+"\n".join(lines)+"\n\n"
	text = re.sub(r"// Written by tools/desk/skin_shade\.py\.\n(?:const [^\n]*\n)+\n", "", text)
	text = text.replace("float contact_profile(", block+"float contact_profile(", 1)
	path.write_text(text)
