"""Hand painted fruit crate motif on the warm county mug."""
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter
from scipy.interpolate import CubicSpline
from model import *

WIDTH, HEIGHT = 1024, 768
OUTSIDE = 16
INSIDE = 440
HANDLE = 564
GRIP_LENGTH, GRIP_GIRTH = 576, 184
GLAZE = ('ffffff', 'Ceramic')


def tint(base, color, coverage):
    return base+(color-base)*coverage[...,None]


def enamel(w, h, seed):
    """The iron inclusions and uneven pooling belong to the same batch of clay."""
    rng = np.random.default_rng(seed)
    def variation(width):
        n = gaussian_filter(rng.normal(size=(h,w)), width, mode="wrap")
        return n/n.std()

    grit = variation(.48)
    fleck = variation(1.65)
    rise = variation(4.72)
    clouds = variation(15.2)
    depth = grit*2.4+fleck*2.1+rise*3.+clouds*3.3
    base = np.array([218.,191.,154.])+depth[...,None]
    oxide = np.array([102.,57.,32.])+(depth*1.25+rise*6.)[...,None]
    # Very few grains break the surface. Neighbouring ones are suspended
    # in translucent glaze, softer and less saturated on firing.
    dots = np.clip((fleck+.18*clouds+.28*rise+.093*grit-1.67)*.88,.0,.87)
    return base, oxide, dots, clouds, rise, grit


def ceramic():
    w,h=WIDTH,400
    y,x=np.mgrid[:h,:w]
    base, pigment, flecks, pool, stain, grain = enamel(w,h,742)
    dark = base[:,:,2]-154.
    wet = gaussian_filter(stain[4],1.,mode='wrap')
    # The stain follows a few slow runs of brown slip ahead of the glaze.
    run = np.zeros(w)
    rng = np.random.default_rng(971)
    for i in range(29):
        d = (np.arange(w)-rng.uniform(0,w)+w*.5)%w-w*.5
        run += rng.uniform(3.,12.5)*np.exp(-.5*(d/rng.uniform(1.7,4.1))**2)
    rim = np.clip((13.+run+1.48*wet+1.26*stain+.61*grain-y)/3.,0.,1.)
    foot = np.clip((y+2.7*stain+2.6*pool+grain-370.)/10.,0.,1.)
    oxide = np.maximum(flecks, np.maximum(rim,.94*foot))
    im=Image.new('RGBA',(w*2,h*2))
    pen=ImageDraw.Draw(im)
    def curve(points,tint,width=0):
        points=np.array(points,dtype=float)
        points=(points-[100.,100.])*1.02+[512.,193.]
        spine=CubicSpline(np.arange(len(points)),points,axis=0,bc_type='natural')
        poly=[tuple(pt) for pt in spine(np.linspace(0.,len(points)-1,74))*2]
        if width: pen.line(poly,tint,width=int(width*2),joint='curve')
        else: pen.polygon(poly,tint)
    ink='#593424'
    curve([(66,114),(82,78),(104,41),(123,19)],ink,6)
    curve([(135,119),(128,82),(115,54),(107,39)],ink,5)
    curve([(51,18),(77,19),(115,35),(93,43),(71,37),(51,18)],'#61532b')
    curve([(163,46),(151,26),(132,24),(110,35),(135,47),(163,46)],'#61532b')
    curve([(71,27),(92,30),(106,37)],'#aa8455',2)
    curve([(114,36),(131,34),(146,38)],'#aa8455',2)
    for side in [1,-1]:
        shift=4 if side>0 else -7
        def cherry(nodes,color,size=0):
            curve([(100.+side*(a+34.),b+121.+shift) for a,b in nodes],color,size)
        cherry([(0,-30),(-17,-37),(-34,-27),(-34,-1),(-20,27),(.0,38),(26,28),(37,5),(37,-19),(23,-34),(11,-33),(0,-30)],'#6e3625')
        cherry([(-27,-21),(-18,-29),(-3,-26),(22,-22),(27,2),(16,26),(-4,33),(-22,15),(-27,-21)],'#8b4b37')
        cherry([(-23,-24),(-10,-19),(6,-21),(13,-28)],ink,3)
        cherry([(1,-29),(-7,-36),(-9,-49)],ink,4)
        cherry([(28,-13),(21,-17),(11,-12),(1,2),(7,0),(24,-8),(28,-13)],'#d2b083')
        cherry([(-24,-16),(-27,1),(-16,17),(-2,28)],ink,4)
    logo=np.array(im.resize((w,h),Image.Resampling.LANCZOS))/255.
    alpha = logo[:,:,3]*np.clip(.92+.083*grain+.097*stain+.046*pool,.15,1.)
    body = tint(base,logo[:,:,:3]*255.+dark[:,:,None],alpha)
    body = tint(body,pigment,oxide)
    rough = 72.+grain*8.+stain*6.+22.*flecks+13.*foot-18.*rim
    body = np.dstack([body,rough])

    # The glaze folds over the lip. Behind it, repeated pours have left
    # a lighter tide line above the coffee, with oxide under the meniscus.
    y,x=np.mgrid[:104,:w]
    base, pigment, flecks, pool, stain, grain = enamel(w,104,538)
    lip = np.clip((y-run*.42-1.65*stain-11.)/11.,0.,1.)
    wash = np.exp(-((y-42.+1.7*pool+2.3*stain)/33.)**2)
    line = np.exp(-((y-56.-1.9*pool-.8*stain)/3.8)**2)
    pigment *= np.clip(.94-.26*line-.20*y/104.,.40,1.)[:,:,None]
    inner = tint(pigment,base,.44*lip*wash*(1.-flecks))
    inner = np.dstack([inner,67.+grain*8.+stain*7.+18.*flecks-11.*line])
    inner[:2] = body[0]

    # The ash freckles are sparser on the pulled handle. The thumb polishes
    # its shoulder and eventually bares clay in the ridges underneath.
    w,h = GRIP_LENGTH,GRIP_GIRTH
    base, pigment, flecks, pool, stain, grain = enamel(w,h,805)
    y,x = np.mgrid[:h,:w]
    def wear(u,v,du,dv):
        return np.exp(-((x-u)/du)**2-((y-v)/dv)**2)
    thumb = wear(125.,126.,76.,38.)
    rub = (wear(172.,101.,42.,13.)*.41+wear(192.,98.,19.,3.3)*.39
           +wear(449.,83.,36.,17.)*.20+wear(449.,68.,17.,2.4)*.35)
    roots = np.exp(-np.minimum(x,w-x)/23.)
    firing = np.maximum(.79*flecks,rub*np.clip(.91+pool*.26+stain*.24,.0,1.))
    handle = tint(base,pigment,firing+.13*roots)
    handle = np.dstack([handle,76.+grain*6.+stain*5.+29.*firing-34.*thumb+10.*roots])

    # Leave gutters for trilinear filtering when seen from the hallway.
    atlas = np.empty((HEIGHT,WIDTH,4),dtype='uint8')
    atlas[:] = (207,181,142,72)
    for offset, patch in [(OUTSIDE,body),(INSIDE,inner)]:
        padded = np.pad(patch,((10,10),(0,0),(0,0)),mode="edge")
        atlas[offset-10:offset+len(patch)+10] = np.clip(padded,0.,255.)
    strip = np.pad(handle,((12,12),(0,0),(0,0)),mode='wrap')
    strip = np.pad(strip,((0,0),(12,12),(0,0)),mode='edge')
    atlas[HANDLE-12:HANDLE+h+12,4:16+w+12] = np.clip(strip,0.,255.)
    Image.fromarray(atlas).save(OUT/'cherries.png')


def make_shell():
    profile = [(.035,0),(.043,.001),(.046,.004),(.0467,.01),(.047,.028),(.048,.105),
               (.0488,.110),(.0486,.1125),(.0477,.1145),(.0463,.115),(.0447,.1145),
               (.0437,.1135),(.0433,.111),(.0431,.103),(.0431,.085),(.043,.021),
               (.041,.017),(.038,.015),(.0001,.014)]
    a = np.linspace(-pi,pi,81)
    r,y = np.asarray(profile)[:,None,:].transpose(2,0,1)
    xyz = np.stack((r*np.sin(a),y+0*a,r*np.cos(a)),axis=2)
    n = unit(np.cross(np.stack((np.cos(a),0*a,-np.sin(a)),axis=-1),np.gradient(xyz,axis=0)))
    u = a/(2.*pi)+.5+0*y
    for side, v in [(slice(0,10),OUTSIDE+400.*(1.-y/.115)),
                    (slice(9,None),INSIDE+104.*np.minimum((.115-y)/.03,1.))]:
        uv = np.stack((u,v/HEIGHT+0*a),axis=2)
        surface(xyz[side],n[side],joins(len(xyz[side]),len(a),False)[:,::-1],GLAZE,uv[side])
    make_handle()


def make_handle():
    # Hand-pulled strap, gently flattened where fingers meet it. The two
    # round feet follow the bowl wall instead of protruding into the coffee.
    controls = np.array([(46.7,89.),(55.,89.7),(66.,89.7),(75.,85.1),
                         (81.5,74.),(83.1,59.),(80.4,44.),(72.,31.),
                         (60.8,26.8),(52.,27.4),(46.,28.3)])*.001
    distance = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(controls,axis=0),axis=1))]
    path = CubicSpline(distance,controls,axis=0,bc_type='natural')
    t = np.linspace(0.,distance[-1],65)
    p = np.c_[path(t),t*0.]
    tangent = unit(np.c_[path(t,1),t*0.])
    across = np.cross(np.array([0.,0.,1.]),tangent)
    a = np.linspace(-pi,pi,25)
    z = np.sin(a)[None,:,None]*across[:,None,:]
    front = np.cos(a)[None,:,None]*np.array([0.,0.,1.])
    f = t/distance[-1]
    foot = np.minimum(t,t[-1]-t)
    flare = np.exp(-foot/.00265)
    width = .00654+.00049*np.cos(4.*pi*f)+.00036*np.sin(2.*pi*f)
    xyz = p[:,None,:]+front*(width*1.11+.0041*flare)[:,None,None]+z*(width+.0047*flare)[:,None,None]
    # Project the foot onto the outside cylinder to keep the joint tangential.
    shell = .047+(.048-.047)*(xyz[:,:,1]-.028)/.077
    seat = np.sqrt(shell**2-xyz[:,:,2]**2)-.00073
    xyz[:,:,0] += (seat-xyz[:,:,0]+foot[:,None])*np.exp(-foot[:,None]/.0049)
    n = np.cross(np.gradient(xyz,axis=0),np.gradient(xyz,axis=1))
    n[:,0] = n[:,-1] = n[:,0]+n[:,-1]
    n = unit(n)
    wall = unit(np.stack((xyz[:,:,0],-.00061+0.*seat,xyz[:,:,2]),axis=-1))
    n = unit(tint(n,wall,.67*flare[:,None]))
    u = (16.+GRIP_LENGTH*f[:,None]+0.*a)/WIDTH
    v = (HANDLE+GRIP_GIRTH*(a/(2.*pi)+.5)+0.*f[:,None])/HEIGHT
    surface(xyz,n,joins(len(t),len(a),False),GLAZE,np.stack((u,v),axis=2))


if __name__=='__main__':
    ceramic()
