"""The materials of the kitchen. One sheet of 2048 for everything in it."""
import numpy as np
from PIL import ImageDraw,Image
from kitchen_shapes import ROOT
from lot_kit import Paint,Sheet,smooth,mix,tint
from scipy import ndimage

N = lambda a: (a-.5)*2.


def speck(p,share,size=1.):
    """Scattered spots, about so much of the ground."""
    a = ndimage.gaussian_filter(p.rng.normal(size=(p.h,p.w)),size,mode="wrap")
    a /= a.std()
    from scipy.special import erfinv
    t = np.sqrt(2)*erfinv(1-2*share)
    return smooth(t-.25,t+.25,a)


def grime(p,mask,deep=.5,colour="2c2318"):
    p.lay(np.clip(mask,0,1)*deep,colour,None)


def floor():
    """Four by four tiles of nine inches: two light rows fresh and worn, two dark."""
    t = .2286
    p = Paint(4*t,4*t,720,3,"8f8468",.42)
    base = {(0,0):"9c9174",(0,1):"8d8162",(1,0):"5a5c4c",(1,1):"5c5743"}
    veins = p.cloud(.09,.002,1.25,(1.,2.6))
    veins2 = p.cloud(.05,.0015,1.1,(2.4,1.))
    fine = p.cloud(.01,.001,.7)
    wear = p.cloud(.16,.004,1.5)
    for i in range(4):
        for j in range(4):
            dark,worn = i//2,i%2
            m = ((p.X//t).astype(int)==j)&((p.Y//t).astype(int)==i)
            c = tint(base[(dark,worn)])*p.rng.uniform(.90,1.07)
            v = veins if (j+i)%2 else veins2
            s = smooth(.60,.74,v)*.55+smooth(.42,.30,v)*.35
            other = tint("bfb291" if not dark else "85866f")
            deep = tint("6d6046" if not dark else "33392f")
            col = c*(1.+.10*N(fine))[...,None]
            col = mix(col,other,(smooth(.50,.95,v)*.50)[...,None])
            col = mix(col,deep,(smooth(.50,.08,v)*.60)[...,None])
            if worn:	# The pattern has gone in patches, the brown body shows.
                w = smooth(.30,.85,wear)*.80
                col = mix(col,tint("6c5a40")*(1.+.2*N(fine))[...,None],w[...,None])
            p.colour = np.where(m[...,None],col,p.colour)
            r = .36+.10*fine if not worn else .52+.14*fine+.10*smooth(.4,.66,wear)
            p.rough = np.where(m,r,p.rough)
            # No tile lies quite level with the next one.
            a,b,c0 = p.rng.normal(size=3)*[.0016,.0016,.00012]
            p.height += m*((p.X-(j+.5)*t)*a+(p.Y-(i+.5)*t)*b+c0)
    ex = np.minimum(p.X%t,t-p.X%t); ey = np.minimum(p.Y%t,t-p.Y%t)
    e = np.minimum(ex,ey)+.0006*N(p.cloud(.03,.001,1.))
    seam = smooth(.0016,.0004,e)
    p.height -= .0009*smooth(.0022,.0003,e)
    p.lay(seam*.9,"17130d",.85); p.cavity *= 1-.6*seam
    grime(p,smooth(.014,.001,e)*(.35+.5*p.cloud(.05,.002)),.6)
    # Heels, chair legs, forty years of a mop.
    p.lay(p.scratch(120,.05,.0006,.8,1.2)*.35,"b5aa8d",.6,None,-.00005)
    p.lay(p.scratch(26,.05,.0022,.3,1.5)*.55,"1f1b16",.5)
    chip = speck(p,.0025,2.2)*smooth(.035,.0,np.minimum(ex,ey))
    p.lay(chip,"2a2118",.85,None,-.0006)
    p.rough += .10*N(p.cloud(.25,.01))
    return p


def bead():
    """Beadboard up to one metre, twenty-four boards of two inches."""
    b = .05
    p = Paint(1.2,.98,540,5,"848c78",.40)
    x = p.X%b
    k = (p.X//b).astype(int)
    p.colour *= (1.+.05*p.rng.normal(size=24))[k][...,None]
    # Old paint with brush marks, over grain.
    grain = p.cloud(.10,.0015,1.1,(1.,10.))
    p.height += .00010*N(grain)+.00006*N(p.cloud(.02,.001,.8,(1.,7.)))
    g = np.abs(x-.0035)
    p.height -= .0026*smooth(.0022,.0002,g)
    d = np.abs(x-.0098)
    p.height += .0016*np.sqrt(np.clip(1-(d/.0042)**2,0,1))-.0012*smooth(.0066,.0044,d)*(d>.0042)
    groove = smooth(.0024,.0003,g)
    grime(p,groove*.8+smooth(.006,.0043,d)*(d>.0040)*.6,.85)
    p.cavity *= 1-.45*groove
    p.colour *= (1.+.10*N(p.cloud(.35,.004,1.6)))[...,None]
    low = smooth(.30,.0,p.Y)
    grime(p,low*(.25+.7*p.cloud(.12,.003,1.5,(1.,.4))),.75,"352b1e")
    p.lay(p.runs([(p.rng.random()*1.2,p.rng.uniform(.3,.97),p.rng.uniform(.2,.6)) for _ in range(34)],.32,.003)*.30,"4a3c28",.6)
    # Chips, first on the bead and low down.
    c = speck(p,.010,2.0)*(.35+.9*smooth(.45,.05,p.Y))+speck(p,.004,1.2)*smooth(.0045,.002,d)*2
    c = smooth(.35,.7,c)
    p.lay(c,"b9ad92",.75,None,-.00022)
    core = smooth(.6,1.,ndimage.gaussian_filter(c,1.6))
    p.lay(core,"6b4c30",.8,None,-.0001)
    p.lay(p.scratch(60,.09,.0007,.1,.5)*.5,"a7a68f",.6,None,-.00008)
    p.rough += .10*N(p.cloud(.2,.004))
    return p


def paper():
    """Wallpaper of about 1960: pale stripes and small sprigs, gone brown."""
    w = .40
    p = Paint(1.6,1.47,470,7,"b9ab88",.72)
    k = (p.X%.10)/.10
    p.lay((np.abs(k-.5)<.22)*.35,"c9bfa2")
    for at,wide in ((.24,.012),(.76,.012),(.21,.005),(.79,.005)):
        p.lay((np.abs(k-at)<wide)*.55,"8b8f78")
    def sprigs(pen,at,kk):
        for i in range(-1,17):
            for j in range(-1,12):
                cx,cy = .05+i*.10,.066+j*.13+(.065 if i%2 else 0.)
                for a,l in ((1.57,.024),(1.05,.017),(2.1,.017),(.5,.012),(2.64,.012)):
                    pen.line([at(cx,cy),at(cx+np.cos(a)*l*.6,cy+np.sin(a)*l*.7),at(cx+np.cos(a)*l,cy+np.sin(a)*l)],fill=230,width=max(1,int(.0014*kk)))
                pen.line([at(cx,cy),at(cx+.003,cy-.022)],fill=230,width=max(1,int(.0013*kk)))
    p.lay(p.brush(sprigs)*.85,"5f6e55")
    def buds(pen,at,kk):
        for i in range(-1,17):
            for j in range(-1,12):
                cx,cy = .05+i*.10,.066+j*.13+(.065 if i%2 else 0.)
                for a,l in ((1.57,.026),(1.05,.019),(2.1,.019)):
                    x,y = at(cx+np.cos(a)*l,cy+np.sin(a)*l); r = .0030*kk
                    pen.ellipse([x-r,y-r,x+r,y+r],fill=255)
    p.lay(p.brush(buds)*.75,"9a7355")
    # The print has faded unevenly and the plaster behind it is not flat.
    p.lay(smooth(.40,.75,p.cloud(.5,.01,1.6))*.42,"b8a985")
    p.height += .0014*N(p.cloud(.5,.03,2.2))+.00012*N(p.cloud(.02,.002,.9))+.00035*N(p.cloud(.09,.006,1.5))
    s = np.minimum(p.X%.533,.533-p.X%.533)+.0004*N(p.cloud(.1,.004))
    seam = smooth(.0013,.0003,s)
    p.height += .00035*smooth(-.0008,.0008,(p.X%.533)-.0012)*smooth(.02,.002,p.X%.533)
    grime(p,seam+smooth(.010,.001,s)*.35*p.cloud(.08,.004),.7,"4a3a24")
    p.colour *= (1.+.13*N(p.cloud(.6,.004,1.5)))[...,None]
    # Smoke has settled under the ceiling, water has come down in three places.
    top = smooth(1.02,1.47,p.Y+.07*N(p.cloud(.3,.01)))
    grime(p,top*.40,.8,"5a4423")
    starts = [(x+p.rng.normal()*.03,1.465,p.rng.uniform(.3,1.)) for x in (.33,.37,.42,1.18,1.22) for _ in range(3)]
    p.lay(ndimage.gaussian_filter(p.runs(starts,.95,.011,.03),1.2)*.40,"6b4c26",.62)
    for cx,wide,deep in ((.38,.16,.42),(1.2,.10,.26)):
        edge = np.hypot((p.X-cx)/wide,(1.47-p.Y)/deep)+.16*N(p.cloud(.16,.004,1.4))
        p.lay(smooth(1.02,.94,edge)*.24,"8b6a3c"); p.lay(smooth(.09,.0,np.abs(edge-.97))*.42,"5a3d1c")
    # Hands and a chair back.
    p.lay(p.scratch(26,.06,.0007,0.,1.5)*.4,"d6ccb0",.8)
    p.lay(speck(p,.0012,1.3)*.7,"4c3a22")
    return p


def ceiling(stain):
    p = Paint(1.4,1.1333,260,9,"b7ac93",.85)
    p.height += .0016*N(p.cloud(.4,.02,2.))+.00035*N(p.cloud(.03,.004,1.))
    p.colour *= (1.+.10*N(p.cloud(.6,.006,1.5)))[...,None]
    c = np.abs(p.cloud(.5,.006,1.25)-.5)
    crack = smooth(.0055,.0008,c)*smooth(.46,.58,p.cloud(.45,.05,1.8))
    p.lay(crack*.85,"3f3524",.9,None,-.0008); p.cavity *= 1-.5*crack
    p.lay(speck(p,.0010,1.)*.5,"5b4a30")
    if stain:
        r = np.hypot((p.X-.68)/.40,(p.Y-.58)/.31)
        r = r+.20*N(np.clip(p.cloud(.30,.006,1.5),0,1))
        r2 = np.hypot((p.X-.82)/.20,(p.Y-.50)/.17)+.17*N(p.cloud(.16,.005,1.4))
        p.lay(smooth(1.0,.90,r)*.42,"8a6a3c"); p.lay(smooth(1.,.93,r2)*.40,"6d4c24")
        for ring,at in ((r,.97),(r,.80),(r2,.95),(r,.55)): p.lay(smooth(.045,.0,np.abs(ring-at))*(.62 if at>.9 else .32),"4c3113")
        # The paint has let go in the middle of it.
        flake = smooth(.62,.70,p.cloud(.05,.003,1.2))*smooth(.62,.40,r)
        p.lay(flake,"77684c",.95,None,-.0013)
        p.height += .0035*smooth(1.,.2,r2)*-1.
    return p


def gloss():
    """Cream gloss on wood, for everything that was once white."""
    p = Paint(.9,.5,640,13,"b9b199",.36)
    p.height += .00009*N(p.cloud(.10,.0016,1.1,(10.,1.)))+.00025*N(p.cloud(.12,.01,1.8))
    p.colour *= (1.+.09*N(p.cloud(.3,.003,1.5)))[...,None]
    grime(p,smooth(.45,1.05,p.cloud(.25,.004,1.4))*.6,.6,"5d4b2e")
    c = smooth(.4,.8,speck(p,.0045,1.7))
    p.lay(c,"8b7450",.8,None,-.0002)
    p.lay(smooth(.55,1.,ndimage.gaussian_filter(c,1.7)),"4d3520",.85)
    p.lay(p.scratch(70,.06,.0006,0.,1.6)*.4,"8d8266",.6,None,-.00005)
    p.rough += .14*N(p.cloud(.15,.003))
    return p


def grained(p,pale,deep,rings=.018,pores=1.,strong=1.):
    """Boards along x: rings that open and close, pores, light bands."""
    warp = N(p.cloud(.7,.02,2.,(5.,1.)))*.022
    line = (p.Y+warp)/rings+1.5*N(p.cloud(.30,.004,1.7,(9.,1.)))
    band = .5+.5*np.sin(line*2*np.pi)
    band = band**1.6
    fine = p.cloud(.02,.0008,.7,(26.,1.))
    p.colour = mix(tint(pale),tint(deep),np.clip(.18+.25*(1-strong)+strong*(.50*band+.28*N(fine)),0,1)[...,None])
    pore = smooth(.70,.82,fine)*(.35+.65*band)*pores
    p.lay(pore*.65,"2a1a0d",.7,None,-.00006)
    p.height += .00005*band


def table():
    """The table top: five boards, varnish gone where the plates have been."""
    p = Paint(1.04,.72,820,17,"6d4a2c",.38)
    # Quiet grain, or it reads as stripes that somebody has pulled long.
    grained(p,"86653f","5e432a",.013,.45,.42)
    pore = smooth(.66,.80,p.cloud(.0045,.0006,.8,(7.,1.)))
    p.lay(pore*.30,"2a1a0d",.62,None,-.00005)
    b = .144
    k = np.minimum((p.Y//b).astype(int),4)
    shift = p.rng.integers(80,700,5)
    for i in range(5):
        m = k==i
        p.colour = np.where(m[...,None],np.roll(p.colour,shift[i],1)*p.rng.uniform(.84,1.10),p.colour)
        p.height = np.where(m,np.roll(p.height,shift[i],1),p.height)
    j = np.minimum(p.Y%b,b-p.Y%b)
    j = np.where((p.Y<.01)|(p.Y>.71),1.,j)
    seam = smooth(.0011,.0002,j)
    p.lay(seam*.9,"140c06",.8,None,-.0009); p.cavity *= 1-.6*seam
    p.lay(smooth(.006,.0005,j)*.35,"26170b")
    # Bare places before both seats and along the edges.
    bare = np.zeros_like(p.X)
    for cx,cy,rx,ry in ((.17,.36,.22,.24),(.88,.36,.20,.27)):
        bare = np.maximum(bare,smooth(1.30,.20,np.hypot((p.X-cx)/rx,(p.Y-cy)/ry)+.34*N(p.cloud(.12,.002,1.3,(3.,1.)))))
    edge = np.minimum(np.minimum(p.X,1.04-p.X),np.minimum(p.Y,.72-p.Y))
    bare = np.maximum(bare,smooth(.030,.003,edge+.018*N(p.cloud(.09,.003))))
    dry = p.colour*1.12+.035
    grey = dry.mean(-1,keepdims=True)
    p.colour = mix(p.colour,mix(dry,np.broadcast_to(grey*[1.03,1.,.93],dry.shape),.42),(bare*.62)[...,None])
    p.rough = mix(p.rough,.68,bare)
    p.height -= bare*.00012
    # Rings of cups, one burn, cuts.
    for cx,cy,r,s in ((.70,.50,.036,.5),(.745,.47,.036,.35),(.30,.17,.038,.45),(.93,.21,.036,.35),(.80,.60,.036,.55)):
        d = np.abs(np.hypot(p.X-cx,p.Y-cy)-r)+.0012*N(p.cloud(.03,.002))
        p.lay(smooth(.0030,.0008,d)*s*(.4+.9*p.cloud(.05,.004)),"24150a" if s>.4 else "a98a62",.6)
    d = np.hypot((p.X-.52)/1.,(p.Y-.62)/.55)+.004*N(p.cloud(.02,.002))
    p.lay(smooth(.022,.012,d)*.85,"120b07",.8)
    p.lay(p.scratch(210,.10,.00045,.2,.9)*.55,"b89468",.6,None,-.00006)
    p.lay(p.scratch(60,.04,.0006,1.2,1.2)*.7,"2a190c",.6,None,-.00012)
    p.colour *= (1.+.10*N(p.cloud(.4,.004,1.6)))[...,None]
    p.rough += .16*N(p.cloud(.12,.002,1.2))
    return p


def wood():
    p = Paint(.9,.17,860,19,"7a5230",.42)
    grained(p,"7c5b3a","513823",.012,.6,.55)
    p.lay(smooth(.50,1.,p.cloud(.08,.002,1.3))*.22,"94795a",.62)
    p.lay(p.scratch(60,.05,.0005,.1,1.)*.5,"b08c62",.6,None,-.00005)
    grime(p,smooth(.6,.9,p.cloud(.12,.003))*.6,.6)
    p.rough += .12*N(p.cloud(.05,.002))
    return p


def enamel():
    p = Paint(.6,.42,600,23,"cfcab9",.16)
    p.height += .00016*N(p.cloud(.10,.02,2.))+.00002*N(p.cloud(.006,.002,.8))
    p.colour *= (1.+.045*N(p.cloud(.3,.005,1.5)))[...,None]
    grime(p,smooth(.5,1.1,p.cloud(.2,.003,1.3))*.4,.5,"6d5329")
    p.lay(p.scratch(60,.05,.0004,0.,1.6)*.30,"8d8673",.35)
    c = smooth(.4,.7,speck(p,.00035,1.5))
    p.lay(ndimage.gaussian_filter(c,2.2)*.9,"7c4f2a",.6)
    p.lay(c,"14110e",.6,None,-.0004)
    p.rough += .07*N(p.cloud(.12,.002,1.))
    return p


def steel():
    p = Paint(.26,.24,560,29,"98968f",.30,)
    p.film[:] = .75
    p.rough += .16*N(p.cloud(.06,.001,1.,(5.,1.)))
    p.lay(p.scratch(120,.05,.0005,0.,1.6)*.4,"c4c2b8",.38,None,-.00003)
    grime(p,smooth(.45,1.0,p.cloud(.09,.002,1.2)),.6,"4a3a24")
    p.film *= 1-.5*smooth(.70,.86,p.cloud(.09,.002,1.2))
    p.lay(speck(p,.003,1.1)*.8,"3a2a18",.7,0.)
    return p


def iron():
    p = Paint(.26,.24,560,31,"211f1d",.62)
    p.height += .00022*N(p.cloud(.008,.001,.6))+.0002*N(p.cloud(.05,.004,1.2))
    p.lay(smooth(.56,.80,p.cloud(.06,.0015,1.1))*.55,"3f3630",.75)
    p.lay(smooth(.66,.82,p.cloud(.03,.001,1.))*.5,"5a3f28",.85)
    p.lay(speck(p,.02,.8)*.5,"4b4640",.45)
    return p


def brass():
    p = Paint(.12,.12,1100,37,"9c7a3e",.34)
    p.film[:] = .75
    p.lay(smooth(.35,.95,p.cloud(.03,.0008,1.1))*.8,"4a3a20",.55)
    p.lay(p.scratch(110,.02,.0003,0.,1.6)*.6,"d3b06a",.28,None,-.00002)
    p.rough += .10*N(p.cloud(.01,.0008,1.))
    p.height += .00005*N(p.cloud(.004,.0008,.8))
    return p


def aluminium():
    p = Paint(.40,.20,620,41,"a2a19b",.36)
    p.film[:] = .75
    p.rough += .05*np.sin(p.Y*2*np.pi/.0032)+.14*N(p.cloud(.08,.0015,1.1))
    p.height += .000012*np.sin(p.Y*2*np.pi/.0032)+.00022*N(p.cloud(.06,.012,1.6))
    p.lay(smooth(.10,.0,p.Y+.03*N(p.cloud(.05,.002)))*.72,"1c1814",.7,.35)
    p.lay(p.runs([(p.rng.random()*.4,p.rng.uniform(.1,.19),.6) for _ in range(9)],.08,.0022)*.5,"4a3216",.5,.4)
    p.lay(p.scratch(80,.04,.0004,0.,1.6)*.4,"d0cfc8",.3)
    return p


def blanket():
    """Gray wool with one dark stripe across it. X runs along the fold."""
    p = Paint(.52,.36,900,43,"6b6b69",.95)
    a = np.sin(p.X*2*np.pi/.0034+1.5*N(p.cloud(.02,.002)))*np.sin(p.Y*2*np.pi/.0034+1.5*N(p.cloud(.02,.002)))
    fuzz = p.cloud(.006,.0011,.5)
    p.height += .00035*N(p.cloud(.018,.0015,.9))+.00016*a+.00025*N(fuzz)
    m = smooth(.004,.0,np.abs(p.Y-.083)-.030+.0010*N(p.cloud(.004,.001,.6)))
    p.lay(m*.92,"1e2126")
    p.colour *= (1.+.28*N(p.cloud(.012,.0011,.6))+.10*a+.12*N(p.cloud(.2,.004)))[...,None]
    p.lay(speck(p,.012,.7)*.5,"b0aea6"); p.lay(speck(p,.012,.7)*.5,"262626")
    # Pills.
    b = speck(p,.006,1.6); p.lay(b*.4,"8b8983",None,None,.0008)
    return p


def china():
    p = Paint(.30,.15,680,47,"d8d3c4",.13)
    p.height += .00010*N(p.cloud(.05,.01,1.8))
    p.colour *= (1.+.04*N(p.cloud(.1,.003,1.4)))[...,None]
    c = np.abs(p.cloud(.06,.0015,1.15)-.5)
    p.lay(smooth(.006,.0,c)*smooth(.5,.7,p.cloud(.1,.01))*.35,"6e5836")
    p.lay(speck(p,.0007,1.)*.8,"3a2c1c",.4)
    p.rough += .06*N(p.cloud(.05,.002))
    return p


def cloth():
    """Tan twill of a county shirt, softened by the wash."""
    p = Paint(.5,.5,560,53,"8a7552",.90)
    tw = np.sin((p.X+p.Y)*2*np.pi/.0045)
    p.colour *= (1.+.045*tw+.10*N(p.cloud(.004,.0015,.4))+.07*N(p.cloud(.25,.004,1.5)))[...,None]
    p.height += .000045*tw+.0013*N(p.cloud(.08,.006,1.8,(1.,2.2)))+.00005*N(p.cloud(.004,.0015,.4))
    return p


def badge():
    """A star of seven points in a ring, brass, the raised parts rubbed bright."""
    p = Paint(.074,.074,2300,59,"8d7038",.32)
    p.film[:] = .75
    x,y = p.X-.037,p.Y-.037
    r,a = np.hypot(x,y),np.arctan2(x,y)
    n = 5
    k = (a+np.pi/n)%(2*np.pi/n)-np.pi/n
    ray = .034*np.cos(np.pi/n)*.0+.0
    edge = r*np.cos(np.abs(k)-.0)+r*np.sin(np.abs(k))*2.05
    p.height += .0011*smooth(0.,.030,.034-edge)
    ring = np.abs(r-.0128)
    p.lay(smooth(.0010,.0004,ring),None,None,None,.0006)
    p.lay(smooth(.0125,.0118,r),"6b5429",.38,None,-.0003)
    # A mountain over water, without a word on it.
    hill = smooth(.0,.0006,.0055-np.abs(x)*.85-y+.0012*np.sin(x*900.))*(r<.0112)*(y>-.002)
    p.lay(hill,"b8954d",.28,None,.0005)
    for yy in (-.0045,-.0068,-.009): p.lay(smooth(.0006,.0002,np.abs(y-yy-.0004*np.sin(x*1800)))*(r<.0112),"b8954d",.28,None,.0004)
    t = np.pi/2/n
    for i in range(24):
        q = i*2*np.pi/24
        p.lay(smooth(.0007,.0003,np.hypot(x-.0142*np.sin(q),y-.0142*np.cos(q))),None,None,None,.0004)
    low = np.clip(p.hollows(.0011,1.5),0,1)
    grime(p,(1-low)*1.6+smooth(.55,.8,p.cloud(.012,.0005,1.1))*.35,.85,"1c150b")
    p.lay(p.scratch(60,.01,.00015,0.,1.6)*.4,"d9b872",.24)
    return p


def nameplate():
    p = Paint(.066,.017,2600,61,"a39d8c",.34)
    p.film[:] = .35
    m = p.text("KIT",.033,.0085,.0088,"Barlow-SemiBold.ttf")
    p.lay(m,"0b0b0c",.5,0.,-.0004)
    e = np.minimum(np.minimum(p.X,.066-p.X),np.minimum(p.Y,.017-p.Y))
    p.lay(smooth(.0005,.0002,np.abs(e-.0013))*.6,"2b2922",.5)
    p.lay(p.scratch(70,.012,.00014,0.,.6)*.5,"b9b4a4",.24)
    p.rough += .10*N(p.cloud(.006,.0006,1.))
    return p


def calendar():
    """One page: a picture that has gone pale, numbers, days that were struck out."""
    p = Paint(.26,.38,820,67,"c8bd9f",.8)
    # Hills over a river, two inks.
    top = (p.Y>.205)&(p.Y<.365)&(p.X>.012)&(p.X<.248)
    sky = mix(tint("a9ae9c"),tint("c7b98e"),smooth(.36,.26,p.Y)[...,None])
    pic = sky
    for base,amp,s,c in ((.292,.022,1.,"7f8d84"),(.272,.018,2.3,"5f7064"),(.250,.012,4.1,"3f4f41")):
        h = base+amp*np.sin(p.X*21*s+s)+amp*.4*np.sin(p.X*57*s+2*s)+.004*N(p.cloud(.01,.001,.7))
        pic = mix(pic,tint(c),smooth(.0006,-.0006,p.Y-h)[...,None])
    w = smooth(.0006,-.0006,p.Y-.232-.002*np.sin(p.X*30))
    pic = mix(pic,tint("93a09a")*(1.+.2*N(p.cloud(.02,.001,.8,(6.,1.))))[...,None],w[...,None])
    p.colour = np.where(top[...,None],mix(pic,tint("c8bd9f"),.18),p.colour)
    def lines(pen,at,k):
        for i in range(8): pen.line([at(.012+i*.0337,.010),at(.012+i*.0337,.182)],fill=255,width=max(1,int(.0005*k)))
        for j in range(7): pen.line([at(.012,.010+j*.0287),at(.248,.010+j*.0287)],fill=255,width=max(1,int(.0005*k)))
    p.lay(p.brush(lines)*.7,"4c4636")
    n = 1
    crossed = np.zeros_like(p.X)
    for row in range(6):
        for col in range(7):
            if (row==0 and col<6) or n>30: continue
            x,y = .012+col*.0337,.182-(row+1)*.0287
            p.lay(p.text(str(n),x+.0095,y+.0195,.0085,"Barlow-SemiBold.ttf")*.9,"2c2a24")
            if n<=11: 
                q = p.rng.normal(size=4)*.0015
                crossed = np.maximum(crossed,p.brush(lambda pen,at,k: (pen.line([at(x+.006+q[0],y+.004+q[1]),at(x+.028+q[2],y+.024+q[3])],fill=230,width=max(1,int(.0007*k))))))
            n += 1
    p.lay(crossed*.8,"2f3238")
    p.colour *= (1.+.07*N(p.cloud(.2,.003,1.5)))[...,None]
    grime(p,smooth(.03,.0,np.minimum(p.X,.26-p.X))*.4+smooth(.03,.0,p.Y)*.6*p.cloud(.03,.002),.5,"6b4f28")
    p.height += .0009*N(p.cloud(.14,.01,2.))
    return p


def plastic():
    """Moulded plastic, light so that it takes a tint."""
    p = Paint(.26,.22,560,71,"cfc9ba",.33)
    p.height += .00004*N(p.cloud(.004,.001,.4))
    p.colour *= (1.+.06*N(p.cloud(.1,.003,1.4)))[...,None]
    grime(p,smooth(.45,1.05,p.cloud(.07,.002,1.2))*.30,.5,"4c3c26")
    p.lay(p.scratch(60,.03,.0004,0.,1.6)*.4,"8d8878",.5,None,-.00003)
    p.rough += .12*N(p.cloud(.05,.002))
    return p


def dialring():
    p = Paint(.09,.09,1500,73,"c9c3b2",.35)
    x,y = p.X-.045,p.Y-.045
    r = np.hypot(x,y)
    grime(p,smooth(.036,.042,r)*.5+smooth(.55,.8,p.cloud(.02,.001))*.5,.6)
    for i in range(10):
        a = np.radians(60-30*i+90)
        # What the finger has left of the figures.
        d = np.hypot(x-.0305*np.cos(a),y-.0305*np.sin(a))
        p.lay(smooth(.0052,.0046,np.abs(d-.0)+.0006*N(p.cloud(.004,.0006)))*.20,"6d6350")
        p.lay(smooth(.0020,.0012,d+.0009*N(p.cloud(.004,.0006)))*.6,"37342d")
    p.lay(smooth(.0155,.0150,r),"b9ad90",.5)
    p.lay(p.scratch(30,.01,.0003,0.,1.6)*.3,"7b745f")
    return p


def radio():
    """Front of a table radio: cloth of the loudspeaker and a scale."""
    p = Paint(.26,.145,1000,79,"33291e",.45)
    cl = (p.X>.014)&(p.X<.150)&(p.Y>.014)&(p.Y<.131)
    wv = np.sin(p.X*2*np.pi/.0042)*np.sin(p.Y*2*np.pi/.0042)
    p.colour = np.where(cl[...,None],tint("7c6a48")*(1.+.45*wv+.25*N(p.cloud(.006,.001,.6)))[...,None],p.colour)
    p.rough = np.where(cl,.95,p.rough); p.height += np.where(cl,.0003*wv-.0012,0.)
    e = np.minimum(np.minimum(p.X-.014,.150-p.X),np.minimum(p.Y-.014,.131-p.Y))
    grime(p,cl*smooth(.012,.0,e)*.7,.7)
    gl = (p.X>.162)&(p.X<.247)&(p.Y>.078)&(p.Y<.126)
    p.colour = np.where(gl[...,None],tint("a99a72"),p.colour); p.rough = np.where(gl,.12,p.rough)
    def ticks(pen,at,k):
        for y in (.092,.110):
            pen.line([at(.167,y),at(.242,y)],fill=255,width=max(1,int(.0005*k)))
            for i in range(26): pen.line([at(.168+i*.00292,y),at(.168+i*.00292,y+(.006 if i%5==0 else .003))],fill=255,width=max(1,int(.0004*k)))
    p.lay(p.brush(ticks)*.85*gl,"2b2114"); p.lay((np.abs(p.X-.213)<.0006)*gl,"7a3b1c")
    grime(p,smooth(.55,.85,p.cloud(.05,.002))*.6,.5)
    return p


def legal():
    """The pad as it was bought: yellow, ruled, a margin. Also under PadFace."""
    p = Paint(.21,.30,560,83,"cdb866",.85)
    def lines(pen,at,k):
        for i in range(33): pen.line([at(0.,.262-i*.0083),at(.21,.262-i*.0083)],fill=255,width=max(1,int(.00045*k)))
    p.lay(p.brush(lines)*.45,"5f7a86")
    for x in (.0315,.0330): p.lay((np.abs(p.X-x)<.0004)*.45,"8d5a48")
    p.colour *= (1.+.06*N(p.cloud(.1,.002,1.4)))[...,None]
    grime(p,smooth(.05,.0,np.hypot(p.X-.21,p.Y))*.5,.5)
    p.height += .0004*N(p.cloud(.09,.01,2.))
    return p


def mat():
    p = Paint(.70,.44,380,89,"4f3d27",.97)
    a = np.sin(p.Y*2*np.pi/.011+1.2*N(p.cloud(.05,.003)))*np.sin(p.X*2*np.pi/.0085+(np.floor(p.Y/.0055)%2)*np.pi)
    p.height += .0022*a+.0012*N(p.cloud(.012,.003,.6))
    p.colour *= (1.+.35*a+.35*N(p.cloud(.01,.002,.5)))[...,None]
    e = np.minimum(np.minimum(p.X,.70-p.X),np.minimum(p.Y,.44-p.Y))
    p.lay(smooth(.030,.026,e)*smooth(.018,.022,e)*.75,"221b13")
    p.lay(smooth(1.1,.3,np.hypot((p.X-.35)/.25,(p.Y-.2)/.15)+.5*N(p.cloud(.1,.004)))*.55,"3b3124")
    p.lay(speck(p,.02,1.5)*.6,"6b5a40")
    return p


def counter():
    """Counter top of 1970: pale, flecked, with knife marks."""
    p = Paint(.7,.5,520,97,"a79c80",.34)
    for c,s,z in (("7d7159",.05,1.2),("cfc6ab",.05,1.3),("5b5140",.014,1.),("8c6a44",.012,1.)): p.lay(speck(p,s,z)*.75,c)
    p.lay(p.scratch(170,.08,.0005,.3,1.2)*.5,"d2c9b0",.5,None,-.00005)
    p.lay(p.scratch(30,.05,.0006,.9,.8)*.7,"4a3e2b",.6,None,-.0001)
    grime(p,smooth(.6,.9,p.cloud(.2,.003,1.4))*.5,.5)
    p.rough += .20*N(p.cloud(.15,.003,1.2))
    return p


def tag():
    p = Paint(.05,.026,1900,101,"b79f6e",.85)
    x = p.X-.0445
    d = np.hypot(p.X-.006,p.Y-.013)
    p.lay(smooth(.0040,.0036,d),"8b6b3f",.8,None,.0002); p.lay(smooth(.0019,.0016,d),"120d08",.9)
    p.lay(p.brush(lambda pen,at,k:[pen.line([at(.013,y),at(.046,y)],fill=255,width=max(1,int(.0003*k))) for y in (.0075,.013,.0185)])*.35,"5a4a30")
    p.colour *= (1.+.16*N(p.cloud(.02,.0006,1.2)))[...,None]
    grime(p,smooth(.55,.9,p.cloud(.02,.001))*.8,.5)
    p.height += .0002*N(p.cloud(.012,.001,1.2))
    return p


def rubber():
    p = Paint(.15,.12,520,103,"1a1918",.55)
    p.height += .00008*N(p.cloud(.006,.001,.6))
    p.lay(smooth(.5,.85,p.cloud(.04,.0015,1.1))*.5,"3a3732",.75)
    p.lay(speck(p,.01,.8)*.5,"4a463e",.7)
    return p


def pane():
    p = Paint(.45,.55,330,107,"8f958f",.10)
    d = p.cloud(.12,.002,1.2)
    e = np.minimum(np.minimum(p.X,.45-p.X),np.minimum(p.Y,.55-p.Y))
    p.lay(smooth(.05,.0,e+.03*N(p.cloud(.05,.003)))*.6+smooth(.4,1.1,d)*.4,"8a8168",.45)
    p.lay(p.runs([(p.rng.random()*.45,p.rng.uniform(.2,.55),.6) for _ in range(30)],.25,.002)*.4,"a39c86",.4)
    p.height += .0012*N(p.cloud(.3,.05,2.2))
    return p


def towel():
    p = Paint(.24,.30,620,109,"b3aa93",.95)
    w = np.sin(p.X*2*np.pi/.0045)*np.sin(p.Y*2*np.pi/.0045)
    p.height += .0002*w+.0004*N(p.cloud(.02,.002,1.))
    p.colour *= (1.+.07*w+.10*N(p.cloud(.1,.002,1.3)))[...,None]
    for y in (.035,.047,.059,.24): p.lay((np.abs(p.Y-y)<(.004 if y==.047 else .0018))*.8,"4d5a66")
    grime(p,smooth(.45,1.05,p.cloud(.08,.003))*.6,.5,"5a4426")
    return p


def pencil():
    """Along x from the point to the rubber: lead, cut wood, six yellow sides."""
    p = Paint(.18,.012,1500,113,"a8842c",.32)
    k = p.Y/.012*6
    p.colour *= (.92+.10*np.sin(k*2.6)+.05*N(p.cloud(.02,.001,.8)))[...,None]
    e = .021+.0022*np.abs(np.sin(k*np.pi))
    p.lay(p.X<e,"a5814f",.8); p.lay(p.X<.0055,"26262a",.35)
    p.lay((p.X>.160)&(p.X<.173),"8b857a",.3,.75,0.)
    for x in (.1625,.1645,.1685,.1705): p.lay((np.abs(p.X-x)<.0005),"3a362f",.4,.75,-.0002)
    p.lay(p.X>=.173,"8a5d50",.9)
    p.lay(p.scratch(16,.01,.0004,0.,1.)*.7*(p.X>.03),"6b5120",.6)
    return p


ALL = dict(floor=floor,bead=bead,paper=paper,ceiling=lambda: ceiling(False),stain=lambda: ceiling(True),gloss=gloss,table=table,
    wood=wood,enamel=enamel,steel=steel,iron=iron,brass=brass,alu=aluminium,blanket=blanket,china=china,cloth=cloth,badge=badge,
    nameplate=nameplate,calendar=calendar,plastic=plastic,dialring=dialring,radio=radio,legal=legal,mat=mat,counter=counter,
    tag=tag,rubber=rubber,pane=pane,towel=towel,pencil=pencil)
WRAP = {"floor","bead","paper","gloss","wood","enamel","steel","iron","brass","alu","blanket","china","cloth","plastic","counter","rubber","towel"}


def sheet(cache=None):
    """All of it. A patch that has not changed comes from the cache."""
    import hashlib,inspect,pickle
    s = Sheet()
    for name,make in ALL.items():
        src = "".join(inspect.getsource(f) for f in (make,speck,grime,grained,ceiling))
        key = hashlib.sha1(src.encode()).hexdigest()[:12]
        f = None if cache is None else cache/(name+"_"+key+".pkl")
        if f is not None and f.exists(): entry,metres = pickle.loads(f.read_bytes())
        else:
            s.place(name,make(),1.,name in WRAP)
            entry,metres = s.patches.pop(),s.metres[name]
            if f is not None:
                cache.mkdir(parents=True,exist_ok=True)
                for old in cache.glob(name+"_*.pkl"):
                    if len(old.stem)==len(name)+13: old.unlink()
                f.write_bytes(pickle.dumps((entry,metres)))
        s.patches.append(entry); s.metres[name] = metres
    s.pack()
    return s
