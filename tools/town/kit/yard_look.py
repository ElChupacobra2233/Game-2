"""Pictures of yard.glb without the game: one ray for the eye, some for each
lamp, the same finish as game/town/kit/stuff.gdshaderinc has. Faces seen from
behind, which the game does not draw, come out magenta.

	yard_look.py name [w h samples]      out to build/town/kit/models/yard_<name>.png
	yard_look.py list
"""
from pathlib import Path
import json
import struct
import sys
import numpy as np
from PIL import Image
sys.dont_write_bytecode = True
from embreex import rtcore_scene
from embreex.mesh_construction import TriangleMesh

ROOT = Path(__file__).resolve().parents[3]
KIT = ROOT/"game"/"town"/"kit"
OUT = ROOT/"build"/"town"/"kit"/"models"
PLACES = dict(Gate=(-2.4,0,.45),Door=(-8.4,.40,1.40),PotOne=(-8.02,.36,-1.80),PotTwo=(-8.02,.36,-1.33),PotThree=(-8.02,.36,-.86),PotFour=(-8.02,.36,-.39),PotFive=(-8.02,.36,.08))
# Eye, what it looks at, width of view in degrees, lamps: head, torch, window, day.
VIEWS = dict(
	arrive=((-1.3,1.51,31.6),(.9,.95,27.),70,"ht"), lane=((-.6,1.51,22.),(-1.4,1.0,0.),62,"ht"), box=((.95,1.51,30.15),(1.85,1.1,29.),50,"ht"), boxclose=((1.55,1.40,29.62),(1.86,1.12,29.),46,"ht"),
	boxdoor=((1.05,1.42,28.85),(1.70,1.10,29.),44,"ht"),
	order=((.95,1.51,28.75),(1.64,.95,29.03),50,"ht"), orderfar=((-.2,1.51,28.6),(1.64,1.0,29.03),60,"ht"), fence=((-.7,1.51,3.6),(-2.4,.65,.4),66,"ht"), gate=((-1.45,1.51,1.05),(-2.4,.72,.85),66,"ht"), chain=((-1.75,1.35,.62),(-2.38,.80,.40),44,"ht"),
	path=((-2.9,1.51,.95),(-8.4,1.4,.4),78,"hw"), pathtorch=((-3.4,1.51,.9),(-8.4,1.4,.2),78,"htw"), porch=((-6.9,1.87,1.0),(-8.1,.75,-.9),74,"t"), pots=((-7.35,1.65,-.55),(-8.02,.42,-.9),60,"t"),
	third=((-7.55,1.15,-.80),(-8.02,.44,-.86),46,"t"), ring=((-7.60,1.10,-.80),(-8.02,.36,-.86),40,"t"), door=((-7.25,1.87,.95),(-8.4,1.45,.95),70,"t"), knob=((-7.85,1.62,.72),(-8.38,1.40,.58),44,"t"),
	inside=((-9.6,1.91,.95),(-8.4,1.35,.95),70,"t"), up=((-7.0,1.87,-.4),(-7.6,2.85,-1.7),76,"t"), gutter=((-6.0,1.51,-1.0),(-6.5,2.45,-2.1),50,"t"), steps=((-4.9,1.51,1.1),(-6.5,.2,.95),60,"t"),
	corner=((-5.2,1.51,3.2),(-9.6,2.2,1.6),74,"t"), roof=((-3.2,1.51,-2.6),(-8.4,3.0,-.4),64,"h"), south=((-7.0,1.51,3.3),(-11.,1.8,1.8),70,"t"),
	stairs=((.3,1.51,-2.75),(.3,-.55,-5.6),70,"t"), landing=((.3,.58,-5.75),(.55,-1.15,-7.5),76,"t"), below=((.3,.58,-5.75),(.55,-1.15,-7.5),76,"tb"), mooring=((-.05,.45,-6.05),(-.58,-.93,-6.80),46,"t"),
	river=((3.2,-.7,-9.6),(.3,-1.0,-6.6),50,"t"), wire=((-1.0,1.51,14.),(-2.4,.8,10.),60,"ht"),
	day=((-1.0,2.2,6.),(-8.,1.3,-.3),70,"d"), dayhouse=((-4.0,3.2,6.4),(-9.4,1.9,.2),60,"d"), daylanding=((2.9,1.9,-3.1),(.2,-.9,-6.2),64,"d"), daydoor=((-7.0,1.7,.95),(-8.4,1.4,.95),72,"d"), daypots=((-6.7,1.5,-.8),(-8.0,.45,-.86),66,"d"))


def load(shut=()):
	raw = (KIT/"yard.glb").read_bytes(); n = struct.unpack("<I",raw[12:16])[0]
	g = json.loads(raw[20:20+n]); blob = raw[28+n:]
	kind = {5126:"<f4",5123:"<u2",5125:"<u4",5122:"<i2",5120:"i1",5121:"u1"}; wide = dict(SCALAR=1,VEC2=2,VEC3=3,VEC4=4)
	def get(i):
		a = g["accessors"][i]; v = g["bufferViews"][a["bufferView"]]; t = np.dtype(kind[a["componentType"]]); k = wide[a["type"]]
		s = v.get("byteStride",t.itemsize*k); b = np.frombuffer(blob,np.uint8,s*a["count"],v["byteOffset"]).reshape(a["count"],s)[:,:t.itemsize*k]
		x = np.ascontiguousarray(b).view(t).reshape(a["count"],k)
		return x.astype(float)/np.iinfo(t).max if a.get("normalized") else x
	cols,faces,count = [[] for _ in range(5)],[],0
	for node in g["nodes"]:
		if node["name"] in shut: continue
		for pr in g["meshes"][node["mesh"]]["primitives"]:
			a = pr["attributes"]; p = get(a["POSITION"])+np.array(PLACES.get(node["name"],(0,0,0)))
			for c,v in zip(cols,(p,get(a["NORMAL"]),get(a["TANGENT"]),get(a["TEXCOORD_0"]),get(a["COLOR_0"]))): c.append(v)
			faces.append(get(pr["indices"]).reshape(-1,3).astype(int)+count); count += len(p)
	return [np.vstack(c) for c in cols],np.vstack(faces)


def linear(c): return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def unit(v): return v/np.maximum(1e-9,np.linalg.norm(v,axis=-1,keepdims=True))
def smooth(a,b,x): t = np.clip((x-a)/(b-a),0.,1.); return t*t*(3.-2.*t)
def fetch(im,uv):
	h,w = im.shape[:2]; x,y = uv[:,0]*w-.5,uv[:,1]*h-.5; i,j = np.floor(x).astype(int),np.floor(y).astype(int); a,b = (x-i)[:,None],(y-j)[:,None]
	g = lambda i,j: im[np.clip(j,0,h-1),np.clip(i,0,w-1)]
	return (g(i,j)*(1-a)+g(i+1,j)*a)*(1-b)+(g(i,j+1)*(1-a)+g(i+1,j+1)*a)*b


def draw(name,w=1280,h=720,spp=4):
	eye,to,fov,lamps = VIEWS[name]; eye,to = np.array(eye,float),np.array(to,float)
	(p,n,t,uv,c),faces = load(("PotThree",) if name=="ring" else ())
	base = [(np.array([[-9,0,-3.62],[2.4,0,-3.62],[2.4,0,36],[-9,0,36.]]),(.035,.030,.020),.5),(np.array([[-12.9,0,-6.],[-2.4,0,-6.],[-2.4,0,6],[-12.9,0,6.]]),(.032,.028,.018),.5),
		(np.array([[-30,-1.14,-60],[30,-1.14,-60],[30,-1.14,-3.6],[-30,-1.14,-3.6]]),(.012,.011,.008),.08)]
	from yard_thin import walls		# The kitchen, as plain walls.
	room = walls()[0].reshape(-1,4,3); base += [(r,(.12,.115,.095),.6) for r in room if r[:,1].min()>0.]
	if "b" in lamps: base[2][0][:,1] = -3.
	P,F,first = [p],[faces],len(faces); k = len(p)
	for q,_,_ in base: P.append(q); F.append(np.array([[0,1,2],[0,2,3]])+k); k += 4
	P,F = np.vstack(P),np.vstack(F)
	scene = rtcore_scene.EmbreeScene(); TriangleMesh(scene,P.astype(np.float32),F.astype(np.int32))
	coat = np.asarray(Image.open(KIT/"yard_sheet.png"),float)/255.; form = np.asarray(Image.open(KIT/"yard_relief.png"),float)/255.
	maps = [(coat,form)]
	while maps[-1][0].shape[0]>16:		# Smaller copies for the distance.
		half = lambda a: a.reshape(a.shape[0]//2,2,a.shape[1]//2,2,4).mean((1,3)); maps.append((half(maps[-1][0]),half(maps[-1][1])))
	z = unit(to-eye); x = unit(np.cross(z,[0,1,0])); y = np.cross(x,z); rng = np.random.default_rng(1); total = np.zeros((h*w,3)); size = np.tan(np.radians(fov/2))
	def cast(o,d,limit=None): return scene.run(o.astype(np.float32),d.astype(np.float32),query="DISTANCE")
	for _ in range(spp):
		j,i = np.mgrid[0:h,0:w]; u = ((i+rng.random(i.shape))/w*2-1)*size; v = -((j+rng.random(i.shape))/h*2-1)*size*h/w
		d = unit(z+u.reshape(-1,1)*x+v.reshape(-1,1)*y); o = np.broadcast_to(eye,d.shape)
		hit = {}; far = np.zeros(len(d)); todo = np.arange(len(d))
		for _ in range(6):			# Faces turned away are not drawn.
			got = scene.run((eye+d[todo]*far[todo][:,None]).astype(np.float32),d[todo].astype(np.float32),output=1)
			for key in ("primID","u","v"): hit.setdefault(key,np.zeros(len(d),got[key].dtype))[todo] = got[key]
			on = got["primID"]>=0; far[todo[on]] += got["tfar"][on]; g = F[np.maximum(got["primID"],0)]
			away = on&((np.cross(P[g[:,1]]-P[g[:,0]],P[g[:,2]]-P[g[:,0]])*d[todo]).sum(1)>0)&(got["primID"]<first)
			todo = todo[away]; far[todo] += 3e-5
			if not len(todo): break
		f = hit["primID"]; ok = f>=0
		out = np.zeros(d.shape)+np.array([.006,.008,.011])*(1.+np.clip(d[:,1:2],-.2,1.))*(8. if "d" in lamps else 1.)
		s = np.flatnonzero(ok); at = eye+d[s]*far[s][:,None]; f = f[s]
		wu,wv = hit["u"][s][:,None],hit["v"][s][:,None]; own = f<first
		N = np.tile([0.,1.,0.],(len(s),1)); alb = np.zeros((len(s),3)); rough = np.zeros(len(s)); metal = np.zeros(len(s)); open_ = np.ones(len(s))
		for q,(_,colour,r) in enumerate(base): m = (f>=first+2*q)&(f<first+2*q+2); alb[m] = colour; rough[m] = r
		g = faces[f[own]]; mixv = lambda a: a[g[:,0]]*(1-wu[own]-wv[own])+a[g[:,1]]*wu[own]+a[g[:,2]]*wv[own]
		e1,e2 = p[g[:,1]]-p[g[:,0]],p[g[:,2]]-p[g[:,0]]; G = np.cross(e1,e2); behind = (G*d[s][own]).sum(1)>0
		a2 = np.linalg.norm(G,axis=1); d1,d2 = uv[g[:,1]]-uv[g[:,0]],uv[g[:,2]]-uv[g[:,0]]; texel = np.sqrt(np.abs(d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0])/np.maximum(a2,1e-12))*2048
		lod = np.clip(np.round(np.log2(np.maximum(1.,texel*far[s][own]*2*size/w))),0,len(maps)-1).astype(int)
		UV = mixv(uv); C = np.zeros((len(g),4)); R = np.zeros((len(g),4))
		for l in np.unique(lod): m = lod==l; C[m] = fetch(maps[l][0],UV[m]); R[m] = fetch(maps[l][1],UV[m])
		V = mixv(c); T = mixv(t); nn = unit(mixv(n)); tt = unit(T[:,:3]); bb = np.cross(nn,tt)*np.sign(T[:,3:]); sl = R[:,:2]*2-1
		N[own] = unit(nn+(tt*sl[:,:1]+bb*sl[:,1:])*.9); metal[own] = R[:,3]; rough[own] = np.clip(C[:,3],.06,1.); open_[own] = V[:,3]*(.3+.7*R[:,2]); alb[own] = linear(C[:,:3])*linear(V[:,:3])
		mirror = .04*(1-metal[:,None])+alb*metal[:,None]; alb = alb*(1-metal[:,None]); eyeward = -d[s]
		if "d" in lamps: dome = np.array([.55,.6,.66])*(.6+.4*N[:,1:2])
		else: dome = np.array([.0050,.0066,.0090])*(.55+.45*N[:,1:2])
		L = alb*dome*open_[:,None]
		r = unit(2*(N*eyeward).sum(1,keepdims=True)*N-eyeward); edge = (1-np.clip((N*eyeward).sum(1,keepdims=True),0,1))**5
		fres = mirror+(np.maximum(1-rough[:,None],mirror)-mirror)*edge; L += fres*dome*open_[:,None]*smooth(-.3,.5,r[:,1:2])*1.2
		torch = eye+x*.18-y*.22; aim = unit(to-torch)
		for lamp in lamps:
			if lamp=="h": src,colour,size_ = np.array([-.4,1.,31.]),np.array([1.,.80,.52])*95.,.09
			elif lamp=="t": src,colour,size_ = torch,np.array([1.,.93,.80])*1.7,.02
			elif lamp=="w": src,colour,size_ = np.array([-9.35,1.55,-1.0]),np.array([.50,.70,1.])*.55,.15
			elif lamp=="b": src,colour,size_ = np.array([.6,-1.9,-7.2]),np.array([.75,.95,1.])*1.6,.3
			else: continue
			S = src+rng.normal(size=at.shape)*size_*.6; l = S-at; q = np.linalg.norm(l,axis=1,keepdims=True); l = l/q
			fall = colour/(q*q+.02)
			if lamp=="h": k = -l@unit(np.array([-.02,-.035,-1.])); fall = fall*(smooth(.90,.995,k)+.06*smooth(.4,.95,k))[:,None]
			if lamp=="t": k = -l@aim; fall = fall*(.25*smooth(.86,.93,k)+.75*smooth(.93,.995,k)+.012)[:,None]
			away = cast(at+N*.002+l*.003,l); clear = (away>q[:,0]-.02)|(away<0); nl = np.clip((N*l).sum(1,keepdims=True),0,1)*clear[:,None]
			H = unit(l+eyeward); nh = np.clip((N*H).sum(1,keepdims=True),0,1); a = np.minimum(1.,rough[:,None]**2+.04); D = a*a/(np.pi*(nh*nh*(a*a-1)+1)**2); kk = a/2; nv = np.clip((N*eyeward).sum(1,keepdims=True),.04,1)
			shape = np.minimum(D*.25/((nl*(1-kk)+kk)*(nv*(1-kk)+kk)),42.); fr = mirror+(1-mirror)*(1-np.clip((l*H).sum(1,keepdims=True),0,1))**5
			L += (alb/np.pi+fr*shape)*nl*fall
		i = np.flatnonzero(own)[behind]; L[i] = [1.,0.,1.]
		out[s] = L; total += np.minimum(out,4.)
	c_ = total/spp*(1.1 if "d" in lamps else 7.); c_ = c_*(1+c_/9.)/(1+c_); im = np.where(c_<=.0031308,c_*12.92,1.055*np.maximum(c_,1e-9)**(1/2.4)-.055)
	OUT.mkdir(parents=True,exist_ok=True); Image.fromarray((np.clip(im,0,1).reshape(h,w,3)*255).astype(np.uint8)).save(OUT/("yard_"+name+".png"))


if __name__=="__main__":
	if sys.argv[1]=="list": print(*VIEWS); sys.exit()
	more = [int(a) for a in sys.argv[2:]]
	for name in sys.argv[1].split(","): draw(name,*more)
