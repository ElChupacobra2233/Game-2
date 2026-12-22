"""An older guest swivel at the coffee counter.

Run python3 tools/station/visitor.py with bpy, numpy and mitsuba installed.
Use the same metal shop methods as the operator's chair. The working front
is local positive Z. The seat turns about (0, .430, 0) in the assembled rig.
"""
from math import pi,sin,cos,exp,hypot
from pathlib import Path
import sys
import bpy
from mathutils import Vector as V, Matrix

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
from task_chair import Piece, rr, ellipse, export, settle

OUT=HERE.parents[1]/'game/world/visitor.glb'
nylon=('282a28',0,.57)
dark=('151819',0,.54)
iron=('414747',1,.53)
plate=('898575',1,.56)
bolt=('b0b1a5',1,.38)
rust=('775939',1,.58)
rubber=('161c1d',5,.82)
tweed=('35464b',2,.87)
piping=('212e32',3,.64)
thread=('777258',3,.87)
plastic=('252b2c',4,.53)
edge=('474231',4,.62)
spindle=('6e7976',1,.41)


def finish(p):
    p.finish()
    # UV0 carries the shop finish, UV1 a continuous cut of upholstery
    # across each pad. Projection follows the moving seat, never the room.
    mesh=bpy.data.objects[p.name].data
    coat=mesh.uv_layers.new(name='Cloth').data
    for face in mesh.polygons:
        for i in face.loop_indices:
            q=mesh.vertices[mesh.loops[i].vertex_index].co
            x,y,z=q.x,q.z,-q.y
            if p.name=='Guest' and y>.58:
                u,v=x+.113*z,y-.294*z
            else:
                u,v=x+.184*y,z+.168*y
            coat[i].uv=(u,1.-v)
    mesh.update()


def pedestal():
    p=Piece('Spindle')
    p.lathe((0,0,0),[(.062,.047),(.075,.063),(.108,.071),(.127,.055),(.137,.052)],nylon,24)
    p.lathe((0,0,0),[(.128,.049),(.168,.048),(.176,.043),(.286,.039),(.299,.037)],dark,24)
    for y in [.154,.226,.271]:
        p.lathe((0,y,0),[(0,.042),(.003,.047),(.009,.046),(.011,.042)],iron,18)
    p.lathe((0,0,0),[(.297,.03),(.381,.03)],spindle,24)
    p.lathe((0,0,0),[(.361,.035),(.377,.047),(.391,.047)],dark,18)
    for i in range(5):
        rot=Matrix.Rotation(i*2*pi/5,3,'Y')
        rows=[]
        for z,y,w,h in [(.037,.122,.031,.022),(.102,.115,.028,.019),(.226,.095,.022,.018),(.292,.09,.019,.017),(.311,.086,.017,.013),(.316,.085,.012,.009)]:
            rows.append([rot@V((x,y+v,z)) for x,v in rr(w,h,.004)])
        p.skin(rows,iron)
        for side in [-1,1]:
            p.tube([rot@V((side*w,y,z)) for z,y,w in [
                (.068,.137,.018),(.175,.119,.017),(.245,.107,.012),(.288,.106,.011)]],.0022,dark)
        c=rot@V((0,0,.298))
        p.lathe(c,[(.043,.012),(.055,.017),(.068,.018),(.079,.015)],plate,12)
        # One seized caster is almost perpendicular to the others.
        hinge=Matrix.Rotation(i*2*pi/5+(.862 if i==3 else .104*sin(i*71.)),3,'Y')
        p.box(c+hinge@V((0,.045,.007)),(.023,.029,.056),nylon,.005,hinge)
        for side in [-1.,1.]:
            for part,style in [([(.007,.027),(.011,.032),(.024,.032),(.027,.028)],rubber),
                                ([(.026,.019),(.028,.017)],nylon),([(.028,.006),(.029,.007)],plate)]:
                rings=[]
                for x,r in part:
                    rings.append([c+hinge@V((side*x,.032+sin(a*pi/7)*r,.013+cos(a*pi/7)*r)) for a in range(14)])
                p.skin(rings,style)
    finish(p)


def cushion(p):
    p.box((0,.401,-.012),(.342,.052,.343),dark,.008)
    p.box((0,.381,-.041),(.22,.049,.176),iron,.006)
    p.lathe((-.102,.347,-.02),[(0,.038),(.021,.039),(.029,.035)],nylon,18)
    p.tube([(.079,.385,.009),(.127,.373,.029),(.198,.341,.052),(.237,.34,.062)],.005,spindle,8)
    p.box((.233,.341,.062),(.072,.018,.032),dark,.006)
    def pad(r,y,t):
        u,v=ellipse(t,.824)
        x=.273*r*u*(1.+.043*v)
        z=.257*r*v+.002
        dip=exp(-((x/.176)**2+((z+.032)/.198)**2))
        wrinkle=.0023*sin(20.*t+61.*y)+.0012*sin(39.*t)
        groove=exp(-((abs(x)-.17)/.006)**2)
        lifted=(y-.407)/.12
        y+=(-.024*dip-.005*groove+.005*abs(u)**3-.012*max(v,0.)**3)*lifted
        y+=wrinkle*r**3
        return V((x,y,z))
    def ring(r,y): return [pad(r,y,k*pi/28) for k in range(56)]
    p.skin([ring(r,y) for r,y in [(.52,.391),(.86,.394),(.935,.403),(.953,.417),(.94,.424)]],nylon)
    p.skin([ring(r,y) for r,y in [(.923,.419),(.974,.43),(.996,.456),(1.,.473),(.992,.49),(.946,.511),(.853,.521),(.767,.524),(.671,.527),(.564,.529),(.456,.53),(.34,.532),(.22,.534),(.104,.534)]],tweed)
    p.tube(ring(.994,.487),.0026,piping,6,True)
    p.tube(ring(.953,.412),.0021,iron,5,True)
    p.tube(ring(.98,.433),.0021,piping,5,True)


def back(p):
    rows=[]
    for y,z in [(.38,-.067),(.382,-.219),(.404,-.263),(.459,-.276),(.556,-.287),(.64,-.293),(.805,-.304)]:
        rows.append([V((x,y,z+d)) for x,d in rr(.042,.011,.004)])
    p.skin(rows,iron)
    p.box((0,.762,-.306),(.139,.137,.025),nylon,.012)
    for x in [-.041,.041]:
        for y in [.722,.799]:
            p.lathe((x,y,-.32),[(-.003,.005),(.005,.006)],plate,10,'Z')
    p.lathe((0,.584,-.304),[(-.021,.024),(-.018,.029),(.012,.029)],nylon,18,'Z')
    p.lathe((0,.584,-.326),[(-.002,.009),(.005,.011)],plate,10,'Z')

    def point(s,depth,t):
        u,v=ellipse(t,.862)
        x=.262*s*u*(1.+.025*v)
        y=.814+.179*s*v
        d=.015*exp(-((abs(x)-.143)/.007)**2)*max(0.,depth/.065)
        z=-.241+depth-.151*(y-.814)+.044*(x/.262)**2-d
        z+=.0022*s*s*sin(t*22.+.27*y)
        return V((x,y,z))
    def ring(s,depth): return [point(s,depth,k*pi/32) for k in range(64)]
    p.skin([ring(s,z) for s,z in [(.11,-.056),(.7,-.053),(.876,-.046),(.951,-.038),(.994,-.023),(.999,-.014),(.978,.001)]],plastic)
    p.skin([ring(s,z) for s,z in [(.959,-.006),(.988,.007),(.997,.022),(.978,.038),(.915,.053),(.818,.061),(.735,.064),(.64,.066),(.524,.069),(.414,.071),(.308,.071),(.194,.07),(.086,.071)]],tweed)
    p.tube(ring(.998,.017),.0028,piping,6,True)
    p.tube(ring(.985,.035),.0017,piping,6,True)
    p.tube(ring(.991,-.026),.0019,iron,6,True)
    # A few loose stitches where the missing piping revealed the old seam.
    for i in range(15):
        a=1.92+.028*i
        p.tube([point(.987,.035,t) for t in (a,a+.011)],.00149,thread,5)
    for side in [-1.,1.]:
        for t in [1.16,2.11]:
            pos=point(.759,-.055,t*side)
            p.lathe(pos,[(0.,.006),(.011,.008)],nylon,10,'Z')


def arms(p):
    for k in [-1.,1.]:
        rows=[]
        for x,y,w,d in [(.069,.391,.01,.042),(.206,.394,.012,.047),(.25,.411,.011,.048),(.273,.451,.013,.045),
                         (.278,.534,.013,.042),(.278,.604,.012,.045),(.274,.654,.011,.061)]:
            if x<.223:
                row=[V((x*k,y+v,z)) for v,z in rr(w,d,.005)]
            else:
                row=[V((x*k-k*v,y,z)) for v,z in rr(w,d,.005)]
            rows.append(row)
        p.skin(rows,iron)
        p.box((.277*k,.644,.004),(.036,.018,.244),nylon,.006)
        rows=[]
        for z,h,w,r in [(-.151,.656,.019,.007),(-.144,.662,.027,.015),(-.103,.666,.032,.019),(-.041,.668,.033,.02),
                        (.058,.665,.031,.021),(.139,.662,.033,.019),(.163,.661,.029,.016),(.17,.661,.02,.006)]:
            rows.append([V((.273*k+x,h+y,z)) for x,y in rr(w,r,.72*r)])
        p.skin(rows,plastic)
        for z in [-.08,.089]:
            p.lathe((.273*k,0,z),[(.633,.005),(.643,.006)],plate,10)
        # Discoloured patch where a watchband caught the left arm.
        if k<0.:
            p.tube([(-.296,.679,.066),(-.297,.679,.073),(-.293,.681,.106)],.0016,edge)


def visitor():
    p=Piece('Guest')
    cushion(p)
    back(p)
    arms(p)
    # All orientations stay inside the off-camera turn and the existing
    # clearance envelope. No change to the collision or pivot is needed.
    assert max(hypot(v.x,v.z) for v in p.pts)<.369
    assert max(v.y for v in p.pts)<.998
    assert min(v.y for v in p.pts)>.292
    finish(p)


if __name__=='__main__':
    pedestal()
    visitor()
    export(OUT)
    settle(OUT,near=.0015,turn=.46)
