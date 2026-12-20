"""Pressed county trousers and cardigan. Run from Blender with --factory-startup."""
import sys
from math import pi, sin, cos, exp, atan2
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import task_chair as shop
from task_chair import Piece,V,Matrix,ellipse

shop.paint.name='DispatchUniform'
slate=('303b3e',0,.92)
shadow=('162a2c',0,.92)
seam=('364748',0,.89)
wool=('2a3b3e',1,.88)
hem=('1d3133',2,.91)
trim=('37494b',2,.85)
button=('9d7446',3,.45)
eye=('d6ad77',3,.37)
boot=('2c2924',4,.55)
sole=('1b1917',4,.68)
thread=('655547',4,.71)


def trousers(part,side):
    # A single flowing tube from the compressed seat around the knee. The
    # nearer foot is drawn back slightly, with the crease riding higher.
    curve=[
        (.148,.515,.073,.044),(.119,.521,.095,.065),(.097,.523,.101,.078),
        (.067,.525,.104,.083),(.044,.526,.105,.084),(.024,.529,.107,.085),
        (.004,.532,.106,.087),(-.018,.53,.105,.086),(-.039,.532,.104,.086),
        (-.056,.529,.103,.085),(-.074,.526,.101,.084),(-.088,.525,.103,.082),
        (-.107,.521,.102,.081),(-.126,.519,.099,.08),(-.148,.517,.099,.079),
        (-.174,.515,.097,.077),(-.211,.514,.095,.076),(-.254,.512,.094,.074),
        (-.289,.509,.093,.075),(-.317,.502,.092,.077),(-.338,.498,.09,.082),
        (-.361,.49,.087,.084),(-.383,.481,.08,.086),(-.395,.471,.081,.085),
        (-.409,.457,.079,.078),(-.419,.444,.076,.074),(-.423,.426,.075,.068),
        (-.425,.408,.072,.073),(-.424,.384,.072,.078),(-.421,.356,.071,.079),
        (-.417,.321,.068,.075),(-.413,.283,.066,.074),(-.412,.249,.065,.071),
        (-.414,.206,.063,.072),(-.412,.175,.062,.072),(-.416,.153,.064,.075),
        (-.417,.129,.067,.074),(-.415,.118,.063,.071),(-.415,.11,.069,.073),
        (-.414,.103,.069,.07),(-.414,.099,.064,.067)]
    # Place intermediate cloth loops on the thigh and across the knee to
    # carry curved tension lines instead of a crease down every generator.
    smooth=[]
    for j,value in enumerate(curve):
        smooth.append((j,value))
        if j<28:
            row=zip(curve[max(j-1,0)],value,curve[j+1],curve[j+2])
            smooth.append((j+.5,tuple((9*(b+c)-a-d)*.0625 for a,b,c,d in row)))
    rings=[]
    line=[]
    stripe=[]
    for index,(j,(z,y,rx,ry)) in enumerate(smooth):
        lo=smooth[max(index-1,0)][1]
        hi=smooth[min(index+1,len(smooth)-1)][1]
        pitch=atan2(lo[1]-hi[1],lo[0]-hi[0])
        shift=.079+.047*min(1.,max(0.,-.088-z)*4.35)+.009*(side>0)
        k=min(1.,max(0.,-.042-z)*2.75)
        lift=.015*k*(side<0)*min(1.,(y-.1)*6)
        z+=k*(.038 if side<0 else -.017)
        center=V((side*shift,y+lift,z))
        long=V((0,cos(pitch),-sin(pitch)))
        row=[]
        for i in range(40):
            t=2*pi*i/40
            x,h=sin(t),cos(t)
            radius=1.+.012*sin(4*t+j*.32)+.009*cos(8*t-.4*j)
            # Diagonal stress wrinkles at the hip, behind the knee and at
            # the ankle break. Leave the central panel relatively flat.
            ripple=.071*sin(j*1.22+side*(3.21*x+.93*h)+.69*sin(3*t))
            radius+=ripple*(exp(-((j-11.)/5.)**2)+.73*exp(-((j-26.)/3.2)**2)+exp(-((j-36.)/3.4)**2))
            radius+=.031*sin(9*t+z*8)*exp(-((j-10)/6.)**2)
            # Skew the stress pleats across the tops of the thighs.
            r=j-11.+side*2.6*x+1.7*x*x
            wrinkle=.11*exp(-((r+.85)/.91)**2)-.101*exp(-((r-.17)/.53)**2)
            wrinkle+=.055*exp(-((r-1.01)/.5)**2)-.053*exp(-((r-2.11)/.68)**2)
            radius+=wrinkle*max(0.,h+.3*side*x)
            ridge=.0055*exp(-((x-.035+.026*sin(j*.32))/.097)**2)*max(0.,h)*exp(-((j-19.)/8.)**2)
            delta=V((x*rx,0,0))+long*(h*ry+ridge)
            row.append(center+delta*radius)
        rings.append(row)
        line.append(row[10*side]+V((side*.001,0,0)))
        stripe.append(row[10*side]-long*.002)
    part.skin(rings,slate)
    part.tube(line,.00135,shadow,5)
    part.tube(stripe,.00091,seam,5)
    # Fob pocket with a bound, slanted edge and a little bar tack.
    edge=[]
    for j in range(10,30):
        index=3.22+(j-10)*.18
        a=int(index)
        edge.append(rings[j][side*a].lerp(rings[j][side*(a+1)],index-a)+V((side*.0012,.0017,0)))
    part.tube(edge,.0031,shadow,6)
    part.tube([q+V((side*.001,.0025,-.002)) for q in edge],.00155,seam,6)
    part.tube([edge[-1]+V((side*d,.002,-.001)) for d in (-.003,.0,.003)],.0014,thread,5)
    return center


def brogue(part,side,at):
    basis=Matrix.Rotation(-side*.094,3,'Y')
    at=V((at.x,.0,at.z))
    def pt(x,y,z):
        return at+basis@V((x,y,z))
    def shoe(style,radii):
        rows=[]
        for y,rx,rz,off in radii:
            row=[]
            for k in range(24):
                x,z=ellipse(2*pi*k/24.,.72)
                row.append(pt(x*rx*(1.-z*.132),y,off+z*rz))
            rows.append(row)
        part.skin(rows,style)
    shoe(sole,[(.001,.047,.124,-.064),(.007,.051,.129,-.064),(.024,.052,.13,-.064)])
    shoe(boot,[(.022,.049,.127,-.064),(.041,.05,.125,-.064),(.061,.048,.116,-.061),
        (.071,.05,.09,-.033),(.095,.044,.061,-.003),(.131,.043,.056,.002),(.16,.039,.05,0)])
    for j in range(4):
        z=-.098+.013*j
        part.tube([pt(-.025,.073+.009*j,z),pt(0,.08+.009*j,z+.004),pt(.025,.073+.009*j,z+.006)],.0019,thread,5)


def pullover(p):
    # The wool hem gathers over the waistband and climbs into the lower
    # edge of the first-person lens, where the shoulders remain unseen.
    rings=[]
    rows=[(.531,.069,.174,.119),(.552,.072,.183,.124),(.568,.074,.187,.135),
          (.578,.079,.184,.130),(.595,.081,.18,.124),(.608,.082,.18,.125),
          (.621,.083,.185,.128),(.635,.089,.19,.13),(.649,.092,.191,.131),
          (.66,.097,.183,.127),(.67,.102,.176,.124),(.68,.105,.182,.124),
          (.701,.107,.177,.111),(.726,.113,.173,.108),(.754,.119,.175,.099),
          (.785,.124,.176,.097),(.823,.127,.173,.097),(.863,.132,.161,.089),
          (.908,.145,.145,.083),(.946,.157,.135,.078)]
    front=[]
    for j,(y,z,rx,rz) in enumerate(rows):
        row=[]
        for i in range(64):
            a=2*pi*i/64
            x,h=sin(a),-cos(a)
            fold=sin(8*a+j*.47)+.7*sin(15*a-.38*j)
            r=1.+.027*fold+.013*sin(23*a+.39*j)
            dip=.012*x-.006*sin(4*a)
            r+=.067*sin(4.4*x+j*1.55)*exp(-((j-10.)/4.)**2)
            r+=.029*sin(j*1.67+8*x)*exp(-((j-10)/4.3)**2)
            dip+=.01*sin(j*.47+a*1.81)*exp(-((j-11)/5.)**2)
            row.append(V((rx*x*r,y+dip,z+rz*h*r)))
        rings.append(row)
        front.append(row[0])
    p.skin(rings[:7],hem)
    p.skin(rings[6:],wool)
    for idx in [3,4]:
        p.tube(rings[idx],.0012,trim,5,loop=True)
    for i in [-1,1]:
        p.tube([q+V((i*.012,.0,-.00055)) for q in front],.0026,hem,6)
    for j in (8,13,16):
        p.lathe(front[j],[(.0,.004),(-.002,.0086),(-.005,.008),(-.006,.005)],button,16,'Z')
        p.lathe(front[j],[(.0,.004),(-.0058,.005),(-.0067,.0037)],eye,14,'Z')
        for side in [-1,1]:
            stitch=front[j]+V((side*.0015,0,-.0067))
            p.lathe(stitch,[(.001,.00112),(-.0001,.0011)],shadow,8,'Z')
        p.tube([front[j]+V((d,0,-.007)) for d in (-.0015,.0,.0015)],.00053,thread,6)


p=Piece("Uniform")
for s in [-1,1]:
    ankle=trousers(p,s)
    brogue(p,s,ankle)
pullover(p)
p.finish()
shop.export(shop.OUT.with_name('lap.glb'))
