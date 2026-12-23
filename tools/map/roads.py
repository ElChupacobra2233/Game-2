"""Bellwether County's 1997 flood operations map, at 700 dots per mile."""
import sys
from math import cos, sin, pi, radians
import numpy as np
import printshop
import survey
from PIL import Image, ImageChops, ImageDraw, ImageFilter
from printshop import Sheet, BLACK, GREEN, BLUE, RED, DARK, PAPER, spline, walk, font

sheet = Sheet()
draw, rng = sheet.draw, sheet.rng
label,line,circle,box = sheet.label, sheet.line, sheet.circle, sheet.box
water, shoal = "#467e8b","#87adb1"
rim = "#4a5550"
deep = "#132c2a"    # The green of a name that crosses water or trees.
road_color,road_casing = "#fff6d6","#5a5846"
gold = "#edb766"
left,top,right,bottom = 100,260,2900,1820

def terrain():
    # A lighter second impression of the same relief as the field edition.
    # Lane colours and emergency notes remain visible under the route acetate.
    relief = survey.Survey()
    relief.tracts()
    relief.orchard_ink()
    relief.high_water(labels=False)
    plate = relief.wall_relief().filter(ImageFilter.UnsharpMask(radius=2.,percent=76,threshold=6))
    sheet.img.paste(Image.blend(sheet.img, plate, .81))

def roof(x,y,w,h,tone):
    # Small offset and ridge line reproduce the roof prints on the aerial.
    shade = "#887a60"
    box((x+3,y+3,x+w+3,y+h+3),shade)
    box((x,y,x+w,y+h),tone,"#514b3d",1)
    line([(x+1,y+1),(x+w-1,y+1)],"#bbab87",2)
    if w>18:
        line([(x+1,y+h*.47),(x+w-1,y+h*.47)],"#6a604e",2)
    if w>25:
        for i in range(6,w-2,11):
            line([(x+i,y+2),(x+i,y+h-2)],shade,1)

def crown(x,y,size):
    circle(x+2,y+3,size,"#9b9061")
    circle(x,y,size,"#505d42")
    circle(x-1,y-1,size*.65,rng.choice(["#849259","#768354","#93995e"]))

def blocks(x,y,cols,rows,w,h):
    for i in range(cols):
        for j in range(rows):
            X,Y = x+i*w,y+j*h
            # Narrow street lots at the edge of the valley, larger footprints
            # and loading yards on the main drag. Keep vacant parcels.
            commercial = 965<=Y+h*.5<=1055
            lots = 3 if commercial else rng.choice((3,4,4,5))
            box((X+4,Y+4,X+w-5,Y+h-5),rng.choice(["#d7c8ad","#e2d6b8","#d8cdb0"]),"#b6a484",2)
            line([(X+5,Y+h*.51),(X+w-6,Y+h*.51)],"#ae987a",1)
            for k in range(lots):
                lot=(w-12)/lots
                start=X+6+lot*k
                if k:line([(start,Y+6),(start,Y+h-6)],"#b1a483",1)
                for s in (0,1):
                    y0=Y+7+s*(h-14)*.5
                    if rng.random()<.15:
                        for _ in range(rng.randint(1,3)):
                            crown(start+lot*rng.uniform(.26,.72),y0+h*rng.uniform(.08,.28),rng.uniform(3,5))
                        continue
                    a=min(lot-5,rng.choice((19,22,25)) if commercial else rng.randint(10,18))
                    b=19 if commercial else rng.randint(8,15)
                    u=start+2+rng.random()*(lot-a-4)
                    v=y0+3+rng.random()*max(0,(h-14)*.5-b-5)
                    if lot-a>7 and rng.random()>.44:
                        line([(u+a*.5,v+b*.45),(u+a*.5,Y+5+s*(h-10))],"#a89476",2)
                    roof(u,v,a,b,rng.choice(["#8e7b62","#726856","#9a876e","#7b6954"]))
    for j in range(rows+1):
        road([(x,y+j*h),(x+w*cols,y+j*h)],5,path_casing="#958769",casing=3)
    for i in range(cols+1):
        road([(x+i*w,y),(x+i*w,y+h*rows)],5,path_casing="#958769",casing=3)

def orchards(x,y,w,h):
    for u,v in [(x,x+w*.43),(x+w*.43+10,x+w)]:
        box((u,y,v,y+h),rng.choice(["#d5cc97","#d1cb9c","#c8c095"]),"#878655",2)
        for i in range(round(u)+11,round(v)-5,18):
            line([(i,y+5),(i,y+h-5)],"#a5a373",2)
            for j in range(12,h-5,18):
                if rng.random()<.046: continue
                crown(i+rng.uniform(-1,1),y+j+rng.uniform(-1,1),rng.choice([5,6]))

def river():
    # Bellwether River, north reservoir to south canyon.
    creek = spline([(67,1744),(259,1630),(412,1562),(692,1522),(898,1598),(1177,1601),(1430,1667)])
    line(creek,water,12)
    line(creek,shoal,6)
    bank = spline(survey.RIVER)
    for width,color in [(102,BLUE),(97,shoal),(73,water),(56,"#467684")]:
        line(bank,color,width)
    for x,y,a in walk(bank,5):
        # One side of each shelf holds pale sand after the spring runoff.
        for s in (-1,1):
            spread=rng.randint(28,43)
            line([(x-s*spread*sin(a),y+s*spread*cos(a)),
                  (x+9*cos(a)-s*34*sin(a),y+9*sin(a)+s*34*cos(a))],water,2)
        if rng.random()<.13:
            line([(x,y),(x+12*cos(a),y+12*sin(a))],shoal,2)
    for x in range(1420,1640,35):
        line([(x,433),(x,508)],BLACK,10)
    box((1410,438,1630,498),rim,BLACK,4)

def road(path,width=17,fill=road_color,path_casing=road_casing,curve=False,casing=8):
    if curve:
        path = spline(path)
    line(path,path_casing,width+casing)
    line(path,fill,width)

def dashed(path,c,width,period=22):
    for x,y,a in walk(path,period):
        line([(x,y),(x+period*.57*cos(a),y+period*.57*sin(a))],c,width)

def bridge(x,y,length):
    line([(x-length,y),(x+length,y)],BLACK,55)
    line([(x-length-14,y),(x+length+14,y)],gold,30)
    for i in range(x-length+6,x+length-8,15):
        line([(i,y-20),(i+7,y-23),(i+14,y-20)],"#9b9683",2)
        line([(i,y+22),(i+7,y+19),(i+14,y+22)],"#928978",2)
    for i in range(x-length+4,x+length-12,28):
        line([(i,y),(i+11,y)],PAPER,2)
    for s in (-1,1):
        for t in (-1,1):
            line([(x+length*s,y+25*t),(x+(length+13)*s,y+36*t)],BLACK,8)
            box((x+length*s-7,y+25*t-7,x+length*s+7,y+25*t+7),BLACK)

def roads():
    road([(90,1000),(715,1000),(1610,1000),(2390,1000),(2550,1090),(2660,1140),(2930,1140)],29,gold)
    road([(715,1000),(715,1508),(2280,1508),(2330,1420),(2390,1000)],22)
    road([(715,1000),(695,835),(804,706),(819,593),(918,535),(1020,554),
          (1146,469),(1402,468),(1642,468),(1840,458),(2040,566),(2206,562),
          (2305,640),(2254,731),(2384,838),(2390,1000)],17,curve=True)
    road([(920,541),(703,405),(548,439),(459,367),(418,245)],13,curve=True)
    road([(2207,561),(2328,436),(2503,377)],9)
    road([(2255,731),(2110,731),(1920,764),(1920,1000)],13)
    road([(2650,1140),(2650,708),(2550,562),(2200,562)],14)
    road([(2650,1140),(2660,1251),(2790,1452),(2752,1655),(2790,1840)],13,curve=True)
    road([(715,1340),(1395,1340),(1395,1000)],16)
    road([(715,1363),(364,1363),(293,1505),(431,1685)],12,curve=True)
    road([(125,646),(495,646),(495,997)],12)
    road([(714,999),(694,841),(1072,780),(1395,780),(1395,1000)],13)
    road([(1158,1000),(1158,1140),(1248,1140)],12)
    road([(2256,1170),(2256,1268),(2352,1268)],12)
    road([(1944,1508),(2104,1695),(2460,1840)],13)
    bridge(1610,1000,94)
    bridge(1710,1508,86)
    # The metal catwalk on the water main is distinct from the highway bridge.
    line([(1395,780),(1920,764)],PAPER,19)
    dashed([(1395,780),(1920,764)],GREEN,9,23)
    # Between the depot and the yard the spur is bored beneath North Fork
    # and Fire 2's access lane. Only the Low Road crossing has rails at grade.
    for track in [spline([(1030,219),(1070,397)]),
                  spline([(1140,832),(1170,892),(1175,997),(1175,1130),(1280,1155)])]:
        line(track,PAPER,29)
        for x,y,a in walk(track,14):
            line([(x+13*sin(a),y-13*cos(a)), (x-13*sin(a),y+13*cos(a))],BLACK,4)
        line(track,BLACK,10)
        line(track,PAPER,4)
    for x,y,d in [(1070,397,1),(1140,832,-1)]:
        # Two portal wings and a dark lintel at each end of the tunnel.
        line([(x-36*d,y-17*d),(x-24*d,y),(x+24*d,y),(x+36*d,y-17*d)],BLACK,7)
        draw.pieslice((x-17,y-16,x+17,y+16),0 if d>0 else 180,180 if d>0 else 360,BLACK)
    # District hydro feeder runs from the service dam to the county radio tower.
    feed = [(1517,460),(1405,597),(1356,728),(1340,1384),(773,1384),(725,1340)]
    dashed(feed,"#8a4947",4,13)
    dashed([(1517,460),(1647,385),(2230,385),(2503,377)],"#8a4947",4,13)
    for x,y,a in walk(feed,150):
        circle(x,y,7,PAPER,"#8a4947",4)
    # Reopen the intersections after inking the line casings.
    for x in [495,715,1395,1920,2390]:
        line([(x-19,1000),(x+19,1000)],gold,29)
    for x,y in [(715,1340),(715,1508),(2390,1000),(2255,731),(1395,780),(1395,1340)]:
        circle(x,y,12,PAPER,BLACK,3)

def buildings():
    for p in [[(1190,1060),(1230,1110),(1190,1180),(1275,1248),(1310,1120)],
              [(2125,900),(2155,947),(2241,890),(2251,945)],
              [(340,825),(401,815),(340,863),(375,902)],
              [(363,1130),(465,1130),(475,1180)],
              [(1927,720),(1990,720),(2060,720)],
              [(1230,700),(1310,700),(1310,746)],
              [(1355,1250),(1415,1242),(1283,1288)]]:
        for x,y in p:
            roof(x,y,rng.randint(35,65),rng.randint(23,42),"#736854")
            box((x+8,y+5,x+19,y+16),"#b3a086")

def pin(x,y,code="",color=GREEN,r=28):
    circle(x,y,r+6,PAPER)
    circle(x,y,r,color)
    if code:
        label(x,y-1,code,round(r*1.26),"narrow",PAPER)
    else:
        circle(x,y,r*.4,PAPER)

def sign(x,y,text,size=47,ink=BLACK,fill=PAPER):
    w = font("narrow",size).getlength(text)/2+14
    h = size*.6
    box((x-w,y-h,x+w,y+h),fill,ink,3)
    label(x,y-1,text,size,"narrow",ink)

def tints():
    """What is left of the sheet once its lines are taken off, a little lighter on dry land."""
    small = (sheet.w//4,sheet.h//4)
    flat = sheet.img.resize(small,Image.Resampling.BOX).filter(ImageFilter.MedianFilter(11)).filter(ImageFilter.GaussianBlur(1.2))
    wet = Image.eval(ImageChops.subtract(flat.getchannel("B"),flat.getchannel("R")),lambda d: min(255,8*d)).filter(ImageFilter.GaussianBlur(3))
    land,sea = [Image.blend(flat,Image.new("RGB",small,PAPER),light) for light in (.36,.10)]
    return Image.composite(sea,land,wet).resize(sheet.img.size,Image.Resampling.BICUBIC)

def name(x,y,text,size=43,ink=BLACK,angle=0,face="narrow",clear=6):
    # The lines are scraped off the plate around a name. The tints run on beneath it.
    f = font(face,size)
    w,h = round(f.getlength(text))+8*clear,3*size
    bare = Image.new("L",(w,h))
    ImageDraw.Draw(bare).text((w/2,h/2),text,font=f,fill=255,anchor="mm",stroke_width=clear)
    if angle:
        bare = bare.rotate(angle,Image.Resampling.BICUBIC,expand=True)
    bare = bare.filter(ImageFilter.GaussianBlur(1.))
    X,Y = round(x-bare.width/2),round(y-bare.height/2)
    sheet.img.paste(plates.crop((X,Y,X+bare.width,Y+bare.height)),(X,Y),bare)
    label(x,y,text,size,face,ink,angle=angle)

def tape(x,y,long,high,angle):
    """Masking tape torn off by hand, for a note where no pen shows on the print."""
    pick = np.random.default_rng([sheet.seed,x,y])
    a = radians(angle)
    W = round(long*.5+40)
    H = round(high*.5+long*.5*abs(sin(a))+34)
    v,u = np.mgrid[-H:H,-W:W].astype("f")
    along,over = u*cos(a)-v*sin(a), u*sin(a)+v*cos(a)
    def uneven(at,step,size):
        n = round((at.max()-at.min())/step)+3
        return np.interp(at,at.min()+step*np.arange(n),pick.normal(0,size,n))
    ends = [uneven(over,5.,2.6)+uneven(over,17.,4.) for _ in range(2)]
    inside = np.minimum(np.minimum(along+long*.5+ends[0],long*.5-along+ends[1]),high*.5-abs(over+uneven(along,60.,.7)))
    lies = np.clip(inside+.5,0,1)
    box_of = (x-W,y-H,x+W,y+H)
    under = np.asarray(sheet.img.crop(box_of),"f")
    shade = np.asarray(Image.fromarray(np.uint8(np.roll(lies,(4,2),(0,1))*255)).filter(ImageFilter.GaussianBlur(3)),"f")/255
    under *= (1-.34*shade)[...,None]
    # Crepe paper, its ridges across the strip, and the dirt that keeps to its edges.
    crepe = uneven(along+.05*over+uneven(over,9.,.8),2.4,4.6)+uneven(along,46.,4.)
    crepe -= 20*np.exp(-np.maximum(inside,0)/3.4)+7*np.exp(-np.maximum(inside,0)/15.)
    strip = np.array([229,211,163],"f")+crepe[...,None]*np.array([.9,1.,1.12],"f")
    strip = strip*.87+np.asarray(Image.fromarray(np.uint8(under)).filter(ImageFilter.GaussianBlur(1.5)),"f")*.13
    laid = under+(strip-under)*lies[...,None]
    sheet.img.paste(Image.fromarray(np.uint8(np.clip(laid,0,255))),box_of[:2])

def places():
    global plates
    plates = tints()
    # Northern rim.
    pin(487,418,"1",RED)
    name(349,362,"FIRE 1",46)
    name(333,410,"single siren",36,GREEN)
    name(783,345,"BELL PEAK   2,610 FT",33,GREEN)
    draw.polygon([(557,365),(576,325),(595,365)],GREEN)
    name(1280,336,"Reservoir",40,BLUE,0,"italic")
    name(1530,414,"HYDRO DAM",40,BLACK)
    name(1822,335,"R I D G E   C U T",55)
    for _ in range(3):  # The wax holds badly on the green. Whoever wrote this went over it.
        label(1925,412,"one lane • no shoulder",55,"orders",RED,angle=-5)
    sheet.drag([(1747,442),(1875,458),(2101,488)],RED,"wax",8)
    pin(2495,377,"TX")
    name(2670,382,"RADIO TOWER",44)
    name(2564,492,"EL. 2,405 FT",31,GREEN)
    # West of the river.
    name(330,555,"MILL ORCHARDS",38,GREEN)
    name(329,602,"apple / pear",34,GREEN,0,"italic")
    pin(482,909,"S")
    name(343,778,"BELLWETHER",47)
    name(340,831,"ELEMENTARY",47)
    name(334,884,"Bus 7  •  Gym",37,GREEN)
    pin(484,1106,"H",RED)
    name(359,1168,"COUNTY HOSPITAL",47)
    name(358,1223,"Medic 3",43,RED)
    name(614,960,"SCHOOL TURN",31)
    pin(744,1208,"SO")
    name(889,1214,"SHERIFF",43)
    pin(726,1340,"D",RED)
    sign(923,1330,"DISPATCH",54,PAPER,RED)
    sheet.drag([(930,1373),(913,1404),(852,1416),(771,1411)],BLUE,"ball",4)
    sheet.drag([(790,1421),(771,1411),(792,1406)],BLUE,"ball",4)
    label(833,1442,"you are here",47,"kit",BLUE,angle=2)
    name(386,1440,"WEST BENCH",39,GREEN)
    name(339,1707,"BELL CREEK",35,BLUE,-19,"italic")
    name(1001,1681,"LOWER   ORCHARDS",35,GREEN)
    # Rail crossing and west bank access roads.
    name(873,718,"NORTH FORK",31,BLACK,17)
    name(916,881,"LOW ROAD",43)
    name(912,940,"1.3 mi to Cider",34,deep)
    name(1110,601,"FREIGHT SPUR",32,BLACK)
    name(1110,644,"in tunnel",34,GREEN,0,"italic")
    pin(1175,1000,"X",BLACK,29)
    name(1303,948,"RAIL XING",38)
    name(1305,905,"crossing bell",34,GREEN)
    pin(1320,1125,"P")
    name(1193,1070,"APPLE PACKING",42)
    name(1217,1196,"Co-op warehouses",34,GREEN)
    pin(1395,780,"2",RED)
    sign(1310,674,"FIRE 2",52)
    name(1290,731,"double siren",37,RED)
    name(1658,676,"PIPE CATWALK",37,deep)
    tape(1661,727,318,60,3)
    label(1661,725,"6 min on foot",52,"kit",BLUE,angle=3)
    sign(1620,929,"CIDER BRIDGE",49)
    name(1640,1084,"0.9 mi to shelter",35,deep)
    pin(1395,1340,"T")
    name(1333,1264,"OLD EXCHANGE",43)
    name(1335,1406,"telephone   /   vacant",34,GREEN)
    sign(1710,1445,"QUARRY BRIDGE",44)
    sheet.drag([(1570,1473),(1697,1512),(1825,1554)],RED,"wax",15)
    sheet.drag([(1809,1472),(1690,1521),(1568,1567)],RED,"wax",15)
    for _ in range(2):
        label(1903,1592,"CLOSED   11/15",58,"orders",RED,angle=6)
    name(1487,1718,"Bellwether River",43,BLUE,26,"italic")
    # East bank.
    pin(1920,762,"M")
    sign(2100,655,"PINE REST",52)
    name(2087,713,"Motor Court",41,GREEN)
    pin(2220,904,"E",RED)
    name(2138,840,"EVAC SHELTER",45)
    name(2228,960,"Grange Hall",34,GREEN)
    name(2634,679,"EAST RIDGE",40,GREEN)
    name(2650,939,"FAIRVIEW",40)
    name(2643,988,"RESIDENTIAL",34,GREEN)
    name(2712,1093,"MOUNTAIN HWY",41)
    name(2067,1179,"MASON HEIGHTS",41)
    name(1984,1326,"Orchard   Terrace",35,GREEN,0,"italic")
    pin(2747,1415,"C")
    name(2624,1338,"OLD CEMETERY",42)
    name(2335,1704,"FIR BEND CAMP",41)
    pin(2112,1694,"A")
    name(2346,1572,"FOREST SERVICE RD",32,GREEN,11)
    # Key road mileages.
    name(1076,1552,"QUARRY RD    1.5 mi",33)
    name(1305,530,"3.4 mi by Ridge",35,GREEN)
    name(2583,1243,"EAST CUT",32,BLACK,-55)
    # Compass on the southeast hillside.
    x,y=2620,1695
    circle(x,y,84,PAPER,DARK,3)
    circle(x,y,71,None,DARK,2)
    for degree in range(0,360,5):
        t=degree*pi/180
        r=63 if degree%30==0 else 72
        line([(x+r*cos(t),y+r*sin(t)),(x+81*cos(t),y+81*sin(t))],DARK,3 if degree%30==0 else 1)
    draw.polygon([(x,y-70),(x+29,y+36),(x,y+21),(x-29,y+36)],DARK)
    draw.polygon([(x,y-50),(x+19,y+26),(x,y+13)],PAPER)
    name(x,y-112,"N",48,DARK,face="serif",clear=4)

def frame():
    # Crop the geographical artwork to the survey grid.
    for rect in [(0,0,3000,top),(0,bottom,3000,2000),(0,top,left,bottom),(right,top,3000,bottom)]:
        box(rect,PAPER)
    box((left,top,right,bottom),None,DARK,6)
    for i in range(8):
        for y in (228,1849):
            label(275+350*i,y,chr(65+i),38,"bold",GREEN)
    for i in range(4):
        for x in (65,2935):
            label(x,455+390*i,str(i+1),40,"bold",GREEN)
    for rect,wd in [((21,21,2979,1979),7),((33,33,2967,1967),2)]:
        box(rect,None,DARK,wd)
    sheet.seal(167,124,73)
    label(278,122,"BELLWETHER",111,"narrow",DARK,"lm")
    line([(954,59),(954,186)],GREEN,4)
    label(997,99,"COUNTY EMERGENCY SERVICES",54,"narrow",GREEN,"lm")
    label(998,157,"WASHINGTON     /     FLOOD RESPONSE DISTRICT     04",34,"bold",BLACK,"lm")
    sheet.stamp(2268,125,"DUTY COPY",54,4)
    label(2720,96,"ROAD INDEX",53,"narrow",DARK)
    label(2720,155,"REV.  04 / 97",34,"rubber",GREEN)
    line([(99,195),(2901,195)],DARK,4)
    line([(99,1880),(2901,1880)],DARK,4)
    # Bottom legend and half-mile scale.
    line([(117,1927),(236,1927)],road_casing,26)
    line([(117,1927),(236,1927)],gold,17)
    label(259,1927,"Highway",39,"narrow",BLACK,"lm")
    line([(491,1927),(624,1927)],road_casing,19)
    line([(491,1927),(624,1927)],road_color,11)
    label(650,1927,"County road",39,"narrow",BLACK,"lm")
    dashed([(914,1927),(1032,1927)],GREEN,8)
    label(1053,1927,"Foot access",39,"narrow",BLACK,"lm")
    dashed([(1338,1927),(1456,1927)],"#8a4947",5)
    label(1475,1927,"Hydro feed",39,"narrow",BLACK,"lm")
    label(1765,1927,"1 square = ½ mi wide",37,"narrow",GREEN,"lm")
    box((2225,1920,2575,1942),DARK)
    box((2575,1920,2925,1942),PAPER,DARK,3)
    label(2225,1902,"0",24,"bold")
    label(2575,1902,"½",24,"bold")
    label(2894,1902,"1 mi",24,"bold")

def lane():
    """The lane to Kit's house. Nobody printed it: it goes over the finished sheet
    with the pen that wrote "you are here". Its strokes take their colours from
    those of the print, so every dot beside them stays as it was."""
    path = printshop.OUT/"map.png"
    with Image.open(path) as im:
        plate = im.copy()
    page = Sheet(plate.size)
    page.img = plate.convert("RGB")
    pen = lambda width,*points: page.drag(points,BLUE,"ball",width)
    pen(4,(1431,1341),(1443,1346),(1458,1346),(1473,1347),(1488,1352),(1505,1353),(1521,1357),(1535,1364),(1552,1367),(1567,1373),(1583,1381),(1601,1387))
    pen(4,(1433,1343),(1445,1345),(1459,1348),(1474,1348),(1489,1352))     # The ball would not roll at first.
    # The house, a line at a time.
    pen(4,(1602,1366),(1603,1380),(1604,1396))
    pen(4,(1594,1371),(1609,1356),(1624,1343))
    pen(4,(1622,1342),(1636,1355),(1651,1371))
    pen(4,(1645,1367),(1645,1381),(1644,1395))
    pen(4,(1600,1395),(1622,1394),(1648,1396))
    pen(3,(1617,1394),(1618,1380),(1623,1378),(1628,1381),(1628,1394))
    page.label(1528,1304,"me",60,"kit",BLUE,angle=3)
    pen(4,(1562,1314),(1579,1319),(1593,1330),(1601,1347))
    pen(4,(1588,1340),(1602,1349),(1605,1332))
    if plate.mode != "P":
        page.img.save(path,compress_level=2)
        return
    dots,inks = np.array(plate),np.reshape(plate.getpalette(),(-1,3))
    after = np.asarray(page.img)
    wet = (after != np.asarray(plate.convert("RGB"))).any(2)
    dots[wet] = np.square(after[wet][:,None].astype(int)-inks).sum(2).argmin(1)
    signed = Image.frombytes("P",plate.size,dots.tobytes())
    signed.putpalette(plate.getpalette())
    signed.save(path,optimize=True)

def render():
    terrain()
    orchards(125,478,416,138)
    orchards(725,1622,532,150)
    orchards(872,1063,238,87)
    orchards(1910,1235,297,171)
    blocks(180,726,4,4,99,67)
    blocks(208,1000,4,4,123,87)
    blocks(715,1000,3,4,120,85)
    blocks(2440,728,4,4,103,76)
    blocks(1920,1000,4,3,106,73)
    river()
    roads()
    buildings()
    for i in range(1,8):
        dashed([(100+350*i,top),(100+350*i,bottom)],"#b2a98e",2,21)
    for i in range(1,4):
        dashed([(left,260+390*i),(right,260+390*i)],"#b2a98e",2,21)
    places()
    frame()
    sheet.finish("map",[("x",750),("x",1500),("x",2250),("y",999)],.8,"--proof" in sys.argv)
    lane()

if __name__=="__main__":
    render()
