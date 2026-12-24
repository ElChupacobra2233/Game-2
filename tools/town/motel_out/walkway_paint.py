"""What the walkway, its river and Fire 2 are made of, one patch each, in metres.

Colours are dry and in daylight; the rain is added by game/town/air/solid.gdshader.
Everything is painted here from seeded noise, nothing is taken from elsewhere.
"""
import sys
from pathlib import Path
import numpy as np
from scipy import ndimage
sys.dont_write_bytecode = True
HERE = Path(__file__).resolve()
ROOT = HERE.parents[3]
sys.path.insert(0,str(ROOT/"tools"/"storm"))
from lot_kit import Paint,Sheet,mix,smooth,tint
from lot_paint import blotches,drips,rust
import lot_paint
from PIL import Image
from court_paint import webp

BOARD = .24			# One plank of the deck.
OUT = ROOT/"game"/"town"/"motel"


def timber(p,each,tones,light,dark,seed=0.,cup=.0016):
    """Old boards, one over the other, the grain along them. Gives the row, the
    height within it and the fibre."""
    n = len(tones)
    row = np.minimum((p.Y/each).astype(int),n-1)
    y = p.Y-row*each
    ring = np.zeros_like(y)
    knots = []
    for i in range(n):
        off,tilt = p.rng.uniform(-3.,3.),p.rng.normal()*.010
        mine = [(p.rng.uniform(0.,p.wide),p.rng.uniform(.03,each-.03),p.rng.uniform(.008,.017)) for _ in range(int(2+p.wide*1.2))]
        v = y+(p.cloud(.9,.05,2.,(1.8,.3))-.5)*.05+tilt*(p.X-p.wide*.5)
        for kx,ky,kr in mine:
            d = np.hypot((p.X-kx)*.34,y-ky)
            v = v+np.sign(y-ky)*kr*np.exp(-(d/(kr*2.2))**2)*1.1
        r = np.sin(v*330.+off+3.*np.sin(v*61.+off))*.5+.5
        for kx,ky,kr in mine:
            d = np.hypot((p.X-kx)*.8,y-ky)/kr
            r = np.where((d<1.)&(row==i),.30*np.sin(d*15.)*.5+.02,r)
            knots.append((kx,ky+i*each,kr))
        ring = np.where(row==i,r,ring)
    fibre = p.cloud(.05,.0012,.9,(3.2,.05))
    p.colour = mix(tint(dark),tint(light),(.12+.48*ring+1.1*(fibre-.5)+.3*(p.cloud(.5,.02)-.5)).clip(0.,1.)[...,None])*np.asarray(tones)[row][...,None]
    # Soft wood is washed out between the hard rings, so they stand up.
    p.height += ring*.0011+(fibre-.5)*.0022+cup*(np.abs(y/each-.5)*2.)**2
    p.rough = .80+.14*(1.-ring)
    split = smooth(.79,.87,p.cloud(.16,.0012,.9,(3.4,.022)))
    p.lay(split,"0d0b08",.95,None,-.004)
    return row,y,fibre,ring


def deck(s):
    """Four planks: trodden, trodden and split, dark and mossy, the pale one that
    somebody put in later."""
    p = Paint(1.9,BOARD*4,500,71001,"6f6b62",.85)
    row,y,fibre,ring = timber(p,BOARD,(.92,1.02,.66,1.0),"97907f","3c372f")
    new = row==3
    p.colour = np.where(new[...,None],mix(tint("6b5f3f"),tint("a39671"),(.3+.5*ring+.6*(fibre-.5)).clip(0.,1.)[...,None]),p.colour)
    # Black where the water stands, green at the edges where nobody walks.
    p.lay(smooth(.42,.86,p.cloud(.32,.004,1.3,(1.8,.7)))*np.where(new,.30,.72),"1f1c17",.88)
    side = np.minimum(y,BOARD-y)
    moss = smooth(.50,.70,p.cloud(.07,.0015,1.1)+.34*smooth(.065,.0,side)-.10)*np.array([.75,.7,1.,.10])[row]
    p.lay(moss,mix(tint("272d14"),tint("57602c"),p.cloud(.008,.0015,.9)[...,None]),.95,None,.0022)
    # Boots: a pale, fuzzy, flattened lane, and the grit they carry.
    lane = np.exp(-((y-BOARD*.52)/.062)**2)*smooth(.25,.70,p.cloud(.45,.02,1.6,(1.6,.7)))*np.array([.95,.85,.25,.55])[row]
    p.lay(lane*.62,mix(tint("8a8475"),tint("b3ad9d"),fibre[...,None]),.66)
    p.height -= lane*ring*.0007
    p.lay(p.scratch(260,.10,.0011,0.,1.4,(50,210))*lane*.8,"d0c9b6",.7)
    # Screws, and one hole out of which one has gone.
    for i in range(4):
        for x in (.045,.62,1.21,1.855):
            for f in (.20,.79):
                cx,cy = x+p.rng.normal()*.007,BOARD*(i+f)+p.rng.normal()*.006
                d = np.hypot(p.X-cx,p.Y-cy)
                p.lay(np.exp(-(np.hypot((p.X-cx)*.45,p.Y-cy)/.012)**2)*.85,"17110c",.85)
                if p.rng.random()<.14:
                    p.lay(smooth(.0050,.0036,d),"050403",.95,None,-.006)
                    continue
                p.lay(smooth(.0066,.0056,d),"5d3a22",.55,None,.0012)
                p.lay(smooth(.0009,.0003,np.minimum(np.abs(p.X-cx),np.abs(p.Y-cy)))*smooth(.0042,.0036,d),"0c0906",.9,None,-.0015)
    # The ends drink, split and rot.
    end = np.minimum(p.X,p.wide-p.X)
    p.lay(smooth(.10,.0,end+(p.cloud(.05)-.5)*.06)*.6,"171410",.9)
    p.lay(smooth(.70,.80,p.cloud(.09,.0012,.9,(3.,.03)))*smooth(.34,.0,end),"090806",.95,None,-.005)
    p.shade(smooth(.004,.0,side),.30)
    s.place("deck",p,1.15)


def loose(s):
    """The board that rocks: two narrow planks on cleats, trodden pale, its nails
    standing up. It is seen among the fixed ones by its colour."""
    p = Paint(1.9,.46,500,71002,"9a8f78",.8)
    row,y,fibre,ring = timber(p,.23,(1.08,.96),"b9ac90","5e503b")
    p.lay(smooth(.50,.90,p.cloud(.25,.004,1.2,(1.7,.7)))*.45,"2c261d",.88)
    lane = np.exp(-((p.Y-.235)/.13)**2)*smooth(.15,.7,p.cloud(.5,.02,1.6,(1.4,.7)))
    p.lay(lane*.55,mix(tint("a49a84"),tint("cdc3aa"),fibre[...,None]),.62)
    p.lay(p.scratch(420,.13,.0012,0.,1.2,(60,230))*.6,"ddd3bb",.7)
    p.lay(blotch(p,[(.52,.30),(1.27,.17)],.05)*.45,"3a3226",.8)
    for cx in (.23,1.67):
        for cy in (.05,.17,.28,.41):
            x0,y0 = cx+p.rng.normal()*.012,cy+p.rng.normal()*.006
            d = np.hypot(p.X-x0,p.Y-y0)
            p.lay(np.exp(-(np.hypot((p.X-x0)*.4,p.Y-y0)/.013)**2)*.8,"241409",.85)
            p.lay(smooth(.0058,.0048,d),"7a4a28",.5,None,.0025)
    end = np.minimum(p.X,p.wide-p.X)
    p.lay(smooth(.60,.74,p.cloud(.09,.0012,.9,(3.,.03)))*smooth(.30,.0,end),"0b0907",.95,None,-.005)
    p.lay(smooth(.05,.0,end)*.55,"231d15",.9)
    p.shade(smooth(.005,.0,np.abs(p.Y-.23)),.10)
    p.height -= smooth(.006,.0,np.abs(p.Y-.23))*.006
    s.place("loose",p,1.15)


def blotch(p,places,size):
    return np.clip(sum(np.exp(-(np.hypot(p.X-x,p.Y-y)/size)**2) for x,y in places)*(.4+1.2*p.cloud(.03,.002)),0.,1.)


def pipe(s):
    """A water main of 1931, tarred once, rust through the tar, rivets in the seam.
    Along is along. Its top is at the middle of the patch."""
    p = Paint(2.,1.885,250,71003,"2c2a27",.6)
    p.colour = tint("33302b")*(.6+.8*p.cloud(.3,.004))[...,None]
    p.height += (p.cloud(.03,.003,1.)-.5)*.0016
    up = np.cos((p.Y/p.tall-.5)*2.*np.pi)
    bad = .58*p.cloud(.16,.0022,1.15)+.42*p.cloud(.6,.02)+.07*up
    rust(p,smooth(.50,.60,bad),2.2)
    p.height -= smooth(.50,.54,bad)*.0012
    p.lay(smooth(.66,.80,bad)*.40,"5f4129",.92)
    seam = p.tall*.5-.42
    p.height += smooth(.045,.041,np.abs(p.Y-seam))*.004
    for x in np.arange(.04,2.,.08):
        for o in (-.024,.024):
            d = np.hypot(p.X-x,p.Y-seam-o)
            p.height += .008*np.sqrt(np.clip(1.-(d/.0125)**2,0.,1.))
            p.lay(smooth(.018,.012,d)*.4,"5a3218",.8)
    # What drips off the deck has washed a lane over the crown of it.
    p.lay(np.clip(up,0.,1.)**3*smooth(.35,.75,p.cloud(.12,.003))*.55,"1b1d14",.5)
    p.lay(smooth(.60,.74,p.cloud(.06,.002)+.16*np.clip(up,0.,1.))*.85,mix(tint("1c2010"),tint("3b4226"),p.cloud(.01,.002)[...,None]),.95,None,.003)
    p.lay(np.clip(-up,0.,1.)**2*smooth(.3,.7,p.cloud(.1,.003))*.5,"6f5b46",.9)
    s.place("pipe",p,1.,True)


def grate(s):
    """The bearing bar of a grating laid out: foot, side with its notches, top."""
    p = Paint(.60,.066,850,71004,"5e5146",.75)
    p.colour = mix(tint("4c3324"),tint("767470"),smooth(.40,.66,p.cloud(.06,.0014,1.))[...,None])*(.75+.5*p.cloud(.01,.0014))[...,None]
    rust(p,smooth(.52,.62,p.cloud(.045,.0012,1.)),.6)
    tooth = np.abs(((p.X/.0075)%1.)-.5)*2.
    p.height += smooth(.044,.047,p.Y)*smooth(.35,.6,tooth)*.0016
    p.lay(smooth(.044,.047,p.Y)*smooth(.55,.9,tooth)*.75,"b1a595",.38)
    p.lay(smooth(.043,.049,p.Y)*smooth(.5,.1,tooth)*.8,"1c1511",.9)
    p.lay(smooth(.030,.0,p.Y)*.6,"1a1410",.9)
    s.place("grate",p,1.,True)


def far(s):
    """The same from too far away to count its bars."""
    p = Paint(.60,.55,330,71014,"3c322a",.8)
    n = p.cloud(.12,.003)
    p.colour = mix(tint("1a1512"),tint("4f443a"),n[...,None])
    bar = np.abs(((p.Y/.0344)%1.)-.5)*2.
    p.shade(smooth(.8,.3,bar),.25)
    s.place("far",p,.4,True)


def plate(s):
    """Checker plate from somebody's truck bed, welded over a hole."""
    p = Paint(1.1,.9,430,71005,"5d5a55",.5)
    p.colour = tint("4a4742")*(.7+.5*p.cloud(.2,.003))[...,None]
    # It rusts from the rim and round the bolts. Where people tread it stays iron.
    edge = np.minimum.reduce([p.X,1.1-p.X,p.Y,.9-p.Y])
    for x in (.06,.55,1.04):
        for y in (.06,.84): edge = np.minimum(edge,np.hypot(p.X-x,p.Y-y)-.03)
    rust(p,smooth(.50,.70,.40*p.cloud(.08,.002,.9)+.25*p.cloud(.6,.01)+.42*smooth(.17,.0,edge)),.5)
    a,b = p.X/.034,p.Y/.034
    lug = np.zeros_like(a)
    for turn in (0.,1.):
        u,v = (a+b)*.5+turn*.5,(a-b)*.5
        cu,cv = (u%1.)-.5,(v%1.)-.5
        x,y_ = (cu+cv,cu-cv)
        x,y_ = (x,y_) if turn==0. else (y_,x)
        lug = np.maximum(lug,smooth(.0,.25,1.-np.hypot(x/.40,y_/.11)))
    p.height += lug*.0018
    p.lay(lug*smooth(.56,.80,p.cloud(.25,.01))*smooth(.08,.24,edge)*.5,"6d6962",.36)
    p.lay((1.-lug)*smooth(.35,.8,p.cloud(.08,.002))*.6,"231b14",.85)
    film = smooth(.34,.60,p.cloud(.35,.008)+.22*smooth(.10,.34,edge)-.12)
    p.lay((1.-lug)*film*.62,"14120f",.16)		# Water that stands between the lugs.
    for x in (.06,.55,1.04):
        for y in (.06,.84):
            d = np.hypot(p.X-x,p.Y-y)
            p.height += .005*np.sqrt(np.clip(1.-(d/.014)**2,0.,1.))
            p.lay(smooth(.016,.012,d),"4a2c1a",.75)
    s.place("plate",p,1.)


def angle(s):
    """Angle iron: grey paint of the water district over red lead over rust."""
    p = Paint(1.2,.36,420,71006,"6d736d",.5)
    p.colour = tint("69706a")*(.72+.5*p.cloud(.3,.005))[...,None]
    p.lay(smooth(.25,.9,p.cloud(.15,.002,1.1))*.5,"8d9188",.7)
    chip = .60*p.cloud(.05,.0012,1.05)+.45*p.cloud(.35)
    p.lay(smooth(.56,.575,chip),"5e2f1e",.6)
    rust(p,smooth(.59,.63,chip),1.2)
    p.height -= smooth(.56,.58,chip)*.0004
    drips(p,[(p.rng.random()*1.2,p.rng.random()*.36,p.rng.uniform(.3,1.)) for _ in range(110)],"57311a",.10,.6,.004)
    p.lay(smooth(.64,.80,p.cloud(.03,.0015))*.7,"3c4523",.92,None,.0008)
    s.place("angle",p,1.,True)


def cable(s):
    """Seven strands laid to the right, greased, rusting, broken wires here and there."""
    p = Paint(.30,.046,1000,71007,"6a625a",.55)
    lay = ((p.Y/p.tall)*6.+p.X/.30*5.)%1.
    across = np.abs(lay-.5)*2.
    p.height += np.sqrt(np.clip(1.-across**2,0.,1.))*.0024
    wire = np.sin((p.Y/p.tall*42.-p.X/.30*60.)*np.pi*2.)*.5+.5
    p.height += wire*.0003
    p.colour = mix(tint("2a211b"),tint("85796c"),((1.-across)*.75*(.4+.6*wire))[...,None])
    rust(p,smooth(.42,.66,p.cloud(.05,.002))*.75,.2)
    p.shade(smooth(.70,1.,across),.18)
    s.place("cable",p,1.,True)


def rope(s):
    """Three-strand poly rope, once yellow, where the cable has gone."""
    p = Paint(.30,.05,700,71008,"8c7a3c",.75)
    lay = ((p.Y/p.tall)*3.+p.X/.30*5.)%1.
    across = np.abs(lay-.5)*2.
    p.height += np.sqrt(np.clip(1.-across**2,0.,1.))*.0035
    p.colour = mix(tint("4a4326"),tint("b3a35c"),((1.-across)*.8*(.6+.4*p.cloud(.004,.001)))[...,None])
    p.lay(smooth(.45,.85,p.cloud(.08,.002))*.6,"3b3a22",.9)
    p.shade(smooth(.72,1.,across),.2)
    s.place("rope",p,1.,True)


def concrete(s):
    """Poured in 1931 between rough boards. Its foot has stood in the river."""
    p = Paint(1.6,1.2,270,71009,"7c776b",.9)
    p.colour = tint("7e796d")*(.55+.45*p.cloud(.5)+.40*p.cloud(.02,.003,1.))[...,None]
    p.height += (p.cloud(.03,.003,1.)-.5)*.0022
    board = (p.Y%.15)/.15
    p.height += smooth(.05,.0,np.minimum(board,1.-board))*.003
    p.height += (p.cloud(.03,.0016,.9,(3.,.06))-.5)*.0016
    b = blotches(p,[(p.rng.random()*1.6,p.rng.random()*1.2,p.rng.uniform(.003,.011)) for _ in range(120)]+
        [(p.rng.random()*1.6,p.rng.uniform(.1,1.2),p.rng.uniform(.03,.10)) for _ in range(6)],.25,.03)
    p.lay(smooth(.0,.3,b)*.8,"4f4a40",.95,None,-.005)
    pebble = smooth(.004,.001,p.cells(.016)[0]-.003)
    p.lay(smooth(.0,.2,b)*pebble*.7,"8c877c",.7,None,.003)
    drips(p,[(p.rng.random()*1.6,1.2,p.rng.uniform(.4,1.)) for _ in range(70)],"26241c",.9,.65,.012)
    drips(p,[(x,1.2,1.) for x in p.rng.random(9)*1.6],"6d4526",.6,.6,.010)
    y = p.Y+(p.cloud(.3)-.5)*.14
    p.lay((1.-smooth(.42,.62,y))*(.45+.55*p.cloud(.05,.003))*.9,"26261a",.75)
    p.lay(np.exp(-((y-.64)/.03)**2)*.35,"a49d8c",.9)
    p.lay(smooth(.50,.74,.45*p.cloud(.07,.0015,.9)+.55*p.cloud(.7,.01)+.16*(1.-smooth(.5,.9,y)))*.6,mix(tint("1e2410"),tint("48522a"),p.cloud(.01,.002)[...,None]),.95,None,.003)
    crack = smooth(.80,.85,p.cloud(.5,.0025,.8))
    p.lay(crack*.8,"131210",.95,None,-.003)
    s.place("concrete",p,1.,True)


def block(s):
    """Eight courses of concrete block under three coats of cream paint."""
    p = Paint(3.2512,1.6256,205,71010,"8f8973",.65)
    course = .2032
    row = (p.Y/course).astype(int)
    x = p.X+np.where(row%2==1,course,0.)
    bx,by = x%(2.*course),p.Y%course
    edge = np.minimum(np.minimum(bx,2.*course-bx),np.minimum(by,course-by))
    joint = smooth(.0065,.0042,edge+(p.cloud(.02,.004)-.5)*.002)
    name = ((x/(2.*course)).astype(int)*7+row*13)%29
    tone = p.rng.random(29)[name]
    p.colour = tint("948d76")*(.80+.22*tone+.35*(p.cloud(.7)-.5))[...,None]
    p.height += (p.cloud(.014,.004,.9)-.5)*.0022
    pore = smooth(.62,.70,p.cloud(.010,.004,.8))
    p.lay(pore*.55,"4e4a3e",.85,None,-.0012)
    p.lay(joint,tint("544f41")*(.7+.5*p.cloud(.1))[...,None],.75,None,-.0075)
    flake = .55*p.cloud(.14,.003,1.05)+.45*p.cloud(.8)+.05*(1.-p.Y/p.tall)
    p.lay(smooth(.625,.635,flake),"6d7466",.6,None,-.0003)
    p.lay(smooth(.665,.68,flake),tint("77736a")*(.6+.7*p.cloud(.02,.004))[...,None],.95,None,-.0008)
    drips(p,[(p.rng.random()*p.wide,p.rng.uniform(.3,1.62),p.rng.uniform(.2,.8)) for _ in range(150)],"3c372a",.8,.5,.008)
    crack = np.abs(p.Y-(.2+p.X*.0)-course*np.floor((p.X-.6)/course+.5))
    p.lay(smooth(.004,.001,np.minimum(crack,9.))*(p.X>.6)*(p.X<1.9)*joint*.9,"15130f",.95,None,-.004)
    p.lay(smooth(.45,.95,p.cloud(.4,.004,1.3))*.45,"4b4635",.8)
    s.place("block",p,1.,True)


def siding(s):
    """Six drop-siding boards, white once, over the block."""
    p = Paint(2.4,1.08,235,71011,"a29d8c",.6)
    each = .18
    row = (p.Y/each).astype(int)
    y = p.Y-row*each
    fibre = p.cloud(.05,.003,.9,(3.,.06))
    p.colour = tint("a5a08e")*(.78+.12*p.rng.random(7)[row]+.3*(p.cloud(.6)-.5))[...,None]
    p.height += -.010*(y/each)+(fibre-.5)*.0006
    crack = p.cloud(.03,.003,.8,(1.6,.35))
    peel = .5*p.cloud(.10,.0035,1.,(2.2,.6))+.35*p.cloud(.7)+.25*smooth(.05,.0,y)
    p.lay(smooth(.72,.86,crack)*.28,"5d594d",.8,None,-.0004)
    p.lay(smooth(.60,.615,peel),mix(tint("3a332a"),tint("7d7465"),fibre[...,None]),.9,None,-.0005)
    joints = [(i,p.rng.uniform(.1,2.3)) for i in range(6)]
    for i,x in joints: p.lay(smooth(.003,.0012,np.abs(p.X-x))*(row==i),"15130f",.9,None,-.003)
    p.lay(smooth(.030,.0,each-y)*.72,"1f1c16",.85)
    nails = [(x+p.rng.normal()*.01,each*i+.03) for i in range(6) for x in np.arange(.2,2.4,.4066)]
    drips(p,[(x,y0,p.rng.uniform(.4,1.)) for x,y0 in nails],"5d3a20",.10,.7,.006)
    p.lay(smooth(.40,.9,p.cloud(.3,.004,1.2))*.45,"4a4637",.8)
    p.lay(smooth(.62,.8,p.cloud(.08,.003)+.12*smooth(.05,.0,y))*.6,"39401f",.9)
    s.place("siding",p,1.,True)


def board(s):
    """FIRE 2, cut out of a stencil by hand and repainted once, on two boards."""
    p = Paint(2.6,.56,300,71012,"a8a392",.55)
    fibre = p.cloud(.05,.0025,.9,(3.,.05))
    p.colour = tint("b3ad9a")*(.80+.3*(p.cloud(.5)-.5)+.25*(fibre-.5))[...,None]
    p.height += (fibre-.5)*.0008
    ink = p.text("FIRE",.93,.285,.32,"BarlowCondensed-ExtraBold.ttf",1.30)
    ink = np.maximum(ink,p.text("2",2.08,.285,.32,"BarlowCondensed-ExtraBold.ttf",.36))
    worn = smooth(.18,.42,p.cloud(.05,.003,1.,(2.,.6))+.14*p.cloud(.6))
    p.lay(np.roll(ink,(2,2),(0,1))*.35,"6d5f50",.6)
    p.lay(ink*worn*.95,"241c1a",.45,None,.0002)
    rim = np.minimum(np.minimum(p.X,p.wide-p.X),np.minimum(p.Y,p.tall-p.Y))
    p.lay(smooth(.030,.026,rim)*.9,"2b2422",.5)
    peel = .55*p.cloud(.09,.003,1.,(2.2,.6))+.35*p.cloud(.6)+.12*smooth(.10,.0,rim)
    p.lay(smooth(.63,.645,peel),mix(tint("453c30"),tint("85796a"),fibre[...,None]),.9,None,-.0005)
    p.lay(smooth(.004,.0012,np.abs(p.Y-.28)),"17140f",.9,None,-.004)
    for x in (.06,.88,1.72,2.54):
        for y in (.07,.21,.35,.49):
            p.lay(smooth(.009,.007,np.hypot(p.X-x,p.Y-y)),"4b2c1a",.7)
            drips(p,[(x,y,1.)],"5d3a20",.14,.8,.008)
    drips(p,[(p.rng.random()*2.6,.56,p.rng.uniform(.3,1.)) for _ in range(70)],"3c372a",.4,.5,.007)
    s.place("board",p,1.)


def notice(s):
    """The little sign that hangs in the chain."""
    p = Paint(.36,.24,900,71013,"b9b6a8",.4)
    p.colour = tint("bcb9ab")*(.82+.3*p.cloud(.1,.003))[...,None]
    dark = "1c1a18"
    for text,y,tall,font in (("WALKWAY CLOSED",.183,.030,"BarlowCondensed-ExtraBold.ttf"),("KEEP OFF",.121,.052,"BarlowCondensed-ExtraBold.ttf"),
            ("PIPE CROSSING NO. 3",.066,.0125,"Barlow-SemiBold.ttf"),("BELLWETHER WATER DISTRICT",.040,.0115,"Barlow-SemiBold.ttf")):
        p.lay(p.text(text,.18,y,tall,font)*smooth(.13,.30,p.cloud(.02,.0015)),dark,.45)
    rim = np.minimum(np.minimum(p.X,p.wide-p.X),np.minimum(p.Y,p.tall-p.Y))
    p.lay(smooth(.0085,.0075,rim)*smooth(.0045,.0055,rim),dark,.45)
    chip = blotches(p,[(x,.222,.012) for x in (.03,.33)]+[(p.rng.random()*.36,p.rng.choice([0.,.24]),p.rng.uniform(.004,.016)) for _ in range(14)]+
        [(p.rng.random()*.36,p.rng.random()*.24,p.rng.uniform(.002,.005)) for _ in range(10)],.25)
    p.lay(smooth(-.05,.05,chip),"45403a",.6)
    rust(p,smooth(.05,.2,chip),.4)
    drips(p,[(x+p.rng.normal()*.004,.215,1.) for x in (.03,.33) for _ in range(5)]+[(p.rng.random()*.36,p.rng.random()*.24,.6) for _ in range(26)],"5c361d",.14,.6,.003)
    p.lay(smooth(.45,.95,p.cloud(.12,.002))*.5,"5b5746",.7)
    s.place("notice",p,1.)


def oxygen(s):
    """The cylinder unrolled, foot to shoulder. Green all over, as the medical gas
    has it, with a label that has been wet and a band of glue where another was."""
    WIDE,TALL = .5655,.72
    p = Paint(WIDE,TALL,700,71015,"2b6b45",.34)
    p.colour = tint("2a6a43")*(.80+.25*p.cloud(.2,.004))[...,None]
    p.height += (p.cloud(.006,.002,.9)-.5)*.00012
    # Older green, older white, bare steel: it has rubbed on others all its life.
    ring = np.exp(-((p.Y-.455)/.016)**2)+np.exp(-((p.Y-.13)/.020)**2)+.8*np.exp(-((p.Y-.60)/.010)**2)
    wear = .55*p.cloud(.03,.0016,1.,(2.2,.5))+.25*p.cloud(.25)+.24*ring
    p.lay(smooth(.55,.60,wear),"4c8560",.5)
    p.lay(smooth(.61,.64,wear),"8f9089",.42,None,-.00015)
    rust(p,smooth(.70,.76,wear),.25)
    p.lay(p.scratch(210,.16,.0009,0.,.35,(60,230))*.75,"98a296",.4)
    p.lay(p.scratch(70,.22,.0011,1.45,.25,(60,220))*.7,"868f88",.4)
    # Stamped into the shoulder: the numbers a filler looks at.
    for text,x,y,tall in (("DOT-3AA2015",.150,.694,.0085),("BWS 41877",.150,.679,.0085),("6-88+",.340,.694,.0085),("4-93+",.340,.679,.0085),("BELLWETHER HOSP.",.150,.664,.0070)):
        m = p.text(text,x,y,tall,"IBMPlexMono-Medium.ttf")
        p.height -= m*.0007
        p.lay(m*.7,"123120",.55)
    p.lay(p.text("OXYGEN",.150,.520,.050,"BarlowCondensed-ExtraBold.ttf")*smooth(.14,.30,p.cloud(.025,.0015)),"c9ccbf",.42,None,.0001)
    p.lay(p.text("U.S.P.",.150,.472,.018,"Barlow-SemiBold.ttf")*smooth(.14,.30,p.cloud(.025,.0015)),"c9ccbf",.42)
    # The label. One corner has come off.
    lx,ly,lw,lh = .150,.325,.150,.170
    inside = np.minimum(lw*.5-np.abs(p.X-lx),lh*.5-np.abs(p.Y-ly))
    torn = blotches(p,[(lx+lw*.5,ly-lh*.5,.036),(lx-lw*.42,ly+lh*.5,.014)],.35,.02)
    paper = smooth(-.0004,.0006,inside)*(torn<0.)
    p.lay(smooth(-.0004,.0006,inside)*.5,"8c8a78",.8)
    p.lay(paper,tint("c6c1ac")*(.75+.35*p.cloud(.05,.002))[...,None],.7,None,.00025)
    p.lay(paper*smooth(.0,.0006,p.Y-(ly+lh*.5-.036)),"2a5a40",.6)
    for text,dy,tall,font,ink in (("OXYGEN",.067,.016,"BarlowCondensed-ExtraBold.ttf","d5d2c0"),("COMPRESSED GAS",.036,.0095,"BarlowCondensed-ExtraBold.ttf","221f1c"),
            ("NON-FLAMMABLE - OXIDIZER",.020,.0055,"Barlow-SemiBold.ttf","221f1c"),("KEEP AWAY FROM OIL AND GREASE",.006,.0045,"Barlow-SemiBold.ttf","221f1c"),
            ("USE NO OPEN FLAME",-.008,.0085,"BarlowCondensed-ExtraBold.ttf","5a241a"),("OPEN VALVE SLOWLY",-.024,.0085,"BarlowCondensed-ExtraBold.ttf","221f1c"),
            ("ADAMS MEDICAL GAS, BELLWETHER, WASH.",-.066,.0036,"Barlow-SemiBold.ttf","221f1c")):
        p.lay(p.text(text,lx,ly+dy,tall,font)*paper*.9,ink,.7)
    p.lay(np.exp(-((p.Y-.215)/.007)**2)*smooth(.3,.6,p.cloud(.03,.002))*.6,"8d8a78",.8)
    p.lay(smooth(.05,.0,p.Y+(p.cloud(.03)-.5)*.02)*.8,"2f2a20",.8)
    rust(p,smooth(.72,.80,p.cloud(.03,.0016)+.42*smooth(.035,.0,p.Y)),.5)
    p.lay(smooth(.5,.95,p.cloud(.12,.002,1.1))*.35,"2a2c22",.6)
    s.place("oxygen",p,1.)


def brass(s):
    p = Paint(.24,.10,600,71016,"8f7436",.35)
    p.colour = mix(tint("5b4620"),tint("b0934f"),p.cloud(.03,.002)[...,None])
    p.lay(smooth(.5,.85,p.cloud(.02,.0016))*.6,"3a3324",.6)
    p.lay(smooth(.78,.9,p.cloud(.015,.0016))*.8,"4f7f6a",.8)
    p.lay(p.scratch(60,.05,.0005,0.,1.5)*.7,"d9c078",.3)
    p.height += (p.cloud(.004,.0016,.9)-.5)*.0002
    s.place("brass",p,1.,True)


def tag(s):
    """Tied to the neck, filled in by hand at the filling station."""
    p = Paint(.066,.126,1300,71017,"b9a77c",.8)
    p.colour = tint("bda981")*(.78+.35*p.cloud(.03,.0012))[...,None]
    p.lay(smooth(.0065,.0058,np.hypot(p.X-.033,p.Y-.113)),"8a3f22",.8)
    p.lay(smooth(.0030,.0024,np.hypot(p.X-.033,p.Y-.113)),"0a0806",.9)
    for text,y,tall,font in (("FULL",.092,.0125,"BarlowCondensed-ExtraBold.ttf"),("OXYGEN U.S.P.",.077,.0038,"Barlow-SemiBold.ttf"),("FILLED",.064,.0028,"Barlow-SemiBold.ttf"),
            ("CYL. NO.",.049,.0028,"Barlow-SemiBold.ttf"),("BY",.034,.0028,"Barlow-SemiBold.ttf"),("IN USE",.0205,.0042,"Barlow-SemiBold.ttf"),("EMPTY",.0085,.0058,"BarlowCondensed-ExtraBold.ttf")):
        p.lay(p.text(text,.033 if tall>.0035 else .0125,y,tall,font)*.9,"2a2420",.8)
    for text,x,y in (("11-3-97",.042,.064),("41877",.042,.049),("C.A.",.040,.034)): p.lay(p.text(text,x,y,.0062,"Caveat.ttf",bold=.01)*.85,"262f55",.8)
    for y in (.026,.0145): p.lay(smooth(.0004,.0001,np.abs(p.Y-y)),"5d5442",.8)
    p.lay(smooth(.5,.9,p.cloud(.04,.0015))*.5,"6b5836",.7)
    s.place("tag",p,1.)


def stone(s):
    """Blasted basalt, with mud on it and lichen."""
    p = Paint(1.1,.84,340,71018,"4f4d49",.85)
    d,e,i = p.cells(.10)
    p.colour = mix(tint("2d2c2a"),tint("6b6862"),(.25+.5*p.rng.random(500)[i%500]+.9*(p.cloud(.05,.002)-.5)).clip(0.,1.)[...,None])
    p.height += (p.cloud(.09,.003,1.3)-.5)*.014-smooth(.006,.0,e-d)*.004
    p.lay(smooth(.58,.70,p.cloud(.05,.002,1.1))*.6,"7f8272",.9)
    p.lay(smooth(.55,.72,p.cloud(.14,.002,1.1))*.75,"3a4120",.95,None,.002)
    p.lay(smooth(.45,.8,p.cloud(.3,.004))*.55,"2b251a",.8)
    s.place("stone",p,1.,True)


def floor(s):
    """The slab of the engine bay from above, x to the right, its near edge at the
    bottom of the patch: where the engine stood there is still its oil."""
    p = Paint(8.6,10.8,46,71019,"6f6b62",.7)
    p.colour = tint("75716a")*(.65+.4*p.cloud(1.6,.05)+.25*(p.cloud(.12,.02)-.5))[...,None]
    for y in (3.6,7.2): p.lay(smooth(.03,.012,np.abs(p.Y-y)),"23211d",.9,None,-.004)
    p.lay(smooth(.03,.012,np.abs(p.X-4.3)),"23211d",.9,None,-.004)
    lanes = sum(np.exp(-((p.Y-5.2-k*.95)/.20)**2) for k in (-1.,1.))*smooth(7.6,6.4,p.X)
    p.lay(lanes*(.25+.5*p.cloud(.5,.03))*.75,"25231f",.55)
    oil = blotches(p,[(2.2,5.25,.62),(2.75,5.05,.36),(1.75,5.5,.30),(2.4,5.8,.16),(3.6,5.2,.20),(4.9,5.0,.12),(5.4,5.35,.16)],.30,.4)
    p.lay(smooth(-.35,.1,oil)*.6,"2f2c27",.5)
    p.lay(smooth(.0,.25,oil)*.92,"0d0c0b",.16)
    p.lay(smooth(.6,.85,p.cloud(.5,.03))*.4,"4b4539",.85)
    p.lay(smooth(1.3,.0,p.X+(p.cloud(.8)-.5)*.9)*.65,"2b2822",.35)
    edge = np.minimum(p.Y,np.minimum(p.tall-p.Y,p.wide-p.X))
    p.lay(smooth(.35,.0,edge+(p.cloud(.3)-.5)*.2)*.6,"2c2820",.9)
    s.place("floor",p,1.)


def tin(s):
    """Corrugated roofing. The ribs run up the patch."""
    p = Paint(1.35,1.2,190,71020,"6a6d6c",.5)
    wave = np.sin(p.X/.0675*2.*np.pi)
    p.height += wave*.008
    p.colour = tint("6a6e6c")*(.75+.3*p.cloud(.3,.004)+.15*wave)[...,None]
    rust(p,smooth(.50,.66,.5*p.cloud(.12,.003,1.1,(.6,2.))+.5*p.cloud(.7)),.5)
    p.lay(smooth(.50,.72,p.cloud(.12,.003)-.12*wave)*.7,"343a1f",.9)
    s.place("tin",p,.5,True)


def pane(s):
    """A dark window with nine years on it."""
    p = Paint(.5,.5,300,71021,"0b0d0e",.10)
    p.lay(smooth(.4,.9,p.cloud(.2,.004))*.45,"34332b",.6)
    p.lay(smooth(.09,.0,np.minimum(np.minimum(p.X,.5-p.X),np.minimum(p.Y,.5-p.Y))+(p.cloud(.05)-.5)*.05)*.7,"3b392e",.8)
    drips(p,[(p.rng.random()*.5,.5,p.rng.random()) for _ in range(40)],"2f2d25",.4,.5,.006)
    s.place("pane",p,1.)


def hose(s):
    """White paint, black rubber, red glass: small round things, one third each."""
    p = Paint(.30,.18,420,71022,"232323",.6)
    third = (p.Y/.06).astype(int)
    p.colour = np.where((third==0)[...,None],tint("232324"),np.where((third==1)[...,None],tint("a9a595"),tint("3a0d09")))*(.7+.6*p.cloud(.05,.002))[...,None]
    p.rough = np.where(third==0,.75,np.where(third==1,.45,.12))
    p.lay(smooth(.5,.85,p.cloud(.03,.0025))*.6*(third<2),"3a3428",.8)
    s.place("round",p,1.,True)


ALL = (deck,loose,pipe,grate,far,plate,angle,cable,rope,concrete,block,siding,board,notice,oxygen,brass,tag,stone,floor,tin,pane,hose,
    lot_paint.plank,lot_paint.bark,lot_paint.weed,lot_paint.scale,lot_paint.leaves)


def calm(sheet_):
    """Old rust is brown, not orange, once it is wet and lit by a small lamp."""
    keep = {"oxygen","notice","board","tag","brass","leaf0","leaf1","leaf2","leaf3","round"}
    for name,a,_,_ in sheet_.patches:
        if name in keep: continue
        c = a[...,:3]
        grey = (c@[.3,.6,.1])[...,None]
        c[:] = grey+(c-grey)*.70

def sheet():
    s = Sheet()
    for paint in ALL: paint(s)
    calm(s)
    s.pack()
    return s


def save(it):
    it.save("walkway",OUT)
    old = [OUT/("walkway_%s.png" % k) for k in ("sheet","relief")]
    webp(OUT/"walkway",*[np.asarray(Image.open(f)) for f in old])
    for f in old: f.unlink()


if __name__=="__main__": save(sheet())
