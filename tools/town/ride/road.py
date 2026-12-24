"""The ring road of the west bank: one plan for the driving, the ground and the signs.

    python3 tools/town/ride/road.py        writes game/town/ride/road.json

Metres, local to the place, +x east, -z north. The road surface is y. Roads run
through their points as smooth curves, sampled every STEP metres.
"""
import json
from pathlib import Path
import numpy as np

OUT = Path(__file__).resolve().parents[3]/"game/town/ride/road.json"
STEP = 3.
CELL = 10.

# The plan is the wall map (game/art/map.png) at half its true size: one of its
# 3000 pixels is SCALE metres of road. MIDDLE is the middle of the ring.
SCALE = 1.15
MIDDLE = (1055,1170)

def spot(px, py, y=0.):
	return ((px-MIDDLE[0])*SCALE,(py-MIDDLE[1])*SCALE,y)

NODES = {
	"st": spot(715,1340,.4), "gate": spot(765,1340,.4), "lot": spot(765,1385,.3),
	"turn": spot(715,1000,1.2), "school": spot(495,905,1.6), "low": spot(1395,1000,.8),
	"cider": spot(1590,1000,-4.5), "fire": spot(1395,780,1.0), "exchange": spot(1395,1340,.5),
	"kit": spot(1569,1356,-.1), "bench": spot(431,1685,8.),
}
# Name, from, to, points between with their height. Kit's lane is not on the print.
ROADS = [
	("first", "st", "turn", [spot(718,1260,.5),spot(712,1150,.9),spot(717,1070,1.1)]),
	("school", "turn", "school", [spot(690,1000,1.),spot(660,1001,-.2),spot(600,1000,1.1),spot(520,1000,1.3),spot(497,982,1.3),spot(495,945,-.2)]),
	("highway", "turn", "low", [spot(750,1000,.9),spot(785,1000,-.2),spot(850,998,1.),spot(1000,1003,1.6),spot(1175,1000,1.9),spot(1300,998,1.2)]),
	("cider", "low", "cider", [spot(1440,1000,.5),spot(1500,1000,-1.4)]),
	("fire", "low", "fire", [spot(1396,960,.6),spot(1393,930,-.2),spot(1397,860,.8),spot(1395,806,-.2)]),
	("levee", "low", "exchange", [spot(1397,1080,.6),spot(1391,1180,.9),spot(1397,1270,.6)]),
	("lane", "exchange", "kit", [spot(1425,1340,.4),spot(1448,1344,-.2),spot(1500,1338,.6),spot(1544,1350,-.2)]),
	("poles", "exchange", "gate", [spot(1290,1342,.4),spot(1130,1336,.7),spot(960,1343,.5),spot(840,1339,.4)]),
	("home", "gate", "st", []),
	("bench", "st", "bench", [spot(660,1358,.5),spot(560,1363,1.),spot(440,1360,2.),spot(364,1378,3.),spot(305,1440,4.),spot(293,1505,5.),spot(325,1580,6.2),spot(380,1636,7.2)]),
	("lot", "gate", "lot", []),
]
RING = ("first","highway","levee","poles","home")
# tools/map/survey.py RIVER, as far as anybody can see it from the road.
RIVER = np.array([spot(*p)[:2] for p in [(1528,430),(1507,574),(1561,660),(1598,780),(1689,911),(1610,1000),(1557,1102),(1504,1147),(1557,1227),(1692,1325),(1754,1421),(1710,1508),(1550,1583),(1462,1663),(1325,1701),(1201,1838)]])
WEST, NORTH, WIDE, DEEP = -960., -560., 178, 130	# corner and cells of the ground

def curve(points: np.ndarray) -> np.ndarray:
	"""Centripetal enough for a road: Catmull-Rom, then evenly resampled."""
	p = np.vstack([2*points[0]-points[1],points,2*points[-1]-points[-2]])
	t = np.linspace(0,1,80,endpoint=False)[:,None]
	parts = []
	for a,b,c,d in zip(p,p[1:],p[2:],p[3:]):
		parts.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t**2+(3*b-a-3*c+d)*t**3))
	line = np.vstack([*parts,points[-1:]])
	far = np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(line[:,:2],axis=0),axis=1))])
	want = np.linspace(0,far[-1],max(2,round(far[-1]/STEP))+1)
	return np.stack([np.interp(want,far,line[:,k]) for k in range(3)],1)

def nearest(spots: np.ndarray, line: np.ndarray):
	"""Distance to a polyline and the third column there."""
	best = np.full(len(spots),1e9); high = np.zeros(len(spots))
	for a,b in zip(line,line[1:]):
		way = b[:2]-a[:2]
		t = np.clip((spots-a[:2])@way/max(way@way,1e-9),0,1)
		d = np.linalg.norm(spots-a[:2]-t[:,None]*way,axis=1)
		near = d<best
		best[near] = d[near]
		if len(a)>2: high[near] = (a[2]+t*(b[2]-a[2]))[near]
	return best,high

def main():
	roads = {}
	for name,a,b,between in ROADS:
		line = curve(np.array([NODES[a],*between,NODES[b]],float))
		roads[name] = {"from":a,"to":b,"line":[[round(float(v),3) for v in (x,y,z)] for x,z,y in line]}
	xs = WEST+CELL*np.arange(WIDE+1); zs = NORTH+CELL*np.arange(DEEP+1)
	spots = np.stack(np.meshgrid(xs,zs),-1).reshape(-1,2)
	# The bank falls to the river and rises to the bench in the west.
	bank,_ = nearest(spots,RIVER)
	land = 1.1+2.2*np.sin(spots[:,0]*.013+1.)*np.sin(spots[:,1]*.011)+.7*np.sin(spots[:,0]*.041)*np.cos(spots[:,1]*.037)
	land += np.clip((-560-spots[:,0])/40,0,9)+np.clip((spots[:,1]-300)/60,0,5)*(spots[:,0]<-420)
	land = land*np.clip((bank-30)/110,0,1)-5.5*np.clip(1-bank/95,0,1)
	east = spots[:,0]>np.interp(spots[:,1],RIVER[:9,1],RIVER[:9,0])
	land[east & (bank>90)] += 6
	near = np.full(len(spots),1e9); high = np.zeros(len(spots))
	for road in roads.values():
		line = np.array(road["line"])[:,[0,2,1]]
		d,h = nearest(spots,line)
		take = d<near
		near[take] = d[take]; high[take] = h[take]
	# A ditch beside the shoulder, then the land as it likes.
	blend = np.clip((near-9)/34,0,1); blend = blend*blend*(3-2*blend)
	ground = (high-.75)*(1-blend)+land*blend
	ring = sum(np.linalg.norm(np.diff(np.array(roads[n]["line"]),axis=0),axis=1).sum() for n in RING)
	OUT.write_text(json.dumps({"roads":roads,"ground":{"at":[WEST,NORTH],"cell":CELL,"wide":WIDE,"deep":DEEP,"high":[round(float(v),2) for v in ground]}},separators=(",",":"))+"\n")
	for n,r in roads.items(): print(f"{n:9} {np.linalg.norm(np.diff(np.array(r['line']),axis=0),axis=1).sum():6.0f} m")
	print(f"ring {ring:.0f} m, {OUT.stat().st_size//1024} KB")

if __name__ == "__main__": main()
