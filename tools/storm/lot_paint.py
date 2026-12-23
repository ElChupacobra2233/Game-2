"""What the things in the lot are made of, and what ten winters did to it.

Every function paints one patch of the sheet in metres. Colours are what the
stuff looks like dry in daylight. The rain is added in game/storm/night_lot.
"""
import numpy as np
from scipy import ndimage
from lot_kit import Paint,Sheet,mix,smooth,tint

FOOT = .3048
PLATE = (.373,1.233)		# The gauge, and how far its foot stands above the ground.
PLATE_FOOT = .0125


def rust(p,mask,deep=1.):
    """Scale, brown to orange, with a rough face."""
    n = p.cloud(.03,.002)
    m = p.cloud(.008,.001)
    c = mix(tint("2c1a11"),tint("6a3719"),smooth(.35,.75,n)[...,None])
    c = mix(c,tint("86512a"),(smooth(.62,.85,m)*.6)[...,None])
    p.lay(mask,c,.86,0.)
    p.height -= np.clip(mask,0.,1.)*(.0002+.0006*m)*deep


def blotches(p,spots,ragged=.35,size=.014):
    """Share of the way into the nearest of some spots of x, y and radius.
    It is 1 in the middle of one and falls to 0 at its ragged edge."""
    n = p.cloud(size,.0012)-.5
    m = p.cloud(size*.3,.0006)-.5
    best = np.full((p.h,p.w),-9.)
    for x,y,r in spots:
        i = slice(*np.searchsorted(p.x,(x-4.*r,x+4.*r)))
        j = slice(p.h-np.searchsorted(p.y[::-1],y+4.*r),p.h-np.searchsorted(p.y[::-1],y-4.*r))
        best[j,i] = np.maximum(best[j,i],1.-np.hypot(p.X[j,i]-x,p.Y[j,i]-y)/r)
    return best+(n*1.5+m*.8)*ragged*2.


def drips(p,places,colour,long,cover=.6,wide=.003,rough=None):
    p.lay(p.runs(places,long,wide)*cover,colour,rough)


def gauge(sheet):
    """Porcelain enamel on sheet steel, printed in feet. The figures stand on
    the foot marks, and the test of the flood counts on that."""
    p = Paint(*PLATE,720,7101,"17191a",.24)
    half = PLATE[0]*.5
    def box(x,y,w,h,soft=0.):
        y = y-PLATE_FOOT
        return p.brush(lambda pen,to,k: pen.rectangle([to(x+half-w*.5,y+h*.5),to(x+half+w*.5,y-h*.5)],fill=255),soft)
    # Thirty winters of road salt have taken the gloss, and most of the beads.
    # Whatever dirt there is on it has come down with the rain, so it lies in runs.
    cream,black,brick,gold = "958f79","141516","64301f","74592c"
    down = p.cloud(.30,.0030,1.35,(.22,3.6))
    aged = p.cloud(.55,.012,1.7,(.62,1.9))
    aged = mix(tint(cream),tint("5f553e"),(smooth(.28,.92,.62*aged+.38*down)*.85)[...,None])
    p.lay(box(0.,.548,.351,1.016),aged,.30,.35,.00012)
    p.lay(box(0.,1.151,.351,.158),gold,.30,.35,.00012)
    ink = np.zeros((p.h,p.w))
    for i in range(1,8):
        major = i%2==0
        y = FOOT*i*.5
        tone = brick if major else black
        p.lay(box(-.143,y-.25*FOOT,.065,.5*FOOT),tone,.22,0.,.00008)
        p.lay(box(-.147,y-.25*FOOT,.057,.026),aged,.30,.35)
        p.lay(box(.151,y-.25*FOOT,.041,.5*FOOT),tone,.22,0.,.00008)
        ink = np.maximum(ink,box(-.126 if major else -.136,y-.011,.102 if major else .079,.022))
        ink = np.maximum(ink,box(.144,y-.011,.061,.022))
        # Tenths of a foot, between the blocks and the figure.
        for k in range(1,5):
            if y-.1*FOOT*k>.06: ink = np.maximum(ink,box(-.099,y-.1*FOOT*k,.018,.0045)*.92)
        if major: ink = np.maximum(ink,p.text(str(i//2),half+.023,y-PLATE_FOOT,.168,"BarlowCondensed-ExtraBold.ttf",.120 if i>2 else .074))
    for letter,x,w in (("F",-.069,.094),("T",.066,.100)):
        ink = np.maximum(ink,p.text(letter,half+x,1.150-PLATE_FOOT,.120,"BarlowCondensed-ExtraBold.ttf",w))
    ink = np.maximum(ink,p.text("BELLWETHER CO. ROADS",half+.030,.0905-PLATE_FOOT,.0085,"Barlow-SemiBold.ttf")*.85)
    p.lay(ink,black,.22,0.,.00008)
    # A gun club with nothing to do, a plough, and six bolts drawn up too hard.
    bolts = [(half+.152*s,y-PLATE_FOOT,.021) for y in (.065,.684,1.15) for s in (-1.,1.)]
    shots = [(.244,.873,.0085),(.257,.902,.007),(.118,.395,.0075)]
    edge = []
    for _ in range(26):
        s = p.rng.random()
        at = p.rng.random()
        x,y = ((0. if s<.35 else p.wide),at*p.tall) if s<.75 else (at*p.wide,0. if s<.92 else p.tall)
        edge.append((x,y,p.rng.uniform(.004,.013)))
    edge += [(p.wide,.0,.045),(0.,p.tall*.31,.020),(p.wide,p.tall*.77,.019),(.006,p.tall,.024)]
    chip = blotches(p,bolts+shots+edge,.24)
    for x,y,_ in shots:
        def star(pen,to,k):
            for a in p.rng.random(9)*6.283:
                l = p.rng.uniform(.006,.026)
                pen.line([to(x,y),to(x+np.cos(a)*l*.5,y+np.sin(a)*l*.5+.0006),to(x+np.cos(a+.12)*l,y+np.sin(a+.12)*l)],fill=200,width=1)
        p.lay(p.brush(star),"3b3a36",.5)
    halo = np.clip(chip+.62,0.,1.)
    p.lay(halo**2*.34*(1.-ink),"7a4b26",.4)
    p.lay(smooth(-.12,.02,chip),"a9a188",.5,0.)
    p.lay(smooth(.0,.10,chip),"141517",.45,0.,-.00035)
    rust(p,smooth(.17,.34,chip))
    drips(p,[(x+p.rng.normal()*.007,y-r*.5,p.rng.uniform(.5,1.)) for x,y,r in bolts+shots+edge[-4:] for _ in range(7)],"4d2c17",.34,.72,.0050)
    p.lay(sum(np.exp(-((p.X-x)/(.012+.05*np.maximum(y-p.Y,0.)))**2)*np.exp(-np.maximum(y-p.Y,0.)/.16)*(p.Y<y) for x,y,_ in bolts)*(.25+.75*down)*.62,"5a3a20",.45)
    drips(p,[(p.rng.random()*p.wide,p.tall*p.rng.uniform(.3,1.),p.rng.uniform(.2,.6)) for _ in range(90)],"3f382a",.42,.46,.0026)
    # Out of the seam under the cap and along both rims, where a cloth never went.
    rims = np.minimum(p.X,p.wide-p.X)
    p.lay(np.exp(-rims/.016)*(.35+.65*down)*.55,"2f2a1e",.5)
    p.lay(np.exp(-(p.tall-p.Y)/.050)*(.30+.70*down)*.60,"2f2a1e",.5)
    # The last high water stood just over two feet, and dried in steps.
    wave = (p.cloud(.12,stretch=(1.,4.))-.5)*.016
    y = p.Y+PLATE_FOOT+wave
    mud = np.zeros_like(y)
    for line,s in ((.728,1.),(.707,.55),(.676,.8),(.622,.45)):
        mud += s*np.exp(-((y-line)/.0032)**2)
        mud += s*.22*smooth(line-.05,line,y)*(y<line)
    p.lay(np.clip(mud,0.,1.)*(.35+.65*p.cloud(.03,.002))*.62,"4d4230",.8)
    # Below that the brown water has left its silt, thicker towards the foot,
    # and the rain has washed it down in runs. The 1 still shows through it.
    low = (1.-smooth(.30,.735,y))*(.45+.55*p.cloud(.20,.002,1.1,(.18,3.)))
    p.lay(low*.40,"3d3525",.36)
    runs = smooth(.34,.74,p.cloud(.05,.002,1.1,(.40,2.6))*.75+.40*(1.-smooth(.16,.62,y)))
    p.lay((1.-smooth(.30,.69,y+.10*(p.cloud(.09)-.5)))*runs*.36*(1.-.6*ink),"352d1f",.36,.12)
    p.lay((1.-smooth(.02,.27,y))*smooth(.35,.7,p.cloud(.04,.002))*.6,"2b2d1b",.55)
    p.lay(p.scratch(60,.10,.0005,0.,1.2,(60,190))*.5,"5b574c",.5)
    p.height += (p.cloud(.45,.05,2.)-.5)*.0011+(p.cloud(.03,.008,1.4)-.5)*.00008
    sheet.place("gauge",p,1.)


def drum(sheet):
    """Two barrels unrolled side by side: rotomoulded polyethylene, three pale
    bands of sheeting with orange between them, from the flange to the lid."""
    WIDE,FOOT_,TALL = 3.9,.17,.80
    p = Paint(WIDE,TALL,512,3319,"9d5a3c",.62)
    y = p.Y+FOOT_
    pale = mix(tint("9c6647"),tint("b39c84"),(p.cloud(.5)*.75)[...,None])
    p.colour = pale*(.82+.36*p.cloud(.06,.004,1.2))[...,None]
    p.height += (p.cloud(.007,.0016,1.)-.5)*.00016			# Orange peel from the mould.
    beads = p.cloud(.004,.0016,.8)
    cells = np.minimum(1.,np.abs(np.sin(p.X*390.)*np.sin(p.X*195.+p.Y*338.)*np.sin(p.X*195.-p.Y*338.))*3.)
    for low,high,orange in ((.283,.382,False),(.516,.642,False),(.757,.876,False),(.402,.500,True),(.662,.750,True)):
        # Strips of film, cut a little off true, lapped, bitten at the edges.
        slip = .0022*np.sin(p.X*3.223+low*40.)+.0016*(p.cloud(.4,stretch=(1.,40.))-.5)
        inside = np.minimum(y-low+slip,high-y-slip)
        for turn in (.0,1.95):
            lap = np.abs(p.X-turn-.41-.63*((low*7.3)%1.))
            inside = np.where(lap<.0012,-.01,inside)
        torn = []
        for _ in range(9 if orange else 13):
            torn.append((p.rng.random()*WIDE,p.rng.choice([low,high])+p.rng.normal()*.004-FOOT_,p.rng.uniform(.006,.034)))
        for _ in range(5): torn.append((p.rng.random()*WIDE,p.rng.uniform(low,high)-FOOT_,p.rng.uniform(.004,.012)))
        bite = blotches(p,torn,.30,.03)
        inside = np.where(bite>0.,np.minimum(inside,-bite*.05),inside)
        on = smooth(-.0008,.0012,inside)
        peel = on*smooth(.0065,.0,inside)
        glue = smooth(-.02,-.001,inside)*(1.-on)*smooth(-.35,.05,bite)
        p.lay(glue*.55,"6f6455",.8)
        base = tint("94694c") if orange else tint("b3b0a2")
        c = base*(.86+.20*beads)[...,None]
        p.lay(on,c,.34,.18 if orange else .46)
        p.height += on*.00022+peel*.0005*(p.cloud(.05)>.45)+on*(cells-.5)*.00004
        # Where it has rubbed along a bumper the glass is gone.
        rub = np.clip(p.scratch(120,.22,.0016,0.,.16),0.,1.)
        p.lay(on*rub*.8,"77746a",.6,.0)
        thin = smooth(.40,.95,.6*p.cloud(.07,.0016,.9,(1.8,.7))+.4*p.cloud(.4))
        p.lay(on*thin*.62,"85806f" if not orange else "6e4c3a",.55,.16 if not orange else .06)
        p.lay(on*(.20+.55*smooth(.30,.85,p.cloud(.5,.01,1.5))),"6a6455",.5,.18 if not orange else .08)
        grime = on*smooth(.010,.0,np.abs(y-low-.004))*.5
        p.lay(grime,"3d362a",.7,.2)
    # Moulding seams, and the stencil that asks for it back.
    for x in (.06,1.035,2.01,2.985):
        p.height += np.exp(-((p.X-x)/.0014)**2)*.0008
        p.lay(np.exp(-((p.X-x)/.002)**2)*.4,"6d4229",.6)
    for x in (.62,2.71):
        t = p.text("BELLWETHER CO.",x,.4515-FOOT_,.030,"BarlowCondensed-ExtraBold.ttf")
        p.lay(t*smooth(.16,.40,p.cloud(.02,.002))*.88,"1e1c1a",.6,0.)
        t = p.text("ROADS 14" if x<1. else "ROADS 09",x,.7060-FOOT_,.030,"BarlowCondensed-ExtraBold.ttf")
        p.lay(t*smooth(.18,.42,p.cloud(.02,.002))*.88,"1e1c1a",.6,0.)
    # Tyres, bumpers and the back of a truck.
    for _ in range(26):
        x,h = p.rng.random()*WIDE,p.rng.uniform(.03,.72)
        l,w = p.rng.uniform(.05,.34),p.rng.uniform(.004,.024)
        band = np.exp(-(((p.Y-h-(p.X-x)*p.rng.normal()*.10)/w)**4))*smooth(l,.0,np.abs(((p.X-x+WIDE*.5)%WIDE)-WIDE*.5))
        p.lay(band*smooth(.36,.70,p.cloud(.035,.0016,1.,(2.4,.30)))*p.rng.uniform(.4,.95),"1d1b19",.7,.0)
    p.lay(p.scratch(420,.11,.0007,0.,.55,(60,220))*.5,"c9a48c",.6)
    p.lay(p.scratch(120,.05,.0012,1.2,.5,(60,200))*.5,"4c2c1d",.7)
    # Road film: heavy at the foot, combed downward, thick in the grooves.
    foot = 1.-smooth(.17,.72,y+(p.cloud(.3)-.5)*.3)
    p.lay(np.clip(foot*.62*(.35+p.cloud(.08,.003)),0.,.85),"4a4132",.75,.10)
    drips(p,[(p.rng.random()*WIDE,p.rng.uniform(.2,.78),p.rng.uniform(.2,.9)) for _ in range(330)],"3b3428",.34,.42,.0036,.7)
    # It stood in the ditch last spring as well.
    wave = (p.cloud(.7,stretch=(1.,40.))-.5)*.030
    for line,s in ((.468,.8),(.447,.5),(.405,.6)):
        p.lay(np.exp(-((y+wave-line)/.004)**2)*s*(.3+.7*p.cloud(.04,.003)),"57492f",.8,.1)
    p.lay((1.-smooth(.18,.40,y+wave))*smooth(.30,.62,p.cloud(.06,.003))*.55,"2c3020",.6,.05)
    p.film *= .82+.18*beads
    sheet.place("drum",p,1.)


def poly(sheet):
    """The same plastic without anything stuck to it."""
    p = Paint(.56,.42,440,3320,"9d5a3c",.6)
    p.colour = mix(tint("9c6647"),tint("b39c84"),(p.cloud(.2)*.8)[...,None])*(.75+.5*p.cloud(.03,.002,1.2))[...,None]
    p.height += (p.cloud(.007,.0018,1.)-.5)*.0002
    p.lay(p.scratch(120,.1,.0009,0.,2.,(60,220))*.5,"c9a48c",.6)
    p.lay(p.scratch(60,.1,.002,0.,2.,(60,220))*.6,"231d19",.7)
    p.lay(smooth(.30,.95,p.cloud(.09,.0016,1.))*.9,"40382b",.8)
    p.lay(smooth(.45,.9,p.cloud(.02,.0016,1.))*.5,"2c3020",.7)
    sheet.place("poly",p,1.,True)


def boards(sheet):
    """Five boards of a fruit crate, sawn, nailed, thrown and left out."""
    WIDE,EACH,N = .80,.098,5
    p = Paint(WIDE,EACH*N,620,9203,"8c7355",.8)
    row = np.minimum((p.Y/EACH).astype(int),N-1)
    y = p.Y-row*EACH
    warp = (p.cloud(.5,stretch=(1.,.4))-.5)*.05
    tone = np.array([.92,1.06,.80,1.0,.86])[row]
    ring = np.zeros_like(y)
    for i in range(N):
        off,tilt = p.rng.uniform(-3.,3.),p.rng.normal()*.012
        knots = [(p.rng.uniform(.08,.72),p.rng.uniform(.02,.08),p.rng.uniform(.006,.012)) for _ in range(3)]
        v = y+warp*.35+tilt*(p.X-.4)*8.*EACH
        for kx,ky,kr in knots:
            d = np.hypot((p.X-kx)*.42,y-ky)
            v = v+np.sign(y-ky)*kr*np.exp(-(d/(kr*2.4))**2)*.9
        r = np.sin(v*640.+off+3.*np.sin(v*95.+off))*.5+.5
        for kx,ky,kr in knots:
            d = np.hypot((p.X-kx)*.75,y-ky)/kr
            r = np.where(d<1.,.35*np.sin(d*17.)*.5+.1,r)
        ring = np.where(row==i,r,ring)
    fibre = p.cloud(.03,.0009,.9,(2.6,.06))
    c = mix(tint("7f6a52"),tint("c4b193"),(.25+.55*ring+.35*(fibre-.5))[...,None].clip(0.,1.))
    grey = smooth(.25,.80,p.cloud(.22,.002,1.2,(1.6,.5)))
    c = mix(c,tint("aaa598")*(.72+.5*fibre)[...,None],(grey*.72)[...,None])
    p.colour = c*tone[...,None]
    p.height += (ring-.5)*.00022+(fibre-.5)*.0011
    saw = np.sin(p.X*620.+2.*np.sin(p.X*9.))*.5+.5
    p.height += saw*.00010*smooth(.4,.7,p.cloud(.3))
    # Checks that open from the ends.
    split = smooth(.80,.90,p.cloud(.05,.0008,.9,(3.,.035)))*smooth(.30,.0,np.minimum(p.X,WIDE-p.X))
    p.lay(split,"15110c",.9,None,-.0012)
    # The packer's stencil, on the second and third board as they are nailed up.
    mark = np.maximum(p.text("BELLWETHER",.40,EACH*2.5,.056,"BarlowCondensed-ExtraBold.ttf"),
        p.text("ORCHARDS   U.S. FANCY",.40,EACH*1.5,.040,"BarlowCondensed-ExtraBold.ttf"))
    worn = smooth(.22,.50,p.cloud(.03,.0015,1.,(1.6,.4))+.10*ring)
    p.lay(mark*worn*.86,"241713",.75)
    nails = [(x+p.rng.normal()*.003,EACH*(i+f)+p.rng.normal()*.002,.0021) for i in range(N) for x in (.020,WIDE-.020) for f in (.25,.72)]
    for x,y0,r in nails:
        d = np.hypot(p.X-x,p.Y-y0)
        p.lay(np.exp(-(d/.010)**2)*.75,"2a1a12",.8)
        p.lay(smooth(r*1.15,r*.8,d),"3c2517",.7,None,-.0004)
    drips(p,[(x,y0,p.rng.uniform(.6,1.)) for x,y0,_ in nails for _ in range(2)],"2f1c12",.05,.6,.003)
    p.lay(smooth(.45,.8,p.cloud(.12,.004))*.38,"3a3022",.8)
    p.lay(smooth(.62,.86,p.cloud(.03,.002))*.35,"3f472c",.8)
    # A gap of shadow between one board and the next.
    p.shade(smooth(.0028,.0,np.minimum(y,EACH-y)),.35)
    sheet.place("boards",p,1.)


def plank(sheet):
    """Plain sawn timber for posts, legs and cross arms. The grain runs along."""
    p = Paint(1.3,.42,440,9204,"6d5b45",.85)
    fibre = p.cloud(.05,.0012,.9,(2.4,.04))
    ring = np.sin((p.Y+(p.cloud(.6,stretch=(1.,.5))-.5)*.05)*430.)*.5+.5
    c = mix(tint("463728"),tint("80705a"),(.2+.4*ring+.7*(fibre-.5)).clip(0.,1.)[...,None])
    p.colour = mix(c,tint("6f6b62")*(.6+.7*fibre)[...,None],(.60*p.cloud(.3,.01))[...,None])
    p.height += (fibre-.5)*.0016+(ring-.5)*.0003
    crack = smooth(.80,.88,p.cloud(.07,.0008,.9,(2.8,.03)))
    p.lay(crack,"0f0d0a",.9,None,-.002)
    p.lay(smooth(.35,.9,p.cloud(.16,.002,1.1,(1.6,.6)))*.6,"262019",.85)
    p.lay(smooth(.62,.86,p.cloud(.03,.002))*.4,"3a4029",.85)
    sheet.place("plank",p,1.,True)


def cedar(sheet):
    """Creosoted pole: long checks, gaff marks, a skin that has gone grey."""
    p = Paint(1.6,.62,330,9205,"4b4036",.85)
    fibre = p.cloud(.07,.0018,.9,(2.2,.035))
    p.colour = mix(tint("2b2521"),tint("6a6157"),(.35+.9*(fibre-.5)+.5*(p.cloud(.5)-.5)).clip(0.,1.)[...,None])
    p.height += (fibre-.5)*.0028
    crack = smooth(.775,.86,p.cloud(.12,.0018,.9,(2.6,.022)))
    p.lay(crack,"0a0908",.95,None,-.006)
    gaff = p.brush(lambda pen,to,k: [pen.line([to(x,y),to(x+.022,y+.004)],fill=230,width=4)
        for x,y in zip(p.rng.random(90)*1.6,p.rng.random(90)*.62)])
    p.lay(gaff*.7,"8a7a64",.9,None,-.0015)
    sheet.place("cedar",p,1.,True)


def bark(sheet):
    """Apple bark, from branches the storm has thrown in the water."""
    p = Paint(.9,.30,520,9206,"4a3d33",.9)
    d,e,_ = p.cells(.016)
    ridge = smooth(.0,.007,(e-d)+(p.cloud(.02,.002)-.5)*.004)
    fibre = p.cloud(.02,.0012,.9,(.5,1.4))
    p.colour = mix(tint("2a211a"),tint("63554a"),(ridge*.65+(fibre-.5)*.6).clip(0.,1.)[...,None])
    p.height += ridge*.0022+(fibre-.5)*.0012
    moss = smooth(.50,.72,p.cloud(.09,.002,1.2))
    p.lay(moss*.75,mix(tint("5d6248"),tint("8b8f7c"),p.cloud(.01,.001,1.)[...,None]),.95,None,.0006)
    sheet.place("bark",p,1.,True)


def zinc(sheet):
    """Hot dip galvanizing: dulled spangle, white rust, brown at the scratches."""
    p = Paint(1.2,.5,380,4401,"7c8284",.48)
    _,_,i = p.cells(.013)
    grain = p.rng.random(4000)[i%4000]
    p.colour = tint("7f8587")*(.72+.42*grain+.25*(p.cloud(.25,.004)-.5))[...,None]
    p.rough = .38+.22*grain
    p.lay(smooth(.40,.95,p.cloud(.12,.0016,1.))*.7,"9b9d97",.72)
    p.lay(smooth(.35,.95,p.cloud(.2,.002,1.1,(1.6,.5)))*.7,"4a4a45",.6)
    p.height += (p.cloud(.010,.002,1.)-.5)*.0003
    p.lay(p.scratch(90,.2,.0008,0.,.6,(60,220))*.6,"54504a",.5)
    pit = smooth(.86,.93,.62*p.cloud(.035,.0016,1.)+.52*p.cloud(.3))
    p.lay(np.clip(ndimage.gaussian_filter(pit,5)*1.6,0.,1.)*.6,"7b5636",.7)
    rust(p,pit,.6)
    sheet.place("zinc",p,1.,True)


def painted(sheet):
    """Grey enamel paint on a lamp head and its post."""
    p = Paint(1.0,.42,400,4402,"545c58",.42)
    p.colour = tint("545c58")*(.80+.35*p.cloud(.3))[...,None]
    p.height += (p.cloud(.008,.002,1.)-.5)*.00016
    chalk = smooth(.25,.95,p.cloud(.18,.002,1.1))
    p.lay(chalk*.6,"828782",.7)
    chip = .60*p.cloud(.04,.0012,1.1)+.45*p.cloud(.3)
    p.lay(smooth(.735,.755,chip),"8b8577",.6)
    rust(p,smooth(.755,.79,chip))
    p.height -= smooth(.735,.76,chip)*.0003
    drips(p,[(p.rng.random(),p.rng.random()*.42,p.rng.uniform(.2,.8)) for _ in range(80)],"55341d",.12,.5,.003)
    p.lay(smooth(.35,.95,p.cloud(.1,.002,1.))*.7,"2c2b27",.75)
    sheet.place("painted",p,1.,True)


def scale(sheet):
    """Iron that nobody painted twice."""
    p = Paint(.5,.25,440,4403,"4a3020",.85)
    rust(p,np.ones((p.h,p.w)))
    p.height += (p.cloud(.012,.0014,1.)-.5)*.0014
    p.lay(smooth(.45,.75,p.cloud(.07,.002))*.7,"1f1b19",.6)
    sheet.place("scale",p,1.,True)


def concrete(sheet):
    p = Paint(1.45,.90,240,4404,"7c776b",.9)
    p.colour = tint("7c776b")*(.62+.40*p.cloud(.5)+.36*p.cloud(.02,.003,1.))[...,None]
    p.height += (p.cloud(.03,.002,1.)-.5)*.0016
    holes = [(p.rng.random()*1.45,p.rng.random()*.9,p.rng.uniform(.002,.007)) for _ in range(150)]
    b = blotches(p,holes,.1)
    p.lay(smooth(.0,.4,b),"2f2c26",.95,None,-.003)
    for x in (.3,1.02): p.height += np.exp(-((p.X-x)/.002)**2)*.002
    drips(p,[(p.rng.random()*1.45,.9,p.rng.uniform(.4,1.)) for _ in range(60)],"2a271f",.7,.6,.010)
    drips(p,[(x,.9,1.) for x in p.rng.random(14)*1.45],"6d4526",.5,.6,.007)
    y = p.Y+(p.cloud(.3)-.5)*.10
    p.lay((1.-smooth(.35,.66,y))*(.35+.65*p.cloud(.05,.003))*.8,"33301f",.85)
    crack = smooth(.80,.86,p.cloud(.3,.002,.8))*smooth(.3,.8,y)
    p.lay(crack*.8,"191713",.95,None,-.002)
    sheet.place("concrete",p,1.,True)


def rubber(sheet):
    p = Paint(.7,.2,360,4405,"26262a",.8)
    p.colour = tint("2a2a2b")*(.5+1.0*p.cloud(.06,.002,1.1))[...,None]
    p.lay(smooth(.5,.8,p.cloud(.1,.003))*.7,"4a4335",.85)
    p.height += (p.cloud(.008,.002,1.)-.5)*.0008
    p.height += .0016*(np.sin(p.Y*330.)>.2)
    sheet.place("rubber",p,1.,True)


def bollard(sheet):
    """Steel pipe, tarred, with film wound round it that the frost has lifted.
    The foot of the patch stands on the asphalt."""
    WIDE,TALL = .484,1.10
    p = Paint(WIDE,TALL,400,4406,"2a2c2a",.55)
    p.colour = tint("2c2e2c")*(.65+.6*p.cloud(.12,.003))[...,None]
    p.height += (p.cloud(.02,.002,1.)-.5)*.0009
    chip = .62*p.cloud(.05,.0014,1.05)+.42*p.cloud(.3)
    rust(p,smooth(.70,.76,chip))
    drips(p,[(p.rng.random()*WIDE,p.rng.random()*TALL,p.rng.uniform(.3,1.)) for _ in range(60)],"5a341c",.24,.6,.003)
    beads = p.cloud(.004,.0016,.8)
    for top in (1.037,.626):
        edge = .003*np.sin(p.X*12.98+top*9.)+.004*(p.cloud(.1)-.5)
        inside = np.minimum(top-p.Y+edge,p.Y-(top-.222)-edge)
        torn = [(p.rng.random()*WIDE,top-p.rng.choice([0.,.222])+p.rng.normal()*.01,p.rng.uniform(.01,.04)) for _ in range(7)]
        inside = np.where(blotches(p,torn,.3,.03)>0.,-.01,inside)
        on = smooth(-.001,.0012,inside)
        p.lay(on,tint("a88a55")*(.8+.35*beads)[...,None],.4,.42,.0003)
        stripe = on*(np.abs((p.Y-top+.111+ (p.X-.24)*.0)/.018)<1.)
        p.lay(stripe,"3a2f24",.5,.0)
        p.lay(on*smooth(.30,.95,p.cloud(.06,.0016,1.))*.9,"5b4d36",.7,.2)
    y = p.Y+(p.cloud(.1)-.5)*.05
    p.lay((1.-smooth(.30,.72,y))*(.4+.6*p.cloud(.04,.002))*.75,"3e3727",.8,.05)
    sheet.place("bollard",p,1.)


def barricade(sheet):
    """Orange and white across a plank, sloping to the side one may pass."""
    WIDE,TALL = 2.53,.28
    p = Paint(WIDE,TALL,380,4407,"b9b7aa",.4)
    beads = p.cloud(.005,.0018,.8)
    p.lay(np.ones((p.h,p.w)),tint("bcbaad")*(.8+.3*beads)[...,None],.36,.46)
    slope = ((p.X+p.Y+.004*np.sin(p.Y*60.))%.36)/.36
    orange = smooth(.0,.006,slope)*smooth(.5,.494,slope)
    p.lay(orange,tint("9b8463")*(.8+.3*beads)[...,None],.36,.12)
    torn = [(p.rng.random()*WIDE,p.rng.choice([0.,TALL]),p.rng.uniform(.01,.05)) for _ in range(22)]
    torn += [(p.rng.random()*WIDE,p.rng.random()*TALL,p.rng.uniform(.004,.016)) for _ in range(12)]+[(WIDE,.24,.11),(.0,.02,.07)]
    b = blotches(p,torn,.3,.04)
    p.lay(smooth(-.06,.02,b),"8f8874",.7,0.)
    p.lay(smooth(.02,.08,b),tint("5d4f3e")*(.6+.8*p.cloud(.04,.0016,.9,(2.2,.05)))[...,None],.85,0.,-.0006)
    p.lay(p.scratch(160,.3,.0011,0.,.35,(60,230))*.65,"5e5a50",.6,.1)
    for x in (.385,2.145):
        for y in (.09,.19):
            d = np.hypot(p.X-x,p.Y-y)
            p.lay(np.exp(-(d/.02)**2)*.7,"4c2c18",.7,.1)
    drips(p,[(x+p.rng.normal()*.004,y,p.rng.uniform(.5,1.)) for x in (.385,2.145) for y in (.09,.19) for _ in range(4)],"56321a",.16,.7,.004)
    drips(p,[(p.rng.random()*WIDE,TALL,p.rng.uniform(.3,1.)) for _ in range(140)],"3d372c",.25,.45,.004)
    p.lay(smooth(.30,.95,p.cloud(.14,.0018,1.,(1.4,.8)))*.75,"5a5342",.7,.25)
    t = p.text("BELLWETHER CO. ROADS",1.265,.030,.020,"Barlow-SemiBold.ttf")
    p.lay(t*.8*smooth(.15,.38,p.cloud(.02,.002)),"1f1e1b",.5,0.)
    sheet.place("barricade",p,1.)


def enamel(sheet):
    """A shop lamp's shade, green over white. The lower half is the inside."""
    p = Paint(.9,.36,380,4408,"233a30",.16)
    inside = p.Y<.18
    p.colour = np.where(inside[...,None],tint("b7b6a6"),tint("20362d"))*(.85+.25*p.cloud(.2))[...,None]
    chip = blotches(p,[(p.rng.random()*.9,.18+p.rng.normal()*.004,p.rng.uniform(.004,.013)) for _ in range(34)]+
        [(p.rng.random()*.9,p.rng.random()*.36,p.rng.uniform(.003,.008)) for _ in range(12)],.2)
    p.lay(smooth(.0,.10,chip),"111214",.5,None,-.0004)
    rust(p,smooth(.14,.3,chip))
    drips(p,[(p.rng.random()*.9,p.rng.uniform(.18,.36),p.rng.uniform(.3,1.)) for _ in range(40)],"4d2f1c",.12,.5,.003)
    p.lay(smooth(.35,.95,p.cloud(.1,.002,1.))*.6,"35332a",.6)
    sheet.place("enamel",p,1.)


def lens(sheet):
    """A flasher's lens: prisms, a ring that throws light back, a hole where a
    stone went in, and the dead bulb behind it."""
    p = Paint(.22,.22,820,4409,"9a6420",.12)
    r = np.hypot(p.X-.11,p.Y-.11)
    a = np.arctan2(p.Y-.11,p.X-.11)
    prism = np.abs(((r/.0072)%1.)-.5)*2.
    p.colour = mix(tint("7d4b10"),tint("e59c2c"),(.14+.80*prism*(.6+.4*p.cloud(.08,.004)))[...,None])
    p.colour *= (.62+.38*smooth(.0,.05,r))[...,None]
    p.height += prism*.0011
    cube = np.maximum(np.abs(((p.X/.0034+p.Y/.0058)%1.)-.5),np.abs(((p.X/.0034-p.Y/.0058)%1.)-.5))*2.
    ring = smooth(.076,.0775,r)*smooth(.105,.1035,r)
    p.lay(ring,tint("d28e2e")*(.7+.5*cube)[...,None],.14,.34)
    p.height += .0014*(np.exp(-((r-.0765)/.0014)**2)+np.exp(-((r-.106)/.002)**2))
    # The hole and the cracks that run out of it.
    q = np.hypot(p.X-.143,p.Y-.082)
    b = np.arctan2(p.Y-.082,p.X-.143)
    star = np.full_like(r,9.)
    for k in range(7):
        t = -2.7+k*.93+p.rng.normal()*.2
        d = np.abs(q*np.sin(b-t)+.0016*np.sin(q*260.+k))+9.*(np.cos(b-t)<0.)+9.*(q>p.rng.uniform(.035,.12))
        star = np.minimum(star,d)
    p.lay(smooth(.0009,.0002,star),"e0c48e",.35,0.,-.0010)
    gone = smooth(.0125,.0115,q*(1.+.22*np.cos(5.*b+1.)+.12*np.cos(9.*b)))
    p.lay(gone,"0b0806",.6,0.,-.003)
    p.lay(smooth(.40,.85,p.cloud(.05,.002))*.40,"3a3022",.6,.10)
    p.lay(smooth(.02,.09,.11-p.Y)*.55*(.4+p.cloud(.03,.002)),"3a3022",.7,.08)
    sheet.place("lens",p,1.)


def case(sheet):
    """Yellow plastic that has gone chalky, and what the county wrote on it."""
    p = Paint(.19,.16,560,4411,"9c7a2c",.42)
    p.colour = tint("a5802f")*(.80+.35*p.cloud(.1,.003))[...,None]
    p.height += (p.cloud(.004,.0012,1.)-.5)*.00012
    p.lay(smooth(.30,.85,p.cloud(.09,.002,1.2))*.7,"b8a877",.7)
    p.lay(p.text("6 VOLT",.060,.112,.013,"BarlowCondensed-ExtraBold.ttf")*.8,"2a2419",.6)
    p.lay(p.text("CO. ROADS",.095,.060,.020,"BarlowCondensed-ExtraBold.ttf")*smooth(.2,.4,p.cloud(.02,.0015))*.85,"1c1812",.6)
    p.lay(p.scratch(50,.06,.0006,0.,.7)*.7,"d0c194",.6)
    p.lay(smooth(.45,.8,p.cloud(.05,.002))*.55,"3a3121",.75)
    p.lay(smooth(.07,.0,p.Y)*.6*(.4+p.cloud(.03,.002)),"2f281b",.8)
    drips(p,[(p.rng.random()*.19,p.rng.uniform(.05,.16),p.rng.uniform(.3,1.)) for _ in range(26)],"3f3523",.08,.5,.002)
    sheet.place("case",p,1.)


def glaze(sheet):
    p = Paint(.3,.18,360,4410,"33201a",.12)
    p.colour = tint("3a241b")*(.7+.6*p.cloud(.08,.004))[...,None]
    p.lay(smooth(.55,.85,p.cloud(.06,.003))*.5,"4a4640",.5)
    sheet.place("glaze",p,1.,True)


def fruit(sheet):
    """Apples that came down in October. Red gone brown, and soft on one side."""
    p = Paint(.30,.10,560,5501,"4a1d15",.30)
    streak = p.cloud(.03,.0014,1.,(2.4,.35))
    p.colour = mix(tint("2f120d"),tint("6b2a1b"),streak[...,None])
    p.lay(smooth(.45,.8,p.cloud(.09))*.55,"6e5a2a",.3)
    spots = p.brush(lambda pen,to,k: [pen.ellipse([to(x-.0006,y+.0006),to(x+.0006,y-.0006)],fill=200)
        for x,y in zip(p.rng.random(420)*.3,p.rng.random(420)*.1)])
    p.lay(spots*.5,"a58c5e",.4)
    soft = blotches(p,[(p.rng.random()*.3,p.rng.uniform(.02,.08),p.rng.uniform(.012,.034)) for _ in range(6)],.12)
    p.lay(smooth(.0,.12,soft)*.92,"23150d",.45)
    p.height -= smooth(.0,.3,soft)*.0012
    p.height += (p.cloud(.012,.002,1.1)-.5)*smooth(-.2,.3,soft)*.0012
    end = np.minimum(p.Y,.10-p.Y)
    p.lay(smooth(.014,.002,end)*.8,"2c1d10",.8)
    sheet.place("fruit",p,1.,True)


def leaves(sheet):
    """Four apple leaves side by side, tip to the right."""
    L,W = .13,.075
    for k,(dark,light) in enumerate((("3b2413","7a5227"),("2c1c12","5c3d22"),("4a3a1c","8d6f34"),("33281a","66543a"))):
        p = Paint(L,W,560,5600+k,dark,.36)
        x,y = p.X/L,(p.Y-W*.5)
        vein = np.exp(-(y/.0008)**2)
        side = np.zeros_like(x)
        for i in range(8):
            root = .08+.105*i
            for s in (-1.,1.):
                bend = root*L+np.abs(y)*(.95+.25*np.abs(y)/W*2.)
                side = np.maximum(side,np.exp(-((p.X-bend)/.0006)**2)*(y*s>0.))
        n = p.cloud(.03,.001,1.2)
        p.colour = mix(tint(dark),tint(light),(.15+.75*n)[...,None])
        p.lay(np.maximum(vein,side*.7)*.85,mix(tint(light),tint("b39a6c"),.6),.45,None,-.0004)
        p.height += -(side*.0003+vein*.0005)+(p.cloud(.008,.001,1.1)-.5)*.0007
        rim = np.minimum(np.minimum(x,1.-x)*L,W*.5-np.abs(y))
        p.lay(smooth(.014,.0,rim)*.7,"1b120c",.4)
        spot = blotches(p,[(p.rng.random()*L,p.rng.random()*W,p.rng.uniform(.0015,.005)) for _ in range(9)],.15,.01)
        p.lay(smooth(.0,.15,spot)*.75,"140e0a",.5)
        sheet.place("leaf%d"%k,p,1.)


def paper(sheet):
    """A packer's label, printed in three colours, mostly washed off."""
    p = Paint(.20,.14,700,5701,"b5a988",.75)
    p.colour = tint("b5a988")*(.75+.4*p.cloud(.08,.003))[...,None]
    def field(pen,to,k): pen.rectangle([to(.012,.128),to(.188,.012)],fill=255)
    p.lay(p.brush(field)*.85,"34463c",.7)
    def apple(pen,to,k):
        pen.ellipse([to(.022,.098),to(.082,.036)],fill=255)
        pen.ellipse([to(.040,.099),to(.096,.037)],fill=255)
    p.lay(p.brush(apple)*.9,"7d3a28",.7)
    p.lay(p.text("BELLWETHER",.133,.098,.018,"BarlowCondensed-ExtraBold.ttf")*.9,"c8bb94",.7)
    p.lay(p.text("BRAND",.140,.068,.011,"Barlow-SemiBold.ttf")*.9,"c8bb94",.7)
    p.lay(p.text("40 LBS. NET",.140,.034,.009,"Barlow-SemiBold.ttf")*.9,"c8bb94",.7)
    gone = p.cloud(.05,.0016,1.2)+.35*smooth(.10,.20,p.X)
    p.lay(smooth(.60,.66,gone),"8f7f60",.85)
    p.lay(smooth(.72,.78,gone),"6b5842",.85)
    p.height += (p.cloud(.03,.003,1.1,(1.,.5))-.5)*.0016
    sheet.place("paper",p,1.)


def weed(sheet):
    """Dead grass and slime, as strands along the patch."""
    p = Paint(.4,.08,420,5801,"3a3820",.55)
    f = p.cloud(.02,.001,.9,(1.8,.05))
    p.colour = mix(tint("17160c"),tint("5c5433"),f[...,None])
    p.height += (f-.5)*.0018
    sheet.place("weed",p,1.,True)


ALL = (drum,gauge,barricade,boards,concrete,bollard,plank,cedar,zinc,painted,poly,enamel,lens,bark,fruit,scale,rubber,paper,glaze,weed,leaves,case)


def sheet():
    s = Sheet()
    for paint in ALL: paint(s)
    s.pack()
    return s


if __name__=="__main__":
    sheet().save("lot")
