"""Generate Bellwether's console in one material-batched, articulated model."""
from model import *
import model
import printshop as shop
import aging
import slim
import unseen
from keycaps import keyboard
import dial_art
import vhf_art
import telephone
import finishes
import stoneware
import corner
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
    if min(size) > .0032 and r > 0:
        solid(c,size,base,r,segments=1,fillets=1)
        return
    # Fine ventilation slots and recesses need hard edges but no bevel rings.
    w,h,d=size
    for xyz,ww,hh,rot in [((0,0,d/2),w,h,I),((0,0,-d/2),w,h,rot_y(pi)),
                       ((0,h/2,0),w,d,top),((0,-h/2,0),w,d,front),
                       ((w/2,0,0),d,h,rot_y(pi*.5)),((-w/2,0,0),d,h,rot_y(-pi*.5))]:
        quad(np.add(c,xyz),ww,hh,base,rot=rot)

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
    """Runs to the wall. Most of it hangs behind the desk."""
    rope([c,*points],r,base,8,6,.0003)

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
                drawer = node('RightDrawer0') if x>0 and j==0 else contextlib.nullcontext()
                with drawer:
                    if x>0 and j==0:
                        solid((0,y-.055,.174),(.496,.02,.555),pepper,.005)
                        for s in [-1,1]:
                            block((s*.248,y+.007,.174),(.012,.13,.555),pepper)
                        for n in range(4):
                            with frame((.032*n-.085,y-.029+n*.004,.26),rot_y(.08*n)):
                                block((0,0,0),(.192,.003,.252),paper)
                                label((0,.0017,0),.19,.25,'form',top)
                        with frame((.022,y-.010,.326),rot_y(-.101)):
                            block((0,0,0),(.211,.004,.122),'bc935d')
                            label((0,.00225,0),.207,.119,'payphone',top)
                            # Single steel paper clip and a chewed black pen.
                            rope([(-.08,.003,-.029),(-.08,.003,-.054),(-.083,.002,-.062),
                                  (-.09,.001,-.062),(-.095,.003,-.052),(-.095,.003,-.025),
                                  (-.09,.003,-.022),(-.086,.003,-.024),(-.086,.003,-.044)],.0008,steel,6,4)
                        with frame((-.208,y-.039,.296),rot_y(.084)):
                            cylinder((0,0,0),.006,.145,shoe,.0005,front,sides=10)
                            cylinder((0,0,.047),.0067,.004,steel,.0004,front,sides=10)
                            cylinder((0,0,-.076),.005,.01,steel,.0005,top,sides=10,taper=-.86)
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
    # Surge bar bolted to the back, with line boxes and bundled leads to the floor.
    solid((0,.501,-.458),(1.38,.113,.052),('8e8f80','Metal'),.006)
    for jack in [-.57,-.39,-.21,-.04,.14,.32,.51]:
        block((jack,.501,-.486),(.087,.074,.007),'a0977d')
        solid((jack,.501,-.511),(.041,.046,.048),shoe,.005)
    label((.615,.501,-.485),.069,.035,'power',rot_y(pi))
    for x in [-.55,.55]:
        solid((x,.619,-.511),(.082,.071,.035),'a49d85',.004)
        for off in [-.022,.022]:
            block((x+off,.619,-.528),(.015,.021,.003),shoe)
    for i,x in enumerate([.644,.65]):
        cord((x,.504,-.456),[(x,.334,-.521),(x-.029,.057,-.539),(x-.109,.011,-.554-i*.014),(.16,.011,-.501),(-.04,.011,-.401)],cable,.006)

def dial(yaw,trim):
    # A four-place account register in the sloping case, with a recessed LCD.
    solid((0,.022,.026),(.142,.004,.139),trim,.0019,.007)
    finishes.keyface((0,.024,.026),(.137,.005,.135),"IvoryBed",.006,(0.,.039))
    solid((0,.027,-.027),(.11,.006,.024),shoe,.002,.004)
    solid((0,.030,-.027),(.103,.002,.021),trim,.0008,.003)
    quad((0,.0311,-.027),.097,.0177,(white,'DialWindow'),rot=top)
    for j in [-1,1]:
        cylinder((j*.061,.0274,-.027),.0027,.003,steel,.0004,sides=12)
        block((j*.061,.029,-.027),(.004,.0004,.0007),shoe)
    for i in range(12):
        xx=(i%3-1)*.034
        zz=(i//3-1.5)*.026+.039
        solid((xx,.026,zz),(.030,.005,.023),shoe,.001,.0024,segments=2)
    # One surface for all movable keycaps. The projected UV identifies each switch.
    with node('BeigePad',(0,.0315,.039),'BeigeBody'):
        for i in range(12):
            col,row=i%3,i//3
            x,z=(col-1)*.034,(row-1.5)*.026
            rect=((col+.009)/3,(row+.011)/4,(col+.991)/3,(row+.989)/4)
            tint=.957+.04*math.sin(4.54*i)
            finishes.cap((x,.0315,z+.039),.027,.021,.012,"DialPad",rect,
                         [tint,tint,tint],radius=.00208,taper=.067,dish=.00031)
    # Pull-out extension card. It stows beneath the left side of the faceplate.
    with node('DialCard',(-.157,.011,.028),'BeigeBody'):
        solid((-.153,.012,.028),(.114,.003,.132),trim,.0013,.004)
        solid((-.157,.0135,.028),(.096,.002,.13),cream,.0008,.003)
        quad((-.157,.0146,.028),.093,.127,(white,'DialCard'),rot=top)
        solid((-.208,.013,.028),(.006,.005,.124),trim,.001,.0015)
        solid((-.21,.014,.028),(.011,.005,.036),('9d866c','Rubber'),.001,.002)
        for j in range(5):
            block((-.211+j*.0014,.0166,.028),(.0006,.0004,.029),shoe)

def monitor():
    case=(white,'Case')
    rim=(white,'CaseDark')
    with frame((-.552,.7605,-.344),rot_y(.59)), node("Computer"):
        with frame((0.,0.,.044)):
            foots(.121,.117)
        # One moulded lower housing under the CRT. A narrow shadow seam
        # separates the removable drive face from the cabinet.
        solid((0,.012,.044),(.288,.013,.277),rim,.003,.009)
        solid((0,.056,.031),(.295,.081,.257),case,.0045,.008)
        solid((0,.056,.160),(.291,.078,.008),rim,.002,.006)
        solid((0,.056,.177),(.296,.082,.030),case,.005,.008)
        solid((0,.098,.044),(.282,.015,.267),rim,.0027,.012)
        with frame((0,.021,.00165)):
            for side in [-1,1]:
                finishes.service_screw((.138*side,.043,.191),.52*side,.00232)
            solid((-.037,.04,.191),(.132,.019,.004),rim,.001)
            block((-.037,.039,.1935),(.103,.004,.001),shoe)
            block((-.086,.034,.195),(.018,.006,.004),cream)
            lamp_led((.074,.034,.194),.002,'DiskLed')
            for i in range(7):
                with frame((.089+.0067*i,.032,.1905),rot_z(pi*.5)):
                    finishes.vents(.021,.0038,rim,shoe)
        # The tapered rubber gland follows the keyboard lead as it bends
        # away from the faceplate. Both rings remain square with the case.
        cylinder((.0344,.02974,.19232),.00662,.00132,shoe,.00034,front,sides=16,fillets=1)
        cylinder((.0344,.02974,.19314),.00574,.00125,('978972','Metal'),.0003,front,sides=16,fillets=1)
        with frame((.0344,.02974,.192),rot_y(.167)@rot_x(.156)):
            cylinder((0.,0.,.0059),.00486,.0094,('5a5348','Rubber'),.00046,front,sides=12,fillets=1,taper=-.267)
            for z,r in [(.004,.00518),(.006,.00489),(.0083,.00449)]:
                cylinder((0.,0.,z),r,.00084,grease,.00022,front,sides=12,fillets=1)
        for j in [-1,1]:
            with frame((j*.1475,.048,.063),rot_y(j*pi*.5)):
                for i in range(4):
                    with frame((0.,.0078*i,.0)):
                        finishes.vents(.086,.0042,case,shoe)
            block((j*.078,.035,-.11),(.032,.019,.018),shoe)
            cord((j*.078,.036,-.11),[(j*.063,.014,-.131),(.083*j,.007,-.195),(.062*j,.007,-.303),(.058*j,-.082,-.359),(.109*j,-.27,-.382)],cable,.0045)
        with frame((0,.219,0),rot_x(-.042)):
            solid((0,0,.021),(.279,.225,.249),rim,.009,.016,segments=6)
            solid((0,0,.071),(.29,.237,.174),case,.008,.012,segments=5)
            for side in [-1,1]:
                with frame((side*.1451,0.,.058),rot_y(side*pi*.5)):
                    for j in range(11):
                        for row in [-1.,1.]:
                            with frame((row*.027,-.049+.0073*j,0.)):
                                finishes.vents(.049,.0045,case,shoe)
                    for i in [-1,1]:
                        for j in [-1,1]:
                            finishes.service_screw((i*.058,j*.086,0.),i*.52+j*.11)
                with frame((side*.1397,0.,-.061),rot_y(side*pi*.5)@rot_z(pi*.5)):
                    for j in range(9):
                        with frame((.021,-.029+j*.007,.0)):
                            finishes.vents(.092,.0044,rim,shoe)
            for j in range(20):
                with frame((-.094+j*.01,.1186,.038),rot_x(-pi*.5)@rot_z(pi*.5)):
                    finishes.vents(.084,.0046,case,shoe)
            solid((0,0,.138),(.296,.026,.244),rim,.003,.005,front)
            solid((0,.0,.162),(.296,.041,.245),case,.005,.008,front,segments=6,fillets=4)
            finishes.reveal(case,rim,shoe)
            quad((0,.0,.193),.236,.184,(white,'Terminal'),sub=28,bulge=.008)
            solid((-.095,-.107,.201),(.049,.002,.0115),rim,.00065,.00136,front)
            label((-.095,-.107,.20212),.045,.0096,'terminal_badge')
            solid((.102,-.106,.201),(.043,.002,.0107),shoe,.00064,.00141,front)
            block((.094,-.106,.2023),(.021,.007,.002),rim)
            lamp_led((.114,-.106,.202),.00241,'SystemLed')
            for j in range(3):
                block((.025+.015*j,-.106,.2017),(.011,.0058,.004),rim)
        with frame((-.1451,.219,.065),rot_y(-pi*.5)):
            label((.004,-.080,.0026),.060,.018,'city_badge')
    # This CRT is the 13-inch chassis. Bake its actual glass position into
    # the mesh for matching collision, desk reflections and terminal framing.
    for sections in objects["Computer"].values():
        for i,(pos,n,c,uv,f) in enumerate(sections):
            sections[i]=(pos*1.075,n,c,uv,f)
    # Sloped 1980s terminal board with a full numeric block.
    with frame((-.393,.787,-.033),rot_y(.304)@rot_x(.223)), node("Keyboard"):
        solid((0,0,0),(.41,.026,.157),rim,.004,.008)
        solid((0,.007,0),(.409,.023,.156),case,.00455,.009,segments=6,fillets=3)
        solid((0,-.003,0),(.410,.002,.157),rim,.0009,.008,segments=6)
        for side in [-1.,1.]:
            for j in range(4):
                solid((.2044*side,.0094,-.046+.007*j),(.001,.0064,.00288),shoe,.00043,.00046,segments=2)
            finishes.service_screw((side*.19,.0007,.0785),side*.35,.0019)
        solid((0,.018,0),(.389,.006,.137),grease,.002,.004)
        # Fourteen years on the same springs: no two caps stand quite alike.
        loose=np.random.default_rng(1983)
        for x,y,w,h,key,mod,col in keyboard():
            px=(x-11.35)*.01664
            pz=(y-2.5)*.0193+(.004 if y>0 else -.002)
            ww,hh=.01664*w-.0014,.0193*h-.0021
            dark=mod and not key.startswith("F")
            if key.strip():
                rect=shop.uv['kbd%d_%d'%(int(y),col)]
            else:
                rect=shop.uv['blank_cap']
            # Stepped profiles under a slightly concave double-shot legend.
            row=int(y)
            slope=[.069,.031,-.021,-.064,-.117,-.138][row]
            difference=.00026*math.sin(col*1.73+row*7.63)
            finger=.00094 if key in "FJ" else .0
            tint=.883+.054*math.sin(col*11.46+row*.923)
            yellow=.088*math.cos(row*2.65+col*6.68)
            sag=loose.normal(0,[.013/max(w,1.),.0085/w,.011])
            with frame((px,.0258+difference+float(loose.normal(0,.00016)),pz),rot_y(sag[1])@rot_x(sag[0])@rot_z(sag[2]/w**1.4)):
                finishes.cap((0,0,0),ww,hh,.0136,"Keytops",rect,
                             [tint,tint*.972,tint*(.93+yellow)],radius=.00153,
                             slope=slope,taper=.107,dish=.00043 if w<3. else .00019)
            if finger>.0:
                block((px,.0325,pz+.00462),(.0046,.00078,.00083),case)
        # Crumbs and lint in the gaps, where no cloth gets.
        for x0,x1,z0,z1,count in [(-.188,.078,-.0405,-.0345,26),(-.170,-.145,-.058,-.044,5),(.068,.118,.0055,.0215,13),(.068,.082,.025,.041,4),(.102,.118,.025,.041,4),
                                  (-.188,.188,.0625,.0665,17),(-.188,.188,-.0655,-.0605,12),(.122,.128,-.05,.06,7)]:
            for x,z in zip(loose.uniform(x0,x1,count),loose.uniform(z0,z1,count)):
                size=loose.uniform(.0004,.0013,2)
                quad((float(x),.02135,float(z)),*size,(['8a7a5e','6b604f','a08c69'][int(x*1e6)%3],'Rubber'),rot=rot_y(float(loose.uniform(0,pi)))@top@rot_x(float(loose.normal(0,.2))))
        for j in range(3):
            lamp_led((.137+.018*j,.018,-.054),.0018,'SystemLed' if j==0 else 'DiskLed',I)
        for x in [-.162,.162]:
            block((x,-.032,-.061),(.037,.03,.022),rim)
        cord((.09,0,-.079),[(.074,-.016,-.117),(.058,-.031,-.144),(.042,-.034,-.177),(.016,-.037,-.23)],('a69579','Rubber'),.003)

def vhf_label(key,x,y,z,w,h):
    quad((x,y,z),w,h,(white,'RadioInk'),vhf_art.REGIONS[key])

def vhf():
    # Front-panel instrument. Four milled stops, a detent wheel and numbered presets.
    vhf_label('face',0,.161,.1613,.36,.092)
    # An extruded frame connects a smoked signal bar and the frequency readout.
    solid((-.002,.183,.164),(.182,.045,.005),alum,.0018)
    solid((-.002,.183,.167),(.179,.042,.004),shoe,.0013)
    quad((-.047,.183,.1691),.083,.038,(white,'LevelGlass'))
    quad((.049,.183,.1691),.072,.034,(white,'Frequency'))
    block((.004,.183,.1693),(.017,.036,.001),grease)
    for i in range(5):
        solid((.004,.198-.0071*i,.16984),(.012,.00174,.0016),(white,'Rim'),.00047,.00047,segments=2,fillets=1)
    for sx in [-.177,.18]:
        for sy in [.116,.204]:
            cylinder((sx,sy,.163),.0034,.004,alum,.0008,front,sides=14)
            for angle in [0.,pi*.5]:
                with frame((sx,sy,.1651),rot_z(.401+angle)):
                    block((0.,0.,0.),(.001,.005,.0004),grease)
    # The speaker plate is stamped with rows of staggered vents.
    shell=('ffffff','Iron')
    rim=('ffffff','Rim')
    solid((.134,.182,.163),(.083,.0041,.045),rim,.0011,.0026,front)
    solid((.134,.182,.165),(.079,.002,.0418),shell,.00082,.0026,front)
    for j in range(7):
        for i in range(11):
            x=.1003+i*.00645+(j%2)*.00321
            y=.1659+j*.00537
            dot((x,y,.16679),.00285,rim,front)
            dot((x,y,.16704),.00235,shoe,front,9)
            # The woven grille is just visible through each aperture.
            with frame((x,y,.16706),rot_z(.59)):
                for k in [-1.,1.]:
                    quad((k*.00089,0,0),.00029,.00361,('63594a','Ink'))
    # The bezel sits at the pointer's depth so parallax doesn't hide the first stop.
    cylinder((-.137,.164,.177),.0432,.0325,rim,.0015,front,sides=52)
    cylinder((-.137,.164,.183),.0422,.027,shell,.0015,front,sides=52)
    arc((-.137,.164,.196),.0414,(0.,2.*pi),.00083,rim,steps=64,sides=7)
    a=np.arange(52)*2*pi/52
    x1,y1,x2,y2=vhf_art.REGIONS['ring']
    v=np.stack((.0405*np.cos(a)-.137,.0405*np.sin(a)+.164,np.full(52,.1967)),axis=-1)
    uv=np.stack(((x2+x1)*.5+(x2-x1)*.5*np.cos(a),(y2+y1)*.5-(y2-y1)*.5*np.sin(a)),-1)
    f=np.stack((np.zeros(50,dtype=int),np.arange(1,51),np.arange(2,52)),-1)
    surface(v,np.tile([0,0,1],(52,1)),f,(white,'RadioInk'),uv)
    with node('TuningMark',(-.137,.164,.204)):
        cylinder((-.137,.164,.201),.023,.013,shell,.0016,front,sides=48)
        cylinder((-.137,.164,.2045),.0224,.003,rim,.00094,front,sides=48)
        cylinder((-.137,.164,.207),.019,.004,rim,.001,front,sides=48)
        cylinder((-.137,.164,.209),.015,.003,shell,.0007,front,sides=48)
        for a in np.arange(30)*pi/15:
            with frame((-.137,.164,.202),rot_z(a)):
                slab((0,.0231,.0005),(.0031,.00266,.0113),rim)
        block((-.137,.179,.211),(.003,.018,.001),(white,'IndexLamp'))
        finishes.service_screw((-.137,.164,.2105),.53,.0032)
    for i in range(4):
        x=-.062+.063*i
        solid((x,.135,.167),(.059,.036,.014),shoe,.0035)
        with node('Preset'+str(i),(x,.135,.175)):
            solid((x,.135,.177),(.053,.031,.018),('827258','Enamel'),.003,.004)
            vhf_label('preset'+str(i),x,.135,.1862,.047,.025)
        for side in [-1.,1.]:
            finishes.service_screw((x+side*.0265,.155,.162),x*17,.00174)
        block((x,.155,.164),(.043,.006,.004),black)
        block((x,.155,.166),(.04,.004,.002),(white,'Band'+str(i)))
    relay_guide()

# The frequency guide folds into the stamped cover on two short
# axles. Each hinge carries a knuckle on either side of the guide.
GUIDE = (.037,.2144,.086)
def relay_guide():
    x,y,z = GUIDE
    shell,rim = (white,'Iron'),(white,'Rim')
    for side in (-1.,1.):
        at=x+side*.099
        solid((at,y-.00345,z+.0049),(.058,.00136,.016),shell,.00057,.0024)
        for s in (-1.,1.):
            cylinder((at+s*.02105,y,z),.00417,.01377,rim,.00049,right,sides=18)
            with frame((at+s*.02105,.21225,z+.009),top):
                finishes.service_screw((0,0,0),s*.42+side,.00148)
        cylinder((at,y,z),.00244,.058,steel,.00059,right,sides=14)
    # A shallow emboss under the legend lets the lid rest within a
    # fraction of a millimetre of the cover. No floating line in profile.
    solid((x,.21143,z-.065),(.282,.0011,.123),shell,.0004,.0021)
    solid((x,.21197,z-.065),(.276,.00062,.119),rim,.00026,.0018)
    with node('RadioGuide',GUIDE):
        for side in (-1.,1.):
            cylinder((x+side*.099,y,z),.00436,.02763,rim,.00057,right,sides=18)
            solid((x+side*.099,y+.0056,z),(.026,.008,.00398),shell,.0008,.00098)
        # The return is folded over a captive piece of printed card.
        solid((x,y+.064,z),(.282,.121,.0042),shell,.00161,.0022)
        solid((x,y+.064,z+.00265),(.279,.118,.0019),rim,.00077,.00146)
        solid((x,y+.064,z+.00372),(.276,.114,.00127),('867b60','Ink'),.00042,.00066)
        quad((x,y+.064,z+.00455),.274,.112,(white,'RadioGuide'))
        for side in (-1.,1.):
            solid((x+side*.139,y+.064,z+.00444),(.00266,.118,.00234),rim,.00084,.001)
            solid((x,y+.064+side*.0574,z+.00424),(.279,.0024,.00192),rim,.00065,.00087)
            for sy in [.0065,.1215]:
                finishes.service_screw((x+side*.132,y+sy,z+.00492),side*.894+sy,.0011)

def radio():
    with frame((-.035,.661,-.318),rot_y(-.048)):
        for x in [-.151,.151]:
            for z in [-.086,.099]:
                foot((x,.103,z))
        # Meter on the top plate at the left of the folding preset guide.
        with frame((-.144,.213,.065),top):
            solid((0,0,-.00034),(.078,.0048,.044),('ffffff','Rim'),.00104,.0018,front)
            solid((0,0,.00121),(.075,.0021,.04),shoe,.00065,.001,front)
            quad((0,0,.0024),.072,.037,(white,'Meter'),shop.uv['meter'])
            with node('VuNeedle',(0,-.016,.003)):
                block((0,-.002,.003),(.001,.025,.001),shoe)
            cylinder((0,-.016,.003),.0025,.0012,(white,'Rim'),.00055,front,sides=16)
        for i in range(3):
            lamp_led((-.176+i*.014,.213,.131),.0034,['SystemLed','RadioLed','DiskLed'][i],I)
        solid((0,.16,-.009),(.376,.102,.276),(white,'Iron'),.005,.008)
        solid((0,.16,.13),(.388,.106,.052),(white,'Iron'),.004,.007,segments=4,fillets=4)
        # Rolled steel cover comes down over the face plate, held by
        # four countersunk screws. The lead edge catches window light.
        solid((0,.2125,.149),(.374,.0022,.012),(white,'Rim'),.00091,.00282)
        for side in [-1.,1.]:
            for z in [-.129,.149]:
                with frame((side*.176,.21346 if z>.0 else .211,z),top):
                    finishes.service_screw((0,0,0),z*6.52+side,.002)
        for j in range(5):
            solid((-.140,.2138,-.008+.0072*j),(.077,.0034,.00262),(white,'Rim'),.00095,.00114)
        with frame((-.141,.2127,-.029),top):
            vhf_label('badge',0.,0.,0.,.077,.019)
            for side in [-1.,1.]:
                finishes.service_screw((side*.036,0.,.0),side*.5,.0019)
        solid((0,.16,.157),(.378,.097,.008),(white,'Rim'),.003,.004)
        for side in [-1.,1.]:
            for h in [.114,.206]:
                solid((side*.143,h,.164),(.059,.002,.005),(white,'Rim'),.0009)
            for h in [.136,.177]:
                with frame((side*.1884,h,-.077),rot_y(side*pi*.5)):
                    finishes.vents(.086,.017,(white,'Iron'),shoe)
            for h in [.129,.189]:
                for z in [-.123,.077]:
                    with frame((side*.1882,h,z),rot_y(side*pi*.5)):
                        finishes.service_screw((0,0,0),z*14.,.00277)
        vhf()
        for s in [-1,1]:
            for h in [.124,.197]:
                cylinder((s*.187,h,.161),.0062,.006,(white,'Rim'),.0011,front,sides=20)
            rope([(s*.187,.124,.156),(s*.187,.124,.177),(s*.187,.135,.181),(s*.187,.191,.181),(s*.187,.197,.176),(s*.187,.197,.155)],.00372,(white,'Rim'),12,5)
        for j in range(17):
            with frame((-.154+j*.019,.211,-.091),rot_x(-pi*.5)@rot_z(pi*.5)):
                finishes.vents(.076,.0085,(white,'Iron'),shoe)
        cord((.13,.126,-.111),[(.171,.107,-.19),(.119,.05,-.245),(.101,-.117,-.242),(.12,-.382,-.245)],cable,.0044)
def transport_key(x,j):
    # Record is locked out on the dispatch copy. The other five symbols
    # are cut into the caps so that the marks follow the moving key.
    keys = ['Record','Back','Forward','Play','Stop','Pause']
    coating=[('a43d21','Enamel'),grease,grease,('898775','Enamel'),grease,grease][j]
    ink=('aaa892','Ink')
    moving = j in [1,3,4]
    hinge = node('Kit'+keys[j],(x,.037,.051)) if moving else contextlib.nullcontext()
    block((x,.0325,.074),(.030,.003,.052),shoe)
    with hinge:
        solid((x,.038,.074),(.027,.019,.047),coating,.003,.004,segments=4)
        for i in range(3):
            block((x,.04762,.087-i*.003),(.022,.001,.0009),shoe)
        with frame((x,.04779,.064)):
            if j==0:
                cylinder((0,0,.0),.0047,.00032,ink,.0001,sides=20)
                cylinder((0,.00017,.0),.0028,.00026,('9a3325','Enamel'),.00007,sides=18)
            elif j in (1,2):
                for offset in (-.004,.004):
                    with frame((offset,0,0),rot_y(pi if j==1 else 0.)):
                        surface([[-.0037,0,-.0054],[-.0037,0,.0054],[.0037,0,0]],[[0,1,0]]*3,[[0,1,2]],ink)
            elif j==3:
                label((0,.0001,0),.026,.011,'button',top)
            elif j==4:
                block((0,0,0),(.0092,.00042,.0092),ink)
            else:
                for dx in [-.003,.003]:
                    block((dx,0,0),(.0034,.00042,.0098),ink)

def outline(w,d,r,n=6):
    """The points round a plate with round corners, and the way out at each."""
    a=(np.linspace(0,pi*.5,n)[None,:]+np.arange(4)[:,None]*pi*.5).ravel()
    out=np.stack((np.cos(a),np.sin(a)),-1)
    return np.repeat([[1,1],[-1,1],[-1,-1],[1,-1]],n,axis=0)*(np.array([w,d])*.5-r)+r*out,out

def between(p,q,n,base,uv=None):
    """The faces between two loops that have the same points."""
    m=len(p)
    faces=joins(2,m)
    v,n=np.vstack((p,q)),np.vstack((n,n))
    turned=np.sum(np.cross(v[faces[:,1]]-v[faces[:,0]],v[faces[:,2]]-v[faces[:,0]])*n[faces[:,0]],axis=1)<0
    faces[turned]=faces[turned,::-1]
    surface(v,n,faces,base,uv)

def moulding(profile,base,n=6):
    """A frame swept round a plate. The profile gives width, depth, corner and
    height, and its faces look to the left of the way outside, up and in."""
    for (w,d,r,y),(w2,d2,r2,y2) in zip(profile,profile[1:]):
        (p,out),(q,_)=outline(w,d,r,n),outline(w2,d2,r2,n)
        side=np.stack((out[:,0]*(y2-y),np.full(len(out),(w-w2)*.5),out[:,1]*(y2-y)),-1)
        between(np.insert(p,1,y,axis=1),np.insert(q,1,y2,axis=1),unit(side),base)

def cassette():
    """Kit's cassette in its bay, oversize like all of the maker's. It lies down
    in a well behind a hinged lid of smoked acrylic, and its hubs lie deeper
    still. The window of the shell shows the wound tape round both of them."""
    skin,trim,up=('2b2824','Gloss'),(white,'Iron'),np.array([0.,1.,0.])
    with frame((-.033,0,-.015)):
        moulding([(.1700,.1100,.0050,.0310),(.1700,.1100,.0050,.0372),(.1682,.1082,.0042,.0382),
                  (.1588,.0988,.0022,.0382),(.1576,.0976,.0018,.0374),(.1576,.0976,.0018,.0316)],trim)
        floor,_=outline(.1580,.0980,.0018,2)
        surface(np.insert(floor,1,.0317,axis=1),np.tile(up,(len(floor),1)),[[0,k+1,k] for k in range(1,len(floor)-1)],shoe)
        moulding([(.1460,.0900,.0040,.0312),(.1460,.0900,.0040,.0341),(.1446,.0886,.0034,.0347)],skin)
        def flat(w,d,r,dz=0.,y=.0347,n=6):
            p,_=outline(w,d,r,n)
            return np.insert(p,1,y,axis=1)+[0.,0.,dz]
        still=np.tile(up,(24,1))
        between(flat(.1446,.0886,.0034),flat(.1360,.0800,.0022),still,skin)
        # The card is one ring round the window. It sits a hair higher.
        card,pane=flat(.1360,.0800,.0022,y=.03486),flat(.1220,.0360,.0178,-.003,y=.03486)
        u=shop.uv['tape']
        def printed(v): return np.stack((u[0]+(v[:,0]/.136+.5)*(u[2]-u[0]),u[1]+(v[:,2]/.080+.5)*(u[3]-u[1])),-1)
        between(card,pane,still,(white,'Atlas'),printed(np.vstack((card,pane))))
        for side in [-1,1]:
            # Half of the pane with a hole over the hub. Seen from the hub its
            # edge is a function of the angle.
            hub=np.array([side*.048,-.003])
            corner=np.arctan2([.018,-.018],[-side*.048]*2)
            a=np.sort(np.concatenate((np.linspace(-pi,pi,32,endpoint=False),corner)))
            ray=np.stack((np.cos(a),np.sin(a)),-1)
            reach=np.full(len(a),1.)
            for k,(x,z) in enumerate(ray):
                lo,hi=.0112,.08
                for _ in range(40):
                    t=(lo+hi)*.5
                    px,pz=side*.048+t*x,t*z
                    over=max(abs(px)-(.061-.0178),0.)
                    inside=side*px>=0. and abs(pz)<=.0186 and (over==0. or np.hypot(over,abs(pz))<=.0186)
                    lo,hi=(t,hi) if inside else (lo,t)
                reach[k]=lo
            rim=np.stack((hub[0]+reach*ray[:,0],np.full(len(a),.03474),hub[1]+reach*ray[:,1]),-1)
            hole=np.stack((hub[0]+.0112*ray[:,0],np.full(len(a),.03474),hub[1]+.0112*ray[:,1]),-1)
            both=np.vstack((rim,hole))
            between(rim,hole,np.tile(up,(len(a),1)),(white,'KitWindow'),np.stack((both[:,0]/.122+.5,(both[:,2]+.003)/.036+.5),-1))
            low=hole-[0.,.0030,0.]
            between(hole,low,np.stack((-ray[:,0],0.*a,-ray[:,1]),-1),shoe)
            surface(low,np.tile(up,(len(a),1)),[[0,k+1,k] for k in range(1,len(a)-1)],shoe)
        for x in [-1,1]:
            for z in [-1,1]:
                cylinder((x*.0702,.0347,z*.0405),.0017,.0006,('6d675a','Metal'),.0002,sides=10)
        # The thicker lip that the heads reach into.
        lip=np.array([[-.050,.0225],[.050,.0225],[.057,.0443],[-.057,.0443]])
        outer=np.insert(lip,1,.0347,axis=1)
        inner=np.insert(lip*[.985,1.]+[[0,.0010],[0,.0010],[0,-.0010],[0,-.0010]],1,.0360,axis=1)
        for k in range(4):
            a,b,c,d=outer[k],outer[k-1],inner[k-1],inner[k]
            n=unit(np.cross(b-a,c-a))
            n=-n if n[1]<0 else n
            surface(np.stack((a,b,c,d)),np.tile(n,(4,1)),[[0,2,1],[0,3,2]] if np.cross(b-a,c-a)@n<0 else [[0,1,2],[0,2,3]],skin)
        surface(inner,np.tile(up,(4,1)),[[0,2,1],[0,3,2]],skin)
        for x,rr in [(-.036,.0026),(.036,.0026),(-.018,.0019),(.018,.0019)]:
            dot((x,.03605,.0335),rr,shoe,sides=14)
        # The lid is bent down along its front edge, where fingers lift it. It
        # was drawn over a form and is not quite flat.
        z=np.r_[np.linspace(-.0462,.0405,9),.0405+.0045*np.sin(np.linspace(0,pi*.5,6)[1:]),.0450]
        y=np.r_[.0379+.0007*(1.-(np.linspace(-1.,1.,9))**2),.0379-.0045+.0045*np.cos(np.linspace(0,pi*.5,6)[1:]),.0322]
        way=np.gradient(np.stack((y,z),-1),axis=0)
        n=unit(np.stack((0.*z,way[:,1],-way[:,0]),-1))
        run=np.r_[0,np.cumsum(np.hypot(np.diff(y),np.diff(z)))]
        x=np.array([-.0776,.0776])
        surface(np.stack((np.tile(x,(len(z),1)),np.repeat(y[:,None],2,1),np.repeat(z[:,None],2,1)),-1),np.repeat(n[:,None],2,1),
                joins(len(z),2,False),(white,'KitDoor'),np.stack((np.tile([0.,1.],(len(z),1)),np.repeat(run[:,None]/run[-1],2,1)),-1))
        for x in [-.054,.054]:
            cylinder((x,.0379,-.0474),.0017,.016,('77726a','Metal'),.0003,rot_z(pi*.5),sides=12)
        for xx in [-.048,.048]:
            with frame((xx,0,-.003)):
                with node('Takeup' if xx>0 else 'Supply',(0,.039,0)):
                    # The hub sits a millimetre down. Its teeth look inwards,
                    # and the spindle of the machine stands between them.
                    a=np.arange(28)*2*pi/28
                    for (r1,y1),(r2,y2) in zip([(.0106,.0318),(.0106,.0334),(.0103,.0337),(.0081,.0337),(.0078,.0334)],
                                               [(.0106,.0334),(.0103,.0337),(.0081,.0337),(.0078,.0334),(.0078,.0318)]):
                        out=np.stack((np.cos(a),0*a,np.sin(a)),-1)
                        between(out*r1+[0,y1,0],out*r2+[0,y2,0],unit(out*(y2-y1)+up*(r1-r2)),'c9bda2')
                    for k in np.arange(6)*pi/3:
                        with frame((0,.0327,0),rot_y(k)):
                            solid((0,0,.0066),(.0024,.0016,.0030),('c3b79d','Ink'),.0003,.0004,segments=1,fillets=1)
                    cylinder((0,.0322,0),.0040,.0030,('57534a','Metal'),.0005,sides=16)
                    block((0,.03375,0),(.0062,.0002,.0011),shoe)
                    # A factory witness mark and two imbalanced pips reveal spin.
                    with frame((0,.0337,0),rot_y(.37 if xx<0 else 1.)):
                        block((0,.00006,.0092),(.0034,.00022,.0021),('97382a','Enamel'))
                        for dx in [-.0013,.0013]:
                            cylinder((dx,.00006,-.0092),.0006,.0002,grease,.00005,sides=8)

def speaker():
    """Fifteen slots through a raised plate of the same metal, black cloth behind."""
    metal,up=(white,'Iron'),np.array([0.,1.,0.])
    with frame((.091,0,-.022)):
        moulding([(.0626,.1336,.0016,.0312),(.0626,.1336,.0016,.0330),(.0610,.1320,.0006,.0337)],metal,3)
        quad((0,.0318,0),.058,.129,shoe,rot=top)
        for j in range(15):
            with frame((0,0,(j-7)*.0088)):
                plate,_=outline(.0610,.0088,.00005,3)
                slot,_=outline(.0504,.0046,.0022,3)
                between(np.insert(plate,1,.0337,axis=1),np.insert(slot,1,.0337,axis=1),np.tile(up,(12,1)),metal)
                moulding([(.0504,.0046,.0022,.0337),(.0496,.0038,.0018,.0332),(.0496,.0038,.0018,.0317)],metal,3)

def vcr():
    # Mono cassette voice logger. The keys pivot on a shared steel axle.
    with frame((.373,.7605,-.168),rot_y(-.128)):
        foots(.107,.085)
        # The tilted deck seats in a drawn trapezoidal shell. Its lower
        # return stays parallel to the desk, clear of the four rubber feet.
        slope=.278
        iron,rim=(white,'Iron'),(white,'Rim')
        telephone.rolled([(0,-1,0,-.0065),(0,cos(slope),sin(slope),.068*cos(slope)+.0188),
                         (1,0,0,.1329),(-1,0,0,.1329),(0,0,1,.112),(0,0,-1,.101)],.0052,iron)
        solid((0,.011,.005),(.264,.008,.209),shoe,.003,.008)
        # Brushed face inset, two recessed 1/8" sockets, knurled level
        # wheel, factory ID and speaker vents on the front and sides.
        solid((0,.0303,.11165),(.247,.0022,.028),iron,.00072,.00217,front)
        solid((0,.0303,.11254),(.242,.00153,.025),iron,.00053,.00212,front)
        for side in [-1.,1.]:
            finishes.service_screw((.114*side,.03,.11329),side*.748,.00248)
            for j in range(8):
                with frame((side*.13295,.039,.034-j*.012),rot_y(side*pi*.5)@rot_z(pi*.5)):
                    finishes.vents(.037,.005,iron,shoe)
        for x in [.029,.05]:
            cylinder((x,.03,.1138),.0066,.0025,shoe,.00063,front,sides=20)
            cylinder((x,.03,.11475),.0058,.0026,rim,.00071,front,sides=8)
            cylinder((x,.03,.11611),.00366,.0012,alum,.00037,front,sides=24)
            cylinder((x,.03,.11668),.00239,.0011,shoe,.00046,front,sides=16)
        solid((.086,.03,.11372),(.039,.0021,.014),shoe,.00085,.0013,front)
        cylinder((.086,.03,.095),.023,.009,iron,.00127,sides=36)
        for j in range(-5,6):
            with frame((.086,.03,.095),rot_y(j*.121)):
                solid((0,0,.023),(.00117,.009,.001),rim,.00031,.00054,segments=1,fillets=1)
        for j in range(3):
            with frame((-.083,.023+j*.007,.11333)):
                finishes.vents(.04,.00348,iron,shoe)
        vhf_label('recorder',-.015,.03,.1135,.076,.016)
        with frame((0,.068,0),rot_x(slope)):
            solid((0,.024,0),(.269,.015,.224),(white,'CaseDark'),.004,.006)
            solid((0,.018,.11147),(.252,.00224,.00284),iron,.00085,.001)
            for side in [-1,1]:
                for z in [-.098,.096]:
                    cylinder((side*.125,.03175,z),.0034,.0016,alum,.00038,sides=14)
                    with frame((side*.125,.0326,z),rot_y(side*.73+z*4.)):
                        block((0,0,0),(.0046,.00031,.00069),shoe)
            cassette()
            speaker()
            for j in range(6):
                transport_key(-.1+j*.031,j)
            lamp_led((.092,.032,.069),.005,'TapeLed',I)
            label((-.03,.032,-.089),.153,.023,'night',top)
        cord((0,.028,-.11),[(-.065,-.034,-.177),(-.263,-.051,-.204),(-.305,-.047,-.382),(-.27,-.171,-.431),(-.19,-.436,-.466),(.092,-.447,-.376),(.151,-.317,-.366)])

def fan():
    with frame((-1.143,.7605,-.258),rot_y(.188)):
        dark=('235454','Metal')
        solid((0,.006,0),(.212,.012,.241),shoe,.004,.07)
        solid((0,.023,0),(.215,.036,.24),teal,.016,.077,taper=-.101)
        solid((0,.047,-.015),(.121,.032,.101),dark,.012,.04)
        for j in range(4):
            solid((-.032+j*.022,.045,.075),(.018,.015,.032),cream if j else 'ae5432',.003,.005)
        cylinder((0,.156,-.023),.023,.207,steel,.004)
        cylinder((0,.096,-.023),.032,.084,teal,.004)
        cylinder((0,.227,-.023),.036,.058,teal,.006)
        cord((0,.023,-.104),[(.094,.014,-.207),(.118,.012,-.313),(.079,-.087,-.369),(.08,-.491,-.375),(-.207,-.645,-.354),(-.584,-.479,-.323),(-.611,-.259,-.302)])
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
                    arc((0,0,z),r,(0,2*pi),.0015 if r<.183 else .0028,steel,steps=64,sides=3 if r<.183 else 4)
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

def leaf(c,w,d,rise,key=None,rot=I,cells=(16,20),tint=white):
    """A sheet lying at c. rise(x,z) tells how far it stands up there."""
    u,v=np.meshgrid(np.linspace(0,1,cells[0]+1),np.linspace(0,1,cells[1]+1))
    x,z=(u-.5)*w,(v-.5)*d
    y=rise(x,z)
    e=.0004
    n=np.stack((rise(x-e,z)-rise(x+e,z),np.full_like(x,2*e),rise(x,z-e)-rise(x,z+e)),-1)
    n/=np.linalg.norm(n,axis=-1,keepdims=True)
    if key:
        r=shop.uv[key]
        uv=np.stack((r[0]+u*(r[2]-r[0]),r[1]+v*(r[3]-r[1])),-1)
    else:
        uv=np.broadcast_to(blank(),(*x.shape,2))
    with frame(c,rot):
        surface(np.stack((x,y,z),-1),n,joins(cells[1]+1,cells[0]+1,False),(tint,'Sheet'),uv)

def blank():
    """The bare foot of the incident form."""
    r=shop.uv['form']
    return (r[0]+.62*(r[2]-r[0]),r[1]+.967*(r[3]-r[1]))

def bundle(c,w,h,d,rot=I,tint=white):
    """Some sheets that were squared up together."""
    with frame(c,rot):
        for xyz,ww,hh,turn in [((0,0,d/2),w,h,I),((0,0,-d/2),w,h,rot_y(pi)),((0,h/2,0),w,d,top),
                               ((w/2,0,0),d,h,rot_y(pi*.5)),((-w/2,0,0),d,h,rot_y(-pi*.5))]:
            quad(xyz,ww,hh,(tint,'Sheet'),(*blank(),*blank()),rot=turn)

def gem(bent=0.,size=.0295):
    """A wire paper clip. One that was bent open stays bent."""
    w=.0044*size/.0295
    run=[]
    def bend(cz,r,x0,a0,a1,n=7):
        run.extend((x0+r*cos(a),0.,cz+r*sin(a)) for a in np.linspace(a0,a1,n))
    run.append((w,0,.0020))
    bend(size*.5-w,w,0.,0.,pi)
    bend(-size*.5+w*.87,w*.87,-w*.13,pi,2*pi)
    bend(size*.5-w*1.9,w*.76,-w*.02,0.,pi)
    run.append((-w*.78,0,-.0045))
    out=np.array(run)
    # The inner loop lies over the outer one by a wire.
    out[:,1]=.0004+.0008*(np.arange(len(out))>14)
    if bent:
        k=np.arange(len(out))>8
        out[k]=(out[k]-out[8])@rot_y(-bent)@rot_x(-.22).T+out[8]
        out[:,1]-=out[:,1].min()-.0004
    return out

def papers():
    with frame((-.987,.7605,.214),rot_y(.06)):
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
    with frame((1.058,.7605,.207),rot_y(-.117)):
        # A pad of forms as the last three shifts have left it.
        rng=np.random.default_rng(97)
        y=.0002
        for i in range(13):
            h=float(rng.uniform(.0004,.0009))
            slip=rng.normal(0,.0008,2)
            bundle((slip[0]+(.006 if i==8 else 0),y+h*.5,slip[1]),.202,h-.00012,.268,rot_y(rng.normal(0,.005)-(.034 if i==8 else 0)),
                   ['ffffff','f4ecd8','fffaf0'][i%3])
            y+=h
        def settled(x,z):
            # The writing board holds it down on this side.
            q=np.maximum(0.,np.maximum(np.abs(x+.052)-.05,np.abs(z-.023)-.08))
            return 1.-np.exp(-(q/.030)**2)
        def lifted(x,z,to,start,much):
            return much*np.maximum(0.,.5*(x/.101+to*z/.134)-start)**1.8
        def under(x,z):
            return .0004+settled(x,z)*(.0016*np.exp(-np.abs(x-.099)/.02)+.0010*np.exp(-np.abs(z+.044)/.02)+lifted(x,z,1.,.62,.045))
        def upper(x,z):
            crease=np.abs(z+.044+.012*x)
            return .0010+under(x,z)+settled(x,z)*(.0030*np.exp(-crease/.013)+.0011*np.sin(17.*x+1.)**2+.0016*np.exp(-np.abs(x-.101)/.017)
                +lifted(x,z,1.,.60,.050)+lifted(x,z,-1.,.68,.060))
        leaf((.004,y,.001),.202,.268,under,'form',rot_y(.021),(18,24),'f3e6cd')
        leaf((-.001,y,-.002),.201,.267,upper,'form',rot_y(-.012),(18,24))
        with frame((.071,y+.0022,-.127),rot_y(.13)):
            rope(gem(),.00042,steel,6)
        with frame((-.052,y+.0011,.023),rot_y(.247)):
            solid((0,.0028,0),(.099,.0036,.168),('6a4a35','Ink'),.0012,.005)
            for i in range(5):
                bundle((float(rng.normal(0,.0005)),.0056+i*.0014,float(rng.normal(0,.0005))),.0925,.0012,.1595,rot_y(rng.normal(0,.004)),'f6efdf')
            leaf((0,.0123,0),.0925,.159,lambda x,z:.0002+.0026*np.exp(-np.abs(z-.0795)/.012)+.034*np.maximum(0.,.5*(-x/.046+z/.08)-.60)**1.8,'form',I,(12,16))
            # A binding of gauze and glue across the head.
            solid((0,.0092,-.0785),(.0932,.0078,.0052),('5a2119','Ink'),.0008,.001)
            # Ball pen with a spring clip.
            with frame((.021,.0172,.006),rot_y(-.16)):
                biro=('223a52','Gloss')
                cylinder((0,0,.012),.0042,.098,biro,.0004,front,sides=14)
                cylinder((0,0,-.050),.0046,.031,('1b2c3e','Gloss'),.0009,front,sides=14)
                cylinder((0,0,.0655),.0032,.012,steel,.0002,front,sides=12,taper=-.12)
                cylinder((0,0,.0722),.0007,.0030,steel,.0002,front,sides=7)
                cylinder((0,0,-.0675),.0021,.0055,steel,.0008,front,sides=10)
                solid((0,.0056,-.045),(.0026,.0007,.034),steel,.0003,.0011)
                solid((0,.0050,-.0600),(.0026,.0024,.0026),steel,.0003,.0008)
    # It leans back a little less than it could, so that the seat does not get
    # the exit sign in the glass.
    with frame((1.084,.8541,-.326),rot_y(-.46)@rot_x(-.18)):
        corner.picture((white,'Photo'))
    with frame((.948,.761,.011),rot_y(-.233)):
        # Torn off a pad, carried in a pocket.
        leaf((0,-.0003,0),.121,.096,lambda x,z:.0003+.0024*np.exp(-np.abs(x+.006)/.011)+.0046*np.exp(-np.abs(x-.0605)/.012)
             +.0026*np.exp(-np.abs(x+.0605)/.010)+.0010*np.sin(41.*z+2.)**2,'motel',I,(22,12),'cfc4b2')
    litter()
    # Ceramic diner cup and standing coffee.
    with frame((.174,.7605,-.038),rot_y(-.18)), node('ShiftCup'):
        stoneware.make_shell()
        # Irregular tide mark, meniscus and a few pin bubbles at the lip.
        arc((0,.099,.0004),.0433,(-.57,3.86),.00049,('754a2c','Gloss'),top,35)
        cylinder((0,.093,0),.0433,.003,('251308','Brew'),.001,sides=48)
        arc((0,.0946,0),.0432,(0,pi*2),.00093,('4c2a12','Gloss'),top,48)
        for i in range(14):
            a=-.81+i*.089+.016*sin(i*7.1)
            r=.0412-.0017*sin(2.3*i)**2
            size=.00062+.00058*cos(i*1.4)
            arc((r*cos(a),.0946,r*sin(a)),size,(0,2*pi),.00019,('b38a5f','Gloss'),top,7,sides=4)
    with frame((1.174,.7605,-.044),rot_y(1.1)):
        corner.tin()
        corner.pencils()

def litter():
    """What nobody has swept up. Nothing here is larger than a finger nail,
    apart from a clip that somebody bent while he was on the line."""
    rng=np.random.default_rng(1997)
    floor=.7603
    shade=('150b06','Ink')
    def pieces(cx,cz,sx,sz,count):
        for x,z in zip(rng.normal(cx,sx,count),rng.normal(cz,sz,count)):
            yield float(x),float(z),float(rng.uniform(0,2*pi))
    # Rubbings of the eraser, brushed off the log.
    for x,z,a in [*pieces(.196,.205,.017,.030,17),*pieces(.170,.262,.012,.010,6)]:
        length=float(rng.uniform(.0008,.0030)); r=float(rng.uniform(.00022,.00046))
        with frame((x,floor+r,z),rot_y(a)):
            k=float(rng.uniform(-.4,.4))*length
            rope([(-length*.5,0,0),(0,float(rng.uniform(0,.5))*r,k),(length*.5,0,0)],r,(['6f5a55','4d423e','87665c'][int(x*9e5)%3],'Ink'),5)
            quad((0,-r+.00004,0),length*.9+2.*r,3.4*r,shade,rot=top)
    # Toast, at the mug and in front of the keyboard.
    for x,z,a in [*pieces(.236,.030,.016,.012,11),*pieces(-.215,.030,.045,.010,10),*pieces(.60,.115,.05,.03,6)]:
        r=float(rng.uniform(.0004,.0011))
        with frame((x,floor,z),rot_y(a)):
            slab((0,r*.62,0),(r*1.9,r*1.2,r*1.5),(['a87a45','7c5429','c79c60'][int(z*9e5)%3],'Ink'),rot_x(.3)@rot_z(.4))
            quad((0,.00004,0),r*2.5,r*2.1,shade,rot=top)
    # Dots from the punch.
    for x,z,a in [*pieces(.918,.262,.016,.030,3)]:
        with frame((x,floor+.0002,z),rot_y(a)@rot_x(float(rng.normal(0,.04)))):
            cylinder((0,0,0),.0028,.00013,('b3a88c','Ink'),.00002,sides=14,fillets=1)
    # Staples pulled from a report.
    for x,z,a in [(.842,.172,.6),(.871,.205,2.1)]:
        with frame((x,floor+.0003,z),rot_y(a)):
            rope([(-.0062,.0003,.0021),(-.0058,.0001,.0002),(.0057,.0001,0),(.0052,.0012,.0024)],.00028,steel,5)
    with frame((.236,floor,.118),rot_y(.9)):
        rope(gem(.46,.036),.00056,('d8d5c4','Chrome'),6)
    # A rubber band off the morning mail.
    a=np.linspace(0,2*pi,30)
    loop=np.stack((.021*np.cos(a)+.004*np.cos(3*a+.6),.0006+.0011*np.maximum(0,np.sin(2*a+1.))**2,.013*np.sin(a)+.0035*np.sin(2*a)),-1)
    with frame((.796,floor,.066),rot_y(.5)):
        rope(loop,.00062,('9a6f3f','Rubber'),6)

def make():
    if not shop.uv:
        shop.make()
    dial_art.make()
    vhf_art.make()
    # The farther away it stands, the coarser its roundings may be.
    model.fine=.0005
    table()
    model.fine=.001
    fan()
    model.fine=.0002
    telephone.phone('Red',.314,.349,-.632,dial,lamp_led,label)
    telephone.phone('Beige',*telephone.IVORY_POSITION,telephone.IVORY_YAW,dial,lamp_led,label)
    model.fine=.00027
    monitor()
    radio()
    vcr()
    papers()
    model.fine=0.
    aging.bake()
    # The coiled leads have to match the lifted ones ring by ring. A cap that
    # is collapsed loses its flat top before it loses anything else.
    leads=('RedCord','BeigeCord')
    caps=(('RedBody','RedKeys'),('BeigePad','DialPad'),('Keyboard','Keytops'))
    slim.reduce(objects,origins,ROOT,(*leads,*caps,*model.leads,*model.panes,'KitWindow'),{'RedSet':1.25,'BeigeSet':1.6,'Keyboard':1.6})
    unseen.strip(objects,ROOT,('Stationery','Computer','Keyboard','RedBody','BeigeBody'),aging.placed,rest=leads)
    write(OUT/'console.glb')

if __name__=='__main__':
    make()
