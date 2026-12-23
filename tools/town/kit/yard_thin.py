"""Brings the yard down to what the player can tell from the whole.

First go the faces that nobody can ever see from where she can stand, and
that keep no light of the truck from anything. Then points are taken out
over all nodes at once, by how near she comes to each board.
"""
from math import sqrt
from types import SimpleNamespace
import heapq
import numpy as np
from scipy.spatial import cKDTree

SLIDE = .00030

LOOSE = ("Gate","Door","PotOne","PotTwo","PotThree","PotFour","PotFive","WorkOrder")		# These turn, or are not always there.
WHOLE = LOOSE+("Mailbox",)
MATTERS = dict(WorkOrder=5.,PotThree=2.4,Gate=1.7,Mailbox=1.7,PotTwo=1.3,PotFour=1.3,PotOne=1.2,PotFive=1.2,Door=1.7,Fence=1.1,LaneFence=.6,House=.8)


def eyes(rng):
	"""Where her eye can be, and the one good head lamp."""
	out = []
	def some(n,x0,x1,z0,z1,y): p = rng.random((n,3)); out.append(np.c_[x0+(x1-x0)*p[:,0],np.full(n,y)+(p[:,1]-.5)*.06,z0+(z1-z0)*p[:,2]])
	some(170,-2.15,2.15,-3.4,6.,1.51); some(150,-2.15,2.15,6.,35.,1.51); some(60,.6,2.1,28.2,30.6,1.51); some(170,-7.2,-2.6,-3.35,3.35,1.51)
	some(170,-8.12,-6.85,-1.95,1.95,1.87); some(80,-.75,1.35,-6.85,-5.5,.58); some(120,-12.4,-8.65,-1.45,1.45,1.91)
	some(40,-6.6,-5.8,.4,1.5,1.70)
	t = rng.random(60); out.append(np.c_[rng.uniform(-.1,.7,60),1.51-.93*t,-3.55-1.85*t])
	out.append(np.array([-.4,1.,31.])+rng.normal(size=(24,3))*[.09,.09,.02])
	return np.vstack(out)


def walls():
	"""The kitchen's own, with its holes, and the ground."""
	q = []
	def rect(axis,at,a0,a1,b0,b1,holes=()):
		A = sorted({a0,a1,*[v for h in holes for v in h[:2]]}); B = sorted({b0,b1,*[v for h in holes for v in h[2:]]})
		for a,c in zip(A[:-1],A[1:]):
			for b,d in zip(B[:-1],B[1:]):
				if any(h[0]<(a+c)/2<h[1] and h[2]<(b+d)/2<h[3] for h in holes): continue
				if axis==0: q.append([[at,b,a],[at,b,c],[at,d,c],[at,d,a]])
				elif axis==2: q.append([[a,b,at],[c,b,at],[c,d,at],[a,d,at]])
				else: q.append([[a,at,b],[c,at,b],[c,at,d],[a,at,d]])
	rect(0,-8.47,-1.7,1.7,.4,2.86,[(-1.,-.1,1.36,2.46),(.5,1.4,.4,2.46)]); rect(0,-12.66,-1.7,1.7,.4,2.86); rect(2,-1.71,-12.65,-8.46,.4,2.86); rect(2,1.71,-12.65,-8.46,.4,2.86,[(-11.4,-10.5,1.40,2.37)])
	rect(1,2.87,-12.65,-8.46,-1.7,1.7); rect(1,.39,-12.65,-8.46,-1.7,1.7); rect(1,-.02,-13.,-2.4,-3.6,3.6); rect(1,-.02,-2.4,2.4,-3.6,36.)
	p = np.array(q,np.float32).reshape(-1,3); n = np.arange(len(q))[:,None]*4
	return p,np.vstack([n+[0,1,2],n+[0,2,3]]).astype(np.int32)


def unseen(parts,at,look,rng):
	from embreex import rtcore_scene
	from embreex.mesh_construction import TriangleMesh
	scene = rtcore_scene.EmbreeScene(); TriangleMesh(scene,*walls())
	flat = {}
	for name,m in parts.items():
		if name in LOOSE: continue
		p,f = np.vstack(m.cols[0])+np.asarray(at[name],float),np.vstack(m.faces); flat[name] = (p,f); TriangleMesh(scene,p.astype(np.float32),f.astype(np.int32))
	gone = 0
	for name,(p,f) in flat.items():
		t = p[f]; n = np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); n /= np.maximum(1e-12,np.linalg.norm(n,axis=1,keepdims=True)); seen = np.zeros(len(f),bool)
		spots = [(1/3,1/3),(.86,.07),(.07,.86),(.07,.07),(.47,.47),(.47,.06),(.06,.47)]
		for e in look[rng.permutation(len(look))]:
			todo = np.flatnonzero(~seen&(((e-t[:,0])*n).sum(1)>0.))
			if not len(todo): continue
			for a,b in [spots[i] for i in rng.permutation(7)[:3]]:
				q = t[todo,0]*(1-a-b)+t[todo,1]*a+t[todo,2]*b+n[todo]*.0006; d = e-q; far = np.linalg.norm(d,axis=1)
				hit = scene.run(q.astype(np.float32),(d/far[:,None]).astype(np.float32),query="DISTANCE"); seen[todo[(hit>far-.01)|(hit<0.)]] = True
		# The gable shows only slivers between its claps and the porch roof: too narrow for chance to find.
		if name=="House": c = t.mean(1); seen |= (c[:,0]>-8.62)&(c[:,1]>2.75)&(n[:,0]>-.3)
		# What touches something seen stays, so that no edge shows a gap.
		_,v = np.unique(np.round(p*5e3).astype(np.int64),axis=0,return_inverse=True); v = v.reshape(-1); touched = np.zeros(v.max()+1,bool); touched[v[f[seen]]] = True
		side = lambda i,j: touched[v[f[:,i]]]&touched[v[f[:,j]]]
		keep = seen|(side(0,1)&side(1,2)); gone += int((~keep).sum()); k = 0
		for i,g in enumerate(parts[name].faces): parts[name].faces[i] = g[keep[k:k+len(g)]]; k += len(g)
	print("nobody sees",gone,"triangles")


def thin(parts,at,want):
	rng = np.random.default_rng(8); look = eyes(rng); unseen(parts,at,look,rng); tree = cKDTree(look[:-24])
	nodes,near = {},{}
	for name,m in parts.items():
		m.groups = {}; first = np.cumsum([0]+[len(c) for c in m.cols[0]]); ends = first[1:]
		owner = [int(np.searchsorted(ends,f[0,0],side="right")) if len(f) else -1 for f in m.faces]
		for f,i in zip(m.faces,owner):
			if i<0: continue
			p = m.cols[0][i]+np.asarray(at[name],float); d = tree.query(p)[0].min()
			step = 0 if name in WHOLE else int(np.round(np.log(max(d,.5))/np.log(1.35)))
			g = m.groups.setdefault(step,SimpleNamespace(cols=[[] for _ in range(7)],faces=[],count=0))
			for a,c in zip(g.cols,m.cols): a.append(np.asarray(c[i],float))
			g.faces.append(f-first[i]+g.count); g.count += len(p)
		for step,g in m.groups.items():
			key = name+"/%d"%step; nodes[key] = {"sheet":g}; near[key] = MATTERS.get(name,1.)*(1. if name in WHOLE else 1.2/1.35**step)
	collapse(SimpleNamespace(nodes=nodes),want,near)
	for m in parts.values():
		cols,faces,k = [[] for _ in range(7)],[],0
		for g in m.groups.values():
			for a,c in zip(cols,g.cols): a.extend(c)
			faces.extend(f+k for f in g.faces); k += g.count
		m.cols,m.faces,m.count = cols,faces,k; del m.groups


def collapse(s,want,NEAR):
	"""kitchen_thin.thin, which besides keeps the material where it lies: here
	a long board turns its patch back halfway, on a line the shape knows
	nothing of. SLIDE is what a texel of shift counts for, in metres."""
	V,W,F,owner,back = [],[],[],[],[]
	vert_of = []; near = []
	wedge_rows = []
	nv = nw = 0
	for name,parts in s.nodes.items():
		for kind,m in parts.items():
			cols = [np.vstack(c) for c in m.cols]; f = np.vstack(m.faces)
			p = cols[0]
			_,first,vid = np.unique(np.round(p*2e5).astype(np.int64),axis=0,return_index=True,return_inverse=True); vid = vid.reshape(-1)
			row = np.c_[vid,np.round(cols[1]*150),np.round(cols[3]*8192),np.round(cols[4]*200),np.round(cols[5]*[25,50])].astype(np.int64)
			_,wf,wid = np.unique(row,axis=0,return_index=True,return_inverse=True); wid = wid.reshape(-1)
			V.append(p[first]); vert_of.append(vid[wf]+nv)
			near.append(np.full(len(first),NEAR.get(name,1.)*(1.8 if kind=="glass" else 1.)))
			back.append((m,[c[wf] for c in cols],nw))
			W.append(np.c_[cols[1][wf],cols[4][wf],cols[3][wf]*2048.])
			g = wid[f]
			F.append(g+nw); owner.append(np.full(len(f),len(back)-1))
			nv += len(first); nw += len(wf)
	P = np.vstack(V); vo = np.concatenate(vert_of); Wd = np.vstack(W); F = np.vstack(F); owner = np.concatenate(owner); near = np.concatenate(near)
	T = vo[F]
	good = (T[:,0]!=T[:,1])&(T[:,1]!=T[:,2])&(T[:,0]!=T[:,2])
	F,T,owner = F[good],T[good],owner[good]
	start = len(F)
	P_ = [tuple(q) for q in P.tolist()]; w_ = [tuple(q) for q in Wd.tolist()]
	fw = [list(q) for q in F.tolist()]; fv = [list(q) for q in T.tolist()]
	alive = [True]*len(fw); gone = [False]*len(P_)
	ring = [set() for _ in P_]
	for i,t in enumerate(fv):
		for v in t: ring[v].add(i)
	def normal(a,b,c):
		ux,uy,uz = b[0]-a[0],b[1]-a[1],b[2]-a[2]; vx,vy,vz = c[0]-a[0],c[1]-a[1],c[2]-a[2]
		x,y,z = uy*vz-uz*vy,uz*vx-ux*vz,ux*vy-uy*vx
		l = sqrt(x*x+y*y+z*z)
		return (x/l,y/l,z/l,l) if l>1e-14 else (0.,0.,0.,0.)
	fn = [normal(*(P_[v] for v in t)) for t in fv]
	err = [0.]*len(P_); stamp = [0]*len(P_)

	def try_(u,v):
		"""What it costs to move u on to v, or None. And what each corner becomes."""
		ru = ring[u]
		shared = [f for f in ru if v in fv[f]]
		if not shared or len(shared)>2: return None
		swap = {}
		for f in shared:
			t = fv[f]; swap[fw[f][t.index(u)]] = fw[f][t.index(v)]
		pu,pv = P_[u],P_[v]
		dx,dy,dz = pv[0]-pu[0],pv[1]-pu[1],pv[2]-pu[2]
		long = sqrt(dx*dx+dy*dy+dz*dz)
		worst = 0.
		count = {}
		for f in ru:
			t = fv[f]
			w = fw[f][t.index(u)]
			if w not in swap: return None
			n = fn[f]
			d = abs(n[0]*dx+n[1]*dy+n[2]*dz)
			if d>worst: worst = d
			for x in t:
				if x!=u: count[x] = count.get(x,0)+1
		# On an open edge it may only slide along that edge.
		rim = [x for x,c in count.items() if c==1]
		if rim:
			if v not in rim or len(rim)>2: return None
			o = [x for x in rim if x!=v]
			if o:
				q = P_[o[0]]; ex,ey,ez = pv[0]-q[0],pv[1]-q[1],pv[2]-q[2]; l = sqrt(ex*ex+ey*ey+ez*ez)
				if l<1e-9: return None
				cx,cy,cz = (pu[1]-q[1])*ez-(pu[2]-q[2])*ey,(pu[2]-q[2])*ex-(pu[0]-q[0])*ez,(pu[0]-q[0])*ey-(pu[1]-q[1])*ex
				worst = max(worst,sqrt(cx*cx+cy*cy+cz*cz)/l*1.5)
		elif len(shared)<2: return None
		# The two may share no other neighbours, or the skin would fold on itself.
		nv_ = set(x for f in ring[v] for x in fv[f])
		if len([x for x in count if x in nv_ and x!=v])>len(shared): return None
		# Two materials along a seam: it stays where it was.
		if len(swap)>1 or len(set(fw[f][fv[f].index(u)] for f in ru))>1:
			others = [x for x in count if x!=v]
			best = 1e9
			for x in others:
				wx = {fw[f][fv[f].index(u)] for f in ru if x in fv[f]}
				if len(wx)<2 and x not in rim: continue
				q = P_[x]; ex,ey,ez = pv[0]-q[0],pv[1]-q[1],pv[2]-q[2]; l = sqrt(ex*ex+ey*ey+ez*ez)+1e-12
				cx,cy,cz = (pu[1]-q[1])*ez-(pu[2]-q[2])*ey,(pu[2]-q[2])*ex-(pu[0]-q[0])*ez,(pu[0]-q[0])*ey-(pu[1]-q[1])*ex
				best = min(best,sqrt(cx*cx+cy*cy+cz*cz)/l)
			if best<1e9: worst = max(worst,best)
		reach = 0.
		for x in count:
			q = P_[x]; l = sqrt((q[0]-pu[0])**2+(q[1]-pu[1])**2+(q[2]-pu[2])**2)
			if l>reach: reach = l
		for a,b in swap.items():
			A,B = w_[a],w_[b]
			dn = sqrt((A[0]-B[0])**2+(A[1]-B[1])**2+(A[2]-B[2])**2)
			dt = abs(A[3]-B[3])+abs(A[4]-B[4])+abs(A[5]-B[5])+abs(A[6]-B[6])
			worst = max(worst,reach*.13*dn*dn+long*.012*dt)
		lies = {}
		for f in ru:
			if f in shared: continue
			t = [v if x==u else x for x in fv[f]]
			n = normal(P_[t[0]],P_[t[1]],P_[t[2]]); m = fn[f]
			if n[3]<1e-10 or n[0]*m[0]+n[1]*m[1]+n[2]*m[2]<.55: return None
			a,b,c = (P_[x] for x in t)
			# Where the point would lie in this face, and what would be there.
			m0,m1,m2 = n[0]/n[3],n[1]/n[3],n[2]/n[3]; g = []
			for q,o in ((b,c),(c,a),(a,b)):
				x0,y0,z0 = q[0]-pu[0],q[1]-pu[1],q[2]-pu[2]; x1,y1,z1 = o[0]-pu[0],o[1]-pu[1],o[2]-pu[2]
				g.append((y0*z1-z0*y1)*m0+(z0*x1-x0*z1)*m1+(x0*y1-y0*x1)*m2)
			old = fw[f][fv[f].index(u)]; W3 = [w_[swap[x]] if x==old else w_[x] for x in fw[f]]
			slip = sqrt((g[0]*W3[0][7]+g[1]*W3[1][7]+g[2]*W3[2][7]-w_[old][7])**2+(g[0]*W3[0][8]+g[1]*W3[1][8]+g[2]*W3[2][8]-w_[old][8])**2)
			inside = min(g)
			if old not in lies or inside>lies[old][0]: lies[old] = (inside,slip)
			# Splinters light badly.
			e = max((a[0]-b[0])**2+(a[1]-b[1])**2+(a[2]-b[2])**2,(b[0]-c[0])**2+(b[1]-c[1])**2+(b[2]-c[2])**2,(c[0]-a[0])**2+(c[1]-a[1])**2+(c[2]-a[2])**2)
			if n[3]<.02*e: worst = worst+.00006
		for _,slip in lies.values(): worst = max(worst,slip*SLIDE)
		return max(worst,err[u]*.6)*near[u],shared,swap

	heap = []
	def offer(u):
		stamp[u] += 1
		best = None
		for v in set(x for f in ring[u] for x in fv[f] if x!=u):
			r = try_(u,v)
			if r is not None and (best is None or r[0]<best[0]): best = (r[0],v)
		if best is not None: heapq.heappush(heap,(best[0],u,best[1],stamp[u]))
	for u in range(len(P_)):
		if ring[u]: offer(u)
	left = start; last = 0.
	while heap and left>want:
		cost,u,v,st = heapq.heappop(heap)
		if gone[u] or stamp[u]!=st: continue
		r = try_(u,v)
		if r is None: offer(u); continue
		if r[0]>cost*1.05+1e-9: heapq.heappush(heap,(r[0],u,v,st)); continue
		_,shared,swap = r
		last = cost
		for f in shared:
			alive[f] = False; left -= 1
			for x in fv[f]: ring[x].discard(f)
		for f in list(ring[u]):
			i = fv[f].index(u)
			fv[f][i] = v; fw[f][i] = swap[fw[f][i]]
			fn[f] = normal(*(P_[x] for x in fv[f]))
			ring[v].add(f)
		ring[u] = set(); gone[u] = True
		err[v] = max(err[v],cost/near[u])
		for x in set(x for f in ring[v] for x in fv[f]): offer(x)
	print("thinned from",start,"to",left,"triangles, the last point moved",round(last*1000,2),"mm")
	keep = np.array(alive); fw = np.array(fw)
	for k,(m,cols,first) in enumerate(back):
		f = fw[keep&(owner==k)]-first
		used = np.zeros(len(cols[0]),bool); used[f] = True
		rank = np.cumsum(used)-1
		cols[5] = cols[5]*[1.,0.]
		m.cols = [[c[used]] for c in cols]; m.faces = [rank[f]]; m.count = int(used.sum())
