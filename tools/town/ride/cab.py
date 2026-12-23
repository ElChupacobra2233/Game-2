"""Builds the inside of the county's radio truck, seen from behind its wheel.

The truck of the lot (tools/storm/car_truck.py): two seats, glass all round, dead
sets on racks behind, 87,000 miles. Local to
the truck as game/town/ride/cab.gd has it: it looks along -z, +x is the
passenger's side, y is metres over the road, the driver's eye is EYE.

	python tools/town/ride/cab.py [draft]

Needs numpy, scipy, Pillow and embreex. The clay, the sheets and the baking
come from the body shop in tools/storm.
"""
import sys
from pathlib import Path
import numpy as np
sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/"tools"/"storm"))
from scipy import ndimage
import lot_kit
from lot_kit import Paint,Sheet,mix,smooth,tint,unit
from car_shop import Shadow,Works,bar,box,either,ends_normals,fold_normals,hyp,pen_fill,pen_line,ship,skin,stock

OUT = ROOT/"game"/"town"/"ride"/"cab"
FINE = .5 if "draft" in sys.argv else 1.
EYE = np.array([-.40,1.56,.12])
WHEEL,TILT,RIM = np.array([-.40,1.150,-.300]),.62,.196
GLASS = ((1.283,-.930),(1.905,-.395))		# Foot and head of the windshield: y, z.
CLUSTER = (-.655,-.145,1.092,1.252,-.572)	# x, x, y, y, z
CLOCK = (.055,1.196,-.549)
LAMPS = [((-.40,1.175,-.500),.10),((.10,1.13,-.470),.05),((-.35,.75,-9.),2.2),((.0,1.885,.16),.04)]


# Patches. --------------------------------------------------------------------

def vinyl(p,deep=.00022):
    """Pressed leather: cells with soft edges."""
    a,b,_ = p.cells(.0042)
    p.height = p.height+np.clip((b-a)/.0016,0.,1.)*deep
    p.rough = p.rough+.05*(p.cloud(.03)-.5)

def dust(p,much=.35,colour="8d8472"):
    # A thin even film, thicker here and there, and grains in it.
    m = ndimage.gaussian_filter(p.cloud(.30,.05),.02*p.density,mode="wrap")
    p.lay(much*(.10+.22*smooth(.35,.75,m)+.16*smooth(.62,.95,p.cloud(.010,.0016,.9))),colour,.85)

def worn(p,mask,colour,rough):
    p.lay(mask*smooth(.25,.7,p.cloud(.05)),colour,rough)

def sheets():
    s = Sheet()
    # The top of the dash: sun has bleached and split it over the years.
    p = Paint(1.66,.44,480,1,"17201f",.62); vinyl(p); dust(p,.55)
    split = pen_line(p,[(.93,.03),(.95,.10),(.935,.17),(.97,.25),(.965,.31)],.0022)+pen_line(p,[(.965,.31),(1.02,.35)],.0014)
    p.lay(split,"8a7044",.95,None,-.0016)
    p.lay(ndimage.gaussian_filter(split,3.)*1.5*(1.-split),"2c3431",.7,None,.0010)
    s.place("top",p)
    p = Paint(1.66,.52,480,2,"1b2423",.55); vinyl(p); dust(p,.25)
    s.place("face",p)
    # Hard black plastic round the instruments.
    p = Paint(.60,.24,700,3,"0c0f0f",.38); p.height += (p.cloud(.004,.0012,.6)-.5)*.00012; dust(p,.22)
    p.lay(p.scratch(60,.03,.0006)*.35,"3a3d3b",.6)
    s.place("bezel",p)
    dials(s); clock(s); sets(s); door(s); seat(s); lining(s); steel(s); hood(s); paper(s)
    for name,colour,rough,seed in (("plastic","101413",.42,20),("rubber","0b0d0c",.78,21),("iron","20262a",.50,22),("cloth","2b2d2c",.95,23)):
        p = Paint(.26,.26,560,seed,colour,rough)
        p.height += (p.cloud(.006,.0014,.7)-.5)*(.0006 if name=="cloth" else .00016)
        dust(p,.20); p.lay(p.scratch(26,.05,.0006)*.4,"4b4d48",.6)
        s.place(name,p)
    p = Paint(.26,.20,560,24,"b9bbb4",.16); p.lay(smooth(.55,.85,p.cloud(.05)),"6b6257",.45); p.film[:] = 1.
    s.place("chrome",p)
    p = Paint(.12,.06,300,25,"e08a2a",.3); s.place("amber",p)
    p = Paint(.05,.05,300,26,"f0a040",.4); p.film[:] = .5; s.place("lit",p)		# Film .5 is what shines by itself.
    # Gray wool, coarse, with the county's stripe.
    p = Paint(.60,.60,620,27,"5d605f",.97)
    weave = np.sin(p.X*2.*np.pi/.0030+3.*p.cloud(.04))*np.sin(p.Y*2.*np.pi/.0034)
    p.height += weave*.00024+(p.cloud(.010,.0016,.8)-.5)*.0011
    p.shade(p.cloud(.20),.80); p.lay(p.scratch(900,.012,.0005,0.,3.)*.35,"8b8e8b",.97)
    s.place("wool",p)
    s.pack()
    return s

def glow(p,mask,colour,much=.5):
    """Printing that the lamps behind the dial shine through."""
    p.lay(mask,colour,.5)
    p.film = np.maximum(p.film,mask*much)

def dials(s):
    p = Paint(.51,.16,1900,4,"070908",.50)
    PRINT,RED = "d9e8cf","b8622c"
    def arc(cx,cy,r,a,b,wide,n=60): return pen_line(p,[(cx+r*np.sin(t),cy+r*np.cos(t)) for t in np.linspace(a,b,n)],wide)
    def tick(cx,cy,r0,r1,t,wide): return pen_line(p,[(cx+r0*np.sin(t),cy+r0*np.cos(t)),(cx+r1*np.sin(t),cy+r1*np.cos(t))],wide)
    cx,cy = .255,.062
    span = lambda v: mix(-1.42,1.42,v/85.)
    m = arc(cx,cy,.082,span(0),span(85),.0008)
    for v in range(0,86,5): m = np.maximum(m,tick(cx,cy,.082,.073 if v%10 else .069,span(v),.0016 if v%10==0 else .0009))
    for v in range(0,86,10): m = np.maximum(m,p.text(str(v),cx+.0585*np.sin(span(v)),cy+.0585*np.cos(span(v)),.0072))
    m = np.maximum(m,p.text("MPH",cx,cy+.026,.0050))
    glow(p,m,PRINT)
    glow(p,tick(cx,cy,.086,.069,span(55),.0026),RED)
    # The miles, on wheels of their own. The last one never quite stops.
    p.lay(pen_fill(p,[(cx-.030,cy-.036),(cx+.030,cy-.036),(cx+.030,cy-.022),(cx-.030,cy-.022)]),"020202",.35)
    for i,c in enumerate("873146"):
        x = cx-.025+i*.010
        if i==5: p.lay(pen_fill(p,[(x-.0045,cy-.0352),(x+.0045,cy-.0352),(x+.0045,cy-.0228),(x-.0045,cy-.0228)]),"b9b6a4",.5)
        ink = p.text(c,x,cy-.029+(.0016 if i==5 else 0.),.0074)
        if i==5: p.lay(ink,"141412",.5)
        else: glow(p,ink,"cfd6c4",.38)
    for x,y,name,a,b in ((.075,.112,"FUEL","E","F"),(.075,.046,"TEMP","C","H"),(.435,.112,"OIL","L","H"),(.435,.046,"VOLTS","8","18")):
        m = arc(x,y-.020,.038,-.95,.95,.0009)
        for t in np.linspace(-.95,.95,5): m = np.maximum(m,tick(x,y-.020,.038,.031,t,.0013))
        m = np.maximum(m,p.text(name,x,y-.008,.0050))
        for c,t in ((a,-.95),(b,.95)): m = np.maximum(m,p.text(c,x+.046*np.sin(t),y-.020+.046*np.cos(t)-.003,.0056))
        glow(p,m,PRINT,.42)
        p.lay(pen_line(p,[(x-.066,y-.031),(x+.066,y-.031),(x+.066,y+.031),(x-.066,y+.031)],.0007,close=True),"3a403c",.5)
    s.place("dials",p)

def clock(s):
    p = Paint(.096,.096,2400,5,"0b0d0c",.45)
    c = .048; m = np.zeros_like(p.rough)
    for i in range(60):
        t = i*np.pi/30.; r = .0315 if i%5==0 else .0360
        m = np.maximum(m,pen_line(p,[(c+r*np.sin(t),c+r*np.cos(t)),(c+.0385*np.sin(t),c+.0385*np.cos(t))],.0014 if i%5==0 else .0006))
    for i in (12,3,6,9): m = np.maximum(m,p.text(str(i),c+.0255*np.sin(i*np.pi/6.),c+.0255*np.cos(i*np.pi/6.),.0068))
    m = np.maximum(m,p.text("QUARTZ",c,c-.0135,.0026))
    glow(p,m,"d9e8cf",.55)
    s.place("clock",p)

def sets(s):
    """The broadcast radio in the dash, the heater, and the county's set below."""
    p = Paint(.200,.062,1700,6,"0a0c0c",.35)
    m = np.zeros_like(p.rough)
    for i,v in enumerate((54,60,70,80,100,120,140,160)): m = np.maximum(m,p.text(str(v),.046+i*.0156,.0440,.0044))
    glow(p,m,"d9c79a",.10)
    p.lay(p.text("AM",.030,.0440,.0050),"b0ac9c",.5)
    s.place("radio",p)
    p = Paint(.200,.050,1500,7,"0c0f0e",.40)
    for text,x in (("OFF",.022),("VENT",.055),("HEAT",.092),("DEF",.126)): glow(p,p.text(text,x,.040,.0042),"cfdcc6",.30)
    glow(p,p.text("FAN",.170,.040,.0042),"cfdcc6",.30)
    for y in (.026,.012): p.lay(pen_line(p,[(.016,y),(.132,y)],.0035),"020202",.8)
    glow(p,p.text("COOL",.020,.0055,.0032)+p.text("WARM",.126,.0055,.0032),"cfdcc6",.22)
    s.place("heater",p)
    p = Paint(.200,.060,1700,8,"2b2e2c",.44)
    for i in range(13): p.lay(pen_line(p,[(.014+i*.0056,.012),(.014+i*.0056,.048)],.0024),"030303",.9,None,-.002)
    for x,name in ((.108,"VOL"),(.146,"SQL")): p.lay(p.text(name,x,.0105,.0036),"c9c8bd",.6)
    p.lay(pen_fill(p,[(.096,.042),(.186,.042),(.186,.054),(.096,.054)]),"17324c",.35,None,.0006)
    p.lay(p.text("COUNTY 3",.141,.048,.0060),"d8d8cd",.45)
    p.lay(p.scratch(40,.03,.0005)*.5,"6b6b63",.6); dust(p,.25)
    s.place("set",p)

def door(s):
    p = Paint(1.36,.74,460,9,"46564f",.52)
    vinyl(p,.00016)
    # Painted steel along the sill, a pressed panel below it, a map pocket.
    p.lay(pen_fill(p,[(0,.60),(1.36,.60),(1.36,.74),(0,.74)]),"8a948b",.36)
    for y in (.60,.13): p.lay(pen_line(p,[(0,y),(1.36,y)],.006),"b8bab2",.2,1.,.001)
    p.lay(pen_line(p,[(.10,.20),(1.24,.20),(1.24,.53),(.10,.53)],.004,close=True),"26302c",.6,None,-.0012)
    kick = smooth(.17,.0,p.Y)*smooth(.35,.75,p.cloud(.12))
    p.lay(kick,"15130f",.85); p.lay(p.scratch(120,.10,.0008,.1,.4)*smooth(.30,.05,p.Y),"7b7a70",.7)
    rub = np.exp(-((p.X-.72)/.20)**2-((p.Y-.635)/.05)**2); worn(p,rub,"595c55",.22)
    dust(p,.18)
    s.place("door",p)

def seat(s):
    p = Paint(1.52,1.20,420,10,"2d3635",.50)
    vinyl(p,.0002)
    # Cloth in the middle of each place, sewn in pleats.
    pleat = np.abs(np.mod(p.X+.0275,.055)/.055-.5)*2.
    cloth = smooth(.075,.095,p.X)*smooth(1.445,1.425,p.X)
    p.lay(cloth,"3c4340",.95)
    p.height += cloth*(np.sqrt(np.clip(1.-pleat**4,0.,1.))*.0062+(p.cloud(.006,.0018,.7)-.5)*.0005)
    p.shade(cloth*smooth(.80,1.,pleat),.45)
    p.lay(np.exp(-((p.X-.36)/.17)**2-((p.Y-.30)/.20)**2)*.6*smooth(.2,.6,p.cloud(.2)),"4a4a41",.62)
    hole = pen_line(p,[(.52,.52),(.535,.55),(.525,.585)],.006)
    p.lay(hole,"8a7a4c",.98,None,-.004)
    tape = pen_fill(p,[(.98,.50),(1.13,.515),(1.127,.565),(.977,.55)]); p.lay(tape,"4d5150",.45,0.,.0004)
    dust(p,.12)
    s.place("seat",p)

def lining(s):
    p = Paint(1.52,1.06,340,11,"6b6a5c",.93)
    dot = hyp(np.mod(p.X,.012)-.006,np.mod(p.Y,.012)-.006)
    p.lay(smooth(.0024,.0012,dot),"24231d",.95,None,-.001)
    sag = smooth(.45,.85,p.cloud(.35)); p.lay(sag*.5,"4a4030",.95)
    ring = np.exp(-((hyp(p.X-1.02,(p.Y-.42)*1.3)-.115)/.012)**2); p.lay(ring*.55,"352a18",.95)
    s.place("lining",p)

def steel(s):
    """Painted sheet: posts, header, back wall."""
    p = Paint(1.66,.60,340,12,"78837b",.40)
    p.height += (p.cloud(.004,.0015,.5)-.5)*.00006
    p.lay(p.scratch(50,.12,.0008)*.6,"3b3e39",.6); dust(p,.22,"6d6452")
    p.lay(smooth(.64,.82,p.cloud(.08))*smooth(.12,.0,p.Y),"4a2c18",.9)
    s.place("steel",p)

def hood(s):
    p = Paint(1.70,1.46,400,13,"a9afa6",.30)
    p.shade(p.cloud(.5),.86)
    chalk = ndimage.gaussian_filter(p.cloud(.30),16); p.lay(smooth(.4,.7,chalk)*.35,"bcc0b8",.62)
    chip = smooth(.80,.86,p.cloud(.02,.002,1.1))*smooth(.9,1.45,p.Y); p.lay(chip,"3f2a1c",.85,None,-.0003)
    p.lay(smooth(.70,.88,p.cloud(.05))*smooth(1.30,1.46,p.Y),"5a3418",.85)
    s.place("hood",p)

def paper(s):
    p = Paint(.150,.100,1700,14,"cdbf98",.90)
    p.shade(p.cloud(.05),.88)
    for t,y,tall in (("UNIT 3",.083,.0100),("R HEADLAMP OUT.",.060,.0082),("TOLD SHOP.",.042,.0082),("TOLD SHOP AGAIN.",.024,.0082)): p.lay(p.text(t,.075,y,tall,"Caveat.ttf",bold=.012),"232a52",.7)
    for x in (.012,.138): p.lay(pen_fill(p,[(x-.014,.088),(x+.014,.088),(x+.014,.100),(x-.014,.100)]),"a59f82",.3)
    s.place("card",p)


# Shapes. ---------------------------------------------------------------------

def fillet(points,n=5):
    """A line through z, y with a radius at each point."""
    q = [np.array(a[:2],float) for a in points]
    out = [q[0]]
    for i in range(1,len(q)-1):
        r = points[i][2] if len(points[i])>2 else 0.
        a,b = unit(q[i-1]-q[i]),unit(q[i+1]-q[i])
        half = np.arccos(np.clip(a@b,-1.,1.))*.5
        if r<=0. or half>1.55: out.append(q[i]); continue
        back = min(r/np.tan(half),.48*np.linalg.norm(q[i-1]-q[i]),.48*np.linalg.norm(q[i+1]-q[i]))
        r = back*np.tan(half)
        c = q[i]+unit(a+b)*r/np.sin(half)
        u,v = q[i]+a*back-c,q[i]+b*back-c
        w = np.arccos(np.clip(unit(u)@unit(v),-1.,1.))
        for t in np.linspace(0.,1.,n+1): out.append(c+(np.sin((1.-t)*w)*u+np.sin(t*w)*v)/max(1e-6,np.sin(w)) if w>1e-3 else q[i])
    out.append(q[-1])
    return np.array(out)

def dense(line,step):
    out = [line[0]]
    for a,b in zip(line[:-1],line[1:]):
        k = max(1,int(np.ceil(np.linalg.norm(b-a)/step)))
        out += [mix(a,b,i/k) for i in range(1,k+1)]
    return np.array(out)

def sheet_of(m,P,name,u=None,v=None,to=EYE,open_=1.):
    """A grid of points as a skin that looks to a place."""
    n = Works._normals(P)
    if ((np.asarray(to)-P)*n).sum(-1).mean()<0.: n = -n
    if u is None:
        w = np.linalg.norm(np.diff(P,axis=1),axis=-1).mean(0); u = np.r_[0.,np.cumsum(w)]/max(1e-9,w.sum())
    if v is None:
        w = np.linalg.norm(np.diff(P,axis=0),axis=-1).mean(1); v = np.r_[0.,np.cumsum(w)]/max(1e-9,w.sum())
    U,V = np.broadcast_to(np.asarray(u,float),P.shape[:2]),np.broadcast_to(np.asarray(v,float)[:,None] if np.ndim(v)==1 else v,P.shape[:2])
    m._quads(P,n,np.broadcast_to([1.,0.,0.],P.shape),m.sheet.at(name,U,V),open_)

def sweep(m,line,x0,x1,name,step=.030,v=None,bow=None,to=EYE,u=None):
    """A profile in z and y drawn along x."""
    q = dense(np.asarray(line,float),step/FINE)
    xs = np.linspace(x0,x1,max(2,int(abs(x1-x0)/step*FINE)+1))
    P = np.stack([np.broadcast_to(xs[None],(len(q),len(xs))),np.broadcast_to(q[:,1:],(len(q),len(xs))),np.broadcast_to(q[:,:1],(len(q),len(xs)))],-1).copy()
    if bow is not None: P = bow(P)
    s = None if v is None else np.linspace(v[0],v[1],len(q))
    uu = None if u is None else np.linspace(u[0],u[1],len(xs))
    sheet_of(m,P,name,uu,s,to)

def ends(m,line,x,name,way):
    """Shut a swept shape with its own outline."""
    q = np.asarray(line,float); c = q.mean(0)
    p = np.array([[x,c[1],c[0]]]+[[x,a[1],a[0]] for a in q])
    k = len(q)
    m.put(p,np.broadcast_to([way,0.,0.],p.shape),np.broadcast_to([0.,0.,1.],p.shape),np.stack(stock(.24)(p),-1)*0.+m.sheet.at(name,.5,.5),[(0,i+1,(i+1)%k+1) for i in range(k)])

AX = lambda p,y=0.: np.array([[np.cos(y),0.,-np.sin(y)],[np.sin(y)*np.sin(p),np.cos(p),np.cos(y)*np.sin(p)],[np.sin(y)*np.cos(p),-np.sin(p),np.cos(y)*np.cos(p)]])

def screw(m,at,way=(0,0,1),r=.0045): m.bolt(at,way,r,.0018,"chrome")

def dash(m):
    glass = lambda P: P+np.stack([0.*P[...,0],0.*P[...,0],.055*(P[...,0]/.8)**2*smooth(-.55,-.90,P[...,2])],-1)
    top = fillet([(-.955,1.262),(-.90,1.288,.02),(-.60,1.312,.05),(-.505,1.300,.016),(-.500,1.274,.010),(-.560,1.262)])
    sweep(m,top,-.815,.815,"top",v=(1.,0.),bow=glass)
    # Below the brow: the face, with a hole for the instruments, a lip, the knee.
    x0,x1,y0,y1,z = CLUSTER
    upper = [(-.560,1.262),(-.548,1.075)]
    sweep(m,upper,x1+.012,.815,"face",v=(.95,.60),u=(.42,1.))
    sweep(m,upper,-.815,x0-.012,"face",v=(.95,.60),u=(0.,.09))
    knee = fillet([(-.548,1.075),(-.520,1.066,.010),(-.512,1.035,.012),(-.560,.985,.03),(-.610,.86,.05),(-.80,.80)])
    sweep(m,knee,-.815,.815,"face",v=(.60,0.))
    # The housing of the instruments: a frame that comes forward, and its walls.
    for (ax,ay),(bx,by) in (((x0,y0),(x1,y0)),((x1,y0),(x1,y1)),((x1,y1),(x0,y1)),((x0,y1),(x0,y0))):
        n = max(3,int(np.hypot(bx-ax,by-ay)/.03)); t = np.linspace(0.,1.,n)
        out = unit(np.array([ay-by,bx-ax]))*-1.
        rows = []
        for off,zz in ((0.,z),(0.,-.532),(.002,-.527),(.010,-.524),(.0145,-.529),(.0145,-.565)):
            rows.append(np.stack([mix(ax,bx,t)+np.sign(mix(ax,bx,t)-(x0+x1)/2)*off,mix(ay,by,t)+np.sign(mix(ay,by,t)-(y0+y1)/2)*off,np.full(n,zz)],-1))
        sheet_of(m,np.array(rows),"bezel",to=[(x0+x1)/2,(y0+y1)/2,-.30] )
    P = np.array([[[mix(x0,x1,u),mix(y0,y1,v),z] for u in np.linspace(0,1,12)] for v in np.linspace(0,1,6)])
    sheet_of(m,P,"dials",(np.linspace(0,1,12)),np.linspace(0,1,6))
    # Knobs: lamps on the left, wipers beside it, both worn.
    for x,y in ((-.735,1.205),(-.735,1.130)):
        m.pipe([(x,y,-.556),(x,y,-.535),(x,y,-.530),(x,y,-.516),(x,y,-.512)],[.006,.006,.0155,.0145,.011],"plastic",14)
        m.pipe([(x,y,-.5555),(x,y,-.5525)],.021,"chrome",18)
    # The clock, in a chrome ring, let into the face.
    x,y,z = CLOCK
    m.slab((x,y,z-.006),(.104,.104,.012),"bezel",bevel=.005)
    P = np.array([[[x+a*.046,y+b*.046,z+.0014] for a in np.linspace(-1,1,5)] for b in np.linspace(-1,1,5)])
    sheet_of(m,P,"clock",np.linspace(.02,.98,5),np.linspace(.02,.98,5))
    a = np.linspace(0,2*np.pi,37)
    m.pipe(np.stack([x+np.cos(a)*.0432,y+np.sin(a)*.0432,np.full_like(a,z+.003)],-1),.0026,"chrome",6,caps=False)
    # Beside it a lidded ashtray, a vent, the glove box.
    for vx in (.205,.300):
        m.slab((vx,1.197,-.5515),(.082,.082,.010),"bezel",bevel=.004)
        for i in range(6): m.slab((vx,1.168+i*.0116,-.546),(.070,.0022,.012),"plastic",axes=AX(.5),bevel=.0006)
    m.slab((.600,1.172,-.546),(.370,.150,.012),("face",(.70,.92),(.62,.90)),bevel=.006)
    m.slab((.600,1.222,-.538),(.052,.020,.008),"chrome",bevel=.003); m.pipe([(.600,1.222,-.535),(.600,1.222,-.530)],.006,"iron",12)
    m.slab((.480,1.148,-.5385),(.112,.075,.0008),"card",axes=AX(0.)@np.array([[.9986,.052,0.],[-.052,.9986,0.],[0.,0.,1.]]),bevel=.0002)
    # Radio with its five keys and two knobs, heater below.
    m.slab((.075,1.108,-.546),(.190,.050,.012),"radio",bevel=.003)
    for i in range(5): m.slab((.035+i*.020,1.0945,-.537),(.016,.009,.010),"plastic",bevel=.0016)
    for vx in (-.034,.184):
        m.pipe([(vx,1.103,-.542),(vx,1.103,-.524),(vx,1.103,-.520)],[.0125,.0115,.008],"chrome",16)
    m.slab((.300,1.108,-.546),(.190,.050,.012),"heater",bevel=.003)
    for vx,vy in ((.300-.100+.092,1.108+.001),(.300-.100+.102,1.108-.013)): m.slab((vx,vy,-.536),(.008,.013,.016),"plastic",bevel=.002)
    m.pipe([(.370,1.106,-.542),(.370,1.106,-.526)],[.011,.010],"plastic",14)

def county_set(m):
    """The two-way set hangs under the dash, its microphone beside it."""
    m.slab((.085,.985,-.478),(.200,.060,.170),"iron",bevel=.004); m.slab((.085,.985,-.3925),(.194,.055,.004),"set",bevel=.0015)
    for vx in (.093,.131): m.pipe([(vx,.985,-.392),(vx,.985,-.376),(vx,.985,-.374)],[.0085,.0078,.006],"plastic",14)
    for s in (-1,1): m.slab((.085+s*.104,1.005,-.475),(.003,.085,.090),"iron",bevel=.001)
    head = np.array([.250,1.000,-.478])
    f = lambda p: box(p,head,(.027,.042,.016),.012)
    p,k = skin(f,head-[.05,.06,.04],head+[.05,.06,.04],.0062/FINE**.5)
    m.lay(p,k,fold_normals(p,k,f),"plastic",stock(.24))
    for i in range(5): m.slab((head[0],head[1]+.022-i*.007,head[2]+.0162),(.030,.0026,.002),"rubber",bevel=.0006)
    # The cord: a coil that has lost its spring.
    t = np.linspace(0.,1.,int(300*FINE))
    mid = np.stack([mix(.250,.150,t),mix(.955,.952,t)-.115*4.*t*(1.-t),mix(-.480,-.430,t)],-1)
    w = np.stack([np.cos(t*190.)*0.+np.sin(t*190.)*.35,np.cos(t*190.),np.sin(t*190.)],-1)*.0068
    m.pipe(mid+w,.0021,"rubber",4,caps=False)

def column(m):
    m.pipe([WHEEL+[0,-.0,-.03],WHEEL+[0.,-.06,-.115],[-.40,1.005,-.60]],[.034,.040,.045],"plastic",20)
    m.pipe([WHEEL+[-.03,-.02,-.075],WHEEL+[-.17,.010,-.070]],[.0055,.0045],"chrome",8); m.pipe([WHEEL+[-.17,.010,-.070],WHEEL+[-.205,.018,-.066]],[.008,.0065],"plastic",10)
    m.pipe([WHEEL+[.03,.01,-.085],WHEEL+[.15,.065,-.050],WHEEL+[.185,.075,-.030]],.0065,"chrome",8); m.pipe([WHEEL+[.185,.075,-.030],WHEEL+[.215,.080,-.018],WHEEL+[.225,.082,-.014]],[.012,.014,.009],"plastic",12)

def wheel(m):
    """Hard rubber with finger grips, two flat spokes, a pad with the horn."""
    a = np.linspace(0.,2.*np.pi,int(97*FINE)|1)
    ring = np.stack([np.cos(a)*RIM,np.sin(a)*RIM,0.*a],-1)
    T = AX(-TILT)
    m.pose(WHEEL,T)
    m.pipe(ring,.0128*(1.+.035*np.cos(a*60.)*(FINE==1.)),"plastic",12,caps=False)
    for s in (-1.,1.):
        w = np.array([[s*(.050+.135*i/9),-.010-.022*(i/9)**2,-.030+.026*(i/9)] for i in range(10)])
        P = np.stack([w+[0,.026-.008*0,-.002],w+[0,.020,.006],w+[0,0,.008],w+[0,-.020,.006],w+[0,-.026,-.002]])
        sheet_of(m,P,"plastic",to=[0,0,1.]); sheet_of(m,P*[1,1,1]-[0,0,.010],"plastic",to=[0,0,-1.])
    f = lambda p: box(p,(0.,-.012,-.020),(.078,.052,.024),.020)
    p,k = skin(f,(-.10,-.09,-.06),(.10,.06,.02),.0085/FINE**.5)
    m.lay(p,k,fold_normals(p,k,f),"plastic",stock(.24))
    m.slab((0.,-.012,.0045),(.105,.026,.002),"chrome",bevel=.0007); m.slab((0.,-.012,.0058),(.098,.020,.0014),"bezel",bevel=.0004)
    m.pose()

def doors(m):
    for s in (-1.,1.):
        sill = fillet([(0.,1.285),(.012,1.292,.005),(.055,1.288,.014),(.070,1.262,.02),(.078,1.16,.05),(.070,.98,.05),(.080,.60)])		# in from the glass, y
        q = dense(sill,.035/FINE); zs = np.linspace(-.70,.62,int(44*FINE))
        P = np.stack([np.broadcast_to(s*(.870-q[:,:1]),(len(q),len(zs))),np.broadcast_to(q[:,1:],(len(q),len(zs))),np.broadcast_to(zs[None],(len(q),len(zs)))],-1)
        sheet_of(m,P,"door",np.linspace(0,1,len(zs)),(q[:,1]-.56)/.74,to=[0,1.3,0])
        x = s*.790
        # Arm rest, crank with its knob, the inside handle, the lock.
        f = lambda p: box(p,(s*.765,1.045,.03),(.036,.024,.150),.018)
        p,k = skin(f,(min(s*.71,s*.82),1.0,-.15),(max(s*.71,s*.82),1.09,.22),.011/FINE**.5)
        m.lay(p,k,fold_normals(p,k,f),"rubber",stock(.24))
        m.pipe([(s*.792,.965,-.16),(s*.768,.965,-.16)],[.018,.015],"chrome",14)
        turn_ = .9 if s<0 else 2.3
        end = np.array([s*.760,.965+.105*np.sin(turn_),-.16-.105*np.cos(turn_)])
        m.pipe([(s*.768,.965,-.16),end],[.0085,.0065],"chrome",8); m.pipe([end,end-[s*.034,0,0]],[.0105,.0125],"plastic",12)
        m.slab((s*.788,1.130,-.33),(.110,.040,.010),"iron",axes=[[0,0,1.],[0,1.,0],[-s,0,0]],bevel=.004)
        m.slab((s*.776,1.130,-.318),(.080,.016,.010),"chrome",axes=np.array([[0,.12,1.],[0,1.,-.12],[-s,0,0]]),bevel=.004)
        m.pipe([(s*.835,1.288,.40),(s*.835,1.322,.40),(s*.835,1.332,.40)],[.0035,.0045,.006],"plastic",10)
        # Posts and frames round the glass.
        foot,head = (s*.832,1.262,-.905),(s*.728,1.925,-.375)
        post(m,foot,head,.058,.040,s)
        post(m,(s*.852,1.285,.44),(s*.752,1.915,.42),.085,.040,s)
        m.pipe([(s*.846,1.288,-.505),(s*.782,1.735,-.505)],.0085,"iron",6)		# The bar of the vent window
        m.pipe([(s*.846,1.300,-.86),(s*.752,1.888,-.375),(s*.742,1.905,-.34),(s*.742,1.905,.40)],.0070,"rubber",6)

def post(m,a,b,wide,deep,s):
    """A post of painted steel with round corners."""
    a,b = np.array(a,float),np.array(b,float); up = unit(b-a)
    inn = unit(np.array([-s,0.,.35])-up*(np.array([-s,0.,.35])@up)); side = np.cross(up,inn)
    t = np.linspace(-1.2,1.2,9)*np.pi/2
    ring = np.stack([np.sin(t)*np.abs(np.sin(t))**-.35*wide*.5 if False else np.sign(np.sin(t))*np.abs(np.sin(t))**.6*wide*.5,np.sign(np.cos(t))*np.abs(np.cos(t))**.6*deep*.5],-1)
    P = np.array([[mix(a,b,v)+side*r[0]+inn*r[1] for r in ring] for v in np.linspace(0,1,int(16*FINE)+2)])
    c = (a+b)*.5
    sheet_of(m,P,"steel",np.linspace(.02,.10,9),np.linspace(0,1,len(P)),to=c+inn)

def bench(m):
    """Two seats with a gap to climb through. The driver's has given way."""
    def give(P):
        x,y,z = P[...,0],P[...,1],P[...,2]
        dip = .022*np.exp(-((x+.42)/.20)**2)+.010*np.exp(-((x-.42)/.22)**2)
        crown = .014*np.cos(np.clip((np.abs(x)-.43)/.28,-1,1)*np.pi/2)
        return P+np.stack([0.*x,(crown-dip)*smooth(.30,-.10,z-.10),(dip)*smooth(1.0,1.15,y)],-1)
    seat_ = fillet([(-.215,.66),(-.225,.86,.035),(-.200,.905,.045),(.33,.925,.05),(.40,.96,.05),(.475,1.36,.05),(.520,1.395,.03),(.565,1.35,.03),(.58,.9)],7)
    outline = fillet([(-.215,.66),(-.225,.86,.035),(-.200,.905,.045),(.33,.925,.05),(.40,.96,.05),(.475,1.36,.05),(.520,1.395,.03),(.565,1.35,.03),(.58,.9),(.50,.66)])
    for s in (-1.,1.):
        a,b = sorted((s*.15,s*.71))
        sweep(m,seat_,a,b,"seat",step=.034,v=(0.,1.),u=(0.,.37) if s<0 else (.63,1.),bow=give,to=[0,1.6,-.1])
        ends(m,outline,a,"rubber",-1.); ends(m,outline,b,"rubber",1.)
        lean = AX(-.20)
        m.slab((s*.43,1.500,.535),(.270,.150,.095),"cloth",axes=lean,bevel=.034)		# Head rest on two rods
        for d in (-.06,.06): m.pipe([(s*.43+d,1.37,.515),(s*.43+d,1.45,.528)],.006,"chrome",6)
    # Belts: two straps, a buckle that lies on the seat.
    for s in (-1.,1.):
        m.slab((s*.772,1.57,.415),(.046,.62,.0022),"cloth",axes=[[0,0,1.],[-s*.157,.988,0],[-s*.988,-.157,0]],bevel=.0006)
    m.slab((.25,.944,.24),(.046,.200,.003),"cloth",axes=np.array([[.9,0,.43],[.43,0,-.9],[0,1,0]]),bevel=.001); m.slab((.30,.950,.14),(.044,.062,.012),"plastic",axes=np.array([[.9,0,.43],[.43,0,-.9],[0,1,0]]),bevel=.003)

def roof(m):
    line = fillet([(-.405,1.898),(-.375,1.930,.02),(-.20,1.948,.10),(.62,1.950)])
    def round_(P): return P-np.stack([0*P[...,0],.055*np.abs(P[...,0]/.76)**4,0*P[...,0]],-1)
    sweep(m,line,-.755,.755,"lining",step=.045,v=(1.,0.),bow=round_,to=[0,1.4,.1])
    sweep(m,fillet([(.62,1.950),(2.20,1.940,.10),(2.31,1.90,.05),(2.35,1.83)]),-.755,.755,"lining",step=.07,v=(0.,1.),bow=round_,to=[0,1.4,1.4])
    header = fillet([(-.440,1.900),(-.392,1.872,.012),(-.350,1.905,.014),(-.330,1.935)])
    sweep(m,header,-.735,.735,"steel",v=(.80,1.),to=[0,1.5,.1])
    # Sun visors folded up; a letter stuck behind the driver's.
    for s in (-1.,1.):
        f = lambda p: box(((p-[s*.40,1.893,-.255])@AX(1.33).T),(0,0,0),(.255,.072,.009),.008)
        p,k = skin(f,(s*.40-.28,1.84,-.36),(s*.40+.28,1.95,-.16),.0115/FINE**.5)
        m.lay(p,k,fold_normals(p,k,f),"cloth",stock(.24))
        m.pipe([(s*.67,1.905,-.325),(s*.12,1.905,-.325)],.0045,"chrome",6)
    m.slab((-.330,1.8795,-.235),(.105,.140,.0006),("card",(.02,.08),(.1,.8)),axes=np.array([[.99,0,.12],[.12,0,-.99],[0,-1.,0]])@np.diag([1,1,1]),bevel=.0002)
    # Dome lamp.
    m.slab((0.,1.938,.16),(.120,.012,.070),"chrome",bevel=.004); m.slab((0.,1.930,.16),(.100,.012,.052),"lit",bevel=.004)
    # Mirror on its foot at the glass.
    m.pipe([(0.,1.872,-.425),(0.,1.850,-.395),(0.,1.822,-.372)],[.010,.007,.0095],"iron",10)
    f = lambda p: box(p@AX(.05,-.12).T-np.array([0.,1.798,-.352])@AX(.05,-.12).T,(0,0,0),(.128,.033,.011),.010)
    p,k = skin(f,(-.16,1.74,-.42),(.16,1.86,-.29),.0095/FINE**.5)
    m.lay(p,k,fold_normals(p,k,f),"plastic",stock(.24))

def back(m):
    """The hold behind the seats: painted sheet to the sill, glass on three sides,
    racks of dead sets, a coil of cable, and a folding seat for one more."""
    zs = np.linspace(.60,2.36,int(26*FINE)+2)
    for s in (-1.,1.):
        for ys,v in ((np.linspace(.60,1.30,8),(0.,.8)),(np.linspace(1.82,1.93,3),(.8,1.))):
            P = np.array([[[s*(.862-.165*max(0.,y-1.285)),y,z] for z in zs] for y in ys])
            sheet_of(m,P,"steel",np.linspace(0,1,len(zs)),np.linspace(*v,len(ys)),to=[0.,1.4,1.4])
        for z,wide in ((1.42,.060),(2.30,.090)): post(m,(s*.850,1.285,z),(s*.765,1.915,z),wide,.036,s)
        for y,x in ((1.302,.852),(1.822,.768)): m.pipe([(s*x,y,.50),(s*x,y,2.28)],.0085,"rubber",6)
    for ys,v in ((np.linspace(.60,1.30,8),(0.,.8)),(np.linspace(1.82,1.93,3),(.8,1.))):
        P = np.array([[[x,y,2.36-.08*max(0.,y-1.285)] for x in np.linspace(-.86,.86,20)] for y in ys])
        sheet_of(m,P,"steel",np.linspace(0,1,20),np.linspace(*v,len(ys)),to=[0.,1.4,1.])
    m.slab((0.,1.56,2.335),(.085,.56,.030),"steel",bevel=.008)		# Where its two doors meet
    for y in (1.302,1.822): m.pipe([(-.80,y,2.345),(.80,y,2.320)],.0085,"rubber",6)
    m.slab((0.,1.075,1.72),(1.66,.030,1.22),"rubber",bevel=.006)
    P = np.array([[[x,y,1.105] for x in np.linspace(-.83,.83,8)] for y in np.linspace(.58,1.075,4)])
    sheet_of(m,P,"steel",np.linspace(0,1,8),np.linspace(0,.5,4),to=[0.,1.2,.0])
    for x in (-.56,.56):
        for k,y in enumerate((1.165,1.310)):
            m.slab((x,y,1.52),(.44,.135,.36),"iron",bevel=.008); m.slab((x,y,1.338),(.425,.118,.006),"bezel",bevel=.002)
            for i in range(4): m.pipe([(x-.15+i*.075,y-.022,1.336),(x-.15+i*.075,y-.022,1.318)],[.011,.009],"plastic",10)
            m.slab((x-.10,y+.026,1.334),(.12,.034,.004),"chrome" if k else "plastic",bevel=.001)
            for e in (-.200,.200): m.pipe([(x+e,y-.035,1.335),(x+e,y-.030,1.305),(x+e,y+.030,1.305),(x+e,y+.035,1.335)],.0045,"chrome",6)
    a = np.linspace(0.,2.*np.pi,33)
    for k in range(4): m.pipe(np.stack([np.cos(a)*.17+.02*k,np.full_like(a,1.10+.020*k),np.sin(a)*.17+1.95],-1),.011,"rubber",6,caps=False)
    m.slab((0.,.905,.955),(.40,.055,.34),"seat",bevel=.018); m.slab((0.,1.14,1.150),(.40,.30,.045),"seat",axes=AX(-.12),bevel=.016)

def floor(m):
    P = np.array([[[x,.575+.10*np.exp(-(x/.17)**2)+.20*smooth(-.55,-.85,z),z] for x in np.linspace(-.84,.84,30)] for z in np.linspace(-.95,1.12,28)])
    sheet_of(m,P,"rubber",np.linspace(0,1,30),np.linspace(0,1,28))
    for x,y,w,h in ((-.30,.70,.055,.13),(-.45,.76,.085,.055)): m.slab((x,y,-.62),(w,h,.012),"rubber",axes=AX(-.7),bevel=.003); m.pipe([(x,y,-.63),(x,y+.12,-.75)],.008,"iron",6)

def outside(m):
    """What one sees of the truck through its own windows."""
    P = []
    prof = fillet([(-.965,1.235),(-1.02,1.200,.02),(-1.10,1.198,.03),(-1.60,1.180,.4),(-2.22,1.110,.12),(-2.36,1.030,.05),(-2.385,.93)],6)
    q = dense(prof,.05/FINE); xs = np.linspace(-.86,.86,int(52*FINE))
    X = np.broadcast_to(xs[None],(len(q),len(xs)))
    crown = -.030*(np.abs(X)/.86)**2-.055*smooth(.70,.86,np.abs(X))
    crease = .011*(1.-smooth(.36,.42,np.abs(X)))-.006*np.exp(-((np.abs(X)-.735)/.007)**2)		# The seam to the fender
    P = np.stack([X,q[:,1:]+crown+crease*smooth(-1.05,-1.2,q[:,:1]),np.broadcast_to(q[:,:1],X.shape)],-1)
    m.data = (1.,0.)
    sheet_of(m,P,"hood",np.linspace(0,1,len(xs)),np.linspace(0,1,len(q)),to=[0,3.,-1.2])
    for i in range(16):
        x = -.60+i*.080
        m.slab((x,1.206,-1.055),(.050,.004,.038),"iron",bevel=.001)		# Vents before the glass
    for s in (-1.,1.):
        # Mirrors on an arm at the doors.
        f = lambda p: box(p@AX(0.,-s*.22).T-np.array([s*1.055,1.415,-.575])@AX(0.,-s*.22).T,(0,0,0),(.082,.112,.030),.022)
        p,k = skin(f,(min(s*.94,s*1.17),1.28,-.66),(max(s*.94,s*1.17),1.55,-.49),.0125/FINE**.5)
        m.lay(p,k,fold_normals(p,k,f),"chrome",stock(.24))
        m.pipe([(s*.880,1.245,-.56),(s*.985,1.275,-.575),(s*1.050,1.305,-.590)],.011,"chrome",8)
    m.data = (0.,0.)

def screen_at(x,y,out=0.):
    (y0,z0),(y1,z1) = GLASS
    t = (y-y0)/(y1-y0); n = unit(np.array([0.,z0-z1,y1-y0]))*[1,-1,1]
    n = unit(np.array([0.,(z1-z0),-(y1-y0)]))
    return np.array([x,y,mix(z0,z1,t)+.055*(x/.8)**2])+n*out

def wiper(m,x):
    """At rest it lies along the foot of the glass, to the passenger's side.
    cab.gd turns it round the foot and the normal of the glass."""
    foot = screen_at(x,1.262,.030); base = lambda r,o: foot+np.array([r,0.,0.])+(screen_at(x,1.262,o)-foot)*1.
    m.pipe([base(0.,-.010),base(0.,.036)],[.013,.011],"iron",12)
    m.pipe([base(0.,.030),base(.16,.032),base(.30,.020)],[.0085,.0060,.0045],"iron",6)
    m.pipe([base(.08,.010),base(.19,.016),base(.30,.020),base(.41,.016),base(.505,.010)],[.0026,.0036,.0040,.0036,.0026],"iron",5)
    m.slab((base(.09,.006)+base(.50,.006))*.5,(.425,.0075,.0055),"rubber",axes=[[1,0,0],list(unit(np.array([0,.622,.535]))),list(unit(np.array([0,.535,-.622])))],bevel=.001)

def pointer(m,at,long,wide,back=.0): m.slab(np.array(at)+[0,(long-back)*.5,0],(wide,long+back,.0012),"lit",bevel=.0003)


# People. ---------------------------------------------------------------------

def person(q):
    """Whoever sits under it, bent a little forward, the hands held to the chest."""
    a = np.abs(q[:,0]); s = np.stack([a,q[:,1],q[:,2]],-1)
    d = hyp(q[:,0]/.86,(q[:,1]-.625)/1.18,(q[:,2]+.070)/1.05)-.100
    d = np.minimum(d,bar(q,(0,.44,.0),(0,.60,-.045),.062))
    d = either(d,bar(s,(0,.425,.005),(.155,.405,.010),.066),.05)
    d = either(d,bar(q*[.80,1.,1.],(0,.10,.03),(0,.34,.015),.115),.06)
    d = np.minimum(d,bar(s,(.085,.075,.0),(.115,.095,-.430),.078))
    d = np.minimum(d,bar(s,(.115,.085,-.435),(.110,-.33,-.40),.060))
    d = np.minimum(d,np.minimum(bar(s,(.195,.40,.0),(.235,.185,-.05),.048),bar(s,(.235,.185,-.05),(.045,.265,-.225),.043)))
    return d

def drape(at,size,yaw,seed,tall=1.00,wide=1.76,step=.021):
    """A wool blanket let fall over head and shoulders and pulled shut in front."""
    step = step/FINE**.5
    rng = np.random.default_rng(seed)
    c,s = np.cos(yaw),np.sin(yaw); R = np.array([[c,0,-s],[0,1,0],[s,0,c]])
    at = np.asarray(at,float)
    nu,nv = int(wide/step)|1,int(tall/step)
    u = np.linspace(-wide/2,wide/2,nu)*size; v = np.linspace(0.,tall,nv)*size
    U,V = np.meshgrid(u,v)
    # It starts as a tent: over the crown, then down at the back and the sides.
    front,crown,deep = -.205*size,.785*size,.115*size
    back = np.maximum(0.,front+V-deep); side = np.maximum(0.,np.abs(U)-.13*size)
    x = np.stack([np.sign(U)*(np.minimum(np.abs(U),.13*size)+side*.42),crown-back*.96-side*.90*np.exp(-back*1.2),np.minimum(front+V,deep)+back*.16-side*.05],-1)
    x += rng.normal(size=x.shape)*.002+np.stack([.012*np.sin(V*19.+seed)*smooth(.1,.4,side),0*U,.014*np.sin(U*27.+seed)*smooth(.1,.4,back+side)],-1)
    x = (x.reshape(-1,3)@R).reshape(x.shape)+at
    old = x.copy()
    h = step*size
    def body(p): return person(((p-at)@R.T)/size)*size-.007
    pairs = []
    for di,dj,soft in ((0,1,1.),(1,0,1.),(1,1,.35),(1,-1,.35),(0,2,.10),(2,0,.10)):
        for k in range(2):
            i = np.arange(0,nv-di); j = np.arange(max(0,-dj),nu-max(0,dj))
            I,J = np.meshgrid(i,j,indexing="ij")
            pick = ((I//max(1,di) if di else J//max(1,dj))%2==k)
            I,J = I[pick],J[pick]
            pairs.append((I*nu+J,(I+di)*nu+J+dj,h*np.hypot(di,dj),soft))
    # Two hands hold the edges together under the chin.
    k = lambda w: int(w/step)
    hold = [(0,nu//2-k(.48),(-.030,.330,-.215)),(0,nu//2+k(.48),(.034,.322,-.232)),
        (0,nu//2-k(.76),(-.10,.150,-.400)),(0,nu//2+k(.76),(.05,.155,-.415))]
    # Hair and wool hold each other: the crown stays where it is.
    for du in (-.075,0.,.075):
        for dv,y,z in ((.02,.722,-.178),(.10,.752,-.115),(.18,.752,-.040),(.27,.700,.034)): hold.append((k(dv),nu//2+k(du),(du*.92,y-3.2*du*du,z)))
    X,O = x.reshape(-1,3),old.reshape(-1,3)
    steps = int(420*FINE)+120
    for n in range(steps):
        now = X+(X-O)*.965+np.array([0.,-9.8,0.])*(1./90.)**2
        O = X.copy(); X = now
        grip = smooth(.02,.40,n/steps)
        for a in range(9):
            for i,j,l,soft in pairs:
                d = X[j]-X[i]; far = np.sqrt((d*d).sum(1))+1e-9
                m = ((far-l)/far*.5*soft)[:,None]*d
                X[i] += m; X[j] -= m
            for i,j,to in hold:
                k = i*nu+j; goal = np.asarray(to)*size@R+at
                X[k] += (goal-X[k])*max(grip,float(i>0))*.5
        # Bodies and what is in the cab push it out, wool on wool holds it there.
        d = body(X); hit = d<0.
        if hit.any():
            g = slope_of(body,X[hit])
            X[hit] -= g*d[hit][:,None]
            O[hit] = X[hit]
        for normal,off in (((0.,1.,0.),.938),((0.,.33,-.944),.33*.945-.944*(at[2]+.110+(.05 if at[2]>.5 else 0.))),((-1.,0.,0.),-.795)):
            w = np.asarray(normal); d = X@w-off
            hit = (d<0.)&((X[:,2]>at[2]-(.445 if at[2]<.5 else .15))|(w[1]<.9))
            X[hit] -= d[hit][:,None]*w; O[hit] = mix(O[hit],X[hit],.6)
    P = X.reshape(nv,nu,3)
    for _ in range(2):
        q = np.pad(P,((1,1),(1,1),(0,0)),mode="edge")
        P = mix(P,(q[:-2,1:-1]+q[2:,1:-1]+q[1:-1,:-2]+q[1:-1,2:])*.25,.45)
    return P,(lambda q: q*size@R+at)

def slope_of(f,p,h=.004):
    g = np.stack([f(p+d)-f(p-d) for d in np.eye(3)*h],-1)
    return g/np.maximum(1e-9,np.linalg.norm(g,axis=-1,keepdims=True))

def rider(m,made,at,size):
    P,put = made
    nv,nu = P.shape[:2]
    n = Works._normals(P)
    # Which side is out: away from the middle of the body.
    c = put(np.array([[0.,.30,-.05]]))
    if ((P-c)*n).sum(-1).mean()<0.: n = -n
    fold = lambda t: 1.-np.abs(np.mod(t,2.)-1.)
    U = fold(np.linspace(0.,1.76/.60,nu))*.98+.01; V = fold(np.linspace(0.,1.00/.60,nv))*.98+.01
    uv = m.sheet.at("wool",*np.meshgrid(U,V))
    along = np.gradient(P,axis=1); along = along/np.maximum(1e-9,np.linalg.norm(along,axis=-1,keepdims=True))
    m._quads(P+n*.0022,n,along,uv)
    # The inside shows near the hem and in the hood.
    k = max(5,int(13*FINE))
    for a,b in ((slice(0,k),slice(None)),(slice(None),slice(0,k)),(slice(None),slice(nu-k,None))): m._quads(P[a,b]-n[a,b]*.0022,-n[a,b],along[a,b],uv[a,b])
    # Something dark fills it, and nobody will see more than that.
    f = lambda p: person(p)+.004
    p,g = skin(f,(-.32,-.42,-.56),(.32,.78,.22),.030)
    old = m.tone; m.tone = (.10,.10,.10)
    q = put(p)
    m.lay(q,g,ends_normals(q,g,.2),"rubber",stock(.24)); m.tone = old

RIDERS = {"Rider":((.470,.945,.235),.93,-.98,41),"Second":((.000,.945,.930),.90,-.20,77),"Child":((.500,.945,.215),.70,-1.08,12)}


def hang(name):
    at,size,yaw,seed = RIDERS[name]
    return drape(at,size,yaw,seed)[0]


def main():
    lot_kit.SIDE = 2048
    s = sheets()
    OUT.mkdir(exist_ok=True)
    s.save("cab",OUT)
    parts = {n:Works(s) for n in ("Cab","Hood","Wheel","WiperL","WiperR","Speed","Fuel","Temp","Oil","Volts","Hour","Minute","Rider","Second","Child")}
    for make in (dash,county_set,column,doors,bench,roof,back,floor): make(parts["Cab"])
    outside(parts["Hood"]); wheel(parts["Wheel"])
    wiper(parts["WiperL"],-.66); wiper(parts["WiperR"],.02)
    x0,x1,y0,y1,z = CLUSTER; z += .006
    pointer(parts["Speed"],(x0+.255,y0+.062,z),.070,.0026,.012)
    for n,x,y in (("Fuel",.075,.092),("Temp",.075,.026),("Oil",.435,.092),("Volts",.435,.026)): pointer(parts[n],(x0+x,y0+y,z),.034,.0018)
    x,y,z = CLOCK
    pointer(parts["Hour"],(x,y,z+.0035),.022,.0030,.004); pointer(parts["Minute"],(x,y,z+.0050),.034,.0021,.005)
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(3) as pool:
        jobs = {n:pool.submit(hang,n) for n in RIDERS}
        for n,job in jobs.items():
            at,size,yaw,_ = RIDERS[n]
            c,z_ = np.cos(yaw),np.sin(yaw); R = np.array([[c,0,-z_],[0,1,0],[z_,0,c]])
            rider(parts[n],(job.result(),lambda q,R=R,at=at,size=size: q*size@R+np.asarray(at)),at,size)
    # Light: riders shade the cab only when they are there, so they do not count.
    # The glass foot, the body and the road shut out what comes from below.
    shade = Shadow()
    for name in ("Cab","Hood","Wheel"):
        (p,*_),f = parts[name].arrays(); shade.add(p,f)
    seen = {}
    for name,m in parts.items():
        seen[name] = m.bake(shade,LAMPS,int(28*FINE)+4,1.6,int(80*FINE)+8)
    ship(OUT/"cab.glb",[(name,[("Cab",m,seen[name])]) for name,m in parts.items()])


if __name__=="__main__": main()
