"""Builds everything of wood and tin outside Kit's kitchen: fence, gate,
mailbox, porch, house, door, five pots, the landing on the river, the lane's
wire. Writes game/town/kit/yard.glb, yard_sheet.png and yard_relief.png.

	python tools/town/kit/yard.py            two minutes
	python tools/town/kit/yard.py --mesh     keeps the sheets as they are
	--whole leaves out yard_thin.py, --dry leaves the result in build/run

The numbers follow game/town/kit/place.gd. Fixed things stand in the place's
own metres, what moves stands about its pivot.
"""
from pathlib import Path
import os
import pickle
import sys
import numpy as np
from scipy.interpolate import CubicSpline
sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parent))
from yard_shapes import Yard,V,UP,unit,mix,smooth,turn,upright,openness
import yard_paint
from car_shop import ship

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT/"game"/"town"/"kit"
RUN = ROOT/"build"/"run"
DECK,FLOOR,LANDING = .36,.40,-.93
GATE = V(-2.4,0.,.45)
DOOR = V(-8.4,FLOOR,1.40)
POTS = (-1.80,-1.33,-.86,-.39,.08)
POT_X = -8.02
WEST,EAST,HALF = -12.9,-8.34,1.82		# The faces of the house.
EAVE,PITCH = 3.2,.70
SIDE_WINDOW = (-11.4,-10.5,1.40,2.37)
X,Z = V(1,0,0),V(0,0,1)


def grey(rng,low=.78,high=1.):
	a = rng.uniform(low,high)
	return (a,a*rng.uniform(.96,1.),a*rng.uniform(.90,1.))


def fit(rng,n): 
	i = int(rng.integers(n)); return (i/n,(i+1)/n)


# Fence and gate -----------------------------------------------------------------

def picket(m,at,rng,high=1.,lean=(0.,0.),broken=0.,wide=.072,side=1.):
	"""One picket, its face to the lane."""
	up = unit(V(lean[0],1.,lean[1]))
	a = np.asarray(at,float)
	top = high-broken
	row = fit(rng,8)
	shape = [(0.,1.),((top-.075)/top,1.),(1.,.10)] if not broken else [(0.,1.),(.55,1.),(1.,.92)]
	m.board(a,a+up*top,X*side,wide*rng.uniform(.95,1.05),.019,"picket",row,0.,2,rng.normal()*.006,rng.normal()*.004,rng.normal()*.05,
		shape=shape,chop=(0.,0. if not broken else rng.choice([-1.,1.])*.55),tone=grey(rng,.80))


def fence(m,rng):
	stops = {"post":[-3.55,-1.62,.39,1.51,3.55]}
	leans = {-3.55:(.02,.03),-1.62:(-.045,.01),.39:(.012,-.018),1.51:(-.02,.03),3.55:(.05,-.03)}
	top = {}
	for z in stops["post"]:
		gate = z in (.39,1.51)
		s = .098 if gate else .088
		h = 1.17 if gate else 1.02
		l = leans[z]; a = V(-2.455 if not gate else -2.40,-.30,z); up = unit(V(l[0],1.,l[1]))
		m.board(a,a+up*(h+.30),X,s,s,"timber",fit(rng,3),0.,2,twist=rng.normal()*.05,soft=4,ease=.007,tone=grey(rng,.85))
		if gate:								# A cap against the rain, one of them askew.
			c = a+up*(h+.30); ax = turn(.09 if z>1. else 0.,0.,.05 if z>1. else 0.)
			m.board(c-ax[0]*.066+up*.011,c+ax[0]*.066+up*.011,up,.13,.022,"white",fit(rng,4),.3,1,soft=4,ease=.006)
		top[z] = lambda y,a=a,up=up: a+up*(y+.30)
	for h,z0,z1 in [(h,a,b) for h in yard_paint.RAILS for a,b in ((-3.55,-1.62),(-1.62,.39),(1.51,3.55))]:
		a,b = top[z0](h),top[z1](h)
		if z0==-1.62 and h>.5: b = b-UP*.030
		m.board(a+X*.052,b+X*.052,X,.082,.034,"white",fit(rng,4),rng.uniform(0.,.4),3,0.,-.018,rng.normal()*.03,soft=2,tone=grey(rng,.8))
	x = -2.4025+.022
	gone = {-2.93,.0}
	for z0,z1 in ((-3.47,.31),(1.60,3.50)):
		n = int(round((z1-z0)/.127))
		for i in range(n+1):
			z = z0+(z1-z0)*i/n+rng.normal()*.005
			if z0<0. and i in (5,17): continue
			if z0>0. and i==9: continue
			lean = [rng.normal()*.012,rng.normal()*.016]
			broken = 0.; at = V(x+.010,.035+rng.normal()*.012,z)
			if z0<0. and i==6: lean = [.0,.20]; at += V(0.,.02,-.10)		# Hangs on one nail.
			if z0<0. and i==13: broken = .31
			if z0>0. and i==4: broken = .12
			if z0>0. and i==12: lean = [.035,-.13]
			picket(m,at,rng,.985+rng.normal()*.012,lean,broken)
	# One that has come off lies in the grass.
	m.board(V(-2.20,.020,-2.72),V(-2.27,.028,-1.76),UP,.072,.019,"picket",fit(rng,8),0.,2,.006,shape=[(0.,1.),(.92,1.),(1.,.1)],tone=(.62,.62,.52))
	# Hooks of the hinges, the catch, and a loop of chain round nothing.
	for y in (.26,.81):
		m.pipe([V(-2.351,y-.03,.422),V(-2.342,y-.028,.446),V(-2.342,y+.030,.449)],[.006,.007,.007],"iron",6)
	m.board(V(-2.348,.80,1.505),V(-2.348,.90,1.505),X,.045,.004,"iron",(.2,.5),.1)
	m.pipe([V(-2.35,.835,1.49),V(-2.325,.838,1.474),V(-2.318,.850,1.470),V(-2.320,.880,1.468)],.0045,"iron",6)
	nail = V(-2.345,.93,.395); m.pipe([nail-X*.02,nail+V(.030,.004,0.),nail+V(.038,.016,0.)],[.004,.004,.004],"iron",6)
	hang = nail+V(.024,.0,0.); t = np.linspace(0.,1.,60)
	loop = np.vstack([np.c_[hang[0]+.012*np.sin(t*np.pi),hang[1]-.010-.36*np.sin(np.pi*t)**.62,hang[2]-.050+.115*t-.0*(1.-t)],
		np.c_[np.full(24,hang[0]+.006),np.linspace(hang[1]-.02,hang[1]-.235,24),hang[2]+.034*smooth(0.,.35,np.linspace(0,1,24))+.004*np.sin(np.linspace(0,9,24))]])
	loop[:60,2] = hang[2]+np.sin((t-.5)*np.pi)*.060*np.sin(np.pi*t).clip(0.)**.5
	for part in (loop[:60],loop[60:]):
		d = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(part,axis=0),axis=1))]; step = .0295
		for i in range(int(d[-1]/step)):
			a = V(*(np.interp((i+.5)*step,d,part[:,k]) for k in range(3))); b = V(*(np.interp((i+.5)*step+.006,d,part[:,k]) for k in range(3)))
			w = b-a; f = X if i%2 else np.cross(unit(w),X); m.link(a,w,unit(f+rng.normal(size=3)*.18),.041,.023,.0033,n=10)


def gate(m,rng):
	"""The leaf by itself, its hinges at 0. The face looks to the lane."""
	drop = lambda z: -.018*z						# It has sunk at the free end.
	xs = [.085,.215,.345,.475,.605,.735,.865,.950]
	for i,z in enumerate(xs[:-1]+[.955]):
		picket(m,V(.012,.055+drop(z)+rng.normal()*.004,z),rng,.965+.02*np.sin(z*3.14),[0.,rng.normal()*.008],0. if i!=5 else .07,.078)
	for y in (.26,.81):
		m.board(V(-.016,y,.035),V(-.016,y+drop(1.),.995),X,.085,.030,"white",fit(rng,4),.1,2,soft=4,tone=grey(rng,.8))
	m.board(V(-.016,.30,.05),V(-.016,.765,.955),X,.075,.028,"white",fit(rng,4),.3,2,0.,.004,soft=4,tone=grey(rng,.7,.85))
	for y in (.26,.81):								# Straps of the hinges, on the face, and their eyes.
		m.board(V(.0265,y,.020),V(.0265,y-.007,.40),X,.036,.0045,"iron",(.1,.4),.0,2,shape=[(0.,1.),(.55,.8),(.92,.42),(1.,.75)],soft=2,ease=.001)
		m.pipe([V(.028,y-.020,.0),V(.028,y+.020,.0)],.0115,"iron",8)
		for z in (.075,.19,.31): m.nail(V(.0287,y-.006*z*2.4,z),X,.0065,.0035)
	m.board(V(.0225+.004,.848,.905),V(.0225+.004,.846,1.045),X,.024,.006,"iron",(.4,.6),.1,1,shape=[(0.,1.),(.8,.9),(1.,.6)])
	m.board(V(.0245,.80,.93),V(.0245,.895,.93),X,.040,.004,"iron",(.3,.6),.2)
	m.pipe([V(.028,.848,.918),V(.050,.850,.916),V(.058,.838,.914)],[.005,.005,.007],"iron",6)


# Mailbox -------------------------------------------------------------------------

def mailbox(m,rng):
	up = unit(V(.028,1.,.035)); foot = V(1.85,-.35,29.)
	post = lambda y: foot+up*(y+.35)
	m.board(foot,post(1.015),X,.094,.094,"timber",(0.,.333),0.,3,twist=.09,soft=4,ease=.007)
	m.board(post(.915)+V(-.20,.0,-.052),post(.915)+V(.21,.012,-.052),-Z,.088,.040,"plank",(.25,.5),.2,1,soft=4)
	m.board(post(.52)+V(.0,0.,-.052),post(.88)+V(-.155,0.,-.052),-Z,.060,.036,"plank",(.5,.75),.6,1,soft=4)
	m.board(post(1.022)+V(-.235,0.,0.),post(1.030)+V(.215,0.,0.),UP,.150,.020,"plank",(.75,1.),.3,1,soft=4)
	for x in (-.03,.03): m.nail(post(.915)+V(x,.02*np.sign(x),-.0735),-Z,.008,.004)
	L,TALL = yard_paint.SKIN; W = .170; r = W/2; H = .145
	ax = turn(.05,0.,.018)			# Rows: its own right, up, back; the box runs along x.
	old = m.within(post(1.042)+V(-.245,0.,0.),ax)
	a = np.linspace(0.,np.pi,13)
	sec = np.vstack([[r,0.],[r,H*.5],np.c_[r*np.cos(a),H+r*.88*np.sin(a)],[-r,H*.5],[-r,0.]])
	nor = np.vstack([[1,0],[1,0],np.c_[np.cos(a),np.sin(a)],[-1,0],[-1,0]])
	way = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(sec,axis=0),axis=1))]; v = way/way[-1]
	us = np.array([0.,.012,.030,.25,.5,.75,.97,1.])
	lift = np.array([.003,.004,0.,0.,0.,0.,.0,.003])
	dent = lambda u,k: -.011*np.exp(-((u-.70)/.16)**2-((k-.62)/.10)**2)-.006*np.exp(-((u-.33)/.1)**2-((k-.30)/.06)**2)
	p = np.zeros((len(us),len(sec),3)); n = np.zeros_like(p)
	for i,u in enumerate(us):
		o = lift[i]+dent(u,v)
		p[i] = np.c_[np.full(len(sec),u*L),sec[:,1]+nor[:,1]*o,sec[:,0]+nor[:,0]*o]; n[i] = np.c_[np.zeros(len(sec)),nor[:,1],nor[:,0]]
	uv = m.sheet.at("box",us[:,None]*np.ones(len(v)),np.ones((len(us),1))*v[None])
	t = np.broadcast_to(X,p.shape); m._quads(p,n,t,uv)
	m.tone = (.55,.52,.48); m._quads(p-n*.0016,-n,t,m.sheet.at("zinc",us[:,None]*.38*np.ones(len(v)),np.ones((len(us),1))*v[None]))
	m.tone = (1.,1.,1.)
	m._quads(np.stack([p[0],p[0]-n[0]*.0016]),np.broadcast_to(-X,(2,len(v),3)),np.broadcast_to(UP,(2,len(v),3)),m.sheet.at("zinc",np.full((2,len(v)),.3),np.ones((2,1))*v[None]))
	flat = lambda name,scale=1.: (lambda P,N: (m.sheet.at(name,np.clip(P[:,0]*scale+.05,0.,1.),np.clip(P[:,2]+.2,0.,1.)),np.broadcast_to(X,P.shape)))
	m.block(V(.004,-.004,-r+.001),V(L,.000,r-.001),flat("zinc"),.001)
	def plate(x,s,name,tone=1.,sc=(.985,.985),axes=None,at=None):
		"""The outline of the box, filled."""
		q = np.vstack([sec*sc,[0.,H*.6]]); k = len(q)-1
		P = np.c_[np.full(len(q),x),q[:,1],q[:,0]]
		if at is not None: P = (P-V(0,0,0))@axes+at
		N = np.broadcast_to(V(s,0,0) if axes is None else V(s,0,0)@axes,P.shape)
		m.tone = (tone,)*3
		m.put(P,N,np.broadcast_to(Z if axes is None else Z,P.shape),m.sheet.at(name,.2+q[:,0]*.9,.15+q[:,1]*1.6),[(k,i,(i+1)%k) for i in range(k)])
		m.tone = (1.,1.,1.)
	plate(L-.004,1.,"zinc"); plate(L-.006,-1.,"zinc",.5)
	# The door hangs a hand's breadth open.
	c,s = np.cos(.50),np.sin(.50); axes = np.array([[c,-s,0.],[s,c,0.],[0,0,1.]])@np.eye(3)
	axes = np.array([[c,s,0.],[-s,c,0.],[0.,0.,1.]])
	base = V(-.004,.004,0.)
	plate(-.0035,-1.,"zinc",.95,(1.02,1.006),axes=axes,at=base); plate(.0,1.,"zinc",.6,(1.,1.),axes=axes,at=base)
	P = np.stack([np.c_[np.full(len(sec),-.0035),sec[:,1],sec[:,0]],np.c_[np.full(len(sec),.015),sec[:,1]*1.0,sec[:,0]]])*[1.,1.006,1.02]
	N = np.broadcast_to(np.c_[np.zeros(len(sec)),nor[:,1],nor[:,0]],P.shape)
	uvr = m.sheet.at("zinc",np.array([[.40],[.42]])*np.ones(len(v)),np.ones((2,1))*v[None])
	m._quads(P@axes+base,N@axes,np.broadcast_to(X@axes,P.shape),uvr); m._quads((P-N*.0014)@axes+base,-N@axes,np.broadcast_to(X@axes,P.shape),uvr)
	hold = lambda q: np.array(q)@axes+base
	m.pipe([hold(V(-.004,.185,0.)),hold(V(-.020,.189,0.)),hold(V(-.024,.202,0.)),hold(V(-.014,.212,0.))],.0042,"iron",6)
	m.pipe([V(-.002,.004,-r*.92),V(-.002,.004,r*.92)],.0038,"iron",6)
	# The flag stands. Nobody has come for the mail.
	f = V(.115,.098,r+.004); m.bolt(f,Z,.0085,.005,"iron")
	m.board(f+V(0.,-.020,.0035),f+V(.004,.235,.0035),Z,.020,.0022,"flag",(.3,.5),.0,1,soft=0,tone=(.80,.78,.74))
	m.board(f+V(.006,.170,.0060),f+V(.082,.172,.0060),Z,.078,.0022,"flag",(.02,.98),.012,1,soft=0,tone=(.80,.78,.74))
	m.frame = old


def order(m,rng):
	"""The slip hangs from the front edge of the shelf under the box, where it
	is seen from the lane, in a clip on a nail. It looks to (-.2, 28.6)."""
	W,H = yard_paint.SLIP; top = V(1.6425,1.0040,29.035)
	out = unit(V(-1.84,0.,-.44)); right = np.cross(UP,out); s = np.linspace(0.,1.,9)
	down = s*H; curl = .004*np.sin(s*2.6)+.011*s**2.5
	k = np.linspace(-.5,.5,7)
	p = top+k[None,:,None]*W*right-down[:,None,None]*UP+(curl[:,None]+.004*s[:,None]**2*(k[None]*2.)**2+.0025*s[:,None]*np.sin(k[None]*5.))[...,None]*out
	n = m._normals(p); n = n*np.sign((n@out))[...,None]
	uv = m.sheet.at("order",np.ones((9,1))*(k+.5)[None],1.-s[:,None]*np.ones(7)); t = np.broadcast_to(right,p.shape)
	m._quads(p,n,t,uv); m._quads(p-n*.0003,-n,t,m.sheet.at("order",np.full((9,7),.5)+.02*k[None],.90+.03*s[:,None]*np.ones(7)))
	c = top+out*.0016
	m.board(c-UP*.011,c+UP*.008,out,.034,.0026,"zinc",(.2,.35),.1,1,soft=2,ease=.0008,shape=[(0.,1.),(.6,1.),(1.,.62)])
	m.pipe([c-right*.0165+UP*.001+out*.0022,c+right*.0165+UP*.001+out*.0022],.0026,"zinc",7)
	m.pipe([V(1.655,1.0165,29.035),V(1.640,1.0170,29.034)],.0016,"iron",5); m.nail(V(1.6395,1.0170,29.034),out,.0036,.0012)


# House ---------------------------------------------------------------------------

EXPOSE = .112

def claps(m,rng,start,out,long,low,high,holes=(),limit=None,fine=2,lengths=(1.1,2.1)):
	"""Clapboards from a corner. Holes are (from, to, foot, head) along the
	wall. Limit gives the ends of a course at some height."""
	out = np.asarray(out,float); run = np.cross(UP,out); start = np.asarray(start,float)
	y = low
	while y<high-.02:
		cut = [(a,b) for a,b,c,d in holes if y+EXPOSE*.92>c and y+.006<d]
		ends = [0.]+[v for h in sorted(cut) for v in h]+[long]
		warp = [rng.normal()*.003 for _ in range(4)]
		for a,b in zip(ends[::2],ends[1::2]):
			if limit:
				l0,l1 = limit(y); a,b = max(a,l0),min(b,l1)
			if b-a>.02:						# Tar paper behind the joints.
				t = limit(y+EXPOSE+.006) if limit else (a,b)
				q = np.array([[start+run*a+UP*y,start+run*b+UP*y],[start+run*max(a,t[0])+UP*(y+EXPOSE),start+run*max(a,min(b,t[1]))+UP*(y+EXPOSE)]])-out*.004
				m._quads(q,np.broadcast_to(out,q.shape),np.broadcast_to(run,q.shape),m.sheet.at("dark",np.full((2,2),.5),np.full((2,2),.5)))
			at = a
			while at<b-.01:
				to = min(b,at+rng.uniform(*lengths))
				if b-to<.35: to = b
				row = int(rng.integers(yard_paint.CLAPS)); u0 = rng.uniform(0.,max(.001,2.2-(to-at)))*(1. if rng.random()<.5 else 0.)
				s = np.linspace(at+.0012,to-.0012,fine+1 if to-at>.5 else 2)
				st = s.copy()
				if limit:
					t0,t1 = limit(y+EXPOSE+.006); st = np.clip(s,t0,max(t0,t1))
				k = np.linspace(0.,1.,len(s)); bulge = .004+.0035*np.sin(k*np.pi*rng.integers(1,3)+rng.uniform(0,3))+warp[0]
				lip = .0185+bulge; dy = .0035*np.sin(k*3.1+warp[1]*900.)+rng.normal()*.0018
				P = lambda ss,h,o: start+ss[:,None]*run+np.reshape(h,(-1,1))*UP+np.reshape(o,(-1,1))*out
				A = P(st,np.full(len(s),y+EXPOSE+.010),bulge*.3+.003); B = P(s,y+dy,lip); C = P(s,y+dy,np.full(len(s),-.002))
				u = (u0+s-at)/2.2; v0,v1 = row/9.,(row+1)/9.
				n = unit(out*1.+UP*.10*-1.)
				g = grey(rng,.80); f = .72+.28*smooth(.2,1.1,y); m.tone = tuple(q*f for q in g)
				m._quads(np.stack([B,A]),np.broadcast_to(unit(out+UP*.14),(2,len(s),3)),np.broadcast_to(run,(2,len(s),3)),m.sheet.at("clap",np.stack([u,u]),np.stack([np.full(len(s),v0+.004),np.full(len(s),v1-.004)])))
				m._quads(np.stack([C,B]),np.broadcast_to(-UP,(2,len(s),3)),np.broadcast_to(run,(2,len(s),3)),m.sheet.at("clap",np.stack([u,u]),np.stack([np.full(len(s),v0+.018),np.full(len(s),v0+.002)])))
				m.tone = (1.,1.,1.)
				at = to
		y += EXPOSE


def frame(m,rng,mid,out,lo,hi,foot,head,sill=True):
	"""Casing round an opening. Mid is a point of the wall's face at s 0."""
	out = np.asarray(out,float); run = np.cross(UP,out)
	at = lambda s,y,o=0.: np.asarray(mid,float)+run*s+UP*y+out*o
	w,t = .098,.024; o = .030
	k = lambda: dict(tone=grey(rng,.82,.98),soft=4)
	for s,c in ((lo-w*.5+.006,1.),(hi+w*.5-.006,-1.)):
		m.board(at(s,foot-(.0 if sill else .0),o),at(s,head+.004,o),out,w,t,"white",fit(rng,4),rng.uniform(0.,.4),2,0.,.002*c,**k())
	m.board(at(lo-w-.015,head+.058,o+.003),at(hi+w+.015,head+.054,o+.003),out,.112,t+.006,"white",fit(rng,4),.2,2,soft=4)
	m.board(at(lo-w-.03,head+.121,o+.012),at(hi+w+.03,head+.117,o+.012),UP,.062,.020,"white",fit(rng,4),.5,1,soft=4)
	# The lining of the hole, back to the wall inside.
	l,w_ = (.018,.034) 			# The kitchen lines the openings itself.
	for s,n in ((lo+.006,1.),(hi-.006,-1.)):
		m.board(at(s,foot,l),at(s,head,l),run*n,w_,.014,"white",fit(rng,4),.3,1,soft=0,back_face=False,caps=(False,False),tone=(.8,.79,.74))
	m.board(at(lo,head-.006,l),at(hi,head-.006,l),-UP,w_,.014,"white",fit(rng,4),.2,1,soft=0,back_face=False,caps=(False,False),tone=(.8,.79,.74))
	if sill:
		m.board(at(lo-w-.03,foot-.014,.052),at(hi+w+.03,foot-.018,.052),unit(UP+out*.12),.112,.038,"white",fit(rng,4),.1,2,-.003,soft=4,tone=(.85,.84,.78),ease=.007)
		m.board(at(lo-w,foot-.080,o-.004),at(hi+w,foot-.082,o-.004),out,.090,.018,"white",fit(rng,4),.6,1,soft=2,tone=grey(rng))


def house(m,rng):
	front,back = EAST,WEST
	peak = lambda z: EAVE+(HALF-abs(z))*PITCH
	def gable(y):
		h = np.clip(HALF-max(0.,(y-EAVE)/PITCH),0.,HALF) if y>EAVE else HALF
		return HALF-h,HALF+h
	# In front along -z from the south corner; s = HALF-z.
	holes = [(HALF-1.4-.05,HALF-.5+.05,-1.,2.46+.05),(HALF+.1-.05,HALF+1.+.05,1.36-.024,2.46+.05)]
	claps(m,rng,V(front,0.,HALF),X,2*HALF,.30,peak(0.)-.05,holes,gable,3)
	# Its south side, along +x from the west corner.
	x0,x1,y0,y1 = SIDE_WINDOW
	claps(m,rng,V(back,0.,HALF),Z,front-back,.30,EAVE+.02,[(x0-back-.05,x1-back+.05,y0-.024,y1+.05)],None,2)
	claps(m,rng,V(front,0.,-HALF),-Z,front-back,.30,EAVE+.02,(),None,1,(1.7,2.2))
	claps(m,rng,V(back,0.,-HALF),-X,2*HALF,.30,peak(0.)-.05,(),gable,1,(1.9,2.2))
	for z in (-1.,1.):
		for x,s in ((front,1.),(back,-1.)):
			m.board(V(x+s*.024,.27,z*(HALF-.030)),V(x+s*.024,EAVE+.06,z*(HALF-.030)),X*s,.098,.022,"white",fit(rng,4),rng.uniform(0,.5),2,soft=4,tone=grey(rng,.8))
			m.board(V(x-s*.034,.27,z*(HALF+.024)),V(x-s*.034,EAVE-.05,z*(HALF+.024)),Z*z,.098,.022,"white",fit(rng,4),rng.uniform(0,.5),2,soft=4,tone=grey(rng,.8))
	frame(m,rng,V(front,0.,0.),X,-1.40,-.50,FLOOR,2.46,False)
	frame(m,rng,V(front,0.,0.),X,.10,1.00,1.36,2.46,True)
	frame(m,rng,V(0.,0.,HALF),Z,x0,x1,y0,y1,True)
	# The threshold, hollowed by boots.
	m.board(V(-8.300,.377,1.41),V(-8.300,.377,.49),UP,.076,.030,"plank",(.0,.25),.2,4,-.006,soft=4,ease=.007,tone=(.95,.88,.8))
	# Blocks under the walls.
	f0,b0,h0 = front-.03,back+.03,HALF-.03
	for a,b,n in ((V(f0,0.,h0),V(f0,0.,-h0),X),(V(b0,0.,h0),V(f0,0.,h0),Z),(V(f0,0.,-h0),V(b0,0.,-h0),-Z),(V(b0,0.,-h0),V(b0,0.,h0),-X)):
		L = np.linalg.norm(b-a); k = [0.]
		while k[-1]<L: k.append(min(L,k[-1]+1.62))
		for i in range(len(k)-1):
			p0,p1 = a+(b-a)*k[i]/L,a+(b-a)*k[i+1]/L; e = (k[i+1]-k[i])/1.62
			m._quads(np.array([[p0-UP*.06,p1-UP*.06],[p0+UP*.34,p1+UP*.34]]),np.broadcast_to(n,(2,2,3)),np.broadcast_to(unit(b-a),(2,2,3)),m.sheet.at("block",np.array([[0.,e],[0.,e]]),np.array([[0.,0.],[1.,1.]])))
	# Roof.
	L = 2.62; drop = unit(V(0.,-PITCH,1.))
	ridge = V(0.,peak(0.)+.085,0.)
	for s in (-1.,1.):
		d = drop*[1.,1.,s]
		def sag(p,s=s):
			q = p.copy(); far = np.abs(p[...,2])/HALF
			q[...,1] -= .030*np.sin((p[...,0]-back)/(front-back)*np.pi).clip(0.)*(1.2-far*.4)+.008*np.sin(p[...,0]*2.7+s)
			return q
		for i in range(7):
			lift = .0035*(i%2)
			m.tone = grey(rng,.72,1.)
			m.tin(V(back-.18+i*.681,ridge[1]+lift,s*.015),d+V(rng.normal()*.0008,0.,0.),X,L+rng.normal()*.018,.766,9,.0085,3,sag,flip=bool(rng.integers(2)),pts=3)
		m.tone = (1.,1.,1.)
		for x,o in ((front+.022,X),(back-.022,-X)):				# On the wall, up to the tin.
			m.board(V(x,ridge[1]-.125,s*.02),V(x,ridge[1]-.125,s*.02)+d*2.30,o,.20,.024,"white",fit(rng,4),.0,3,soft=2,tone=grey(rng,.74,.88))
		# Rake boards along the two gables, fascia under the eaves, ends of the rafters.
		for x,o in ((front+.165,X),(back-.165,-X)):
			m.board(V(x,ridge[1]-.085,s*.0),V(x,ridge[1]-.085,0.)+d*(L-.05),o,.145,.022,"white",fit(rng,4),.1,3,.0,-.012 if s*o[0]>0 else .012,soft=4,tone=grey(rng,.78))
		z = s*(d[2]*s*(L-.06)); y = ridge[1]-.108+d[1]*(L-.06)
		m.board(V(back-.17,y,z),V(front+.17,y,z),Z*s,.115,.022,"white",fit(rng,4),.4,4,0.,-.018,soft=2,tone=grey(rng,.72,.9))
		for x in np.linspace(back+.05,front-.05,8): m.board(V(x,peak(HALF)-.03,s*(HALF-.05)),V(x,y-.022,z-s*.02),X,.085,.040,"plank",fit(rng,4),.3,1,soft=0,tone=(.7,.68,.62))
		# Boards that close the eaves from below, so that no light falls in.
		m.board(V(back-.02,EAVE-.062,s*(HALF+.008)),V(front+.02,EAVE-.062,s*(HALF+.008)),Z*s,.15,.030,"plank",(.0,.25),.1,1,soft=0,tone=(.6,.58,.5))
	x = np.linspace(back-.20,front+.20,12); sagy = lambda x: .036*np.sin((x-back)/(front-back)*np.pi).clip(0.)
	for s in (-1.,1.):
		a = np.stack([np.c_[x,ridge[1]+.022-sagy(x),x*0.],np.c_[x,ridge[1]-.085-sagy(x)+.004*np.sin(x*31.),x*0.+s*.15]]); n = np.broadcast_to(unit(V(0.,1.,s*PITCH)),a.shape)
		m._quads(a,n,np.broadcast_to(X,a.shape),m.sheet.at("zinc",1.-np.abs(np.mod(x/1.2,2.)-1.)*np.ones((2,1)),np.array([[.1],[.5]])*np.ones(12))); m._quads(a-n*.0005,-n,np.broadcast_to(X,a.shape),m.sheet.at("zinc",np.full(a.shape[:2],.3),np.array([[.1],[.5]])*np.ones(12)))
	# The pipe of a stove that is not there any more.
	at = V(-10.15,0.,-.86); y = peak(at[2])
	m.pipe([at+UP*(y-.05),at+UP*(y+.35)+X*.004,at+UP*(y+.36)+X*.004,at+UP*(y+.86)+V(.030,0.,.012)],[.076,.076,.079,.077],"zinc",14,caps=False)
	m.pipe([at+UP*(y+.86)+V(.030,0.,.012),at+UP*(y+.60)+V(.018,0.,.006)],[.0755,.074],"zinc",14,caps=False)
	c = at+UP*(y+.86)+V(.030,0.,.012)
	for a in (.5,2.6,4.7): m.pipe([c+V(np.cos(a)*.074,-.04,np.sin(a)*.074),c+V(np.cos(a)*.085,.075,np.sin(a)*.085)],.0035,"iron",4,caps=False)
	m.pose(c+UP*.062,upright(V(.10,1.,.05))); m.lathe([(.128,.0),(.126,.004),(.06,.040),(.0,.066)],"zinc",14,hard=.2); m.lathe([(.0,.060),(.126,.0)],"zinc",14); m.pose()
	m.pipe([at+UP*(y+.02),at+UP*(y+.17)],[.135,.080],"zinc",14,caps=False)


# Porch ---------------------------------------------------------------------------

DROOP = CubicSpline([-2.4,-2.15,-1.2,-.5,.22,.95,1.68,2.4],[.082,.066,.062,.044,.012,.024,.004,.0])
def roof_y(x,z):
	t = (x+8.36)/1.81
	return 2.935-.335*t-DROOP(z)*t

def porch(m,rng):
	n,W = 46,4.4/46
	pot = int(round((POTS[2]+2.2)/W-.5)); shift = POTS[2]-(-2.2+(pot+.5)*W)
	for i in range(n):
		z = -2.2+(i+.5)*W+shift
		y = DECK-.014+rng.normal()*.0012; w = W-rng.uniform(.004,.009)
		z += rng.normal()*.0008
		foot = np.exp(-((z-.95)/.42)**2); tone = np.array(grey(rng,.74))*(1.+.10*foot)
		end = -6.585+rng.normal()*.004; k = dict(soft=2,ease=.004,cup=rng.uniform(.0,.0014),tone=tuple(np.minimum(tone,1.)))
		at = -8.35
		if abs(i-pot)<=1:							# Under the third pot, where the key is.
			r = i-pot+1; r = 2-r
			k["tone"] = (.93,.92,.90)
			m.board(V(-8.38,y,z),V(-7.685,y,z),UP,W-.005,.028,"ring",(r/3.,(r+1)/3.),0.,2,**k); at = -7.682; k["tone"] = tuple(np.minimum(tone,1.))
		u = 0. if at<-8. else rng.uniform(0.,.0)
		m.board(V(at if at>-8. else -8.38,y,z),V(end,y+rng.normal()*.0015,z),UP,w,.028,"deck",fit(rng,6),u if at<-8. else 1.8-(end-at),3,rng.normal()*.0016,rng.normal()*.0008,rng.normal()*.018,**k)
	# Joists, sill, stones.
	for x in (-8.26,-7.48,-6.70): m.board(V(x,DECK-.103,-2.19),V(x,DECK-.103,2.23),X,.145,.045,"plank",fit(rng,4),.2,2,soft=0,tone=(.62,.58,.5))
	m.board(V(-6.625,DECK-.115,2.235),V(-6.625,DECK-.121,-2.205),X,.170,.026,"white",fit(rng,4),.1,4,.004,-.006,soft=4,tone=(.86,.85,.78))
	for s in (-1.,1.): m.board(V(-8.35,DECK-.115,.012+s*2.212),V(-6.612,DECK-.117,.012+s*2.212),Z*s,.170,.026,"white",fit(rng,4),.3,2,soft=4,tone=(.8,.79,.72))
	for x in (-6.70,-7.55):
		for z in (-2.08,-.75,.75,2.10):
			m.block(V(x-.10,-.10,z-.11),V(x+.10,.185,z+.11),lambda P,N,z=z: (m.sheet.at("block",np.clip((P[:,0]*abs(1.)+P[:,2]+7.)*.31%.98+.01,0.,1.),np.clip((P[:,1]+.10)*2.2,0.,1.)),np.broadcast_to(Z,P.shape)),.012)
	# Two steps.
	for (x0,x1,y),j in zip(((-6.255,-5.895,.128),(-6.60,-6.265,.245)),range(2)):
		half = (x1-x0-.010)*.5
		for i in range(2):
			x = x0+half*.5+i*(half+.010)
			m.board(V(x,y-.019+rng.normal()*.002,.255+rng.normal()*.006),V(x,y-.019,1.645+rng.normal()*.006),UP,half,.038,"plank",fit(rng,4),rng.uniform(0,.15),4,-.0045,0.,rng.normal()*.02,cup=-.001,soft=4,ease=.007,tone=grey(rng,.80,.95))
			for z in (.31,.95,1.59): m.nail(V(x+rng.normal()*.03,y+.0005-.0045*(z==.95),z+rng.normal()*.006),UP,.0055,.0012)
		m.board(V(x1-.055,y-.09,.30),V(x1-.055,y-.09,1.60),X,.10,.024,"plank",fit(rng,4),.1,2,soft=2,tone=(.70,.67,.58))
	for z in (.305,.95,1.595):
		m.board(V(-6.61,.035,z),V(-5.93,.035,z),Z,.16,.04,"plank",fit(rng,4),.3,1,soft=0,tone=(.6,.57,.48)); m.board(V(-6.61,.17,z),V(-6.28,.17,z),Z,.12,.04,"plank",fit(rng,4),.7,1,soft=0,tone=(.6,.57,.48))
	# Posts, beam, railings.
	beam = lambda z: roof_y(-6.66,z)-.115
	lean = {-2.15:(.020,-.012),.22:(.0,.004),1.68:(-.006,.0),2.15:(.004,.008)}
	head = {}
	for z,(lx,lz) in lean.items():
		a,b = V(-6.66,DECK-.002,z),V(-6.66+lx,beam(z)-.058,z+lz)
		m.board(a,b,X,.092,.092,"white",fit(rng,4),rng.uniform(0.,.3),4,rng.normal()*.004,rng.normal()*.004,rng.normal()*.03,soft=4,ease=.008,tone=grey(rng,.88))
		m.board(a+UP*.032-Z*.0525+X*.054,a+UP*.034+Z*.0525+X*.054,X,.060,.016,"white",fit(rng,4),.3,1,soft=2,tone=grey(rng,.7,.8))
		head[z] = lambda y,a=a,b=b: a+(b-a)*(y-DECK)/(b[1]-DECK)
	zs = np.linspace(2.36,-2.36,9)
	for z0,z1 in zip(zs[:-1],zs[1:]): m.board(V(-6.655,beam(z0),z0),V(-6.655,beam(z1),z1),X,.118,.088,"white",(.25,.5),0.+(2.36-z0),1,soft=2,caps=(z0==zs[0],z1==zs[-1]),tone=(.88,.87,.80))
	for z in np.linspace(-2.26,2.30,8): m.board(V(-8.34,roof_y(-8.34,z)-.068,z),V(-6.585,roof_y(-6.585,z)-.068,z),Z,.088,.038,"plank",fit(rng,4),rng.uniform(0,.1),1,soft=0,tone=grey(rng,.62,.8))
	for x in (-8.22,-7.45,-6.72):
		for z0,z1 in zip(zs[:-1:2],zs[2::2]): m.board(V(x,roof_y(x,z0)-.020,z0),V(x,roof_y(x,z1)-.020,z1),-UP,.085,.020,"plank",(.5,.75),2.36-z0,1,soft=0,back_face=False,caps=(False,False),tone=(.72,.69,.6))
	m.board(V(EAST+.020,2.83,2.36),V(EAST+.020,2.825,-2.36),X,.13,.040,"white",(.5,.75),.0,3,soft=2,tone=(.8,.79,.73))		# The ledger on the wall
	def rail(a,b,count,gone=(),loose=()):
		a,b = np.asarray(a,float),np.asarray(b,float); L = np.linalg.norm(b-a); d = (b-a)/L; o = np.cross(d,UP)
		m.board(a+UP*.90,b+UP*.90,UP,.088,.034,"white",fit(rng,4),rng.uniform(0,.3),3,-.007,rng.normal()*.004,soft=4,ease=.007,tone=grey(rng,.86))
		m.board(a+UP*.848,b+UP*.848,o,.062,.030,"white",fit(rng,4),rng.uniform(0,.3),3,0.,-.007,soft=0,tone=grey(rng,.75,.9))
		m.board(a+UP*.105,b+UP*.105,o,.060,.034,"white",fit(rng,4),rng.uniform(0,.3),3,0.,-.012,soft=2,tone=grey(rng,.7,.85))
		for i in range(count):
			if i in gone: continue
			p = a+d*L*(i+1)/(count+1); t = (i+1)/(count+1); s = -.028*t*(1.-t)
			q = d*(.045 if i in loose else rng.normal()*.002)
			m.board(p+UP*(.128+s),p+UP*(.836+s*.5)+q,o,.032,.032,"white",fit(rng,4),rng.uniform(0,1.),1,soft=0,caps=(False,False),tone=grey(rng,.75))
	F = -6.66
	rail(V(F,DECK,.174),V(F,DECK,-2.104),17,(4,11),(12,)); rail(V(F,DECK,2.104),V(F,DECK,1.726),2)
	for s in (-1.,1.):
		z = s*2.15
		m.board(V(-8.30,DECK,z),V(-8.30,DECK+.94,z),X,.075,.075,"white",fit(rng,4),.4,1,soft=4,ease=.006,tone=grey(rng,.8))
		rail(V(-8.262,DECK,z) if s<0 else V(-6.706,DECK,z),V(-6.706,DECK,z) if s<0 else V(-8.262,DECK,z),12,(7,) if s<0 else (2,3),(6,) if s<0 else ())
		if s: 					# The gap between the house and the end of the porch.
			a,b = V(-8.315,DECK,s*1.86),V(-8.315,DECK,s*2.11)
			for y in (.13,.86): m.board(a+UP*y,b+UP*y,X,.06,.03,"white",fit(rng,4),.5,1,soft=2,tone=grey(rng,.75))
			m.board((a+b)*.5+UP*.145,(a+b)*.5+UP*.845,X,.032,.032,"white",fit(rng,4),.2,1,soft=0,tone=grey(rng,.75))
	# Tin.
	EDGE = -6.545
	def sag(p):
		q = p.copy(); t = (p[...,0]+8.36)/1.81
		q[...,1] -= np.where(t>0.,DROOP(np.clip(p[...,2],-2.4,2.4)),0.)*t
		curl = smooth(2.08,2.36,p[...,2])*smooth(.55,1.,t); q[...,1] += .055*curl**1.5
		q[...,1] -= .012*smooth(.7,1.,t)*np.exp(-((p[...,2]+1.55)/.10)**2)				# Somebody's ladder
		return q
	d = V(1.81,-.335,0.); L = np.linalg.norm(d); d = d/L
	for i in range(7):
		m.tone = grey(rng,.76,1.)
		m.tin(V(-8.36,2.935+.012+.0035*(i%2),-2.365+i*.664),d+V(0.,0.,rng.normal()*.0008),Z,L+.012+rng.normal()*.012+(.018 if i==4 else 0.),.747,9,.0088,5,sag,flip=bool(rng.integers(2)),u=(.0,.82) if i%2 else (.18,1.))
	m.tone = (1.,1.,1.)
	# Gutter. Its north end broke off with the last hanger.
	z = np.array([2.36,2.35,1.7,1.0,.3,-.4,-1.1,-1.62,-1.72,-1.95,-2.12,-2.21])
	fall = np.array([0,0,0,0,0,0,0,0.,.006,.030,.050,.062])
	y = np.array([roof_y(EDGE,v) for v in z])-.040-fall; x = -6.512+np.r_[np.zeros(8),.0,.004,.010,.016]
	a = np.linspace(np.pi*1.02,np.pi*1.98,9); r = .056
	p,n = np.zeros((len(z),9,3)),np.zeros((len(z),9,3))
	for i in range(len(z)):
		sq = 1.-.34*smooth(-1.8,-2.21,z[i]); tilt = -.55*smooth(-1.7,-2.21,z[i])
		ca,sa = np.cos(a+tilt)*r*sq,np.sin(a+tilt)*r/sq**.4
		p[i] = np.c_[x[i]+ca,y[i]+sa+.02,np.full(9,z[i])]
		n[i] = np.c_[np.cos(a+tilt),np.sin(a+tilt),np.zeros(9)]
	p[-1,:,2] += .05*np.array([0.,.4,.9,.5,.1,.7,1.,.3,-.4])
	way = 2.36-z; uv = m.sheet.at("zinc",1.-np.abs(np.mod(way/1.2,2.)-1.)[:,None]*np.ones(9),np.ones((len(z),1))*np.linspace(.05,.85,9)[None])
	t = np.broadcast_to(-Z,p.shape); m._quads(p,n,t,uv); m.tone = (.55,.52,.45); m._quads(p-n*.0005,-n,t,uv); m.tone = (1.,)*3
	for i in (0,-1): m.pipe([p[i][0]*0.+v for v in (p[1][0],p[7][0])],.004,"zinc",5,caps=False) if i==0 else m.pipe([p[1][-1],p[7][-1],p[-1][-1]],.0045,"zinc",5,caps=False)
	fan = p[1]; m.put(np.vstack([fan,fan.mean(0)]),np.broadcast_to(Z,(10,3)),np.broadcast_to(X,(10,3)),m.sheet.at("zinc",.3+.02*np.arange(10),.4+.02*np.arange(10)),[(9,i,i+1) for i in range(8)])
	for zz in (1.9,1.15,.35,-.45,-1.2):
		yy = roof_y(EDGE,zz)-.020; m.board(V(-6.60,yy+.010,zz),V(-6.448,yy-.006,zz),UP,.022,.003,"iron",(.2,.4),.1,1,soft=0)
	q = V(-6.50,roof_y(EDGE,2.27)-.075,2.27); foot = V(-6.585,1.05,2.235)
	m.pipe([q,q-UP*.05,q+V(-.045,-.15,-.02),q+V(-.085,-.24,-.035),mix(q+V(-.085,-.24,-.035),foot,.5)+V(.005,0,0),foot],.031,"zinc",9,caps=False)
	m.pipe([foot,foot+UP*.35],.0295,"zinc",9,caps=False)			# Its lower half is gone.
	m.board(V(-6.63,1.62,2.198),V(-6.54,1.62,2.198),Z,.022,.002,"iron",(.2,.4),0.,1,soft=0)


# Door ----------------------------------------------------------------------------

def door(m,rng):
	def coat(P,N):
		out = np.where(np.abs(N[:,0])>.5,N[:,0]>0,P[:,0]>0)
		a = m.sheet.at("door_out",np.clip(-P[:,2]/.9,.002,.998),np.clip(P[:,1]/2.04,.002,.998)); b = m.sheet.at("door_in",np.clip(1.+P[:,2]/.9,.002,.998),np.clip(P[:,1]/2.04,.002,.998))
		return np.where(out[:,None],a,b),np.where(out[:,None],-Z,Z)
	T = .022
	for z0,z1,y0,y1,t in ((0.,-.11,0.,2.04,T),(-.79,-.90,0.,2.04,T),(-.11,-.79,0.,.24,T-.0004),(-.11,-.79,.80,.96,T-.0004),(-.11,-.79,1.29,1.36,T-.0004),(-.11,-.79,1.93,2.04,T-.0004),(-.408,-.492,.24,.80,T-.0006)):
		m.block(V(-t,y0+.003,z0-.0015*(z0==0)),V(t,y1-.003*(y1>2.),z1),coat,.0035)
	for z0,z1,y0,y1 in ((-.10,-.415,.23,.81),(-.485,-.80,.23,.81),(-.10,-.80,.95,1.30)):
		m.block(V(-.007,y0,z0),V(.007,y1,z1),coat,.001)
		b = .028; m.block(V(-.012,y0+.01+b,z0-.01-b),V(.012,y1-.01-b,z1+.01+b),coat,.0048)			# Raised field
	m.block(V(-.014,1.36,-.438),V(.014,1.93,-.462),coat,.004); m.block(V(-.0136,1.634,-.11),V(.0136,1.657,-.79),coat,.004)
	for z0,z1 in ((-.108,-.440),(-.460,-.792)):
		for y0,y1 in ((1.358,1.636),(1.655,1.932)):
			for s in (-1.,1.):
				p = np.array([[V(s*.003,y0,z0),V(s*.003,y0,z1)],[V(s*.003,y1,z0),V(s*.003,y1,z1)]]); u = np.array([[0.,1.],[0.,1.]]) if s>0 else np.array([[1.,0.],[1.,0.]])
				m._quads(p,np.broadcast_to(X*s,p.shape),np.broadcast_to(-Z*s,p.shape),m.sheet.at("pane",u*.96+.02,np.array([[.02,.02],[.98,.98]])))
	k = V(0.,1.02,-.835)
	for s in (-1.,1.):
		m.pose(k+X*s*T,upright(X*s,UP))
		m.lathe([(.029,.0),(.026,.0036),(.0,.004)],"brass",16)
		m.lathe([(.0095,.003),(.0092,.026),(.013,.032),(.0245,.040),(.0275,.050),(.0255,.060),(.017,.0665),(.0,.068)],"brass",16)
		m.pose()
		c = k+V(s*(T+.0022),-.115,0.)
		m.board(c-UP*.028,c+UP*.028,X*s,.026,.0044,"brass",(.2,.8),.03,1,soft=2,ease=.001,shape=[(0.,.6),(.15,1.),(.85,1.),(1.,.6)])
		h = c+X*s*.0024; m.put(np.vstack([h+V(0.,.006,0.)+np.c_[np.zeros(8),np.sin(np.arange(8)*.785)*.0042,np.cos(np.arange(8)*.785)*.0042]]),np.broadcast_to(X*s,(8,3)),np.broadcast_to(Z,(8,3)),m.sheet.at("dark",np.full(8,.5),np.full(8,.5)),[(0,i,i+1) for i in range(1,7)])
		q = np.array([V(0,.004,-.0014),V(0,.004,.0014),V(0,-.012,.0024),V(0,-.012,-.0024)])+h; m.put(q,np.broadcast_to(X*s,(4,3)),np.broadcast_to(Z,(4,3)),m.sheet.at("dark",np.full(4,.5),np.full(4,.5)),[(0,1,2),(0,2,3)])
	for y in (.22,1.02,1.82): m.pipe([V(-T-.003,y-.045,.004),V(-T-.003,y+.045,.004)],.0062,"iron",7)
	m.block(V(-T,.985,-.8992),V(T-.012,1.055,-.9012),lambda P,N: (m.sheet.at("iron",.4+P[:,1]*.1,.4+P[:,0]),np.broadcast_to(UP,P.shape)),.0004)


# Pots ----------------------------------------------------------------------------

def pot(m,k,rng):
	T = .24
	outer = [[(.080,0),(.083,.004),(.094,.075),(.104,.150),(.109,.186),(.1205,.190),(.1235,.196),(.1265,.232),(.124,.240)],
		[(.088,0),(.092,.005),(.112,.050),(.124,.105),(.125,.140),(.116,.180),(.109,.200),(.113,.212),(.128,.224),(.130,.232),(.126,.238)],
		[(.084,0),(.0865,.004),(.096,.070),(.1055,.150),(.110,.184),(.1165,.187),(.1225,.194),(.124,.214),(.1225,.236),(.118,.241)],
		[(.092,0),(.095,.004),(.0985,.060),(.1010,.064),(.1010,.074),(.0995,.079),(.106,.166),(.1095,.170),(.1095,.180),(.108,.185),(.1125,.226),(.110,.232)],
		[(.070,0),(.073,.004),(.086,.012),(.078,.026),(.088,.060),(.112,.120),(.129,.175),(.134,.210),(.1395,.216),(.1400,.230),(.1365,.236)]][k]
	earth = [.198,.190,.202,.176,.200][k]
	outer = np.array(outer); r,h = outer[-1]
	rim = [(r-.004,h+.0012),(r-.010,h-.001),(r-.0125,h-.010),(np.interp(earth,outer[:,1],outer[:,0])-.012,earth-.006)]
	prof = np.vstack([outer,rim]); way = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(prof,axis=0),axis=1))]
	chips = [[(1.1,.10,.020)],[(3.9,.16,.012)],[(5.2,.06,.007)],[(.75,.30,.052),(2.6,.07,.012)],[(4.6,.12,.016)]][k]
	wob = rng.uniform(0,6.28)
	def form(p):
		q = p.copy(); a = np.arctan2(-p[...,2],p[...,0]); y = p[...,1]
		q[...,[0,2]] *= (1.+.007*np.sin(2*a+wob)*smooth(.05,.24,y))[...,None]
		for at,wide,deep in chips:
			d = np.abs((a-at+np.pi)%(2*np.pi)-np.pi)/wide
			cut = (h+.002)-deep*np.clip(1.-d**2,0.,1.)**.7
			q[...,1] = np.where((y>cut),cut+.12*(y-cut),q[...,1])
		return q
	m.lathe(prof,"clay%d"%(k+1),30 if k!=3 else 34,v=np.clip(way/yard_paint.HIGH,.006,.99),shape=form,hard=.72)
	m.lathe([(.013,.0065),(.066,.005),(outer[0,0]-.008,.0015),(outer[0,0],.0)],"clay%d"%(k+1),16,v=[.02,.03,.05,.06])
	m.lathe([(.0,.012),(.013,.0066)],"dark",8)
	R = np.interp(earth,outer[:,1],outer[:,0])-.011; hump = rng.normal(size=(3,))*.006
	bumps = lambda p: p+np.stack([p[...,0]*0,.010*np.sin(p[...,0]*41.+hump[0]*900.)*np.sin(p[...,2]*37.+1.)*smooth(R,R*.6,np.hypot(p[...,0],p[...,2])),p[...,0]*0],-1)
	m.lathe([(R,earth-.006),(R*.86,earth),(R*.55,earth+.006),(R*.25,earth+.007),(.0,earth+.004)],"earth",18,shape=bumps,across=.26)
	m.lathe([(.0,earth+.004),(.003,earth+.004)],"earth",6,across=.26)
	base = lambda x,z: V(x,earth+.001,z)
	def stalk(at,way,long,r,bend=.25,joints=5,fall=0.):
		p,d,line = np.asarray(at,float),unit(np.asarray(way,float)),[]
		for i in range(joints+1):
			line.append(p.copy()); d = unit(d+rng.normal(size=3)*bend*.5-UP*fall); p = p+d*long/joints
		m.pipe(line,np.linspace(r,r*.45,joints+1),"dead",5,caps=False); return line,d
	def leaf(at,way,long,wide,droop=.6):
		p,d,line = np.asarray(at,float),unit(np.asarray(way,float)),[]
		for i in range(4): line.append(p.copy()); d = unit(d-UP*droop*.4+rng.normal(size=3)*.15); p = p+d*long/3
		m.strap(line,wide*np.array([.25,1.,.8,.08]),UP+rng.normal(size=3)*.5,u=(0.,long/.6))
	turnd = lambda a,y: V(np.cos(a),y,np.sin(a))
	if k==0:												# A geranium, bare knuckles and four leaves.
		for a in (.3,2.2,4.0,5.3):
			line,_ = stalk(base(*(rng.normal(size=2)*.02)),turnd(a,1.3),rng.uniform(.13,.24),.0055,.45)
			side,_ = stalk(line[3],turnd(a+1.1,.8),.08,.0035,.4,3)
			for q in (line[-1],side[-1]): leaf(q,turnd(a+rng.normal()*.5,-.5),rng.uniform(.045,.07),.045,1.2)
	elif k==1:												# A fern that has lain down over the edge.
		for i in range(13):
			a = i*.483*1.03+rng.normal()*.2; p = base(.02*np.cos(a),.02*np.sin(a)); d = turnd(a,rng.uniform(1.,2.)); line = [p]
			for _ in range(6): d = unit(d-UP*.46); p = p+d*rng.uniform(.026,.036); line.append(p)
			m.strap(line,np.array([.004,.012,.026,.030,.026,.016,.003]),UP,u=(0.,.45))
	elif k==2:												# A stick with string round it. Whatever it held is gone.
		m.board(base(.015,.01)-UP*.02,base(.028,-.004)+UP*.215,X,.014,.009,"plank",(.3,.36),.2,2,.002,soft=0)
		m.pipe([V(.0265,.302,-.003)+V(np.cos(a)*.0105,.0012*a,np.sin(a)*.0085) for a in np.linspace(0,9.,14)]+[V(.040,.285,.004),V(.043,.250,.007)],.0014,"rope",4,caps=False)
		for a in (1.,3.6): stalk(base(-.02,.02*np.sin(a)),turnd(a,1.6),.07,.004,.4,3)
	elif k==3:												# Leaves of a bulb, brown straps.
		for i in range(11):
			a = rng.uniform(0,6.28); p = base(*(rng.normal(size=2)*.012)); d = turnd(a,rng.uniform(1.2,3.)); line = [p]; L = rng.uniform(.028,.046)
			for _ in range(6): d = unit(d-UP*rng.uniform(.25,.55)); p = p+d*L; p[1] = max(p[1],.02); line.append(p)
			m.strap(line,.013*np.array([.8,1.,1.,.95,.8,.5,.1]),UP+rng.normal(size=3)*.2,u=(0.,.5))
	else:													# Chrysanthemums, heads hanging.
		for i in range(9):
			a = i*.70+rng.normal()*.2; line,d = stalk(base(np.cos(a)*.035,np.sin(a)*.035),turnd(a,3.2),rng.uniform(.12,.21),.0028,.30,5,.10)
			q = line[-1]; e = unit(d*.4-UP*.8+turnd(a,0.)*.4); f = m.frame; m.frame = (upright(e),q)
			m.lathe([(.002,-.002),(.010,.003),(.014,.010),(.010,.017),(.0,.015)],"dead",7); m.frame = f
			leaf(line[2],turnd(a+1.5,.0),.045,.016,.9)


# Landing --------------------------------------------------------------------------

def landing(m,rng):
	treads = [(-.155*i,-3.76-.28*i) for i in range(6)]
	slope = unit(V(0.,-.155,-.28))
	for i,(y,z) in enumerate(treads):
		for j in range(2):
			zz = z+.0705-j*.141+rng.normal()*.002; w = .134
			m.board(V(-.315+rng.normal()*.006,y-.021+rng.normal()*.0015,zz),V(.915+rng.normal()*.006,y-.021+rng.normal()*.002,zz),UP,w,.040,"plank",fit(rng,4),rng.uniform(0,.3),4,-.005,0.,rng.normal()*.03,soft=4,ease=.007,tone=grey(rng,.76,.95))
			for x in (-.27,.87): m.nail(V(x+rng.normal()*.006,y-.0005,zz+rng.normal()*.02),UP,.0055,.0012)
	for x in (-.330,.930):				# Stringers beside the treads.
		a = V(x,treads[0][0]-.07,-3.60); b = a+slope*2.10
		m.board(a,b,X*np.sign(x-.3),.235,.042,"plank",(0.,.25) if x<0 else (.5,.75),.0,3,0.,-.008,soft=4,tone=(.80,.78,.68))
		for y,z in treads: m.board(V(x-np.sign(x-.3)*.036,y-.063,z-.115),V(x-np.sign(x-.3)*.036,y-.063,z+.115),X,.045,.030,"plank",fit(rng,4),.3,1,soft=0,tone=(.65,.62,.52))
		# Handrail, gray from hands.
		feet = [(-3.70,.0),(-4.55,-.47),(-5.40,LANDING)]
		o = .062*np.sign(x-.3)
		tops = []
		for z,y in feet:
			l = V(rng.normal()*.012,0.,rng.normal()*.010); p = V(x+o,y-.30,z); q = V(x+o,y+.86+(.0 if z>-5.3 else .02),z)+l; tops.append(q)
			m.board(p,q,X,.078,.078,"timber",fit(rng,3),.45,2,soft=4,ease=.006,tone=grey(rng,.8))
		e = unit(tops[2]-tops[0])
		m.board(tops[0]-e*.09+UP*.018,mix(tops[1],mix(tops[0],tops[2],.5),.5)+UP*.018,unit(np.cross(X,-e)),.090,.036,"plank",fit(rng,4),.1,2,-.004,soft=4,ease=.009,tone=(1.,.96,.88))
		m.board(mix(tops[1],mix(tops[0],tops[2],.5),.5)+UP*.018,tops[2]+e*.07+UP*.018,unit(np.cross(X,-e)),.090,.036,"plank",fit(rng,4),.2,2,-.003,soft=4,ease=.009,tone=(.96,.92,.85))
		m.board(tops[0]-UP*.43-X*o*.70,tops[2]-UP*.43-X*o*.70,X*np.sign(x-.3),.070,.026,"plank",fit(rng,4),.2,3,0.,-.010,soft=2,tone=grey(rng,.72,.9))
	# Deck: long boards across, light between them.
	z = -5.35; i = 0
	while z>-7.0:
		w = .139+rng.uniform(-.004,.005); g = rng.uniform(.012,.018)
		if z-w<-7.075: w = z+7.07
		zz = z-w*.5; y = LANDING-.019
		joint = [None,.299,-.35,.949,None,.299,-.35,.949][i%8]
		k = lambda: dict(soft=4,ease=.006,cup=rng.uniform(-.0005,.0018),tone=grey(rng,.72,.98))
		ends = (-1.0+rng.normal()*.012,1.6+rng.normal()*.012)
		spans = [ends] if joint is None else [(ends[0],joint-.002),(joint+.002,ends[1])]
		for a,b in spans: m.board(V(a,y+rng.normal()*.002,zz),V(b,y+rng.normal()*.002,zz),UP,w,.036,"deck" if i not in (3,7) else "plank",fit(rng,6) if i not in (3,7) else fit(rng,4),rng.uniform(.05,.6),5,rng.normal()*.0025,rng.normal()*.0015,rng.normal()*.018,**k())
		for x in (-.94,-.35,.30,.95,1.54):
			for d in (-.036,.036): m.nail(V(x+rng.normal()*.006,LANDING+.0006,zz+d),UP,.005,.0012)
		z -= w+g; i += 1
	for x in (-.94,-.35,.30,.95,1.54): m.board(V(x,LANDING-.115,-5.33),V(x,LANDING-.115,-7.03),X,.150,.050,"plank",fit(rng,4),rng.uniform(0,.05),2,soft=2,tone=(.62,.60,.50))
	for z in (-5.46,-6.93): m.board(V(-1.03,LANDING-.275,z),V(1.63,LANDING-.275,z),Z,.165,.080,"plank",fit(rng,4),.0,2,soft=2,tone=(.55,.54,.44))
	m.board(V(-1.02,LANDING-.098,-7.045),V(1.62,LANDING-.100,-7.045),-Z,.140,.036,"plank",fit(rng,4),.1,3,.003,soft=4,tone=(.7,.68,.58))
	# Piles, and what grows on them.
	def pile(x,z,top,r,lean):
		y = np.unique(np.r_[-3.2,-2.4,-1.7,-1.35,-1.14,LANDING-.3,LANDING,top]); y = y[y<=top]
		way = np.c_[x+lean[0]*(top-y),y,z+lean[1]*(top-y)]
		R = r*(1.+.035*np.sin(y*5.+x))*np.where((y<-1.1)&(y>-1.9),1.05,1.)
		q0 = (y[0]-yard_paint.PILE[0])/(yard_paint.PILE[1]-yard_paint.PILE[0]); 
		uu = np.clip((y-yard_paint.PILE[0])/(yard_paint.PILE[1]-yard_paint.PILE[0]),0.,.995)
		a = np.linspace(0,2*np.pi,13); n = np.broadcast_to(np.stack([np.cos(a),0*a,-np.sin(a)],-1),(len(y),13,3))
		p = way[:,None]+n*(R[:,None]*(1.+.03*np.sin(3*a+x*7.)[None]))[...,None]
		m._quads(p,n,np.broadcast_to(UP,p.shape),m.sheet.at("pile",uu[:,None]*np.ones(13),np.ones((len(y),1))*(np.linspace(.02,.98,13)*.9)[None]))
		c = np.vstack([p[-1,:-1],p[-1,:-1].mean(0)+UP*.004]); m.put(c,np.broadcast_to(UP,c.shape),np.broadcast_to(X,c.shape),m.sheet.at("end",.5+np.r_[np.cos(a[:-1]),0.]*.42,.5+np.r_[np.sin(a[:-1]),0.]*.46),[(12,i,(i+1)%12) for i in range(12)])
		return lambda h: V(np.interp(h,y,way[:,0]),h,np.interp(h,y,way[:,2]))
	low = LANDING+.40
	for x,z,top,r in ((-.96,-7.0,low,.082),(1.56,-7.0,low+.012,.085),(.30,-7.0,LANDING-.19,.088),(-.90,-5.50,LANDING-.19,.085),(1.52,-5.50,LANDING-.19,.085),(.30,-5.50,LANDING-.19,.08)):
		at = pile(x,z,top,r,rng.normal(size=2)*.012)
		for _ in range(15 if z<-6. else 7):
			a = rng.uniform(0,6.28); o = V(np.cos(a),0.,np.sin(a)); p = at(rng.uniform(-1.30,-1.04))+o*(r*1.03); d = o*.5-UP; line = [p]; L = rng.uniform(.05,.12)
			for _ in range(4): d = unit(d-UP*.5+rng.normal(size=3)*.28); p = p+d*L; line.append(p)
			m.strap(line,rng.uniform(.010,.026)*np.array([.5,1.,1.,.7,.1]),o,"weed",(0.,.9))
	for _ in range(16):							# More of it under the edge.
		p = V(rng.uniform(-.95,1.55),LANDING-.17-rng.uniform(0,.14),-7.066); d = -UP; line = [p]
		for _ in range(3): d = unit(d+rng.normal(size=3)*[.3,.1,.12]-UP*.4); p = p+d*rng.uniform(.03,.07); line.append(p)
		m.strap(line,rng.uniform(.006,.016)*np.array([.6,1.,.8,.1]),-Z,"weed",(0.,.7))
	# Low rail to the river, high ones at the sides.
	m.board(V(-1.08,low+.018,-7.0),V(.33,low+.004,-7.0),UP,.105,.040,"plank",(.25,.5),.05,3,-.004,soft=4,ease=.009,tone=(.98,.94,.86))
	# The car has taken the other half with it. A stump is left at either end.
	for a_,b_ in ((.332,.47),(1.52,1.68)): m.board(V(a_,low+.004,-7.0),V(b_,low+(.004 if a_<1. else .022),-7.0),UP,.105,.040,"plank",(.0,.25),.1,3,-.003,soft=4,ease=.009,tone=(.90,.87,.80))
	m.board(V(.30,LANDING,-7.0),V(.30,low-.014,-7.0),Z,.085,.075,"plank",(.5,.75),.3,1,soft=4,tone=(.8,.77,.68))
	for s,x in ((-1.,-1.0),(1.,1.6)):
		tops = []
		for z,h in ((-5.40,.95),(-6.15,.95),(-6.86,.93)):
			b = V(x+s*.030,LANDING-.17,z); t = V(x+s*(.030+rng.uniform(-.005,.03)),LANDING+h-.02,z+rng.normal()*.012); tops.append(t)
			m.board(b,t,X,.080,.080,"timber",fit(rng,3),.5,2,soft=4,ease=.006,tone=grey(rng,.76))
		m.board(tops[0]+V(0.,.018,.09),tops[2]+V(0.,.016,-.10),UP,.100,.038,"plank",fit(rng,4),.05,3,-.010,.006*s,soft=4,ease=.009,tone=(.95,.91,.84))
		m.board(tops[0]-UP*.42-X*s*.052+Z*.06,tops[2]-UP*.40-X*s*.052-Z*.07,X*s,.075,.026,"plank",fit(rng,4),.1,3,0.,-.012,soft=2,tone=grey(rng,.72,.9))
		x1 = -.392 if s<0 else .992					# From the corner to the post of the stairs
		for y,w in ((.93,.075),(.51,.070)): m.board(V(x+s*.03,LANDING+y,-5.402),V(x1,LANDING+y-.012,-5.402),Z,w,.028,"plank",fit(rng,4),.4,1,soft=2,tone=grey(rng,.74,.92))
	# A ring to tie up to, and the end of a rope that has parted.
	c = V(-.58,LANDING+.002,-6.80)
	m.block(c+V(-.055,0.,-.035),c+V(.055,.007,.035),lambda P,N: (m.sheet.at("iron",(P[:,0]-c[0]+.2)*2.,(P[:,2]-c[2]+.1)*4.),np.broadcast_to(X,P.shape)),.002)
	for x in (-.040,.040): m.bolt(c+V(x,.007,0.),UP,.009,.006,"iron")
	a = np.linspace(0,np.pi,7); m.pipe(np.c_[c[0]+np.cos(a)*.017,c[1]+.004+np.sin(a)*.026,c[2]+0*a],.0065,"iron",6)
	m.link(c+V(.012,.012,.052),V(1.,.10,.05),V(.05,1.,.28),.122,.118,.0072,n=18,sides=7)
	q = c+V(.012,.014,.106); line = [q+V(np.cos(t)*.018,.006*np.sin(t),np.sin(t)*.018) for t in np.linspace(-1.5,4.4,9)]+[q+V(.03,.0,.03),q+V(.10,.0,.055),q+V(.17,.0,.03),q+V(.235,.0,.045),q+V(.27,.0,.10)]
	m.pipe(line,.0068,"rope",6)
	for _ in range(6): m.pipe([line[-1],line[-1]+unit(V(.4,rng.uniform(-.1,.2),1.)+rng.normal(size=3)*[.5,.05,.5])*.03],[.0022,.001],"rope",3,caps=False)


# The lane's wire ------------------------------------------------------------------

def lane(m,rng):
	for s in (-1.,1.):
		zs = np.arange(4.05,34.2,2.72)+rng.normal(size=12)*.10
		tops = []
		for i,z in enumerate(zs):
			lean = V(rng.normal()*.055,1.,rng.normal()*.05)
			if (s,i) in ((1.,4),(-1.,7)): lean = V(s*.20,1.,.10)
			up = unit(lean); a = V(s*2.42+rng.normal()*.03,-.25,z); h = rng.uniform(1.16,1.34); r = rng.uniform(.042,.058)
			k = np.array([0.,.25,.7,1.]); p = a+k[:,None]*(h+.25)*up; b = np.linspace(0,2*np.pi,8); w = rng.uniform(.78,1.2,7); w = np.r_[w,w[0]]
			n = np.broadcast_to(np.stack([np.cos(b),0*b,-np.sin(b)],-1),(4,8,3)); q = p[:,None]+n*(r*w[None]*np.array([1.05,1.,.94,.88])[:,None])[...,None]
			q[-1,:,1] += rng.uniform(-.03,.03)*np.cos(b+rng.uniform(0,6))
			m.tone = grey(rng,.75); row = fit(rng,3); u = k*(h+.25)/1.7
			m._quads(q,m._normals(q,True)*np.sign((m._normals(q,True)*n).sum(-1,keepdims=True)),np.broadcast_to(UP,q.shape),m.sheet.at("timber",u[:,None]*np.ones(8),np.ones((4,1))*(row[0]+(row[1]-row[0])*np.linspace(.03,.97,8))[None]))
			c = q[-1,:-1]; m.put(c,np.broadcast_to(up,c.shape),np.broadcast_to(X,c.shape),m.sheet.at("end",.5+np.cos(b[:-1])*.3,.5+np.sin(b[:-1])*.4),[(0,j,j+1) for j in range(1,6)]); m.tone = (1.,)*3
			tops.append((a,up,r))
		for y in (.62,1.04):
			hold = [a+up*(y+.25+rng.normal()*.02)-X*s*(r+.002) for a,up,r in tops]
			for i,(p,q) in enumerate(zip(hold[:-1],hold[1:])):
				t = np.linspace(0.,1.,8); drop = rng.uniform(.03,.11)
				if (s,i,y) in ((1.,6,1.04),(-1.,2,.62)): drop = .52			# Let go long ago.
				line = p+(q-p)*t[:,None]-UP*(drop*4*t*(1-t))[:,None]
				m.pipe(line,.0021,"iron",3,caps=False)
				for v in np.arange(.06,.97,.11 if i<4 else .16):			# Barbs
					o = V(*(np.interp(v,t,line[:,k]) for k in range(3))); e = unit(rng.normal(size=3)*[1.,1.,.25])*.014
					n = unit(np.cross(e,Z)); pts = np.array([o-e,o+Z*.0022,o+e,o-Z*.0022])
					for g in (1.,-1.): m.put(pts+g*n*.0006,np.broadcast_to(n*g,(4,3)),np.broadcast_to(Z,(4,3)),m.sheet.at("iron",np.full(4,.4),np.full(4,.5)),[(0,1,2),(0,2,3)])
			for a in hold: m.pipe([a+V(0.,.010,0.)+X*s*.006,a-X*s*.0045+UP*.006,a-X*s*.0045-UP*.006,a-UP*.010+X*s*.006],.0017,"iron",3,caps=False)


def main():
	RUN.mkdir(parents=True,exist_ok=True)
	keep = RUN/"yard_sheet.pickle"
	if "--mesh" in sys.argv and keep.exists(): sheet = pickle.loads(keep.read_bytes())
	else:
		sheet = yard_paint.sheet(); sheet.save("yard",RUN)
		sheet.patches,sheet.colour,sheet.relief = [],None,None; keep.write_bytes(pickle.dumps(sheet))
	parts,at = {},{}
	def make(name,build,seed,place=(0.,0.,0.),*more):
		m = Yard(sheet); build(m,*more,np.random.default_rng(seed)); parts[name] = m; at[name] = place
	make("Fence",fence,11); make("Gate",gate,12,GATE); make("Mailbox",mailbox,13); make("Porch",porch,14); make("House",house,15); make("Door",door,16,DOOR)
	for k,word in enumerate(("One","Two","Three","Four","Five")): make("Pot"+word,lambda m,rng,k=k: pot(m,k,rng),20+k,V(POT_X,DECK,POTS[k]))
	make("Landing",landing,31); make("LaneFence",lane,32)
	openness([(m,at[n]) for n,m in parts.items()],[(-12.,-3.6,-2.4,3.6,0.),(-2.4,-3.62,2.4,36.,0.),(-9.,-16.,9.,-3.62,-1.14),(-9.,3.6,-2.4,36.,0.),(2.4,-3.6,9.,36.,0.)])
	order_ = Yard(sheet); order(order_,np.random.default_rng(17)); parts["WorkOrder"] = order_; at["WorkOrder"] = (0.,0.,0.)		# It is not always there, so it takes light from nothing else.
	openness([(m,at[n]) for n,m in parts.items()],[(-2.4,-3.62,2.4,36.,0.)],only=order_)
	if "--whole" not in sys.argv: import yard_thin; yard_thin.thin(parts,at,39900)
	ship(RUN/"yard.glb",[(n,[("Stuff",m,None)]) for n,m in parts.items()])
	for name in ["yard.glb"]+([] if "--mesh" in sys.argv else ["yard_sheet.png","yard_relief.png"]):
		if "--dry" in sys.argv: continue
		os.replace(RUN/name,OUT/name)


if __name__=="__main__": main()
