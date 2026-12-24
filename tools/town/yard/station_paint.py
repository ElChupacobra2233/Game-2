"""What the outside of the station is made of. station.py does the building.

Three of the pictures repeat: a strip of lap siding, twenty-four concrete blocks
and a painted board. Their colour carries how soon the paint lets go there in
alpha, and their relief carries two slopes, cavity and roughness. Everything
else is a patch on one sheet, as in tools/storm/lot_kit.py.
"""
import numpy as np
from scipy import ndimage
from lot_kit import Paint,Sheet,mix,smooth,tint,display
from lot_paint import blotches,drips
from car_shop import pen_line,pen_fill,gap

LAP = .1137778		# What one board of the siding shows.
STUD = .4096		# Nails sit on the studs.
CLAP = (3*STUD,9*LAP)
BLOCK = (.4064,.2032)
CELLS = (4,6)		# Blocks on the picture, across and up.
BOARD = (1.024,.512)


def finish(p,wear,gain=1.,reach=.004,fine=127):
    """Colour with wear, and slopes with cavity and roughness, as bytes. Fewer
    steps than a byte has: the grain hides them, and the files are a third smaller."""
    n = p.slopes(gain)
    def bits(a,steps=255): return np.round(np.clip(a,0.,1.)*steps)*(255./steps)
    a = np.dstack([bits(display(p.colour),fine),bits(wear,31)]).round().astype(np.uint8)
    b = np.dstack([bits(n[...,:2]*.5+.5,fine),bits(p.cavity*p.hollows(reach),15),bits(p.rough,15)]).round().astype(np.uint8)
    return a,b


def wrapped(p,x,y,reach):
    """Distance to a place on a picture that repeats."""
    dx = np.abs(p.X-x); dx = np.minimum(dx,p.wide-dx)
    dy = np.abs(p.Y-y); dy = np.minimum(dy,p.tall-dy)
    return np.hypot(dx,dy)


def clapboard():
    """Cedar siding of 1961, four coats of white, the last in 1983."""
    p = Paint(*CLAP,1024/CLAP[1],8101,"bfb9a5",.50)
    row = np.floor(p.Y/LAP); y = p.Y-row*LAP
    each = p.rng.random(9); tone = each[np.minimum(row.astype(int),8)]
    grain = p.cloud(.030,.0010,.9,(5.,.10))
    flame = p.cloud(.09,.003,1.2,(6.,.35))
    skin = p.cloud(.004,.0012,.7)
    p.colour *= (.93+.10*tone+.10*(p.cloud(.4,.01,1.4)-.5))[...,None]
    p.height += (grain-.5)*.00042+(flame-.5)*.0005+(skin-.5)*.00005
    # Brush marks along the board.
    p.height += (p.cloud(.010,.0011,.6,(16.,.22))-.5)*.00012
    # The film has cracked along the grain, short and fine.
    fine = p.cloud(.016,.0012,1.3,(9.,.30)); where = smooth(.50,.78,p.cloud(.16,.01,1.2))
    crack = smooth(.016,.003,np.abs(fine-.5))*where
    p.lay(crack*.55,"6b6456",.7,None,-.00022)
    across = p.cloud(.016,.0011,.9,(.5,1.6))
    p.lay(smooth(.012,.003,np.abs(across-.5))*where*smooth(.6,.85,p.cloud(.2,.01))*.35,"6b6456",.7,None,-.00015)
    # Dust sits under the lap above, and the butt is rubbed thin.
    top = np.exp(-(LAP-y)/.010); p.lay(top*(.45+.5*p.cloud(.05,.003)),"3c382c",.75)
    foot = np.exp(-y/.0065); p.lay(foot*smooth(.35,.7,p.cloud(.04,.003,1.,(2.,1.)))*.6,"5e584a",.7)
    p.lay(smooth(.35,.9,p.cloud(.22,.004,1.1,(.6,1.6)))*.30,"8d8a78",.62)
    # Mildew, in specks.
    speck = smooth(.66,.92,.40*p.cloud(.011,.0014,1.1)+.62*p.cloud(.24,.006,1.2)); p.lay(speck*.42,"3d3e33",.75)
    wear = .50*p.cloud(.060,.0016,1.05,(2.0,.8))+.28*p.cloud(.010,.0011,.8,(2.4,.6))+.22*grain
    wear = np.clip((wear-.5)*1.7+.5,0.,1.)
    wear += .16*np.exp(-y/.012)-.10*np.exp(-(LAP-y)/.02)
    # Nails, flat heads, some of them set and filled, one in three weeping.
    for r in range(9):
        for k in range(3):
            x,h = STUD*(k+.5)+p.rng.normal()*.004,LAP*r+.026+p.rng.normal()*.002
            d = wrapped(p,x,h,0.)
            kind = p.rng.random()
            wear += .20*np.exp(-(d/.010)**2)
            if kind<.55:
                p.height += .00045*smooth(.0044,.0036,d); p.colour *= (1.-.25*np.exp(-((d-.0045)/.0010)**2))[...,None]
            else:
                p.height -= .0009*smooth(.0050,.0030,d); p.colour *= (1.-.18*smooth(.0052,.0030,d))[...,None]
            if kind<.42:
                s = p.rng.uniform(.5,1.)
                dx = np.abs(p.X-x); dx = np.minimum(dx,p.wide-dx)
                down = (h-p.Y)*(p.Y<h)*(row==r)
                tail = np.exp(-(dx/(.0026+.03*down))**2)*np.exp(-down/.030)*(p.Y<h)*(row==r)
                p.lay(tail*(.4+.6*p.cloud(.012,.002))*.62*s,"6a4a30",.65)
                p.lay(smooth(.0046,.0026,d)*.8*s,"4a3324",.8)
    return finish(p,wear,1.)


def blocks():
    """Painted concrete block, a joint round each. Station.py turns them over
    and mixes them, so every one of them ends in the middle of its joint."""
    w,h = BLOCK[0]*CELLS[0],BLOCK[1]*CELLS[1]
    p = Paint(w,h,1024/w,8102,"7f8178",.60)
    cx,cy = np.floor(p.X/BLOCK[0]).astype(int),np.floor(p.Y/BLOCK[1]).astype(int)
    x,y = p.X-cx*BLOCK[0],p.Y-cy*BLOCK[1]
    lot = p.rng.random((CELLS[1],CELLS[0],4)); own = lot[cy,cx]
    wob = (p.cloud(.05,.004,1.1)-.5)*.0030
    edge = np.minimum(np.minimum(x,BLOCK[0]-x),np.minimum(y,BLOCK[1]-y))+wob
    joint = smooth(.0068,.0036,edge)
    arris = np.exp(-((edge-.0075)/.0022)**2)
    # The face: cinders with holes between them, and paint in most of the holes.
    big,small = p.cloud(.011,.0016,.7),p.cloud(.0045,.0012,.6)
    pit = smooth(.70,.86,.42*big+.30*small+.30*p.cloud(.09,.004,1.)); face = 1.-joint
    p.height += (big-.5)*.00075*face+(small-.5)*.00028*face-pit*.0019*face
    p.height -= joint*.0036+arris*.0005
    p.height += (p.cloud(.006,.0014,.7)-.5)*.0005*joint
    # Four coats have rounded it. Then each block sits a hair out of true.
    p.height = ndimage.gaussian_filter(p.height,.0009*p.density,mode="wrap")
    p.height += face*((x/BLOCK[0]-.5)*(own[...,0]-.5)*.0030+(y/BLOCK[1]-.5)*(own[...,1]-.5)*.0024)
    p.colour *= (.90+.16*own[...,2]+.14*(p.cloud(.3,.01,1.3)-.5))[...,None]
    p.lay(pit*face*.55,"33342e",.85)
    p.lay(joint*.20,"4a4a42",.75)
    p.lay(smooth(.45,.9,p.cloud(.12,.003,1.1))*.35,"9a998c",.75)		# Chalk
    p.lay(smooth(.55,.85,p.cloud(.10,.004,1.,(.7,1.5)))*.35,"4b4b40",.7)
    chip = smooth(.66,.70,.55*p.cloud(.022,.0014,1.)+.50*p.cloud(.14,.02)+.05*arris)
    p.height -= chip*.0007
    p.lay(chip*.9,"8e887b",.9)
    hair = p.cloud(.09,.0014,1.4); p.lay(smooth(.0045,.0012,np.abs(hair-.52))*smooth(.6,.8,p.cloud(.3,.02))*.6,"26261f",.9,None,-.0006)
    wear = np.clip(.62*p.cloud(.05,.0016,1.)+.40*small,0.,1.)
    wear = np.clip((wear-.5)*1.6+.5,0.,1.)+.10*joint
    return finish(p,wear,1.,.006,63)


def board():
    """Trim: a light picture, dyed by the part. Paint, brushed along the grain."""
    p = Paint(*BOARD,1000,8103,"b4b4b0",.42)
    grain = p.cloud(.026,.0011,.9,(6.,.10)); flame = p.cloud(.12,.003,1.2,(6.,.30))
    p.height += (grain-.5)*.00036+(flame-.5)*.0004+(p.cloud(.010,.0011,.6,(16.,.2))-.5)*.00016
    p.colour *= (.90+.20*p.cloud(.3,.006,1.2))[...,None]
    fine = p.cloud(.016,.0012,1.3,(9.,.30)); where = smooth(.45,.75,p.cloud(.2,.01,1.2))
    p.lay(smooth(.018,.004,np.abs(fine-.5))*where*.6,"3e3d38",.7,None,-.0002)
    p.lay(smooth(.4,.9,p.cloud(.15,.004,1.1))*.35,"8a8980",.62)
    p.lay(smooth(.68,.92,.4*p.cloud(.012,.0014,1.1)+.6*p.cloud(.25,.006,1.2))*.4,"34352e",.75)
    wear = .50*p.cloud(.07,.0014,1.05,(2.2,.7))+.28*p.cloud(.010,.0011,.8,(2.4,.6))+.22*grain
    return finish(p,np.clip((wear-.5)*1.7+.5,0.,1.),1.)


def droplets():
    """What stands on a wet wall: beads of all sizes, seen from the front, and a
    fine tooth. Two slopes, height of the bead, tooth. It repeats every 25 cm."""
    n = 512; p = Paint(.25,.25,n/.25,8104)
    h = np.zeros((n,n)); rng = p.rng; k = p.density
    for size,count in ((.0034,26),(.0022,120),(.0014,480),(.0008,1100)):
        for x,y,s in rng.random((count,3)):
            r = size*(.55+.6*s); long = 1.+.7*s*(size>.002)
            m = int(np.ceil(r*long*k))+2
            j,i = np.mgrid[-m:m+1,-m:m+1]/k
            fx,fy = (x*n)%1.,(y*n)%1.
            d = np.hypot((i-fx/k)/r,(j-fy/k)/(r*np.where(j<0.,long,1.)))
            cap = np.sqrt(np.clip(1.-d*d,0.,1.))*r*.42
            yy,xx = np.ix_((np.arange(-m,m+1)+int(y*n))%n,(np.arange(-m,m+1)+int(x*n))%n)
            h[yy,xx] = np.maximum(h[yy,xx],cap)
    p.height = ndimage.gaussian_filter(h,.6,mode="wrap")
    s = p.slopes(1.)
    tooth = p.cloud(.010,.001,.55)
    return np.round(np.clip(np.dstack([s[...,:2]*.5+.5,np.clip(p.height/.0011,0.,1.)**.7,tooth]),0.,1.)*255.).astype(np.uint8)


# The sheet.
def rust(p,mask,deep=1.):
    n,m = p.cloud(.03,.002),p.cloud(.008,.001)
    c = mix(tint("241912"),tint("543a26"),smooth(.35,.75,n)[...,None])
    p.lay(mask,mix(c,tint("6f5236"),(smooth(.62,.85,m)*.6)[...,None]),.86,0.)
    p.height -= np.clip(mask,0.,1.)*(.0002+.0006*m)*deep


def coated(name,sheet,w,h,d,seed,colour,rough,old=.72,under="7f7b6c",foot=0.):
    """Painted steel that has begun to let go."""
    p = Paint(w,h,d,seed,colour,rough)
    p.colour *= (.72+.46*p.cloud(.35*min(w,1.),.006))[...,None]
    p.height += (p.cloud(.006,.0014,.8)-.5)*.00014
    chip = .52*p.cloud(.07,.0025,1.35)+.50*p.cloud(.40,.01,1.3)
    p.lay(smooth(old-.02,old+.01,chip),under,.6); rust(p,smooth(old+.02,old+.08,chip))
    drips(p,[(p.rng.random()*w,p.rng.random()*h,p.rng.uniform(.3,1.)) for _ in range(int(60*w))],"4a3320",.14,.45,.005)
    p.lay(smooth(.45,.85,p.cloud(.15,.004))*.45,"3a372c",.7)
    sheet.place(name,p,1.,True)


def metals(sheet):
    p = Paint(1.0,.30,512,8201,"7f8587",.44)		# Hot-dip zinc, gone dull.
    _,_,i = p.cells(.012); grain = p.rng.random(9000)[i%9000]
    p.colour = tint("7f8587")*(.70+.32*grain+.32*(p.cloud(.25,.004)-.5))[...,None]
    p.rough = .38+.18*grain
    p.lay(smooth(.30,1.,p.cloud(.16,.003,1.4))*.6,"8b8d85",.66)
    p.lay(smooth(.35,.95,p.cloud(.2,.003,1.1,(1.6,.5)))*.7,"44443d",.62)
    pit = smooth(.80,.90,.62*p.cloud(.045,.003,1.)+.52*p.cloud(.3)); p.lay(pit*.5,"6a5846",.7); rust(p,pit*.7,.6)
    sheet.place("zinc",p,1.,True)
    # Gutter and downspout: baked enamel over galvanized, chalked, scuffed.
    p = Paint(1.5,.34,460,8202,"a8a696",.46)
    p.colour *= (.78+.32*p.cloud(.4,.006,1.3))[...,None]
    p.lay(smooth(.3,.9,p.cloud(.2,.004,1.1))*.45,"8a8878",.66)
    drips(p,[(p.rng.random()*1.5,p.rng.random()*.34,p.rng.uniform(.3,1.)) for _ in range(150)],"3b382b",.24,.42,.006)
    chip = .46*p.cloud(.06,.0022,1.35)+.54*p.cloud(.45,.01,1.3)
    p.lay(smooth(.715,.73,chip),"767b7a",.42,None,-.0002); rust(p,smooth(.75,.80,chip)*.9)
    p.lay(p.scratch(110,.09,.0008,0.,.5,(70,220))*.5,"74797a",.4)
    p.height += (p.cloud(.16,.05,2.)-.5)*.0016
    sheet.place("spout",p,1.,True)
    coated("steel",sheet,.9,.22,520,8203,"59605c",.40,.74)		# Sash, frames, brackets
    coated("case",sheet,.62,.44,520,8204,"74786f",.42,.76)		# Meter can and boxes
    p = Paint(.4,.2,330,8205,"4a3020",.85); rust(p,np.ones((p.h,p.w))); p.height += (p.cloud(.02,.004,1.)-.5)*.0014
    p.lay(smooth(.45,.75,p.cloud(.07,.004))*.7,"1f1b19",.6); sheet.place("scale",p,1.,True)
    for name,colour,rough,seed in (("black","141515",.45,1),("rubber","19191a",.80,2),("brass","7a6238",.34,3),("glaze","0c0f10",.07,4),("chrome","8b8d8b",.24,5),("lead","55585a",.55,6)):
        p = Paint(.18,.12,330,8210+seed,colour,rough)
        p.colour *= (.74+.48*p.cloud(.06,.004))[...,None]
        p.lay(smooth(.5,.85,p.cloud(.04,.003))*(.0 if name=="glaze" else .4),"3b352a",.6)
        if name in("brass","chrome"): p.lay(p.scratch(60,.05,.0006,0.,2.,(70,200))*.4,"c8c4b4",.3)
        sheet.place(name,p,1.,True)
    # Old putty and caulk: cracked across, dirty, once painted.
    p = Paint(.8,.05,620,8221,"8f8b7c",.8)
    p.colour *= (.7+.5*p.cloud(.05,.002))[...,None]; p.height += (p.cloud(.02,.002)-.5)*.0014
    cut = p.cloud(.03,.0015,1.,(.25,2.)); p.lay(smooth(.02,.005,np.abs(cut-.5))*smooth(.4,.6,p.cloud(.1))*.9,"14120e",.9,None,-.0012)
    p.lay(smooth(.5,.8,p.cloud(.04,.002))*.5,"3c392e",.8); sheet.place("putty",p,1.,True)
    # Mineral-surfaced roofing, and the tar along its edge.
    p = Paint(.9,.5,300,8222,"3d3f3e",.92)
    grit = p.cloud(.004,.0025,.4); p.colour *= (.55+.95*grit)[...,None]; p.height += (grit-.5)*.0016
    p.lay(smooth(.55,.75,p.cloud(.2,.01))*.6,"2b2d20",.9); sheet.place("roofing",p,1.,True)
    # Poured concrete under the door.
    p = Paint(1.2,.20,330,8223,"77736a",.85)
    p.colour *= (.55+.45*p.cloud(.3)+.3*p.cloud(.02,.003,1.))[...,None]; p.height += (p.cloud(.015,.003,1.)-.5)*.0016
    sheet.place("cement",p,1.,True)


def grilles(sheet):
    # Cast iron vent in the footing: eight upright slots in two rows, painted over.
    p = Paint(.400,.197,560,8301,"6d6f67",.55)
    p.colour *= (.72+.5*p.cloud(.08,.004))[...,None]
    for j in range(2):
        for i in range(9):
            x,y = .040+i*.040,.053+j*.091
            m = p.brush(lambda pen,to,k: pen.rounded_rectangle([to(x-.009,y+.034),to(x+.009,y-.034)],int(.008*k),fill=255)); p.lay(m,"030303",.95,None,-.012); p.cavity *= 1.-.85*m
            near = p.brush(lambda pen,to,k: pen.rounded_rectangle([to(x-.014,y+.039),to(x+.014,y-.039)],int(.011*k),fill=255),.0012); p.height += near*.0022*(1.-m)
    chip = .62*p.cloud(.03,.003,1.05)+.42*p.cloud(.2); rust(p,smooth(.66,.76,chip))
    drips(p,[(p.rng.random()*.4,p.rng.random()*.197,p.rng.uniform(.4,1.)) for _ in range(50)],"44301f",.08,.6,.005)
    sheet.place("vent",p,1.)
    # Soffit vent: a tin ring with insect screen, full of lint.
    p = Paint(.09,.09,620,8302,"9a9a8c",.55)
    r = np.hypot(p.X-.045,p.Y-.045); hole = smooth(.034,.033,r)
    mesh = np.maximum(smooth(.35,.6,np.abs(np.sin(p.X*np.pi/.0032))),smooth(.35,.6,np.abs(np.sin(p.Y*np.pi/.0032))))
    p.lay(hole,"0a0a09",.9,None,-.003); p.lay(hole*mesh*.75*smooth(.2,.5,p.cloud(.02,.003)),"4c4a42",.7,None,.0012)
    p.height += .0016*np.exp(-((r-.0385)/.0022)**2); p.lay(smooth(.5,.8,p.cloud(.02,.002))*.5,"41402f",.8)
    sheet.place("mesh",p,1.)
    # The meter: dials behind glass, a maker's plate without a maker.
    p = Paint(.17,.17,900,8303,"a9a797",.5)
    x,y = p.X-.085,p.Y-.085; r = np.hypot(x,y)
    p.colour *= (.8+.25*p.cloud(.05,.003))[...,None]; ink = "17181a"
    face = p.brush(lambda pen,to,k: pen.rounded_rectangle([to(.030,.142),to(.140,.080)],int(.004*k),fill=255)); p.lay(face,"c4c0ae",.35)
    for i in range(5):
        cx,cy = .044+i*.0205,.116
        d = np.hypot(p.X-cx,p.Y-cy); p.lay(np.exp(-((d-.0086)/.0005)**2),ink,.4)
        a = np.arctan2(p.Y-cy,p.X-cx); p.lay(smooth(.9,.97,np.cos(a*10.))*(d<.0082)*(d>.0062),ink,.4)
        t = p.rng.random()*6.28; p.lay(pen_line(p,[(cx,cy),(cx+.0065*np.cos(t),cy+.0065*np.sin(t))],.0011),ink,.4)
    p.lay(p.text("KILOWATT HOURS",.085,.0895,.0040,"Barlow-SemiBold.ttf"),ink,.4)
    p.lay(p.brush(lambda pen,to,k: pen.rectangle([to(.040,.072),to(.130,.066)],fill=255)),"0c0c0c",.6,None,-.004)	# the disc
    p.lay(p.brush(lambda pen,to,k: pen.rectangle([to(.046,.0705),to(.124,.0675)],fill=255)),"8d8f8d",.3)
    plate = p.brush(lambda pen,to,k: pen.rectangle([to(.052,.056),to(.118,.030)],fill=255)); p.lay(plate,"8b8c86",.35)
    for j,t in enumerate(("CL 200   240 V   3 W","60 HZ   30 C   KH 7.2","14 039 771")): p.lay(p.text(t,.085,.050-j*.0075,.0028,"Barlow-Medium.ttf"),ink,.4)
    p.lay(smooth(.066,.074,r),"1b1c1c",.5)
    sheet.place("meter",p,1.)
    # Lid of the telephone company's box: a key and a paper gone white.
    p = Paint(.26,.34,520,8304,"6f7469",.42)
    p.colour *= (.72+.45*p.cloud(.2,.006))[...,None]
    gap(p,[(.012,.012),(.248,.012),(.248,.328),(.012,.328)],.0035,True)
    p.lay(p.brush(lambda pen,to,k: pen.rectangle([to(.06,.27),to(.20,.20)],fill=255)),"a7a392",.6); p.lay(p.brush(lambda pen,to,k: pen.rectangle([to(.06,.27),to(.20,.20)],fill=255))*smooth(.4,.7,p.cloud(.03,.002))*.6,"6e6a58",.7)
    d = np.hypot(p.X-.13,p.Y-.09); p.lay(smooth(.013,.012,d),"85836f",.35,None,.002); p.lay(smooth(.004,.003,d),"070707",.8,None,-.002)
    chip = .62*p.cloud(.04,.003,1.05)+.42*p.cloud(.3); p.lay(smooth(.70,.72,chip),"8b8a80",.6); rust(p,smooth(.75,.82,chip))
    drips(p,[(p.rng.random()*.26,.33,p.rng.uniform(.3,1.)) for _ in range(20)],"2c2a20",.3,.5,.006)
    sheet.place("lid",p,1.)


DOOR = (1.01,2.13)
PANE = (.391,1.212,1.996)		# Half the width, foot and head of the glass, from the floor.


def door(sheet):
    """The outer face of the south door: steel over a wooden core, green over
    grey over red lead, thirty-six years of the same hand."""
    w,h = DOOR
    p = Paint(w,h,470,8401,"66736b",.40)
    c = w*.5
    p.colour *= (.74+.42*p.cloud(.7,.012,1.4))[...,None]
    p.height += (p.cloud(.007,.0024,.8)-.5)*.00016+(p.cloud(.8,.16,2.)-.5)*.0050			# Roller, and dents
    for x,y,s in ((.30,.52,.05),(.71,.33,.07),(.55,.80,.035)): p.height -= .0022*np.exp(-(((p.X-x)**2+(p.Y-y)**2)/s**2))
    p.lay(smooth(.35,.95,p.cloud(.5,.008,1.2,(.6,1.5)))*.40,"6d746a",.62)		# Chalk
    # Dust and rain, washed from the corners of the glass.
    drips(p,[(c+p.rng.uniform(-.42,.42),1.19,p.rng.uniform(.3,1.)) for _ in range(60)],"262820",.85,.42,.010)
    drips(p,[(p.rng.random()*w,h,p.rng.uniform(.2,.9)) for _ in range(40)],"2a2b23",.9,.35,.012)
    # Worn where a hand has gone, and where feet have pushed it.
    hand = np.exp(-((p.X-.905)/.075)**2-((p.Y-1.03)/.20)**2); scuffs = smooth(.40,.66,p.cloud(.06,.003)+.16*hand)
    p.lay(np.clip(hand*1.25,0.,1.)*scuffs*.75,"77796f",.34); p.lay(hand*smooth(.5,.7,p.cloud(.025,.0025,1.))*.8,"20211c",.32)
    p.lay(p.scratch(90,.10,.0012,.3,.6,(70,220))*smooth(1.35,.2,p.Y)*.6,"868777",.5)
    spots = [(p.rng.choice([0.,w]),p.rng.random()*h,p.rng.uniform(.006,.022)) for _ in range(36)]
    spots += [(p.rng.random()*w,p.rng.random()**2*.35+.02,p.rng.uniform(.008,.034)) for _ in range(26)]
    spots += [(c+s*(.400+p.rng.random()*.02),p.rng.uniform(1.19,2.0),p.rng.uniform(.004,.013)) for s in (-1.,1.) for _ in range(9)]+[(c+p.rng.uniform(-.4,.4),1.195,p.rng.uniform(.005,.020)) for _ in range(14)]
    b = blotches(p,spots,.45)
    p.lay(smooth(-.35,-.05,b)*.8,"70756f",.5,None,-.0002); p.lay(smooth(-.10,.05,b)*.8,"5e3d2c",.7,None,-.0001); rust(p,smooth(.05,.35,b))
    drips(p,[(x,y,1.) for x,y,r in spots if r>.012 for _ in range(4)],"4c3018",.28,.55,.006)
    foot = 1.-smooth(.03,.42,p.Y+.22*(p.cloud(.2,.01)-.5)); p.lay(foot*.62,"2f2a1d",.8)
    sheet.place("door",p,1.)
    # Kick plate, zinc-coated, dished by boots.
    p = Paint(.92,.24,470,8402,"787c7b",.38)
    p.colour *= (.7+.5*p.cloud(.2,.004))[...,None]; p.height += (p.cloud(.12,.03,2.)-.5)*.0034
    p.lay(p.scratch(260,.12,.0010,0.,.9,(60,200))*.5,"a5a69c",.3); p.lay(p.scratch(120,.10,.0025,0.,.9,(60,200))*.6,"262622",.6)
    p.lay(smooth(.45,.8,p.cloud(.08,.004))*.6,"3c382c",.7); p.lay((1.-smooth(0.,.09,p.Y))*.7,"33291b",.85)
    for x in np.linspace(.02,.90,8):
        for y in (.018,.222): p.height += .0014*smooth(.0065,.0045,np.hypot(p.X-x,p.Y-y))
    sheet.place("kick",p,1.)
    # Wired glass, as somebody sees it from the rain: black, and the wire in it.
    w,h = 2*PANE[0],PANE[2]-PANE[1]
    p = Paint(w,h,470,8403,"070909",.06)
    a = .0127; d = np.minimum(np.abs(np.mod(p.X+p.Y,2*a)-a),np.abs(np.mod(p.X-p.Y,2*a)-a))/2**.5
    p.lay(smooth(.00062,.0003,d-.0002)*.85,"3b3d3a",.35)
    rim = np.minimum(np.minimum(p.X,w-p.X),np.minimum(p.Y,h-p.Y))
    p.lay(np.exp(-rim/.016)*(.4+.5*p.cloud(.03,.003))*.8,"2a2820",.6)
    p.lay(smooth(.3,1.,p.cloud(.3,.02,1.6))*.10,"3a3b35",.12)
    p.height += (p.cloud(.12,.03,2.)-.5)*.0004
    sheet.place("wired",p,1.)


def sheets():
    s = Sheet()
    metals(s); grilles(s); door(s)
    s.pack()
    return s
