"""The stuffs that the ground outdoors is made of, eight tiles of 1.4 metres.

  ground_tiles.webp	colour as it is dry in daylight, roughness in alpha
  ground_relief.webp	slope right and down, height, cavity

They are stacks for a sampler2DArray, four across and two down. Every tile
repeats at its edges, and town/air/ground.gdshaderinc cuts it up so that this
does not show. NumPy only, one seed per tile.

  python ground.py [--only=asphalt,gravel] [--look=DIR]
  python ground.py --only=		packs again what build/town/ground holds
"""
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage
from scipy.spatial import cKDTree

HERE = Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parents[1]/"storm"))
from lot_kit import Paint,display,mix,smooth,tint,unit

AIR = HERE.parents[2]/"game"/"town"/"air"
KEEP = HERE.parents[2]/"build"/"town"/"ground"
SIDE = 1.4
PIXELS = 1024
DENSITY = PIXELS/SIDE
# How far each relief reaches up in metres, as ground.gdshaderinc has it.
HIGH = dict(asphalt=.0050,cracked=.0070,gravel=.0260,mud=.0220,grass=.0420,litter=.0220,concrete=.0035,moss=.0300)
ORDER = list(HIGH)


def paper(seed,colour="808080",rough=.8):
	p = Paint(SIDE,SIDE,DENSITY,seed,colour,rough)
	return p


def stones(p,cell,low,high,skew=2.,near=6,sides=6,bevel=.35,tilt=.25,sunk=.0,flat=.0):
	"""Crushed stone, lying loose. Gives the height in metres, which stone is on
	top, how far inside it each pixel lies, and the size of each stone."""
	rng = p.rng
	n = int(round(SIDE/cell)); cell = SIDE/n
	i,j = np.meshgrid(np.arange(n),np.arange(n))
	at = (np.stack([i,j],-1).reshape(-1,2)+.5+rng.uniform(-.48,.48,(n*n,2)))*cell
	size = low+(high-low)*rng.random(n*n)**skew
	way = rng.uniform(0.,6.283,n*n)[:,None]+np.arange(sides)*6.283/sides+rng.normal(0.,.22,(n*n,sides))
	reach = size[:,None]*rng.uniform(.72,1.12,(n*n,sides))
	stretch = rng.uniform(1.,1.55,n*n); turn = rng.uniform(0.,3.1416,n*n)
	rise = rng.uniform(-sunk,1.-sunk,n*n)
	lean = rng.normal(0.,tilt,(n*n,2))
	margin = high*2.5
	copies,whose = [],[]
	for a in (-1,0,1):
		for b in (-1,0,1):
			q = at+[a*SIDE,b*SIDE]
			on = ((q>-margin)&(q<SIDE+margin)).all(1)
			copies.append(q[on]); whose.append(np.flatnonzero(on))
	q,whose = np.concatenate(copies),np.concatenate(whose)
	px = np.stack([p.X,SIDE-p.Y],-1).reshape(-1,2)
	# A little warp, or every edge would be a ruler's.
	px = px+np.stack([(p.cloud(.012,.0014,1.1)-.5),(p.cloud(.012,.0014,1.1)-.5)],-1).reshape(-1,2)*size.mean()*1.1
	_,hit = cKDTree(q).query(px,k=near,workers=2)
	best = np.full(len(px),-9.); who = np.zeros(len(px),int); inside = np.zeros(len(px))
	for k in range(near):
		w = whose[hit[:,k]]; off = px-q[hit[:,k]]
		c,s = np.cos(turn[w]),np.sin(turn[w])
		x,y = (off[:,0]*c+off[:,1]*s)*stretch[w],(-off[:,0]*s+off[:,1]*c)/stretch[w]**.3
		d = np.full(len(px),-9.)
		for m in range(sides): d = np.maximum(d,x*np.cos(way[w,m])+y*np.sin(way[w,m])-reach[w,m])
		deep = -d/size[w]
		h = np.where(deep>0.,(1.-np.exp(-deep/bevel))*(1.-flat)+flat*np.clip(deep/.08,0.,1.),-9.)
		h = np.where(deep>0.,size[w]*(h*.8+rise[w]*.7+(x*lean[w,0]+y*lean[w,1])/size[w]*.35),-9.)
		take = h>best
		best = np.where(take,h,best); who = np.where(take,w,who); inside = np.where(take,deep,inside)
	s = (p.h,p.w)
	return best.reshape(s),who.reshape(s),np.clip(inside,0.,1.).reshape(s),size


def minerals(rng,n,palette):
	"""A colour for each stone out of a list of (share, dark, light)."""
	share = np.cumsum([a for a,_,_ in palette]); pick = np.searchsorted(share/share[-1],rng.random(n)).clip(0,len(palette)-1)
	t = rng.random(n)[:,None]
	return np.array([tint(a) for _,a,_ in palette])[pick]*(1.-t)+np.array([tint(b) for _,_,b in palette])[pick]*t


RIVER = [(.34,"3c3f41","5e6264"),(.20,"4c4a46","7a766e"),(.14,"5a4c40","806c58"),(.12,"2b2c2e","414446"),(.10,"8a857a","aaa598"),(.07,"4a5450","66706a"),(.03,"6d4a3a","8a5c46")]


def asphalt(p,seed=0):
	"""Thirty winters old. The black has gone from the tops of the stones and
	sits between them, with sand and the dust of studded tyres."""
	h,who,inside,size = stones(p,.0054,.0017,.0068,2.6,near=6,sides=6,bevel=.30,tilt=.20,sunk=.35,flat=.35)
	stone = minerals(p.rng,len(size),RIVER)[who]
	stone = stone*(.86+.28*p.cloud(.0035,.0012,.8))[...,None]
	bed = .0013*(p.cloud(.006,.0013,.9)-.5)+.0016*(p.cloud(.12,.006,1.4)-.5)
	sand = p.cloud(.0028,.0011,.5)
	top = np.maximum(h-.0016,bed)
	held = smooth(.0000,.0011,h-.0016-bed)*smooth(.02,.22,inside)
	black = mix(tint("26262a"),tint("4a4743"),(sand*.75+.25*p.cloud(.05))[...,None])
	# A skin of tar still lies on some of them.
	skin = smooth(.42,.72,p.cloud(.16,.004,1.2)*.75+.25*p.rng.random(len(size))[who])
	p.colour = mix(black,mix(stone,black*1.15,(skin*.62)[...,None]),held[...,None])
	p.height = top
	p.rough = mix(.86,.62,held)+.08*(sand-.5)
	p.colour *= (.88+.24*p.cloud(.5,.03,1.5))[...,None]
	return p


def cracked(p):
	"""The same where the frost has been under it: a net of cracks, the pieces
	a little out of level, moss and mud in the joints, a patch gone over with tar."""
	asphalt(p)
	d,e,i = p.cells(.115)
	bend = (p.cloud(.03,.002,1.1)-.5)*.012
	off = (e-d)*.5+bend
	wide = .0009+.0036*smooth(.25,.85,p.cloud(.25,.02))
	gone = smooth(.30,.46,p.cloud(.32,.03,1.3))
	line = (1.-smooth(wide*.5,wide*1.5,np.abs(off)))*gone
	d2,e2,_ = p.cells(.045)
	fine = (1.-smooth(.0004,.0014,np.abs((e2-d2)*.5+bend*.5)))*smooth(.52,.66,p.cloud(.32,.03,1.3))
	tilt = p.rng.normal(0.,1.,(4000,3))
	step = tilt[i%4000,0]*.0007+(p.X%.115*tilt[i%4000,1]+p.Y%.115*tilt[i%4000,2])*.006
	p.height += (step-step.mean())*gone*smooth(.0,.02,np.abs(off))
	crumbs = smooth(.35,.75,p.cloud(.02,.0016,1.))*smooth(.014,.0,np.abs(off))*gone
	p.colour *= (1.-.35*crumbs)[...,None]
	p.height -= .0012*crumbs
	fill = p.cloud(.05,.002,1.1)
	p.lay(np.maximum(line,fine*.8),mix(tint("0e0d0c"),tint("2b2a18"),smooth(.45,.65,fill)[...,None]),.9,None,-.0045)
	return p


def gravel(p):
	"""A shoulder: crushed basalt rolled into its own fines."""
	h,who,inside,size = stones(p,.0145,.0045,.0175,1.8,near=7,sides=7,bevel=.42,tilt=.45,sunk=.45)
	h2,who2,in2,size2 = stones(p,.0052,.0012,.0042,1.6,near=5,sides=6,bevel=.40,tilt=.4,sunk=.4)
	bed = .0032*(p.cloud(.07,.004,1.4)-.35)+.0010*(p.cloud(.0045,.0011,.7)-.5)
	small = np.maximum(bed,h2*.9-.0008)
	is_small = h2*.9-.0008>bed
	dust = mix(tint("3a342b"),tint("655c4e"),p.cloud(.004,.0011,.6)[...,None])
	c2 = minerals(p.rng,len(size2),RIVER)[who2]*.9
	base = np.where(is_small[...,None],c2,dust)
	big = h-.0050>small
	c1 = minerals(p.rng,len(size),RIVER)[who]
	c1 = c1*(.80+.40*p.cloud(.006,.0011,.9))[...,None]
	# Fines have settled on whatever lies flat.
	c1 = mix(c1,dust,(.45*smooth(.40,.75,p.cloud(.05,.002,1.1))*smooth(.35,.95,inside))[...,None])
	p.colour = np.where(big[...,None],c1,base)
	p.height = np.where(big,h-.0050,small)
	p.height += .0002*(p.cloud(.003,.0011,.5)-.5)
	p.rough = np.where(big,.68,.90)+.06*(p.cloud(.01,.0015)-.5)
	needles(p,150,.030,"5a4528","2e2415")
	return p


def strokes(p,n,long,wide,rise,bend=.25,dark="2c3018",light="66703a",lift=0.,way=None,spread=9.,tip=.25,over=2,rough=.6,batch=1):
	"""Blades, needles and twigs that lie about: each one a tapered line with a
	round back. Drawn one by one on top of each other, the later the higher."""
	rng = p.rng
	W = p.w
	high = p.height.copy(); colour = p.colour.copy(); rough_ = p.rough.copy()
	a = rng.uniform(0.,6.283,n) if way is None else way+rng.normal(0.,spread,n)
	x,y = rng.random(n)*SIDE,rng.random(n)*SIDE
	l = long*rng.uniform(.45,1.2,n); w = wide*rng.uniform(.6,1.3,n)
	b = rng.normal(0.,bend,n)/long
	z0 = rise*rng.uniform(.0,1.,n)*np.linspace(.55,1.,n)
	t = rng.random(n)[:,None]
	cols = tint(dark)*(1.-t)+tint(light)*t
	k = DENSITY
	for i in range(n):
		m = max(4,int(l[i]*k*1.3)); s = np.linspace(0.,1.,m)
		g = a[i]+b[i]*l[i]*s
		cx = x[i]+np.cumsum(np.cos(g))*l[i]/m; cy = y[i]+np.cumsum(np.sin(g))*l[i]/m
		half = w[i]*.5*(1.-(1.-tip)*s**1.6)
		r = int(np.ceil(half.max()*k))+1
		o = np.arange(-r,r+1)
		nx,ny = -np.sin(g),np.cos(g)
		# Across the blade, a pixel at a time, twice as dense as the pixels lie.
		q = np.linspace(-1.,1.,max(3,int(half.max()*k*2.6)+1))
		X = ((cx[:,None]+nx[:,None]*half[:,None]*q)*k).astype(int)%W
		Y = ((cy[:,None]+ny[:,None]*half[:,None]*q)*k).astype(int)%W
		Z = z0[i]+lift*l[i]*np.sin(np.minimum(1.,s*1.1)*np.pi)[:,None]+w[i]*.42*np.sqrt(np.maximum(0.,1.-q*q))
		Z = Z+high[Y,X]*.35 if lift==0. else Z
		on = Z>high[Y,X]
		Yo,Xo = Y[on],X[on]
		high[Yo,Xo] = np.broadcast_to(Z,Y.shape)[on]
		tone = (.72+.42*np.sqrt(np.maximum(0.,1.-q*q)))*np.ones((m,1))*(1.-.25*s[:,None])
		colour[Yo,Xo] = cols[i]*tone[on][:,None]
		rough_[Yo,Xo] = rough
	p.height,p.colour,p.rough = high,colour,rough_


def needles(p,n,long=.026,light="6b5230",dark="33261a"):
	"""What the firs have dropped, brown after a week."""
	strokes(p,n,long,.0016,.0012,.12,dark,light,rough=.55)


def mud(p):
	"""Silt and clay, trodden and rained on, with what has been trodden into it."""
	lumps = p.cloud(.16,.010,1.5); close = p.cloud(.035,.003,1.2)
	p.height = .0125*(lumps-.4)+.0034*(close-.5)+.0008*(p.cloud(.006,.0012,.8)-.5)
	h,who,inside,size = stones(p,.026,.002,.0095,2.6,near=5,sides=7,bevel=.5,tilt=.4,sunk=.35)
	c = mix(tint("2f2619"),tint("4d4030"),(lumps*.5+close*.5)[...,None])*(.86+.28*p.cloud(.005,.0012,.7))[...,None]
	p.colour = c
	p.rough = .55+.25*p.cloud(.05,.004)
	on = h-.0042>p.height
	p.colour = np.where(on[...,None],minerals(p.rng,len(size),RIVER)[who]*.75,p.colour)
	p.height = np.where(on,h-.0042,p.height)
	# Pits where drops have beaten.
	d,_,_ = p.cells(.008)
	p.height -= .0009*np.exp(-(d/.0022)**2)*smooth(.4,.7,p.cloud(.1))
	needles(p,420,.028)
	strokes(p,26,.11,.0042,.002,.5,"1f1812","4b3c2c",rough=.7)
	strokes(p,60,.055,.0022,.001,.6,"3a3018","7b6a40",rough=.6)
	return p


def grass(p):
	"""A verge nobody has mown since August: last summer's straw flat on the
	ground, this autumn's green coming through it, wet earth below."""
	p.height = .008*(p.cloud(.12,.01,1.4)-.5)
	p.colour = mix(tint("17120b"),tint("352a1a"),p.cloud(.02,.0015,1.)[...,None])
	p.rough[:] = .85
	strokes(p,5200,.075,.0024,.008,1.1,"2d2718","6e6240",lift=.05,rough=.62)
	strokes(p,5200,.070,.0026,.014,.9,"1c260f","4a5c26",lift=.10,rough=.45)
	strokes(p,2600,.090,.0027,.020,.8,"2a2f14","7c7a44",lift=.13,rough=.48)
	strokes(p,1500,.060,.0030,.026,.8,"26380f","64803a",lift=.14,rough=.42)
	return p


def leaf_shape(rng,kind):
	"""Outline of a leaf, a metre long, from the stalk at 0."""
	t = np.linspace(0.,1.,26)
	if kind=="alder":
		half = .36*np.sin(np.pi*np.clip(t,0.,1.)**.80)**.72
		teeth = 1.+.07*np.abs(((t*13.)%1.)-.5)
		top,low = np.c_[t,half*teeth],np.c_[t,-half*teeth[::-1]]
		return np.r_[top,low[::-1]]
	# Vine maple: seven points about the stalk.
	a = np.linspace(-2.75,2.75,57)
	r = .34+.34*np.abs(np.cos(a*1.285))**2.4*(1.-.10*np.abs(a))
	return np.c_[.30+r*np.cos(a),r*np.sin(a)]


def leaves(p,n,long,kind,palette,rise=.004,curl=.10):
	rng = p.rng
	W = p.w; k = DENSITY
	for i in range(n):
		l = long*rng.uniform(.6,1.15); a = rng.uniform(0.,6.283)
		shape = leaf_shape(rng,kind)*l
		shape[:,1] *= rng.uniform(.75,1.05)
		c,s = np.cos(a),np.sin(a)
		r = int(l*k*1.15)+4
		im = Image.new("L",(2*r,2*r),0)
		pts = shape@np.array([[c,s],[-s,c]])*k+r
		ImageDraw.Draw(im).polygon([tuple(q) for q in pts],fill=255)
		m = ndimage.gaussian_filter(np.asarray(im,float)/255.,.6)
		yy,xx = np.mgrid[:2*r,:2*r]-float(r)
		u = (xx*c+yy*s)/k/l; v = (-xx*s+yy*c)/k/l		# Along and across the leaf, in shares.
		rib = np.exp(-(v/.010)**2)
		if kind=="alder":
			w = np.abs(((u-np.abs(v)*.95)*9.)%1.-.5)
			rib = np.maximum(rib,np.exp(-((.5-w)/.09)**2)*.6)
		else:
			b = np.arctan2(v,u-.02); w = np.abs(b*1.285/np.pi*1.-np.round(b*1.285/np.pi))
			rib = np.maximum(rib,np.exp(-(w/.045)**2)*.7)
		z = rise*rng.uniform(.3,1.)+l*curl*(rng.normal(0.,.6)*u*u+rng.normal(0.,1.2)*v*v+rng.normal(0.,.35)*u*v)+.0007*rib
		dark,light = palette[rng.integers(len(palette))]
		col = mix(tint(dark),tint(light),rng.random())*(.72+.5*rng.random())
		spots = ndimage.gaussian_filter(rng.random((2*r,2*r)),2.2); spots = smooth(.52,.60,spots)
		tone = (1.+.30*rib)*(1.-.45*spots)
		x0,y0 = rng.integers(0,W,2)
		X,Y = (xx.astype(int)+x0)%W,(yy.astype(int)+y0)%W
		z = np.maximum(z,.0004)+p.height[Y,X]*.45
		on = (m>.5)&(z>p.height[Y,X]-.0010)
		p.height[Y[on],X[on]] = np.maximum(z,p.height[Y,X]+.0003)[on]
		p.colour[Y[on],X[on]] = (col*tone[...,None])[on]
		p.rough[Y[on],X[on]] = .42


ALDER = [("241a10","4b371f"),("2a2012","5d4524"),("1a140d","33271a"),("33290f","6d5a2a"),("22200f","474a22")]
MAPLE = [("5a3a14","96682a"),("3f2611","74461f"),("6b5518","a98a34"),("2b1c10","50331e")]


def litter(p):
	"""Under alder and fir in November."""
	p.height = .006*(p.cloud(.10,.008,1.4)-.5)
	p.colour = mix(tint("15100a"),tint("33271a"),p.cloud(.012,.0013,1.)[...,None])
	p.rough[:] = .85
	needles(p,5200,.026,"6f5230","2c2014")
	strokes(p,50,.13,.0040,.004,.6,"1a1410","4a3b2d",rough=.75)
	leaves(p,210,.062,"alder",ALDER,.0040,.12)
	needles(p,1700,.026,"7a5a34","36281a")
	leaves(p,120,.058,"alder",ALDER,.0080,.20)
	leaves(p,9,.080,"maple",MAPLE,.0095,.14)
	strokes(p,26,.10,.0034,.006,.6,"1d1712","57473a",rough=.75)
	needles(p,1300,.026,"8a6a40","3d2c1a")
	return p


def concrete(p):
	"""A walk or an apron, broomed when it was poured and worn since."""
	h,who,inside,size = stones(p,.0085,.0016,.0060,2.4,near=5,sides=7,bevel=.5,tilt=.1,sunk=.55,flat=.6)
	broom = p.cloud(.02,.0013,.7,(6.,.32))
	worn = smooth(.38,.66,p.cloud(.45,.02,1.5)+.10*(p.cloud(.03,.002)-.5))
	paste = mix(tint("5d5a52"),tint("8c887c"),(p.cloud(.3,.01,1.4)*.6+.4*p.cloud(.004,.0011,.6))[...,None])
	stone = minerals(p.rng,len(size),RIVER)[who]
	out_ = worn*smooth(.0008,.0020,h)*smooth(.03,.2,inside)
	p.colour = mix(paste,stone,(out_*.75)[...,None])
	p.height = .0007*(broom-.5)*(1.-worn)+.0006*(p.cloud(.004,.0011,.6)-.5)+.0010*(p.cloud(.09,.01,1.4)-.5)+out_*np.maximum(h,0.)*.16-worn*.0004
	p.rough = .88-.12*out_
	pits = smooth(.80,.86,p.cloud(.010,.0014,.9))
	p.lay(pits*.8,"2e2b26",.95,None,-.0010)
	p.lay(smooth(.45,.85,p.cloud(.14,.003,1.2))*.45,"3b3a2c",.85)
	p.lay(smooth(.62,.80,p.cloud(.05,.0016,1.))*.5,"262a1c",.85)
	d,e,_ = p.cells(.62)
	p.lay((1.-smooth(.0003,.0012,np.abs((e-d)*.5+(p.cloud(.03,.002,1.)-.5)*.010)))*smooth(.42,.60,p.cloud(.6))*.9,"121110",.95,None,-.0020)
	return p


def moss(p):
	"""Feather moss with needles caught in it."""
	p.height = .012*(p.cloud(.09,.012,1.5)-.4)
	p.colour = mix(tint("0f1207"),tint("22260f"),p.cloud(.01,.0013,1.)[...,None])
	p.rough[:] = .9
	strokes(p,9000,.024,.0034,.006,1.6,"1d2a0a","46591c",lift=.10,rough=.75,tip=.5)
	strokes(p,9000,.020,.0030,.013,1.6,"2a3c0f","667c2c",lift=.14,rough=.72,tip=.5)
	needles(p,700,.026,"6f5230","2c2014")
	leaves(p,16,.058,"alder",ALDER,.014,.20)
	return p


MAKE = dict(asphalt=asphalt,cracked=cracked,gravel=gravel,mud=mud,grass=grass,litter=litter,concrete=concrete,moss=moss)


def tile(name):
	p = paper(4100+ORDER.index(name))
	MAKE[name](p)
	h = p.height; low,high = np.quantile(h,.002),np.quantile(h,.999)
	deep = HIGH[name]
	z = np.clip((h-low)/deep,0.,1.)
	print(f"{name:10} reaches {(high-low)*1e3:5.1f} mm of {deep*1e3:.1f}, mean colour",np.round(p.colour.mean((0,1)),3),"rough",round(float(p.rough.mean()),2),flush=True)
	n = p.slopes(1.)
	# Slope right and down the picture, which is +x and +z on the ground.
	soft = ndimage.gaussian_filter(h,.0035*DENSITY,mode="wrap"); wide = ndimage.gaussian_filter(h,.012*DENSITY,mode="wrap")
	scale = max(.0009,.16*deep)
	cave = np.clip(1.-np.maximum(0.,soft-h)/scale*.55-np.maximum(0.,wide-h)/scale*.35,.10,1.)
	colour = np.dstack([display(p.colour),np.clip(p.rough,0.,1.)])
	relief = np.dstack([n[...,0]*.5+.5,-n[...,1]*.5+.5,z,cave])
	return colour,relief


def main():
	only = next(([n for n in a[7:].split(",") if n] for a in sys.argv[1:] if a.startswith("--only=")),ORDER)
	look = next((Path(a[7:]) for a in sys.argv[1:] if a.startswith("--look=")),None)
	KEEP.mkdir(parents=True,exist_ok=True)
	for name in only:
		t = time.time(); c,r = tile(name)
		np.savez(KEEP/name,c=np.round(c*255.).astype(np.uint8),r=np.round(r*255.).astype(np.uint8))
		print("   ",round(time.time()-t),"s",flush=True)
		if look:
			look.mkdir(parents=True,exist_ok=True)
			n = np.dstack([r[...,:2]*2.-1.]); up = np.sqrt(np.maximum(.05,1.-(n**2).sum(-1)))
			lit = np.clip(n[...,0]*.55+n[...,1]*.35+up*.72,0.,1.)[...,None]*r[...,3:]
			lin = np.where(c[...,:3]<=.04045,c[...,:3]/12.92,((c[...,:3]+.055)/1.055)**2.4)
			Image.fromarray((display(lin*lit*2.6)*255.).astype(np.uint8)).save(look/(name+".png"))
	a = np.zeros((2*PIXELS,4*PIXELS,4),np.uint8); b = a.copy()
	for i,name in enumerate(ORDER):
		z = np.load(KEEP/(name+".npz")); y,x = i//4*PIXELS,i%4*PIXELS
		a[y:y+PIXELS,x:x+PIXELS] = z["c"]; b[y:y+PIXELS,x:x+PIXELS] = z["r"]
	# The graphics card keeps no finer steps than these, and the files are half as large.
	for k,steps in enumerate((25,25,32,12)): b[...,k] = np.round(np.round(b[...,k]/255.*(steps-1))*(255./(steps-1)))
	AIR.mkdir(parents=True,exist_ok=True)
	Image.fromarray(a,"RGBA").save(AIR/"ground_tiles.webp",quality=88,alpha_quality=60,exact=True,method=4)
	Image.fromarray(b,"RGBA").save(AIR/"ground_relief.webp",lossless=True,exact=True,quality=60,method=3)
	for name in ("tiles","relief"): print(name,round((AIR/f"ground_{name}.webp").stat().st_size/1e6,1),"MB")


if __name__=="__main__": main()
