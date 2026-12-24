"""Boards, sheets of tin and links for yard.py, on the Mesh of lot_kit.py."""
import sys
from pathlib import Path
import numpy as np
sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"storm"))
from lot_kit import Mesh,unit,mix,smooth,turn,upright

V = lambda *a: np.array(a,float)
UP = V(0,1,0)


def fold(t): return 1.-np.abs(np.mod(t,2.)-1.)


class Yard(Mesh):
	"""Adds: every point keeps a tint of its own, see wash()."""

	def board(self,a,b,out,wide,thick,name,row=(0.,1.),u=0.,segs=1,bow=0.,side=0.,twist=0.,cup=0.,soft=2,shape=None,
			caps=(True,True),chop=(0.,0.),back=None,back_face=True,ease=.004,tone=None):
		"""Sawn stock from a to b with its face to out. Row is the part of the
		patch's height it is cut from, u where along the patch it begins, in
		metres. Bow bends it out of its face, side within it, cup hollows it.
		Shape is a list of (share of the length, share of the width). Soft
		says how many of its long edges are broken: none, two of the face or
		all four. Chop skews its two ends."""
		a,b = np.asarray(a,float),np.asarray(b,float)
		L = np.linalg.norm(b-a); x = (b-a)/L
		z = unit(np.asarray(out,float)-x*(np.asarray(out,float)@x)); y = np.cross(z,x)
		PW,PH = self.sheet.metres[name]
		k = set(np.linspace(0.,1.,segs+1))
		if shape: k |= {s for s,_ in shape}
		for n in range(int(np.floor(u/PW))+1,int(np.ceil((u+L)/PW))): k.add((n*PW-u)/L)
		k = np.array(sorted(k)); k = k[np.r_[True,np.diff(k)>1e-4]]
		n = len(k)
		w = wide*.5*(np.ones(n) if not shape else np.interp(k,[s for s,_ in shape],[f for _,f in shape]))
		t = thick*.5; c = min(ease,t*.7)
		# Its outline, once round: place across, place outward, normal, v.
		v0,v1 = row
		vs = lambda q: v0+(v1-v0)*np.clip(q,0.,1.)
		e = thick/PH
		faces = []
		f = c if soft else 0.; g = c if soft>2 else 0.
		faces.append(((-1,f,t),(1,-f,t),(0,1),(.02+.05*bool(soft),.98-.05*bool(soft))))
		faces.append(((1,0,t-f),(1,0,-t+g),(1,0),(.995,.995-min(.94,e/(v1-v0)))))
		if back_face: faces.append(((1,-g,-t),(-1,g,-t),(0,-1),(.90,.10)))
		faces.append(((-1,0,-t+g),(-1,0,t-f),(-1,0),(.005+min(.94,e/(v1-v0)),.005)))
		P,N,U,F = [],[],[],[]
		uu = fold((u+k*L)/PW)
		mid = a+k[:,None]*L*x+(bow*4.*k*(1.-k))[:,None]*z+(side*4.*k*(1.-k))[:,None]*y
		ang = twist*(k-.5)
		yy = np.cos(ang)[:,None]*y+np.sin(ang)[:,None]*z; zz = -np.sin(ang)[:,None]*y+np.cos(ang)[:,None]*z
		count = 0
		for p0,p1,nn,(q0,q1) in faces:
			across = [0.,1.] if not cup or nn[0]!=0 else [0.,.5,1.]
			for s in across:
				sy = (p0[0]*w+p0[1])*(1.-s)+(p1[0]*w+p1[1])*s; sz = p0[2]*(1.-s)+p1[2]*s
				if cup: sz = sz-cup*(1.-(sy/np.maximum(w,1e-6))**2)
				skew = np.where(k<1e-6,chop[0],np.where(k>1.-1e-6,chop[1],0.))*sy
				P.append(mid+yy*np.reshape(sy,(-1,1))+zz*np.reshape(sz*np.ones(n),(-1,1))+x*np.reshape(skew,(-1,1)))
				N.append(yy*nn[0]+zz*nn[1]); U.append(np.stack([uu,np.full(n,vs(q0+(q1-q0)*s))],-1))
			m = len(across)
			for j in range(m-1): F.append((count+j,count+j+1))
			count += m
		if soft: F += [(self._edge(faces,cup,0,1),self._edge(faces,cup,1,0)),(self._edge(faces,cup,len(faces)-1,1),self._edge(faces,cup,0,0))]
		if soft>2 and back_face: F += [(self._edge(faces,cup,1,1),self._edge(faces,cup,2,0)),(self._edge(faces,cup,2,1),self._edge(faces,cup,3,0))]
		P,N,U = np.stack(P,1),np.stack(N,1),np.stack(U,1)
		m = P.shape[1]
		quads = []
		for i in range(n-1):
			for p,q in F:
				A,B,C,D = i*m+p,(i+1)*m+p,(i+1)*m+q,i*m+q
				quads += [(A,B,C),(A,C,D)]
		uv = self.sheet.at(name,U[...,0].ravel(),U[...,1].ravel())
		old = self.tone
		if tone is not None: self.tone = tone
		self.put(P.reshape(-1,3),N.reshape(-1,3),np.broadcast_to(x,P.shape).reshape(-1,3),uv,quads)
		ew,eh = self.sheet.metres["end"]
		for i,on,sign in ((0,caps[0],-1.),(n-1,caps[1],1.)):
			if not on: continue
			q = P[i]; rel = (q-q.mean(0)); s,h = rel@y,rel@z
			o = np.random.default_rng(int(abs(q.sum())*1e4)%99991).uniform(.35,.65,2)
			uvq = self.sheet.at("end",np.clip(o[0]+s/ew*.8,.02,.98),np.clip(o[1]+h/eh*.8,.02,.98))
			fan = [(0,j,j+1) for j in range(1,m-1)]
			self.put(q,np.broadcast_to(x*sign,q.shape),np.broadcast_to(y,q.shape),uvq,fan)
		self.tone = old

	@staticmethod
	def _edge(faces,cup,which,end):
		"""Number of the first or last point of a face in the ring."""
		at = 0
		for j,(_,_,nn,_) in enumerate(faces):
			m = 3 if cup and nn[0]==0 else 2
			if j==which: return at+(m-1)*end
			at += m

	def block(self,lo,hi,place,ease=.004,skip=()):
		"""A box with broken edges. Place gives the sheet for points and a normal."""
		lo,hi = np.minimum(lo,hi).astype(float),np.maximum(lo,hi).astype(float)
		mid,half = (lo+hi)*.5,(hi-lo)*.5
		c = min(ease,half.min()*.7)
		P,N,F = [],[],[]
		at = {}
		for ax in range(3):
			o = [i for i in range(3) if i!=ax]
			for s in (-1,1):
				for i in (-1,1):
					for j in (-1,1):
						q = np.zeros(3); q[ax] = s*half[ax]; q[o[0]] = i*(half[o[0]]-c); q[o[1]] = j*(half[o[1]]-c)
						at[ax,s,i,j] = len(P); P.append(q); n = np.zeros(3); n[ax] = s; N.append(n)
		def quad(*q): F.extend([(q[0],q[1],q[2]),(q[0],q[2],q[3])])
		for ax in range(3):
			for s in (-1,1):
				if (ax,s) not in skip: quad(*(at[ax,s,i,j] for i,j in ((-1,-1),(1,-1),(1,1),(-1,1))))
		for i in (-1,1):
			for j in (-1,1):
				quad(at[0,i,j,-1],at[0,i,j,1],at[1,j,i,1],at[1,j,i,-1])
				quad(at[0,i,-1,j],at[0,i,1,j],at[2,j,i,1],at[2,j,i,-1])
				quad(at[1,i,-1,j],at[1,i,1,j],at[2,j,1,i],at[2,j,-1,i])
				for m in (-1,1): F.append((at[0,i,j,m],at[1,j,i,m],at[2,m,i,j]))
		P,N = np.array(P)+mid,np.array(N)
		uv,t = place(P,N)
		self.put(P,N,t,uv,F)

	def tin(self,at,down,across,long,wide,waves=9,amp=.009,rows=5,sag=None,name="tin",under="zinc",flip=False,pts=4,u=(0.,1.),lip=False):
		"""A corrugated sheet from its upper left corner. Sag moves its points."""
		at,down,across = (np.asarray(v,float) for v in (at,down,across))
		n = unit(np.cross(across,down)); n = n*np.sign(n[1])
		s = np.linspace(0.,1.,waves*pts+1); r = np.linspace(0.,1.,rows+1)
		S,R = np.meshgrid(s,r)
		h = amp*np.cos(S*waves*2*np.pi)
		p = at+R[...,None]*long*down+S[...,None]*wide*across+h[...,None]*n
		if sag is not None: p = sag(p)
		q = self._normals(p); q = q*np.sign((q@n))[...,None]
		uv = self.sheet.at(name,mix(u[0],u[1],R),np.clip(1.-S if flip else S,.004,.996))
		t = np.broadcast_to(down,p.shape)
		self._quads(p,q,t,uv)
		W,H = self.sheet.metres[under]
		uv = self.sheet.at(under,fold(R*long/W+.13),fold(S*wide/H*.97+.31))
		self._quads(p-q*.0005,-q,t,uv)
		if lip:
			e = np.stack([p[-1],p[-1]-q[-1]*.0014]); self._quads(e,np.broadcast_to(down,e.shape),np.broadcast_to(across,e.shape),self.sheet.at("zinc",np.broadcast_to(fold(s*3.),(2,len(s))),np.array([[.5],[.52]])*np.ones(len(s))))

	def link(self,at,along,flat,long,wide,wire,name="iron",n=8,sides=5):
		"""One link of a chain."""
		x = unit(np.asarray(along,float)); y = unit(np.cross(np.asarray(flat,float),x))
		a = np.linspace(0.,2*np.pi,n,endpoint=False)
		s = (long-wide)*.5
		q = np.asarray(at,float)+(np.cos(a)*wide*.5+np.sign(np.round(np.cos(a),6))*s)[:,None]*x+(np.sin(a)*wide*.5)[:,None]*y
		along_ = unit(np.roll(q,-1,0)-np.roll(q,1,0)); z = np.cross(x,y); r = np.cross(along_,z)
		b = np.linspace(0.,2*np.pi,sides+1)
		q,r,along_ = (np.vstack([v,v[:1]]) for v in (q,r,along_))
		nrm = np.cos(b)[None,:,None]*r[:,None]+np.sin(b)[None,:,None]*z
		p = q[:,None]+nrm*wire
		uv = self.sheet.at(name,np.repeat((np.arange(n+1)/n*.2+.3)[:,None],sides+1,1),np.repeat((b/6.3*.1+.4)[None],n+1,0))
		self._quads(p,nrm,np.repeat(along_[:,None],sides+1,1),uv)

	def strap(self,line,wide,face,name="dead",u=(0.,1.),v=(.05,.95),off=.0003):
		"""A leaf or a strand: a ribbon with two sides. Wide may vary along it."""
		q = np.asarray(line,float); w = np.broadcast_to(np.asarray(wide,float),(len(q),))
		x = unit(np.gradient(q,axis=0)); y = unit(np.cross(np.asarray(face,float),x)); n = np.cross(x,y)
		k = np.linspace(u[0],u[1],len(q))
		p = np.stack([q-y*w[:,None]*.5,q+y*w[:,None]*.5],1)
		uv = self.sheet.at(name,np.repeat(k[:,None],2,1),np.array(v)[None]*np.ones((len(q),1)))
		for s in (1.,-1.): self._quads(p+s*off*n[:,None],np.repeat(s*n[:,None],2,1),np.repeat(x[:,None],2,1),uv)

	def nail(self,at,way,r=.0042,rise=.0016):
		"""A round head."""
		w = unit(np.asarray(way,float)); f = V(0,1,0) if abs(w[1])<.8 else V(1,0,0)
		x = unit(np.cross(f,w)); y = np.cross(w,x)
		a = np.arange(6)*np.pi/3
		rim = np.asarray(at,float)+(np.cos(a)[:,None]*x+np.sin(a)[:,None]*y)*r
		p = np.vstack([rim,at+w*rise]); n = np.vstack([unit((rim-at)*.8+w*r),w])
		uv = self.sheet.at("iron",.3+.02*np.r_[np.cos(a),0.],.5+.03*np.r_[np.sin(a),0.])
		self.put(p,n,np.broadcast_to(x,p.shape),uv,[(6,i,(i+1)%6) for i in range(6)])

	def wash(self,f):
		"""Change the tint of every point by a function of its place."""
		for p,c in zip(self.cols[0],self.cols[4]): c[:,:3] = np.clip(c[:,:3]*np.reshape(f(p),(-1,1)),0.,1.)


def openness(parts,floors,rays=64,reach=2.6,seed=3,only=None):
	"""What each point sees of the open air, 0 to 1, as the alpha of its tint.
	Parts are a mesh and where it stands. Things that move stand shut."""
	from embreex import rtcore_scene
	from embreex.mesh_construction import TriangleMesh
	scene = rtcore_scene.EmbreeScene()
	held = []
	for mesh,at in parts:
		(p,n,*_),f = mesh.arrays(); p = p+np.asarray(at,float); held.append((p,n))
		TriangleMesh(scene,p.astype(np.float32),f.astype(np.int32))
	for x0,z0,x1,z1,y in floors:
		TriangleMesh(scene,np.array([[x0,y,z0],[x1,y,z0],[x1,y,z1],[x0,y,z1]],np.float32),np.array([[0,1,2],[0,2,3]],np.int32))
	rng = np.random.default_rng(seed)
	for (mesh,_),(p,n) in zip(parts,held):
		if only is not None and mesh is not only: continue
		# Corners often lie buried under the next board, so each is looked at
		# from a place a third of the way into its faces.
		_,f = mesh.arrays()
		q = (p[f]*.70+p[f].mean(1,keepdims=True)*.30).reshape(-1,3); m = n[f].reshape(-1,3); own = f.reshape(-1); total = np.zeros(len(q))
		for _ in range(rays):
			d = unit(m+unit(rng.normal(size=m.shape))*.999)
			far = scene.run((q+m*.003+d*.0015).astype(np.float32),d.astype(np.float32),query="DISTANCE")
			total += np.clip(far/reach,0.,1.)**.7*mix(.45,1.,smooth(-.35,.25,d[:,1]))
		key = np.c_[np.round(p*2e3),np.round(n*40)].astype(np.int64)
		_,back = np.unique(key,axis=0,return_inverse=True); own = back.reshape(-1)[own]
		light = (np.bincount(own,total,back.max()+1)/np.maximum(1,np.bincount(own,minlength=back.max()+1))/rays)[back.reshape(-1)]; at = 0
		light = np.clip(light,.02,1.)
		for c in mesh.cols[4]:
			c[:,3] = light[at:at+len(c)]; at += len(c)
