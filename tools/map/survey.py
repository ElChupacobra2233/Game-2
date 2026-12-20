"""Build a detailed survey edition retaining the emergency chart's registration.

Relief is synthetic. The ridges run north-west to south-east across the valley.
Coordinates retain the wall index's 3000x2000 plate dots. The field copy
adds outlying hills and is printed at two-thirds scale. No GIS tiles are used.
"""
import argparse
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import printshop
from printshop import Sheet, spline, walk, font

SIZE = (3000, 2000)
FIELD = (4500, 3000)
OFFSET = (1400, 325)
PARCHMENT = "#dfd1ad"
INK = "#3f3931"
DARK = "#282c26"
RUSSET = "#94402d"
WATER = "#627f88"
WATER_LIGHT = "#86a0a1"
LEAF = "#818554"
LEAD = "#4f4133"
PEN = "#98372f"
NORTH = [(715,1000),(695,835),(804,706),(819,593),(918,535),(1020,554),(1146,469),
         (1402,468),(1642,468),(1840,458),(2040,566),(2206,562),(2305,640),
         (2254,731),(2384,838),(2390,1000)]
RIVER = [(1528,430),(1507,574),(1561,660),(1598,780),(1689,911),(1610,1000),
         (1557,1102),(1504,1147),(1557,1227),(1692,1325),(1754,1421),
         (1710,1508),(1550,1583),(1462,1663),(1325,1701),(1201,1838),
         (1068,1874),(968,1972),(1010,2110),(910,2237),(667,2256),(527,2340),(434,2476),(205,2649),(92,2774)]


def terrain(size=FIELD,offset=OFFSET):
    """Draw hypsometric tints, north-west illumination and two contour weights."""
    ex,ey=offset
    w,h=size
    x=np.arange(w,dtype='f')[None,:]-ex
    y=np.arange(h,dtype='f')[:,None]-ey
    rng=np.random.default_rng(4251)

    def noise(period,aspect=1.):
        tile=rng.standard_normal((max(2,int(h/period)),max(2,int(w/period*aspect))),dtype='f')
        return np.asarray(Image.fromarray(tile).resize(size,Image.Resampling.BICUBIC))

    def displacement():
        return 48*noise(235)+23*noise(96)+9*noise(43)+3.4*noise(18)+1.3*noise(8)

    dx=displacement()+x
    dy=displacement()+y
    def hill(cx,cy,r1,r2,yaw=0):
        a,b=math.cos(yaw),math.sin(yaw)
        return np.exp(-(((dx-cx)*a+(dy-cy)*b)**2/r1**2+((dx-cx)*b-(dy-cy)*a)**2/r2**2))

    # Keep low ground along the river and under the road grid. Fine relief
    # comes from warped ridges, converging spurs and exposed basalt shoulders.
    spurs=np.zeros((h,w),dtype='f')
    for peak,geometry in [
            (710,(45,55,415,265,-.5)),(1650,(580,312,392,242,.35)),
            (714,(918,125,410,192,-.18)),(630,(1320,83,245,494,.44)),
            (990,(50,675,302,311,-.54)),(1395,(120,1652,507,288,.95)),
            (972,(500,1900,325,241,.75)),(428,(1096,1359,305,122,-.42)),
            (346,(1038,643,262,191,-.38)),(753,(2017,60,473,378,.49)),
            (1488,(2519,368,364,203,-.57)),(1116,(2980,430,259,380,.32)),
            (582,(2240,562,304,136,.22)),(1218,(3005,1146,335,454,-.29)),
            (538,(2494,1322,241,427,.59)),(1081,(2600,1976,615,255,.2)),
            (650,(1849,1803,172,462,.62)),(680,(1375,2051,433,195,-.32)),
            (1430,(-885,63,300,745,.37)),(961,(-386,420,472,218,-.51)),
            (575,(-610,857,534,217,.45)),(1021,(-850,1302,603,345,.5)),
            (1380,(-483,1814,608,461,.77)),(875,(-1102,2252,441,213,.23)),
            (682,(555,2230,385,701,.94)),(962,(1796,2430,318,511,.15)),
            (1693,(2378,2594,381,398,-.25)),(1418,(2756,2451,391,252,.50)),
            (1410,(-1335,777,315,407,.52)),(840,(-539,2501,882,219,-.21)),
            (882,(250,-279,401,128,.14)),(1137,(2435,-163,468,203,.29))]:
        spurs+=peak*hill(*geometry)
    channel=np.interp(y,[0,460]+[p[1] for p in RIVER[1:]],[1462,1520]+[p[0] for p in RIVER[1:]]).astype('f')
    channel_bed=np.exp(-((x-channel)/149)**2)
    town=np.maximum(hill(714,1045,593,354),hill(2270,947,440,346))
    ravine=np.clip((spurs+77)/814,0,1)
    undulation=145*noise(172,1.33)+60*noise(87,1.7)+41*noise(41,1.6)+12*noise(18)+4*noise(6)
    height=715+(spurs+ravine*undulation)*(1-.875*channel_bed)*(1-.97*town)
    height+=112*(1-y/h)+22*noise(155)+6*noise(76)
    del spurs,channel_bed,dx,dy,undulation
    # Fine noise belongs in the wash. The surveyor followed a much
    # smoother line with the engraving tool, even across a steep face.
    smooth=Image.fromarray(height).resize((w//9,h//9),Image.Resampling.LANCZOS)
    traced=np.asarray(smooth.resize(size,Image.Resampling.BICUBIC))
    traced=.08*height+.92*traced
    gy,gx=np.gradient(traced)
    slope=np.sqrt(gx*gx+gy*gy)
    # Hillshade. Preserve legibility of a matte lithographic second ink.
    light=(4.7+.56*gx+.60*gy)/np.sqrt(31.+slope*slope)
    shade=np.clip(light-.785,-1.,.37)
    canopy=np.clip((height-795)/730+.056*noise(122)+.055*noise(37),0,1)
    canopy=np.clip(canopy*1.95+.145*noise(47)+.055*noise(5)-town*.65,0.,1.)
    apex=np.clip((height-1960)/385,0,1)
    # Forty-foot lines and darker 200-foot index lines. Keep the contours
    # from merging on the steepest faces by attenuating where slope is high.
    spacing=1./(slope+.075)
    thin=np.clip(1.92-abs((traced+20)%40-20)*spacing,0,1)
    heavy=np.clip(3.1-abs((traced+100)%200-100)*spacing,0,1)
    body=.644*np.clip(1.20-slope*.058,.19,1.)
    contour=np.maximum(body*thin,.745*heavy)
    relief=51*shade+5.1*noise(5)+2.6*noise(2)+2*noise(43)
    pixels=np.empty((h,w,3),dtype=np.uint8)
    for i,(low,woods,rock,ink) in enumerate([(227,154,180,84),(210,162,164,78),(175,128,132,60)]):
        base=low+canopy*(woods-low)+apex*(rock-woods)
        pixels[:,:,i]=np.clip((base+relief)*(1-contour)+contour*ink,0,255)
    return Image.fromarray(pixels)


# Measured on the original 4500 × 3000 printing plate, in dots.
CAP_HEIGHT={"BELLWETHER":66,"CIDER BRIDGE":54,"RIDGE CUT":55,"QUARRY BRIDGE":48,
            "PINE REST":50,"FIRE NO. 2":48,"SCHOOL":47,"RAIL XING":45,
            "PACKING CO.":43,"EXCHANGE":39,"FIR BEND":46,"SHELTER":45,"GRANGE":41}


class Survey(Sheet):
    def __init__(self):
        # Methods below place authored road and settlement coordinates in the
        # larger print. The wall chart crops back to these original bounds.
        self.offset=OFFSET
        super().__init__(FIELD,PARCHMENT,seed=6503)
        self.img=terrain()
        self.draw=ImageDraw.Draw(self.img)

    def wall_relief(self):
        sx,sy=self.offset
        return self.img.crop((sx,sy,sx+SIZE[0],sy+SIZE[1]))

    def line(self,points,*args,**kwargs):
        tx,ty=self.offset
        super().line([(x+tx,y+ty) for x,y in points],*args,**kwargs)

    def label(self,x,y,*args,**kwargs):
        super().label(x+self.offset[0],y+self.offset[1],*args,**kwargs)

    def box(self,rect,*args,**kwargs):
        tx,ty=self.offset
        x,y,a,b=rect
        super().box((x+tx,y+ty,a+tx,b+ty),*args,**kwargs)

    def circle(self,x,y,*args,**kwargs):
        super().circle(x+self.offset[0],y+self.offset[1],*args,**kwargs)

    def polygon(self,points,*args,**kwargs):
        tx,ty=self.offset
        self.draw.polygon([(x+tx,y+ty) for x,y in points],*args,**kwargs)

    def type(self,x,y,text,size=19,face="reg",color=INK,angle=0,halo=2):
        # Larger, condensed metal type for the dispatcher's first approaches.
        # Preserve the clear zones over the truss, sidings and orchard keys.
        if text not in CAP_HEIGHT:
            self.label(x,y,text,size,face,color,angle=angle,halo=halo,background=PARCHMENT)
            return
        old=font(face,size)
        w=old.getlength(text)
        _,top,_,bottom=old.getbbox("H")
        f=font(face,round(size*CAP_HEIGHT[text]/(bottom-top)))
        scale=w/f.getlength(text)
        x0,y0,x1,y1=f.getbbox(text,anchor="mm")
        a,b=max(-x0,x1)+halo+5,max(-y0,y1)+halo+5
        letters=Image.new("RGBA",(a*2,b*2))
        ImageDraw.Draw(letters).text((a,b),text,font=f,anchor="mm",stroke_fill=PARCHMENT,
                                     stroke_width=halo,fill=color)
        letters=letters.resize((round(a*scale)*2,b*2),Image.Resampling.LANCZOS)
        if angle:
            letters=letters.rotate(angle,Image.Resampling.BICUBIC,expand=True)
        self.img.paste(letters,(round(x+self.offset[0]-letters.width*.5),
                                round(y+self.offset[1]-letters.height*.5)),letters)

    def dashed(self,pts,tone,width,period=19):
        for x,y,angle in walk(pts,period):
            self.line([(x,y),(x+period*.58*math.cos(angle),y+period*.58*math.sin(angle))],tone,width)

    def high_water(self, labels=True):
        r=self.rng
        # Channels and braided shallows.
        for pts in [
            [(-926,-338),(-753,-238),(-451,-57),(-314,36),(-200,142),(12,111),(177,215),(218,293),(333,417),(481,485),(688,482),(875,531),(1045,598),(1296,629),(1556,688)],
            [(2068,-335),(1926,-235),(1842,-82),(1693,15),(1657,171),(1580,267),(1511,320)],
            [(2946,49),(2731,137),(2496,252),(2358,401),(2241,445),(2012,417),(1776,522),(1545,644)],
            [(3010,611),(2815,555),(2599,586),(2498,676),(2366,709),(2207,785),(2135,757),(1868,831),(1680,908)],
            [(2281,1870),(2219,1746),(2098,1707),(2007,1649),(1787,1606),(1650,1525)],
            [(67,1744),(259,1630),(412,1562),(692,1522),(898,1598),(1177,1601),(1430,1667)],
            [(2948,1447),(2892,1599),(2752,1635),(2611,1548),(2311,1416),(2147,1436),(1953,1388),(1710,1380)],
            [(-972,2695),(-780,2485),(-618,2246),(-346,2184),(-262,2087),(-272,1891),(-46,1868),(67,1744)],
            [(-1408,1530),(-1085,1496),(-932,1534),(-768,1483),(-607,1584),(-302,1542),(-83,1572),(67,1744)],
            [(-612,-83),(-583,81),(-404,210),(-370,539),(-427,708),(-357,827),(-156,890),(25,920),(130,1049)],
            [(3119,2309),(2922,2231),(2634,2226),(2422,2360),(2106,2448),(1930,2319),(1640,2380),(1363,2322),(1149,2168),(1004,2105)],
            [(2017,2588),(1886,2516),(1521,2530),(1297,2391),(1243,2282)],
            [(-458,2188),(-233,2223),(-65,2124),(168,2020),(269,2265),(549,2332)],
            [(130,1049),(218,1188),(146,1344),(226,1525),(370,1575)]]:
            self.line(spline(pts),WATER,4)
        # The old river channel cuts through the orchard flats.
        self.line(spline([(1506,129),(1344,205),(1349,347),(1434,397),(1494,486)]),WATER,15)
        reservoir=[(1089,-349),(1184,-242),(1387,-160),(1417,-11),(1386,108),(1404,192),(1310,302),(1424,332),(1371,370),
                   (1462,431),(1473,475),(1575,481),(1588,403),(1751,292),(1678,242),
                   (1730,172),(1668,147),(1716,101),(1624,146),(1594,24),(1532,107),(1498,-11),(1478,-164),(1398,-243),(1175,-359)]
        shore=spline(reservoir)
        shore=[(x+r.uniform(-4,4),y+r.uniform(-4,4)) for x,y in shore]
        self.polygon(shore,WATER_LIGHT,WATER,6)
        river=list(walk(spline(RIVER),5))
        def strand(lateral):
            pts=[]
            for n,(x,y,a) in enumerate(river):
                width=47+5*math.sin(.059*n)+3*math.cos(.21*n+.36)+1.7*math.cos(.094*n)
                dx=lateral*width+r.uniform(-1.05,1.05)
                pts.append((x-dx*math.sin(a),y+dx*math.cos(a)))
            return pts
        banks=[strand(-1.),strand(1.)]
        self.polygon(banks[0]+banks[1][::-1],"#788fa1",INK,3)
        for s in (-1,1):
            for fraction,color,width in [(1.18,"#9b8162",1),(1.08,LEAD,2),(.96,WATER_LIGHT,3),(.91,"#9eaeb1",1)]:
                self.line(strand(fraction*s),color,width)
        for i in range(270):
            n=r.randrange(len(river)-27)
            a=r.uniform(-.88,.88)
            bunch=[]
            for k,(x,y,t) in enumerate(river[n:n+r.randrange(2,15)]):
                off=a*43+1.2*math.sin(k*.35)
                bunch.append((x-off*math.sin(t),y+off*math.cos(t)))
            self.line(bunch,r.choice(["#8ca5ad","#527485","#8ca4ae","#9eb0b8"]),r.choice((1,1,2)))
        for n in range(16,len(river)-8,21):
            x,y,a=river[n]
            if min(abs(y-j) for j in (468,1000,1508))<78:continue
            side=r.choice((-1,1))
            band=side*r.uniform(21.,34.)
            length=r.uniform(15.,47.)
            half=r.uniform(3.,8.)
            def shoal(u,v):
                return (x+u*length*math.cos(a)-(band+v*half)*math.sin(a),
                        y+u*length*math.sin(a)+(band+v*half)*math.cos(a))
            gravel=[shoal(u,v) for u,v in [(-1.,.0),(-.41,.66),(.0,.92),(.3,.74),(1.,.2),(.65,-.4),(-.43,-.87)]]
            self.polygon(gravel,"#d3b17b","#705f4a",1)
            for _ in range(13):self.circle(*shoal(r.uniform(-.62,.6),r.uniform(-.44,.53)),r.uniform(.4,1.6),LEAD)
        if labels:
            self.type(1556,256,"Reservoir",27,"italic",INK,52,0)

    def farmland(self,x,y,w,h,angle=0):
        a,b=math.cos(angle),math.sin(angle)
        def coord(i,j):return x+i*a-j*b,y+i*b+j*a
        self.line([coord(i,j) for i,j in [(0,0),(w,0),(w,h),(0,h),(0,0)]],LEAF,2)
        for i in range(9,w-6,16):
            self.line([coord(i,5),coord(i,h-5)],"#a4a379",4)
            for j in range(12,h-6,15): self.circle(*coord(i,j),3,"#727648")

    def municipality(self,x,y,w,h,n,m,density=8):
        # Narrow service lanes, staggered storefronts and back gardens.
        r=self.rng
        for col in range(n):
            for row in range(m):
                a,b=x+col*w,y+row*h
                self.box((a+4,b+4,a+w-4,b+h-4),r.choice(("#dcc9ab","#decaad","#d4c1a3")))
                bays=max(2,min(w//17,density//2))
                for side in (0,1):
                    for lot in range(bays):
                        c=a+6+lot*(w-12)/bays
                        d=b+6+side*(h-12)*.5
                        width=(w-12)/bays
                        depth=(h-12)*.5
                        if r.random()<.22:
                            for _ in range(r.randint(1,4)):
                                self.circle(c+r.uniform(4,width-4),d+r.uniform(4,depth-4),r.uniform(1.4,3.8),"#738054")
                            continue
                        street=(b+h-5 if side else b+5)
                        u=c+r.uniform(1,3)
                        v=d+r.uniform(1.,depth*.22)
                        ru=u+width*r.uniform(.55,.83)
                        rv=v+depth*r.uniform(.37,.66)
                        self.line([((u+ru)*.5,(v+rv)*.5),((u+ru)*.5,street)],"#b09471",2)
                        self.box((c,d,c+width,d+depth),None,"#bca788",1)
                        self.box((u+2,v+3,ru+3,rv+3),"#8d7c5e")
                        self.box((u,v,ru,rv),r.choice(("#544538","#3c372e","#73553f","#755f4c")))
                        self.line([(u+1,v+2),(ru-1,v+2)],"#ba9674",2)
                        if width>15:self.line([(u+1,(v+rv)*.5),(ru-1,(v+rv)*.5)],"#8a7459",2)
        for i in range(n+1):self.street([(x+w*i,y),(x+w*i,y+m*h)])
        for i in range(m+1):self.street([(x,y+h*i),(x+w*n,y+h*i)])

    def street(self,pts,width=5,tone="#e5dbc0",rim=INK):
        self.line(pts,rim,width+3)
        self.line(pts,tone,width)

    def tracts(self):
        r=self.rng
        # Public land lots, contour-following forestry roads and survey points.
        for x in range(-1300,3100,350):
            self.dashed([(x,-325),(x,2675)],"#756949",2,25)
        for y in range(-130,2675,390):
            self.dashed([(-1400,y),(3100,y)],"#756949",2,25)
        for x in range(-1300,3100,350):
            for y in range(-130,2675,390):
                self.line([(x-14,y),(x+14,y)],RUSSET,2)
                self.line([(x,y-14),(x,y+14)],RUSSET,2)
                self.label(x+18,y-17,"%02d"%((x//345+8*(y//385))%36+1),18,"bold",RUSSET)
        tracks=[
            [(-1433,1132),(-1253,1034),(-1222,796),(-986,674),(-881,446),(-559,422),(-529,321),(-141,245),(-80,186)],
            [(-1240,495),(-921,381),(-476,513),(-435,578),(-278,507),(-127,487),(-18,576)],
            [(-832,-267),(-717,126),(-606,161),(-496,90),(-287,166),(-5,95),(213,-289)],
            [(-490,2594),(-288,2411),(-121,2505),(44,2310),(203,2021)],
            [(-612,806),(-624,1096),(-332,1179),(-115,1178),(-48,1332),(16,1318)],
            [(-1089,921),(-944,1143),(-1209,1211),(-1309,1403),(-1092,1485),(-881,1320),(-670,1335)],
            [(-1374,1941),(-963,1797),(-709,1832),(-443,1707),(-353,1832),(-62,1694),(144,1688),(359,1578)],
            [(-1022,2546),(-979,2374),(-634,2075),(-407,2032),(-224,1917),(-163,1672),(-258,1426),(-158,1291)],
            [(425,2035),(496,2185),(358,2386),(409,2567),(308,2694)],
            [(890,1891),(598,1957),(540,2007),(241,2059),(99,2149),(-11,2126)],
            [(2993,2331),(2885,2196),(2611,2112),(2507,2244),(2257,2286),(2139,2465),(2020,2497)],
            [(2894,1933),(2923,2214),(2859,2342),(2452,2340),(2306,2521),(1778,2689)],
            [(2012,2738),(2008,2566),(1842,2471),(2108,2294),(2058,2112),(2109,2018)],
            [(1801,1942),(1654,2018),(1576,2177),(1719,2293),(1845,2258),(1906,2059)],
            [(1569,1920),(1336,2122),(1257,2265),(1548,2335),(1823,2677)],
            [(1753,1562),(1658,1758),(1280,1868),(1183,2026),(1207,2154),(963,2307),(730,2409),(545,2625)],
            [(485,-12),(497,128),(361,214),(396,317),(368,431),(192,462),(121,577),(-18,576)],
            [(-80,186),(154,238),(236,186),(354,224),(406,343),(540,391),(568,445),(653,373),(693,261)],
            [(-30,348),(146,361),(295,290),(367,249)],
            [(221,840),(173,758),(213,631),(567,593),(638,533),(721,537),(810,622)],
            [(341,122),(174,98),(135,206),(51,218)],
            [(406,203),(427,299),(586,343),(705,283),(899,375),(925,479),(869,547)],
            [(325,873),(201,824),(183,762),(86,708),(99,609)],
            [(236,1496),(169,1411),(74,1422),(16,1318)],
            [(712,1480),(692,1706),(588,1798),(536,1740),(455,1788),(481,1946),(425,2035)],
            [(804,702),(913,606),(960,701),(1040,725),(1169,694),(1214,738)],
            [(363,1351),(533,1307),(671,1399),(678,1525),(845,1616),(934,1650),(1066,1749)],
            [(203,2021),(228,1823),(155,1752),(236,1730),(262,1580),(188,1527)],
            [(774,1886),(892,1847),(877,1713),(923,1571),(1093,1461),(1193,1338),(1278,1302),(1319,1158)],
            [(1407,171),(1188,52),(1026,218),(1071,321),(1217,365),(1267,484)],
            [(362,1372),(305,1469),(422,1652),(628,1715)],
            [(2264,422),(2163,203),(2241,103),(2372,166),(2615,84),(2678,-49)],
            [(2287,575),(2412,435),(2675,371),(2787,185),(3020,280)],
            [(2276,845),(2384,762),(2536,691),(2617,712),(2674,524),(2791,427),(2865,266)],
            [(2791,20),(2814,159),(2832,277),(2715,428),(2829,569),(2992,587)],
            [(2111,637),(1954,504),(1840,518),(1795,622),(1770,708),(1830,724)],
            [(1951,62),(1914,222),(2030,303),(1986,429),(1892,467)],
            [(1920,800),(1804,890),(1820,1090),(1749,1221),(1809,1356),(1879,1506)],
            [(2508,1970),(2471,1823),(2261,1756),(1986,1818),(1906,1766),(1920,1632),(2021,1576)],
            [(2109,2018),(2154,1866),(2411,1739),(2530,1536),(2482,1479),(2508,1316),(2676,1253)],
            [(2750,1700),(2551,1677),(2416,1633),(2319,1681),(2208,1676)],
            [(3014,1611),(2914,1645),(2790,1452),(2587,1401),(2536,1282),(2409,1243)],
            [(2725,1506),(2750,1715),(2658,1855),(2875,2012)],
            [(2252,1418),(2143,1303),(2059,1407),(2040,1588),(2112,1694)],
            [(1650,1979),(1744,1867),(1834,1870),(1899,1743),(1780,1647),(1743,1510)],
            [(1509,1788),(1603,1924),(1780,1955),(1842,2060)],
            [(2253,1171),(2515,1135),(2614,1177),(2752,1107),(2809,941),(2974,763)],
        ]
        for i,way in enumerate(tracks):
            line=spline(way)
            if i%4==0:self.street(line,6,PARCHMENT,"#715c40")
            elif i%4==1:self.line(line,"#796244",3)
            else:self.dashed(line,INK,2,13)
            for px,py,c in walk(line,r.randint(64,112)):
                if r.random()<.43:
                    x,y=px+r.randint(9,23),py+r.randint(8,22)
                    self.box((x,y,x+r.randint(7,17),y+r.randint(6,12)),INK)
                    if r.random()<.35:self.box((x-8,y+19,x+4,y+25),LEAD)
        for x,y,w,h,angle in [
                (1281,1990,137,61,.3),(912,2310,124,82,-.42),(124,2160,76,105,-.42),
                (-311,1018,121,195,-.15),(-521,922,182,163,.04),(-132,934,109,56,.24),
                (-123,1085,134,66,-.07),(-490,1277,144,95,.17),
                (65,522,180,109,-.12),(266,471,242,141,.08),(514,551,155,93,.07),
                (114,671,159,88,-.21),(602,839,94,122,.07),(772,824,112,127,-.05),
                (910,819,127,136,.021),(494,1369,188,114,-.07),(839,1413,246,71,.15),
                (775,1584,264,131,-.10),(1063,1561,134,85,.08),(811,1756,152,96,-.32),
                (1087,1217,156,89,-.09),(991,1247,67,84,.09),(1892,1267,212,89,.02),
                (2118,1227,194,163,.09),(1820,1400,108,96,-.08),(2314,1554,208,90,-.4),
                (2168,1648,148,79,.15),(2475,1276,152,87,-.12),(1774,607,148,125,.08),
                (1996,602,143,86,-.08),(2642,537,108,94,.12)]:
            self.farmland(x,y,w,h,angle)

    def valley(self):
        r=self.rng
        # Downtown is denser than the orchard and seasonal quarters.
        for args in [(144,819,83,89,5,4),(290,746,72,72,3,1),(539,880,78,58,2,3),
                     (598,1050,51,58,2,5),(712,1005,78,62,5,4),(734,1240,84,47,3,2),
                     (1036,805,77,59,1,3),(107,1169,97,63,4,2),(749,1060,53,48,5,3),
                     (1830,863,66,65,4,5),(1905,1040,88,86,4,2),(2180,1001,67,78,4,2),
                     (2431,711,79,74,5,4),(2463,1044,81,76,2,2),(2028,789,68,72,3,1)]:
            self.municipality(*args)
        # Loading bays, rooms, warehouses and public buildings.
        for x,y,w,h in [(1175,1120,201,55),(1221,1040,93,67),(1351,1243,54,35),
                        (1333,1308,116,59),(1282,687,115,54),(1212,718,64,36),(2040,901,161,46),
                        (2249,875,70,63),(1912,706,185,45),(2060,739,50,22),
                        (317,777,159,58),(389,854,83,61),(368,1066,119,72),
                        (562,1167,91,38),(710,1321,65,41),(2246,1018,132,43)]:
            self.box((x-5,y-5,x+w+9,y+h+9),PARCHMENT)
            self.box((x+6,y+8,x+w+6,y+h+7),"#8f805e")
            self.box((x,y,x+w,y+h),DARK)
            self.box((x+3,y+3,x+w-4,y+h-9),"#786b57")
            self.box((x+3,y+3,x+w-4,y+h*.44),"#bfab84")
            self.line([(x+3,y+h*.45),(x+w-4,y+h*.45)],INK,3)
            for k in range(14,w-8,11):
                self.line([(x+k,y+3),(x+k,y+h-10)],"#544938",1)
            for k in range(9,w-13,39):
                self.box((x+k,y+6,x+k+11,y+12),INK)
                self.box((x+k+1,y+6,x+k+8,y+10),PARCHMENT)
            for k in range(10,w-9,17):
                self.line([(x+k,y+h-4),(x+k+6,y+h-4)],PARCHMENT,3)
        for path in [NORTH,[(920,541),(703,405),(548,439),(459,367),(418,245)],
                     [(715,1363),(364,1363),(293,1505),(431,1685)],
                     [(2650,1140),(2660,1251),(2790,1452),(2752,1655),(2790,1994)]]:
            self.street(spline(path),14,"#ddbf92")
        for path in [
                [(715,1000),(715,1508),(2280,1508),(2330,1420),(2390,1000)],
                [(2207,561),(2328,436),(2503,377)],[(2255,731),(2110,731),(1920,764),(1920,1000)],
                [(2650,1140),(2650,708),(2550,562),(2200,562)],[(715,1340),(1395,1340),(1395,1000)],
                [(912,530),(858,573),(816,615),(614,646),(495,646),(495,997)],[(714,999),(694,841),(1072,780),(1395,780),(1395,1000)],
                [(1158,1000),(1158,1140),(1248,1140)],[(2256,1170),(2256,1268),(2352,1268)],
                [(1944,1508),(2104,1695),(2460,1840),(2870,2032),(2963,2170),(3112,2270)],[(494,1000),(494,1228),(365,1352)]]:
            self.street(path,11,PARCHMENT)
        rise=spline([(-1410,1177),(-1193,974),(-1010,812),(-745,734),(-602,807),(-230,858),(-85,983),(-6,1000),(124,1000)])
        bend=spline([(2251,1000),(2390,1000),(2550,1090),(2660,1140),(2780,1140),(3135,1140)])
        self.street(rise+bend,25,"#f2ddb7")
        self.line(rise+bend,"#99432e",10)
        # The Mill Road trackage descends only as far as the packing apron.
        # Thick cross ties at the open portal distinguish it from the tunnel.

        # Railroad and tunnel portals.
        for track in [spline([(587,-358),(720,-242),(863,-181),(987,-9),(1030,219),(1070,397)]),
                      spline([(1140,832),(1170,892),(1175,997),(1175,1130),(1280,1155)])]:
            self.line(track,DARK,10)
            self.line(track,PARCHMENT,4)
            for x,y,a in walk(track,20):
                self.line([(x+13*math.sin(a),y-13*math.cos(a)), (x-13*math.sin(a),y+13*math.cos(a))],DARK,6)
        self.dashed([(1070,397),(1140,832)],INK,2,24)
        self.line([(1395,780),(1920,764)],PARCHMENT,13)
        self.dashed([(1395,780),(1920,764)],INK,6,15)
        for x,y,w in [(1520,468,214),(1610,1000,168),(1710,1508,161)]:
            self.box((x-w/2,y-15,x+w/2,y+15),PARCHMENT,DARK,6)
            for side in [-1,1]:
                self.line([(x+side*w/2,y-24),(x+side*w/2,y+24)],DARK,7)
        # Profile of the Cider span and the two concrete piers at Quarry.
        # The cream deck remains visible in its original registered location.
        truss=[(1520+i*15,983-35*math.sin(math.pi*i/12.)) for i in range(13)]
        self.line(truss,DARK,6)
        self.line([(x,y+3) for x,y in truss],PARCHMENT,2)
        for i,(x,y) in enumerate(truss[1:-1]):
            self.line([(x,y),(x,985)],DARK,3)
            self.line([(x,y),(x+(15 if i%2 else -15),985)],DARK,2)
        for x in (1520,1700):
            self.box((x-8,982,x+8,1017),DARK)
            self.box((x-5,988,x+5,999),"#94826a")
        self.line([(1527,1009),(1693,1009)],LEAD,2)
        for x in (1545,1675):
            self.box((x-4,1010,x+4,1026),DARK)
        for x in (1662,1705,1750):
            self.box((x-5,1519,x+5,1532),DARK)
        for j in range(9):
            x=1447+j*19
            self.box((x,433,x+9,499),INK)
        self.line([(1398,468),(1645,468)],PARCHMENT,6)
        for x,y in [(580,312),(1052,268),(2321,188),(2503,377),(2912,1376),(2390,1761),
                    (1882,1871),(611,1620),(438,1444),(2750,1660)]:
            self.polygon([(x-12,y+9),(x,y-13),(x+12,y+9)],None,INK,3)
            self.circle(x,y+2,2,INK)
        for _ in range(180):
            x,y=r.randrange(70,2900),r.randrange(80,1918)
            if 520<y<1570 and 224<x<2670: continue
            if 1300<x<1780: continue
            self.circle(x,y,2,INK)
            self.label(x+5,y-4,str(r.randrange(845,2076)),12,"reg",LEAD,"lm")

    def orchard_ink(self):
        # Mark mature orchards as a line of individual tree crowns. Some blocks
        # are fallow. This plate predates the 1997 emergency-services index.
        r=self.rng
        for x,y,w,h,angle in [
                (-572,926,220,130,-.08),(-155,1042,266,104,.03),
                (80,521,180,104,-.12),(265,473,223,135,.08),
                (775,822,123,137,-.03),(909,826,122,133,.03),
                (760,1573,266,147,-.1),(1057,1550,164,88,.08),
                (786,1756,159,97,-.32),(1126,1686,89,74,-.2),
                (1777,612,143,113,.08),(1977,597,165,77,-.08),
                (1904,1250,181,90,.06),(2121,1232,175,145,.1),
                (2445,1284,118,71,-.08),(2314,1554,208,90,-.4),
                (1814,1397,111,84,-.12),(1774,1593,122,104,.21)]:
            a,b=math.cos(angle),math.sin(angle)
            def pt(i,j):return (x+i*a-j*b,y+i*b+j*a)
            shape=[pt(0,0),pt(w,0),pt(w,h),pt(0,h)]
            self.polygon(shape,"#d7ca9f","#988b61",2)
            for j in range(11,h-5,19):
                for i in range(10,w-4,18):
                    if r.random()<.037:continue
                    cx,cy=pt(i,j)
                    self.circle(cx+1,cy+3,6,"#695c3a")
                    self.circle(cx,cy,6,"#465434")
                    self.circle(cx-2,cy-1,3,"#79804b")
                    self.line([(cx,cy+6),(cx+2,cy+9)],DARK,2)

    def names(self):
        for x,y,name,size,angle in [
                (-1109,299,"C R O W    B L U F F",37,-10),(-582,1234,"Frost Creek",37,-3),
                (-964,1937,"P O T T E R S    P E A K",35,18),(1464,2174,"S W I T C H B A C K    R I D G E",31,-16),
                (998,2560,"South Fork",35,14),(2174,2287,"High pastures",27,-4),
                (325,2231,"M I L L    S L O P E",34,-7),(-436,126,"Timber claim",28,12),
                (782,134,"W E S T   D I V I D E",27,-7),(580,353,"BELL PEAK    2,610",28,4),
                (338,528,"Mill Orchards",37,-5),(837,498,"NORTH FORK",28,15),
                (1107,640,"Spur tunnel",23,-78),(1297,387,"DAM",29,8),
                (1876,387,"RIDGE CUT",74,0),(2584,326,"RADIO   2,405",28,12),
                (2140,244,"U P P E R    B A S I N",30,-14),(1904,121,"M A S O N    R I D G E",27,27),
                (367,685,"BELLWETHER",82,0),(778,1409,"County Dispatch",41,-2),
                (342,922,"SCHOOL",54,0),(883,960,"LOW   RD",23,1),
                (1017,1105,"COUNTY",26,0),(1292,647,"FIRE NO. 2",58,0),
                (1316,918,"RAIL XING",46,0),(1218,1232,"PACKING CO.",54,0),
                (1288,1290,"EXCHANGE",43,0),(1645,871,"CIDER BRIDGE",67,0),
                (1656,1424,"QUARRY BRIDGE",60,0),(1642,726,"Catwalk",37,0),
                (2040,662,"PINE REST",58,-4),(2167,963,"GRANGE",39,0),
                (2204,851,"SHELTER",40,0),(2664,837,"F A I R V I E W",33,0),
                (2547,596,"East Ridge",33,-2),(2802,1099,"MOUNTAIN   HWY",30,0),
                (2142,1190,"MASON HEIGHTS",33,-3),(2148,1398,"Orchard Terrace",33,0),
                (2534,1383,"CEMETERY",25,-18),(2352,1557,"FOREST    RD",24,22),
                (2145,1784,"FIR BEND",53,6),(2702,1787,"B A S A L T    C U T",28,8),
                (1883,1917,"H I G H    B E N C H",31,0),(1274,1841,"Bellwether R.",34,45),
                (1037,1529,"QUARRY   RD",26,0),(807,1694,"Lower Orchards",29,-4),
                (197,1425,"WEST BENCH",29,-11),(486,1523,"Bell Creek",31,7),
                (462,1888,"P I N E   C O U L E E",32,-16)]:
            family="italic" if any(c.islower() for c in name) else "narrow"
            if name in ("BELLWETHER","RIDGE CUT","CIDER BRIDGE","QUARRY BRIDGE","PINE REST","PACKING CO.","FIR BEND"):
                family="serif"
                if name!="BELLWETHER": size=round(size*.815)
            if size>=39:
                self.type(x,y,name,size,family,"#1e1c17",angle,9 if size>55 else 6)
            else:
                self.type(x,y,name,size,family,DARK,angle,3 if size>35 else 2)
        for x,y,alt,angle in [
                (-970,583,"1800",-18),(-832,1074,"1400",-10),(-676,302,"2000",15),
                (-345,365,"1400",18),(-455,651,"1200",-9),(-151,787,"1400",-1),
                (-235,1242,"1200",7),(-465,1536,"1800",-25),(256,1672,"1600",15),
                (708,1846,"1400",-24),(923,168,"2000",8),(544,257,"2400",16),
                (2329,135,"1600",-8),(2750,407,"2000",15),(2542,1427,"1200",-19),
                (2086,2134,"1400",-27),(2702,2328,"2000",27),(188,2413,"1000",-7)]:
            self.label(x,y,alt,47,"bold","#332a1a",angle=angle,halo=4,background="#b4aa77")

        for x,y in [(238,1000),(1275,1000),(2437,1026)]:
            self.polygon([(x-22,y-20),(x+22,y-20),(x+22,y+10),(x,y+27),(x-22,y+10)],PARCHMENT,DARK,3)
            self.label(x,y-2,"14",26,"narrow",DARK)

    def margin(self):
        # The field edition was guillotined down to the neatline. Narrow
        # broken edges show the yellowed stock through the last few dots of
        # relief. Keep survey coordinates registered with the wall index.
        for rect in [(0,0,3000,7),(0,1993,3000,2000),(0,0,6,2000),(2992,0,3000,2000)]:
            self.box(rect,"#c9b995")
        for rect,wd in [((8,8,2991,1991),2),((13,13,2986,1986),1)]:
            self.box(rect,None,"#484031",wd)
        for x in range(55,2970,28):
            for y,d in [(14,1),(1985,-1)]:
                self.line([(x,y),(x,y+d*(20 if (x-55)%140==0 else 10))],DARK,2)
        for y in range(57,1961,28):
            for x,d in [(14,1),(2985,-1)]:
                self.line([(x,y),(x+d*(20 if (y-57)%140==0 else 10),y)],DARK,2)
        fibres=np.random.default_rng(2451)
        for side in range(4):
            length=(3000,3000,2000,2000)[side]
            def along(a,b):
                return ((a,b),(a,1999-b),(b,a),(2999-b,a))[side]
            # Keep the ink mostly to the edge, with a few areas stripped
            # back by wet fingers and a handful of deeper fold splits.
            splits=((696,1515,2277),(732,2076,2277),(1016,),(1016,))[side]
            for n in range(1000):
                depth=1+int(fibres.exponential(2.4))
                start=int(fibres.uniform(0,length))
                if n<55:
                    depth+=5
                    start=int(fibres.choice(splits)+fibres.normal(0,7))
                tone=("#c7b590","#e5d5b4","#b6a686","#9f8d6d","#dccca6")[int(fibres.integers(5))]
                end=start+int(fibres.exponential(6.0))
                self.line([along(start,depth),along(end,depth-2)],tone,2 if n%4 else 1)
        for i in range(8):
            for y in [67,1931]: self.type((OFFSET[0]+275+350*i)/1.5,y,chr(65+i),22,"bold",DARK)
        for i in range(4):
            for x in [68,2931]: self.type(x,(OFFSET[1]+455+i*390)/1.5,str(i+1),22,"bold",DARK)
        self.box((74,90,613,226),PARCHMENT,INK,4)
        self.label(345,132,"BELLWETHER  •  WASH.",46,"narrow",DARK)
        self.label(344,192,"COUNTY SURVEY    /    1959    /    REV.  1994",18,"rubber",INK)
        self.box((74,224,613,331),PARCHMENT,INK,4)
        self.label(344,253,"CONTOUR INTERVAL     40 FT",23,"rubber",DARK)
        self.box((228,279,461,290),None,DARK,2)
        self.box((228,279,345,290),DARK)
        self.label(228,308,"0",16,"rubber",DARK)
        self.label(461,308,"½ MILE",16,"rubber",DARK)
        self.stamp(2790,169,"FIELD",44,9,RUSSET)

    def annotate(self):
        # An older surveyor walked the east bank. These are high-water marks,
        # deliberately off the traffic lanes and distinct from the player's pins.
        r=self.rng
        runs=[
            [(2346,-345),(2145,-246),(2104,-95),(1920,39),(1864,161),(1830,286),(1691,399),(1658,508),(1735,582),(1837,615),
             (1853,686),(1902,773),(1908,879),(1864,957),(1846,1034),(1773,1092),
             (1753,1190),(1890,1291),(1926,1372),(1999,1504),(2028,1589),(2139,1688),
             (2289,1808),(2328,1959),(2381,2111),(2284,2281),(2088,2473),(2081,2715)],
            [(1761,1185),(1666,1164),(1474,1307),(1302,1329),(1101,1391),(965,1482),
             (802,1493),(719,1570),(594,1680),(369,1648),(165,1683),(44,1678),
             (-89,1698),(-77,1797),(-258,1908),(-266,2152),(-74,2205),(206,2345),(326,2427),(262,2512),(20,2661),(-25,2735)],
            [(2284,2281),(1858,2191),(1683,2261),(1465,2422),(1364,2627)],
            [(1996,1507),(2247,1484),(2322,1394),(2498,1368),(2654,1397),(2728,1469),(2935,1481),(3111,1564)]]
        for pts in runs:
            self.scribble(pts,"#aa674e",10)
            self.scribble([(x+r.randrange(-8,8),y+r.randrange(-9,8)) for x,y in pts],PEN,6)
        for x,y,w,h,t in [(1830,286,70,61,10),
                          (1999,1504,97,70,-17),(2139,1688,72,57,8),
                          (1302,1329,83,56,-8),(2291,2288,87,65,4),(1683,2261,82,67,8)]:
            self.ring(x,y,w,h,PEN,math.radians(t))
            self.ring(x-4,y+4,w+4,h+2,PEN,math.radians(t+4))
            if y>1000:
                self.scribble([(x-w*.83,y-h*.62),(x+3,y-2),(x+w*.82,y+h*.7)],PEN,7)
                self.scribble([(x-w*.57,y+h*.65),(x-1,y+2),(x+w*.7,y-h*.65)],PEN,6)
        self.label(2326,1095,"High water",65,"ink",PEN,angle=6)
        self.label(2331,1153,"Nov. 16, 1965",53,"ink",PEN,angle=5)
        self.scribble([(2164,1105),(2018,1134),(1945,1118),(1855,1178)],PEN,6)
        self.scribble([(1871,1139),(1852,1177),(1901,1178)],PEN,6)
        # One more red reading on the outlying slope, south of the last
        # traffic lane. A weathered pencil note identifies its provenance.
        self.label(2596,2161,"11 / 65",52,"ink",PEN,angle=7)
        self.scribble([(2449,2215),(2556,2208),(2620,2202),(2677,2186)],PEN,4)

    def print_plate(self,proof=False):
        self.tracts()
        self.img=self.img.filter(ImageFilter.UnsharpMask(radius=1.5,percent=96,threshold=5))
        self.draw=ImageDraw.Draw(self.img)
        self.orchard_ink()
        self.high_water()
        self.valley()
        self.annotate()
        self.names()
        self.offset=(0,0)
        self.img=self.img.resize(SIZE,Image.Resampling.LANCZOS)
        self.w,self.h=SIZE
        self.draw=ImageDraw.Draw(self.img)
        self.margin()
        # Low-contrast four-colour ink fades unevenly across the sheet.
        grey=self.img.convert("L").convert("RGB")
        self.img=Image.blend(self.img,grey,.19)
        self.draw=ImageDraw.Draw(self.img)
        # Darkened edges delaminate on old folds. Hairline losses expose
        # paper fibres rather than changing the place where the ink lies.
        for axis,place in [("x",697),("x",1515),("x",2277),("y",1016)]:
            rng=self.rng
            for n in range(402):
                k=rng.gauss(0,7)+place
                j=rng.randrange(2000 if axis=="x" else 3000)
                a=rng.randrange(1,18)
                if place==1515:
                    k+=.28*j
                pt=(k,j) if axis=="x" else (j,k)
                end=(k+1,j+a) if axis=="x" else (j+a,k+1)
                self.line([pt,end],rng.choice(["#e7d6af","#e0d0a8","#c5b69c"]),rng.choice([1,1,2]))
        self.finish("desk_survey",[("x",697),("x",2277),("y",1016)],1.45,proof)


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",type=Path,default=printshop.OUT)
    parser.add_argument("--proof",action="store_true")
    args=parser.parse_args()
    printshop.OUT=args.output
    args.output.mkdir(parents=True,exist_ok=True)
    Survey().print_plate(args.proof)
