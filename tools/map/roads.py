"""Bellwether County's 1997 flood operations map, at 700 dots per mile."""
import sys
from math import cos, sin
import numpy as np
from PIL import Image
from printshop import Sheet, BLACK, GREEN, BLUE, RED, DARK, PAPER, spline, walk, font

sheet = Sheet()
draw, rng = sheet.draw, sheet.rng
label,line,circle,box = sheet.label, sheet.line, sheet.circle, sheet.box
water, shoal = "#70a5ac","#91bcc0"
field = "#dce1b8"
rim = "#4a5550"
road_color,road_casing = "#fff6d6","#5a5846"
gold = "#edb766"
left,top,right,bottom = 100,260,2900,1820

def terrain():
    # Green lithograph forest stipple with subtle printed elevation contours.
    W,H = sheet.img.size
    x,y = np.arange(W,dtype=np.float32)[None,:],np.arange(H,dtype=np.float32)[:,None]
    rng2 = np.random.default_rng(1981)
    def noise(w,h):
        arr = rng2.standard_normal((h,w),dtype=np.float32)
        return np.asarray(Image.fromarray(arr).resize((W,H), Image.Resampling.BICUBIC))
    z = 17*noise(7,5) + 5*noise(16,12) + 1.6*noise(34,24) + .4*noise(100,66)
    z += np.abs(x-1500)/18 + np.abs(y-980)/13
    z += np.clip(620-y,0,480)/8
    canopy = (z + noise(330,180)*2 > 94) | ((y<590)&(z>49))
    ridge = ((z%6.5)<.6)&(z>63)
    index = ((z%32.5)<1.15)&(z>63)
    base = np.array(sheet.img)
    base[canopy] = [210,218,178]
    base[ridge] -= np.uint8([11,19,22])
    base[index] -= np.uint8([17,27,26])
    sheet.img.paste(Image.fromarray(base))
    for _ in range(650):
        px,py = rng.randrange(left,right), rng.randrange(top,bottom)
        if canopy[py,px]:
            line([(px-5,py+4),(px,py-6),(px+5,py+4)],"#8a9c73",2)
            line([(px,py+2),(px,py+9)],"#8a9c73",2)

def blocks(x,y,cols,rows,w,h):
    for i in range(cols):
        for j in range(rows):
            X,Y = x+i*w,y+j*h
            box((X+7,Y+7,X+w-7,Y+h-7),"#e1ccae")
            for k in range(8):
                u=X+16+(k%4)*(w-23)/4+rng.randint(-3,3)
                v=Y+15+(k//4)*(h-42)+rng.randint(-4,4)
                box((u,v,u+rng.randint(7,15),v+rng.randint(6,12)),"#bfa88b")
    for j in range(rows+1):
        line([(x,y+j*h),(x+w*cols,y+j*h)],road_casing,3)
    for i in range(cols+1):
        line([(x+i*w,y),(x+i*w,y+h*rows)],road_casing,3)

def orchards(x,y,w,h):
    box((x,y,x+w,y+h),field,"#9eaa78",3)
    for i in range(11,w-4,22):
        for j in range(12,h-4,23):
            circle(x+i,y+j,4,"#80915c")
    line([(x+w/2,y),(x+w/2,y+h)],PAPER,8)

def river():
    # Bellwether River, north reservoir to south canyon.
    line(spline([(90,1773),(341,1602),(410,1555),(715,1522),(1098,1558),
                 (1290,1620),(1350,1670),(1410,1635),(1620,1615)]),water,13)
    bank = spline([(1530,200),(1520,460),(1548,524),(1605,580),(1610,744),
                   (1667,867),(1610,1000),(1585,1112),(1630,1190),(1690,1322),
                   (1670,1404),(1710,1510),(1620,1615),(1705,1740),(1560,1840)])
    dam = [(1389,196),(1366,290),(1439,331),(1416,385),(1475,415),(1464,484),
           (1587,484),(1588,436),(1655,388),(1673,342),(1638,307),(1706,202)]
    draw.polygon(dam,water,outline=BLUE,width=3)
    line(bank,BLUE,82)
    line(bank,water,78)
    line(bank,shoal,50)
    for x,y,a in walk(bank,29):
        line([(x-10,y),(x+10,y)],water,2)
    for x in range(1420,1640,35):
        line([(x,433),(x,508)],BLACK,10)
    box((1410,438,1630,498),rim,BLACK,4)

def road(path,width=17,fill=road_color,path_casing=road_casing,curve=False):
    if curve:
        path = spline(path)
    line(path,path_casing,width+8)
    line(path,fill,width)

def dashed(path,c,width,period=22):
    for x,y,a in walk(path,period):
        line([(x,y),(x+period*.57*cos(a),y+period*.57*sin(a))],c,width)

def bridge(x,y,length):
    line([(x-length,y),(x+length,y)],BLACK,55)
    line([(x-length-14,y),(x+length+14,y)],gold,30)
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
              [(1355,1250),(1415,1242),(1460,1190)]]:
        for x,y in p:
            box((x,y,x+rng.randint(35,65),y+rng.randint(23,42)),"#817864")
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

def name(x,y,text,size=43,ink=BLACK,angle=0,face="narrow"):
    label(x,y,text,size,face,ink,angle=angle,halo=6)

def places():
    # Northern rim.
    pin(487,418,"1",RED)
    name(349,362,"FIRE 1",46)
    name(333,410,"single siren",36,GREEN)
    name(783,345,"BELL PEAK   2,610 FT",33,GREEN)
    draw.polygon([(557,365),(576,325),(595,365)],GREEN)
    name(1280,336,"Reservoir",40,BLUE,0,"italic")
    name(1530,414,"HYDRO DAM",40,BLACK)
    name(1822,335,"R I D G E   C U T",55)
    sheet.label(1925,412,"one lane • no shoulder",55,"ink",RED,angle=-5,halo=4)
    sheet.scribble([(1747,442),(1875,458),(2101,488)])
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
    sheet.scribble([(930,1373),(913,1404),(852,1416),(771,1411)],BLUE,4)
    sheet.label(833,1442,"you are here",47,"ink",BLUE,angle=2,halo=3)
    name(386,1440,"WEST BENCH",39,GREEN)
    name(339,1707,"BELL CREEK",35,BLUE,-19,"italic")
    name(1001,1681,"LOWER   ORCHARDS",35,GREEN)
    # Rail crossing and west bank access roads.
    name(873,718,"NORTH FORK",31,BLACK,17)
    name(916,881,"LOW ROAD",43)
    name(912,940,"1.3 mi to Cider",34,GREEN)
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
    name(1658,676,"PIPE CATWALK",37,GREEN)
    sheet.label(1661,725,"6 min on foot",52,"ink",BLUE,angle=3,halo=4)
    sign(1620,929,"CIDER BRIDGE",49)
    name(1640,1084,"0.9 mi to shelter",35,GREEN)
    pin(1395,1340,"T")
    name(1333,1264,"OLD EXCHANGE",43)
    name(1335,1406,"telephone   /   vacant",34,GREEN)
    sign(1710,1445,"QUARRY BRIDGE",44)
    sheet.scribble([(1570,1473),(1825,1554)],width=9)
    sheet.scribble([(1809,1472),(1568,1567)],width=9)
    sheet.label(1903,1592,"CLOSED   11/15",58,"ink",RED,angle=6,halo=4)
    name(1714,1720,"Bellwether River",45,BLUE,-22,"italic")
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
    circle(x,y,77,PAPER,DARK,3)
    draw.polygon([(x,y-70),(x+29,y+36),(x,y+21),(x-29,y+36)],DARK)
    draw.polygon([(x,y-50),(x+19,y+26),(x,y+13)],PAPER)
    label(x,y-106,"N",48,"serif",DARK)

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

def render():
    terrain()
    orchards(125,478,416,138)
    orchards(725,1588,532,170)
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

if __name__=="__main__":
    render()
