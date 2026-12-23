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
WEST, NORTH, WIDE, DEEP = -760., -540., 128, 112	# corner and cells of the ground

NODES = {
	"st": (-330,200,.4), "lot": (-378,202,.3), "sheriff": (-352,-92,1.0),
	"sc": (-312,-352,1.4), "school": (-352,-404,1.5), "xr": (282,-322,1.2),
	"cider": (392,-352,-4.5), "sheds": (338,-226,.6), "exchange": (346,176,.5),
	"kj": (62,250,.5), "kit": (92,428,-.1), "bench": (-676,436,7.),
}
# Name, from, to, points between with their height.
ROADS = [
	("first", "st", "sheriff", [(-333,120,.5),(-354,20,.8)]),
	("north", "sheriff", "sc", [(-344,-180,1.2),(-322,-270,1.4)]),
	("school", "sc", "school", [(-332,-378,-.2)]),
	("highway", "sc", "xr", [(-220,-376,1.8),(-90,-352,2.4),(60,-374,2.),(180,-342,-.2)]),
	("cider", "xr", "cider", [(320,-334,.6),(352,-342,-1.4)]),
	("packing", "xr", "sheds", [(322,-282,.9)]),
	("levee", "sheds", "exchange", [(342,-130,.5),(318,-20,.9),(338,90,.6)]),
	("orchard", "exchange", "kj", [(300,226,.4),(180,238,.7)]),
	("poles", "kj", "st", [(-40,236,.4),(-150,222,.6),(-250,206,.4)]),
	("lane", "kj", "kit", [(66,300,.5),(82,362,-.2)]),
	("bench", "st", "bench", [(-352,262,.6),(-440,322,2.2),(-560,372,4.8)]),
	("lot", "st", "lot", []),
]
RIVER = np.array([(452,-600),(428,-420),(420,-300),(436,-120),(428,60),(440,250),(330,390),(180,452),(60,486),(-120,560),(-300,680)],float)

def curve(points: np.ndarray, before=None, after=None) -> np.ndarray:
	"""Centripetal enough for a road: Catmull-Rom, then evenly resampled."""
	p = np.vstack([2*points[0]-points[1] if before is None else before,points,2*points[-1]-points[-2] if after is None else after])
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
	full = {name:[NODES[a],*between,NODES[b]] for name,a,b,between in ROADS}
	# Where a road goes on under another name it must not have a kink.
	joined = {"first":(None,"north"),"north":("first",None),"packing":(None,"levee"),"levee":("packing","orchard"),"orchard":("levee",None)}
	for name,a,b,between in ROADS:
		before,after = joined.get(name,(None,None))
		line = curve(np.array(full[name],float),before and full[before][-2],after and full[after][1])
		roads[name] = {"from":a,"to":b,"line":[[round(float(v),3) for v in (x,y,z)] for x,z,y in line]}
	xs = WEST+CELL*np.arange(WIDE+1); zs = NORTH+CELL*np.arange(DEEP+1)
	spots = np.stack(np.meshgrid(xs,zs),-1).reshape(-1,2)
	# The bank falls to the river and rises to the bench in the west.
	bank,_ = nearest(spots,RIVER)
	land = 1.1+2.2*np.sin(spots[:,0]*.013+1.)*np.sin(spots[:,1]*.011)+.7*np.sin(spots[:,0]*.041)*np.cos(spots[:,1]*.037)
	land += np.clip((-420-spots[:,0])/40,0,9)
	land = land*np.clip((bank-30)/110,0,1)-5.5*np.clip(1-bank/95,0,1)
	east = spots[:,0]>np.interp(spots[:,1],RIVER[:7,1],RIVER[:7,0])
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
	ring = sum(np.linalg.norm(np.diff(np.array(roads[n]["line"]),axis=0),axis=1).sum() for n in ("first","north","highway","packing","levee","orchard","poles"))
	OUT.write_text(json.dumps({"roads":roads,"ground":{"at":[WEST,NORTH],"cell":CELL,"wide":WIDE,"deep":DEEP,"high":[round(float(v),2) for v in ground]}},separators=(",",":"))+"\n")
	for n,r in roads.items(): print(f"{n:9} {np.linalg.norm(np.diff(np.array(r['line']),axis=0),axis=1).sum():6.0f} m")
	print(f"ring {ring:.0f} m, {OUT.stat().st_size//1024} KB")

if __name__ == "__main__": main()
