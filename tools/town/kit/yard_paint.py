"""What the things outside Kit's house are made of. It has rained for days, so
the sheets are painted wet: darker than dry stuff and with a low roughness
wherever the rain gets at it. No light and no shadow is painted in.

Boards lie along the patch, one above the other. Rows says how many.
"""
import sys
from pathlib import Path
import numpy as np
from scipy import ndimage
sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"storm"))
from lot_kit import Paint,Sheet,mix,smooth,tint,SIDE,GUTTER
from lot_paint import blotches,drips

BOARD = 4.4/46			# One board of the porch, with its gap.
CLAPS = 9
PICKS = 8
RAILS = (.27,.80)		# Height of the two rails that the pickets are nailed to.


def rust(p,mask,deep=1.):
	n,m = p.cloud(.03,.002),p.cloud(.008,.001)
	c = mix(tint("1f1611"),tint("452f22"),smooth(.35,.75,n)[...,None])
	p.lay(mask,mix(c,tint("5e4431"),(smooth(.62,.85,m)*.5)[...,None]),.62,0.)
	p.height -= np.clip(mask,0.,1.)*(.0002+.0006*m)*deep


def rows_(p,n):
	each = p.tall/n
	row = np.minimum((p.Y/each).astype(int),n-1)
	return row,p.Y-row*each,each


def grain(p,n,knots=2,lines=560.):
	"""Year rings of n boards, 0 to 1, their fibre, and the distance to a knot
	in shares of its radius."""
	row,y,each = rows_(p,n)
	warp = (p.cloud(.6,.03,1.6,(1.,.4))-.5)*.040
	ring,near = np.zeros_like(y),np.full_like(y,9.)
	for i in range(n):
		off,tilt = p.rng.uniform(-3.,3.),p.rng.normal()*.018
		v = y+warp*.5+tilt*(p.X-p.wide*.5)*each*6.
		spots = [(p.rng.uniform(.05,.95)*p.wide,p.rng.uniform(.15,.85)*each,p.rng.uniform(.005,.011)) for _ in range(knots)]
		for kx,ky,kr in spots:
			d = np.hypot((p.X-kx)*.38,y-ky)
			v = v+np.sign(y-ky)*kr*np.exp(-(d/(kr*2.6))**2)*.95
		# Broad where the saw ran flat with the rings, close at the edges.
		s = (v-each*p.rng.uniform(.2,.8))
		phase = np.sign(s)*np.abs(s)**1.25*lines*2.1+off+1.5*np.sin(v*70.+off)
		r = (np.mod(phase/6.283,1.))**1.7
		for kx,ky,kr in spots:
			d = np.hypot((p.X-kx)*.72,y-ky)/kr
			r = np.where(d<1.,.5+.4*np.sin(d*15.),r)
			near = np.where(row==i,np.minimum(near,d),near)
		ring = np.where(row==i,r,ring)
	return row,y,each,ring,p.cloud(.045,.0040,.9,(3.,.055)),near


def raw(p,n,dark,light,grey="77766f",knots=2,rough=.42,splits=1.):
	"""Bare softwood after some winters: the soft wood is washed out between
	the rings, the ends have opened."""
	row,y,each,ring,fibre,near = grain(p,n,knots)
	tone = p.rng.uniform(.80,1.12,n)[row]
	c = mix(tint(dark),tint(light),np.clip(.20+.50*ring+.9*(fibre-.5),0.,1.)[...,None])
	old = smooth(.20,.80,p.cloud(.35,.006,1.3,(1.7,.5)))
	c = mix(c,tint(grey)*(.52+.65*fibre)[...,None],(old*.68)[...,None])
	c = mix(c,tint("20150d"),(smooth(1.15,.65,near)*.72)[...,None])
	p.colour = c*tone[...,None]
	p.rough = rough+.16*fibre-.08*ring
	p.height += ring*.00034+(fibre-.5)*.0011+smooth(1.1,.6,near)*.0005
	split = smooth(.815,.90,p.cloud(.12,.0070,.9,(3.4,.028))+.05*smooth(.25,0.,np.minimum(p.X,p.wide-p.X))*splits-.02*(1.-splits))
	p.lay(split,"0b0906",.7,None,-.0014)
	return row,y,each,ring,fibre,near


def nails(p,spots,r=.0032,weep=.10,rusty=.8):
	"""Heads driven a little under, a halo, and what the rain drew out of them."""
	for x,y in spots:
		d = np.hypot(p.X-x,p.Y-y)
		p.lay(np.exp(-(d/(r*2.6))**2)*.6*rusty,"1c120c",.6)
		p.lay(smooth(r*1.18,r*.86,d),"33241a",.5,.25,-.0004)
		p.height += smooth(r*.9,r*.5,d)*.0003
	if weep: along(p,spots,"24170f",weep,.55*rusty)


def along(p,spots,colour,long,cover):
	"""Stain that has followed the fibre both ways from a nail."""
	m = np.zeros((p.h,p.w))
	for x,y in spots:
		m += np.exp(-((p.Y-y)/.0045)**2-np.abs(p.X-x)/(long*.35))
	p.lay(np.clip(m,0.,1.)*cover*(.4+.6*p.cloud(.03,.002,1.,(3.,.1))),colour,.5)


def coat(p,n,base,left,rough=.34,dirt="3b3a30"):
	"""Old white lead over bare wood. Left is a map: high where it has held."""
	fine = p.cloud(.040,.0040,1.,(2.6,.22))
	flake = p.cloud(.018,.0034,.9,(1.4,.7))
	hold = left+.34*(fine-.5)+.22*(flake-.5)
	on = smooth(.495,.520,hold)
	edge = on*smooth(.545,.505,hold)
	c = tint(base)*(.80+.34*p.cloud(.4,.01,1.5))[...,None]
	c = mix(c,tint("8b8674"),(smooth(.45,.95,p.cloud(.25,.004,1.2,(1.,.8)))*.55)[...,None])
	p.lay(on,c,rough,0.,.00034)
	# It has cracked along and across the fibre before it lets go.
	crack = smooth(.70,.78,p.cloud(.036,.0040,.9,(2.2,.13)))*smooth(.72,.52,hold)
	p.lay(crack*on*.85,"3a342a",.6,None,-.00028)
	p.height += edge*.00022
	p.lay(smooth(.502,.488,hold)*smooth(.455,.488,hold)*.35,"16120d",.6)
	p.lay(on*smooth(.42,.90,p.cloud(.16,.0022,1.1,(.8,1.2)))*.55,dirt,.5)
	return on


def moss(p,mask,seed=0):
	"""Low cushions, thick enough to catch a light from the side."""
	a = p.cloud(.028,.0016,1.1)
	b = p.cloud(.006,.0010,.7)
	m = smooth(.46,.58,np.clip(mask,0.,1.)*.62+(a-.5)*.75+(b-.5)*.2+.12)*np.clip(mask*3.,0.,1.)
	c = mix(tint("1a1c12"),tint("43452a"),np.clip(.2+.9*(b-.2)+.4*(a-.5),0.,1.)[...,None])
	p.lay(m,c,.82,0.,.0011)
	p.height += m*(b-.5)*.0013
	return m


def algae(p,mask,strong=.55):
	p.lay(np.clip(mask,0.,1.)*smooth(.25,.75,p.cloud(.12,.003,1.2))*strong,"262b18",.4)


# Wood -------------------------------------------------------------------------

def clap(sheet):
	"""Nine boards of the wall. The foot of each is its butt, which the rain
	hangs on; the top goes under the next one."""
	p = Paint(2.2,.118*CLAPS,440,901,"8a887c",.4)
	row,y,each,ring,fibre,near = raw(p,CLAPS,"2f2720","6e6252","68675f",2,.46,.6)
	low = smooth(.050,.0,y)
	joint = smooth(.10,0.,np.minimum(p.X,p.wide-p.X))
	held = .66+.40*(p.cloud(.55,.05,1.5)-.5)-.24*low-.12*joint-.24*smooth(1.7,.9,near)+(p.rng.uniform(-.13,.10,CLAPS)[row])
	on = coat(p,CLAPS,"a3a294",held)
	nails(p,[(x+p.rng.normal()*.004,each*(i+.24)) for i in range(CLAPS) for x in (.024,.42,.83,1.24,1.65,2.176)],.0028,.0)
	drips(p,[(x+p.rng.normal()*.002,each*(i+.23),p.rng.uniform(.3,1.)) for i in range(CLAPS) for x in (.024,.42,.83,1.24,1.65,2.176) for _ in range(2)],"3a2a1c",.026,.55,.0035,.4)
	# Water that hangs under each board has carried its dirt over the next.
	p.lay(smooth(.075,.118,y)*(.25+.6*p.cloud(.05,.003,1.,(.5,1.6)))*.55,"25241c",.36)
	algae(p,smooth(.030,.0,y)+.25,.40)
	sheet.place("clap",p,1.)


def deck(sheet):
	"""Six boards that were painted grey about 1970. What is left lies in the grain."""
	p = Paint(1.80,6*.095,560,902,"6a655b",.3)
	row,y,each,ring,fibre,near = raw(p,6,"241e18","655b4d","6a6b66",2,.30)
	edge = np.minimum(y,each-y)
	held = .37+.30*(p.cloud(.5,.03,1.5)-.5)+.16*smooth(.02,.0,edge)-.10*ring+(p.rng.uniform(-.06,.05,6)[row])
	fine = p.cloud(.04,.0042,1.,(2.8,.14))
	on = smooth(.50,.515,held+.30*(fine-.5))
	p.lay(on*.9,tint("5b6062")*(.7+.5*p.cloud(.2,.004))[...,None],.28,0.,.00018)
	nails(p,[(x+p.rng.normal()*.003,each*(i+f)) for i in range(6) for x in (.030,.90,1.77) for f in (.22,.78)],.0034,.12)
	p.film = np.zeros_like(y)
	# The film of water: low places shine.
	pool = smooth(.50,.72,p.cloud(.22,.006,1.4,(1.8,.8))-.25*(fibre-.5))
	p.rough = mix(p.rough,.10,pool*.85); p.colour *= (1.-.30*pool)[...,None]; p.height *= (1.-.55*pool)
	algae(p,smooth(.018,.0,edge)*.9+.2,.55)
	sheet.place("deck",p,1.)


def worn_ring(sheet):
	"""Three boards of the porch where the third pot has stood for years. The
	pot has been put back every time, but never in quite the same spot."""
	p = Paint(.70,3*.095,700,903,"6a655b",.3)
	row,y,each,ring,fibre,near = raw(p,3,"241e18","655b4d","6a6b66",1,.30)
	fine = p.cloud(.04,.0042,1.,(2.8,.14))
	on = smooth(.50,.515,.40+.3*(p.cloud(.4,.03,1.5)-.5)+.30*(fine-.5))
	p.lay(on*.9,tint("5b6062")*(.7+.5*p.cloud(.2,.004))[...,None],.28,0.,.00018)
	cx,cy = .36,p.tall*.5
	n = p.cloud(.02,.0015,1.)-.5
	d = np.hypot(p.X-cx,p.Y-cy)
	p.lay(smooth(.092,.080,d+n*.008)*.75,tint("83796a")*(.55+.6*fibre)[...,None],.40)		# Dry and pale inside
	mark = np.zeros_like(d)
	for dx,dy,r,s in ((0.,0.,.094,1.),(.007,.003,.095,.55),(-.004,.006,.093,.6),(.013,-.006,.095,.30)):
		e = np.abs(np.hypot(p.X-cx-dx,p.Y-cy-dy)-r+n*.003)
		mark = np.maximum(mark,s*smooth(.0065,.0015,e))
	p.lay(mark*(.55+.45*smooth(.3,.6,p.cloud(.03,.002))),"17110c",.34,None,-.0009)
	p.lay(smooth(.004,.012,d-.098)*smooth(.05,.012,d-.098)*smooth(.40,.65,p.cloud(.02,.002))*.75,"231d13",.5)
	p.lay(smooth(.55,.70,p.cloud(.009,.002,.8))*smooth(.40,.75,p.cloud(.09,.01))*np.exp(-((d-.103)/.012)**2)*.8,"4d3226",.6,None,.0006)	# Crumbs of clay
	nails(p,[(.030,each*(i+f)) for i in range(3) for f in (.22,.78)],.0034,.12)
	sheet.place("ring",p,1.)


def timber(sheet):
	"""Posts and beams. The left end of the patch stands in the ground."""
	p = Paint(1.70,3*.13,430,904,"5a5045",.5)
	row,y,each,ring,fibre,near = raw(p,3,"251d16","5b4f41","62625b",3,.42)
	foot = smooth(.62,.02,p.X+.25*(p.cloud(.12,.006)-.5))
	algae(p,foot+.18,.7)
	moss(p,smooth(.34,.0,p.X+.16*(p.cloud(.08,.006)-.5)))
	p.lay(smooth(.10,.0,p.X)*.7,"15110b",.6)
	sheet.place("timber",p,1.)
	p = Paint(1.60,4*.105,430,905,"5a5045",.4)			# Sawn stock without a foot.
	raw(p,4,"2a2119","665844","66665e",2,.40)
	algae(p,np.full_like(p.X,.35),.6)
	sheet.place("plank",p,1.)
	p = Paint(.20,.14,520,906,"3a2f25",.6)				# End grain.
	d = np.hypot(p.X-.23,p.Y+.03)
	r = np.sin((d+.004*(p.cloud(.05)-.5))*1900.)*.5+.5
	p.colour = mix(tint("1a140f"),tint("4c3f31"),(.2+.5*r+.5*(p.cloud(.01,.001,.8)-.5)).clip(0.,1.)[...,None])
	a = np.arctan2(p.Y+.03,p.X-.23)
	p.lay(smooth(.94,.99,np.sin(a*37.+2.*p.cloud(.05)))*.8,"080605",.7,None,-.001)
	algae(p,np.full_like(d,.5),.5)
	sheet.place("end",p,1.)


def white(sheet):
	"""Trim, rails and posts, painted white as long as somebody still did it."""
	p = Paint(1.80,4*.105,500,907,"8a887c",.4)
	row,y,each,ring,fibre,near = raw(p,4,"2f2720","6e6252","68675f",2,.44,.8)
	edge = np.minimum(y,each-y)
	held = .64+.42*(p.cloud(.45,.04,1.5)-.5)-.16*smooth(.012,.0,edge)-.24*smooth(1.8,.9,near)-.18*smooth(.12,.0,np.minimum(p.X,p.wide-p.X))+(p.rng.uniform(-.08,.08,4)[row])
	coat(p,4,"aeac9e",held)
	algae(p,np.full_like(y,.3),.45)
	sheet.place("white",p,1.)


def pickets(sheet):
	"""Eight pickets lying on their side, foot to the left, tip to the right."""
	p = Paint(1.08,PICKS*.078,600,908,"8a887c",.4)
	row,y,each,ring,fibre,near = raw(p,PICKS,"2c241c","6b5e4d","66655d",2,.44)
	foot = smooth(.30,.0,p.X+.18*(p.cloud(.08,.006)-.5))
	tip = smooth(.96,1.06,p.X)
	held = .67+.42*(p.cloud(.35,.03,1.5)-.5)-.40*foot-.20*tip-.24*smooth(1.8,.9,near)+(p.rng.uniform(-.17,.10,PICKS)[row])
	for h in RAILS: held -= .16*np.exp(-((p.X-h)/.035)**2)
	coat(p,PICKS,"b3b1a4",held)
	spots = [(h+p.rng.normal()*.004,each*(i+f)+p.rng.normal()*.002) for i in range(PICKS) for h in RAILS for f in (.32,.68)]
	nails(p,spots,.0034,0.)
	# Upright, so the rust runs toward the foot.
	for x,y0 in spots:
		p.lay(np.exp(-((p.Y-y0-.002*np.sin(p.X*90.))/.0032)**2)*smooth(x+.002,x-.004,p.X)*np.exp(-(x-p.X).clip(0.)/.05)*.7,"3b2617",.5)
	p.lay(smooth(.40,.0,p.X)*(.3+.6*p.cloud(.05,.003))*.55,"2b281c",.5)
	algae(p,smooth(.55,.05,p.X)+.12,.6)
	moss(p,smooth(.17,.0,p.X+.10*(p.cloud(.06,.005)-.5)))
	sheet.place("picket",p,1.)


def door(sheet):
	"""Both faces of the kitchen door, as one stands before them. The planks of
	the frame have their own grain; paint covers most of it."""
	for name,seed,colour,held0,hand in (("door_out",911,"5a6b66",.63,.80),("door_in",912,"8f8d7c",.82,.10)):
		p = Paint(.90,2.04,400,seed,"6a6052",.42)
		# Upright grain, and level grain in the rails.
		up = p.cloud(.05,.0016,.9,(.05,2.6)); flat = p.cloud(.05,.0016,.9,(2.6,.05))
		rail = np.zeros_like(up)
		for lo,hi in ((0.,.24),(.80,.96),(1.29,1.36),(1.93,2.04)): rail = np.maximum(rail,((p.Y>lo)&(p.Y<hi)&(p.X>.11)&(p.X<.79)).astype(float))
		f = mix(up,flat,rail)
		p.colour = mix(tint("2b231b"),tint("6a5c49"),np.clip(.4+1.1*(f-.5),0.,1.)[...,None])
		p.height += (f-.5)*.0009
		grip = np.exp(-((p.X-hand)/.11)**2-((p.Y-1.02)/.20)**2)
		foot = smooth(.34,.0,p.Y)
		held = held0+.30*(p.cloud(.5,.03,1.5)-.5)-.22*grip-.28*foot*(name=="door_out")
		on = coat_flat(p,held,f,colour)
		p.lay(grip*smooth(.25,.7,p.cloud(.06,.004))*.75,"1d1a13",.32)
		p.lay(p.scratch(30,.08,.0011,1.5,.5,(60,190))*np.exp(-((p.X-hand)/.07)**2-((p.Y-.98)/.08)**2),"6a5d49",.5)	# The key has missed
		drips(p,[(p.rng.random()*.9,p.rng.uniform(.3,2.04),p.rng.uniform(.2,.9)) for _ in range(46)],"23221a",.55,.42 if name=="door_out" else .15,.006)
		p.lay(foot*(.3+.6*p.cloud(.08,.004))*.6,"28241a",.45)
		if name=="door_out": algae(p,smooth(.55,.0,p.Y),.6); p.rough *= .82
		sheet.place(name,p,1.)


def coat_flat(p,held,f,colour):
	hold = held+.30*(p.cloud(.050,.0036,1.1)-.5)+.16*(p.cloud(.016,.0036,.9)-.5)+.10*(f-.5)
	on = smooth(.50,.524,hold)
	under = smooth(.46,.482,hold)
	p.lay(under*.85,"8f8c7e",.42,0.,.0002)						# What it was painted before.
	p.lay(on,tint(colour)*(.72+.45*p.cloud(.4,.008,1.4))[...,None],.34,0.,.0003)
	p.lay(on*smooth(.70,.78,p.cloud(.03,.0012,.8))*smooth(.70,.52,hold)*.8,"2a271f",.6,None,-.0003)
	return on


# Tin and iron -------------------------------------------------------------------

def tin(sheet):
	"""A corrugated sheet by its slope. The ribs are in the mesh, the crest of
	each falls on the same place of the patch. Left is the upper end."""
	p = Paint(2.30,.70,395,921,"7a7f80",.42)
	_,_,i = p.cells(.012)
	spangle = p.rng.random(9000)[i%9000]
	p.colour = tint("757a7b")*(.62+.34*spangle+.34*(p.cloud(.4,.006)-.5))[...,None]
	p.rough = .30+.18*spangle; p.film += .55
	p.lay(smooth(.35,.95,p.cloud(.3,.003,1.1,(1.8,.6)))*.62,"5f625e",.52,.1)
	low = p.cloud(.5,.008,1.3,(1.7,.55))+.24*smooth(1.5,2.3,p.X)+.20*smooth(.22,.0,p.X)
	stain = smooth(.52,.86,low)
	p.lay(stain*.75,"56412f",.55,.05)
	spots = [(x,(k+.5)*.0778*1.,.0045) for x in (.10,1.18,2.22) for k in (1,3,5,8)]
	for x,y,r in spots:
		d = np.hypot(p.X-x,p.Y-y)
		p.lay(smooth(.034,.0,d)*.55,"4a3120",.6,.0)
	# Rust that the nails have sent down the slope.
	m = np.zeros((p.h,p.w))
	for x,y,_ in spots: m += np.exp(-((p.Y-y-.004*np.sin(p.X*21.+y*90.))/.007)**2)*smooth(x-.004,x+.01,p.X)*np.exp(-(p.X-x).clip(0.)/.32)
	p.lay(np.clip(m,0.,1.)*(.35+.65*p.cloud(.05,.003,1.,(2.,.3)))*.7,"44301f",.55,0.)
	pit = smooth(.66,.80,.70*low+.42*p.cloud(.045,.0018,1.)); rust(p,pit*.95,.8)
	for x,y,r in spots:
		d = np.hypot(p.X-x,p.Y-y); p.lay(smooth(r*1.5,r*.9,d),"494541",.42,.5,.0012)
	p.lay(smooth(.58,.85,p.cloud(.14,.003,1.1))*.5,"2a2c1e",.55,0.)
	sheet.place("tin",p,1.)
	p = Paint(1.20,.42,380,922,"6c7071",.42)			# Gutters, pipe, brackets, and the tin from below.
	_,_,i = p.cells(.013)
	grain_ = p.rng.random(4000)[i%4000]
	p.colour = tint("696e6f")*(.58+.36*grain_+.34*(p.cloud(.25,.004)-.5))[...,None]
	p.rough = .32+.2*grain_; p.film += .5
	p.lay(smooth(.40,.95,p.cloud(.16,.002,1.1,(1.6,.5)))*.7,"3e3d37",.55,.1)
	pit = smooth(.70,.86,.62*p.cloud(.05,.002,1.)+.52*p.cloud(.3)); p.lay(np.clip(ndimage.gaussian_filter(pit,5)*1.6,0.,1.)*.6,"50361f",.6,.0); rust(p,pit,.7)
	sheet.place("zinc",p,1.,True)
	p = Paint(.46,.20,420,923,"2d2521",.5); rust(p,np.ones((p.h,p.w)))
	p.height += (p.cloud(.02,.002,1.)-.5)*.0012; p.lay(smooth(.42,.75,p.cloud(.06,.002))*.75,"191716",.40,.35)
	sheet.place("iron",p,1.,True)
	p = Paint(.20,.12,420,924,"6b5838",.30)
	p.colour *= (.5+.7*p.cloud(.05,.002))[...,None]; p.film += .8; p.lay(smooth(.42,.7,p.cloud(.04,.002))*.75,"1f1a12",.45,.3)
	sheet.place("brass",p,1.,True)


SKIN = (.46,.557)			# The mailbox: how long, and once round from foot to foot.

def mailbox(sheet):
	p = Paint(*SKIN,900,931,"74797a",.40)
	_,_,i = p.cells(.010)
	g = p.rng.random(4000)[i%4000]
	p.colour = tint("777c7c")*(.62+.32*g+.40*(p.cloud(.2,.004)-.5))[...,None]; p.film += .5; p.rough = .30+.18*g
	p.lay(smooth(.35,.9,p.cloud(.14,.002,1.1))*.6,"50514b",.5,.1)
	p.height += (p.cloud(.16,.03,1.8)-.5)*.0035
	ink = np.zeros((p.h,p.w))
	def letters(turned):
		"""A brush of fifteen millimetres that somebody was not used to."""
		c,s = (-1. if turned else 1.),(-1. if turned else 1.)
		mid = (.262,p.tall-.070 if turned else .070)
		strokes = [[(-.112,.038),(-.115,.002),(-.111,-.036)],[(-.062,.037),(-.086,.012),(-.108,-.002)],[(-.100,.002),(-.078,-.014),(-.055,-.039)],
			[(.001,.034),(-.003,.0),(.0,-.040)],[(.050,.029),(.080,.034),(.118,.031)],[(.085,.033),(.083,-.002),(.087,-.037)]]
		def draw(pen,to,k):
			rng = np.random.default_rng(77 if turned else 78)
			for line in strokes:
				q = np.array(line)+rng.normal(size=(3,2))*.0022
				t = np.linspace(0.,1.,26)[:,None]
				q = (1-t)**2*q[0]+2*t*(1-t)*(2*q[1]-.5*(q[0]+q[2]))+t*t*q[2]
				for j,(x,y) in enumerate(q):
					r = .0072*(1.+.16*np.sin(j*.5+rng.random()))*(1.-.22*j/25.)
					a = to(mid[0]+c*x-r,mid[1]+s*y+r); b = to(mid[0]+c*x+r,mid[1]+s*y-r)
					pen.ellipse([a,b],fill=255)
			for x,y,l in ((-.108,-.036,.018),(.086,-.036,.026)):		# It ran.
				a = to(mid[0]+c*x-.0013,mid[1]+s*y); b = to(mid[0]+c*x+.0013,mid[1]+s*(y-l))
				pen.rectangle([min(a[0],b[0]),min(a[1],b[1]),max(a[0],b[0]),max(a[1],b[1])],fill=235)
		return p.brush(draw)
	for turned in (False,True): ink = np.maximum(ink,letters(turned))
	dry = smooth(.16,.40,p.cloud(.025,.0014,1.,(1.6,.6))+.02)
	p.lay(ink*(.55+.45*dry)*.96,"14171a",.30,0.,.00015)
	low = np.minimum(p.Y,p.tall-p.Y)
	pit = smooth(.66,.82,.6*p.cloud(.04,.0016,1.)+.42*p.cloud(.2)+.22*smooth(.03,.0,low)+.14*smooth(.02,0.,np.minimum(p.X,p.wide-p.X)))
	p.lay(np.clip(ndimage.gaussian_filter(pit,6)*1.5,0.,1.)*.55,"4d3420",.6,0.); rust(p,pit)
	top = smooth(.10,.0,np.abs(p.Y-p.tall*.5)); algae(p,top,.65)
	sheet.place("box",p,1.)
	p = Paint(.12,.09,760,932,"5c4038",.42)				# The flag has been red.
	p.colour *= (.55+.6*p.cloud(.05,.003))[...,None]
	chip = .6*p.cloud(.03,.0022,1.2)+.45*p.cloud(.1); p.lay(smooth(.55,.58,chip),"6d6c65",.4,.4); rust(p,smooth(.62,.70,chip))
	sheet.place("flag",p,1.)


SLIP = (.090,.140)

def order(sheet,density=2400):
	"""Lyle's work order: typed, yellowed, wet and dried and wet again."""
	p = Paint(*SLIP,density,981,"a69870",.42)
	p.colour *= (.80+.26*p.cloud(.05,.002,1.4)+.10*(p.cloud(.003,.0008,.8)-.5))[...,None]
	edge = np.minimum(np.minimum(p.X,p.wide-p.X),np.minimum(p.Y,p.tall-p.Y))
	p.lay(smooth(.014,.0,edge+.006*(p.cloud(.02,.001)-.5))*.55,"77613a",.45)
	line = p.Y-.030-.010*np.sin(p.X*38.)-.006*p.cloud(.03,.002)					# How far the rain has crept up
	p.lay(np.exp(-(line/.0011)**2)*.55,"6b5531",.45); p.lay(smooth(.004,-.004,line)*.22,"7d6a45",.3)
	for y in (.112,.110): p.lay(smooth(.00035,.00015,np.abs(p.Y-y))*smooth(.0055,.0065,np.minimum(p.X,p.wide-p.X))*.6,"4b4a48",.45)
	ink = np.zeros((p.h,p.w))
	for text,y in (("10:52",.0985),("Stand by",.0800),("the mailbox.",.0665),("One good",.0480),("headlight.",.0345)):
		ink = np.maximum(ink,typed(p,text,.0082,y,.00625))
	ndimage.gaussian_filter(ink,.6,output=ink)
	p.lay(np.clip(ndimage.gaussian_filter(ink,3.)*.35,0.,1.),"5a5560",.42)
	p.lay(np.clip(ink*1.6,0.,1.)*(.86+.14*smooth(.2,.5,p.cloud(.006,.001))),"0e0d10",.42)
	p.height += np.exp(-((p.Y-.071-.002*np.sin(p.X*60.))/.0010)**2)*.00025+(p.cloud(.05,.01,2.)-.5)*.0012		# It was folded once.
	sheet.place("order",p,1.)


def typed(p,text,x,y,step):
	"""Letters of a machine, on their own steps, from the left and the foot."""
	from PIL import Image,ImageDraw,ImageFont
	from lot_kit import FONTS
	k = p.density*3; face = ImageFont.truetype(str(FONTS/"IBMPlexMono-Medium.ttf"),int(round(step/.6*k)))
	im = Image.new("L",(p.w*3,p.h*3),0); pen = ImageDraw.Draw(im)
	for i,letter in enumerate(text): pen.text(((x+i*step)*k,(p.tall-y+p.rng.normal()*.00012)*k),letter,fill=int(p.rng.uniform(200,255)),font=face,anchor="ls",stroke_width=1)
	return np.asarray(im.resize((p.w,p.h),Image.BOX),float)/255.


# Clay, earth, stone, weed ---------------------------------------------------------

ROUND,HIGH = .80,.36

def clay(sheet):
	"""Five pots unrolled: once round, and from the foot over the rim down to the earth."""
	for k,(base,lime,green,seed) in enumerate((("7a5442",.55,.65,1),("684a3d",.30,.95,2),("8a6250",.22,.12,3),("63504a",.75,.55,4),("75584a",.45,.85,5))):
		p = Paint(ROUND,HIGH,560,940+seed,base,.55)
		p.colour *= (.62+.38*p.cloud(.25,.005,1.3)+.30*(p.cloud(.008,.0012,.8)-.5))[...,None]
		p.height += (p.cloud(.006,.0014,.9)-.5)*.00035+np.sin(p.Y*1400.+3.*p.cloud(.3))*.00006
		wet = smooth(.35,.65,p.cloud(.12,.004,1.3)+.5*smooth(.09,.0,p.Y)-.05)
		p.colour *= (1.-.34*wet)[...,None]; p.rough -= .17*wet
		salt = smooth(.52,.80,p.cloud(.09,.0018,1.2)+.10*np.exp(-((p.Y-.13)/.05)**2))
		p.lay(salt*lime*.8,"a59a88",.72)
		wave = .010*np.sin(p.X*7.854*2.+seed)
		p.lay(np.exp(-((p.Y-.165-wave)/.004)**2)*lime*.7*p.cloud(.05,.003),"b3a996",.7)
		algae(p,(smooth(.19,.02,p.Y+.10*(p.cloud(.1)-.5)))*green*1.4,.85)
		moss(p,smooth(.09,.0,p.Y+.12*(p.cloud(.08,.005)-.5))*green)
		drips(p,[(p.rng.random()*ROUND,p.rng.uniform(.12,.25),p.rng.uniform(.3,.9)) for _ in range(26)],"2f261b",.12,.35 if k!=2 else .12,.005)
		p.lay(p.scratch(24,.04,.0012,.3,1.,(60,200))*.5,"b98a6e",.7)
		sheet.place("clay%d"%(k+1),p,1.,True)
	p = Paint(.26,.26,620,950,"1d1712",.6)
	d,e,i = p.cells(.007); q = p.cloud(.03,.0015,1.)
	p.height += smooth(.006,.0,d)*.0035+(q-.5)*.006
	p.colour = mix(tint("0e0b08"),tint("342a20"),np.clip(.25+.6*p.rng.random(4000)[i%4000]+.5*(q-.5),0.,1.)[...,None])
	p.lay(p.scratch(60,.03,.0011,0.,2.,(120,255))*.8,"5a4d38",.6,None,.0008)
	moss(p,smooth(.45,.75,p.cloud(.09,.004))*.8); p.rough *= .8
	sheet.place("earth",p,1.)
	p = Paint(.60,.12,420,951,"4a3c28",.55)				# Dead stalks and leaves.
	f = p.cloud(.02,.0012,.9,(4.,.06)); p.colour = mix(tint("231a11"),tint("6b5839"),np.clip(.4+1.3*(f-.5)+.5*(p.cloud(.1)-.5),0.,1.)[...,None]); p.height += (f-.5)*.0009
	p.lay(smooth(.55,.75,p.cloud(.03,.0015))*.6,"150f0a",.6)
	sheet.place("dead",p,1.,True)


PILE = (-3.3,-.55)			# What the patch of the piles covers, up the river's own height.

def river(sheet):
	p = Paint(PILE[1]-PILE[0],.62,260,961,"4b4238",.45)
	f = p.cloud(.10,.004,.9,(2.6,.05)); y = p.X+PILE[0]+.06*(p.cloud(.25,.01,1.4,(.2,1.))-.5)
	p.colour = mix(tint("1f1914"),tint("5b5144"),np.clip(.42+1.1*(f-.5),0.,1.)[...,None]); p.height += (f-.5)*.003
	p.lay(smooth(.72,.82,p.cloud(.2,.005,.9,(3.,.05)))*.9,"080706",.6,None,-.004)
	for line,s in ((-.86,.6),(-.94,.8),(-1.02,.7)): p.lay(np.exp(-((y-line)/.007)**2)*s*p.cloud(.1,.005),"857c69",.5)
	p.lay(smooth(-.98,-1.10,y)*.72,"1a1a10",.22)
	n = p.cloud(.05,.004,1.); p.lay(smooth(-1.04,-1.18,y)*smooth(.36,.62,n),mix(tint("161c0c"),tint("353a19"),p.cloud(.012,.003,.8)[...,None]),.30,0.,.004)
	p.height += smooth(-1.04,-1.2,y)*(p.cloud(.02,.004,.8)-.5)*.006
	sheet.place("pile",p,1.)
	p = Paint(.60,.10,420,962,"23270f",.24)
	f = p.cloud(.03,.0014,.9,(5.,.06)); p.colour = mix(tint("0d100a"),tint("3a3d1a"),np.clip(.4+1.3*(f-.5)+.4*(p.cloud(.1)-.5),0.,1.)[...,None]); p.height += (f-.5)*.001
	sheet.place("weed",p,1.,True)
	p = Paint(1.62,.40,260,963,"6f6c62",.62)			# Blocks under the house.
	p.colour *= (.46+.44*p.cloud(.4)+.36*p.cloud(.02,.004,1.))[...,None]; p.height += (p.cloud(.02,.004,1.)-.5)*.003
	seam = np.zeros_like(p.X)
	for r in range(2):
		for k in range(5): seam = np.maximum(seam,smooth(.006,.003,np.abs(p.X-k*.405-.2*(r%2)))*((p.Y>r*.2)&(p.Y<r*.2+.2)))
	seam = np.maximum(seam,smooth(.006,.003,np.abs(p.Y-.2))); p.lay(seam,"3a382f",.8,None,-.004)
	algae(p,smooth(.40,.0,p.Y)+.2,.8); moss(p,smooth(.18,.0,p.Y+.14*(p.cloud(.12,.006)-.5))); p.lay(smooth(.10,.0,p.Y)*.6,"231e13",.5)
	sheet.place("block",p,1.)


def glass(sheet):
	"""A pane with a cotton curtain close behind it. The window of the door does
	not let one look in."""
	p = Paint(.30,.26,520,971,"6d6a58",.10)
	fold = np.sin(p.X*105.+3.*np.sin(p.X*17.)+.6*np.sin(p.Y*9.))*.5+.5
	p.colour = tint("5d5a4a")*(.16+.34*fold)[...,None]
	low = np.minimum(np.minimum(p.X,p.wide-p.X),np.minimum(p.Y,p.tall-p.Y))
	p.lay(smooth(.030,.0,low+.02*(p.cloud(.03)-.5))*.65,"1d1c14",.4)
	drips(p,[(p.rng.random()*.30,p.rng.uniform(.05,.26),p.rng.uniform(.3,1.)) for _ in range(20)],"2a2a22",.15,.4,.003,.22)
	drop = smooth(.0024,.0008,p.cells(.013)[0])*smooth(.45,.7,p.cloud(.09,.006)+.25*smooth(.14,.0,p.Y)); p.height += drop*.0004
	sheet.place("pane",p,1.)
	p = Paint(.06,.06,300,972,"060605",.7); sheet.place("dark",p,1.)
	p = Paint(.5,.05,420,973,"4a4234",.55)				# Rope.
	t = np.sin((p.X*1.+p.Y*1.6)*420.)*.5+.5; p.colour *= (.35+.8*t)[...,None]; p.height += t*.0016
	sheet.place("rope",p,1.,True)


class Tight(Sheet):
	"""Tries many orders and keeps the first in which everything finds room."""

	def pack(self):
		sizes = [(a.shape[1]+2*GUTTER,a.shape[0]+2*GUTTER) for _,a,_,_ in self.patches]
		print("patches take",round(sum(w*h for w,h in sizes)/SIDE**2,3),"of the sheet")
		rng = np.random.default_rng(5)
		best = None
		for go in range(9000):
			key = [-(h if go%2 else w*h)*(1. if go<2 else rng.uniform(.55,1.5)) for w,h in sizes]
			filled,spots,top = np.zeros(SIDE//8,int),{},0
			for i in np.argsort(key):
				w,h = -(-sizes[i][0]//8),sizes[i][1]
				free = np.lib.stride_tricks.sliding_window_view(filled,w).max(1)
				waste = free*w-np.convolve(filled,np.ones(w,int),"valid")
				x = int(np.argmin(free+waste/w*.6))
				spots[i] = (x*8,int(free[x]))
				filled[x:x+w] = free[x]+h
				top = max(top,int(filled.max()))
				if best and top>=best[0]: break
			else: best = (top,spots)
			if best[0]<=SIDE and go>40: break
		assert best[0]<=SIDE,"the sheet needs %d rows" % best[0]
		self.colour = np.full((SIDE,SIDE,4),(.2,.2,.2,.6)); self.relief = np.full((SIDE,SIDE,4),(.5,.5,1.,0.))
		for i,(name,a,b,wrap) in enumerate(self.patches):
			x,y = best[1][i]; w,h = sizes[i]
			for image,v in ((self.colour,a),(self.relief,b)):
				v = np.pad(v,((GUTTER,GUTTER),(0,0),(0,0)),mode="edge")
				image[y:y+h,x:x+w] = np.pad(v,((0,0),(GUTTER,GUTTER),(0,0)),mode="wrap" if wrap else "edge")
			self.spots[name] = (x+GUTTER,y+GUTTER,a.shape[1],a.shape[0])
		self.top = best[0]


def sheet():
	s = Tight()
	for make in (clap,deck,worn_ring,timber,white,pickets,door,tin,mailbox,order,clay,river,glass): make(s)
	s.pack()
	return s
