"""Build the Bellwether county patrol sedan from measured sections in metres.

Run with python tools/storm/sedan/build.py. Uses only NumPy, the standard library
and the game's model shop. Vehicle +Z is forward, +Y is up, wheels touch Y=0.
"""
from collections import defaultdict
import json
from math import cos, sin, pi
from pathlib import Path
import struct
import sys

import numpy as np

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools" / "desk"))
import model as m
from model import solid, cylinder, frame, rot_x, rot_y, rot_z, rope, surface, joins, unit

# Paint and weather are driven independently in the station. The materials keep
# their vertex tints and their job names for both the imported and runtime mesh.
NAVY = ("182736", "Paint")
DARK = ("0e1923", "Paint")
IVORY = ("dedfd8", "Paint")
GLASS = ("132434", "Glass")
MIRROR = ("627789", "Glass")
SEAL = ("0e1318", "Rubber")
TIRE = ("1e2227", "Rubber")
TREAD = ("15181c", "Rubber")
CAVITY = ("070a0e", "Rubber")
CHROME = ("c7cdd0", "Chrome")
SATIN = ("8d9aa2", "Chrome")
STEEL = ("576067", "Metal")
WHEEL = ("282e32", "Metal")
INK = ("152130", "Livery")
GOLD = ("be8d3e", "Livery")
LIGHT_GOLD = ("edbe5c", "Livery")
ETCH = ("765021", "Livery")
PLATE = ("d2dbda", "Plate")
STAMP = ("142937", "Plate")
RUBY = ("5f101a", "Paint")
RED = ("fc2623", "Tail")
RETURN = ("a3141c", "Tail")
HOT = ("ff7662", "Tail")
AMBER = ("ffa347", "Marker")
LAMP = ("ffffff", "Headlamp")
AZURE = ("153978", "Beacon")
GARNET = ("922131", "Beacon")
SIDES = (-1, 1)
AXLES = (-1.474, 1.448)
TIRE_R = .343
WELL_R = .386
BELT_Z = [-2.465, -2.20, -1.425, -.24, .94, 1.42, 2.12, 2.462]
BELT_Y = [.912, .941, .949, .932, .907, .896, .863, .804]
FENDER_Z = [-2.465, -2.445, -2.406, -2.351, -2.23, -2.10, -1.474,
             -.58, .2, 1.448, 2.02, 2.19, 2.327, 2.402, 2.44, 2.462]
FENDER_X = [.882, .917, .943, .956, .968, .976, .982,
            .973, .974, .982, .970, .961, .944, .928, .907, .874]


def box(center, size, mat, chamfer=.004, rot=m.I, segments=1, **kw):
    solid(center, size, mat, chamfer, rot=rot, segments=segments, fillets=1, **kw)


def rod(points, radius, mat, sides=5):
    rope(points, radius, mat, sides)


def unit_grid(vertices, mat, outward):
    """Orient quads and compute smooth normals across unequally spaced sections."""
    v = np.asarray(vertices, dtype=float)
    du = unit(np.diff(v, axis=1))
    dv = unit(np.diff(v, axis=0))
    du = np.concatenate((du[:, :1], du[:, :-1]+du[:, 1:], du[:, -1:]), axis=1)
    dv = np.concatenate((dv[:1], dv[:-1]+dv[1:], dv[-1:]), axis=0)
    n = unit(np.cross(dv, du))
    f = joins(*v.shape[:2], False)
    if np.sum(n @ outward) < 0:
        f = f[:, ::-1]
        n *= -1
    assert np.linalg.norm(n, axis=-1).min() > .99
    surface(v, n, f, mat)


def patch(fn, us, vs, mat, normal):
    unit_grid([[fn(u, v) for u in us] for v in vs], mat, normal)


def span(n):
    return np.linspace(0., 1., n + 1)


def belt(z):
    return np.interp(z, BELT_Z, BELT_Y)


def width(z):
    return np.interp(z, FENDER_Z, FENDER_X)


def flank(y, z):
    # A shallow waist under the glazing, sharp highlight along the shoulders,
    # second crease through the belt protector and a rolled-under sill.
    top = belt(z)
    roll = np.interp(y, [.215, .23, .266, .37, .476, .524, .543, .580, .643,
                         top-.119, top-.079, top-.045, top-.019, top],
                     [-.077, -.060, -.040, -.019, -.008, -.006, -.011, -.008,
                      -.004, .0, -.003, -.009, -.018, -.046])
    return width(z) + roll


def side_point(side, y, z, offset=0):
    return side*(flank(y,z)+offset), y, z


def deck(u, z):
    # Rounded longitudinal crown with a pair of pressed reveal lines.
    w = flank(belt(z), z)
    v = abs(u)
    press = .011 * np.interp(v, [0., .39, .50, .61, .70, .845, .948, 1.],
                              [.42, .42, .94, 1., .17, .0, -.25, 0.])
    pattern = np.interp(z, [-2.46,-2.,-1.61,.86,1.35,2.46], [.05,.48,0.,0.,1.,.43])
    return u*w, belt(z) + .038*(1.-v*v) + pattern*press, z


def arch(yaw, center, radius=WELL_R):
    return TIRE_R+radius*sin(yaw), center+radius*cos(yaw)


def side_columns():
    columns = [(z, .216) for z in FENDER_Z if z < AXLES[0]-WELL_R or z > AXLES[1]+WELL_R]
    columns.extend((z, .216) for z in np.linspace(-1.065,1.035,18))
    for center in AXLES:
        columns.extend((z, y) for y,z in [arch(a, center) for a in np.linspace(0., pi, 23)])
        columns.extend([(center-WELL_R-.012,.216), (center+WELL_R+.012,.216)])
    return sorted(columns)


def body():
    cols = side_columns()
    us = [-1.,-.965,-.845,-.70,-.61,-.50,-.39,0.,.39,.50,.61,.70,.845,.965,1.]
    patch(deck, us, [z for z,_ in cols], NAVY, (0,1,0))
    # One continuous skin from the trunk lip to the grille. Each lower column
    # lands on the actual wheel aperture rather than hiding the tire under a box.
    for side in SIDES:
        def vertical(z, base):
            y = belt(z)
            points = [.216,.23,.266,.37,.476,.524,.543,.580,.643,y-.119,y-.079,y-.045,y-.019,y]
            return [side_point(side,base+(p-.216)*(y-base)/(y-.216),z) for p in points]
        unit_grid([vertical(z,base) for z,base in cols], NAVY, (side,0,0))
        for center in AXLES:
            ys = [(.216,center+WELL_R+.012)]
            ys.extend(arch(a,center) for a in np.linspace(0.,pi,23))
            ys += [(.216,center-WELL_R-.012)]
            edge = [side_point(side,y,z) for y,z in ys]
            unit_grid([edge,[(side*.701,y,z) for y,z in ys]], CAVITY, (0,-1,0))
            rear = [(side*.701,TIRE_R,center)] + [(side*.701,y,z) for y,z in ys]
            index = np.array([(0,i,i%len(ys)+1) for i in range(1,len(rear))])
            surface(rear,[(side,0.,0.)]*len(rear),index[:,::-1] if side>0 else index,CAVITY)
            # Rolled lip shows as a single wet line above the water.
            rod([(x+.001*side,y,z) for x,y,z in edge],.009,NAVY,7)
            rod([(x-.004*side,y-.004,z) for x,y,z in edge],.006,SEAL,5)
        box((side*.897,.228,-.014),(.091,.054,2.076),DARK,.016)
        box((side*.935,.24,-.014),(.009,.012,2.078),SATIN,.003)
    box((0,.257,-.002),(1.53,.136,4.67),CAVITY,.037)


def side_cabin(side, u, v, raise_x=0.):
    # Rear and front glass edges move inward at different rates. Preserve the
    # broad parcel shelf and long windscreen of an early nineties fleet sedan.
    z0 = -1.584 + 2.650*u
    z1 = -.959 + 1.277*u
    x0, y0, _ = deck(1., z0)
    x1 = .677 + .018*sin(u*pi)
    y1 = 1.325 + .033*u + .029*sin(pi*u)
    x = (1.-v)*x0 + v*x1 + .036*sin(pi*v) + raise_x
    z = (1.-v)*z0+v*z1
    y = (1.-v)*y0+v*y1+.009*sin(v*pi)
    return side*x, y, z


def screen(end, u, v):
    x, y, z = side_cabin(1, 0 if end<0 else 1, v)
    crown = 1.-u*u
    lip = .157 if end<0 else .124
    z += end*(lip*(1.-v)+.082*v+.012*sin(v*pi))*crown
    y += (belt(z) - belt(z - end*lip*crown))*(1.-v)
    y += (.038*(1.-v) + .051*v + .012*sin(v*pi))*crown
    return x*u, y, z


def roof(u, v):
    x, y, z = side_cabin(1, v, 1.)
    x *= u
    z += (2*v-1.)*.082*(1.-u*u)
    y += .051*(1.-u*u)
    return x, y, z


def glazing():
    us = np.linspace(-1.,1.,17)
    spans = span(10)
    patch(roof, us, spans, NAVY, (0,1,0))
    for end in SIDES:
        patch(lambda u,v:screen(end,u,v), us, span(6), GLASS, (0,1,end))
        for v in (0.,1.):
            rod([screen(end,u,v) for u in us], .019, SEAL, 7)
            rod([screen(end,u,v) for u in us], .009, SATIN, 6)
        for side in SIDES:
            rod([screen(end,side,v) for v in spans], .034,
                IVORY if end<0 else NAVY, 7)
            rod([screen(end,.966*side,v) for v in spans], .012, SEAL, 6)
    for side in SIDES:
        patch(lambda u,v:side_cabin(side,u,v), span(16), span(8), IVORY, (side,0,0))
        # Ivory C pillar, central B pillar, a small fixed quarter window and
        # a separate rear door shut line. Rubber sits proud of the bright edge.
        def glass(u,v):
            return side_cabin(side,u,v,.008)
        def window(rear):
            def pane(t,v):
                rounded = np.interp(v,[.028,.071,.124,.76,.858,.901,.925],
                                     [.011,.002,0.,0.,.008,.019,.051])
                split = .501+.071*v
                left = (.132-.044*v+rounded) if rear else split+.013+rounded*.6
                right = (split-.012-rounded*.58) if rear else (.972-.034*v-rounded)
                return glass(left*(1.-t)+right*t,v)
            rows = [.028,.071,.124,.32,.54,.76,.858,.901,.925]
            patch(pane, span(8), rows, GLASS, (side,.35,0))
            for t in [0.,1.]:
                rod([pane(t,v) for v in rows], .014, SEAL, 6)
            for v in [rows[0],rows[-1]]:
                rod([pane(t,v) for t in span(9)], .014, SEAL, 6)
        patch(lambda t,v:glass(.5+.071*v+.052*(t-.5),v),
              [0.,1.],[.023,.28,.6,.79,.93], SEAL,(side,0,0))
        window(True)
        window(False)
        # The bar is slanted relative to the B pillar and across the rear pane.
        rod([side_cabin(side,.233-.027*v,v,.012) for v in np.linspace(.05,.91,9)],.009,SEAL)
        rod([side_cabin(side,u,1.,.005) for u in span(16)],.012,SATIN)
        rod([side_cabin(side,u,.0,.015) for u in span(16)],.015,SEAL,6)
        rod([side_cabin(side,u,.033,.016) for u in span(16)],.005,CHROME,6)
    # Copper heating elements cross the angled rear glass.
    for v in np.linspace(.165,.812,8):
        rod([(x,y+.001,z-.001) for x,y,z in [screen(-1,u,v) for u in us*.945]],
             .0013,("3a3733","Metal"),4)
    for offset in [-.85,.17]:
        blade = [screen(1,u,.079+.036*(u-offset)) for u in np.linspace(offset,offset+.683,10)]
        rod([(x,y+.01,z+.01) for x,y,z in blade],.009,SEAL,5)
        x,y,z = screen(1,offset+.37,.09)
        rod([(x,y+.015,z+.015),(x-.286,y-.025,z+.113)],.008,STEEL,5)
    # A pair of washer jets on the cowl.
    for u in [-.47,.47]:
        x,y,z = deck(u,1.271)
        box((x,y,z),(.032,.019,.045),SEAL,.007)


def door(side, front):
    # The rear leading edge curls around the wheel rather than cutting through it.
    def panel(u,v):
        middle = -.214-.039*(1.-v)
        if front:
            left = middle+.005
            right = .984 + .018*v - .016*sin(v*pi)
        else:
            left = np.interp(v,[0.,.12,.24,.4,.56,.73,1.],
                             [-1.051,-1.057,-1.071,-1.085,-1.130,-1.214,-1.240])
            right = middle-.005
        z = left + u*(right-left)
        y = .268 + v*(belt(z)-.268)
        return side_point(side,y,z,.006)
    rows = [0.,.044,.084,.193,.309,.382,.405,.432,.512,.58,.686,.794,.88,.925,.965,1.]
    patch(panel, span(10), rows, IVORY, (side,0,0))
    for u in (0.,1.):
        rod([panel(u,v) for v in rows],.0045,SEAL,4)
    rod([panel(t,0.) for t in span(7)],.006,SEAL,4)
    # Flush recessed handle with a narrow insert and a round key cylinder.
    z = -.002 if front else -.988
    y = belt(z)-.115
    x = side*(flank(y,z)+.009)
    box((x,y,z),(.013,.074,.201),SEAL,.006)
    box((x+side*.009,y+.009,z),(.014,.034,.160),WHEEL,.005)
    box((x+side*.015,y+.018,z),(.009,.009,.143),SATIN,.003)
    if front:
        cylinder((x+side*.002,y-.057,z),.014,.019,CHROME,.002,rot_z(pi*.5),12)
        box((x+side*.012,y-.057,z),(.003,.013,.003),CAVITY,.001)


def trim():
    for side in SIDES:
        door(side, True)
        door(side, False)
        # Continuous bumper rub strips including the narrow part aft of each wheel.
        for a,b in [(-2.45,-1.859),(-1.082,1.066),(1.844,2.45)]:
            zs = np.linspace(a,b,max(4,int((b-a)*9)))
            def band(v,z):
                y = .419+.055*v
                offset = np.interp(v,[0.,.12,.28,.79,.94,1.],[.010,.023,.026,.026,.021,.010])
                return side_point(side,y,z,offset)
            patch(band,[0.,.12,.28,.79,.94,1.],zs,SEAL,(side,0,0))
            rod([side_point(side,.449,z,.027) for z in zs],.006,SATIN)
            rod([side_point(side,.473,z,.018) for z in zs],.003,GOLD,4)
        # Wet pinstripe, trunk cut, filler flap and hood shut lines.
        for a,b in [(-2.370,-1.247),(1.015,2.36)]:
            rod([side_point(side,belt(z)-.125,z,.004) for z in np.linspace(a,b,13)],
                .004,SATIN,4)
        for a,b,edge in [(-2.461,-1.602,.817),(1.163,2.46,.754)]:
            rod([deck(side*edge,z) for z in np.linspace(a,b,14)],.0046,SEAL,5)
        # Side mirror with a tapered arm, a cast cap and recessed silver face.
        p1 = side_cabin(side,.921,.109,.008)
        p2 = (side*1.016,.974,.893)
        rod([p1,p2],.029,SEAL,7)
        with frame(p2,rot_y(-side*.22)):
            box((0.,0.,0.),(.181,.118,.132),DARK,.035,segments=4)
            box((0.,0.,-.042),(.174,.111,.06),SEAL,.027,segments=3)
            box((0.,0.,-.064),(.150,.089,.023),MIRROR,.011,segments=3)
            rod([(side*.082,.019,-.024),(side*.077,.047,.021),
                 (side*.029,.059,.044),(-side*.064,.053,.035)],.003,SATIN)
    rod([side_point(1,.719+.064*sin(t),-2.023+.068*cos(t),.0015)
         for t in np.linspace(0.,2*pi,21)],.0027,SEAL,4)


# A municipal stencil drawn directly in the enamel. Each narrow facet follows
# the curvature of its panel. All strokes below are original outlines.
STENCIL = {
    "S":[[(.91,.78),(.85,.925),(.67,.99),(.24,.99),(.09,.88),(.09,.67),
          (.23,.56),(.71,.45),(.90,.35),(.90,.12),(.71,.01),(.25,.01),(.10,.10),(.08,.24)]],
    "H":[[(.10,.0),(.10,1.)],[(.90,.0),(.90,1.)],[(.09,.50),(.91,.50)]],
    "E":[[(.95,.99),(.10,.99),(.10,.01),(.96,.01)],[(.10,.52),(.80,.52)]],
    "R":[[(.10,0.),(.10,.99),(.66,.99),(.88,.88),(.88,.64),(.72,.53),(.10,.53)],
         [(.52,.52),(.94,.0)]],
    "I":[[(.07,.99),(.93,.99)],[(.50,.99),(.50,.01)],[(.07,.01),(.93,.01)]],
    "F":[[(.95,.99),(.10,.99),(.10,0.)],[(.10,.52),(.76,.52)]],
    "B":[[(.10,.01),(.10,.99),(.69,.99),(.86,.88),(.86,.65),(.69,.53),(.1,.53)],
         [(.69,.53),(.91,.39),(.91,.13),(.73,.01),(.10,.01)]],
    "W":[[(.02,1.),(.19,.01),(.33,.01),(.50,.62),(.67,.01),(.81,.01),(.98,1.)]],
    "-":[[(.16,.51),(.84,.51)]],
    "2":[[(.09,.76),(.09,.88),(.24,.99),(.71,.99),(.88,.87),(.88,.70),
          (.10,.12),(.10,.01),(.93,.01)]],
    "6":[[(.90,.81),(.83,.93),(.64,.99),(.37,.99),(.12,.80),(.10,.22),
          (.24,.03),(.69,.01),(.89,.13),(.89,.41),(.73,.55),(.35,.55),(.11,.41)]],
}


def graphic(mapping, points, mat):
    verts = np.asarray([mapping(x,y) for x,y in points])
    n = unit(np.cross(verts[1]-verts[0],verts[2]-verts[0]))
    faces = [(0,i-1,i) for i in range(2,len(verts))]
    surface(verts,np.tile(n,(len(verts),1)),faces,mat)


def disk(mapping, x, y, r, mat, count=24):
    graphic(mapping,[(x+r*cos(t),y+r*sin(t)) for t in np.arange(count)*2*pi/count],mat)


def lettering(mapping, text, center, height, pitch, weight, mat):
    width = pitch-weight-.018*height
    for i, letter in enumerate(text):
        x0 = center[0]+pitch*(i-.5*(len(text)-1))-.5*width
        y0 = center[1]-height*.5
        for path in STENCIL[letter]:
            pts = [(x0+width*x, y0+height*y) for x,y in path]
            for (x1,y1),(x2,y2) in zip(pts,pts[1:]):
                nx,ny = unit(np.array([y1-y2,x2-x1]))*(.5*weight)
                graphic(mapping,[(x1-nx,y1-ny),(x2-nx,y2-ny),
                                 (x2+nx,y2+ny),(x1+nx,y1+ny)],mat)
            # Tiny bevels on each painted join keep the curves solid at an angle.
            for x,y in pts:
                disk(mapping,x,y,weight*.50,mat,6)


def badge(side):
    # Facing either front door, positive local X is the viewer's right.
    def on_door(lift):
        return lambda x,y:(side*(.976+lift),.666+y,.410-side*x)
    # Dark keyline, gold border, five studs, stamped center and an evergreen seal.
    for inset,mat,depth in [(0.,INK,.011),(.023,GOLD,.014)]:
        a0 = pi*.5
        points = [(.204-inset if k%2==0 else .093-inset*.46,
                   a0+k*pi/5) for k in range(10)]
        for k in range(10):
            x1,y1 = points[k]
            x2,y2 = points[(k+1)%10]
            graphic(on_door(depth),[(0.,0.),(x1*cos(y1),x1*sin(y1)),(x2*cos(y2),x2*sin(y2))],mat)
        for r,t in points[::2]:
            disk(on_door(depth),.188*cos(t),.188*sin(t),.016 if inset==0. else .011,mat,10)
    for r,paint,d in [(.085,ETCH,.017),(.078,LIGHT_GOLD,.020),(.065,ETCH,.023),(.061,GOLD,.025)]:
        disk(on_door(d),0.,0.,r,paint)
    for y in [.036,.017,-.003]:
        w = .026-y*.30
        graphic(on_door(.027),[(-w,y-.023),(w,y-.023),(0.,y+.012)],INK)
    graphic(on_door(.028),[(-.004,-.042),(.004,-.042),(.004,.0),(-.004,.0)],INK)
    lettering(lambda x,y:side_point(side,y,-.653-side*x,.012),
              "SHERIFF",(0.,.688),.116,.108,.023,INK)
    lettering(lambda x,y:side_point(side,y,-1.750-side*x,.009),
              "26",(0.,.761),.056,.058,.009,GOLD)


def wheel(side, axle):
    # Section edges turn over the full sidewall to meet the steel bead seat.
    # Tire grooves are geometry so they take the reflection at the flood line.
    def lathe(profile, mat, count=40):
        a, r = np.asarray(profile).T
        theta = np.arange(count)*2*pi/count
        ct, st = np.cos(theta), np.sin(theta)
        x = side*(.845+a)
        vert = np.stack(np.broadcast_arrays(x[:,None],TIRE_R+r[:,None]*ct,axle+r[:,None]*st),-1)
        direction = unit(np.diff(np.asarray(profile),axis=0))
        tangent = unit(np.vstack((direction[:1],direction[:-1]+direction[1:],direction[-1:])))
        da,dr = tangent.T
        norm = np.stack(np.broadcast_arrays(-side*dr[:,None],da[:,None]*ct,da[:,None]*st),-1)
        indices = joins(len(a),count)
        surface(vert,norm,indices[:,::-1] if side>0 else indices,mat)
    lathe([(-.097,.201),(-.111,.252),(-.105,.312),(-.093,.334),(-.079,.341),
           (-.058,.342),(-.055,.336),(-.050,.336),(-.048,.343),
           (-.006,.343),(-.004,.336),(.004,.336),(.006,.343),
           (.048,.343),(.050,.336),(.055,.336),(.058,.342),
           (.079,.341),(.093,.334),(.105,.316),(.114,.282),(.114,.260),
           (.111,.238),(.102,.221),(.094,.205)],TIRE)
    lathe([(.112,.293),(.114,.290),(.114,.284),(.112,.281)],TREAD)
    lathe([(.111,.248),(.114,.245),(.113,.242),(.111,.240)],TREAD)
    lathe([(.092,.211),(.103,.213),(.109,.208),(.108,.202),(.098,.197),
           (.082,.189)],SATIN)
    lathe([(-.092,.202),(.067,.201),(.082,.192),(.071,.178),(.095,.149),
           (.097,.119),(.080,.106),(.079,.058)],WHEEL)
    # Elongated vent holes meet the pressed disk at the same slope as the rim.
    for t in np.arange(12)*pi/6:
        def slot(x,y):
            angle=t+y*1.44
            r=.159+x
            return side*(.09-.82*x),TIRE_R+r*cos(angle),axle+r*sin(angle)
        def shape(r1,r2,step):
            angle = np.arange(10)*step*2*pi/10
            return [(r1*cos(u),r2*sin(u)) for u in angle]
        graphic(slot,shape(.013,.132,side),CAVITY)
    lathe([(.082,.122),(.103,.118),(.120,.093),(.123,.052),(.126,.040)],CHROME,30)
    cylinder((side*.968,TIRE_R,axle),.043,.018,STEEL,.003,rot_z(pi*.5),20)
    cylinder((side*.976,TIRE_R,axle),.031,.011,WHEEL,.003,rot_z(pi*.5),15)
    for a in np.arange(5)*pi*.4:
        y,z=TIRE_R+.077*cos(a),axle+.077*sin(a)
        cylinder((side*.964,y,z),.012,.019,STEEL,.003,rot_z(pi*.5),6)
    # Valve stem and the small crimped balancing weight at the rim.
    box((side*.950,TIRE_R+.206,axle+.016),(.014,.014,.038),STEEL,.003)


def fascia(end, x, y, depth=0.):
    # A slight bow along the entire grille and the inset tail styling panel.
    core = 2.465 if end<0 else 2.462
    push = .041*(1.-(x/.899)**4)
    push = max(.0,push)*np.clip((belt(end*core)-y)/.06,0.,1.)
    return x,y,end*(core+push+depth)


def bumper(end, angle, y, inset):
    # A superelliptic bumper exposes a broad face and curls around both sides.
    c,s = cos(angle), sin(angle)
    x = (.993-inset)*np.sign(c)*abs(c)**.59
    z = end*(2.15+((.510 if end<0 else .481)-inset)*abs(s)**.53)
    return x,y,z


def endcaps():
    for end in SIDES:
        z = -2.465 if end<0 else 2.462
        us = np.linspace(-1.,1.,19)
        def cap(u,t):
            y = .22+t*(deck(u,z)[1]-.22)
            x = u*flank(min(y,belt(z)),z)
            return fascia(end,x,y)
        patch(cap,us,[0.,.15,.33,.46,.62,.81,.87,.93,.97,1.],NAVY,(0,0,end))
        # The sculpted lip has two parallel bright lines over a resilient insert.
        angles = np.linspace(.001,pi-.001,31)
        for profile,material in [
            ([(.217,.077),(.24,.040),(.275,.024),(.342,.010),(.381,.008),(.410,.012),
              (.465,.012),(.496,.006),(.517,.012),(.540,.033),(.542,.097),(.525,.152)],NAVY),
            ([(.388,.009),(.404,.001),(.412,.0),(.466,.0),(.475,.009)],SEAL),
            ([(.470,.006),(.474,.001),(.484,.002),(.488,.010)],SATIN),
        ]:
            unit_grid([[bumper(end,a,h,d) for a in angles] for h,d in profile],
                      material,(0.,0.,end))
        # Tuck the bumper into the fender where it returns out of view.
        for side in SIDES:
            box((side*.965,.419,end*2.188),(.043,.190,.120),NAVY,.019)
            box((side*.976,.44,end*2.171),(.030,.059,.101),SEAL,.014)
    # Rear deck reveals and inset bridge across the plate pocket.
    patch(lambda x,y:fascia(-1,x,y,.006),
          np.linspace(-.765,.765,13),[.575,.606,.770,.827],DARK,(0.,0.,-1.))
    for y in (.570,.835):
        rod([fascia(-1,x,y,.008) for x in np.linspace(-.844,.844,17)],.007,SATIN)
    rod([fascia(-1,x,.865,.008) for x in np.linspace(-.869,.869,17)],.004,SEAL)
    for side in SIDES:
        rod([fascia(-1,side*.699,y,.011) for y in [.548,.694,.842,.905]],.006,CAVITY)
        # The twin exhausts sit under the bumper at the waterline.
        cylinder((side*.652,.210,-2.44),.042,.315,STEEL,.004,rot_x(pi*.5),12)
        cylinder((side*.652,.210,-2.60),.037,.009,CAVITY,.003,rot_x(pi*.5),12)
    # Recessed black grille and thin chrome insert, individually modelled slats.
    with frame((0.,.670,2.510),rot_x(.085)):
        box((0.,0.,0.),(.864,.229,.036),SATIN,.016,segments=3)
        box((0.,0.,.012),(.838,.207,.026),CAVITY,.012,segments=2)
        for x in np.linspace(-.398,.398,22):
            box((x,0.,.025),(.014,.190,.016),STEEL,.004)
        for y in [-.072,-.026,.022,.068]:
            box((0.,y,.033),(.802,.009,.014),WHEEL,.003)
        cylinder((0,0,.035),.051,.022,SATIN,.003,rot_x(pi*.5),14)
        cylinder((0,0,.051),.043,.015,DARK,.003,rot_x(pi*.5),14)


def tail_point(side, u, v, offset=0.):
    # Across the deck reflector, around the corner and onto the rear quarter.
    xs = [.278,.514,.671,.722,.764,.822,.879,.910,.941,.959,.968,.970]
    zs = [2.525,2.523,2.519,2.516,2.515,2.509,2.501,2.480,2.43,2.373,2.308,2.235]
    x = np.interp(u,np.arange(len(xs)),xs)
    z = np.interp(u,np.arange(len(zs)),zs)
    bottom = np.interp(u,[0.,2.,3.,6.,9.,11.],[.604,.593,.588,.588,.596,.610])
    top = np.interp(u,[0.,2.,3.,4.,5.,6.,7.,8.,10.,11.],
                    [.783,.786,.811,.828,.833,.827,.818,.790,.741,.698])
    y = bottom+(top-bottom)*v
    rise = .008*sin(pi*v)+offset
    theta = np.interp(u,[0.,5.,6.,7.,8.,10.],[0.,.15,.32,.68,1.12,pi*.5])
    return side*(x+rise*sin(theta)), y, -(z+rise*cos(theta))


def lamps():
    for side in SIDES:
        # Low horizontal lens bars on the lid, a rounded outboard lens with a
        # hotter filament and a very narrow reflected wrap on the fender.
        u = np.arange(12)
        v = [0.,.06,.23,.54,.84,.951,1.]
        lamp = lambda a,b:tail_point(side,a,b)
        patch(lamp,u,v,RUBY,(side,0,-1))
        for h in (0.,1.):
            rod([lamp(a,h) for a in u],.009,SEAL,6)
        for a in (0.,2.14,11.):
            rod([lamp(a,b) for b in v],.008,SEAL,6)
        for h in (.183,.474,.762):
            patch(lambda a,b:tail_point(side,a,b,.005),
                  [.298,.64,1.,1.65,2.037],[h-.052,h+.052],RETURN,(0.,0.,-1.))
        patch(lambda a,b:tail_point(side,a,b,.004),
              [.05,.16,.27],[.13,.87],LAMP,(0.,0.,-1.))
        def lens(a,b):
            arc = .768+.232*sin(a*pi)
            q = 2.55 + a*5.27
            return tail_point(side,q,.051+.909*b*arc,.007)
        patch(lens,span(12),[0.,.16,.37,.68,.91,1.],RED,(side*.35,0,-1.))
        # Ribs, two stamped reflectors and the small side-facing return.
        for h in (.188,.407,.626,.840):
            rod([lens(a,h) for a in span(10)],.0031,RUBY,4)
        for a in (.20,.52,.79):
            rod([lens(a,b) for b in span(6)],.0025,RUBY,4)
        patch(lambda a,b:tail_point(side,a,b,.011),[4.18,4.9,5.65],[.284,.689],HOT,(0.,0.,-1.))
        patch(lambda a,b:tail_point(side,a,b,.004),[8.23,9.,10.,10.79],[.178,.325],RETURN,(side,0,0))
        # Fluted headlamp reflectors, black divider and sculpted amber index.
        with frame((side*.651,.673,2.514),rot_y(side*.094)):
            box((0.,0.,0.),(.405,.197,.053),SEAL,.021,segments=3)
            box((0.,.005,.018),(.377,.165,.048),LAMP,.022,segments=3)
            for x in np.linspace(-.168,.168,11):
                box((x,.004,.040),(.004,.142,.005),CHROME,.002)
            box((side*.028,0.,.045),(.014,.154,.010),STEEL,.003)
            box((0.,-.061,.043),(.333,.017,.010),SATIN,.003)
        with frame((side*.909,.664,2.394),rot_y(side*.889)):
            box((0.,0.,0.),(.196,.151,.066),SEAL,.028,segments=3)
            box((0.,0.,.025),(.185,.135,.042),AMBER,.020,segments=3)
            box((0.,.004,.043),(.168,.009,.010),SATIN,.003)
        box((side*.955,.650,2.25),(.017,.096,.163),AMBER,.008,segments=2)
        for height in [.629,.665]:
            box((side*.964,height,2.241),(.008,.006,.130),RUBY,.002)


def plates():
    # A non-state fleet registration with geometry for the stamped characters.
    for end in SIDES:
        with frame((0.,.705 if end<0 else .360,-2.535 if end<0 else 2.628),
                   rot_y(pi if end<0 else 0.)):
            box((0.,0.,0.),(.373,.196,.029),SEAL,.012,segments=2)
            box((0.,0.,.012),(.338,.173,.021),SATIN,.009,segments=2)
            box((0.,0.,.023),(.315,.154,.008),PLATE,.004,segments=2)
            lettering(lambda x,y:(x,y,.028),"BW-26",(0.,-.006),.078,.054,.010,STAMP)
            for side in SIDES:
                for y in [-.057,.057]:
                    cylinder((side*.129,y,.029),.008,.006,STEEL,.002,rot_x(pi*.5),8)
            box((0.,.054,.028),(.177,.010,.003),RUBY,.001)
    # Key barrel and inset plate lamps.
    cylinder((0.,.843,-2.520),.018,.026,CHROME,.003,rot_x(pi*.5),12)
    box((0.,.845,-2.533),(.003,.015,.003),CAVITY,.001)
    for side in SIDES:
        box((side*.091,.797,-2.558),(.076,.015,.022),DARK,.005)


def beacon():
    # The parked car has no active siren. Smoked covers, alloy rail, speaker
    # grille and a cable to the weather seal remain visible under the streetlight.
    z = -.257
    for side in SIDES:
        foot = side*.496
        box((foot,1.404,z),(.135,.069,.254),SEAL,.019,segments=2)
        box((foot,1.441,z),(.078,.056,.211),STEEL,.009)
        rod([(foot,1.442,z+.044),(side*.639,1.383,z+.054),
             (side*.686,1.368,z+.056)],.012,WHEEL,6)
        box((side*.678,1.375,z+.057),(.037,.042,.066),SEAL,.008)
    box((0.,1.467,z),(1.296,.037,.318),SEAL,.016,radius=.049,segments=3)
    box((0.,1.478,z),(1.282,.016,.312),SATIN,.007,radius=.045,segments=3)
    box((0.,1.522,z),(.278,.081,.305),WHEEL,.015,segments=2)
    for end in SIDES:
        for y in np.linspace(1.494,1.548,4):
            box((0.,y,z+.155*end),(.226,.009,.007),CAVITY,.003)
    for side,color in [(1,GARNET),(-1,AZURE)]:
        box((side*.381,1.519,z),(.496,.081,.306),color,.022,radius=.04,segments=4)
        box((side*.390,1.556,z),(.493,.024,.299),STEEL,.011,radius=.039,segments=3)
        for offset in [.153,.317,.486]:
            box((side*offset,1.519,z),(.016,.076,.310),SEAL,.007,segments=2)
        for end in SIDES:
            box((side*.232,1.518,z+end*.151),(.122,.052,.009),MIRROR,.004,segments=2)
            for i in range(3):
                box((side*(.35+i*.070),1.516,z+end*.154),(.004,.053,.006),SATIN,.002)
    rod([(-.248,1.460,z-.138),(-.304,1.415,z-.213),(-.463,1.402,z-.176),
         (-.606,1.386,z-.093),(-.697,1.369,z-.077)],.008,SEAL,6)


def aerials():
    x,y,z=deck(-.604,-1.966)
    cylinder((x,y+.012,z),.039,.033,SEAL,.006,sides=14)
    cylinder((x,y+.036,z),.023,.019,STEEL,.004,sides=12)
    rod([(x,y+.044,z),(x,y+.171,z-.008)],.008,WHEEL,7)
    rod([(x,y+.171,z-.008),(x-.001,1.514,z-.059)],.0035,STEEL,5)
    cylinder((x,1.514,z-.059),.006,.013,WHEEL,.003,sides=7)
    # A pillar-mounted searchlight on the driver's side.
    rod([(.876,1.006,.804),(.971,1.073,.839)],.023,SEAL,7)
    with frame((.975,1.076,.878),rot_y(.243)@rot_x(-.192)):
        cylinder((0.,0.,0.),.093,.139,DARK,.025,rot_x(pi*.5),16)
        cylinder((0.,0.,.066),.087,.025,SATIN,.007,rot_x(pi*.5),16)
        cylinder((0.,0.,.081),.072,.012,MIRROR,.004,rot_x(pi*.5),16)


FINISHES = {
    "Paint": (.28,.236), "Glass": (.46,.112), "Chrome": (.86,.205),
    "Rubber": (.0,.780), "Metal": (.63,.412), "Tail": (.04,.227),
    "Headlamp": (.26,.224), "Livery": (.12,.386), "Plate": (.24,.342),
    "Marker": (.18,.238), "Beacon": (.15,.225),
}


def apply_finishes(glb):
    """Set fallback PBR parameters for use without the in-game storm shader."""
    length = struct.unpack_from("<I", glb, 12)[0]
    doc = json.loads(glb[20:20+length])
    assert set(item["name"] for item in doc["materials"]) == set(FINISHES)
    # Godot 4.7.2 disables vertex tinting on the first imported primitive.
    # Put the uniform clear reflectors first and give their material the tint
    # directly. This keeps the two-tone paint in both the editor and the game.
    faces = doc["meshes"][0]["primitives"]
    faces.sort(key=lambda face: doc["materials"][face["material"]]["name"]!="Headlamp")
    for material in doc["materials"]:
        name = material["name"]
        metal, rough = FINISHES[name]
        material["pbrMetallicRoughness"].update(metallicFactor=metal,roughnessFactor=rough)
        if name == "Headlamp":
            material["pbrMetallicRoughness"]["baseColorFactor"] = [*m.color("becbca"),1.]
        if name == "Tail":
            material["emissiveFactor"] = [.69,.002,.001]
        if name == "Marker":
            material["emissiveFactor"] = [.086,.024,.001]
    payload = json.dumps(doc,separators=(",",":")).encode("utf8")
    payload += b" " * (-len(payload)%4)
    size = len(glb)+len(payload)-length
    return struct.pack("<4sIIII",b"glTF",2,size,len(payload),0x4e4f534a)+payload+glb[20+length:]


def assemble():
    m.objects.clear()
    m.current = "CountySedan"
    m.objects[m.current] = defaultdict(list)
    m.origins[m.current] = np.zeros(3)
    m.parents[m.current] = None
    body()
    glazing()
    trim()
    for side in SIDES:
        badge(side)
        for axle in AXLES:
            wheel(side,axle)
    endcaps()
    lamps()
    beacon()
    aerials()
    plates()
    return m.objects[m.current]


def finish(groups):
    """Remove coincident cap edges from small bevels and validate face winding."""
    for kind, entries in groups.items():
        for i, (p,n,c,uv,f) in enumerate(entries):
            a,b,d = np.asarray(p,dtype=np.float32)[f].transpose(1,0,2)
            face = np.cross(b-a,d-a)
            keep = np.linalg.norm(face,axis=1)>1.e-8
            normals = n[f].mean(1)
            assert np.all(np.einsum("ij,ij->i",face[keep],normals[keep]) >= -1.e-10),kind
            assert np.allclose(np.linalg.norm(n,axis=1),1.,atol=.0001),kind
            if not np.all(keep):
                used,indices = np.unique(f[keep].ravel(),return_inverse=True)
                entries[i] = (p[used],n[used],c[used],uv[used],indices.reshape(-1,3))


def build(target):
    groups = assemble()
    finish(groups)
    cloud = np.vstack([v for entries in groups.values() for v,*_ in entries])
    assert np.all(np.isfinite(cloud))
    assert np.allclose(cloud.min(0),[-1.1114,.0,-2.66],atol=.001)
    assert np.allclose(cloud.max(0),[1.1114,1.568,2.66],atol=.001)
    target.parent.mkdir(exist_ok=True,parents=True)
    temp = target.with_suffix(".tmp")
    m.write(temp)
    temp.write_bytes(apply_finishes(temp.read_bytes()))
    temp.replace(target)


if __name__ == "__main__":
    build(ROOT/"game/storm/sedan/sedan.glb")
