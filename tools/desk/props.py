"""Generate Bellwether's console in one material-batched, articulated model."""
from model import *
import printshop as shop
import aging
shop.make()
top = rot_x(-pi/2)
front = rot_x(pi/2)
right = rot_z(-pi/2)
shoe=('1b1c1b','Rubber')
cable=('23221d','Rubber')
grease=('3a3832','Rubber')
steel=('bab8a7','Chrome')
alum=('8f9089','Metal')
cream='d3c5aa'
paper=('dbd5b8','Ink')
pepper=('4b4b44','Metal')
teal=('3c716c','Metal')
black='191c18'
white='ffffff'

def label(c,w,h,key,rot=I):
    quad(c,w,h,(white,'Atlas'),shop.uv[key],rot)

def block(c,size,base,r=.001):
    solid(c,size,base,r,segments=1,fillets=1)

def foot(c,r=.008):
    cylinder(c,r,.007,shoe,.0007,sides=10)

def foots(dx,dz):
    for x in [-dx,dx]:
        for z in [-dz,dz]:
            foot((x,.0034,z))

def lamp_led(c,r,light,rot=front):
    with frame(c,rot):
        cylinder((0,0,0),r*1.42,.0027,shoe,.0008,sides=14)
        cylinder((0,.001,0),r,.0039,(white,light),.0016,sides=14)

def cord(c,points,base=cable,r=.004):
    rope([c,*points],r,base,8,6)

def table():
    # Bullnose Modesty desk, walnut laminate over a painted steel shell.
    solid((0,.730,0),(2.65,.060,1.05),'775136',.008,.019)
    quad((0,.7602,0),2.633,1.034,(white,'Wood'),rot=top)
    quad((0,.73,.5252),2.61,.043,('bb9277','Wood'),(0,.23,1,.27))
    solid((0,.696,0),(2.627,.014,1.038),pepper,.003,.018)
    solid((0,.405,-.412),(2.45,.62,.042),('655747','Metal'),.003)
    for x in [-.986,.986]:
        with frame((x,0,-.01)):
            solid((0,.05,0),(.535,.09,.788),grease,.004)
            solid((0,.371,0),(.592,.636,.892),('666556','Metal'),.005)
            block((0,.386,.451),(.537,.586,.011),shoe)
            for j in range(3):
                y=.593-.188*j
                with node(('Left' if x<0 else 'Right')+'Drawer'+str(j)):
                    if x>0 and j==0:
                        solid((0,y-.055,.174),(.496,.02,.555),pepper,.005)
                        for s in [-1,1]:
                            block((s*.248,y+.007,.174),(.012,.13,.555),pepper)
                        for n in range(4):
                            with frame((.032*n-.085,y-.029+n*.004,.26),rot_y(.08*n)):
                                block((0,0,0),(.192,.003,.252),paper)
                                label((0,.0017,0),.19,.25,'form',top)
                    if j==2:
                        y-=.022
                    height=.179 if j!=2 else .222
                    solid((0,y,.469),(.543,height,.035),('858373','Metal'),.005)
                    solid((0,y,.487),(.194,.061,.004),pepper,.0015)
                    solid((0,y,.49),(.185,.054,.006),steel,.002)
                    block((0,y+.008,.494),(.166,.029,.002),grease)
                    for s in [-1,1]:
                        block((s*.079,y-.009,.509),(.013,.013,.035),steel)
                    solid((0,y-.009,.525),(.166,.014,.016),steel,.004)
                    cylinder((.222,y+.036,.489),.012,.007,steel,.001,front,sides=16)
                    block((.222,y+.036,.493),(.002,.013,.001),shoe)
                    if j==0:
                        label((0,y+.008,.4955),.138,.024,'desk' if x>0 else 'county')
            # Punched vent slots at the sides of each metal pedestal.
            for z in np.arange(-.361,.363,.026):
                block((np.sign(x)*.297,.602,z),(.002,.052,.009),grease)
    # Foot rest, cable trough and dangling bundled leads behind the monitor.
    solid((0,.147,-.272),(1.386,.027,.133),grease,.004,rot=rot_x(.14))
    block((0,.629,-.468),(1.65,.059,.067),pepper)
    for j in range(5):
        x=.045*j-.057
        cord((x,.881,-.421),[(x,.856,-.539),(x+.019,.737,-.569),(x+.114,.53,-.539),(x+.405,.381+j*.017,-.537),(x+.919,.051,-.538),(1.54,.014,-.647)],cable,.005)
    # Split seam of a dark green vinyl desk protector.
    solid((0,.762,.262),(.644,.003,.414),('2f4943','Rubber'),.001,.017)
    solid((0,.7638,.262),(.622,.001,.394),('78816a','Rubber'),.0003,.011)
    solid((0,.7644,.262),(.618,.001,.39),('385049','Rubber'),.0003,.009)

def handset(shell,trim):
    # Crown tapers into two cups with recessed, drilled diaphragms.
    xs=np.array([-.116,-.111,-.101,-.086,-.067,-.049,-.023,0,.023,.049,.067,.086,.101,.111,.116])
    thick=np.array([.011,.018,.022,.023,.021,.018,.016,.016,.016,.018,.021,.023,.022,.018,.011])
    widths=np.array([.012,.021,.028,.031,.029,.025,.022,.022,.022,.025,.029,.031,.028,.021,.012])
    yy=.194-.030*(xs/.116)**2
    # Rounded rectangular cross section, swept along the arched spine.
    a=np.arange(24)[None,:]*2*pi/24
    y=np.sign(np.cos(a))*np.abs(np.cos(a))**.62
    z=np.sign(np.sin(a))*np.abs(np.sin(a))**.62
    vy=yy[:,None]+y*thick[:,None]
    vz=widths[:,None]*z
    vx=xs[:,None]+0*vy
    verts=np.stack([vx,vy,vz],axis=-1)
    n=unit(np.cross(np.roll(verts,-1,1)-np.roll(verts,1,1),np.gradient(verts,axis=0)))
    surface(verts,n,joins(len(xs),24)[:,::-1],shell)
    for j in [-1,1]:
        block((j*.115,.164,0),(.002,.018,.022),shell)
        with frame((j*.094,.150,0),rot_z(-j*.262)):
            cylinder((0,.003,0),.036,.043,shell,.009,taper=-.148)
            cylinder((0,-.017,0),.037,.003,trim,.001)
            cylinder((0,-.023,0),.038,.011,shell,.0036)
            cylinder((0,-.028,0),.032,.005,shell,.0024)
            cylinder((0,-.0304,0),.022,.0013,trim,.0004,sides=24)
            cylinder((0,-.0311,0),.0211,.0012,shell,.0004,sides=24)
            for count,r in [(1,0),(8,.007),(15,.014)]:
                for a in np.arange(count)*2*pi/count:
                    cylinder((r*cos(a),-.03178,r*sin(a)),.0015,.00045,shoe,.0001,sides=7,fillets=1)
        # Collar follows the inclined diaphragm.

def phone(kind,x,z,yaw):
    red = kind=='Red'
    side = 1 if red else -1
    shell=('c92018','Gloss') if red else ('e8d6b3','Enamel')
    dark=('97130d','Enamel') if red else ('a9977e','Enamel')
    trim=('641b10','Rubber') if red else ('665c4d','Rubber')
    lead=('711813','Rubber') if red else ('ac9a7b','Rubber')
    with frame((x,.7605,z),rot_y(yaw)):
        with node(kind+'Body'):
            foots(.083,.096)
            solid((0,.016,0),(.224,.022,.254),shoe,.005,.024)
            solid((0,.026,0),(.226,.014,.258),dark,.004,.024)
            solid((0,.048,0),(.23,.051,.259),shell,.009,.023,taper=-.048)
            # Raised, sloping type 2500 base.
            with frame((0,.075,.013),rot_x(.279)):
                solid((0,-.001,0),(.213,.041,.207),shell,.009,.021,taper=-.087)
                solid((0,.02,.028),(.147,.004,.133),dark,.0018,.01)
                solid((0,.022,.028),(.141,.005,.128),trim,.002,.009)
                solid((0,.024,.028),(.137,.005,.125),('9d1911','Enamel') if red else 'b2a088',.002,.008)
                for i,key in enumerate('123456789*0#'):
                    xx=(i%3-1)*.034
                    zz=(i//3-1.5)*.026+.022
                    block((xx,.026,zz),(.030,.005,.023),shoe)
                    solid((xx,.0315,zz),(.027,.012,.021),'382725' if red else 'e3d7bb',.0017,.0028,segments=2,taper=-.12)
                    label((xx,.0376,zz),.021,.016,'key'+kind[0].lower()+key,top)
                block((0,.027,.078),(.099,.0017,.017),cream)
                label((0,.028,.078),.095,.015,'evidence' if red else 'county',top)
                for xx in [-.079,.079]:
                    for dz in np.arange(6)*.007:
                        block((xx,.0205,.033+dz),(.009,.0011,.002),dark)
                lamp_led((.079,.021,-.017),.0048,kind+'Ring',I)
            solid((0,.086,-.076),(.211,.066,.096),shell,.012,.018)
            for j in [-1,1]:
                for zz in [-.042,-.11]:
                    solid((j*.06,.123,zz),(.023,.042,.029),shell,.007,.008)
                cylinder((j*.058,.127,-.076),.006,.018,trim,.0018)
                cylinder((j*.058,.136,-.076),.006,.005,steel,.0016)
                solid((j*.092,.114,-.075),(.043,.011,.062),trim,.004,.013)
            # Back line, connected even when the handset is lifted.
            block((0,.041,-.132),(.023,.021,.018),trim)
            cord((0,.044,-.134),[(-.025*side,.022,-.192),(-.112*side,.005,-.205),(-.136*side,.009,-.393),(-.145*side,.022,-.796)],cable,.003)
        with frame((0,0,-.076)):
            with node(kind+'Set',(0,.17,0),kind+'Body'):
                handset(shell,trim)
                cylinder((side*.13,.143,0),.006,.019,lead,.001,right,sides=12)
        # Lively spring cord lies around the base with an outer plug and a short upright tail.
        with node(kind+'Cord'):
            points=[]
            for t in np.linspace(0,1,265):
                a=22*2*pi*t
                xx=.141+.024*sin(t*pi)-.009*sin(3*t*pi)
                yy=.012+.033*t**11
                zz=.103-.207*t
                points.append(((xx+.007*cos(a))*side,yy+.007*sin(a),zz))
            rope(points,.00255,lead,6)
            cord((side*.106,.031,.049),[(side*.13,.012,.078),(side*.13,.012,.107),points[0]],lead,.0027)
            cord(points[-1],[(side*.175,.105,-.133),(side*.17,.143,-.091),(side*.133,.143,-.076)],lead,.0039)

def monitor():
    with frame((0,.7605,-.225)):
        foots(.184,.166)
        solid((0,.059,0),(.468,.105,.424),'a99f88',.008,.01)
        solid((0,.06,.205),(.476,.109,.037),cream,.005,.008)
        # Floppy drive, media bay, exposed switch and breathing holes.
        for j in range(17):
            block((-.195+j*.0115,.056,.224),(.005,.067,.003),'827963')
            block((-.195+j*.0115,.056,.225),(.003,.062,.002),grease)
        block((.115,.071,.224),(.16,.04,.004),'a4957b')
        block((.115,.071,.226),(.149,.036,.004),'bdb194')
        block((.115,.073,.229),(.119,.007,.003),shoe)
        block((.164,.062,.231),(.023,.009,.008),'928877')
        lamp_led((.062,.061,.229),.0028,'DiskLed')
        solid((.211,.045,.228),(.022,.041,.018),'7a7666',.002)
        block((.211,.045,.24),(.015,.033,.007),shoe)
        label((.21,.077,.224),.031,.009,'power')
        for j in range(16):
            for s in [-1,1]:
                block((s*.2341,.061,-.173+j*.014),(.001,.063,.005),pepper)
        # Swivel base and monitor ventilation.
        cylinder((0,.118,0),.149,.018,'726957',.004,sides=40)
        cylinder((0,.128,0),.137,.024,cream,.005,sides=40)
        with frame((0,.321,.014),rot_x(-.063)):
            solid((0,0,-.036),(.338,.275,.385),'a29681',.018,.024)
            solid((0,0,.054),(.414,.332,.227),'b4a88e',.014,.017)
            for j in range(28):
                xx=-.177+j*.013
                block((xx,.166,-.004),(.006,.002,.081),grease)
            for j in range(14):
                for s in [-1,1]:
                    block((s*.2071,.068,-.028+j*.009),(.001,.113,.004),grease)
                    block((s*.1692,.038,-.214+j*.01),(.001,.142,.005),grease)
            solid((0,0,.152),(.421,.348,.044),'6d6557',.009,.014)
            solid((0,0,.184),(.435,.361,.075),cream,.014,.021)
            solid((0,.014,.221),(.379,.291,.015),'a79a80',.006,.012)
            solid((0,.014,.228),(.367,.282,.015),'6a6150',.006,.011)
            solid((0,.014,.235),(.355,.268,.011),'1b2520',.005,.011)
            quad((0,.014,.2408),.346,.258,(white,'Terminal'),sub=24,bulge=.008)
            label((-.157,-.146,.222),.074,.019,'monitor')
            for j in range(4):
                block((.078+j*.02,-.148,.223),(.015,.009,.007),'9f9482')
            lamp_led((.162,-.147,.222),.0035,'SystemLed')
            solid((.187,-.146,.224),(.022,.022,.011),'8c8571',.003,.004)
            with frame((-.197,-.163,.244),rot_z(.082)):
                block((0,0,0),(.069,.072,.0008),paper)
                label((0,0,.00051),.069,.072,'post')
    # Mechanical keyboard with stepped alphanumeric and number blocks.
    with frame((0,.783,.308),rot_x(.060)):
        solid((0,0,0),(.443,.028,.172),'baad96',.006,.011)
        solid((0,.012,.003),(.423,.007,.145),grease,.003,.006)
        for y in range(6):
            for x in range(20):
                key='kbd%d_%d'%(y,x)
                if key not in shop.uv:
                    continue
                offset=[0,0,.003,.005,.011,.002][y] if x<13 else 0
                px=(x-9.5)*.0205+offset
                pz=(y-2.5)*.0208+(.005 if y>0 else -.002)
                block((px,.022,pz),(.018,.013,.018),'8c806b')
                block((px,.028,pz),(.017,.008,.017),cream)
                label((px,.0322,pz),.014,.014,key,top)
        solid((-.093,.026,.057),(.137,.013,.017),cream,.002)
        lamp_led((.166,.014,-.076),.0021,'SystemLed',I)
    cord((.084,.787,.232),[(.129,.792,.152),(.257,.774,.113),(.278,.781,-.02),(.218,.789,-.269)],('b0a086','Rubber'),.004)
    with frame((.268,.772,.319),rot_y(-.14)):
        solid((0,.007,0),(.068,.019,.113),'928772',.006,.023)
        solid((0,.019,.008),(.066,.027,.096),cream,.012,.024)
        for j in [-1,1]:
            solid((.016*j,.023,-.029),(.03,.015,.043),'bbae94',.005,.007,rot=rot_x(-.166))
        cord((0,.015,-.046),[(0,.006,-.082),(.022,.001,-.145),(-.019,.003,-.222),(-.089,.019,-.347)],('aba18a','Rubber'),.0027)

def radio():
    # County base set, stacked over a transformer with a brushed face and VU meter.
    with frame((.724,.7605,-.203),rot_y(-.188)):
        foots(.163,.113)
        solid((0,.057,0),(.397,.098,.302),pepper,.007,.009)
        solid((0,.055,.146),(.402,.1,.028),grease,.005,.009)
        block((0,.055,.161),(.38,.084,.006),('68685f','Metal'))
        for i in range(14):
            block((.018+.009*i,.055,.164),(.004,.064,.002),shoe)
        block((-.114,.057,.165),(.126,.062,.005),shoe)
        quad((-.114,.056,.168),.116,.049,(white,'Meter'),shop.uv['meter'])
        with node('VuNeedle',(-.114,.034,.169)):
            block((-.114,.053,.169),(.00145,.038,.001),shoe)
            cylinder((-.114,.034,.169),.004,.002,grease,.0004,front,sides=10)
        for j in range(3):
            lamp_led((-.036,.078-.019*j,.1645),.0035,['SystemLed','RadioLed','DiskLed'][j])
        solid((.16,.055,.167),(.037,.05,.012),black,.004)
        block((.16,.055,.175),(.026,.04,.017),'7f2017')
        solid((0,.16,-.009),(.376,.102,.276),('343b3a','Metal'),.006,.011)
        solid((0,.16,.13),(.388,.106,.052),shoe,.006,.009)
        solid((0,.16,.157),(.378,.097,.008),('484a45','Metal'),.003,.004)
        label((.121,.164,.1615),.111,.077,'grill')
        block((-.026,.18,.163),(.147,.044,.006),black)
        quad((-.026,.18,.1662),.137,.036,(white,'Frequency'))
        label((-.137,.194,.1617),.069,.017,'tuner')
        for j in range(5):
            block((-.076+j*.025,.138,.167),(.022,.018,.015),('62655a' if j!=4 else 'cc5528'))
            block((-.076+j*.025,.14,.175),(.016,.003,.001),cream)
        cylinder((-.14,.148,.166),.028,.013,alum,.0015,front)
        cylinder((-.14,.148,.185),.024,.037,shoe,.002,front)
        cylinder((-.14,.148,.204),.019,.003,grease,.001,front)
        for a in np.arange(24)*pi/12:
            block((-.14+.024*cos(a),.148+.024*sin(a),.183),(.002,.002,.027),black)
        with node('TuningMark',(-.14,.148,.206)):
            block((-.14,.161,.206),(.002,.01,.001),cream)
        label((.112,.118,.162),.124,.01,'channel')
        label((-.006,.121,.162),.129,.01,'keypad')
        for j in range(4):
            block((-.018,.076-j*.014,.165),(.019,.001,.002),cream)
        for s in [-1,1]:
            rope([(s*.187,.124,.156),(s*.187,.124,.177),(s*.187,.135,.181),(s*.187,.191,.181),(s*.187,.197,.176),(s*.187,.197,.155)],.004,alum,8,4)
            for j in range(2):
                cylinder((s*.181,.087-j*.062,.166),.003,.004,steel,.0004,front,10)
        for j in range(17):
            block((-.154+j*.019,.211,-.063),(.011,.001,.104),shoe)
        # Push-to-talk microphone and spring cord.
        with frame((-.14,.251,.021),rot_z(.155) @ rot_x(.1) @ rot_y(.065)):
            solid((0,0,0),(.084,.102,.057),shoe,.012,.016)
            solid((0,.002,.018),(.08,.095,.035),grease,.01,.013)
            for j in range(7):
                block((0,.026-.007*j,.035),(.052,.003,.002),shoe)
            block((-.043,.005,-.001),(.013,.063,.019),pepper)
        coil=[]
        for t in np.linspace(0,1,202):
            coil.append((-.202+.009*sin(2*pi*t*20),.254-.221*t,.067+.009*cos(2*pi*t*20)+.063*t))
        rope(coil,.0027,cable,6)
        cord((-.14,.24,.022),[(-.183,.262,.03),coil[0]])
        cord(coil[-1],[(-.192,.017,.162),(-.123,.008,.183),(-.04,.032,.175),(-.039,.034,.159)])
        cord((.13,.126,-.111),[(.171,.038,-.205),(.119,.016,-.332),(.003,-.117,-.393),(-.031,-.537,-.392)],cable,.0044)

def vcr():
    # Mono cassette voice logger. Cover plate and rollers sit behind a printed cassette shell.
    with frame((-.50,.76,-.142),rot_y(.128)):
        # Two handover tapes stored under the logger so the keys clear the telephone.
        solid((0,.03,0),(.278,.056,.229),'5a5b55',.004,.009)
        for j in range(2):
            yy=.018+.024*j
            block((0,yy,.115),(.259,.021,.004),grease)
            for i,code in enumerate(('task','brief') if j==0 else ('brief','task')):
                label((-.065+.13*i,yy,.1173),.122,.016,code)
    with frame((-.50,.818,-.142),rot_y(.128)):
        foots(.107,.085)
        with frame((0,.068,0),rot_x(.278)):
            solid((0,-.009,0),(.267,.071,.225),('43443d','Metal'),.008,.012)
            solid((0,.024,0),(.269,.015,.224),'a69c87',.004,.006)
            block((-.033,.033,-.015),(.17,.01,.11),shoe)
            label((-.033,.0383,-.015),.165,.103,'tape',top)
            for xx in [-.081,.015]:
                with node('Takeup' if xx>0 else 'Supply',(xx,.039,-.018)):
                    cylinder((xx,.039,-.018),.012,.004,cream,.0007,sides=20)
                    cylinder((xx,.041,-.018),.009,.002,grease,.0005,sides=14)
                    for a in np.arange(5)*pi*.4:
                        block((xx+.008*cos(a),.043,-.018+.008*sin(a)),(.003,.002,.003),paper)
            label((.091,.032,-.022),.06,.131,'grill',top)
            for j in range(6):
                solid((-.1+j*.031,.038,.074),(.027,.019,.047),['9f3b23',grease,grease,'a9a28a',grease,grease][j],.003,.004)
                for i in range(3):
                    block((-.1+j*.031,.0476,.087-i*.003),(.023,.001,.0009),shoe)
            label((-.007,.0477,.063),.026,.011,'button',top)
            lamp_led((.092,.032,.069),.005,'TapeLed',I)
            label((-.03,.032,-.089),.153,.023,'night',top)
        cord((0,.028,-.11),[(-.065,-.034,-.177),(-.263,-.051,-.204),(-.305,-.047,-.382),(-.27,-.171,-.431)])

def lathe(profile,base,sides=36):
    """Turn a profile around Y. Input is radius-height points, bottom to top."""
    p=np.asarray(profile)
    a=np.arange(sides)*2*pi/sides
    x=p[:,0:1]*np.cos(a)
    z=p[:,0:1]*np.sin(a)
    y=p[:,1:]+0*x
    xyz=np.stack((x,y,z),-1)
    n=unit(np.cross(np.gradient(xyz,axis=0), np.roll(xyz,-1,axis=1)-np.roll(xyz,1,axis=1)))
    surface(xyz,n,joins(len(p),sides),base)

def task_lamp():
    with frame((-1.146,.76,-.285)):
        base=('525847','Metal')
        brass=('ad9058','Chrome')
        cylinder((0,.009,0),.124,.018,shoe,.003)
        cylinder((0,.021,0),.121,.024,base,.006,taper=-.108)
        cylinder((0,.034,0),.093,.011,base,.005)
        cylinder((.061,.038,.056),.011,.014,brass,.001)
        cylinder((.061,.046,.056),.008,.019,grease,.002)
        cylinder((0,.069,0),.027,.074,base,.004)
        cylinder((0,.099,0),.031,.012,brass,.002)
        a=np.array([0,.106,0])
        b=np.array([-.061,.403,-.042])
        c=np.array([.172,.561,.119])
        for j,pos in enumerate((a,b,c)):
            cylinder(pos,.025,.063,base,.003,front,sides=20)
            cylinder(pos,.016,.069,brass,.002,front,sides=20)
            cylinder(pos,.009,.076,steel,.002,front,sides=6,fillets=1)
        for p,q in ((a,b),(b,c)):
            for s in [-1,1]:
                rope([p+[0,0,s*.022],q+[0,0,s*.022]],.008,base)
                rope([p+[.017,-.011,s*.018],q+[.017,-.011,s*.018]],.005,base)
            rope([p,q],.005,brass)
        cord((0,.029,-.077),[(-.054,.026,-.152),(-.067,.02,-.25),(-.047,-.138,-.289),(.008,-.383,-.28)])
        cord((-.015,.093,0),[(-.052,.258,-.067),(-.079,.398,-.065),(-.029,.471,-.045),(.127,.545,.067),(.184,.567,.103)])
        with frame((.196,.536,.139),rot_z(.31)@rot_x(-.31)):
            cylinder((0,.003,0),.039,.083,base,.007)
            cylinder((0,.043,0),.029,.01,brass,.004)
            cylinder((0,.052,0),.012,.016,shoe,.005)
            cylinder((0,-.031,0),.046,.019,brass,.003)
            lathe([(.121,-.141),(.122,-.139),(.118,-.12),(.113,-.107),(.104,-.092),(.089,-.077),(.065,-.06),(.055,-.05),(.043,-.036),(.038,-.032)],base)
            lathe([(.038,-.035),(.051,-.053),(.064,-.063),(.087,-.079),(.102,-.095),(.113,-.117),(.119,-.141)],('ffe5aa','Reflector'))
            arc((0,-.14,0),.12,(0,2*pi),.003,brass,top,52)
            cylinder((0,-.075,0),.023,.059,'e8ddac',.002)
            cylinder((0,-.11,0),.039,.073,(white,'Bulb'),.034,sides=28,fillets=6)

def fan():
    with frame((1.121,.76,-.228)):
        dark=('235454','Metal')
        solid((0,.006,0),(.212,.012,.241),shoe,.004,.07)
        solid((0,.023,0),(.215,.036,.24),teal,.016,.077,taper=-.101)
        solid((0,.047,-.015),(.121,.032,.101),dark,.012,.04)
        for j in range(4):
            solid((-.032+j*.022,.045,.075),(.018,.015,.032),cream if j else 'ae5432',.003,.005)
        cylinder((0,.156,-.023),.023,.207,steel,.004)
        cylinder((0,.096,-.023),.032,.084,teal,.004)
        cylinder((0,.227,-.023),.036,.058,teal,.006)
        cord((0,.023,-.104),[(.094,.014,-.207),(.118,.012,-.313),(.079,-.087,-.369),(.08,-.491,-.375)])
        with frame((0,.331,-.023)):
            with node('FanHead'):
                cylinder((0,-.06,0),.047,.089,teal,.007,right)
                cylinder((0,-.06,0),.028,.098,alum,.006,right)
                cylinder((0,0,-.015),.077,.176,teal,.018,front,sides=36)
                cylinder((0,0,-.087),.078,.027,dark,.009,front,sides=36)
                cylinder((0,0,-.103),.063,.012,teal,.004,front)
                cylinder((0,0,.071),.067,.014,dark,.005,front)
                cylinder((0,0,.089),.021,.035,steel,.003,front)
                cylinder((0,.08,-.062),.007,.036,steel,.001,sides=12)
                cylinder((0,.099,-.062),.013,.012,cream,.002,sides=12)
                for a in np.arange(10)*pi/5:
                    arc((0,0,-.109),.046,(a,a+.37),.0046,shoe,steps=6)
                # Cage wires: asymmetrical front and rear dishes.
                for z,r in [(.116,.183),(.11,.183),(.124,.183),(.135,.177),(.151,.153),(.169,.111),(.175,.074),(.181,.042),(.065,.143),(.059,.094)]:
                    arc((0,0,z),r,(0,2*pi),.0015 if r<.183 else .0028,steel,steps=64)
                for a in np.arange(24)*pi/12:
                    with frame((0,0,0),rot_z(a)):
                        rope([(.057,0,.055),(.133,0,.065),(.168,0,.079),(.181,0,.099),(.183,0,.121),(.17,0,.143),(.138,0,.159),(.086,0,.173),(.027,0,.181)],.0014,steel,5)
                cylinder((0,0,.182),.038,.012,alum,.003,front)
                cylinder((0,0,.188),.034,.008,('554336','Metal'),.002,front)
                label((0,0,.1922),.058,.022,'fan')
            with node('Blades',(0,0,.104),'FanHead'):
                cylinder((0,0,.107),.038,.059,cream,.012,front)
                for a in np.arange(4)*pi*.5:
                    with frame((0,0,.108),rot_z(a)):
                        blade=('99aaa1','Metal')
                        solid((.096,.009,0),(.142,.006,.082),blade,.002,.038,rot=rot_y(-.034)@rot_z(.217)@rot_x(.341),segments=5)
                        solid((.04,0,0),(.052,.01,.046),blade,.003,.02)
                        cylinder((.046,0,.009),.005,.007,alum,.001,front,sides=10)

def papers():
    with frame((-.806,.76,.233),rot_y(.154)):
        # Green ring-binder directory with printed index tabs, plastic cover and pages.
        binding=('1c4b42','Rubber')
        solid((0,.003,0),(.221,.006,.297),binding,.002,.005)
        solid((0,.018,0),(.211,.029,.291),paper,.002,.005)
        for i in range(5):
            block((.106,.01+i*.004,0),(.001,.001,.289),'aa9a7d')
            block((0,.01+i*.004,.145),(.208,.001,.001),'b0a387')
            block((.113,.01+i*.004,-.094+.045*i),(.02,.0011,.038),['e89d4e','8b9e67','bb7546','ccbf73','ae674d'][i])
        solid((0,.036,0),(.221,.006,.297),binding,.002,.005)
        solid((-.106,.023,0),(.021,.046,.301),binding,.007,.007)
        label((.006,.03915,0),.205,.291,'directory',top)
        for i in range(3):
            solid((-.107,.045,-.106+.106*i),(.014,.003,.014),steel,.001)
    with frame((.831,.76,.266),rot_y(-.169)):
        solid((0,.004,0),(.216,.008,.286),paper,.001,.002)
        label((0,.00815,0),.215,.284,'notes',top)
        block((0,.009,-.139),(.215,.015,.012),'6d4537')
        with frame((.067,.013,.026),rot_y(-.156)):
            cylinder((0,0,0),.0045,.153,'e3a134',.0001,front,6,fillets=1)
            cylinder((0,0,.081),.005,.009,steel,.0005,front,sides=10)
            cylinder((0,0,.089),.0045,.01,'bd7660',.0004,front,sides=12)
            cylinder((0,0,-.082),.0045,.012,'dcb47c',.0002,top,8,taper=-.82)
            cylinder((0,0,-.089),.001,.003,shoe,.0001,top,8,taper=-.76)
    with frame((-1.101,.76,.188),rot_y(-.117)):
        for i in range(8):
            with frame((.002*i,.001+i*.0012,.002*i),rot_y(.011*i)):
                block((0,0,0),(.202,.0012,.268),paper,.00012)
                if i==7:
                    label((0,.00071,0),.201,.267,'form',top)
        with frame((-.052,.011,.023),rot_y(.247)):
            solid((0,.007,0),(.093,.014,.16),('917255','Ink'),.003,.004)
            label((0,.0142,0),.082,.151,'form',top)
            cylinder((.036,.019,0),.005,.134,('294764','Gloss'),.0005,front,sides=10)
            cylinder((.036,.019,-.053),.006,.041,('223246','Gloss'),.001,front,sides=12)
    with frame((-.816,.866,-.119),rot_y(.201)@rot_x(-.243)):
        solid((0,0,0),(.268,.188,.017),('50392b','Metal'),.004,.008)
        block((0,0,.009),(.257,.176,.005),'ab8d61')
        quad((0,0,.0117),.249,.168,(white,'Photo'))
        solid((0,-.038,-.053),(.048,.141,.009),'443630',.002,rot=rot_x(.753))
    with frame((.331,.761,-.109),rot_y(-.233)):
        block((0,0,0),(.122,.001,.097),paper)
        label((0,.00061,0),.121,.096,'motel',top)
    # Ceramic diner cup and standing coffee.
    with frame((1.13,.76,.208),rot_y(-.324)):
        mug=('cfbb92','Gloss')
        lathe([(.035,0),(.041,.001),(.045,.007),(.047,.028),(.05,.105),(.05,.113),(.048,.115),(.045,.114),(.045,.11),(.043,.023),(.038,.017),(.0001,.015)],mug,48)
        for y in [.089,.099,.025]:
            arc((0,y,0),.0498 if y>.03 else .0471,(0,pi*2),.0018,'2f554b',top,48)
        cylinder((0,.093,0),.045,.003,('251308','Gloss'),.001,sides=48)
        arc((.052,.057,0),.031,(-1.95,1.88),.0074,mug,steps=20,sides=9)
        # Ceramic county logo wraps the curved surface.
        u,v=np.meshgrid(np.linspace(0,1,16),np.linspace(0,1,3))
        a=(u-.5)*1.45
        y=.058+(.5-v)*.023
        radius=.04745+(y-.028)*.039
        n=np.stack((np.sin(a),np.zeros_like(a),np.cos(a)),axis=-1)
        xyz=np.stack((np.sin(a)*radius,y,np.cos(a)*radius),axis=-1)
        x1,y1,x2,y2=shop.uv['county']
        surface(xyz,n,joins(3,16,False),(white,'Atlas'),np.stack((x1+u*(x2-x1),y1+v*(y2-y1)),axis=-1))
    with frame((-1.174,.76,-.044)):
        cylinder((0,.044,0),.039,.088,pepper,.003)
        cylinder((0,.087,0),.036,.003,shoe,.001)
        for i in range(6):
            with frame((0,.043,0),rot_y(i*2.399)@rot_x(.12+i*.073)):
                cylinder((0,.057,0),.005,.155,['bf9150','832710','bfa075','234265','a99877','3b4a3c'][i],.0004,sides=8)
                cylinder((0,.129,0),.0054,.011,steel,.0005,sides=10)

def make():
    table()
    phone('Red',.484,.271,-.244)
    phone('Beige',-.484,.271,.244)
    monitor()
    radio()
    vcr()
    fan()
    task_lamp()
    papers()
    aging.bake()
    write(OUT/'console.glb')

if __name__=='__main__':
    make()
