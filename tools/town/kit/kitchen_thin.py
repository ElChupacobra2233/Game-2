"""Takes points out where nobody will miss them.

One point after the other is moved on to its neighbour, always the one that
changes the shape least, over the whole kitchen at once. What a corner carries
(normal, place on the sheet, tint) comes along and is never mixed: where two
materials or two sides of a fold meet, both keep their own. The error is in
metres, times how near the player comes to the thing.
"""
import heapq
from math import sqrt
import numpy as np

NEAR = dict(Cup=4.5,CupTwo=2.6,Pad=8.,PadFace=9.,KeyExchange=3.4,KeyHouse=3.4,Pencil=3.,Tea=6.,Spill=9.,Table=1.6,Blanket=1.3,Stove=1.15,
    Shirt=1.5,WallPhone=1.35,Counter=.85,Room=.75,Icebox=.8,Hooks=.8,Lamp=.8,LightSwitch=1.2,Mat=1.)


def thin(s,want):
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
            W.append(np.c_[cols[1][wf],cols[4][wf]])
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
        for f in ru:
            if f in shared: continue
            t = [v if x==u else x for x in fv[f]]
            n = normal(P_[t[0]],P_[t[1]],P_[t[2]]); m = fn[f]
            if n[3]<1e-10 or n[0]*m[0]+n[1]*m[1]+n[2]*m[2]<.55: return None
            # Splinters light badly.
            a,b,c = (P_[x] for x in t)
            e = max((a[0]-b[0])**2+(a[1]-b[1])**2+(a[2]-b[2])**2,(b[0]-c[0])**2+(b[1]-c[1])**2+(b[2]-c[2])**2,(c[0]-a[0])**2+(c[1]-a[1])**2+(c[2]-a[2])**2)
            if n[3]<.02*e: worst = worst+.00006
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
