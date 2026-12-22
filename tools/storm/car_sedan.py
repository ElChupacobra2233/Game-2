"""Builds the county's patrol car, a full-size sedan of the mid nineties.

One stands in the lot in the flood (game/storm/county.gd), the other goes by on
the road (game/storm/patrol.gd). Its sheet metal is a set of formulas
(car_shop.py), its paint two sheets of 2048 by 1024. Run it with a Python that
has numpy, scipy, Pillow, embreex and bpy.
"""
import sys
import numpy as np
sys.dont_write_bytecode = True
import lot_kit
from lot_kit import STORM,Paint,Sheet,turn,upright
from car_shop import *

lot_kit.SIDE = 1024
AXLES = (1.448,-1.474)
HUB = .343
TYRE = .345
ENDS = (-2.72,2.72)		# What the long patches cover, in metres of the car.
FINE = 165.			# Pixels to the metre on them.
NAVY,IVORY = (.105,.128,.180),(.800,.785,.735)
# Lines of the side, as pairs of z and y.
DOOR = [(.985,.955),(.985,.600),(.950,.262),(-1.045,.262),(-1.052,.500),(-1.115,.640),(-1.235,.740),(-1.312,.805),(-1.335,.955)]
PANES = ([(.655,.970),(.085,1.306),(-.05,1.322),(-.335,1.332),(-.335,.964)],
    [(-.445,.964),(-.445,1.332),(-.80,1.322),(-.985,1.300),(-1.075,1.258),(-1.095,.970)],
    [(-1.135,.972),(-1.118,1.232),(-1.20,1.183),(-1.390,1.032),(-1.398,.985)])
SCREEN_CUT = [(.722,.990),(.572,1.308),(-.572,1.308),(-.722,.990)]
BACK_CUT = [(.662,1.016),(.548,1.296),(-.548,1.296),(-.662,1.016)]

# Half the width along the car, and what the side gives up at each height.
PLAN = curve((-2.62,.872),(-2.45,.922),(-2.1,.957),(-1.5,.978),(-.6,.985),(.6,.985),(1.45,.980),(2.0,.962),(2.35,.936),(2.6,.892))
SIDE = curve((.16,-.075),(.22,-.046),(.30,-.026),(.42,-.011),(.58,-.001),(.66,.0),(.70,-.003),(.725,-.009),(.80,-.014),(.87,-.028),(.93,-.056),(1.02,-.115))
# Middle of the car: hood, cowl, belt, deck.
TOP = curve((-2.64,.850),(-2.57,.915),(-2.46,.950),(-2.25,.970),(-1.95,.981),(-1.62,.980),(-1.2,.955),(-.6,.937),(.3,.930),(.85,.936),(1.05,.942),
    (1.4,.921),(1.9,.876),(2.2,.838),(2.40,.797),(2.52,.752),(2.61,.690))
NOSE = curve((.18,2.47),(.22,2.535),(.28,2.592),(.38,2.625),(.48,2.625),(.525,2.600),(.548,2.566),(.60,2.562),(.70,2.540),(.745,2.500),(.80,2.40))
STERN = curve((.18,2.47),(.23,2.55),(.30,2.602),(.42,2.625),(.505,2.620),(.545,2.592),(.566,2.562),(.72,2.556),(.86,2.532),(.925,2.49),(.97,2.40))
# The cabin.
ROOF = curve((.60,1.30),(.30,1.372),(.0,1.407),(-.35,1.424),(-.75,1.416),(-1.1,1.372),(-1.4,1.28))
GLASS = curve((.86,.852),(.93,.828),(1.05,.778),(1.20,.700),(1.33,.612),(1.42,.530))
WAIST = curve((1.10,.900),(.75,.965),(.3,.992),(-.3,1.),(-.9,.985),(-1.4,.948),(-1.85,.890))
SCREEN = (np.array([0.,.938,1.040]),unit(np.array([0.,.815,.415])),.150)		# a point, the way out, how much it bows
BACK = (np.array([0.,.978,-1.755]),unit(np.array([0.,.655,-.400])),.105)


def crown(x,z):
    """Height of the upper skin of the body."""
    hood,deck = smooth(.95,1.25,z),smooth(-1.35,-1.75,z)
    y = TOP(z)-.55*np.maximum(0.,x-.835)-.020*(x/.9)**2
    y = y+hood*(.012*(1.-smooth(.44,.58,x))-.016*(x/.9)**2)
    return y-deck*.013*(x/.9)**2


def body(p):
    x,y,z = np.abs(p[:,0]),p[:,1],p[:,2]
    lip = 0.
    for axle in AXLES:
        r = hyp(z-axle,y-HUB)
        lip = lip+.007*np.exp(-((r-.402)/.020)**2)
    side = (x-PLAN(z)-SIDE(y)-lip)*.985
    top = (y-crown(x,z))*.97
    bow = .055*(x/.85)**2+.060*(x/.85)**4
    front = (z-NOSE(y)+bow)*.94
    rear = (-z-STERN(y)+.036*(x/.85)**2+.040*(x/.85)**4)*.95
    f = both(side,top,.050)
    f = both(f,front,.075)
    f = both(f,rear,.080)
    sill = .205+.035*smooth(1.9,2.4,np.abs(z))
    return both(f,sill-y,.018)


def cabin(p):
    x,y,z = np.abs(p[:,0]),p[:,1],p[:,2]
    side = (x-GLASS(y)*WAIST(z))*.90
    roof = (y-ROOF(z)+.030*(x/.6)**2)*.97
    screen = (p-SCREEN[0])@SCREEN[1]+SCREEN[2]*SCREEN[1][2]*(x/.75)**2
    back = (p-BACK[0])@BACK[1]-BACK[2]*BACK[1][2]*(x/.75)**2
    f = both(side,roof,.085)
    f = both(f,screen,.022)
    f = both(f,back,.030)
    return both(f,.80-y)


def arches(p):
    x,y,z = np.abs(p[:,0]),p[:,1],p[:,2]
    front = hyp(z-AXLES[0],y-HUB-.004)-.388
    rear = both(hyp(z-AXLES[1],y-HUB-.004)-.388,y-.690,.10)
    return both(np.minimum(front,rear),.56-x,.02)


def shell(p):
    f = either(body(p),cabin(p),.020)
    return less(f,arches(p),.004)




def cavities(p):
    """What is let into the shell: the pocket of the plate and the grille."""
    q = p*[1.,1.,1.]
    plate = box(q,(0.,.690,-2.585),(.268,.092,.046),.018)
    grille = box(q,(0.,.652,2.585),(.338,.054,.062),.014)
    slot = box(q,(0.,.300,2.64),(.50,.030,.050),.014)
    return np.minimum(np.minimum(plate,grille),slot)


def steel(p):
    return less(shell(p),cavities(p),.003)


def lamp_red(p):
    x,y,z = np.abs(p[:,0]),p[:,1],p[:,2]
    return both(both(np.abs(y-.697)-.094,.470-x,.02),z+2.355,.02)


def lamp_clear(p):
    x,y,z = np.abs(p[:,0]),p[:,1],p[:,2]
    return both(both(both(np.abs(y-.652)-.056,.398-x,.012),x-.800,.008),2.2-z)


def lamp_amber(p):
    x,y,z = np.abs(p[:,0]),p[:,1],p[:,2]
    return both(both(np.abs(y-.652)-.056,.812-x,.008),2.145-z,.015)


def panes_side(p):
    x,y,z = np.abs(p[:,0]),p[:,1],p[:,2]
    f = np.minimum.reduce([outline(z,y,q,.024) for q in PANES])
    return np.where(x>.42,f,np.maximum(f,.05))


def pane_front(p):
    return np.where(p[:,2]>.02,outline(p[:,0],p[:,1],SCREEN_CUT,.035),.2)


def pane_back(p):
    return np.where(p[:,2]<-1.02,outline(p[:,0],p[:,1],BACK_CUT,.035),.2)


# Sheets.
def grime(p,strong=1.):
    """Road film: thick behind the wheels and along the sill, thin above."""
    n,m = p.cloud(.5,.02,1.5),p.cloud(.06,.006,1.3)
    low = 1.-smooth(.18,.78,p.Y+FOOT+.24*(n-.5))
    p.lay(np.clip(low*(.35+.55*m),0.,1.)*.62*strong,"6d6252",.42)
    p.lay(smooth(.55,.85,n)*.10*strong,"8b8374",.30)
    p.lay(p.scratch(46,.10,.004,0.,.6,(30,110))*.35,"8f8a80",.30)


FOOT = .16
def flank(sheet,name,turned):
    """A side of the car, seen square on. Lettering reads the same on both."""
    p = Paint(ENDS[1]-ENDS[0],1.30,FINE,8801+turned,"f0f0f0",.13)
    X = (lambda z: z-ENDS[0]) if turned else (lambda z: ENDS[1]-z)
    q = lambda points: [(X(z),y-FOOT) for z,y in points]
    at = lambda z,y: (X(z),y-FOOT)
    grime(p)
    # Star and name, one to a door.
    x,y = at(.335,.640)
    def star(r,s,k=5,a0=np.pi/2.):
        return [(x+np.cos(a0+i*np.pi/k)*(r if i%2==0 else s),y+np.sin(a0+i*np.pi/k)*(r if i%2==0 else s)) for i in range(2*k)]
    p.lay(pen_fill(p,star(.194,.091)),"3a2c12",.25)
    p.lay(pen_fill(p,star(.180,.085)),"e0b04a",.22)
    disc = p.brush(lambda pen,to,k: pen.ellipse([to(x-.066,y+.066),to(x+.066,y-.066)],fill=255))
    p.lay(disc,"4a3a1c",.25)
    p.lay(p.brush(lambda pen,to,k: pen.ellipse([to(x-.052,y+.052),to(x+.052,y-.052)],fill=255)),"efe0b8",.24)
    name_ = p.text("SHERIFF",X(-.735),.655-FOOT,.128,"Barlow-SemiBold.ttf",.660,.020)
    p.lay(name_,"121722",.25)
    p.lay(p.text("BELLWETHER COUNTY",X(-.735),.548-FOOT,.040,"Barlow-SemiBold.ttf",.560,.004),"121722",.25)
    # A rubbing strip from arch to arch.
    for a,b in ((.955,-.375),(-.395,-1.045)):
        p.lay(pen_line(p,q([(a,.462),(b,.462)]),.044,0.),"141414",.72,None,.006)
    p.lay(pen_line(p,q([(2.05,.470),(1.86,.470)]),.044,0.),"141414",.72,None,.006)
    p.lay(pen_line(p,q([(-1.90,.470),(-2.62,.470)]),.046,0.),"141414",.72,None,.006)
    p.lay(pen_line(p,q([(2.12,.470),(2.70,.470)]),.046,0.),"141414",.72,None,.006)
    # Doors, fenders, the lid of the tank.
    gap(p,q([(.985,.94),(.985,.60),(.950,.262)]))
    gap(p,q([(-.385,.99),(-.385,.262)]))
    gap(p,q(DOOR[3:]+[(-1.34,1.0)]))
    gap(p,q([(1.05,.262),(-1.05,.262)]),.007)
    gap(p,q([(2.085,.255),(2.105,.50),(2.115,.598)]))
    gap(p,q([(-2.125,.255),(-2.150,.45),(-2.165,.545),(-2.60,.548)]))
    if not turned:
        c = at(-1.93,.775)
        gap(p,[(c[0]+.088*sx*k,c[1]+.076*sy*l) for sx,k,sy,l in ((-1,1,-1,.6),(-1,1,1,.6),(-1,.7,1,1),(1,.7,1,1),(1,1,1,.6),(1,1,-1,.6),(1,.7,-1,1),(-1,.7,-1,1))],.005,True)
    # Drip rail and the seal under the panes.
    p.lay(pen_line(p,q([(.72,.950),(-1.45,.962)]),.016),"0e0e0e",.6,None,-.002)
    for z in (-.255,-1.02):
        c = at(z,.782)
        p.lay(p.brush(lambda pen,to,k: pen.rounded_rectangle([to(c[0]-.085,c[1]+.032),to(c[0]+.085,c[1]-.032)],int(.02*k),fill=255)),"101010",.4,None,-.012)
        p.cavity = p.cavity*(1.-.6*p.brush(lambda pen,to,k: pen.rounded_rectangle([to(c[0]-.085,c[1]+.032),to(c[0]+.085,c[1]-.032)],int(.02*k),fill=255),.006))
    sheet.place(name,p,1.)


def lid(sheet):
    """Hood, roof and deck, half of them. Up is outward."""
    p = Paint(ENDS[1]-ENDS[0],1.0,FINE,8821,"f0f0f0",.12)
    X = lambda z: ENDS[1]-z
    q = lambda points: [(X(z),x) for z,x in points]
    n = p.cloud(.4,.02,1.6)
    p.lay(smooth(.5,.85,n)*.14,"8b8374",.30)
    gap(p,q([(2.62,.812),(2.40,.808),(1.75,.822),(1.08,.846)]),.007)
    gap(p,q([(2.470,.0),(2.468,.5),(2.455,.812)]),.008)
    gap(p,q([(-1.70,.0),(-1.695,.60),(-1.74,.742),(-1.86,.768),(-2.42,.742),(-2.55,.732)]),.007)
    gap(p,q([(-2.548,.0),(-2.543,.48)]),.006)
    # Cowl: louvres under the wipers.
    m = pen_fill(p,q([(1.115,.0),(1.105,.5),(1.06,.80),(.84,.80),(.93,.5),(.955,.0)]))
    p.lay(m,"101010",.7,None,-.002)
    for k in range(9):
        p.lay(pen_line(p,q([(1.075,.06+k*.078),(1.005,.06+k*.078)]),.010),"030303",.9,None,-.006)
    sheet.place("lid",p,1.)


def faces_(sheet):
    """Nose and stern, seen square on."""
    p = Paint(1.98,.86,FINE,8831,"f0f0f0",.13)
    c = .99
    grime(p,.8)
    band = lambda y,h,w: p.brush(lambda pen,to,k: pen.rectangle([to(c-w,y+h*.5-FOOT),to(c+w,y-h*.5-FOOT)],fill=255))
    p.lay(band(.470,.046,.99),"141414",.72,None,.006)
    gap(p,[(0.,.548-FOOT),(1.98,.548-FOOT)],.008)
    # The deck lid comes down between the lamps.
    for s in (-1.,1.):
        gap(p,[(c+s*.735,.95-FOOT),(c+s*.735,.808-FOOT),(c+s*.446,.808-FOOT),(c+s*.440,.548-FOOT)],.006)
    p.lay(p.text("BELLWETHER COUNTY",c-.24,.872-FOOT,.030,"Barlow-SemiBold.ttf",.36,.004),"b9b4a6",.3)
    x,y = c,.838-FOOT
    p.lay(p.brush(lambda pen,to,k: pen.ellipse([to(x-.016,y+.016),to(x+.016,y-.016)],fill=255)),"5c5c5c",.3,None,.003)
    sheet.place("stern",p,1.)
    p = Paint(1.98,.86,FINE,8832,"f0f0f0",.13)
    grime(p,.8)
    p.lay(band(.470,.050,.99),"141414",.72,None,.006)
    gap(p,[(0.,.560-FOOT),(1.98,.560-FOOT)],.008)
    sheet.place("nose",p,1.)


def small(sheet):
    """Wheels, lenses, plate and plain stock."""
    p = Paint(.70,.70,225.,8841,"1b1b1b",.70)
    X,Y = p.X-.35,p.Y-.35
    r,a = np.hypot(X,Y),np.arctan2(Y,X)
    # Rubber, then a painted steel wheel with its holes, then the cap.
    tread = .5+.5*np.sin(a*60.)
    p.lay(smooth(.318,.330,r)*.8*tread,"0b0b0b",.8,None,-.004)
    ring = np.exp(-((r-.292)/.003)**2)+np.exp(-((r-.232)/.002)**2)
    p.lay(ring,"2a2a2a",.6,None,.002)
    p.lay((1.-smooth(.196,.200,r)),"26282b",.40)
    holes = np.zeros_like(r)
    for i in range(10):
        b = 2.*np.pi*(i+.5)/10.
        holes = np.maximum(holes,1.-smooth(.0125,.0155,np.hypot((X-np.cos(b)*.152)*.9,Y-np.sin(b)*.152)))
    p.lay(holes,"020202",.9,None,-.01)
    p.cavity = p.cavity*(1.-.8*holes)
    p.lay(np.exp(-((r-.187)/.005)**2),"3a3d40",.4,None,.004)
    p.lay(1.-smooth(.080,.083,r),"b9bcbd",.16,None,.004)
    for i in range(5):
        b = 2.*np.pi*i/5.+.3
        p.lay(1.-smooth(.0095,.0115,np.hypot(X-np.cos(b)*.108,Y-np.sin(b)*.108)),"4a4640",.5,None,.006)
    mud = smooth(.4,.75,p.cloud(.08,.006))
    p.lay(mud*.5*smooth(.08,.2,r),"4a4032",.7)
    sheet.place("wheel",p,1.)
    p = Paint(.50,.12,300.,8842,"171717",.78)
    p.lay(pen_line(p,[(0.,.03),(.5,.03)],.006)+pen_line(p,[(0.,.06),(.5,.06)],.006)+pen_line(p,[(0.,.09),(.5,.09)],.006),"050505",.9,None,-.004)
    sheet.place("tread",p,1.,True)
    # A lens: pressed prisms and the shadow of the lamp house behind them.
    p = Paint(.62,.21,360.,8843,"ffffff",.10)
    x,y = p.X,p.Y-.105
    prism = .5+.5*np.cos(x*2.*np.pi/.0125)
    rows = smooth(.0,.0022,np.abs(np.mod(p.Y,.035)-.0175)*-1.+.0175)
    p.colour = (np.ones_like(p.colour)*(.52+.48*prism)[...,None])*(.55+.45*rows)[...,None]
    edge = np.minimum(np.minimum(p.X,.62-p.X),np.minimum(p.Y,.21-p.Y))
    p.colour *= smooth(-.002,.012,edge)[...,None]*.92+.08
    for u in (.235,.42):
        p.colour *= (1.-.75*np.exp(-((x-u)/.0035)**2))[...,None]
    p.height += prism*.0008
    sheet.place("tail",p,1.)
    p = Paint(.44,.13,360.,8844,"c4c6c6",.08)
    prism = .5+.5*np.cos(p.X*2.*np.pi/.014)
    p.colour *= (.45+.55*prism)[...,None]*(.6+.4*smooth(.0,.05,p.Y))[...,None]
    p.height += prism*.0010
    sheet.place("lens",p,1.)
    p = Paint(.30,.14,300.,8845,"f0f0f0",.12)
    prism = .5+.5*np.cos(p.X*2.*np.pi/.0125)
    p.colour *= (.5+.5*prism)[...,None]
    p.height += prism*.0007
    sheet.place("flute",p,1.,True)
    p = Paint(.305,.153,420.,8846,"b9bab4",.30)
    p.lay(p.text("BW-26",.1525,.066,.066,"BarlowCondensed-ExtraBold.ttf",.225),"16233f",.35,None,.0009)
    p.lay(p.text("BELLWETHER COUNTY",.1525,.130,.012,"Barlow-SemiBold.ttf",.190),"16233f",.35)
    p.lay(p.text("EXEMPT",.1525,.016,.011,"Barlow-SemiBold.ttf",.070),"16233f",.35)
    p.lay(p.brush(lambda pen,to,k: pen.rounded_rectangle([to(.005,.148),to(.300,.005)],int(.008*k),outline=255,width=int(.003*k))),"8b8c86",.3,None,.001)
    for x in (.045,.26):
        p.lay(p.brush(lambda pen,to,k: pen.ellipse([to(x-.006,.144),to(x+.006,.132)],fill=255)),"2a2623",.5)
    p.lay(smooth(.5,.8,p.cloud(.05,.004))*.4,"6d6252",.5)
    p.film += .6
    sheet.place("plate",p,1.)
    for name,colour,rough,seed in (("chrome","c9cccd",.10,1),("rubber","1a1a1a",.72,2),("plastic","1d1d1e",.45,3),("cloth","33343a",.85,4),("under","0c0b0a",.85,5),("alloy","8f9294",.34,6),("lacquer","f0f0f0",.12,7)):
        p = Paint(.24,.24,300.,8850+seed,colour,rough)
        n = p.cloud(.08,.006)
        p.colour *= (.86+.28*n)[...,None]
        p.rough = np.clip(p.rough+(n-.5)*.10,.05,.95)
        sheet.place(name,p,1.,True)


def sheets():
    s = Sheet()
    flank(s,"port",False)
    flank(s,"starboard",True)
    lid(s)
    faces_(s)
    small(s)
    s.pack()
    return s


# Putting it together.
def side_of(q,s):
    """Share of the long patches at some points of the side with this sign."""
    z = (q[:,2]-ENDS[0])/(ENDS[1]-ENDS[0])
    return (1.-z if s>0. else z),(q[:,1]-FOOT)/1.30


def across(q,back):
    u = q[:,0]/1.98+.5
    return (1.-u if back else u),(q[:,1]-FOOT)/.86


def dress(m,p,faces,n):
    """Lay the long patches on a piece of the body, each where it faces."""
    side = n.mean(1)
    c = p[faces].mean(1)
    top = np.abs(side[:,1])>.70
    flank_ = ~top&(np.abs(side[:,0])>=np.abs(side[:,2])*.95)
    for s,name in ((1.,"port"),(-1.,"starboard")):
        k = flank_&(c[:,0]*s>=0.)
        m.lay(p,faces[k],n[k],name,lambda q: side_of(q,s))
    k = top
    m.lay(p,faces[k],n[k],"lid",lambda q: (1.-(q[:,2]-ENDS[0])/(ENDS[1]-ENDS[0]),np.abs(q[:,0])))
    k = ~top&~flank_&(c[:,2]<0.)
    m.lay(p,faces[k],n[k],"stern",lambda q: across(q,True))
    k = ~top&~flank_&(c[:,2]>=0.)
    m.lay(p,faces[k],n[k],"nose",lambda q: across(q,False))


class Car(Job):
    parts = ("Body","Glass","Tail","Marker","Headlamp","Beacon")

    def metal(self):
        F = self.fine
        p,f = skin(steel,(-.012,.15,-2.72),(1.08,1.48,2.72),.0185)
        p,_,f = cut(p,f,p[:,0])
        # Openings first, then lamps, then the doors.
        opening = lambda q: np.minimum(np.minimum(panes_side(q),pane_front(q)),pane_back(q))
        p,void,f = cut(p,f,opening(p)-.002)
        p,seal,f = cut(p,f,opening(p)-.017)
        p,red,f = cut(p,f,lamp_red(p))
        p,rim_,f = cut(p,f,lamp_red(p)-.010)
        p,clear,f = cut(p,f,lamp_clear(p))
        p,amber,f = cut(p,f,lamp_amber(p))
        p,front,f = cut(p,f,np.minimum(lamp_clear(p),lamp_amber(p))-.009)
        door = lambda q: np.where(np.abs(q[:,0])>.74,outline(q[:,2],q[:,1],DOOR,.012),.2)
        p,doors,f = cut(p,f,door(p))
        # What belongs to the arches and the floor is never washed.
        c = p[f].mean(1)
        n = slope(steel,c)
        dark = (np.abs(arches(c))<.0065)&(np.abs(c[:,0])<.965)&(c[:,1]<.76)|(n[:,1]<-.6)&(c[:,1]<.27)|(np.abs(cavities(c))<.004)
        lacquer = lambda m,q,k,n: dress(m,q,k,n)
        plain = lambda name: lambda m,q,k,n: m.lay(q,k,n,name,stock())
        for faces,want,tone,lay,data in ((f[~dark],4300,NAVY,lacquer,(0.,0.)),(doors,620,IVORY,lacquer,(0.,0.)),(f[dark],520,(1.,1.,1.),plain("under"),(0.,0.)),
            (seal,620,(1.,1.,1.),plain("rubber"),(0.,0.)),(rim_,200,(1.,1.,1.),plain("chrome"),(0.,1.)),(front,170,(1.,1.,1.),plain("chrome"),(0.,1.))):
            q,k = thin(p,faces,int(want*F),steel)
            self.twice("Body",q,k,steel,lay,tone,data)
        # The panes lie a little lower than the metal, in a black channel.
        glass = lambda q: steel(q)+.007
        q,k = thin(p,void,int(560*F),steel)
        n = slope(steel,q)
        e,g = lip(q,k,lambda a: a-slope(steel,a)*.016)
        self.twice("Body",e,g,steel,plain("rubber"),(1.,1.,1.),(0.,0.),ends_normals(e,g))
        q = q-n*.007
        self.twice("Glass",q,k,glass,lambda m,a,b,c_: self.pane(m,a,b,c_),(1.,1.,1.))
        for name,faces,want,deep in (("Tail",red,260,.004),("Headlamp",clear,90,.004),("Marker",amber,90,.004)):
            q,k = thin(p,faces,int(want*F),steel)
            e,g = lip(q,k,lambda a: a-slope(steel,a)*.012)
            self.twice("Body",e,g,steel,plain("rubber"),(1.,1.,1.),(0.,0.),ends_normals(e,g))
            q = q-slope(steel,q)*deep
            self.twice(name,q,k,steel,self.lens(name),(1.,1.,1.))

    def pane(self,m,p,faces,n):
        """Glass carries its place on the car: across, or along, and up."""
        side = np.abs(n.mean(1)[:,0])>.6
        q = p[faces]
        for k,place in ((side,lambda a: (a[:,2]*.25+.5,(a[:,1]-.9)*2.)),(~side,lambda a: (a[:,0]*.5+.5,(a[:,1]-.9)*2.))):
            if not k.any(): continue
            u = np.stack(place(q[k].reshape(-1,3)),-1)
            m.put(q[k].reshape(-1,3),n[k].reshape(-1,3),np.broadcast_to([1.,0.,0.],(k.sum()*3,3)),u,np.arange(k.sum()*3).reshape(-1,3))

    def lens(self,name):
        def lay(m,p,faces,n):
            if name=="Tail":
                # Unrolled round the corner.
                def place(q):
                    x,z = np.abs(q[:,0]),q[:,2]
                    return (x-.470+np.maximum(0.,z+2.50)*1.0)/.62,(q[:,1]-.592)/.21
                m.lay(p,faces,n,"tail",place)
            elif name=="Headlamp": m.lay(p,faces,n,"lens",lambda q: ((np.abs(q[:,0])-.385)/.44,(q[:,1]-.588)/.13))
            else: m.lay(p,faces,n,"flute",lambda q: (np.mod(q[:,0]*.7+q[:,2],.3)/.3,(q[:,1]-.588)/.14))
        return lay

    def wheels(self):
        m = self.part["Body"]
        sides = 40 if self.fine>.8 else 28
        for s in (-1.,1.):
            for axle in AXLES:
                at = (0.,HUB,axle)
                m.tone,m.data = (1.,1.,1.),(0.,0.)
                m.turned([(.198,.928),(.232,.944),(.290,.949),(.322,.936),(.340,.914)],"wheel",sides,at,s<0.)
                wind = lambda q: (np.mod(np.arctan2(q[:,1]-HUB,q[:,2]-axle)/(2.*np.pi)*8.,1.)*.96+.02,(np.abs(q[:,0])-.74)/.19)
                p,f = lathe([(.340,.914),(.3455,.890),(.3455,.775),(.338,.748),(.300,.728)],sides)
                if s<0.: p,f = p*[-1.,1.,1.],f[:,::-1]
                m.lay(p+np.array(at),f,ends_normals(p,f,.5),"tread",wind)
                m.turned([(.199,.930),(.191,.926),(.186,.902),(.176,.880),(.158,.884),(.132,.902),(.104,.910),(.084,.906)],"wheel",sides,at,s<0.)
                m.data = (0.,1.)
                m.turned([(.082,.906),(.080,.926),(.062,.942),(.030,.948),(.001,.949)],"wheel",20,at,s<0.)

    def fittings(self):
        m = self.part["Body"]
        dark,white = (1.,1.,1.),(1.,1.,1.)
        # Mirrors on the doors, in body colour. Handles. A spotlight on each pillar.
        def mirror_(p): return less(box(p,(1.045,1.008,.640),(.100,.062,.048),.034),box(p,(1.045,1.008,.588),(.086,.050,.018),.02))
        p,f = skin(mirror_,(.92,.93,.56),(1.17,1.09,.72),.012)
        p,f = thin(p,f,int(260*self.fine),mirror_)
        self.twice("Body",p,f,mirror_,lambda m,q,k,n: m.lay(q,k,n,"lacquer",stock()),NAVY)
        for s in (-1.,1.):
            m.tone,m.data = dark,(0.,0.)
            m.pipe([(s*.90,.965,.655),(s*.965,.990,.645)],.020,"plastic",6)
            m.tone,m.data = white,(0.,1.)
            for z in (-.255,-1.02):
                x = float(PLAN(z)+SIDE(np.array(.79)))
                m.slab((s*(x+.010),.798,z),(.150,.020,.016),"chrome",axes=[[0.,0.,-s],[0.,1.,0.],[s,0.,0.]],bevel=.005)
        for s in (1.,-1.):
            aim = unit(np.array([s*.22,-.10,1.]))
            at = np.array([s*.905,1.055,.800])
            m.tone,m.data = white,(0.,1.)
            m.pose(at,upright(-aim,(0.,1.,0.)))
            m.lathe([(.001,.098),(.028,.094),(.052,.078),(.068,.052),(.076,.022),(.079,.000),(.076,-.004)],"chrome",16)
            m.data = (0.,.6)
            m.lathe([(.076,-.004),(.050,.004),(.001,.010)],"lens",16,across=.17)
            m.pose()
            m.data = (0.,1.)
            m.pipe([at-aim*.045+[0.,-.05,0.],at+[-s*.055,-.085,-.06],(s*.800,.965,.735)],.011,"chrome",7)
        # Plate, its lamps, the lock.
        m.tone,m.data = white,(0.,0.)
        m.slab((0.,.688,-2.548),(.305,.153,.004),"plate",axes=[[-1.,0.,0.],[0.,1.,0.],[0.,0.,-1.]],bevel=.001)
        # Tail pipe and the hitch of the push bar.
        m.data = (0.,.8)
        m.pipe([(-.52,.225,-2.30),(-.52,.215,-2.62)],.028,"alloy",10)
        # Push bar.
        m.tone,m.data = white,(0.,0.)
        for s in (-1.,1.):
            m.slab((s*.300,.520,2.735),(.075,.545,.050),("rubber",(0.,.3),(0.,1.)),bevel=.012)
            m.data = (0.,.7)
            m.slab((s*.300,.480,2.690),(.050,.440,.045),("alloy",(0.,.3),(0.,1.)),bevel=.006)
            m.data = (0.,0.)
        for y in (.420,.640):
            m.pipe([(-.300,y,2.705),(.300,y,2.705)],.021,"plastic",8,caps=False)
        # Grille: a frame and eight bars.
        m.data = (0.,1.)
        for k in range(8):
            m.slab((0.,.606+k*.0132,2.545),(.640,.0050,.010),"chrome",bevel=.0015)
        for x in np.linspace(-.30,.30,5): m.slab((x,.652,2.540),(.006,.10,.010),"chrome",bevel=.0015)
        # Wipers.
        m.tone,m.data = dark,(0.,0.)
        for x in (-.52,.16):
            m.pipe([(x,.955,.985),(x+.10,.978,.942),(x+.50,.995,.905)],[.009,.007,.006],"plastic",5)

    def bar(self):
        """The beacons are off. Two smoked covers on an alloy rail."""
        Z = -.257
        def lens(p): return both(box(p,(.375,1.514,Z),(.242,.046,.138),.034),np.abs(p[:,0]-.375)-.236)
        p,f = skin(lens,(.10,1.45,Z-.17),(.66,1.58,Z+.17),.0135)
        p,f = thin(p,f,int(420*self.fine),lens)
        n = fold_normals(p,f,lens)
        m = self.part["Beacon"]
        for s,tone in ((1.,(.62,.050,.040)),(-1.,(.050,.105,.62))):
            m.tone,m.data = tone,(0.,0.)
            q,k,o = (p,f,n) if s>0. else (p*[-1.,1.,1.],f[:,::-1],(n*[-1.,1.,1.])[:,::-1])
            m.lay(q,k,o,"flute",lambda a: (np.mod(a[:,0]+a[:,2]*.6,.3)/.3,(a[:,1]-1.45)/.14))
        m = self.part["Body"]
        m.tone,m.data = (1.,1.,1.),(0.,.85)
        m.slab((0.,1.467,Z),(1.255,.026,.290),"alloy",axes=[[1.,0.,0.],[0.,1.,0.],[0.,0.,1.]],bevel=.008)
        m.data = (0.,0.)
        m.slab((0.,1.514,Z),(.250,.088,.262),"plastic",bevel=.014)
        for s in (-1.,1.):
            m.slab((s*.505,1.425,Z),(.070,.062,.240),"plastic",bevel=.010)
            # The turning mirrors inside.
            m.data = (0.,1.)
            m.slab((s*.27,1.512,Z+.02),(.085,.060,.050),"chrome",axes=turn(.7*s),bevel=.004)
            m.slab((s*.47,1.512,Z-.01),(.085,.060,.050),"chrome",axes=turn(-.4*s),bevel=.004)
            m.data = (0.,0.)

    def inside(self):
        """What shows against the light from the other side."""
        m = self.part["Body"]
        m.tone,m.data = (.62,.62,.64),(0.,0.)
        m.slab((0.,.900,.700),(1.42,.110,.330),"plastic",bevel=.035)
        m.slab((.37,.955,.640),(.36,.060,.120),"plastic",bevel=.025)
        a = np.linspace(0.,2.*np.pi,19)
        axes = turn(0.,-.42)
        ring = np.stack([np.cos(a)*.185,np.sin(a)*.185,0.*a],-1)@axes+[.37,.955,.415]
        m.pipe(ring,.014,"plastic",5,caps=False)
        m.pipe([(.37,.955,.415),(.37,.90,.58)],.030,"plastic",6)
        m.pipe([ring[1],(.37,.950,.425),ring[8]],.013,"plastic",5,caps=False)
        for s in (-1.,1.):
            lean = turn(0.,.24)
            m.slab((s*.37,.830,-.235),(.500,.600,.130),"cloth",axes=lean,bevel=.045)
            m.slab((s*.37,1.200,-.325),(.250,.160,.090),"cloth",axes=lean,bevel=.032)
            for d in (-.06,.06): m.pipe([(s*.37+d,1.08,-.300),(s*.37+d,1.17,-.318)],.007,"chrome",5,caps=False)
            m.slab((s*.37,.560,.02),(.500,.140,.500),"cloth",bevel=.05)
        # A cage behind them, a rack between them, a bench for whoever rides there.
        m.pipe([(-.60,.93,-.455),(-.555,1.300,-.485),(.555,1.300,-.485),(.60,.93,-.455)],.016,"plastic",6,caps=False)
        for x in (-.27,.0,.27): m.pipe([(x,.80,-.455),(x,1.300,-.485)],.011,"plastic",5,caps=False)
        m.pipe([(-.60,1.03,-.462),(.60,1.03,-.462)],.011,"plastic",5,caps=False)
        m.pipe([(.05,.62,-.20),(.045,1.18,-.375)],.022,"plastic",6)
        m.slab((0.,.740,-1.315),(1.36,.560,.150),"cloth",axes=turn(0.,.22),bevel=.05)
        m.slab((0.,.965,-1.560),(1.30,.020,.420),"cloth",bevel=.006)
        m.slab((0.,1.262,.330),(.235,.062,.020),"plastic",axes=turn(0.,-.12),bevel=.010)
        m.slab((0.,.30,-.35),(1.60,.02,2.6),"under",bevel=.004)


def main():
    s = sheets()
    s.save("car")
    car = Car(s)
    car.metal(); car.wheels(); car.fittings(); car.bar(); car.inside()
    seen = car.light(LAMPS,pose((5.6,-.61,-31.),-2.45),.30)
    ship(STORM/"sedan"/"sedan.glb",[("CountySedan",[(k,m,seen[k]) for k,m in car.part.items()])])
    return car


if __name__=="__main__": main()
