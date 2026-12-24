"""What the inside of the medics' shed is painted with. shed.py puts it together.

One sheet of 2048 pixels, colour with roughness and relief with cavity and film,
and one small tile of close grain that carries on where the sheet runs out.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageFont
sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"storm"))
import lot_kit
from lot_kit import Paint,Sheet,mix,smooth,tint
from lot_paint import blotches,drips
from car_shop import pen_line

PITCH = .236			# From rib to rib, as on the outside (tools/storm/box_south.py).
STEEL = (8*PITCH,2.75)
FLOOR = (2.20,3.24)
ROUND = np.pi*.111		# Once about a bottle.
TALL = .70				# Of its painted steel, foot to neck.
LEAF = (.98,2.20)
BOLD,PLAIN,HAND = "Barlow-SemiBold.ttf","Barlow-Medium.ttf","Caveat.ttf"


def rust(p,mask,deep=1.):
    n,m = p.cloud(.03,.003),p.cloud(.008,.002)
    c = mix(tint("241912"),tint("553b27"),smooth(.35,.75,n)[...,None])
    p.lay(mask,mix(c,tint("70543a"),(smooth(.62,.85,m)*.6)[...,None]),.86,0.)
    p.height -= np.clip(mask,0.,1.)*(.0002+.0006*m)*deep


def dirt(p,size):
    """What settles and is wiped off again: no edges, and something at every scale."""
    n = .46*p.cloud(size*1.6,size*.10,2.)+.34*p.cloud(size*.45,size*.03,1.6)+.20*p.cloud(size*.10,.002,1.1)
    return smooth(.30,.86,n)**1.3*1.5


def rect(p,x0,y0,x1,y1,r=0.,soft=0.):
    return p.brush(lambda pen,to,k: pen.rounded_rectangle([to(x0,y1),to(x1,y0)],int(r*k),fill=255),soft)


def say(p,text,x,y,tall,font=BOLD):
    """Lettering that begins at x."""
    f = ImageFont.truetype(str(lot_kit.FONTS/font),400)
    h,b = f.getbbox("H"),f.getbbox(text)
    return p.text(text,x+(b[2]-b[0])*tall/(h[3]-h[1])*.5,y,tall,font)


def steel(sheet):
    """Ribbed sheet from behind. Nobody painted that side: zinc gone dull, white
    rust in blooms, brown where a screw or the foot has let water in."""
    p = Paint(*STEEL,330,6101,"6f7270",.52)
    _,_,i = p.cells(.012)
    spangle = p.rng.random(40000)[i%40000]
    n = p.cloud(1.2,.02,1.6)
    p.colour *= (.50+.34*n+.22*spangle*smooth(.3,.8,p.cloud(.5)))[...,None]
    p.rough = .44+.22*n
    bloom = .5*p.cloud(.5,.03,2.)+.3*p.cloud(.09,.006,1.4)+.2*p.cloud(.02,.003,1.)
    p.lay(smooth(.44,.72,bloom)*.42,"92938b",.80)
    for width,long,much in ((.10,3.,.55),(.03,4.,.40)): p.lay(smooth(.42,.95,p.cloud(width*3.,.004,1.4,(.45,long)))*much,"35322a",.70)
    p.lay(dirt(p,.5)*.35,"37342c",.75)
    rows = (.62,1.62,2.52)
    screws = [(x,y) for y in rows for x in np.arange(.06,STEEL[0],PITCH)]
    drips(p,[(x+p.rng.normal()*.006,y,p.rng.uniform(.2,1.)) for x,y in screws for _ in range(2)],"4c3322",.40,.60,.007)
    rust(p,np.clip(sum(np.exp(-((p.X-x)**2+(p.Y-y)**2)/.011**2) for x,y in screws),0.,1.)*.9,.4)
    drips(p,[(p.rng.random()*STEEL[0],STEEL[1],p.rng.uniform(.2,1.)) for _ in range(46)],"2a2822",1.7,.45,.012)
    # Where the lap leaks, water has drawn its salts down for years.
    lap = 5*PITCH+.012
    line = np.exp(-((p.X-lap-.012*np.sin(p.Y*4.))/.030)**2)
    p.lay(line*smooth(.25,.7,p.cloud(.2,.006,1.2,(1.4,.4)))*.8,"514132",.7)
    p.lay(pen_line(p,[(lap,0.),(lap,STEEL[1])],.006)*.85,"12110f",.8)
    foot = 1.-smooth(.06,.50,p.Y+.24*(p.cloud(.3,.01)-.5))
    p.lay(foot*.75,"332c20",.8)
    rust(p,smooth(.52,.80,.62*p.cloud(.18,.006,1.1)+.42*foot)*.85)
    p.height += (p.cloud(.7,.15,2.)-.5)*.008
    sheet.place("steel",p,1.)


def timber(sheet):
    """Construction grade fir, thirty years in the damp. X runs along it."""
    for name,colour,seed,dark in (("stud","7d6a4e",6111,.55),("rafter","62533f",6112,.75)):
        p = Paint(2.72,.20,330,seed,colour,.80)
        ring = p.Y*150.+7.*p.cloud(.9,.02,1.4,(.12,1.))+2.*p.cloud(.12,.01,1.2,(.2,1.))
        grain = .5+.5*np.sin(ring*2.2)
        fine = p.cloud(.05,.003,.8,(.04,1.))
        p.colour *= (.58+.26*grain+.34*fine)[...,None]
        p.height += (fine-.5)*.0010+grain*.0003
        for _ in range(5):
            x,y,r = p.rng.uniform(.1,2.6),p.rng.uniform(.03,.17),p.rng.uniform(.006,.014)
            d = np.hypot((p.X-x)*.8,p.Y-y); p.lay(np.exp(-(d/r)**4)*.9,"2f2114",.6); p.lay(np.exp(-((d-r*1.35)/(r*.4))**2)*.4,"4a3520")
        p.lay((.25+.5*p.cloud(.5,.03,1.9,(2.,.6))+.7*dirt(p,.3))*.7*dark,"332c22",.85)
        p.lay(dirt(p,.2)*.22,"5b5f4e",.9)
        p.lay((1.-smooth(.0,.32,p.X+.1*(p.cloud(.1,.006)-.5)))*.75,"241d15",.7)
        for x in np.arange(.62,2.7,.62):
            for y in (.05,.15):
                rust(p,np.exp(-((p.X-x)**2+(p.Y-y)**2)/.0036**2),.5); p.lay(np.exp(-(((p.X-x)/.03)**2+((p.Y-y)/.007)**2))*.45,"2b1d14")
        for _ in range(6):
            x,y,l = p.rng.uniform(0.,2.),p.rng.uniform(.02,.18),p.rng.uniform(.1,.5)
            c = pen_line(p,[(x+l*t,y+.004*np.sin(t*5.+x)) for t in np.linspace(0.,1.,8)],.0024); p.lay(c*.85,"15100b",.9,None,-.002); p.cavity *= 1.-.6*c
        sheet.place(name,p,1.)
    p = Paint(1.42,.38,360,6113,"6a6d5e",.58)		# Plywood under porch paint, worn through at the edges.
    p.colour *= (.62+.40*p.cloud(.4,.01)+.14*(p.cloud(.03,.004,1.,(.1,1.))-.5))[...,None]
    p.height += (p.cloud(.05,.004,.9,(.06,1.))-.5)*.0006
    edge = np.minimum(p.Y,p.tall-p.Y)
    bare = smooth(.60,.72,.60*p.cloud(.06,.004,1.05)+.34*np.exp(-edge/.02)+.12*p.cloud(.4))
    p.lay(bare,mix(tint("8a7350"),tint("5a4730"),p.cloud(.05,.004,.9,(.06,1.))[...,None]),.78,None,-.0002)
    p.lay(dirt(p,.25)*.5,"2f2c23",.75)
    p.lay(p.scratch(70,.16,.0012,0.,.6,(60,200))*.5,"93866a",.6)
    sheet.place("ply",p,1.)


# Where the water comes in. X is east, Y north, from the south-west corner of
# the patch (shed.py lays it).
PUDDLE = (1.86,2.05)


def floor(sheet):
    p = Paint(*FLOOR,400,6121,"75664b",.74)
    y0 = 1.232			# Two sheets of ply and a strip.
    for k,(a,b) in enumerate(((0.,y0),(y0,y0+1.22),(y0+1.22,9.))):
        on = ((p.Y>=a)&(p.Y<b)).astype(float)
        grain = p.cloud(.09,.003,.9,(.05,1.)); broad = p.cloud(.7,.02,1.5,(.35,1.))
        ring = .5+.5*np.sin((p.Y*24.+3.2*p.cloud(1.4,.05,1.6,(.4,1.)))*6.28)
        p.colour = mix(p.colour,tint(("75664b","6d5e47","7a694c")[k])*(.50+.30*grain+.24*broad+.13*ring)[...,None],on[...,None])
        p.height += on*((grain-.5)*.0009)
    n = p.cloud(.5,.01,1.4)
    # A coat of gray deck paint that is left along the walls.
    walk = np.exp(-((p.X-1.20-.10*np.sin(p.Y*1.7))/.46)**2)*smooth(.10,.5,p.Y)
    coat = smooth(.42,.50,.55*p.cloud(.07,.003,1.05)+.48*n+.15-.46*walk)
    p.lay(coat,mix(tint("5c625c"),tint("454a45"),n[...,None]),.50,None,.00025)
    p.lay(walk*.45*smooth(.2,.8,p.cloud(.25,.006)),"372f24",.70)
    p.lay(dirt(p,.6)*.55,"2b261d",.8)
    p.lay(p.scratch(150,.30,.0014,1.4,.7,(50,190))*.45,"9a8a69",.7)
    for y in (y0,y0+1.22): g = pen_line(p,[(0.,y),(2.2,y)],.0045); p.lay(g,"0c0a08",.9,None,-.004); p.cavity *= 1.-.7*g
    for y in (.05,.42,.84,1.19,1.27,1.65,2.05,2.42,2.49,2.85):
        for x in np.arange(.10,2.2,.40):
            d = np.hypot(p.X-x,p.Y-y); p.lay(np.exp(-(d/.0052)**4),"3b2c20",.6,None,-.0012); p.lay(np.exp(-(d/.02)**2)*.45,"2a1c12")
    # The puddle below the seam, a run from it to the wall, and wet in the door.
    x,y = PUDDLE
    ragged = .5*(p.cloud(.22,.01,1.4)-.5)
    pool = smooth(-.16,.10,.30-np.hypot((p.X-x)/1.05,(p.Y-y)/.92)+ragged*.34)
    run = np.exp(-((p.Y-y+.10*(p.X-x))/.055)**2)*smooth(x,x+.1,p.X)
    door = smooth(2.72,3.14,p.Y+.5*ragged)*np.exp(-((p.X-1.21)/.60)**4)
    soak = np.clip(smooth(-.5,.0,.30-np.hypot(p.X-x,p.Y-y)+ragged*.7)*.9+run+door,0.,1.)
    p.lay(np.exp(-((np.hypot(p.X-x,p.Y-y)-.47+ragged*.25)/.03)**2)*.24,"8a8472",.8)		# Its old rim
    p.colour *= (1.-.50*soak)[...,None]; p.rough = mix(p.rough,.42,soak*.8)
    p.film = np.clip(np.maximum(np.maximum(pool,run*.6),smooth(.55,.8,door*(.6+.8*p.cloud(.1,.006)))),0.,1.)
    # Boots. The medics came in for the first two bottles tonight, and went.
    way = [(1.28,2.98,3.06,1.),(1.06,2.70,3.2,.95),(1.27,2.36,3.0,.85),(1.03,2.02,3.25,.75),(1.22,1.68,3.05,.6),(1.00,1.32,3.3,.5),(1.17,.98,3.1,.42),
        (.98,.62,3.2,.36),(1.13,.60,3.0,.36),(.92,.92,.12,.34),(1.36,1.24,-.10,.32),(.86,1.60,.05,.32),(1.44,1.95,-.06,.30),(.84,2.32,.10,.32),(1.42,2.66,-.02,.36),(.90,2.98,.08,.4)]
    for x,y,a,much in way:
        c,s = np.cos(a),np.sin(a)
        def sole(pen,to,k):
            for u,v,w,h in ((.0,.060,.050,.088),(.0,-.100,.038,.042)):
                pen.polygon([to(x+c*(u+w*np.cos(t))-s*(v+h*np.sin(t)),y+s*(u+w*np.cos(t))+c*(v+h*np.sin(t))) for t in np.linspace(0.,6.28,22)],fill=255)
        along = -s*(p.X-x)+c*(p.Y-y)
        bars = smooth(-.25,.25,np.sin(along*260.+.9*np.sin((c*(p.X-x)+s*(p.Y-y))*90.)))
        m = p.brush(sole,.0025)
        blot = m*(.30+.70*bars)*smooth(.18,.5,p.cloud(.05,.003))
        p.colour *= (1.-.55*blot*much)[...,None]
        p.lay(blot*much*.45,"2a2217",.42)
        p.film = np.maximum(p.film,blot*smooth(.45,1.,much)*.85)
        p.rough = mix(p.rough,.30,np.clip(m*much*.5,0.,1.))
    edge = np.minimum(np.minimum(p.X,p.wide-p.X),np.minimum(p.Y,p.tall))
    p.lay(np.exp(-edge/.05)*smooth(.2,.7,p.cloud(.05,.004))*.75,"1f1b14",.9)
    # Leaves and grit that came in on them.
    for _ in range(90):
        x,y,r = p.rng.uniform(.1,2.1),3.2-3.0*p.rng.random()**1.5,p.rng.uniform(.0015,.004)
        i,j = slice(*np.searchsorted(p.x,(x-.02,x+.02))),slice(p.h-np.searchsorted(p.y[::-1],y+.02),p.h-np.searchsorted(p.y[::-1],y-.02))
        d = np.exp(-(np.hypot(p.X[j,i]-x,(p.Y[j,i]-y)*1.3)/r)**4); p.colour[j,i] = mix(p.colour[j,i],tint("1c1610"),d[...,None]); p.height[j,i] += d*.0015
    sheet.place("floor",p,1.)


def bottles(sheet):
    """Medical oxygen as it was filled in the county: a green coat, a coat over
    that, a label round the shoulder and what twenty years of trucks did to it."""
    for k,(seed,old,number) in enumerate(((6131,.85,"4"),(6132,.55,"7"),(6133,1.,"2"))):
        p = Paint(ROUND,TALL,760,seed,"24523a",.36)
        n = p.cloud(.3,.01,1.5)
        p.colour *= (.72+.44*n+.10*(p.cloud(.02,.004,1.)-.5))[...,None]
        p.rough = .30+.20*p.cloud(.15,.004)
        p.height += (p.cloud(.006,.002,1.)-.5)*.00012
        # One stands behind the other in a truck: they rub at the same two heights.
        rub = np.exp(-((p.Y-.085)/.030)**2)+np.exp(-((p.Y-.47)/.026)**2)
        p.lay(p.scratch(90,.09,.0007,0.,.35,(60,230))*np.clip(.35+rub,0.,1.)*old,"7c8d7c",.45)
        worn = .46*p.cloud(.030,.002,1.25)+.40*p.cloud(.22,.02,1.8)+.15*rub*old+.26*np.exp(-p.Y/.012)-.03
        p.lay(smooth(.665,.680,worn),"6f7a68",.50,None,-.00008); p.lay(smooth(.695,.71,worn),"4a4b48",.42,None,-.00014)
        rust(p,smooth(.73,.79,worn)*.9,.35)
        # The label, on the side that is turned to the room.
        x,y,w,h = ROUND*.25,.500,.150,.118
        paper = rect(p,x-w*.5,y-h*.5,x+w*.5,y+h*.5,.004)
        near = np.exp(-np.minimum(np.abs(p.X-x-w*.5),np.abs(p.X-x+w*.5))/.012)+np.exp(-np.minimum(np.abs(p.Y-y-h*.5),np.abs(p.Y-y+h*.5))/.012)
        paper *= smooth(.40,.46,p.cloud(.05,.002)+(.30 if old<.8 else .16)-.26*near*old)
        band = rect(p,x-w*.5,y+h*.5-.036,x+w*.5,y+h*.5)
        ink = np.maximum.reduce([p.text("U.S.P.",x,y+.006,.0105,BOLD),p.text("COMPRESSED GAS   UN 1072",x,y-.0125,.0062,BOLD),
            p.text("KEEP FROM OIL, GREASE AND FIRE",x,y-.0265,.0052,PLAIN),p.text("USE NO OIL ON VALVE",x,y-.0385,.0052,PLAIN),p.text("Rx ONLY",x,y-.0505,.0052,PLAIN)])
        p.lay(paper,mix(tint("b5ad92"),tint("8d8264"),p.cloud(.05,.004)[...,None]),.52,None,.00012)
        p.lay(paper*band,"1f4a34",.5); p.lay(paper*p.text("OXYGEN",x,y+h*.5-.018,.0165,BOLD),"b9b196",.5)
        p.lay(paper*ink*.9,"1d1d1a",.5)
        p.lay(paper*dirt(p,.04)*.5,"4b4130",.6)
        for text,v,tall in (("E.M.S. 2",.335,.021),("No. "+number,.297,.018)): p.lay(p.text(text,x,v,tall,BOLD)*smooth(.25,.45,p.cloud(.03,.002))*.85,"a9a48e",.5)
        drips(p,[(p.rng.random()*ROUND,p.rng.uniform(.4,.7),p.rng.uniform(.2,.9)) for _ in range(26)],"17231b",.40,.40,.005)
        p.lay((1.-smooth(.0,.16,p.Y+.10*(p.cloud(.08,.004)-.5)))*.62,"2a241a",.75)
        p.lay(dirt(p,.12)*.13,"6d6a58",.7)		# Dust
        sheet.place("bottle%d" % (k+1),p,1.,True)


def metals(sheet):
    for name,colour,rough,seed,soil in (("brass","8a7040",.34,1,"3a2f1c"),("chrome","8f9190",.24,2,"3b3a35"),("zinc","7b7f80",.44,3,"413f38"),
            ("iron","4b4d4b",.55,4,"33271d"),("black","191a1a",.50,5,"4a4438"),("white","a9a899",.42,6,"4d493c"),("red","5b2019",.45,7,"241712"),("glass","b7b29f",.30,8,"8d866f")):
        p = Paint(.24,.24,300,6140+seed,colour,rough)
        p.colour *= (.70+.50*p.cloud(.09,.005))[...,None]
        p.lay(dirt(p,.06)*.40,soil,min(.8,rough+.25))
        p.lay(p.scratch(26,.06,.0007,.3,.8,(40,170))*.4,"4c4c4a" if name=="black" else "a5a294",rough)
        if name in ("zinc","iron"): rust(p,smooth(.70,.78,.62*p.cloud(.05,.004)+.42*p.cloud(.2))*.8,.5)
        sheet.place(name,p,1.,True)
    p = Paint(1.62,.076,400,6151,"5d625c",.50)			# Slotted angle, flattened out.
    p.colour *= (.62+.45*p.cloud(.3,.006))[...,None]
    def slots(pen,to,k):
        for x in np.arange(.03,1.62,.05):
            for y in (.019,.057): pen.rounded_rectangle([to(x-.009,y+.0042),to(x+.009,y-.0042)],int(.004*k),fill=255)
    s = p.brush(slots); p.lay(s,"070706",.9,None,-.002); p.cavity *= 1.-.75*s
    rust(p,smooth(.68,.76,.62*p.cloud(.05,.004)+.36*p.cloud(.3)+.05*p.brush(slots,.004))*.85,.5)
    sheet.place("angle",p,1.)
    p = Paint(.62,.050,560,6152,"5b5a43",.72)			# Webbing
    weave = .5+.5*np.sin(p.X*1100.)*np.sin(p.Y*900.)
    p.colour *= (.55+.30*weave+.30*p.cloud(.08,.004))[...,None]; p.height += weave*.0004
    for y in (.004,.046): p.lay(np.exp(-((p.Y-y)/.0018)**2)*.5,"2c2b20",.8)
    p.lay(dirt(p,.08)*.6,"2b261b",.8)
    sheet.place("webbing",p,1.)


def gear(sheet):
    p = Paint(1.83,.41,400,6161,"8f6b3e",.34)			# Backboard: birch ply under many coats of varnish.
    fine = p.cloud(.08,.003,.9,(.05,1.))
    p.colour *= (.60+.26*fine+.32*p.cloud(.5,.02,1.4,(.4,1.)))[...,None]
    p.lay(p.scratch(130,.22,.0010,0.,.8,(50,210))*.5,"b39a6c",.55)
    p.lay(dirt(p,.2)*.45,"3a2a17",.55)
    def holes(pen,to,k):
        for x in (.12,.36,.62,.915,1.21,1.47,1.71):
            for y in (.035,.375): pen.rounded_rectangle([to(x-.052,y+.0145),to(x+.052,y-.0145)],int(.014*k),fill=255)
    near,h = p.brush(holes,.006),p.brush(holes)
    p.lay(near*.55,"5b4226",.45); p.lay(h,"060504",.95,None,-.006); p.cavity *= 1.-.85*h
    for text,y,tall in (("BELLWETHER E.M.S.",.235,.040),("BOARD 2",.165,.030)): p.lay(p.text(text,.915,y,tall,BOLD)*smooth(.2,.5,p.cloud(.04,.002)),"1b1712",.5)
    edge = np.minimum(np.minimum(p.X,p.wide-p.X),np.minimum(p.Y,p.tall-p.Y))
    p.lay(np.exp(-edge/.008)*smooth(.3,.7,p.cloud(.05,.003))*.8,"5d4c33",.8)
    sheet.place("board",p,1.)
    p = Paint(1.62,.26,330,6162,"5e5b41",.82)			# Stretcher duck, folded in its poles.
    weave = np.sin(p.X*1500.)*np.sin(p.Y*1500.)
    p.colour *= (.55+.42*p.cloud(.3,.01)+.10*weave)[...,None]
    fold = p.cloud(.09,.010,1.5,(.16,1.)); p.height += fold*.010; p.colour *= (.70+.6*fold)[...,None]
    p.lay(dirt(p,.2)*.55,"2f2b1f",.85)
    for y in (.02,.24): p.lay(pen_line(p,[(0.,y),(1.62,y)],.002)*.6,"8b8466",.8,None,.0006)
    sheet.place("duck",p,1.)
    p = Paint(.60,.40,560,6163,"8c4c26",.66)			# Trauma bag: orange nylon, sun and washing.
    weave = np.sin(p.X*1700.)*np.sin(p.Y*1700.)
    p.colour *= (.60+.36*p.cloud(.25,.01)+.08*weave)[...,None]; p.height += weave*.00012
    crease = p.cloud(.10,.012,1.5,(.6,1.)); p.height += crease*.008; p.colour *= (.80+.40*crease)[...,None]
    p.lay(rect(p,-.1,.145,.7,.178),"8d8c80",.35,None,.0008)			# Reflecting tape
    for y in (.300,.045):
        p.lay(rect(p,-.1,y-.011,.7,y+.011),"25221c",.7,None,.0006); teeth = smooth(-.1,.3,np.sin(p.X*1500.))*np.exp(-((p.Y-y)/.0034)**2)
        p.lay(teeth,"7b7564",.4,None,.0012); p.lay(np.exp(-((p.Y-y)/.0006)**2),"0d0c0a",.8)
    p.lay(rect(p,.18,.200,.42,.268,.004),"b0a88e",.6,None,.0005); p.lay(p.text("TRAUMA",.30,.245,.0215,BOLD),"1a1a18",.6); p.lay(p.text("BELLWETHER E.M.S.  UNIT 2",.30,.215,.0090,BOLD),"1a1a18",.6)
    p.lay(dirt(p,.12)*.55,"33251a",.8)
    p.lay((1.-smooth(.0,.10,p.Y))*.6,"241c14",.8)
    sheet.place("bag",p,1.)
    p = Paint(.96,.48,250,6164,"9a4b22",.60)			# Traffic cone, unrolled
    p.colour *= (.62+.42*p.cloud(.2,.006))[...,None]
    p.lay(rect(p,-.1,.23,1.1,.33),"8f8d80",.42,None,.0006)
    p.lay(dirt(p,.12)*.62,"3a2d22",.8); p.lay(p.scratch(60,.14,.002,1.5,.6,(80,230))*.7,"2a231d",.8)
    p.lay((1.-smooth(.0,.16,p.Y+.1*(p.cloud(.08)-.5)))*.75,"241e17",.85)
    sheet.place("cone",p,1.,True)
    p = Paint(.46,.42,360,6165,"20211f",.46)			# Boot rubber
    p.colour *= (.70+.5*p.cloud(.1,.006))[...,None]; p.height += p.cloud(.08,.012,1.5,(.5,1.))*.0035
    p.lay((1.-smooth(.05,.24,p.Y+.12*(p.cloud(.08,.004)-.5)))*.85,"4b3e2b",.85); p.lay(dirt(p,.1)*.5,"57503f",.8)
    p.lay(rect(p,-.1,.352,.6,.366),"5e2a20",.5)
    p.lay(rect(p,-.1,-.1,.6,.030),"3a2c20",.8)
    sheet.place("boot",p,1.)
    p = Paint(.30,.30,420,6166,"a5a28f",.38)			# Hard hat
    p.colour *= (.72+.36*p.cloud(.12,.005))[...,None]; p.lay(p.scratch(70,.07,.0012,.5,1.5,(60,220))*.6,"4b4a42",.6)
    p.lay(dirt(p,.06)*.5,"514a39",.7)
    sheet.place("hat",p,1.)
    p = Paint(1.1,.032,400,6167,"8b6d2c",.55); p.colour *= (.55+.5*p.cloud(.15,.004))[...,None]; p.lay(dirt(p,.08)*.6,"2f271a",.75)
    sheet.place("cord",p,1.)
    p = Paint(.60,.11,420,6168,"4b5e63",.62)			# Splints: vinyl over board, tied with gauze
    p.colour *= (.62+.42*p.cloud(.12,.006))[...,None]; p.lay(dirt(p,.08)*.5,"2f2f28",.8)
    for y in (.006,.104): p.lay(pen_line(p,[(0.,y),(.6,y)],.0022)*.8,"98988a",.7,None,.0008)
    sheet.place("splint",p,1.)
    p = Paint(.50,.10,560,6169,"33443a",.42)			# Lantern, moulded green
    p.colour *= (.68+.45*p.cloud(.08,.004))[...,None]; p.lay(p.scratch(60,.05,.0008,0.,1.5,(60,220))*.5,"7f8c7c",.5)
    p.lay(rect(p,.075,.024,.175,.076,.003),"a59f88",.5); p.lay(p.text("E.M.S. 2",.125,.056,.0115,BOLD),"1b1c1a",.5); p.lay(p.text("RETURN TO SHED",.125,.037,.0080,BOLD),"1b1c1a",.5)
    p.lay(dirt(p,.05)*.5,"241f16",.75)
    sheet.place("lantern",p,1.,True)


def printed(sheet):
    """Cartons, a sign and the check sheet. All of it can be read."""
    kraft,cream,ink,blue,green = "85704e","b3ab95","1c1c1a","2c4257","2f4f3d"
    def carton(name,w,h,seed,colour,lines,bar=None,d=560):
        p = Paint(w,h,d,seed,colour,.74)
        p.colour *= (.70+.34*p.cloud(.12,.006))[...,None]; p.height += (p.cloud(.02,.003,1.,(.2,1.))-.5)*.0003
        if bar: p.lay(rect(p,-.1,bar[0],w+.1,bar[1]),bar[2],.6)
        for t,y,tall,c in lines: p.lay(p.text(t,w*.5,y,tall,BOLD)*.92,c,.6)
        edge = np.minimum(np.minimum(p.X,w-p.X),np.minimum(p.Y,h-p.Y))
        p.lay(np.exp(-edge/.004)*smooth(.35,.7,p.cloud(.03,.003))*.7,"a39474" if colour==kraft else "6e6550",.85)
        p.lay(dirt(p,.09)*.5,"40372a",.85)
        sheet.place(name,p,1.)
    carton("gauze",.26,.15,6171,cream,[("GAUZE SPONGES",.116,.0170,cream),("STERILE",.070,.0130,ink),("4 IN x 4 IN   12 PLY",.046,.0092,ink),("50 PACKS OF 2",.025,.0078,ink)],(.095,.138,blue))
    carton("roller",.24,.13,6172,cream,[("ROLLER GAUZE",.092,.0155,green),("STERILE   3 IN x 5 YD",.060,.0088,ink),("12 ROLLS",.036,.0100,ink)],(.0,.016,green))
    carton("sling",.30,.17,6173,kraft,[("TRIANGULAR BANDAGES",.112,.0150,ink),("MUSLIN  40 IN",.079,.0110,ink),("QTY 48",.048,.0150,ink)])
    carton("plain",.30,.20,6174,kraft,[])
    p = Paint(.62,.115,400,6181,"1f3a2d",.42)
    p.colour *= (.75+.35*p.cloud(.2,.006))[...,None]
    for text,x,y,tall in (("OXYGEN",.205,.0575,.052),("NO SMOKING",.480,.074,.0215),("STRAP EVERY BOTTLE",.480,.040,.0135)): p.lay(p.text(text,x,y,tall,BOLD),"b1ab93",.42)
    chip = blotches(p,[(x,y,p.rng.uniform(.003,.008)) for x in (.012,.608) for y in (.014,.10)]+[(p.rng.random()*.62,p.rng.choice([0.,.115]),p.rng.uniform(.002,.007)) for _ in range(12)],.45); rust(p,smooth(.05,.35,chip),.5)
    p.lay(dirt(p,.1)*.4,"5a5442",.7)
    sheet.place("sign",p,1.)
    p = Paint(.216,.279,1250,6182,"b9b199",.72)			# The check sheet on the clipboard
    p.colour *= (.86+.18*p.cloud(.08,.004))[...,None]
    line,hand = np.zeros((p.h,p.w)),np.zeros((p.h,p.w))
    head = np.maximum(p.text("BELLWETHER COUNTY E.M.S.   STATION 2",.108,.256,.0052,BOLD),p.text("SHED, WEEKLY CHECK",.108,.240,.0068,BOLD))
    rows = [("NOV 1","6 full","oil lamp out","dj"),("NOV 3","5 full","roof leaks!","dj"),("NOV 5","4 full","tub under leak","rh"),("NOV 7","4, 2 to refill","tub gone","rh"),("NOV 10","3","new batteries","dj"),("NOV 12","3, knock on it","","dj")]
    for i in range(12): line = np.maximum(line,pen_line(p,[(.012,.2088-i*.0155),(.204,.2088-i*.0155)],.0005))
    for x in (.012,.046,.106,.182,.204): line = np.maximum(line,pen_line(p,[(x,.2243),(x,.0383)],.0005))
    for text,x in (("DATE",.015),("OXYGEN",.050),("REMARKS",.110),("BY",.185)): head = np.maximum(head,say(p,text,x,.2160,.0036))
    for i,row in enumerate(rows):
        for text,x in zip(row,(.015,.050,.110,.186)):
            if text: hand = np.maximum(hand,say(p,text,x,.1985-i*.0155+.0006*np.sin(i*7.),.0066,HAND))
    p.lay(line*.75,"4c5a52",.7); p.lay(head*.95,"25302a",.7); p.lay(np.clip(hand*1.7,0.,1.),"161a2c",.6)
    ring = np.hypot(p.X-.16,p.Y-.055); p.lay(np.exp(-((ring-.031)/.0018)**2)*.35*p.cloud(.03,.003),"6a4f2d",.7)
    p.lay(np.exp(-np.minimum(np.minimum(p.X,p.wide-p.X),p.Y)/.006)*.45*p.cloud(.03,.003),"6e6048",.8); p.lay(dirt(p,.09)*.4,"8b7d5f",.7)
    p.height += p.cloud(.09,.02,1.7)*.0025
    sheet.place("check",p,1.)


def door(sheet):
    """The back of the leaf: primer, and the frame that stiffens it."""
    p = Paint(*LEAF,280,6191,"5f625a",.55)
    p.colour *= (.55+.46*p.cloud(.5,.015,1.4)+.12*(p.cloud(.04,.005)-.5))[...,None]
    p.lay(dirt(p,.5)*.55,"36342c",.7)
    hand = np.exp(-((p.X-.10)/.13)**2-((p.Y-1.05)/.22)**2); p.lay(hand*smooth(.25,.7,p.cloud(.08,.006))*.8,"231f18",.40)
    p.lay(p.scratch(60,.14,.002,.3,.8,(70,220))*.5,"85847a",.5)
    p.lay(p.scratch(50,.20,.004,.1,.4,(70,220))*np.exp(-((p.Y-.14)/.12)**2)*.8,"1c1a17",.6)
    chips = blotches(p,[(p.rng.choice([0.,LEAF[0]]),p.rng.random()*2.2,p.rng.uniform(.006,.03)) for _ in range(24)]+[(p.rng.random()*LEAF[0],p.rng.random()*.30,p.rng.uniform(.01,.05)) for _ in range(18)],.45)
    p.lay(smooth(-.3,.05,chips)*.7,"5f4630",.7); rust(p,smooth(.05,.35,chips)*.9)
    drips(p,[(p.rng.random()*LEAF[0],2.2,p.rng.uniform(.2,.9)) for _ in range(24)],"26241d",1.3,.45,.010)
    p.lay((1.-smooth(.03,.36,p.Y+.2*(p.cloud(.2,.01)-.5)))*.65,"2b2519",.8)
    sheet.place("leaf",p,1.)


def grain(path):
    """Close grain: two slopes, light and dark, dull and shiny. Stretched along
    one side it is the fibre of wood."""
    p = Paint(.25,.25,2048,6199)
    h = .55*(p.cloud(.006,.0009,.9)-.5)+.75*(p.cloud(.03,.002,1.2)-.5)+.35*(p.cloud(.0016,None,.6)-.5)
    dx,dy = (np.roll(h,-1,1)-np.roll(h,1,1))*.9,(np.roll(h,1,0)-np.roll(h,-1,0))*.9
    a = np.dstack([.5+dx,.5+dy,.5+.75*(p.cloud(.02,.0006,.8)-.5),.5+.9*(p.cloud(.012,.0008,.8)-.5)])
    Image.fromarray(np.round(np.clip(a,0.,1.)*255.).astype(np.uint8),"RGBA").save(path,lossless=True,quality=100)
    print(path.name,round(path.stat().st_size/1e6,2),"MB")


def sheets():
    lot_kit.SIDE,lot_kit.GUTTER = 2048,6
    s = Sheet()
    steel(s); timber(s); floor(s); bottles(s); metals(s); gear(s); printed(s); door(s)
    print("patches fill",round(sum(a.shape[0]*a.shape[1] for _,a,_,_ in s.patches)/2048**2,3))
    s.pack()
    print("sheet filled to",s.top)
    return s


if __name__=="__main__":
    s = sheets()
    Image.fromarray(np.round(np.clip(s.colour[...,:3],0,1)*255).astype(np.uint8)).save(sys.argv[1])
