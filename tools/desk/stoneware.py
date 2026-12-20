"""Hand painted fruit crate motif on the warm county mug."""
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter
from scipy.interpolate import CubicSpline
from model import *

def ceramic():
    rng=np.random.default_rng(742)
    w,h=1024,400
    def texture(sigma):
        n=gaussian_filter(rng.normal(size=(h,w)),sigma,mode="wrap")
        return n/n.std()
    y,x=np.mgrid[:h,:w]
    fine=texture(.28)
    grain=texture(.78)
    spots=texture(1.72)
    stain=texture(4.7)
    pool=texture(17.6)
    dark=np.clip(3.3*grain+2.5*stain+3.9*pool+fine*3.9+.7*spots,-35.,35.)
    flecks=np.maximum(0.,.24*fine+spots+.26*grain+.3*stain-1.58)
    rim=np.clip(1.-(y-8.+3.5*stain+2.33*spots)/5.,0.,1.)
    oxide=np.minimum(1.,flecks*.88+rim)
    base=np.array([219.,197.,158.])[None,None,:]+dark[:,:,None]
    im=Image.new('RGBA',(w*2,h*2))
    pen=ImageDraw.Draw(im)
    def curve(points,tint,width=0):
        points=np.array(points,dtype=float)
        points=(points-[100.,100.])*1.02+[512.,193.]
        spine=CubicSpline(np.arange(len(points)),points,axis=0,bc_type='natural')
        poly=[tuple(pt) for pt in spine(np.linspace(0.,len(points)-1,74))*2]
        if width: pen.line(poly,tint,width=int(width*2),joint='curve')
        else: pen.polygon(poly,tint)
    ink='#412e23'
    curve([(66,114),(82,78),(104,41),(123,19)],ink,6)
    curve([(135,119),(128,82),(115,54),(107,39)],ink,5)
    curve([(51,18),(77,19),(115,35),(93,43),(71,37),(51,18)],'#3f4325')
    curve([(163,46),(151,26),(132,24),(110,35),(135,47),(163,46)],'#3f4325')
    curve([(71,27),(92,30),(106,37)],'#aa8455',2)
    curve([(114,36),(131,34),(146,38)],'#aa8455',2)
    for side in [1,-1]:
        shift=4 if side>0 else -7
        def cherry(nodes,color,size=0):
            curve([(100.+side*(a+34.),b+121.+shift) for a,b in nodes],color,size)
        cherry([(0,-30),(-17,-37),(-34,-27),(-34,-1),(-20,27),(.0,38),(26,28),(37,5),(37,-19),(23,-34),(11,-33),(0,-30)],'#6f2819')
        cherry([(-27,-21),(-18,-29),(-3,-26),(22,-22),(27,2),(16,26),(-4,33),(-22,15),(-27,-21)],'#8b3b26')
        cherry([(-23,-24),(-10,-19),(6,-21),(13,-28)],ink,3)
        cherry([(1,-29),(-7,-36),(-9,-49)],ink,4)
        cherry([(28,-13),(21,-17),(11,-12),(1,2),(7,0),(24,-8),(28,-13)],'#d2b083')
        cherry([(-24,-16),(-27,1),(-16,17),(-2,28)],ink,4)
    logo=np.array(im.resize((w,h),Image.Resampling.LANCZOS))/255.
    alpha=logo[:,:,3:4]*np.clip(.94+.12*grain+.14*stain+.045*pool,.15,1.)[:,:,None]
    body=base*(1.-alpha)+(logo[:,:,:3]*255.+dark[:,:,None])*alpha
    pigments=np.array([96.,52.,25.])[None,None,:]+(dark*1.1+stain*10.)[:,:,None]
    body=body*(1.-oxide[:,:,None])+pigments*oxide[:,:,None]
    body=np.dstack([body,np.clip(60.+fine*16.+stain*8.+42.*oxide,0.,255.)])
    Image.fromarray(np.clip(body,0.,255.).astype('uint8')).save(OUT/'cherries.png')

def make_shell():
    profile=[(.035,0),(.043,.001),(.046,.004),(.0467,.01),(.047,.028),(.048,.105),
        (.0488,.110),(.0486,.1125),(.0477,.1145),(.0463,.115),(.0447,.1145),
        (.0437,.1135),(.0433,.111),(.043,.021),(.041,.017),(.038,.015),(.0001,.014)]
    a=np.linspace(-pi,pi,81)
    r,y=np.asarray(profile)[:,None,:].transpose(2,0,1)
    xyz=np.stack((r*np.sin(a),y+0*a,r*np.cos(a)),axis=2)
    n=unit(np.cross(np.stack((np.cos(a),0*a,-np.sin(a)),axis=-1),np.gradient(xyz,axis=0)))
    uv=np.stack((a/(2.*pi)+.5+0*y,1.-y/.115+0*a),axis=2)
    surface(xyz,n,joins(len(profile),len(a),False)[:,::-1],('ffffff','Ceramic'),uv)
    # Hand-rolled D handle with flared joints blended into the bowl.
    controls=[(.044,.087),(.057,.091),(.075,.089),(.083,.072),(.082,.042),(.074,.028),(.061,.025),(.044,.028)]
    path=CubicSpline(np.arange(len(controls)),controls,axis=0)
    t=np.linspace(0.,len(controls)-1.,48)
    p=path(t)
    points=np.c_[p,t*0]
    rope(points,.0077,('d5bd92','Gloss'),16)

if __name__=='__main__':
    ceramic()
