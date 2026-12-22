"""Single-pot service brewer and spare paper cups in counter space.

Run python3 tools/station/brewer.py with bpy, numpy and mitsuba installed.
The pot is cold during outages. This is separate from the dispatcher's cup.
"""
from math import pi, sin, cos, exp
from pathlib import Path
import sys
import bpy
from mathutils import Matrix, Vector as V

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
from task_chair import Piece, rr, export, settle

OUT=HERE.parents[1]/'game/world/brewer.glb'
iron=('323934',1,.41)
chrome=('bbb7a3',1,.26)
plate=('8d8771',1,.44)
stem=('5a4b38',1,.47)
nylon=('272520',0,.39)
shell=('3f403c',0,.43)
amber=('9c4517',0,.32)
vent=('131614',0,.58)
paper=('e6dbba',2,.69)
inside=('b7a887',2,.75)
print_ink=('415e59',2,.68)
strip=('906837',2,.72)
filter_paper=('d1c090',2,.81)
coffee=('4c2210',3,.19)
oil=('65441d',3,.18)
foam=('99642d',3,.3)
ring=('75321b',3,.52)
glass=('a0805f',6,.265)
rubber=('171a18',5,.71)


def finish(p):
    p.finish()
    mesh=bpy.data.objects[p.name].data
    uv=mesh.uv_layers.new(name='Service').data
    for face in mesh.polygons:
        # Wear is laid on each side by itself, in metres and upright.
        side=max(range(3),key=lambda k:abs(face.normal[k]))
        for index in face.loop_indices:
            x,zm,y=mesh.vertices[mesh.loops[index].vertex_index].co
            if p.name=='Carafe':
                u,v=.5+x/.212,(y-.067)/.176
            else:
                u,v=[(.37+zm,y),(x,y),(x,.61+zm)][side]
            uv[index].uv=(u,v)
    mesh.update()


def unit(p):
    # Folded side cheeks and the reservoir. The rear cable strain relief
    # is the last control point on the real wall flex.
    p.box((0,.029,0),(.332,.048,.344),nylon,.013)
    p.box((0,.048,0),(.331,.012,.338),iron,.005)
    p.box((0,.246,-.119),(.313,.405,.099),shell,.013)
    p.box((0,.204,-.064),(.294,.29,.014),plate,.004)
    p.lathe((-.045,.062,-.171),[(-.008,.008),(-.003,.013),(.008,.014)],rubber,12,'Z')
    for side in [-1,1]:
        for z in [-.122,.122]:
            p.lathe((side*.122,0,z),[(-.0024,.017),(.008,.018),(.012,.016)],rubber,12)
        p.box((side*.15,.196,-.059),(.012,.269,.036),nylon,.005)
        p.box((side*.157,.206,-.122),(.009,.236,.077),iron,.004)
        for i in range(9):
            p.box((side*.162,.24+i*.008,-.122),(.002,.004,.056),vent,.0007)
        p.box((side*.157,.393,-.014),(.019,.111,.307),shell,.006)
    p.box((0,.395,-.005),(.336,.12,.347),shell,.011)
    p.box((0,.392,.163),(.332,.099,.021),nylon,.008)
    p.box((0,.456,-.018),(.334,.018,.311),nylon,.007)
    p.box((0,.464,-.056),(.295,.008,.202),iron,.004)
    p.box((0,.468,-.008),(.239,.008,.025),nylon,.004)
    p.box((0,.339,.021),(.317,.015,.285),plate,.004)
    # Recessed amber pilot and a separate broad rocker.
    for x in [-.131,.131]:
        p.box((x,.39,.176),(.039,.048,.009),vent,.004)
    p.box((.131,.39,.183),(.027,.037,.009),nylon,.004,Matrix.Rotation(.229,3,'X'))
    p.box((.131,.396,.19),(.009,.002,.004),paper,.0006,Matrix.Rotation(.229,3,'X'))
    for x in [-.104,.104]:
        p.lathe((x,.365,.174),[(0,.003),(.002,.003)],plate,10,'Z')
    # Slotted cone filter, stopper and bent sliding handle.
    p.lathe((0,0,.035),[(.279,.026),(.282,.029),(.298,.067),(.326,.094),(.333,.103),(.337,.099)],nylon,32)
    for i in range(19):
        a=i*pi/9.5
        p.tube([(r*sin(a),y,.035+r*cos(a)) for r,y in [(.067,.297),(.092,.322),(.096,.329)]],.0015,shell)
    p.lathe((0,0,.035),[(.272,.012),(.28,.015)],rubber,14)
    p.box((0,.317,.134),(.106,.022,.032),nylon,.008)
    p.box((0,.319,.15),(.086,.011,.005),iron,.002)


def pot(p):
    d=.035
    p.lathe((0,0,d),[(.053,.124),(.057,.122),(.063,.114)],iron,40)
    p.lathe((0,0,d),[(.061,.115),(.063,.113),(.067,.11)],plate,40)
    p.lathe((0,0,d),[(.066,.105),(.069,.105)],vent,40)
    p.lathe((0,0,d),[(.068,.078),(.069,.083),(.077,.086),(.081,.085)],nylon,36)
    p.lathe((0,0,d),[(.08,.074),(.087,.083),(.101,.092),(.126,.097),(.139,.0975),(.14,.097)],coffee,40)
    p.lathe((0,0,d),[(.139,.094),(.1403,.097)],oil,40)
    # Fine bubbles and the rim left by the previous pot.
    for i in range(38):
        a=i*2*pi/38+.023*sin(i*4.7)
        r=.002+.0014*sin(i*2.7)
        p.lathe((.091*sin(a),.14,d+.091*cos(a)),[(0,r),(.0018,r*.79)],foam,6)
    p.lathe((0,0,d),[(.194,.092),(.196,.093),(.201,.09),(.222,.072),(.225,.071)],nylon,40)
    p.lathe((0,0,d),[(.192,.093),(.196,.094),(.198,.093)],chrome,40)
    p.lathe((0,0,d),[(.225,.074),(.231,.073),(.237,.068)],shell,40)
    p.lathe((0,0,d),[(.235,.073),(.242,.077),(.248,.076),(.251,.072)],nylon,36)
    p.lathe((0,0,d),[(.25,.072),(.252,.061),(.255,.042),(.256,.026),(.243,.015)],shell,36)
    # A tapered pouring beak, open at its upper lip.
    rows=[]
    for x,y,w,h in [(-.06,.231,.034,.013),(-.078,.24,.025,.011),(-.093,.249,.018,.007),(-.109,.253,.012,.003)]:
        rows.append([V((x,y+v,d+u)) for u,v in rr(w,h,.002)])
    p.skin(rows,nylon)
    # Thumb tab and heat-insulated handle, held off the glass.
    rows=[]
    for x,y,z,w,h in [(.069,.221,0,.019,.018),(.119,.216,.002,.018,.018),
                       (.145,.199,.006,.018,.018),(.148,.18,.008,.018,.015),
                       (.142,.148,.008,.017,.015),(.137,.121,.006,.018,.017),
                       (.13,.109,.006,.017,.016),(.118,.105,.004,.014,.011)]:
        rows.append([V((x+v if y<.21 else x,y if y<.21 else y+v,d+u+z)) for u,v in rr(w,h,.006)])
    p.skin(rows,nylon)
    p.box((.094,.239,d),(.051,.009,.036),nylon,.004)
    p.box((.097,.244,d),(.023,.003,.028),amber,.001)
    for i in range(5):
        p.box((.145+i*.001,.137+i*.009,d+.01),(.016,.0025,.025),shell,.001)
    cup=Piece('Carafe')
    cup.lathe((0,0,d),[(.076,.081),(.08,.086),(.094,.095),(.113,.101),(.135,.104),(.157,.103),(.175,.1),(.19,.095),(.199,.09)],glass,48)
    finish(cup)


def service(p):
    # Spare paper cups. Their dry, nested rims are distinct from the one
    # that can still be found beside the telephone.
    pos=V((-.34,-.0024,.196))
    def mouth(profile,coating):
        rings=[]
        for y,r in profile:
            rings.append([(pos.x+sin(a*pi/12)*r,pos.y+y,pos.z+cos(a*pi/12)*r) for a in range(24)])
        p.skin(rings,coating,False)
    p.lathe(pos,[(.043,.032),(.045,.031)],inside,24)
    mouth([(0,.032),(.003,.034),(.014,.034),(.096,.045),(.112,.046)],paper)
    for i in range(3):
        z=i*.016
        mouth([(.108+z,.045),(.111+z,.047),(.115+z,.047),(.116+z,.045)],paper)
        if i<2:
            mouth([(.115+z,.043),(.124+z,.045)],inside)
    # Open paper liner with a visible bottom. No drink in the spare stack.
    rows=[]
    for y,r in [(.148,.045),(.15,.044),(.149,.043),(.047,.032),(.045,.031)]:
        rows.append([(pos.x+sin(a*pi/12)*r,pos.y+y,pos.z+cos(a*pi/12)*r) for a in range(24)])
    p.skin(rows,inside,False)
    for y,h,r,c in [(.031,.005,.037,strip),(.039,.014,.038,print_ink),(.057,.003,.04,strip)]:
        rows=[]
        for v in [0.,h]:
            rows.append([(pos.x+sin(a*pi/12)*(r+.0006+.145*v),pos.y+y+v,pos.z+cos(a*pi/12)*(r+.0006+.145*v)) for a in range(24)])
        p.skin(rows,c,False)
    # A saucer with an already drained, pleated basket filter.
    c=V((-.236,-.0024,.14))
    p.lathe(c,[(.0,.041),(.002,.045),(.009,.061),(.011,.062),(.012,.06)],plate,28)
    rows=[]
    for y,r in [(.01,.018),(.012,.036),(.016,.044),(.033,.049),(.051,.049)]:
        row=[]
        for j in range(80):
            a=2*pi*j/80
            pinch=1.-.45*exp(-((a-1.13)/.54)**2)
            ripple=r+.0028*cos(20*a)+.0014*sin(9*a)
            x=c.x+sin(a)*ripple*pinch
            z=c.z+cos(a)*ripple
            row.append((x,c.y+.012+(y-.012)*(.87+.14*cos(4*a)+.21*sin(3*a)),z))
        rows.append(row)
    p.skin(rows,filter_paper,False)
    p.lathe(c,[(.011,.031),(.019,.033)],coffee,24)
    for i in range(23):
        a=2*pi*i/23
        p.lathe(c+V((.032*cos(a),0,.032*sin(a))),[(.014,.003),(.022,.002)],ring,6)


if __name__=='__main__':
    brewer=Piece('Coffee')
    unit(brewer)
    pot(brewer)
    service(brewer)
    finish(brewer)
    export(OUT)
    settle(OUT,reach=.09,near=.0016,turn=.5,clear=('Carafe',))
