"""Builds the yard behind the south door: landing, awning, gate, fuel, power.

Everybody who looks through the wired glass stands under the lamp of the awning
and has the one at the gate in front of them. What those two reach, and what
they throw back, is looked up here once and kept in a picture. Axes are those of
the yard: +Z away from the station, asphalt at -.61, metres. Writes

    game/storm/box_south.glb        SouthYard, and ShedDoor, the leaf of the
                                    medics' shed, which hangs on its hinge
    game/storm/box_south_wires.glb  SouthWeave, the bays of chain link, and
                                    SouthWires, what is too thin to have sides
    game/storm/box_south_sheet.png  colour and roughness
    game/storm/box_south_relief.png slopes, cavity, standing water
    game/storm/box_south_light.png  share of the lamp overhead and of the one at
                                    the gate, light thrown back, share of the sky

    python box_south.py             everything
    python box_south.py --draft     little light, to look at the model

Needs numpy, scipy, Pillow, embreex and bpy.
"""
import sys
import numpy as np
sys.dont_write_bytecode = True
from PIL import Image
import lot_kit
from lot_kit import STORM,Paint,Sheet,tint,turn,upright,write
from lot_paint import blotches,drips
from orchard import Mesh as Thin
from car_shop import *
from box_0188 import Loose,corners,unfold
from lot import insulator,wire

lot_kit.SIDE,lot_kit.GUTTER = 1024,5
DRAFT = "--draft" in sys.argv
LIGHT = 512 if DRAFT else 1024
ASPHALT = -.61
FLOOR = -.046			# Top of the landing.
EDGE = 10.24			# Where it ends and the steps begin.
WIDE = 1.185
PORCH = np.array([0.,2.60,9.859])
GATE = np.array([-.79,3.65,16.408])
THROWN = .06			# Brightest value of the light thrown back, for a lamp of one.
UP = np.array([0.,1.,0.])
FLAT = np.array([[1.,0.,0.],[0.,0.,-1.],[0.,1.,0.]])		# Lies on the ground, its top toward the station.
UNDER = np.array([[1.,0.,0.],[0.,0.,1.],[0.,-1.,0.]])
NORTH = np.array([[-1.,0.,0.],[0.,1.,0.],[0.,0.,-1.]])		# Hangs up and looks at the station.
EAST = np.array([[0.,0.,-1.],[0.,1.,0.],[1.,0.,0.]])
WEST = np.array([[0.,0.,1.],[0.,1.,0.],[-1.,0.,0.]])
UPRIGHT = np.array([[0.,1.,0.],[-1.,0.,0.],[0.,0.,1.]])
TANK,GIRTH,HALF = np.array([3.419,.697,13.11]),.697,1.44
SHED = (np.array([-6.0085,-.592,11.2795]),np.array([-2.6115,2.834,14.9005]))
# The leaf of the shed: its middle, the axis it turns on, and the hole behind it.
LEAF = np.array([-3.664,.885,SHED[0][2]-.046])
HINGE = np.array([LEAF[0]+.515,0.,LEAF[2]-.022])
HOLE = (np.array([LEAF[0]-.505,-.225]),np.array([LEAF[0]+.505,1.985]))
PLAIN,LENS,JEWEL = 0.,.25,.5


# Sheets.
def grime(p,colour="35301f",strong=.6,foot=0.,rough=.7):
    n = p.cloud(max(.05,p.wide*.3),.004,1.4)
    p.lay(smooth(.35,.85,n)*strong*.6,colour,rough)
    if foot: p.lay((1.-smooth(0.,foot,p.Y+(n-.5)*foot*.8))*strong,colour,rough)


def rust(p,mask,deep=1.):
    """Old scale. Under a bulb anything redder than this turns to lipstick."""
    n,m = p.cloud(.03,.002),p.cloud(.008,.001)
    c = mix(tint("241912"),tint("543a26"),smooth(.35,.75,n)[...,None])
    p.lay(mask,mix(c,tint("6f5236"),(smooth(.62,.85,m)*.6)[...,None]),.86,0.)
    p.height -= np.clip(mask,0.,1.)*(.0002+.0006*m)*deep


def landing(sheet):
    """Broomed concrete of 1961. X runs east, the foot of the patch is the edge
    of the steps."""
    p = Paint(2*WIDE,EDGE-8.09,196,5101,"807a6d",.86)
    n,m = p.cloud(.9,.02,1.6),p.cloud(.05,.003,1.1)
    p.colour *= (.62+.42*n+.28*(m-.5))[...,None]
    p.height += (p.cloud(.02,.003,.9,(.12,1.))-.5)*.0010
    # Aggregate where thirty-six years of boots have gone down to it.
    path = np.exp(-((p.X-WIDE-.05*np.sin(p.Y*2.))/.36)**2)
    grit = smooth(.56,.72,p.cloud(.012,.003,.7))
    p.lay(path*grit*.62,"9d978b",.62,None,-.0005)
    p.lay(path*(1.-grit)*.35,"6a6458",.55)
    p.lay((1.-path)*smooth(.25,1.,p.cloud(.5,.004,1.1))*.60,"35342a",.88)		# Moss, where nobody walks
    for y in (1.07,):
        g = pen_line(p,[(0.,y),(2*WIDE,y)],.010); p.lay(g,"17150f",.9,None,-.004); p.cavity *= 1.-.7*g
    crack = [(1.70,2.15),(1.66,1.84),(1.75,1.52),(1.71,1.22),(1.86,.96),(1.92,.58),(2.05,.31),(2.12,0.)]
    g = pen_line(p,[(x+p.rng.normal()*.012,y) for x,y in crack],.0052); p.lay(g*.9,"14120d",.9,None,-.003)
    g = pen_line(p,[(.0,.62),(.18,.55),(.31,.60),(.46,.50)],.0045); p.lay(g*.8,"14120d",.9,None,-.002)
    # The posts and the rail have wept rust.
    spots = [(WIDE+s*1.092,y,r) for s in (-1.,1.) for y,r in ((.205,.12),(1.115,.055))]
    b = blotches(p,spots,.6,.05); p.lay(smooth(-.5,.6,b)*.55,"4e3a28",.75)
    # Water stands where it has sunk, and all along the open side.
    low = p.cloud(.62,.02,1.5)+.30*(1.-smooth(.1,1.0,p.Y))-.10*smooth(1.2,2.0,p.Y)
    p.film = smooth(.46,.78,low+.10*(p.cloud(.03,.003,.9)-.5))
    p.colour *= (1.-.22*smooth(.30,.62,low))[...,None]		# Wet a hand's breadth round every puddle
    leaf = [(p.rng.random()*2.37,p.rng.random()**1.6*2.1,p.rng.uniform(.016,.034)) for _ in range(26)]
    def fallen(pen,to,k):
        for x,y,r in leaf:
            a = p.rng.uniform(0.,3.14)
            q = [(x+np.cos(a)*u*r*1.5-np.sin(a)*v*r*.6,y+np.sin(a)*u*r*1.5+np.cos(a)*v*r*.6) for u,v in ((-1,0),(-.4,.8),(.3,.75),(1,0),(.3,-.75),(-.4,-.8))]
            pen.polygon([to(*c) for c in q],fill=255)
    l = p.brush(fallen); p.lay(l,"3b2413",.42,0.,.0014)
    # Mud that boots have carried up tonight.
    for x,y,a in ((.98,.22,.05),(1.30,.52,-.06),(1.02,.86,.08),(1.27,1.20,-.03),(1.05,1.56,.02),(1.33,1.88,.0)):
        def sole(pen,to,k):
            c,s = np.cos(a),np.sin(a)
            for u,v,w,h in ((0.,.055,.044,.078),(0.,-.095,.034,.036)):
                q = [(x+c*(u+w*np.cos(t))-s*(v+h*np.sin(t)),y+s*(u+w*np.cos(t))+c*(v+h*np.sin(t))) for t in np.linspace(0.,6.28,18)]
                pen.polygon([to(*b) for b in q],fill=255)
        bars = smooth(-.2,.3,np.sin(p.Y*210.))
        p.lay(p.brush(sole,.003)*(.25+.6*bars)*smooth(.25,.6,p.cloud(.03,.003))*.6,"2a2115",.7)
    sheet.place("landing",p,1.)


def steps(sheet):
    p = Paint(2.26,.36,196,5102,"7a7468",.84)
    p.colour *= (.55+.55*p.cloud(.5,.01,1.4))[...,None]
    path = np.exp(-((p.X-1.13)/.42)**2)
    p.lay(path*smooth(.5,.7,p.cloud(.012,.003,.7))*.6,"99938a",.6)
    p.lay((1.-path)*smooth(.2,.95,p.cloud(.3,.004,1.1))*.65,"302f24",.85)
    p.film = smooth(.40,.80,p.cloud(.4,.01,1.4))
    p.colour *= .72
    # Two coats of yellow along the edge, gone in the middle, and iron grit in it.
    on = smooth(.074,.070,p.Y)*smooth(.52,.40,p.cloud(.05,.003,1.)*.55+path*.52)
    p.lay(on,mix(tint("a08838"),tint("695a30"),p.cloud(.1,.004)[...,None]),.55)
    for y in (.020,.036,.052): p.lay(pen_line(p,[(.08,y),(2.18,y)],.007)*.8,"191815",.9,None,-.0018)
    chip = blotches(p,[(p.rng.random()*2.26,0.,p.rng.uniform(.010,.035)) for _ in range(13)],.4)
    p.lay(smooth(0.,.2,chip),"8b8576",.9,0.,-.006)
    sheet.place("tread",p,1.)
    p = Paint(1.05,.39,180,5103,"151515",.74)
    p.colour *= (.7+.7*p.cloud(.1,.003))[...,None]
    bars = smooth(.25,.45,np.abs(np.mod(p.X,.030)/.030-.5)*2.)
    p.height -= (1.-bars)*.006; p.lay((1.-bars)*smooth(.3,.7,p.cloud(.08,.003)),"3c3221",.85)
    p.lay(np.exp(-((p.X-.52)/.22)**2)*.3*bars,"3a3833",.55)
    sheet.place("mat",p,1.)


def metals(sheet):
    p = Paint(1.2,.30,230,5111,"7c8284",.48)			# As lot_paint has it, for posts and pipes.
    _,_,i = p.cells(.016)
    grain = p.rng.random(4000)[i%4000]
    p.colour = tint("7f8587")*(.66+.40*grain+.32*(p.cloud(.25,.004)-.5))[...,None]
    p.rough = .40+.20*grain
    p.lay(smooth(.40,.95,p.cloud(.12,.003,1.))*.7,"9b9d97",.72)
    p.lay(smooth(.35,.95,p.cloud(.2,.003,1.1,(1.6,.5)))*.75,"44443d",.62)
    pit = smooth(.80,.90,.62*p.cloud(.045,.003,1.)+.52*p.cloud(.3))
    p.lay(pit*.5,"6a5846",.7); rust(p,pit*.7,.6)
    sheet.place("zinc",p,1.,True)
    # Pipe rail: aluminium paint over grey over red lead, worn bright on top.
    p = Paint(1.3,.152,230,5112,"6f726f",.46)
    p.colour *= (.72+.45*p.cloud(.3,.006))[...,None]
    p.height += (p.cloud(.012,.003,1.)-.5)*.0004
    top = np.exp(-((p.Y-.076)/.022)**2)
    chip = .60*p.cloud(.05,.003,1.05)+.45*p.cloud(.35)+.10*top
    p.lay(smooth(.70,.72,chip),"574034",.7); p.lay(smooth(.735,.76,chip),"3d3b36",.34); rust(p,smooth(.79,.84,chip)*.9)
    p.lay(top*smooth(.45,.7,p.cloud(.5,.02))*.8,"8d8c86",.24)
    grime(p,"2b2a22",.55)
    sheet.place("rail",p,1.,True)
    p = Paint(2.75,.42,118,5113,"4c5450",.44)			# Square posts and flashing, green once.
    p.colour *= (.70+.50*p.cloud(.5,.01))[...,None]
    chip = .62*p.cloud(.06,.006,1.05)+.42*p.cloud(.4)
    p.lay(smooth(.70,.73,chip),"7f7b6c",.6); rust(p,smooth(.74,.80,chip))
    drips(p,[(p.rng.random()*2.75,p.rng.random()*.42,p.rng.uniform(.3,1.)) for _ in range(60)],"55341d",.16,.5,.007)
    foot = (1.-smooth(0.,.34,p.X+.10*(p.cloud(.1,.006)-.5))); rust(p,foot*smooth(.40,.62,p.cloud(.05,.004)+.30*foot))
    p.lay(foot*.5,"2f2517",.8)
    sheet.place("painted",p,1.,True)
    p = Paint(.4,.2,200,5114,"4a3020",.85); rust(p,np.ones((p.h,p.w)))
    p.height += (p.cloud(.02,.004,1.)-.5)*.0014
    p.lay(smooth(.45,.75,p.cloud(.07,.004))*.7,"1f1b19",.6)
    sheet.place("scale",p,1.,True)
    # Under the awning: ribbed deck, white once, with what forty winters let through.
    p = Paint(1.52,1.14,96,5115,"8f8f83",.52)
    p.colour *= (.55+.6*p.cloud(.5,.02,1.4))[...,None]
    b = blotches(p,[(p.rng.random()*1.52,p.rng.random()*1.14,p.rng.uniform(.03,.12)) for _ in range(22)],.5,.05)
    p.lay(smooth(-.5,.1,b)*.55,"5f4327",.8); rust(p,smooth(.15,.6,b)*.9)
    p.lay(smooth(.5,.8,p.cloud(.3,.01))*.5,"2d2b20",.8)
    sheet.place("deck",p,1.,True)
    for name,colour,rough,seed in (("black","141515",.45,1),("rubber","1a1a1b",.8,2),("brass","7a5f33",.36,3),("glaze","33201a",.12,4),("case","a08a38",.42,5),("glass","9da39c",.10,6),("cup","b5aa8c",.5,7)):
        p = Paint(.16,.16,230,5120+seed,colour,rough)
        p.colour *= (.70+.55*p.cloud(.08,.006))[...,None]
        p.lay(smooth(.5,.85,p.cloud(.05,.006))*.5,"3b352a",.6)
        sheet.place(name,p,1.,True)


def stones(sheet):
    p = Paint(1.45,.46,130,5131,"7c776b",.9)
    p.colour = tint("7c776b")*(.52+.40*p.cloud(.5)+.36*p.cloud(.03,.006,1.))[...,None]
    p.height += (p.cloud(.03,.005,1.)-.5)*.0020
    drips(p,[(p.rng.random()*1.45,.46,p.rng.uniform(.4,1.)) for _ in range(40)],"2a271f",.4,.6,.012)
    p.lay((1.-smooth(.10,.34,p.Y+(p.cloud(.3)-.5)*.12))*.75,"2c2a1a",.85)
    sheet.place("concrete",p,1.,True)
    p = Paint(1.6,.50,140,5132,"4b4036",.88)			# Cedar pole and crossarms.
    grain = p.cloud(.10,.004,.9,(.05,1.))
    p.colour *= (.45+1.0*grain)[...,None]
    p.height += (grain-.5)*.0030
    g = smooth(.70,.80,p.cloud(.22,.004,.9,(.04,1.))); p.lay(g*.9,"0d0b09",.95,None,-.004)
    p.lay(smooth(.5,.8,p.cloud(.3,.01))*.45,"5e6152",.8)
    sheet.place("cedar",p,1.,True)
    p = Paint(1.2,.36,140,5133,"5a4c3c",.86)
    grain = p.cloud(.07,.004,.9,(.05,1.))
    p.colour *= (.55+.85*grain)[...,None]; p.height += (grain-.5)*.0018
    p.lay(smooth(.45,.8,p.cloud(.3,.01))*.5,"34352a",.85)
    sheet.place("plank",p,1.,True)
    p = Paint(.62,1.58,118,5134,"a8913e",.46)			# Pipe bollard, yellow, foot on the asphalt.
    p.colour *= (.60+.50*p.cloud(.3,.008))[...,None]
    p.lay(p.brush(lambda pen,to,k: pen.rectangle([to(0.,1.46),to(.62,1.29)],fill=255)),"1a1a19",.55)
    chip = .62*p.cloud(.06,.005,1.05)+.42*p.cloud(.4)
    p.lay(smooth(.66,.70,chip),"5f5b4c",.6); rust(p,smooth(.72,.79,chip))
    drips(p,[(p.rng.random()*.62,p.rng.random()*1.5,p.rng.uniform(.3,1.)) for _ in range(40)],"5a341c",.30,.55,.007)
    p.lay((1.-smooth(.18,.62,p.Y+(p.cloud(.1)-.5)*.10))*.8,"33301f",.8)
    sheet.place("bollard",p,1.)


def fuel(sheet):
    """Half round the tank by its length, crown up, and a dished end."""
    p = Paint(2*HALF,np.pi*GIRTH,104,5141,"a6a396",.50)
    n = p.cloud(.8,.02,1.5)
    p.colour *= (.60+.40*n+.16*(p.cloud(.05,.007)-.5))[...,None]
    turned = p.Y/GIRTH					# 0 at the foot, pi at the crown
    for x in (.96,1.92):
        w = np.abs(p.X-x); p.height += .0030*np.exp(-(w/.006)**2); p.lay(np.exp(-(w/.018)**2)*.45,"5b4a33",.65)
    p.lay(smooth(.5,.8,p.cloud(.4,.01))*.5,"77705c",.65)
    crown = smooth(2.1,2.9,turned)
    p.lay(crown*(.35+.5*p.cloud(.12,.007)),"3b3a2c",.85)		# What lies on top of it all year
    places = [(p.rng.random()*2*HALF,GIRTH*p.rng.uniform(1.9,3.0),p.rng.uniform(.3,1.)) for _ in range(70)]
    drips(p,places,"4a3b26",.95,.62,.010)
    chips = blotches(p,[(p.rng.random()*2*HALF,p.rng.random()*np.pi*GIRTH,p.rng.uniform(.006,.026)) for _ in range(40)]+[(x+p.rng.normal()*.03,GIRTH*p.rng.uniform(.3,2.6),p.rng.uniform(.01,.03)) for x in (.96,1.92) for _ in range(8)],.45)
    p.lay(smooth(-.3,.05,chips)*.7,"6b4a2c",.7); rust(p,smooth(.05,.35,chips))
    p.lay((1.-smooth(.05,.75,turned+.4*(n-.5)))*.7,"2c2718",.8)
    sheet.place("tank",p,1.)
    p = Paint(1.42,1.42,104,5142,"a6a396",.50)
    x,y = p.X-.71,p.Y-.71; r = np.hypot(x,y)
    p.colour *= (.56+.5*p.cloud(.6,.02,1.5))[...,None]
    w = np.abs(r-.655); p.height += .003*np.exp(-(w/.006)**2); p.lay(np.exp(-(w/.02)**2)*.55,"5b4a33",.65)
    places = [(.71+.69*np.cos(a),.71+.69*np.sin(a),p.rng.uniform(.3,1.)) for a in p.rng.uniform(.25,2.9,44)]
    drips(p,places,"4a3b26",.9,.6,.010)
    chips = blotches(p,[(.71+q*np.cos(a),.71+q*np.sin(a),s) for q,a,s in zip(p.rng.uniform(0.,.7,26),p.rng.uniform(0.,6.28,26),p.rng.uniform(.006,.03,26))],.45)
    p.lay(smooth(-.3,.05,chips)*.7,"6b4a2c",.7); rust(p,smooth(.05,.35,chips))
    p.lay((1.-smooth(.02,.42,p.Y))*.75,"2c2718",.8)
    sheet.place("head",p,1.)


def siding(sheet):
    """One long sheet of ribbed steel, as it hangs. The ribs are in the mesh."""
    p = Paint(3.42,3.44,96,5151,"6b7060",.46)
    n = p.cloud(1.1,.03,1.6)
    p.colour *= (.62+.44*n+.14*(p.cloud(.05,.008)-.5))[...,None]
    p.lay(smooth(.2,1.,p.cloud(.8,.006,1.1))*.40,"85867a",.66)			# Chalk
    rows = (.62,1.62,2.62)
    screws = [(x,y) for y in rows for x in np.arange(.06,3.42,.236)]
    drips(p,[(x,y,p.rng.uniform(.2,1.)) for x,y in screws],"51321b",.42,.62,.009)
    p.lay(np.clip(sum(np.exp(-((p.X-x)**2+(p.Y-y)**2)/.012**2) for x,y in screws),0.,1.)*.85,"3f2c1c",.7,None,.002)
    drips(p,[(p.rng.random()*3.42,3.40,p.rng.uniform(.3,1.)) for _ in range(90)],"2b2a20",1.6,.55,.016)
    g = pen_line(p,[(1.14,0.),(1.14,3.44)],.008)+pen_line(p,[(2.28,0.),(2.28,3.44)],.008); p.lay(g*.8,"1b1a16",.8)
    foot = 1.-smooth(.30,.95,p.Y+.34*(p.cloud(.35,.01)-.5))
    p.lay(foot*.7,"3b3221",.75)
    rot = smooth(.50,.80,.62*p.cloud(.22,.006,1.1)+.40*foot**2)
    p.lay(smooth(.0,.6,rot)*.7,"4e3220",.8); rust(p,smooth(.55,1.,rot)*.8)
    p.height += (p.cloud(.9,.20,2.)-.5)*.013
    sheet.place("siding",p,1.)
    p = Paint(1.03,2.24,128,5152,"5d6456",.44)
    p.colour *= (.62+.45*p.cloud(.6,.02,1.4))[...,None]
    hand = np.exp(-((p.X-.88)/.16)**2-((p.Y-1.02)/.24)**2)
    p.lay(hand*smooth(.25,.7,p.cloud(.08,.006))*.8,"26221a",.4)
    p.lay(p.scratch(60,.12,.003,.3,.5,(70,220))*.5,"8f8f82",.5)
    kick = p.brush(lambda pen,to,k: pen.rectangle([to(.04,.25),to(.99,.02)],fill=255)); p.lay(kick,"6f726c",.36,None,.002)
    chips = blotches(p,[(p.rng.choice([0.,1.03]),p.rng.random()*2.24,p.rng.uniform(.006,.03)) for _ in range(30)]+[(p.rng.random()*1.03,p.rng.random()*.35,p.rng.uniform(.01,.05)) for _ in range(16)],.45)
    p.lay(smooth(-.3,.05,chips)*.7,"6b4a2c",.7); rust(p,smooth(.05,.35,chips))
    p.lay((1.-smooth(.05,.5,p.Y+.2*(p.cloud(.2,.01)-.5)))*.6,"2f2a1b",.75)
    p.height += (p.cloud(.9,.24,2.)-.5)*.008
    sheet.place("door",p,1.)
    p = Paint(1.06,1.46,140,5153,"777d70",.42)
    p.colour *= (.66+.42*p.cloud(.5,.02,1.4))[...,None]
    gap(p,[(.03,.03),(1.03,.03),(1.03,1.43),(.03,1.43)],.010,True)
    gap(p,[(.53,.03),(.53,1.43)],.008)
    for x in (.055,1.005):
        for y in (.25,.73,1.21): p.lay(p.brush(lambda pen,to,k: pen.rectangle([to(x-.02,y+.06),to(x+.02,y-.06)],fill=255)),"4c504a",.4,None,.005)
    p.lay(p.brush(lambda pen,to,k: pen.rounded_rectangle([to(.555,.80),to(.60,.62)],int(.01*k),fill=255)),"2a2b29",.4,None,.010)
    for y in np.arange(.13,.42,.042):
        l = pen_line(p,[(.12,y),(.94,y)],.018); p.lay(l,"0b0b0a",.8,None,-.006); p.cavity *= 1.-.7*l
    drips(p,[(p.rng.random()*1.06,1.44,p.rng.uniform(.3,1.)) for _ in range(34)],"2c2a20",.9,.5,.010)
    drips(p,[(x,y,1.) for x in (.055,1.005) for y in (.19,.67,1.15) for _ in range(3)],"53341d",.4,.6,.008)
    chips = blotches(p,[(p.rng.random()*1.06,p.rng.random()*1.46,p.rng.uniform(.005,.02)) for _ in range(26)],.45)
    p.lay(smooth(-.3,.05,chips)*.7,"6b4a2c",.7); rust(p,smooth(.05,.35,chips))
    sheet.place("cabinet",p,1.)


def notices(sheet):
    """Printed steel and porcelain."""
    cream,black,red,gold,navy = "cfc9b2","171a1b","7d2a19","bda041","1b3247"
    def board(name,w,h,d,seed,colour,old=.5):
        p = Paint(w,h,d,seed,colour,.34)
        p.colour *= (.80+.24*p.cloud(.3,.01))[...,None]
        return p
    def age(name,p,holes=True,faded=.25,shots=()):
        w,h = p.wide,p.tall
        p.lay(smooth(.4,.9,p.cloud(.2,.008))*faded,"8f8a76",.6)
        spots = [(x,y,p.rng.uniform(.006,.014)) for x in (.022,w-.022) for y in (.022,h-.022)]
        if holes: p.lay(np.clip(sum(np.exp(-((p.X-x)**2+(p.Y-y)**2)/.0062**2) for x,y,_ in spots),0.,1.),"4a4640",.5,None,.002)
        edge = [(p.rng.choice([0.,w]),p.rng.random()*h,p.rng.uniform(.004,.013)) for _ in range(12)]+[(p.rng.random()*w,p.rng.choice([0.,h]),p.rng.uniform(.004,.013)) for _ in range(12)]
        c = blotches(p,edge+list(shots)+spots,.45)
        p.lay(smooth(-.35,.05,c)*.7,"6b4a2c",.7); rust(p,smooth(.05,.35,c))
        drips(p,[(x,y,p.rng.uniform(.3,1.)) for x,y,r in edge+spots+list(shots) if y>.05],"5a381f",h*.6,.6,.0045)
        drips(p,[(p.rng.random()*w,h,p.rng.uniform(.2,.9)) for _ in range(int(34*w))],"4b4636",h*1.1,.34,.007)
        p.height += (p.cloud(.4,.06,2.)-.5)*.010
        sheet.place(name,p,1.)
    box_ = lambda p,x0,y0,x1,y1,r=.0: p.brush(lambda pen,to,k: pen.rounded_rectangle([to(x0,y1),to(x1,y0)],int(r*k),fill=255))
    ring = lambda p,m,t,r=.0: np.clip(box_(p,m,m,p.wide-m,p.tall-m,r)-box_(p,m+t,m+t,p.wide-m-t,p.tall-m-t,r),0.,1.)
    font = "Barlow-SemiBold.ttf"
    p = board("posted",.784,.552,265,5161,cream)
    p.lay(ring(p,.014,.012),red,.34); p.lay(box_(p,.036,.392,.748,.514),red,.34)
    p.lay(p.text("POSTED",.392,.453,.078,font,.46,.012),cream,.34)
    p.lay(p.text("NO ENTRY",.392,.262,.076,font,.56,.012),black,.34)
    p.lay(p.text("COUNTY PROPERTY",.392,.104,.043,font,.60,.008),black,.34)
    age("posted",p,shots=[(.61,.31,.010),(.245,.17,.009)])
    p = board("gate",.666,.333,270,5162,cream)
    p.lay(p.text("DO NOT",.333,.232,.078,font,.41,.012),black,.34); p.lay(p.text("BLOCK GATE",.333,.090,.066,font,.57,.012),black,.34)
    age("gate",p)
    p = board("start",.516,.387,270,5163,cream)
    p.lay(ring(p,.012,.008),black,.34); p.lay(box_(p,.028,.236,.488,.362),black,.34)
    p.lay(p.brush(lambda pen,to,k: pen.ellipse([to(.052,.356),to(.464,.242)],fill=255)),red,.34)
    p.lay(p.text("DANGER",.258,.299,.050,font,.30,.012),cream,.34)
    p.lay(p.text("AUTOMATIC",.258,.172,.044,font,.38,.010),black,.34); p.lay(p.text("START",.258,.075,.062,font,.27,.012),black,.34)
    age("start",p)
    p = board("station",1.148,.574,150,5164,navy)
    p.lay(p.text("E.M.S.",.574,.390,.175,font,.76,.012),cream,.34); p.lay(p.text("STATION  2",.574,.135,.088,font,.70,.010),cream,.34)
    age("station",p)
    p = board("clear",.761,.19,260,5165,gold)
    p.lay(p.text("KEEP  CLEAR",.38,.095,.070,font,.60,.012),black,.34)
    age("clear",p,False)
    p = board("diesel",1.085,.271,200,5166,gold)
    p.lay(p.text("DIESEL  FUEL",.542,.135,.090,font,.86,.012),black,.34)
    age("diesel",p,False)


def sheets():
    s = Sheet()
    landing(s); steps(s); metals(s); stones(s); fuel(s); siding(s); notices(s)
    s.pack()
    return s


class South(Job):
    parts = ("South",)

    def __init__(self,sheet):
        super().__init__(sheet)
        self.m = self.part["South"]
        self.weave = Mesh(sheet)
        self.weight = []			# How finely a piece is lit, by the vertex.
        self.done = 0
        self.leaf = []				# Which points belong to the door of the shed.

    def lit(self,much,shade=True):
        """Everything since the last call gets that much room on the light map.
        The glass round a lamp does not stand in its way."""
        self.weight.append(np.tile([much,float(shade)],(self.m.count-self.done,1))); self.done = self.m.count

    def kind(self,what=PLAIN,metal=0.,tone=(1.,1.,1.)):
        self.m.data,self.m.tone = (what,metal),tone

    def rail(self,line,radius,name="rail",sides=10,**keys):
        self.m.pipe(line,radius,name,sides,start=(0.,0.,1.),**keys)

    def porch(self):
        m = self.m
        self.kind()
        deep = EDGE-8.09
        m.slab((0.,FLOOR-.282,8.09+deep*.5),(2*WIDE,deep,.564),"landing","concrete",axes=FLAT,bevel=.012)
        for s,axes in ((-1.,WEST),(1.,EAST)): m.slab((s*(WIDE+.001),FLOOR-.29,8.09+deep*.5),(deep,.52,.004),"concrete",axes=axes,bevel=.001)
        for i in (1,2):
            z = EDGE+.158+.316*(i-1)
            top = FLOOR-.181*i
            m.slab((0.,(top+ASPHALT)*.5,z),(2.255,.322,top-ASPHALT),"tread","concrete",axes=FLAT,bevel=.010)
        # The nosing of the landing itself, a strip let into its edge.
        m.slab((0.,FLOOR+.0015,EDGE-.040),(2.26,.076,.004),("tread",(0.,1.),(0.,.211)),axes=FLAT,bevel=.0012)
        m.slab((0.,-.034,8.30),(1.05,.39,.024),"mat",axes=FLAT,bevel=.004)
        self.lit(1.5)
        # Pipe rails, welded, set in the concrete with lead.
        top,mid = .965,.475
        for s in (-1.,1.):
            leg = np.array([s*1.092,0.,10.035])
            foot = np.array([s*1.036,ASPHALT,11.025])
            self.rail([(s*1.092,top,8.07),(s*1.092,top,9.96),leg+UP*top+[0.,-.004,.02],leg+UP*(top-.045)+[-s*.004,0.,.10],foot+UP*1.040+[s*.004,0.,-.07],foot+UP*.985,foot+UP*.940+[0.,0.,.028],foot+UP*.86+[0.,0.,.030]],.0242,sides=12)
            self.rail([(s*1.092,mid,8.07),(s*1.092,mid,10.035)],.0168,sides=9)
            self.rail([leg+UP*(mid-.01),foot+UP*.500],.0168,sides=9)
            self.rail([foot+[0.,0.,.030],foot+UP*.88+[0.,0.,.030]],.0242,sides=12)
            self.rail([(s*1.092,FLOOR-.01,9.125),(s*1.092,top,9.125)],.0242,sides=12)
            self.kind(metal=.3); m.lathe([(.052,-.002),(.052,.010),(.030,.016)],"zinc",14,shape=lambda q,s=s:q+[s*1.092,FLOOR,9.125]); self.kind()
            # The square post, its shoe with four bolts, and the brace to the beam.
            m.slab(leg+UP*1.33,(2.72,.099,.099),"painted",axes=UPRIGHT,bevel=.008)
            self.kind(metal=.1)
            m.slab(leg+UP*(FLOOR+.006),(.190,.190,.012),"scale",axes=FLAT,bevel=.003)
            for i in (-1.,1.):
                for j in (-1.,1.): m.bolt(leg+[i*.074,FLOOR+.012,j*.074],UP,.012,.013,"scale",.020)
            a,b = leg+UP*2.23+[-s*.03,0.,0.],leg+[-s*.46,2.690,0.]
            d = unit(b-a); m.slab((a+b)*.5,(np.linalg.norm(b-a),.045,.045),"painted",axes=[d,np.cross([0.,0.,1.],d),[0.,0.,1.]],bevel=.004)
            self.kind()
        self.lit(1.5)
        # The deck of the awning, ribbed, on two beams and an angle all round.
        x = np.concatenate([k*.154-1.54+np.array([0.,.058,.078,.134]) for k in range(20)]+[[1.54]]); drop = np.where(np.arange(81)%4<2,0.,.036)
        rows = np.linspace(8.10,10.40,4)
        p = np.stack([np.repeat(x[None],4,0),2.770-np.repeat(drop[None],4,0),np.repeat(rows[:,None],81,1)],-1)
        n = m._normals(p); n *= -np.sign(n[...,1:2]+1e-9)
        m._quads(p,n,np.broadcast_to([1.,0.,0.],p.shape),m.sheet.at("deck",1.-np.abs(np.mod(p[...,0]/1.52,2.)-1.),1.-np.abs(np.mod(p[...,2]/1.14,2.)-1.)))
        m.slab((0.,2.842,9.25),(3.12,2.34,.012),"concrete",axes=FLAT,bevel=.002)		# Gravel and tar
        for z in (8.62,10.035): m.slab((0.,2.706,z),(3.02,.060,.050),"painted",bevel=.004)
        for s in (-1.,1.): m.slab((s*1.535,2.775,9.25),(2.30,.150,.020),"painted",axes=EAST if s>0. else WEST,bevel=.004)
        # Gutter along the front. It has not been cleaned since the election.
        self.kind()
        cut = np.array([(.0,2.830),(.012,2.800),(.012,2.690),(.030,2.640),(.074,2.622),(.112,2.640),(.128,2.700),(.128,2.800),(.120,2.806),(.120,2.700),(.104,2.650),(.074,2.634),(.036,2.650)])
        xs = np.linspace(-1.57,1.57,9); sag = -.010*(1.-(xs/1.57)**2)
        p = np.stack([np.repeat(xs[:,None],len(cut),1),cut[None,:,1]+sag[:,None],10.372+np.repeat(cut[None,:,0],9,0)],-1)
        n = m._normals(p); c = np.array([0.,2.72,10.436]); n *= np.sign((n*(p*[0.,1.,1.]-c)).sum(-1,keepdims=True)+1e-9)
        way = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(cut,axis=0),axis=1))]
        m._quads(p,n,np.broadcast_to([1.,0.,0.],p.shape),m.sheet.at("painted",.04+.92*np.abs(p[...,0]/1.6),np.repeat((way/way[-1])[None],9,0)))
        self.rail([(1.40,2.63,10.44),(1.40,2.52,10.40),(1.215,2.38,10.09),(1.215,2.20,10.05),(1.215,.02,10.05),(1.225,-.10,10.12)],.030,"zinc",9)
        for y in (.7,1.9): m.slab((1.215,y,10.05),(.076,.020,.068),"zinc",bevel=.002)
        # A jar lamp in a cage, and the conduit it hangs on.
        self.kind(metal=.6)
        old = m.within(PORCH*[1.,0.,1.])
        m.lathe([(.090,2.735),(.090,2.722),(.070,2.700),(.066,2.672),(.052,2.664),(.050,2.655)],"zinc",18)
        m.frame = old; self.lit(1.1); m.within(PORCH*[1.,0.,1.])
        self.kind(LENS)
        m.lathe([(.047,2.660),(.049,2.630),(.047,2.596),(.036,2.574),(.018,2.564),(.001,2.562)],"glass",16)
        self.kind(metal=.6)
        for i in range(6):
            a = np.pi*i/3.; c,s = np.cos(a),np.sin(a)
            m.pipe([(c*.060,2.665,s*.060),(c*.063,2.600,s*.063),(c*.046,2.556,s*.046),(c*.010,2.545,s*.010)],.0024,"zinc",4,caps=False)
        t = np.linspace(0.,2*np.pi,19); m.pipe(np.stack([np.cos(t)*.064,np.full_like(t,2.606),np.sin(t)*.064],-1),.0024,"zinc",4,caps=False)
        m.frame = old; self.lit(1.1,False); self.kind()
        self.rail([(0.,2.722,9.80),(0.,2.722,8.70),(.03,2.722,8.10)],.0105,"zinc",7)
        # The battery lamp for when the mains go. Its jewel is on whatever happens.
        self.kind()
        at = np.array([-1.050,1.90,9.945])
        m.slab(at,(.105,.165,.072),"painted",axes=NORTH,bevel=.007)
        self.kind(JEWEL); m.dome(at+[0.,.026,-.037],(0.,0.,-1.),.024,.014,"glass",3,14)
        self.kind(); m.slab(at+[0.,-.040,-.0365],(.060,.022,.003),"cup",axes=NORTH,bevel=.001)
        self.rail([at+[0.,.08,.02],at+[0.,.30,.03],at+[-.01,.74,.04]],.008,"rubber",6)
        # A coffee can with sand in it, for the smokers.
        old = m.within((.965,FLOOR,9.86)); self.kind(metal=.5,tone=(.75,.62,.5))
        m.lathe([(.001,.002),(.076,.002),(.077,.010),(.076,.160),(.079,.166),(.074,.168),(.073,.130),(.001,.133)],"scale",18)
        self.kind(tone=(1.,.98,.9))
        rng = np.random.default_rng(63)
        for _ in range(9):
            a,r,b = rng.uniform(0.,6.28),rng.uniform(.0,.052),rng.uniform(-.6,.6)
            q = np.array([np.cos(a)*r,.128,np.sin(a)*r]); m.pipe([q,q+np.array([np.sin(b),1.,np.cos(b*3.)*.5])*rng.uniform(.018,.034)],.0040,"cup",5)
        m.frame = old; self.kind()
        self.lit(1.1)

    def fence(self,thin):
        """Chain link on pipe. storm/fence.gdshader weaves it between them."""
        m = self.m
        rng = np.random.default_rng(1506)
        xs = [-13.,-10.4,-7.8,-5.2,-2.66,-1.584,1.584,4.16,6.8,9.4,12.]
        z = 15.06
        heads = []
        for i,x in enumerate(xs):
            gate = i in (5,6)
            r = .057 if gate else .033
            lean = np.array([rng.normal()*.012,0.,rng.normal()*.014]) if not gate else np.array([.010 if x<0. else -.006,0.,.004])
            foot = np.array([x,ASPHALT,z]); top = foot+UP*2.718+lean*2.
            self.kind(metal=.45)
            m.pipe([foot,mix(foot,top,.5),top],r,"zinc",12 if gate else 9)
            old = m.within(top); m.lathe([(r*1.16,-.050),(r*1.20,.004),(r*.95,.026),(r*.40,.040),(.001,.043)],"zinc",11); m.frame = old
            # Three strands on an arm that leans out.
            arm = top+[0.,.02,0.]; tip = arm+[0.,.235,.235]
            m.slab((arm+tip)*.5,(.34,.038,.006),"zinc",axes=[unit(tip-arm),[1.,0.,0.],np.cross(unit(tip-arm),[1.,0.,0.])],bevel=.001)
            heads.append([mix(arm,tip,k) for k in (.28,.62,.96)])
            for y in (.22,.92,1.62,2.30):
                if not gate or y<2.: m.pipe([foot+UP*(y-.012)+lean*y*.7,foot+UP*(y+.012)+lean*y*.7],r+.004,"zinc",9,caps=False)
        for i in range(1,len(xs)):
            if i==6: continue
            a,b = np.array([xs[i-1],1.828,z]),np.array([xs[i],1.828,z])
            self.kind(metal=.45); m.pipe([a,mix(a,b,.5)-UP*rng.uniform(.0,.022),b],.0208,"zinc",8)
            self.bay(a+[0.,0.,.028],b+[0.,0.,.028],2.38,rng,.035)
            for u,v in zip(heads[i-1],heads[i]): barbed(thin,u,v,rng)
        # Two leaves. One hinge has let go, and that leaf drags.
        for s in (-1.,1.):
            hang = np.array([s*1.469,1.636,15.043]); latch = np.array([s*.062,1.60 if s>0. else 1.646,14.91])
            drop = UP*-1.953
            self.bay(mix(hang,latch,.02)+[0.,-.02,.024],mix(hang,latch,.98)+[0.,-.02,.024],1.913,rng,.014)
            self.kind(metal=.45)
            m.pipe([hang+drop*.5,hang+UP*-.06,hang+UP*-.018+(latch-hang)*.004,mix(hang,latch,.03),mix(hang,latch,.5),mix(hang,latch,.97),latch+UP*-.018,latch+UP*-.06,latch+drop*.5],.0215,"zinc",9)
            m.pipe([hang+drop*.5,hang+drop-UP*-.06,hang+drop+UP*.018,mix(hang,latch,.03)+drop,mix(hang,latch,.5)+drop,mix(hang,latch,.97)+drop,latch+drop+UP*.018,latch+drop+UP*.06,latch+drop*.5],.0215,"zinc",9)
            m.pipe([mix(hang,latch,.02)+drop*.50,mix(hang,latch,.98)+drop*.50],.0165,"zinc",7)
            # The truss rod that somebody tightened every spring, with its turnbuckle.
            a,b = mix(hang,latch,.02)+drop*.985,mix(hang,latch,.98)+drop*.015
            m.pipe([a,b],.0055,"scale",5); m.pipe([mix(a,b,.44),mix(a,b,.52)],.0115,"scale",6)
            post = np.array([s*1.584,0.,z])
            for h in (1.424,.134):
                m.pipe([post+[0.,h-.036,0.],post+[0.,h+.036,0.]],.064,"scale",11)
                pin = np.array([s*1.500,h,15.046]); m.pipe([pin-UP*.055,pin+UP*.075],.012,"scale",7)
                m.slab((post*[1.,0.,1.]+pin*[1.,0.,1.])*.5+UP*h,(.090,.040,.014),"scale",axes=FLAT,bevel=.002)
            # A drop rod on the leaf that stays shut.
            if s<0.: m.pipe([latch+[-.030,-.62,-.022],latch+[-.030,-2.16,-.022]],.0085,"scale",6); m.pipe([latch+[-.030,-.62,-.022],latch+[-.030,-.60,-.075],latch+[-.030,-.64,-.085]],.0085,"scale",6)
            for t in (.06,.94):
                for y in (.12,.50,.88):
                    c = mix(hang,latch,t)+drop*y; m.pipe([c-UP*.010,c+UP*.010],.0235,"scale",7,caps=False)
        # Chain three times round, and the lock the county bought in bulk.
        self.kind(metal=.4)
        for k in range(3):
            y = .905+k*.034
            loop = np.array([[-.090,y,14.955],[-.098,y-.004,14.895],[-.060,y-.018,14.862],[.0,y-.034,14.850],[.060,y-.016,14.862],[.098,y+.004,14.898],[.088,y+.006,14.958]])
            links(m,loop,.030,.0033,rng)
        links(m,np.array([[.012,.900,14.848],[.020,.830,14.842],[.024,.775,14.840]]),.030,.0033,rng)
        self.kind(metal=.7)
        lock = np.array([.026,.700,14.836])
        m.slab(lock,(.052,.046,.024),"brass",axes=turn(.12,0.,.10),bevel=.005)
        m.pipe([lock+[-.016,.018,0.],lock+[-.017,.050,0.],lock+[-.009,.064,0.],lock+[.009,.064,0.],lock+[.017,.050,0.],lock+[.016,.018,0.]],.0040,"zinc",7)
        # Tin on wire. It has swung round a little.
        self.kind()
        for name,at,size,yaw,roll in (("posted",(.824,1.268,14.952),(.784,.552),.012,.012),("gate",(-.928,.686,14.964),(.666,.333),-.018,-.030)):
            axes = turn(0.,0.,roll)@NORTH@turn(yaw)
            m.slab(at,(*size,.0022),name,"zinc",axes=axes,bevel=.0006,bow=.012)
            for i in (-1.,1.):
                c = np.asarray(at)+axes[0]*i*(size[0]*.5-.022)+axes[1]*(size[1]*.5-.022); m.pipe([c-axes[2]*.006,c+axes[2]*.006+UP*.010,c+UP*.040,c-axes[2]*.03+UP*.045],.0014,"scale",3,caps=False)
        self.lit(1.2)
        # What grew through the links and died there, and what the river hung on them.
        for _ in range(150):
            x = rng.choice([rng.uniform(1.8,12.),rng.uniform(-2.6,-1.7),rng.uniform(2.,5.)])
            q = np.array([x,-.62,z+rng.normal()*.09]); d = unit(np.array([rng.normal()*.35,1.,rng.normal()*.12]))
            line,far = [q],rng.uniform(.5,1.7)
            for k in range(7):
                d = unit(d+[rng.normal()*.22,-.10*k*rng.random(),rng.normal()*.10]); q = q+d*far/7.; line.append(q)
            r = np.linspace(rng.uniform(.0016,.0034),.0006,8)
            strip_(thin,np.array(line),r,.10,rng)

    def bay(self,a,b,tall,rng,belly):
        """Between two posts it hangs, and people and rivers have leaned on it."""
        u,v = np.meshgrid(np.linspace(0.,1.,13),np.linspace(0.,1.,9))
        push = np.zeros_like(u)
        for _ in range(4):
            x,y,s = rng.random(),rng.uniform(.45,1.),rng.uniform(.14,.3); push += rng.uniform(-.5,1.)*np.exp(-((u-x)**2+(v-y)**2)/s**2)
        push *= belly*np.sin(np.pi*u)**.6
        p = a+(b-a)*u[...,None]-UP*(v*tall)[...,None]+np.array([0.,0.,1.])*push[...,None]
        long = np.linalg.norm(b-a); n = self.weave._normals(p)
        uv = np.stack([a[0]+u*long,(1.-v)*tall],-1)
        self.weave._quads(p,n,np.broadcast_to(unit(b-a),p.shape),uv)

    def fuel(self):
        m = self.m
        self.kind()
        c = TANK
        # Shell: the patch goes round once on the near side and once on the far.
        a = np.linspace(-np.pi*.5,np.pi*1.5,49); x = np.r_[-HALF,-.485,-.479,-.473,.473,.479,.485,HALF]
        swell = np.where((np.abs(np.abs(x)-.479)<1e-6),.0035,0.)
        A,X = np.meshgrid(a,x); R = GIRTH+np.repeat(swell[:,None],49,1)
        n = np.stack([np.zeros_like(A),np.sin(A),-np.cos(A)],-1)
        p = c+np.stack([X,np.zeros_like(X),np.zeros_like(X)],-1)+n*R[...,None]
        up = 1.-np.abs((a+np.pi*.5)/np.pi-1.)
        m._quads(p,n,np.broadcast_to([-1.,0.,0.],p.shape),m.sheet.at("tank",.5-X/(2*HALF),np.repeat(up[None],8,0)))
        for s in (-1.,1.):
            t = np.linspace(0.,np.pi*.5,9); b = np.linspace(0.,2*np.pi,49)
            T,B = np.meshgrid(t,b,indexing="ij")
            r,h = GIRTH*np.cos(T)**.80,.215*np.sin(T)**1.15
            y,z = r*np.sin(B),r*np.cos(B)
            p = c+np.stack([s*(HALF+h),y,z],-1)
            n = m._normals(p,True); n *= np.sign((n*(p-c-[s*(HALF-.5),0.,0.])).sum(-1,keepdims=True)); n[-1] = [s,0.,0.]
            m._quads(p,n,np.broadcast_to([0.,0.,-s],p.shape),m.sheet.at("head",.5-s*z/1.42,.5+y/1.42))
            # A strap over the shell and a saddle of angle and plate, on piers.
            band = np.linspace(0.,2*np.pi,37); q = np.stack([np.full(37,c[0]+s*.975),c[1]+np.sin(band)*(GIRTH+.004),c[2]+np.cos(band)*(GIRTH+.004)],-1)
            self.kind(metal=.3)
            P = np.stack([q-[.032,0.,0.],q+[.032,0.,0.]],0); N = np.repeat(unit((q-c)*[0.,1.,1.])[None],2,0)
            m._quads(P,N,np.broadcast_to([0.,0.,1.],P.shape),m.sheet.at("scale",np.repeat((1.-np.abs(np.mod(band/1.1,2.)-1.))[None],2,0),np.array([[.1],[.9]])*np.ones(37)))
            self.kind()
            m.slab((c[0]+s*.975,-.10,c[2]),(1.12,.50,.030),"painted",axes=EAST if s>0. else WEST,bevel=.004)
            m.slab((c[0]+s*.975,-.47,c[2]),(1.30,.32,.30),"concrete",axes=EAST if s>0. else WEST,bevel=.012)
            m.slab((c[0]+s*.975,-.47,c[2]),(.30,.32,1.302),"concrete",axes=NORTH,bevel=.012)
            for z in (-.83,.83):
                foot = np.array([c[0]+s*1.696,ASPHALT,c[2]+z]); lean = (.02*np.sin(z*5.+s),1.,.03*np.cos(z*3.+s))
                m.pose(foot,upright(lean,(0.,0.,-1.)))
                m.lathe([(.084,0.),(.084,1.545),(.081,1.560)],"bollard",16,v=(0.,.978,.99),hard=.3)
                m.lathe([(.081,1.560),(.062,1.582),(.030,1.594),(.001,1.597)],"concrete",14,v=(.6,.7,.8,.9))
                m.pose()
        # On the crown: filler with a lid on a chain, vent with a hood, gauge, and the line to the shed.
        self.kind(metal=.4)
        crown = c+UP*(GIRTH-.004)
        f = crown+[.666,0.,0.]
        m.pipe([f,f+UP*.30],.052,"zinc",12); m.pipe([f+UP*.02,f+UP*.045],.085,"scale",12); self.kind(tone=(1.,.62,.52)); m.lathe([(.064,.290),(.066,.300),(.066,.345),(.058,.356),(.001,.360)],"scale",12,shape=lambda q:q+f); self.kind(metal=.4)
        v = crown+[-.254,0.,0.]
        m.pipe([v,v+UP*.62],.0245,"zinc",9); m.lathe([(.026,.600),(.075,.612),(.078,.640),(.050,.668),(.001,.674)],"zinc",12,shape=lambda q:q+v)
        g = crown+[.05,0.,-.02]; m.pipe([g,g+UP*.11],.028,"brass",9); m.pipe([g+UP*.11,g+UP*.165],.020,"glass",9)
        self.rail([crown+[-1.02,-.01,0.],crown+[-1.02,.10,0.],crown+[-1.10,.16,0.],crown+[-1.50,.16,0.],crown+[-1.76,.10,0.],crown+[-1.80,-.10,0.],(c[0]-1.80,-.62,c[2])],.0135,"zinc",7)
        self.kind(); m.slab((c[0],c[1]+.02,c[2]-GIRTH-.006),(1.085,.271,.0022),"diesel","zinc",axes=turn(0.,.0,-.006)@NORTH,bevel=.0006)
        self.lit(.85)

    def power(self):
        """A shed of ribbed steel round the diesel, and the switch on its side."""
        m = self.m
        low,high = SHED
        self.kind(metal=.08)
        def sheeting(a,b,z_,axes,hole=None):
            """Ribs every .236. A is where the sheet starts, looking at it. The
            hole is cut from place to place along it, and from foot to head."""
            wide = np.linalg.norm(b-a); d = (b-a)/wide; out = axes[2]
            cut = [(0.,0.)]
            for k in np.arange(.06,wide-.05,.236): cut += [(k-.034,0.),(k-.018,.030),(k+.018,.030),(k+.034,0.),(k+.108,0.),(k+.118,.006),(k+.128,0.)]
            cut = np.array([c for c in cut if c[0]<wide]+[(wide,0.)])
            if hole:
                more = np.array([k for k in hole[:2] if np.abs(cut[:,0]-k).min()>1e-4])
                cut = np.vstack([cut,np.c_[more,np.interp(more,cut[:,0],cut[:,1])]]); cut = cut[np.argsort(cut[:,0],kind="stable")]
            f = np.diff(cut,axis=0); f = np.c_[-f[:,1],f[:,0]]; f = unit(f)
            P,N,U = [],[],[]
            tall = high[1]-low[1]
            for i in range(len(cut)-1):
                middle = (cut[i,0]+cut[i+1,0])*.5
                for foot,head in ((0.,hole[2]),(hole[3],tall)) if hole and hole[0]<middle<hole[1] else ((0.,tall),):
                    for j in (0,1):
                        q = a+d*cut[i+j,0]+out*cut[i+j,1]
                        P.append([q+UP*foot,q+UP*head]); N.append([d*f[i,0]+out*f[i,1]]*2); U.append(m.sheet.at("siding",np.full(2,1.-abs(cut[i+j,0]/3.42-1.)),.002+.996*np.array([foot,head])/tall))
            P,N,U = np.array(P),np.array(N),np.array(U); k = np.arange(0,len(P),2)
            idx = lambda i,j: i*2+j
            F = [(idx(i,0),idx(i+1,0),idx(i,1)) for i in k]+[(idx(i+1,0),idx(i+1,1),idx(i,1)) for i in k]
            m.put(P.reshape(-1,3),N.reshape(-1,3),np.broadcast_to(d,(len(P)*2,3)),U.reshape(-1,2),F)
        sheeting(np.array([high[0],low[1],low[2]]),np.array([low[0],low[1],low[2]]),low[2],NORTH,(high[0]-HOLE[1][0],high[0]-HOLE[0][0],HOLE[0][1]-low[1],HOLE[1][1]-low[1]))
        sheeting(np.array([high[0],low[1],high[2]]),np.array([high[0],low[1],low[2]]),high[0],EAST)
        # The rest is never seen from the station, and only has to stop the light.
        m.slab((low[0]+.01,1.12,(low[2]+high[2])*.5),(3.60,3.42,.02),("siding",(.0,.2),(.0,1.)),axes=WEST,bevel=.002)
        m.slab(((low[0]+high[0])*.5,1.12,high[2]-.01),(3.38,3.42,.02),("siding",(.0,.2),(.0,1.)),bevel=.002)
        self.kind()
        for x,z in ((high[0],low[2]),(low[0],low[2])): m.slab((x-.03*np.sign(x+4.3),1.12,z+.03),(3.43,.090,.090),"painted",axes=UPRIGHT,bevel=.006)
        m.slab(((low[0]+high[0])*.5,-.50,(low[2]+high[2])*.5),(3.52,3.74,.40),"concrete","concrete",axes=FLAT,bevel=.02)
        for axes,at,l in ((NORTH,((low[0]+high[0])*.5,-.50,low[2]-.060),3.50),(EAST,(high[0]+.061,-.50,(low[2]+high[2])*.5),3.72)): m.slab(at,(l,.38,.004),"concrete",axes=axes,bevel=.001)
        roof = np.array([(low[0]+high[0])*.5,2.90,13.09])
        m.slab(roof,(3.93,4.06,.030),("siding",(.0,1.),(.80,1.)),axes=FLAT,bevel=.004)
        m.slab(roof-UP*.055,(3.80,3.96,.070),"plank",axes=FLAT,bevel=.004)
        m.slab(roof+[0.,-.050,-2.036],(3.93,.130,.016),"painted",axes=NORTH,bevel=.003); m.slab(roof+[1.973,-.050,0.],(4.06,.130,.016),"painted",axes=EAST,bevel=.003)
        self.kind(metal=.5)
        self.rail([(-2.300,2.79,11.03),(-2.300,2.72,15.1)],.050,"zinc",8)			# Gutter on the side of the cabinet
        self.rail([(-2.300,2.76,11.12),(-2.36,2.62,11.16),(-2.56,2.46,11.20),(-2.565,2.30,11.215),(-2.565,-.30,11.215),(-2.50,-.40,11.14)],.034,"zinc",9)
        self.lit(.8)
        # The door, two steps up, and the hood over the louvre.
        self.kind()
        front = low[2]-.028
        door = LEAF
        for x in (-1.,1.): m.slab(door+[x*.555,.02,.004],(2.36,.060,.050),"painted",axes=UPRIGHT,bevel=.004)
        m.slab(door+[0.,1.185,.004],(1.17,.060,.050),"painted",axes=NORTH,bevel=.004)
        m.slab(door+[0.,1.29,-.075],(1.30,.200,.006),"painted",axes=turn(0.,-1.05,0.)@NORTH,bevel=.002)
        m.slab((-3.664,-.355,front-.23),(1.30,.44,.09),"concrete",axes=FLAT,bevel=.012); m.slab((-3.664,-.50,front-.23),(1.10,.34,.22),"concrete",axes=NORTH,bevel=.01)
        first = m.count
        m.slab(door,(1.03,2.24,.040),"door",axes=NORTH,bevel=.004)
        for y in (-.85,.0,.85): self.kind(metal=.3); m.pipe([door+[.515,y-.055,-.022],door+[.515,y+.055,-.022]],.010,"scale",7)
        self.kind(metal=.6)
        k = door+[-.430,-.085,-.020]
        m.slab(k,(.050,.180,.006),"zinc",axes=NORTH,bevel=.002); m.pipe([k+[0.,.02,0.],k+[0.,.02,-.050],k+[.030,.018,-.062],k+[.115,.010,-.060]],.0095,"zinc",7)
        m.slab(k+[.0,.30,-.003],(.120,.040,.008),"zinc",axes=NORTH,bevel=.002); m.slab(k+[.03,.255,-.018],(.044,.040,.020),"brass",axes=NORTH,bevel=.004)
        self.kind(); m.slab(door+[0.,.392,-.0225],(.516,.387,.0020),"start","zinc",axes=NORTH,bevel=.0006)
        self.leaf = range(first,m.count)
        m.slab((-5.173,2.057,front-.012),(1.148,.574,.0030),"station","zinc",axes=NORTH,bevel=.0008)
        frame = np.array([-5.144,.95,front-.030])
        for x in (-1.,1.): m.slab(frame+[x*.485,0.,0.],(1.16,.045,.070),"painted",axes=UPRIGHT,bevel=.004)
        for y in (-1.,1.): m.slab(frame+[0.,y*.565,0.],(1.0,.045,.070),"painted",axes=NORTH,bevel=.004)
        for i in range(14): m.slab(frame+[0.,-.515+i*.079,-.006+.004*np.sin(i*7.)],(.93,.074,.003),"painted",axes=turn(0.,-.75+.05*np.sin(i*3.),.004*np.cos(i*5.))@NORTH,bevel=.0008)
        m.slab(frame+[0.,0.,.030],(.95,1.12,.004),"black",axes=NORTH,bevel=.001)
        # Exhaust, up the wall and out over the roof, with soot down the sheet.
        self.kind(metal=.2); self.rail([(-2.92,1.95,front+.02),(-2.92,1.95,front-.10),(-2.92,2.02,front-.13),(-2.92,3.40,front-.13),(-2.92,3.52,front-.13)],.042,"scale",10); self.kind()
        # A lamp over the door that has not worked for years.
        self.kind(metal=.4); m.lathe([(.001,.0),(.060,-.004),(.095,-.050),(.102,-.090),(.098,-.090),(.088,-.050),(.001,-.020)],"painted",14,shape=lambda q:q+[-3.664,2.52,front-.17]); self.rail([(-3.664,2.52,front-.17),(-3.664,2.57,front-.15),(-3.664,2.58,front+.02)],.0095,"zinc",6)
        self.lit(.9)
        # Transfer switch.
        self.kind()
        box = np.array([-2.41,.921,12.55])
        m.slab(box,(1.06,1.46,.40),"cabinet",axes=EAST,bevel=.010)
        m.slab(box+[.02,.752,0.],(1.12,.46,.016),"painted",axes=[[0.,0.,-1.],[-1.,.10,0.],[.10,1.,0.]],bevel=.004)
        for k,z in enumerate((-.30,-.08,.16)): self.kind(metal=.4); self.rail([box+[.02,-.70,z],box+[.02,-1.30,z],box+[.02,-1.56,z]],(.040,.027,.040)[k],"zinc",10); self.kind()
        self.kind(metal=.4); self.rail([box+[-.05,.76,.20],box+[-.05,2.02,.20]],.027,"zinc",9); self.kind()
        m.slab(box+[.2025,.37,0.],(.761,.19,.0012),"clear",axes=EAST,bevel=.0004)
        self.lit(1.2)

    def poles(self,thin):
        """Cedar, with what the county and the telephone company hung on it."""
        m = self.m
        rng = np.random.default_rng(1961)
        before = None
        for i,x in enumerate((-7.7,-1.86,6.71)):
            foot = np.array([x,ASPHALT,17.84]); tall = 6.52
            h = np.linspace(0.,1.,9); lean = np.sin(np.pi*h)*rng.uniform(.03,.07); way = rng.uniform(0.,6.28)
            q = foot+np.c_[lean*np.cos(way),h*tall,lean*np.sin(way)]
            self.kind(); m.pose()
            m.pipe(q,mix(.163,.089,h),"cedar",13,v=(0.,2.))
            top = foot+UP*tall
            z = -.150
            m.slab(top+[0.,-.424,z],(1.893,.118,.092),"plank",axes=NORTH,bevel=.006)
            for s in (-1.,1.):
                a,b = np.array([s*.50,-.45,z-.050]),np.array([0.,-1.00,-.115])
                self.kind(metal=.4); m.slab(top+(a+b)*.5,(np.linalg.norm(a-b),.034,.007),"zinc",axes=np.array([unit(a-b),np.cross([0.,0.,-1.],unit(a-b)),[0.,0.,-1.]]),bevel=.001); self.kind()
            for dx in (-.834,-.48,.48,.834): insulator(m,top+[dx,-.24,z],9)
            wires = [np.array([dx,-.196,z]) for dx in (-.834,-.48,.48,.834)]
            if before is not None:
                for d in wires: wire(thin,before+d,top+d,.48+rng.uniform(-.05,.05),.0062)
                wire(thin,before+[0.,-1.305,-.12],top+[0.,-1.305,-.12],.83,.013); wire(thin,before+[0.,-1.55,-.12],top+[0.,-1.55,-.12],1.02,.008)
            if i==1:
                self.can(thin,top)
                # The drop to the switch in the shed.
                wire(thin,top+[-.10,-1.36,-.12],np.array([-2.46,2.95,12.75]),.42,.011,16)
            before = top
        self.lit(.6)

    def can(self,thin,top):
        """Twelve hundred volts down to what the station can use."""
        m = self.m
        at = top+[-.36,-1.16,-.10]
        self.kind(metal=.1); m.pose(at,turn(.9))
        m.lathe([(.004,-.470),(.200,-.470),(.216,-.458),(.220,-.440),(.220,.300),(.231,.304),(.231,.324),(.220,.330),(.160,.360),(.004,.374)],"painted",16,v=(.0,.10,.12,.14,.80,.82,.85,.87,.94,1.))
        self.kind()
        for s in (-1.,1.):
            old = m.within((s*.09,.36,0.),turn(0.,0.,-s*.28))
            m.lathe([(.030,-.02),(.036,.02),(.026,.03),(.034,.05),(.024,.06),(.031,.08),(.018,.095),(.012,.13),(.004,.135)],"glaze",7)
            m.frame = old
        m.pose()
        for y in (-.24,.24): m.slab(at+[.24,y,.04],(.14,.07,.06),"zinc",bevel=.004)
        for s,dx in ((-1.,-.834),(1.,-.48)): wire(thin,at+[s*.12,.48,0.],top+[dx,-.196,-.150],.05,.004,6)
        for k in (-1.,1.): wire(thin,at+[.05*k,.20,-.23],top+[.02,-1.305-.12*k,-.12],.12,.006,6)

    def build(self,thin):
        self.porch(); self.fence(thin); self.fuel(); self.power(); self.poles(thin)
        return self


def links(m,line,long,thick,rng):
    """Chain along a line, every second link turned."""
    way = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(line,axis=0),axis=1))]
    n = max(2,int(round(way[-1]/(long*.70))))
    at = np.stack([np.interp(np.linspace(0.,way[-1],n+1),way,line[:,k]) for k in range(3)],-1)
    for i in range(n):
        d = unit(at[i+1]-at[i]); side = unit(np.cross(d,[.13,.2,.97])); other = np.cross(d,side)
        t = (i%2)*np.pi*.5+rng.normal()*.15+.4
        x = side*np.cos(t)+other*np.sin(t); c = (at[i]+at[i+1])*.5; l,w = long*.32,long*.29
        m.pipe([c-d*l+x*w,c+d*l+x*w,c+d*long*.5,c+d*l-x*w,c-d*l-x*w,c-d*long*.5,c-d*l+x*w],thick,"scale",4,caps=False)


def strip_(thin,line,r,sway,rng):
    from orchard import strip
    n = len(line); k = np.linspace(0.,1.,n)
    strip(thin,line,r,k*sway,k*0.,rng.random(),np.ones(n))


def barbed(thin,a,b,rng):
    """Two wires twisted, and a knot of four points every hand."""
    f = np.linspace(0.,1.,9); sag = rng.uniform(.010,.045)
    q = a+(b-a)*f[:,None]-UP*(4.*f*(1.-f)*sag)[:,None]
    strip_(thin,q,np.full(9,.0021),0.,rng)
    if max(abs(a[0]),abs(b[0]))>8.: return
    long = np.linalg.norm(b-a)
    for t in np.arange(.08,1.,.150/long):
        c = np.array([np.interp(t,f,q[:,k]) for k in range(3)])
        for _ in range(2):
            d = unit(rng.normal(size=3)*[.45,1.,1.])*.016
            strip_(thin,np.stack([c-d,c+d]),np.full(2,.0012),0.,rng)


# Light.
def rows_of(p,n,uv,size):
    """Which place of the yard lies under each pixel of the light map."""
    at,normal = np.zeros((size,size,3),np.float32),np.zeros((size,size,3),np.float32)
    owner = np.full((size,size),-1,np.int32)
    q = uv*size-.5
    for k in range(0,len(p),3):
        a,b,c = q[k:k+3]
        lo = np.maximum(0,np.floor(np.min((a,b,c),0)).astype(int)); hi = np.minimum(size-1,np.ceil(np.max((a,b,c),0)).astype(int))
        if (hi<lo).any(): continue
        det = (b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if abs(det)<1e-12: continue
        X,Y = np.meshgrid(np.arange(lo[0],hi[0]+1),np.arange(lo[1],hi[1]+1))
        v = ((X-a[0])*(c[1]-a[1])-(c[0]-a[0])*(Y-a[1]))/det; w = ((b[0]-a[0])*(Y-a[1])-(X-a[0])*(b[1]-a[1]))/det; u = 1.-v-w
        # Half a pixel past the edge counts too, so that the picture can be read smoothly.
        reach = .75*max(np.hypot(*(b-a)),np.hypot(*(c-a)),np.hypot(*(c-b)))/abs(det)
        on = (u>-reach)&(v>-reach)&(w>-reach)
        sure = (u>=0.)&(v>=0.)&(w>=0.)
        on &= sure|(owner[Y,X]<0)
        if not on.any(): continue
        u,v,w = (np.clip(t[on],0.,1.) for t in (u,v,w)); s = u+v+w; u,v,w = u/s,v/s,w/s
        at[Y[on],X[on]] = u[:,None]*p[k]+v[:,None]*p[k+1]+w[:,None]*p[k+2]
        normal[Y[on],X[on]] = u[:,None]*n[k]+v[:,None]*n[k+1]+w[:,None]*n[k+2]
        owner[Y[on],X[on]] = k//3
    return at,unit(normal.astype(float)),owner


def look_up(p,n,uv,albedo,solid):
    """Both lamps, the sky, and what the first of them does on its second and
    third way through the porch."""
    from embreex.mesh_construction import TriangleMesh
    at,normal,owner = rows_of(p,n,uv,LIGHT)
    on = owner>=0
    q,m = at[on].astype(float),normal[on]
    print("lit places",on.sum(),"of",on.size)
    shade = Shadow(); every = np.arange(len(p)).reshape(-1,3); shade.add(p,every[solid])
    # The flood, about where it stands at midnight.
    g = np.array([[-60.,-.24,-60.],[60.,-.24,-60.],[60.,-.24,60.],[-60.,-.24,60.]])
    shade.add(g,np.array([[0,1,2],[0,2,3]]))
    k = 6 if DRAFT else 40
    near = shade.lamp(q,m,PORCH,.045,k)
    far = shade.lamp(q,m,GATE,.13,k,4)
    sky,_ = shade.sky(q,m,3.,16 if DRAFT else 72)
    def direct(seen,lamp,x=q,y=m):
        d = lamp-x; r = np.linalg.norm(d,axis=1); return seen*np.maximum(0.,(d*y).sum(1)/r)/np.maximum(r*r,.02)
    first = direct(near,PORCH)
    held = np.zeros((LIGHT,LIGHT)); thrown = np.zeros(len(q))
    grey = albedo@[.27,.63,.10]
    rng = np.random.default_rng(12)
    corner = uv.reshape(-1,3,2)
    for turn_ in range(2):
        held[on] = first+thrown*np.pi
        total = np.zeros(len(q)); rays = 12 if DRAFT else 110
        for _ in range(rays):
            d = unit(m+unit(rng.normal(size=m.shape))*.999)
            got = shade.scene.run((q+m*.004+d*.002).astype(np.float32),d.astype(np.float32),output=True)
            hit = (got["geomID"]==0)&(got["tfar"]<12.)
            f = np.flatnonzero(solid)[got["primID"][hit]]
            u,v = got["u"][hit],got["v"][hit]
            w = corner[f,0]*(1.-u-v)[:,None]+corner[f,1]*u[:,None]+corner[f,2]*v[:,None]
            x,y = np.clip((w*LIGHT).astype(int),0,LIGHT-1).T
            total[hit] += held[y,x]*grey[f]/np.pi
        thrown = total/rays		# Radiance that comes in, averaged over the cosine.
    print("thrown back: brightest",thrown.max().round(4),"99 of 100 below",np.quantile(thrown,.99).round(4))
    out = np.zeros((LIGHT,LIGHT,4))
    out[on] = np.c_[near,far,np.sqrt(np.clip(thrown/THROWN,0.,1.)),sky]
    # Whoever reads between the islands should find the nearest of them.
    from scipy import ndimage
    j,i = ndimage.distance_transform_edt(~on,return_distances=False,return_indices=True)
    return out[j,i]


def hang(path,name,at):
    """Puts a node of a model where it belongs."""
    import json
    from struct import pack,unpack
    a = path.read_bytes()
    long = unpack("<I",a[12:16])[0]
    scene = json.loads(a[20:20+long])
    next(n for n in scene["nodes"] if n["name"]==name)["translation"] = np.round(at,5).tolist()
    meta = json.dumps(scene,separators=(",",":")).encode(); meta += b" "*(-len(meta)%4)
    rest = a[20+long:]
    path.write_bytes(pack("<4sIIII",b"glTF",2,20+len(meta)+len(rest),len(meta),0x4E4F534A)+meta+rest)


def main():
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = sheets()
    s.save("box_south")
    thin = Thin()
    job = South(s).build(thin)
    m = job.m
    weight = np.concatenate(job.weight)
    (p0,*_),f0 = m.arrays()
    # Only what is buried is left out. The yard is walked now, and its feet are seen.
    p,n,t,uv,colour,data = corners(m)
    faces = f0[np.linalg.norm(np.cross(p0[f0[:,1]]-p0[f0[:,0]],p0[f0[:,2]]-p0[f0[:,0]]),axis=1)>1e-9]
    w,solid = weight[faces].reshape(-1,2).T
    leaf = ((faces>=job.leaf.start)&(faces<job.leaf.stop)).reshape(-1)
    high = p[:,1].reshape(-1,3).max(1)>-.64
    keep = np.repeat(high,3)
    p,n,t,uv,colour,data,w,solid,leaf = (a[keep] for a in (p,n,t,uv,colour,data,w,solid,leaf))
    print("triangles",len(p)//3)
    # A place on the light map, by how much of the picture a piece will fill.
    where = unfold(p*w[:,None],.0022)
    c = s.colour[...,:3]; lin = np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
    mid = uv.reshape(-1,3,2).mean(1); albedo = lin[np.clip((mid[:,1]*1024).astype(int),0,1023),np.clip((mid[:,0]*1024).astype(int),0,1023)]
    light = look_up(p,n,where*[1.,-1.]+[0.,1.],albedo,solid[::3]>.5)
    noise = np.random.default_rng(8).random((LIGHT,LIGHT,1))
    a = np.clip(np.floor(light*255.+noise),0,255).astype(np.uint8)
    Image.fromarray(a,"RGBA").save(STORM/"box_south_light.png",optimize=True)
    def part(on,at):
        return Loose(p[on]-at,n[on],t[on],uv[on],np.c_[colour[on,:3],np.ones(on.sum())],np.c_[where[on,0],1.-where[on,1]]),data[on]
    ship(STORM/"box_south.glb",[(name,[("South",*part(on,at))]) for name,on,at in (("SouthYard",~leaf,0.),("ShedDoor",leaf,HINGE))])
    hang(STORM/"box_south.glb","ShedDoor",HINGE)
    write(STORM/"box_south_wires.glb",[("SouthWeave",job.weave)],[("SouthWires",thin)])


if __name__=="__main__": main()
