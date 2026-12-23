"""Builds the coin telephone on the west lot and traces the light inside it.

An aluminium box of 1961 with a tube over the ceiling panel, on the telephone
company's own line. The tube also shines through the opal signs round the top,
which is the only light on the number. Axes are those of game/storm/booth.gd:
+Z to the station, floor at -.223, metres. Writes

    game/storm/box_0188.glb         Shell, Door, Handset and Ring
    game/storm/box_sheet.png        colour and roughness
    game/storm/box_relief.png       slopes, cavity, film
    game/storm/box_light.png        square root of the light of the tube, and of
                                    the sodium lamp behind the box in alpha
    game/storm/box_pane.png         scratches, breath, drops and dirt of a pane

    python box_0188.py              everything
    python box_0188.py --draft      little light, to look at the model
    python box_0188.py --kept       keeps the light that is there, for a change
                                    that casts no other shadow
    python box_0188.py --paint      the two sheets alone, when nothing on them moves

Needs numpy, scipy, Pillow, embreex and bpy.
"""
import sys
import numpy as np
sys.dont_write_bytecode = True
from PIL import Image
from scipy import ndimage
import lot_kit
from lot_kit import STORM,Paint,Sheet,tint,turn,upright
from lot_paint import blotches,drips,rust
from car_shop import *

lot_kit.SIDE = 1024
DRAFT,KEPT = "--draft" in sys.argv,"--kept" in sys.argv
FLOOR,HEAD,TOP = -.223,1.535,1.838
WIDE = .5585
BACK,FRONT = -.246,1.089
MID = (BACK+FRONT)*.5
HINGE = np.array([-.488,0.,1.052])
HOOK = np.array([-.129,.913,.219])
SILL = np.array([.236,.4375,.211])			# Where the ring lies.
BEACON = np.array([0.,2.023,.809])
OPAL = (.660,.300,.470)			# Panel in the ceiling: across, to the station, middle.
LIGHT = 512 if DRAFT else 1024
MOST,FAR = .60,.012				# Brightest values in the light map.
UP = [[0.,1.,0.],[-1.,0.,0.],[0.,0.,1.]]
SODIUM = np.array([-13.,3.76,3.65])
AT = np.array([-8.15,0.,1.22])
inward = lambda s: [[0.,0.,s],[0.,1.,0.],[-s,0.,0.]]		# A board on a side wall that looks in.
outward = lambda s: [[0.,0.,-s],[0.,1.,0.],[s,0.,0.]]
DOWNWARD = [[1.,0.,0.],[0.,0.,1.],[0.,-1.,0.]]
UPWARD = [[1.,0.,0.],[0.,0.,-1.],[0.,1.,0.]]


# Sheets.
def grime(p,strength=.6,foot=.3,seed=0):
    """Hands, breath and road dust: thick in the corners and low down."""
    n,m = p.cloud(.25,.01,1.4),p.cloud(.04,.002,1.2)
    edge = np.minimum(np.minimum(p.X,p.wide-p.X),np.minimum(p.Y,p.tall-p.Y))
    p.lay((np.exp(-edge/.035)*.8+(1.-smooth(0.,foot,p.Y))*.7)*(.3+.9*n)*strength,"3a3427",.65)
    p.lay(smooth(.55,.9,n)*.4*strength,"4c4536",.6)
    p.rough = np.clip(p.rough+(m-.5)*.18,.05,.95)


def panels(sheet):
    # The steel behind the telephone, enamelled twice, scratched since.
    p = Paint(1.02,1.76,270.,701,"a7aea2",.30)
    n,m = p.cloud(.5,.02,1.5),p.cloud(.03,.002,1.1)
    p.colour *= (.84+.26*n+.06*(m-.5))[...,None]
    grime(p,.8,.5)
    hands = np.exp(-((p.X-.51)/.36)**2-((p.Y-1.12)/.28)**2)
    p.lay(hands*smooth(.3,.8,p.cloud(.12,.004))*.5,"4a4030",.5)
    for _ in range(3):
        p.lay(p.scratch(90,.10,.0010,p.rng.uniform(0.,3.),.5,(60,200))*.55,"5c625c",.45,None,-.0002)
    p.lay(p.scratch(22,.05,.0016,1.2,.8,(140,255)),"77807a",.4,None,-.0003)
    # Where stickers were. One is still there, bleached.
    for x,y,w,h,k in ((.80,1.43,.11,.075,.45),(.15,.98,.09,.12,.35),(.86,.90,.07,.07,.5)):
        a = pen_fill(p,[(x-w/2,y-h/2),(x+w/2,y-h/2+.004),(x+w/2-.003,y+h/2),(x-w/2+.004,y+h/2)],.001)
        p.lay(a*(.35+.65*smooth(.35,.65,p.cloud(.03,.002)))*k,"c0bba4",.7)
    a = pen_fill(p,[(.115,1.30),(.225,1.306),(.222,1.375),(.112,1.369)])
    p.lay(a,"8f9a9a",.5); p.lay(a*p.text("VALLEY TEL",.169,1.345,.011,"Barlow-SemiBold.ttf"),"3c5a6b",.5)
    chips = [(p.rng.random()*1.02,abs(p.rng.normal())*.12,p.rng.uniform(.003,.014)) for _ in range(34)]
    chips += [(p.rng.choice([.012,1.008]),p.rng.random()*1.7,p.rng.uniform(.003,.010)) for _ in range(20)]
    c = blotches(p,chips,.3)
    p.lay(smooth(-.3,.02,c)*.5,"6b4c2c",.6); rust(p,smooth(.05,.3,c))
    drips(p,[(x,y,p.rng.uniform(.3,1.)) for x,y,r in chips if r>.006],"5d351b",.12,.5,.003)
    # Sweating in the cold: runs that have cleaned the dirt.
    p.lay(p.runs([(p.rng.random()*1.02,p.rng.uniform(1.0,1.75),p.rng.uniform(.3,1.)) for _ in range(46)],.8,.004)*.34,"b4bab0",.10,.8)
    for x in (.06,.96):
        for y in (.10,.62,1.18,1.68): p.lay(1.-smooth(.006,.007,np.hypot(p.X-x,p.Y-y)),"6d6f69",.4,None,.001)
    sheet.place("back",p,1.)
    # Blue enamel on the kick panels and on the board the telephone hangs on.
    for name,w,h,d,seed in (("kick",1.25,.36,260.,702),("board",.66,.94,250.,703)):
        # Sun and boots have been at the panels by the ground, and not at the board.
        p = Paint(w,h,d,seed,"5f8192" if name=="kick" else "2b5166",.28)
        n = p.cloud(.3,.01,1.5)
        p.colour *= (.72+.5*n)[...,None]
        p.lay(smooth(.5,.9,n)*.35,"8d9c9e" if name=="kick" else "5d7681",.55)
        grime(p,1. if name=="kick" else .7,.16)
        p.lay(p.scratch(70,.08,.0010,.2,.6,(70,220))*.6,"8a979b",.4)
        chips = [(p.rng.random()*w,p.rng.choice([0.,h])+p.rng.normal()*.012,p.rng.uniform(.003,.016)) for _ in range(int(60*w))]
        chips += [(p.rng.random()*w,p.rng.random()*h,p.rng.uniform(.002,.007)) for _ in range(26)]
        c = blotches(p,chips,.3)
        p.lay(smooth(-.25,.02,c)*.7,"7b7766",.5); rust(p,smooth(.08,.35,c))
        drips(p,[(x,y,p.rng.uniform(.3,1.)) for x,y,r in chips if r>.008],"5d351b",.10,.6,.003)
        # Boots.
        if name=="kick": p.lay(p.scratch(60,.10,.004,.1,.4,(60,190))*smooth(.30,.08,p.Y)*.6,"1a1a18",.5)
        p.height += (p.cloud(.35,.05,2.)-.5)*.006
        sheet.place(name,p,1.)


def metal(sheet):
    # Four lanes of extrusion, each with its two shallow grooves, dull with oxide.
    # What the die has drawn along it is still there under the chalk.
    p = Paint(1.80,.24,300.,711,"8a8d89",.40)
    n,m = p.cloud(.4,.01,1.4,(.25,1.)),p.cloud(.02,.002,1.)
    drawn = p.cloud(.02,.002,1.1,(18.,1.))
    p.colour *= (.60+.48*n+.05*(m-.5)+.13*(drawn-.5))[...,None]
    p.lay(smooth(.40,.80,p.cloud(.22,.006,1.5))*.50,"67665e",.62)
    p.lay(smooth(.52,.95,p.cloud(.10,.004,1.4))*.30,"a6a7a0",.66)		# White bloom of the oxide
    for i in range(4):
        for d,deep in ((.0145,.85),(.0455,.50)):
            g = pen_line(p,[(0.,.06*i+d),(1.8,.06*i+d)],.0026)
            dust = np.exp(-((p.Y-.06*i-d)/.0042)**2)
            p.lay(dust*(.25+.6*n)*deep*.55,"3b3830",.62)
            p.lay(g*deep,"24221e",.66,None,-.0016*deep); p.cavity *= 1.-.5*g*deep
        # The edges have kept their dirt, only hands and hinges have cleaned some.
        rim = np.exp(-np.minimum(np.abs(p.Y-.06*i),np.abs(p.Y-.06*(i+1)))/.0035)
        p.lay(rim*(.55-.5*smooth(.55,.8,n)),"4c4b45",.52)
    p.lay(p.scratch(60,.12,.0008,0.,.12,(80,220))*.35,"aeb0aa",.34)
    p.lay(p.runs([(p.rng.random()*1.8,p.rng.random()*.24,p.rng.uniform(.2,.8)) for _ in range(26)],.05,.005)*.30,"322f27",.6)
    sheet.place("bar",p,1.)
    p = Paint(1.02,1.26,200.,712,"7b7e7a",.42)
    # Tread plate with the river's first cupful on it, needles and boot marks.
    for flip in (0,1):
        u,v = (p.X+p.Y)/.0424+flip*.5,(p.X-p.Y)/.0424+flip*.5
        a,b = np.mod(u,1.)-.5,np.mod(v,1.)-.5
        lug = 1.-smooth(.78,1.,np.hypot((a+b)*1.05 if flip else (a-b)*1.05,(a-b)*3.4 if flip else (a+b)*3.4))
        p.height += lug*.0014; p.lay(lug*.35,"a3a6a1",.28)
    n = p.cloud(.3,.008,1.4)
    p.lay((1.-smooth(0.,.0008,p.height))*(.35+.6*n),"2a261d",.6)
    p.lay(smooth(.35,.6,n),None,.10,.9)
    def litter(pen,to,k):
        for _ in range(130):
            x,y,a,l = p.rng.random()*1.02,p.rng.random()*1.26,p.rng.uniform(0.,3.14),p.rng.uniform(.006,.020)
            pen.line([to(x,y),to(x+np.cos(a)*l,y+np.sin(a)*l)],fill=240,width=max(1,int(.0016*k)))
        for _ in range(8):
            x,y,l = p.rng.random()*1.02,p.rng.random()*1.26,p.rng.uniform(.03,.06)
            pen.ellipse([to(x-l*.5,y+l*.3),to(x+l*.5,y-l*.3)],fill=255)
        for x,y in ((.30,.33),(.71,.88)): pen.ellipse([to(x-.004,y+.013),to(x+.004,y-.013)],fill=255)
    p.lay(p.brush(litter),"2c2112",.6,None,.0006)
    sheet.place("floor",p,1.)
    p = Paint(1.02,1.26,110.,713,"b7b8ac",.42)
    grime(p,.6,.05)
    for i in range(18):
        for z in (.10,1.16):
            m = pen_line(p,[(.18+i*.039,z-.03),(.18+i*.039,z+.03)],.010)
            p.lay(m,"050505",.9,None,-.003)
    c = blotches(p,[(p.rng.random()*1.02,p.rng.choice([.01,1.25]),p.rng.uniform(.01,.03)) for _ in range(9)],.35)
    rust(p,smooth(.0,.3,c)*.8)
    sheet.place("ceiling",p,1.)
    p = Paint(1.20,1.44,95.,714,"6f726c",.55)
    p.colour *= (.55+.7*p.cloud(.5,.02,1.3))[...,None]
    p.lay(smooth(.45,.8,p.cloud(.2,.008,1.2))*.8,"2f3322",.85)		# Moss and needles
    sheet.place("roof",p,1.)


def signs(sheet):
    """Opal acrylic, yellow at the edges, printed from outside."""
    def opal(wide,tall,density,seed):
        p = Paint(wide,tall,density,seed,"dcd8c2",.24)
        # The sheet is as smooth as a plate. What lies on it hangs down from the
        # roof's edge in long soft runs, and what lies in it has fallen to its foot.
        n = p.cloud(.6,.09,1.8)
        edge = np.minimum(np.minimum(p.X,wide-p.X),np.minimum(p.Y,tall-p.Y))
        p.colour *= (.94+.08*n)[...,None]
        p.lay(np.exp(-edge/.030)*.50,"8b7a4c",.4)
        p.lay(p.runs([(p.rng.random()*wide,p.rng.uniform(.86,1.02)*tall,p.rng.uniform(.25,1.)) for _ in range(int(34*wide))],tall*1.15,.010,.006)*.30,"6b5f3e",.4)
        p.lay(p.runs([(p.rng.random()*wide,tall,p.rng.uniform(.4,1.)) for _ in range(int(11*wide))],tall*.7,.004)*.42,"3c3524",.45)
        heap = .010+.022*p.cloud(.32,.05,1.6)[-1:]
        p.lay(smooth(1.35,.55,p.Y/heap)*.86,"2e2616",.5)		# Dead flies and dust along the foot
        flies = [(p.rng.random()*wide,abs(p.rng.normal())*.012+.010,p.rng.uniform(.0025,.0055)) for _ in range(int(46*wide))]
        flies += [(p.rng.random()*wide,p.rng.uniform(.03,.9)*tall,p.rng.uniform(.0018,.0032)) for _ in range(int(9*wide))]
        p.lay(smooth(.0,.4,blotches(p,flies,.5))*.85,"1c160c",.6)
        return p
    p = opal(.98,.262,480.,721)
    ink = p.text("0188",.49,.137,.150,"Barlow-SemiBold.ttf",.560,.010)
    worn = ink*(1.-.42*smooth(.66,.80,p.cloud(.05,.0022,1.5))*smooth(.56,.74,p.cloud(.2,.02)))
    p.lay(worn,"121a24",.34)
    p.lay(p.scratch(24,.10,.0008,0.,.4,(60,200))*.4,"b8b39c",.4)
    for x in (.012,.968):
        for y in (.13,): p.lay(1.-smooth(.0055,.0065,np.hypot(p.X-x,p.Y-y)),"33342f",.4,None,.001)
    sheet.place("number",p,1.)
    p = opal(1.22,.262,340.,722)
    p.lay(p.text("TELEPHONE",.61,.137,.098,"Barlow-SemiBold.ttf",.930,.010),"1c4a66",.34)
    p.lay(p.brush(lambda pen,to,k: [pen.line([to(.03,y),to(1.19,y)],fill=255,width=int(.005*k)) for y in (.036,.236)]),"1c4a66",.34)
    sheet.place("telephone",p,1.)
    p = Paint(OPAL[0],OPAL[1],260.,723,"efece0",.30)
    flies = [(p.rng.random()*OPAL[0],p.rng.random()*OPAL[1],p.rng.uniform(.0020,.0060)) for _ in range(120)]
    p.lay(smooth(.0,.5,blotches(p,flies,.5))*.75,"4a3a20",.6)
    edge = np.minimum(np.minimum(p.X,OPAL[0]-p.X),np.minimum(p.Y,OPAL[1]-p.Y))
    p.shade(np.exp(-edge/.03)*.7,.45)
    p.lay(pen_line(p,[(.12,.03),(.41,.12),(.63,.10)],.0012)*.7,"8d8468",.5)		# Cracked
    # The tube stands a hand over it and shows as a lighter band.
    p.colour *= (.52+.58*np.exp(-((p.Y-OPAL[1]*.5)/.065)**2)*smooth(-.02,.10,edge))[...,None]
    sheet.place("opal",p,1.)


def telephone(sheet):
    W,H = .300,.560
    p = Paint(W,H,800.,731,"9a9d9c",.30)
    n = p.cloud(.12,.003,1.2,(.12,1.))
    p.colour *= (.72+.45*n)[...,None]
    q = lambda x,y: (x+W*.5,y+H*.5)
    face = lambda x0,y0,x1,y1,r: p.brush(lambda pen,to,k: pen.rounded_rectangle([to(*q(x0,y1)),to(*q(x1,y0))],int(r*k),fill=255))
    shell = 1.-face(-.138,-.268,.138,.268,.018)
    p.lay(shell,"111212",.42)
    p.lay(p.brush(lambda pen,to,k: pen.line([to(*q(-.15,-.060)),to(*q(.15,-.060))],fill=255,width=int(.006*k))),"060606",.7,None,-.003)
    # Card with the rates, coin slot, keys, number, vault door, coin return.
    card = face(-.125,.170,.040,.252,.004)
    p.lay(card,"cbc6ae",.45)
    ink = lambda t,x,y,h,w=None,f="Barlow-SemiBold.ttf": p.text(t,*q(x,y),h,f,w)
    p.lay(ink("VALLEY TEL.",-.0425,.238,.0110),"1c4a66",.4)
    for i,(w,x) in enumerate(((.142,-.0425),(.126,-.050),(.138,-.045),(.100,-.063),(.120,-.054))):
        p.lay(face(x-w/2,.2205-i*.0098,x+w/2,.2240-i*.0098,.0008)*(.35+.4*p.cloud(.006,.001,.5)),"25241f",.45)
    p.lay(face(.062,.150,.126,.254,.006),"6d7070",.24,None,.004)
    p.lay(face(.0905,.196,.0955,.236,.001),"040404",.8,None,-.006); p.cavity *= 1.-.8*face(.0905,.196,.0955,.236,.001)
    p.lay(face(.074,.160,.114,.176,.007),"3b3d3d",.3,None,.002)
    p.lay(face(-.012,-.045,.124,.138,.008),"1a1b1b",.38,None,-.001)
    for j in range(4):
        for i in range(3):
            x,y = .020+i*.036,.108-j*.036
            key = face(x-.0135,y-.0125,x+.0135,y+.0125,.003)
            p.lay(key,"a9aba6",.28,None,.003)
            p.lay(ink("123456789*0#"[j*3+i],x,y,.0105),"191919",.4)
            p.lay(key*np.exp(-((p.X-q(x,y)[0])**2+(p.Y-q(x,y)[1])**2)/.008**2)*.35,"5d574a",.45)
    p.lay(face(-.012,-.262+.0,.128,-.078,.006),"7f8282",.26,None,.003)
    c = q(.092,-.170); d = np.hypot(p.X-c[0],p.Y-c[1])
    p.lay(1.-smooth(.0165,.0175,d),"9fa2a1",.2,None,.004); p.lay(1.-smooth(.006,.007,d),"0a0a0a",.6,None,-.004)
    p.lay(face(-.122,-.215,-.034,-.110,.006),"8d908f",.24,None,.004)
    cup = face(-.112,-.205,-.044,-.135,.005)
    p.lay(cup,"0a0a0a",.5,None,-.008); p.cavity *= 1.-.6*cup
    num = face(-.126,.100,-.034,.150,.003); p.lay(num,"cbc6ae",.45); p.lay(ink("0188",-.080,.125,.022),"16212b",.4)
    p.lay(p.scratch(120,.05,.0006,.3,1.,(60,220))*.5*(1.-shell),"c2c4c2",.3)
    p.lay(smooth(.5,.8,p.cloud(.05,.003))*.35,"3a352a",.55)
    chip = blotches(p,[(p.rng.choice([.004,.296]),p.rng.random()*H,p.rng.uniform(.002,.006)) for _ in range(22)],.3)
    p.lay(smooth(-.1,.2,chip),"6f6c64",.4)
    sheet.place("phone",p,1.)
    p = Paint(.340,.200,520.,732,"c3bda3",.55)
    p.lay(p.text("VALLEY TEL.",.120,.170,.016,"Barlow-SemiBold.ttf"),"1c4a66",.5)
    p.lay(p.brush(lambda pen,to,k: pen.rectangle([to(.012,.186),to(.328,.182)],fill=255)),"1c4a66",.5)
    for i in range(9):
        w = p.rng.uniform(.19,.30)
        p.lay(p.brush(lambda pen,to,k: pen.rectangle([to(.016,.146-i*.0145),to(.016+w,.1405-i*.0145)],fill=255))*(.3+.5*p.cloud(.007,.001,.4)),"24231e",.55)
    p.lay(smooth(.4,.8,p.cloud(.08,.003))*.5,"86754c",.6)
    p.lay(p.runs([(p.rng.random()*.34,.2,p.rng.uniform(.4,1.)) for _ in range(9)],.18,.006)*.45,"6d5c38",.6)
    sheet.place("placard",p,1.)


def pane():
    """A pane of the door from outside: breath in red, scratches in green, beads
    in blue, dirt in alpha. The side panes take pieces of it."""
    p = Paint(.866,1.30,590.7,761)
    X,Y = p.X/p.wide,p.Y/p.tall
    n,m,o = p.cloud(.35,.02,1.5),p.cloud(.06,.004,1.2),p.cloud(.012,.0017,.8)
    edge = np.minimum(np.minimum(p.X,p.wide-p.X),np.minimum(p.Y,p.tall-p.Y))
    # The metal is colder than the middle, and the tube keeps the top clear.
    breath = np.exp(-edge/.10)*.55+(1.-smooth(.12,.82,Y+.30*(n-.5)))*.95+.10
    breath *= .62+.60*n+.25*(m-.5)
    # Somebody wiped it at the height of a face, some time ago.
    def sweep(pen,to,k):
        for x,y,r,a,b,w in ((.62,.72,.30,1.95,3.10,.075),(.66,.66,.31,1.90,2.95,.070),(.58,.78,.26,2.10,3.00,.060)):
            line = [to((x+np.cos(t)*r)*1.0,(y+np.sin(t)*r*.62)*1.30-.02) for t in np.linspace(a,b,18)]
            pen.line(line,fill=235,width=int(w*k),joint="curve")
    wiped = p.brush(sweep,.004)
    streaks = p.cloud(.05,.0017,1.,(.10,1.))
    breath *= 1.-wiped*(.62+.30*streaks)
    # What has run down since, and the lower rim of the wiping that it ran from.
    runs = p.runs([(p.rng.random()*p.wide,p.rng.uniform(.25,1.)*p.tall,p.rng.uniform(.4,1.)) for _ in range(62)],.9,.0042,.012,.7)
    runs = np.maximum(runs,p.runs([(p.rng.uniform(.25,.60),p.rng.uniform(.80,.94),p.rng.uniform(.6,1.)) for _ in range(13)],.7,.0045,.010,.7))
    breath *= 1.-.85*np.clip(runs*1.5,0.,1.)
    beads = np.zeros_like(X)
    count = 5200
    x,y,r = p.rng.random(count)*p.wide,p.rng.random(count)*p.tall,np.exp(p.rng.normal(-6.75,.42,count))
    wet = ndimage.map_coordinates(breath+.7*np.clip(runs,0.,1.),[(p.tall-y)*p.density,x*p.density],order=1,mode="nearest")
    for i in np.flatnonzero(p.rng.random(count)<.15+1.2*wet):
        a,b = int((x[i]-3.*r[i])*p.density),int((x[i]+3.*r[i])*p.density)+2
        c,d = int((p.tall-y[i]-3.*r[i])*p.density),int((p.tall-y[i]+3.*r[i])*p.density)+2
        a,c = max(a,0),max(c,0)
        if a>=p.w or c>=p.h: continue
        q = np.hypot(p.X[c:d,a:b]-x[i],(p.Y[c:d,a:b]-y[i])*.86)/r[i]
        beads[c:d,a:b] = np.maximum(beads[c:d,a:b],np.clip(1.25-q,0.,1.))
    breath = np.clip(breath*(1.-.9*np.clip(beads*2.,0.,1.))*(.85+.35*(o-.5)*2.),0.,1.)
    # Scratches: thirty-six years of rings, keys and coat buttons.
    marks = np.zeros_like(X)
    for k,l,w,a,sp in ((420,.05,.0008,.4,.8),(260,.12,.0007,1.4,.5),(90,.25,.0009,.1,.35),(700,.018,.0008,0.,1.6)):
        marks = np.maximum(marks,p.scratch(k,l,w,a,sp,(40,190)))
    hot = np.exp(-((X-.80)/.20)**2-((Y-.40)/.22)**2)		# Round the handle
    marks = np.clip(marks*(.45+1.2*hot+.5*smooth(.45,.8,n)),0.,1.)
    dirt = np.clip(np.exp(-edge/.018)*.8+(1.-smooth(0.,.10,Y))*.5+smooth(.5,.85,m)*.22+hot*.30*smooth(.3,.7,m),0.,1.)
    a = np.dstack([breath,marks,np.clip(beads,0.,1.),dirt])
    a = np.floor(np.clip(a,0.,1.)*[63.,63.,63.,31.]+p.rng.random(a.shape))*[255./63.,255./63.,255./63.,255./31.]
    Image.fromarray(np.clip(a,0,255).astype(np.uint8),"RGBA").save(STORM/"box_pane.png",optimize=True)


def stocks(sheet):
    for name,colour,rough,seed,size in (("rubber","101010",.6,1,.24),("black","1e2021",.28,2,.24),("chrome","b2b5b4",.13,3,.24),("steel","6c6f6d",.42,4,.24),
            ("vinyl","20242a",.55,5,.24),("paper","c6c1b0",.7,6,.20),("amber","d98a2a",.16,7,.20)):
        p = Paint(size,size,330.,740+seed,colour,rough)
        n,m = p.cloud(.10,.004),p.cloud(.02,.001)
        p.colour *= (.74+.46*n)[...,None]
        p.rough = np.clip(p.rough+(n-.5)*.22,.05,.95)
        if name in ("steel","chrome"):
            chip = blotches(p,[(p.rng.random()*size,p.rng.random()*size,p.rng.uniform(.002,.007)) for _ in range(6)],.3)
            rust(p,smooth(.05,.3,chip)*.7)
        if name=="amber": p.height += (.5+.5*np.cos(p.X*2.*np.pi/(size/14.)))*.004
        p.height += (m-.5)*.0001
        sheet.place(name,p,1.,True)
    p = Paint(1.60,.40,120.,751,"77746a",.80)
    p.colour *= (.55+.75*p.cloud(.4,.008,1.2))[...,None]
    p.lay(smooth(.5,.0,p.Y/.4)*.8,"2b2a1c",.6); p.height += (p.cloud(.03,.004,1.)-.5)*.003
    c = blotches(p,[(p.rng.random()*1.6,.39,p.rng.uniform(.01,.035)) for _ in range(12)],.4)
    p.lay(smooth(0.,.3,c)*.8,"8b8779",.9,None,-.006)
    sheet.place("concrete",p,1.,True)
    p = Paint(.46,1.05,150.,752,"b5832a",.42)
    p.colour *= (.60+.6*p.cloud(.3,.01,1.4))[...,None]
    p.lay(pen_line(p,[(0.,.911),(.46,.911)],.080),"b9b6a6",.45); p.lay(pen_line(p,[(0.,.911),(.46,.911)],.030),"17181a",.5)
    c = blotches(p,[(p.rng.random()*.46,p.rng.random()*1.05,p.rng.uniform(.004,.020)) for _ in range(40)],.4)
    p.lay(smooth(-.2,.05,c)*.6,"6d6a5c",.6); rust(p,smooth(.05,.3,c))
    grime(p,.7,.02)
    sheet.place("post",p,1.)


def sheets():
    s = Sheet()
    panels(s); metal(s); signs(s); telephone(s); stocks(s)
    s.pack()
    return s


class Box(Job):
    """Shell is what stands still, Door hangs on its hinges, Handset on its hook."""
    parts = ("Shell","Door","Handset","Ring")

    # What kind of thing a face is goes into the first number, metal into the second.
    PLAIN,SIGN,OPAL,AMBER,LAMP = 0.,.25,.5,.75,1.

    def beam(self,m,a,b,size,lane=0,axes=None,name="bar",bevel=.004):
        """A length of extrusion from a to b, so wide and so deep."""
        a,b = np.asarray(a,float),np.asarray(b,float)
        long_ = np.linalg.norm(b-a)
        part = (name,(.02,min(.98,.02+long_/1.85)),(.25*lane+.012,.25*lane+.238)) if name=="bar" else name
        m.slab((a+b)*.5,(long_,size[0],size[1]),part,axes=axes,bevel=bevel)

    def frame_(self):
        m = self.part["Shell"]
        m.tone,m.data = (1.,1.,1.),(self.PLAIN,1.)
        for s in (-1.,1.):
            for i,z in enumerate((BACK+.029,FRONT-.029)):
                self.beam(m,(s*(WIDE-.029),FLOOR-.01,z),(s*(WIDE-.029),HEAD,z),(.058,.058),(i*2+(s>0.))%4,UP,bevel=.007)
            self.beam(m,(s*(WIDE-.024),FLOOR,MID),(s*(WIDE-.024),HEAD,MID),(.040,.040),2,[[0.,1.,0.],[0.,0.,s],[s,0.,0.]],bevel=.005)
            for k,(y,h) in enumerate(((-.200,.046),(.205,.046),(.672,.036),(1.512,.046))):
                self.beam(m,(s*(WIDE-.026),y,FRONT-.05),(s*(WIDE-.026),y,BACK+.05),(h,.042),k,outward(s),bevel=.005)
            # Kick panels, and the rubber round every pane.
            m.data = (self.PLAIN,0.)
            m.slab((s*(WIDE-.028),.0025,MID),(FRONT-BACK-.10,.370,.012),"kick",axes=outward(s),bevel=.002)
            for z0,z1 in ((BACK+.058,MID-.020),(MID+.020,FRONT-.058)):
                for y0,y1 in ((.228,.654),(.690,1.489)):
                    for z in (z0+.004,z1-.004): m.slab((s*(WIDE-.026),(y0+y1)*.5,z),(y1-y0,.008,.020),"rubber",axes=[[0.,1.,0.],[0.,0.,s],[s,0.,0.]],bevel=.002)
                    for y in (y0+.004,y1-.004): m.slab((s*(WIDE-.026),y,(z0+z1)*.5),(z1-z0,.008,.020),"rubber",axes=outward(s),bevel=.002)
            m.data = (self.PLAIN,1.)
        # Back wall: enamelled steel, ribbed aluminium outside.
        m.data = (self.PLAIN,0.)
        m.slab((0.,(FLOOR+HEAD)*.5,-.214),(1.02,HEAD-FLOOR,.012),"back","kick",bevel=.002)
        m.data = (self.PLAIN,1.)
        self.beam(m,(-.50,-.200,-.196),(.50,-.200,-.196),(.046,.024),1,np.eye(3),bevel=.004)
        self.beam(m,(-.50,1.512,-.196),(.50,1.512,-.196),(.046,.024),2,np.eye(3),bevel=.004)
        for x in (-.492,.492): self.beam(m,(x,FLOOR,-.200),(x,HEAD,-.200),(.016,.020),3,UP,bevel=.003)
        # Floor and sill.
        m.data = (self.PLAIN,.8)
        m.slab((0.,FLOOR-.008,MID),(1.02,1.26,.016),"floor",axes=UPWARD,bevel=.002)
        m.data = (self.PLAIN,1.)
        self.beam(m,(-.50,FLOOR+.006,FRONT-.028),(.50,FLOOR+.006,FRONT-.028),(.056,.030),0,UPWARD,bevel=.005)
        m.data = (self.PLAIN,0.)
        m.slab((0.,-.43,MID),(1.509,.36,1.229),"concrete",axes=[[0.,0.,1.],[0.,1.,0.],[-1.,0.,0.]],bevel=.016)
        for s in (-1.,1.): m.slab((0.,-.43,MID+s*.7535),(1.22,.355,.004),"concrete",axes=[[s,0.,0.],[0.,1.,0.],[0.,0.,s]],bevel=.001)

    def head(self):
        m = self.part["Shell"]
        m.data = (self.PLAIN,0.)
        m.slab((0.,HEAD+.006,MID),(1.02,1.26,.010),"ceiling",axes=DOWNWARD,bevel=.001)
        m.data = (self.OPAL,0.)
        m.slab((0.,HEAD-.003,OPAL[2]),(OPAL[0],OPAL[1],.004),"opal",axes=DOWNWARD,bevel=.001)
        m.data = (self.PLAIN,1.)
        m.slab((0.,TOP-.012,MID),(1.06,1.30,.004),"ceiling",axes=DOWNWARD,bevel=.001)		# White inside, for the signs
        for s in (-1.,1.):
            self.beam(m,(s*(OPAL[0]*.5+.007),HEAD-.007,OPAL[2]-OPAL[1]*.5-.014),(s*(OPAL[0]*.5+.007),HEAD-.007,OPAL[2]+OPAL[1]*.5+.014),(.014,.016),1,[[0.,0.,1.],[1.,0.,0.],[0.,1.,0.]],bevel=.003)
            self.beam(m,(-OPAL[0]*.5,HEAD-.007,OPAL[2]+s*(OPAL[1]*.5+.007)),(OPAL[0]*.5,HEAD-.007,OPAL[2]+s*(OPAL[1]*.5+.007)),(.014,.016),2,DOWNWARD,bevel=.003)
        # Signs on three sides and a blind panel behind, in angles of aluminium.
        y = (HEAD+TOP)*.5+.002
        m.data = (self.SIGN,0.)
        m.slab((0.,y,FRONT+.008),(1.05,.262,.004),"number",bevel=.0008)
        for s in (-1.,1.): m.slab((s*(WIDE+.005),y,MID),(1.28,.262,.004),"telephone",axes=outward(s),bevel=.0008)
        m.data = (self.PLAIN,1.)
        m.slab((0.,y,BACK-.006),(1.06,.270,.006),("bar",(0.,1.),(0.,1.)),axes=[[-1.,0.,0.],[0.,1.,0.],[0.,0.,-1.]],bevel=.001)
        for k,h in enumerate((HEAD+.012,TOP-.012)):
            for s in (-1.,1.):
                self.beam(m,(s*(WIDE+.002),h,FRONT+.012),(s*(WIDE+.002),h,BACK-.010),(.024,.024),k+1,outward(s),bevel=.004)
            self.beam(m,(-WIDE-.012,h,FRONT+.004),(WIDE+.012,h,FRONT+.004),(.024,.024),k,np.eye(3),bevel=.004)
        for s in (-1.,1.):
            for z in (FRONT+.004,BACK-.004): self.beam(m,(s*(WIDE-.012),HEAD,z),(s*(WIDE-.012),TOP,z),(.044,.026),3,UP,bevel=.004)
            for x in (s*.36,): m.bolt((x,HEAD+.012,FRONT+.016),(0.,0.,1.),.006,.003,"steel")
        # Roof, folded down all round, with a crown that sheds the rain.
        m.data = (self.PLAIN,.6)
        m.slab((0.,TOP+.012,MID),(1.186,1.410,.026),"roof",axes=UPWARD,bevel=.006,bow=.012)
        m.data = (self.PLAIN,1.)
        for s in (-1.,1.):
            self.beam(m,(s*.592,TOP+.002,FRONT+.036),(s*.592,TOP+.002,BACK-.036),(.046,.007),1,outward(s),bevel=.002)
            self.beam(m,(-.594,TOP+.002,MID+s*.705),(.594,TOP+.002,MID+s*.705),(.046,.007),2,[[s,0.,0.],[0.,1.,0.],[0.,0.,s]],bevel=.002)

    def lamps(self):
        """The ringer on the roof, and the two lamps for the line test."""
        m = self.part["Shell"]
        m.data = (self.PLAIN,.6)
        old = m.within((BEACON[0],0.,BEACON[2]))
        m.lathe([(.106,1.858),(.106,1.878),(.092,1.900),(.086,1.940),(.093,1.945),(.093,1.964),(.070,1.968),(.001,1.968)],"steel",18)
        m.data = (self.AMBER,0.)
        m.lathe([(.081,1.966),(.085,1.985),(.085,2.040),(.077,2.066),(.046,2.084),(.001,2.089)],"amber",22,u=(0.,1.),hard=.2)
        m.data = (self.PLAIN,.8)
        for i in range(4):
            a = np.pi*(.25+.5*i); c,s = np.cos(a),np.sin(a)
            m.pipe([(c*.096,1.955,s*.096),(c*.099,2.045,s*.099),(c*.080,2.092,s*.080),(c*.030,2.112,s*.030)],.0030,"steel",5)
        a = np.linspace(0.,2.*np.pi,17)
        for r,h in ((.100,2.018),(.030,2.112)): m.pipe(np.stack([np.cos(a)*r,np.full_like(a,h),np.sin(a)*r],-1),.0030,"steel",5,caps=False)
        m.frame = old
        # They lie flat behind the edge of the roof, where nobody sees them from
        # the station until they burn.
        for s in (-1.,1.):
            old = m.within((s*.378,1.858,.760))
            m.data = (self.PLAIN,0.)
            m.lathe([(.047,.0),(.047,.011),(.041,.014)],"black",12)
            m.data = (self.LAMP,0.)
            m.lathe([(.041,.012),(.024,.016),(.001,.017)],"chrome",12,hard=.1,across=.13)
            m.frame = old

    def telephone(self):
        m = self.part["Shell"]
        m.data = (self.PLAIN,0.)
        m.slab((0.,.900,-.119),(.650,.930,.178),"board",bevel=.010)
        # The shelf, worn to the steel along its edge.
        m.slab((0.,.411,.019),(.721,.507,.053),("board",(.1,.9),(.05,.75)),axes=UPWARD,bevel=.012)
        m.data = (self.PLAIN,1.)
        m.pipe([(-.352,.415,.268),(.352,.415,.268)],.0105,"steel",8)
        for s in (-1.,1.): m.slab((s*.30,.330,-.03),(.012,.150,.30),"steel",bevel=.003)
        m.data = (self.PLAIN,.55)
        m.slab((-.020,.853,.0460),(.300,.560,.152),"black",bevel=.012)
        m.slab((-.020,.853,.1285),(.296,.556,.016),"phone",bevel=.007)
        m.data = (self.PLAIN,1.)
        for y in (.776,1.050):
            old = m.within((HOOK[0],y,.133),[[1.,0.,0.],[0.,0.,1.],[0.,-1.,0.]])
            m.lathe([(.047,.0),(.047,.007),(.040,.012),(.034,.004),(.001,.003)],"chrome",18,across=.12)
            m.frame = old
        for s in (-1.,1.): m.slab((HOOK[0]+s*.042,1.006,.150),(.010,.040,.034),"chrome",bevel=.003)
        m.slab((.074,1.055,.139),(.052,.092,.014),"chrome",bevel=.004)
        m.slab((.074,1.060,.147),(.0045,.044,.004),"black",bevel=.001)
        m.pipe([(-.150,.606,.118),(-.150,.588,.134),(-.150,.572,.134)],.0095,"chrome",8)
        m.data = (self.PLAIN,0.)
        m.slab((0.,1.256,-.027),(.340,.200,.003),"placard",axes=turn(0.,0.,.012),bevel=.0006,bow=.002)
        # Directories on their rail. One binder has lost its book.
        m.data = (self.PLAIN,1.)
        m.pipe([(-.29,.352,.02),(.29,.352,.02)],.007,"chrome",7)
        m.data = (self.PLAIN,0.)
        for x,w,lean in ((-.170,.050,.05),(-.095,.044,-.03),(.140,.012,.10)):
            axes = turn(np.pi*.5+lean*.6,0.,lean)
            m.slab((x,.205,.030),(.235,.290,w),"vinyl",axes=axes,bevel=.004)
            if w>.02: m.slab((x+.001,.204,.040),(.222,.284,w-.010),"paper",axes=axes,bevel=.002)
        # Somebody has left a cup.
        old = m.within((-.268,.4375,.085))
        m.tone = (.82,.80,.72)
        m.lathe([(.001,.002),(.027,.002),(.0355,.084),(.0375,.086),(.0355,.088),(.034,.084),(.026,.010),(.001,.010)],"paper",16)
        m.frame = old; m.tone = (1.,1.,1.)

    def posts(self):
        m = self.part["Shell"]
        m.data = (self.PLAIN,0.)
        for s in (-1.,1.):
            old = m.within((s*.786,0.,.06))
            m.lathe([(.073,-.61),(.073,.385),(.062,.402),(.036,.412),(.001,.415)],"post",16,v=(.02,.94,.96,.98,.99),hard=.1)
            m.frame = old

    def door(self):
        m = self.part["Door"]
        m.tone,m.data = (1.,1.,1.),(self.PLAIN,1.)
        low,high,far = -.198,1.526,.974
        for i,x in enumerate((.030,far-.028)): self.beam(m,(x,low,0.),(x,high,0.),(.056,.042),i*2,UP,bevel=.006)
        for k,(y,h) in enumerate(((low+.024,.048),(.195,.046),(high-.024,.048))): self.beam(m,(.056,y,0.),(far-.054,y,0.),(h,.040),k,np.eye(3),bevel=.005)
        self.beam(m,(.050,.672,-.020),(far-.048,.672,-.020),(.034,.022),3,np.eye(3),bevel=.004)
        m.pipe([(.867,.560,.021),(.867,.560,.070),(.867,.585,.088),(.867,.935,.088),(.867,.960,.070),(.867,.960,.021)],.0125,"chrome",9)
        for h in (-.05,.70,1.40):
            m.pipe([(.0,h-.055,.020),(.0,h+.055,.020)],.0115,"steel",8)
            m.slab((.020,h,.0225),(.044,.100,.004),"steel",bevel=.001)
        m.data = (self.PLAIN,0.)
        m.slab((far*.5,.0,0.),(far-.10,.350,.012),"kick",axes=[[1.,0.,0.],[0.,1.,0.],[0.,0.,1.]],bevel=.002)
        for x in (.062,far-.060): m.slab((x,.845,0.),(1.260,.008,.022),"rubber",axes=UP,bevel=.002)
        for y in (.222,1.474): m.slab((far*.5,y,0.),(far-.11,.008,.022),"rubber",bevel=.002)
        m.slab((.500,1.500,.0215),(.150,.030,.0016),("placard",(.05,.60),(.80,.97)),bevel=.0004)

    def handset(self):
        def f(p):
            x,y,z = p.T
            arc = z-.026+.75*y*y			# The grip stands off, the ends lean in.
            grip = both(both(np.abs(x)-.0165,np.abs(arc)-.0125,.010),np.abs(y)-.152,.008)
            cups = np.minimum.reduce([both(hyp(x,y-s*.137)-.0315+.10*np.maximum(0.,z+.02),np.abs(z+.036)-.040,.009) for s in (-1.,1.)])
            return either(grip,cups,.012)
        p,k = skin(f,(-.05,-.18,-.09),(.05,.18,.06),.0055)
        p,k = thin(p,k,1100,f)
        m = self.part["Handset"]
        m.tone,m.data = (1.,1.,1.),(self.PLAIN,0.)
        m.lay(p,k,fold_normals(p,k,f),"black",stock(.24))
        m.data = (self.PLAIN,1.)
        m.pipe([(0.,-.150,-.020),(0.,-.176,-.020)],.0085,"chrome",8)

    def ring(self):
        """What Lyle asks for, on the shelf. A thin band and a stone."""
        m = self.part["Ring"]
        m.tone,m.data = (1.,1.,1.),(self.PLAIN,1.)
        a = np.linspace(0.,2.*np.pi,19)
        m.pipe(np.stack([np.cos(a)*.0105,.0022+0.*a,np.sin(a)*.0105],-1),.0021,"chrome",7,caps=False)
        m.dome((0.,.0046,.0105),(0.,1.,.25),.0036,.0024,"paper",2,8)
        m.cols[0] = [c+SILL for c in m.cols[0]]

    def build(self):
        self.ring(); self.frame_(); self.head(); self.lamps(); self.telephone(); self.posts(); self.door(); self.handset()
        return self


# Light.
def corners(m):
    """A mesh with nothing shared: rows of attributes, three to a triangle."""
    (p,n,t,uv,colour,data,pivot),faces = m.arrays()
    area = np.linalg.norm(np.cross(p[faces[:,1]]-p[faces[:,0]],p[faces[:,2]]-p[faces[:,0]]),axis=1)
    faces = faces[area>1e-9]
    return [a[faces.reshape(-1)] for a in (p,n,t,uv,colour,data)]


def unfold(p,margin):
    """A place of its own on the light map for every face."""
    import bpy
    q,back = np.unique(np.round(p/2e-5).astype(np.int64),axis=0,return_inverse=True)
    mesh = bpy.data.meshes.new("box")
    mesh.from_pydata((q*2e-5).tolist(),[],back.reshape(-1,3).tolist())
    item = bpy.data.objects.new("box",mesh)
    bpy.context.scene.collection.objects.link(item)
    assert len(mesh.polygons)==len(p)//3
    bpy.context.view_layer.objects.active = item
    item.select_set(True)
    mesh.uv_layers.new(name="light")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=np.radians(50.),island_margin=0.,area_weight=0.,correct_aspect=False,scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True,scale=True,margin_method="FRACTION",margin=margin,shape_method="CONVEX")
    bpy.ops.object.mode_set(mode="OBJECT")
    uv = np.empty(len(p)*2); mesh.uv_layers["light"].data.foreach_get("uv",uv)
    bpy.data.objects.remove(item); bpy.data.meshes.remove(mesh)
    return uv.reshape(-1,2)


def trace(rows,where,sheet):
    """Cycles, twice: the tube with everything it bounces off, then the sodium
    lamp behind the box. What reaches a matt white face, over pi."""
    import bpy
    p,n,_,uv,colour,data = rows
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.render.threads_mode = "FIXED"; scene.render.threads = 2
    scene.cycles.max_bounces = 7; scene.cycles.diffuse_bounces = 7
    scene.world = bpy.data.worlds.new("night"); scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[1].default_value = 0.
    mesh = bpy.data.meshes.new("lit")
    mesh.from_pydata(p.tolist(),[],np.arange(len(p)).reshape(-1,3).tolist())
    layer = mesh.uv_layers.new(name="sheet"); layer.data.foreach_set("uv",np.c_[uv[:,0],1.-uv[:,1]].reshape(-1))
    layer = mesh.uv_layers.new(name="light"); layer.data.foreach_set("uv",where.reshape(-1))
    mesh.uv_layers.active = layer
    mesh.polygons.foreach_set("use_smooth",np.ones(len(p)//3,bool))
    mesh.normals_split_custom_set(n.tolist())
    paint = bpy.data.images.new("paint",lot_kit.SIDE,lot_kit.SIDE,float_buffer=True,is_data=True)
    c = sheet.colour[...,:3]; c = np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
    paint.pixels.foreach_set(np.dstack([c,np.ones(c.shape[:2])])[::-1].astype(np.float32).reshape(-1))
    image = bpy.data.images.new("light",LIGHT,LIGHT,float_buffer=True,is_data=True)
    kinds = (data[::3,0]*4.+.5).astype(int)
    slots = []
    for kind in range(5):
        mat = bpy.data.materials.new("kind%d" % kind); mat.use_nodes = True
        tree = mat.node_tree; tree.nodes.clear()
        out = tree.nodes.new("ShaderNodeOutputMaterial")
        pic = tree.nodes.new("ShaderNodeTexImage"); pic.image = paint
        at = tree.nodes.new("ShaderNodeUVMap"); at.uv_map = "sheet"
        tree.links.new(at.outputs[0],pic.inputs[0])
        shade = tree.nodes.new("ShaderNodeBsdfTranslucent" if kind==1 else "ShaderNodeBsdfDiffuse")
        if kind==1: shade.inputs[0].default_value = (.45,.45,.42,1.)
        else: tree.links.new(pic.outputs[0],shade.inputs[0])
        tree.links.new(shade.outputs[0],out.inputs[0])
        target = tree.nodes.new("ShaderNodeTexImage"); target.image = image
        tree.nodes.active = target
        mesh.materials.append(mat); slots.append(mat)
    mesh.polygons.foreach_set("material_index",kinds.astype(np.int32))
    item = bpy.data.objects.new("lit",mesh); scene.collection.objects.link(item)
    bpy.context.view_layer.objects.active = item; item.select_set(True)
    def lamp(kind,**keys):
        light = bpy.data.lights.new("lamp",kind)
        spot = bpy.data.objects.new("lamp",light); scene.collection.objects.link(spot)
        for k,v in keys.items(): setattr(light,k,v)
        return spot
    def bake(samples,passes):
        scene.cycles.samples = samples
        bpy.ops.object.bake(type="DIFFUSE",pass_filter=passes,margin=6,margin_type="EXTEND",use_clear=True,uv_layer="light")
        a = np.empty(LIGHT*LIGHT*4,np.float32); image.pixels.foreach_get(a)
        return a.reshape(LIGHT,LIGHT,4)[::-1,:,:3].astype(float)
    # Power of a panel of radiance L is pi*L*area. L is one here.
    panel = lamp("AREA",shape="RECTANGLE",size=OPAL[0]-.02,size_y=OPAL[1]-.02,energy=np.pi*(OPAL[0]-.02)*(OPAL[1]-.02),color=(1.,1.,1.))
    panel.location = (0.,HEAD-.0065,OPAL[2]); panel.rotation_euler = (-np.pi*.5,0.,0.)		# It shines along -Y.
    a = np.linspace(0.,2.*np.pi,9)[:-1]
    ring = np.c_[np.zeros(8),np.cos(a)*.013,np.sin(a)*.013]+[0.,HEAD+.135,OPAL[2]]
    glass = bpy.data.meshes.new("tube")
    glass.from_pydata(np.vstack([ring-[.29,0.,0.],ring+[.29,0.,0.]]).tolist(),[],[(i,(i+1)%8,(i+1)%8+8,i+8) for i in range(8)])
    mat = bpy.data.materials.new("tube"); mat.use_nodes = True
    tree = mat.node_tree; tree.nodes.clear()
    shine = tree.nodes.new("ShaderNodeEmission"); shine.inputs[1].default_value = TUBE
    tree.links.new(shine.outputs[0],tree.nodes.new("ShaderNodeOutputMaterial").inputs[0])
    glass.materials.append(mat)
    tube = bpy.data.objects.new("tube",glass); scene.collection.objects.link(tube)
    near = bake(24 if DRAFT else 420,{"DIRECT","INDIRECT"})
    for x in (panel,tube): bpy.data.objects.remove(x)
    # In the frame of the box the station's +X is +Z, and its -Z is +X.
    d = SODIUM-AT; d = np.array([-d[2],d[1],d[0]])
    far = lamp("POINT",shadow_soft_size=.14,energy=4.*np.pi,color=(1.,1.,1.))	# One candela
    far.location = d
    sodium = bake(16 if DRAFT else 96,{"DIRECT"})
    return near,sodium.mean(-1)


def boards(q):
    """The middle of the flat piece each triangle belongs to, and for each piece
    of two the corners: on the seam in the one and in the other, then the two
    that lie across from it."""
    t = q.reshape(-1,3,3)
    flat = np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0])
    flat /= np.linalg.norm(flat,axis=1,keepdims=True)
    middle,halves,k = t.mean(1),[],0
    while k<len(t)-1:
        same = [(i,j) for i in range(3) for j in range(3) if np.abs(t[k,i]-t[k+1,j]).max()<1e-6]
        if len(same)==2 and flat[k]@flat[k+1]>.9999:
            (a,c),(b,d) = same
            middle[k] = middle[k+1] = (t[k,a]+t[k,b])*.5
            halves.append((3*k+a,3*k+b,3*k+3+c,3*k+3+d,3*k+3-a-b,3*k+6-c-d))
            k += 1
        k += 1
    return middle,np.array(halves,int).reshape(-1,6)


def level(light,halves):
    """One slope of light over both halves of a board. Anything else shows the
    seam between them as a ruled line from corner to corner."""
    a,b,c,d,e,f = halves.T
    one,two = (light[a]+light[c])*.5,(light[b]+light[d])*.5
    twist = (one+two-light[e]-light[f])*.25
    light[a] = light[c] = one-twist; light[b] = light[d] = two-twist
    light[e] += twist; light[f] += twist


TUBE = 2.2		# Radiance of the tube behind the signs, where the panel under it has one.


def main():
    if "--paint" in sys.argv: return sheets().save("box")
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pane()
    s = sheets()
    s.save("box")
    box = Box(s).build()
    rows = {k:corners(m) for k,m in box.part.items()}
    # The handset is always in somebody's way and takes its light from a formula.
    shift = {"Shell":np.zeros(3),"Door":HINGE,"Handset":HOOK,"Ring":np.zeros(3)}
    still = ("Shell","Door")
    p = np.vstack([rows[k][0]+shift[k] for k in still])
    where = unfold(p,.0035)
    joined = [np.concatenate([rows[k][i] for k in still]) for i in range(6)]
    joined[0] = p
    if not KEPT:
        near,sodium = trace(joined,where,s)
        print("tube: brightest",near.max().round(2),"middle",np.median(near[near>0.]).round(3),"sodium",sodium.max().round(4))
        a = np.sqrt(np.clip(near/MOST,0.,1.)); b = np.sqrt(np.clip(sodium/FAR,0.,1.))
        noise = np.random.default_rng(8).random((LIGHT,LIGHT,1))
        out = np.dstack([a,b])
        Image.fromarray(np.clip(np.floor(out*255.+noise),0,255).astype(np.uint8),"RGBA").save(STORM/"box_light.png",optimize=True)
    # Sky over each point, with everything in the way but the glass.
    shade = Shadow()
    shade.add(p,np.arange(len(p)).reshape(-1,3))
    nodes,at = [],0
    for k in box.parts:
        q,n,t,uv,colour,data = rows[k]
        # The corners of a board lie under its frame. Ask a hand's breadth inside.
        middle,halves = boards(q)
        middle = middle.repeat(3,0)-q
        far = np.linalg.norm(middle,axis=1,keepdims=True)
        light,_ = shade.sky(q+shift[k]+middle*np.where(far>.12,np.minimum(.4,.07/np.maximum(far,1e-6)),0.),n,2.2,48)
        level(light,halves)
        places = np.full((len(q),2),.0)
        if k in still: places = where[at:at+len(q)]; at += len(q)
        part = Loose(q,n,t,uv,np.c_[colour[:,:3],colour[:,3]*light],np.c_[places[:,0],1.-places[:,1]])
        nodes.append((k,[("Box",part,data)]))
    ship(STORM/"box_0188.glb",nodes)
    return box


class Loose:
    """Rows of corners, for ship()."""
    def __init__(self,*rows): self.rows = rows
    def arrays(self):
        p = self.rows[0]
        return (*self.rows,None),np.arange(len(p)).reshape(-1,3)


if __name__=="__main__": main()
