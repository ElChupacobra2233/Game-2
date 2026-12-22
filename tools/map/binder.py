"""Additional dispatch binders for the campaign. All drawings are in printer dots."""
from argparse import ArgumentParser
import json
import math

from PIL import Image

from printshop import Sheet, BLACK, DARK, PAPER, GREEN, BLUE, RED, OUT, font, spline, walk

# Each number or label used in a game decision lives beside the words its holder sees.
# Both the print and plain-text versions below are built from these records.
NIGHT = [
    ("E1", "Hydro Dam", "June Han", "dam operator", "4820"),
    ("D3", "Apple Packing", "Ira Cole", "packing foreman / rail", "6550"),
    ("H2", "East Ridge Market", "Bea Levin", "night clerk", "4419"),
    ("G2", "Grange Hall", "Maris Snow", "shelter / school", "4170"),
    ("A4", "West Bench", "Lyle Fitch", "retired telephone tech", "5036"),
]
LOCAL = [("Bus 7", "2174"), ("Medic 3", "3103"), ("Pine Rest", "6211"), ("Old exchange", "0009")]
RADIO = [("Sheriff", "155.7"), ("Fire 2", "154.3"), ("Weather", "162.4"), ("Auxiliary", "150.9")]

PROOFS = OUT.parent.parent / "build" / "proofs"
PAGES = {}


def page(renderer):
    PAGES[renderer.__name__] = renderer
    return renderer


class Form(Sheet):
    def __init__(self, stock=PAPER, seed=1997):
        super().__init__(paper=stock, seed=seed)
        self.stock = stock

    def text(self, x, y, words, size, face="narrow", ink=BLACK, anchor="lm",
             limit=None, minsize=None, **options):
        if limit is not None:
            at_least = minsize or round(size*.78)
            while size > at_least and font(face, size).getlength(words) > limit:
                size -= 1
            assert font(face, size).getlength(words) <= limit, (words, size, limit)
        self.label(x, y, words, size, face, ink, anchor, **options)

    def punch(self, x=90, ys=(281, 1000, 1719), r=42):
        self.holes += [(x, y, r) for y in ys]

    def dash(self, points, color, width, stride=28, ratio=.6):
        for x, y, a in walk(points, stride):
            self.line([(x, y), (x+math.cos(a)*stride*ratio, y+math.sin(a)*stride*ratio)], color, width)

    def arrow(self, points, ink=BLACK, width=6, head=30):
        self.line(points, ink, width)
        x, y = points[-1]
        u, v = points[-2]
        a = math.atan2(y-v, x-u)
        self.draw.polygon([(x, y)] + [(x+head*math.cos(a+f), y+head*math.sin(a+f)) for f in (2.68, -2.68)], ink)


@page
def roster():
    s = Form("#ffffff", 5036)
    t = s.text
    rule, line, mark = "#6a6a6a", "#101416", "#303030"
    s.line([(181, 0), (181, 2000)], mark, 3)
    s.line([(189, 0), (189, 2000)], mark, 2)
    s.seal(385, 192, 106, line)
    t(543, 139, "FLOOD DUTY ROSTER", 115, "narrow", line)
    t(546, 252, "BELLWETHER COUNTY     /     NIGHT DESK", 52, "bold", line)
    s.stamp(2486, 154, "15 NOV 1997", 80, 4, mark, "narrow")
    t(2850, 287, "SUPPLEMENT   14–C", 40, "struck", line, "rm")
    s.line([(271, 347), (2860, 347)], line, 8)
    s.box((272, 372, 2860, 481), line)
    t(320, 423, "ON CALL", 70, "narrow", "#ffffff")
    t(2800, 423, "BEIGE PHONE    /    DIAL FOUR DIGITS", 49, "bold", "#ffffff", "rm")
    for i, (grid, place, name, role, number) in enumerate(NIGHT):
        y = 564 + 152*i
        if i % 2 == 0:
            s.box((272, y-76, 2860, y+76), "#dcdcdc")
        s.line([(272, y+76), (2860, y+76)], rule, 3)
        t(312, y, grid, 53, "struck", line)
        t(484, y-4, place, 81, "narrow", line, limit=665)
        t(1247, y-4, name, 67, "struck", BLACK, limit=500)
        t(1800, y-3, role, 58, "reg", BLACK, limit=558)
        t(2795, y-3, number, 97, "struck", line, "rm")
    for x in (439, 1195, 1764, 2417):
        s.line([(x, 486), (x, 1248)], rule, 3)
    for top, heading, records in [(1453, "LOCAL", LOCAL), (1662, "VHF  /  MHz", RADIO)]:
        s.line([(272, top), (2860, top)], line, 5)
        s.box((272, top+10, 665, top+197), line)
        t(469, top+104, heading, 59, "narrow", "#ffffff", "mm")
        for i, (name, number) in enumerate(records):
            x = 943 + 545*i
            if i:
                s.line([(x-270, top+12), (x-270, top+196)], rule, 3)
            t(x, top+54, name, 58, "narrow", line, "mm")
            t(x, top+137, number, 75, "struck", line, "mm")
    s.line([(272, 1871), (2860, 1871)], line, 5)
    t(275, 1931, "GRID REFERENCES    •    COUNTY ROAD INDEX    04 / 97", 35, "struck", line)
    t(2850, 1931, "EMERGENCY SERVICES     BCES 14–C / A", 35, "struck", line, "rm")
    # Run off on the goldenrod that the county keeps for supplements.
    s.photocopy("#f0e2b2", skew=.52, shift=(-4, 6), ghosts=[(84, 300, 36), (80, 1020, 36), (77, 1738, 36)], streaks=[(.286, .30), (.291, .16)])
    s.punch(97)
    s.loop(*s.at(2678, 1168), 176, 62, BLUE, .05, "ball", 6.5)
    s.drag([s.at(2540, 1228), s.at(2523, 1279), s.at(2386, 1319), s.at(2290, 1316)], BLUE, "ball", 6)
    note = "Lyle said he’d stay up until the river turns.    — Kit"
    t(1360, 1335, note, 88, "kit", BLUE, "mm", angle=1)
    words = ["Bellwether County • Flood duty roster • 15 Nov 1997",
             "Night desk supplement • Use the wall map for grid references.",
             "", "On call • Beige phone • Dial four digits"]
    words += [f"{num}   {name} • {place} • {role} • {grid}" for grid, place, name, role, num in NIGHT]
    words += ["", "Lyle’s number is circled in blue.", note, "", "Local lines"]
    words += [f"{num}   {name}" for name, num in LOCAL]
    words += ["", "VHF radio • MHz"] + [f"{num}   {name}" for name, num in RADIO]
    return s, "\n".join(words), [("y", 1426)], .85


GATES = [
    ("HOLD", "Shut all channels.", "Water rises behind the dam."),
    ("NORTH", "Bypass to Ridge Cut shoulder.", "Keep the road clear of traffic."),
    ("MILL", "West sluice to the packing spur.", "Stop freight before opening."),
    ("SOUTH", "Spillway to Fir Bend Camp.", "Confirm evacuation first."),
]


@page
def gates():
    dark, mid, light = "#153958", "#407095", "#dce8dc"
    pale, pencil = "#99c3d9", "#ffe4a1"
    s = Form(dark, 4820)
    t = s.text
    # Blueprint ruled at 1/10", with a darker edge where the print was masked.
    for x in range(69,2935,53):
        s.line([(x,66),(x,1935)], "#244e6d", 2)
    for y in range(66,1935,53):
        s.line([(65,y),(2935,y)], "#244e6d", 2)
    for inset, width in [(51,5),(63,2)]:
        s.box((inset, inset, 3000-inset, 2000-inset), None, pale, width)
    for x, name in zip([416,1136,1856,2576], "ABCD"):
        t(x, 28, name, 30, "struck", pale, "mm")
        t(x, 1970, name, 30, "struck", pale, "mm")
    s.line([(64,320),(2935,320)], pale, 5)
    s.line([(64,1645),(2935,1645)], pale, 5)
    s.line([(1600,320),(1600,1645)], pale, 5)
    t(137,161,"SPILLWAY SELECTOR",109,"narrow",light)
    t(140,256,"BELLWETHER HYDRO    /    EMERGENCY CONTROL",48,"struck",pale)
    s.line([(2230,65),(2230,320)], pale, 4)
    t(2290,143,"CONTROL ROOM",55,"narrow",light)
    t(2292,233,"EXT. 4820",69,"struck",pencil)
    # Plan view of the gates. A dark casing separates the channels from the grid.
    def channel(path):
        points=spline(path)
        s.line(points, dark, 111)
        s.line(points, light, 95)
        s.line(points, mid, 83)
        s.dash(points, pale, 5, 40)
        for x,y,a in list(walk(points,248))[1:]:
            points=[(x+16*math.cos(a+f),y+16*math.sin(a+f)) for f in (2.35,0,-2.35)]
            s.line(points,light,6)
    def signal(x,y,index):
        # The panel and number keys start at one. Only telemetry events are zero-based.
        s.circle(x,y,57,dark,light,5)
        t(x,y,f"{index+1:02d}",59,"struck",pencil,"mm")
    # Reservoir rim, retaining walls and three outlets.
    bank = [(370,523),(423,540),(459,602),(524,610),(583,687),(629,699),(653,791),
            (952,791),(982,722),(1038,714),(1132,637),(1164,558),(1191,519)]
    s.draw.polygon(bank,"#2b5b7d")
    for y in range(545,780,42):
        start = 449+(y-545)*.92
        end = 1180-(y-545)*.96
        for x in range(int(start),int(end)-43,63):
            s.line([(x,y),(x+38,y)],pale,3)
    s.line(bank, light, 7)
    t(806,451,"RESERVOIR",59,"struck",light,"mm")
    for k in range(2):
        d = 1 if k==0 else -1
        x = 590 if k==0 else 1024
        s.line([(x-113*d,681),(x,743),(x+55*d,869),(x+51*d,966)],pale,4)
        for i in range(5):
            s.line([(x+d*(43+i*18),958),(x+d*(52+i*18),989)],pale,4)
    channel([(982,852),(1161,852),(1320,764),(1330,623)])
    channel([(654,891),(555,960),(391,967),(328,1082),(328,1209)])
    channel([(853,891),(872,1072),(943,1153),(1110,1185),(1176,1352)])
    # Arch dam and elevation hatching.
    s.box((545,780,1067,929),dark,light,6)
    s.box((553,799,1059,908),mid,light,4)
    for x in range(568,1046,39):
        s.line([(x,801),(x-13,905)],pale,4)
    for x in (532,1057):
        s.box((x,758,x+25,959),dark,light,4)
    signal(805,852,0)
    signal(1305,772,1)
    signal(406,976,2)
    signal(1046,1172,3)
    for x,y,title,subtitle in [(1345,452,"RIDGE CUT","shoulder"),(394,1315,"PACKING","rail spur"),(1172,1460,"FIR BEND","camp")]:
        t(x,y,title,65,"narrow",light,"mm")
        t(x,y+68,subtitle,57,"reg",pale,"mm")
    s.line([(1223,558),(1475,558)],light,5)
    s.line([(1223,580),(1475,580)],light,5)
    s.dash([(1226,569),(1469,569)],light,2,27)
    for x in range(166,555,36):
        s.line([(x,1190),(x+2,1245)],light,5)
    for y in (1203,1230):
        s.line([(167,y),(537,y)],light,6)
    for x in (1012,1133,1254):
        s.line([(x,1402),(x+45,1336),(x+90,1402),(x,1402)],light,4)
        s.line([(x+45,1336),(x+45,1401)],light,3)
    # Survey north and revision identifier.
    s.arrow([(225,655),(225,491)],light,5,49)
    t(225,437,"N",59,"serif",light,"mm")
    t(136,1565,"PLAN    /    NOT TO SCALE",38,"struck",pale)
    t(1682,401,"ONE CHANNEL AT A TIME",64,"narrow",pencil)
    for i,(name,action,warning) in enumerate(GATES):
        y = 516 + 287*i
        s.line([(1678,y-45),(2861,y-45)],pale,3)
        signal(1740,y+51,i)
        t(1849,y+39,name,76,"narrow",light)
        t(1850,y+125,action,62,"reg",light,limit=1010)
        t(1850,y+195,warning,61,"narrow",pencil,limit=1010)
    s.line([(769,1645),(769,1936)],pale,4)
    s.line([(1488,1645),(1488,1936)],pale,4)
    s.line([(2204,1645),(2204,1936)],pale,4)
    t(147,1755,"WATER LEVEL",74,"narrow",light)
    t(147,1842,"HEAD   /   METRES",46,"struck",pale)
    for x,value,title in [(1129,"10.5 m","WATCH   /   AMBER"),(1846,"11.2 m","SPILL")]:
        t(x,1742,value,92,"struck",pencil,"mm")
        t(x,1859,title,61,"narrow",light,"mm")
    t(2270,1746,"DWG   H–04",61,"struck",light)
    t(2270,1840,"REV. 6    02/93",46,"struck",pale)
    words = ["Bellwether Hydro • Emergency control • H–04 • February 1993",
             "Spillway selector • Control room 4820", "",
             "Water level in metres", "10.5 m   WATCH / AMBER", "11.2 m   SPILL", "",
             "One channel at a time"]
    words += [f"{i+1:02d}   {name} • {action} {warning}" for i,(name,action,warning) in enumerate(GATES)]
    words += ["", "Plan view • North is up. The reservoir is above the dam. The Ridge Cut is northeast, the packing spur southwest and the campground southeast."]
    return s, "\n".join(words), [("x", 1610), ("y", 959)], .9


SOURCES = ["DAM", "SPUR", "GRANGE", "EAST", "DESK", "OLD"]
RETURNS = ["SHERIFF", "FIRE", "TOWER", "MEDIC", "TAPE", "SHUNT"]
WIRE_COLORS = ["#b55134", "#e6af49", "#7ca66a", "#5d9dbe", "#ebdfbd", "#a56c91"]


def mast(s, x, y, lower):
    """Two beacon lamps and a compact elevation of the corresponding tower."""
    ink = "#32423f"
    s.line([(x-103,y+292), (x-31,y+3), (x+31,y+3), (x+103,y+292)], ink, 7)
    s.line([(x-132,y+292),(x+128,y+292)], ink, 7)
    for i in range(3):
        r = 30 + 24*i
        for sign in [-1,1]:
            s.line([(x+r*sign,y+96*i), (x-(r+24)*sign,y+96*(i+1))], ink, 5)
    for n,on in enumerate([False,lower]):
        cy = y+n*165
        s.circle(x,cy,54,s.stock)
        if on:
            for k in range(12):
                a=k*math.pi/6
                s.line([(x+r*math.cos(a),cy+r*math.sin(a)) for r in (57,77)],RED,6)
        s.circle(x,cy,45,"#faca49" if on else ink,ink,6)
        if not on:
            s.line([(x-18,cy),(x+18,cy)],s.stock,5)
        else:
            s.circle(x,cy,17,s.stock)
        s.text(x+140,cy, "LIT" if on else "DARK",50,"struck",RED if on else ink)


@page
def pairs():
    s = Form("#dedec8", 1509)
    t = s.text
    ink, plate, cream, green = "#183638", "#2d433f", "#f2e6c4", "#284d4b"
    # A contact print of the physical board, with mounting screws and paper legends.
    s.punch(94,r=38)
    s.line([(161,75),(161,1918)],green,4)
    t(240,153,"LINE IDENTIFICATION",109,"narrow",ink)
    t(241,258,"BELLWETHER TELEPHONE SERVICE   /   BATTERY BOARD",47,"struck",green)
    s.stamp(2450,173,"FIELD COPY",80,3,BLUE,"narrow")
    s.line([(240,327),(2860,327)],green,7)
    s.line([(240,342),(2860,342)],green,2)
    s.box((241,406,1491,1456),plate,ink,8)
    s.box((257,423,1475,1441),None,"#8b9985",3)
    for x in (295,1434):
        for y in (456,1409):
            s.circle(x,y,16,"#aaba9f")
            s.line([(x-10,y-7),(x+10,y+7)],plate,5)
    t(596,494,"INCOMING",61,"narrow",cream,"mm")
    t(1164,494,"DESTINATION",61,"narrow",cream,"mm")
    for i, (src, dst) in enumerate(zip(SOURCES,RETURNS)):
        y = 604+137*i
        s.box((333,y-49,692,y+49),cream)
        s.box((1026,y-49,1402,y+49),cream)
        t(355,y,"0"+str(i+1),47,"struck",green)
        t(453,y,src,61,"narrow",ink)
        t(1049,y,"0"+str(i+1),47,"struck",green)
        t(1143,y,dst,61,"narrow",ink,limit=244)
        for x,rim in [(762,WIRE_COLORS[i]),(959,cream)]:
            s.circle(x,y,49,rim)
            s.circle(x,y,34,plate,ink,4)
            s.circle(x,y,22,"#101e1d")
    s.line([(861,463),(861,1399)],"#8b9985",3)
    # The two test branches cross without joining. Stroke and bridge shape both
    # identify the selected lead, even without colour vision.
    t(1625,456,"TOWER FEED TEST",79,"narrow",ink)
    t(2854,454,"CAM 04",58,"struck",green,"rm")
    t(1626,560,"Trace lamps to the source for 03 TOWER.",64,"reg",green,limit=1230)
    mast(s,1801,709,True)
    mast(s,2445,709,False)
    p = [(2445,1001),(2445,1046),(1801,1242),(1801,1300)]
    q = [(1801,1001),(1801,1046),(2445,1242),(2445,1300)]
    s.dash(p,ink,11,34,.68)
    s.line(q,s.stock,36)
    s.line(q,BLUE,11)
    for x,item in [(1801,"01   DAM"),(2445,"05   DESK")]:
        s.circle(x,1300,17,s.stock,ink,5)
        s.box((x-170,1324,x+285,1441),None,ink,4)
        t(x+57,1380,item,62,"struck",ink,"mm")
    s.line([(239,1519),(2860,1519)],ink,5)
    s.line([(1512,1559),(1512,1868)],ink,3)
    t(241,1611,"Source first, then destination.",68,"narrow",ink)
    t(241,1712,"Reusing a destination moves the lead.",60,"reg",ink,limit=1220)
    t(241,1808,"Keep it in place through the incident time.",60,"reg",ink)
    t(1590,1611,"05   TAPE records sworn traffic.",65,"narrow",ink)
    t(1590,1712,"06   SHUNT isolates without answering.",62,"narrow",ink)
    t(1590,1812,"OLD is the flood party line.   — Lyle",80,"lyle",BLUE,room=1200)
    s.line([(240,1888),(2860,1888)],ink,4)
    t(241,1940,"TEST    LISTEN      /      CUT    DISCONNECT      /      STANDBY DC",38,"struck",green)
    t(2855,1940,"T–18    REV 09/89",38,"struck",green,"rm")
    words = ["Bellwether Telephone Service • Battery board • T–18",
             "Line identification • Field copy", "",
             "Source first, then destination. Reusing a destination moves the lead. Keep it in place through the incident time.",
             "", "TEST to listen. CUT to disconnect. Standby DC power.", "", "Incoming source jacks • Left side"]
    words += [f"0{i+1}   {label}" for i,label in enumerate(SOURCES)]
    words += ["", "Destination jacks • Right side"]
    words += [f"0{i+1}   {label}" for i,label in enumerate(RETURNS)]
    words += ["", "05   TAPE records sworn traffic.",
              "06   SHUNT isolates without answering.",
              "Lyle wrote that OLD is the flood party line.", "",
              "Tower feed test • Camera 04",
              "The two test leads cross without joining.",
              "Upper dark and lower lit • solid line to source 05 DESK.",
              "Both dark • dashed line to source 01 DAM.",
              "Route the selected source to destination 03 TOWER."]
    return s, "\n".join(words), [("x", 1543), ("y", 1511)], 1.03


TIMES = [
    ("Fire 2", "154.3", "6 min east   /   4 min west"),
    ("Sheriff", "155.7", "4 min west"),
    ("Medic 3", "3103", "4 min local   /   5 min via Ridge if clear"),
]


@page
def routes():
    s = Form("#ffffff",1543)
    t = s.text
    ink, red, green = "#1b2020","#30201c","#20302b"
    s.box((61,59,2939,1941),None,ink,6)
    s.box((72,70,2928,1930),None,ink,2)
    s.seal(230,207,94)
    t(385,174,"FIELD APPROACHES",99,"narrow",ink)
    t(387,265,"BELLWETHER COUNTY    /    RESPONSE NOTES",44,"bold",green)
    s.stamp(2293,203,"NIGHT CREW",66,3,red,"narrow")
    t(2772,147,"N",53,"serif",ink,"mm")
    s.arrow([(2772,306),(2772,192)],green,7,50)
    s.line([(72,348),(2928,348)],ink,6)
    for x in (1023,1974):
        s.line([(x,348),(x,1433)],ink,4)
    for i,(code,name) in enumerate([("G2","GRANGE HALL"),("D3","PACKING SPUR"),("F4","FIR BEND CAMP")]):
        x = 76+951*i
        s.box((x,351,x+943,461),green)
        t(x+55,402,code,54,"struck",s.stock)
        t(x+196,402,name,71,"narrow",s.stock)
    # The shelter has a north kitchen. The switch room opens off the west wall.
    s.box((154,530,942,1174),"#e4ddbc",ink,12)
    s.box((164,541,932,697),"#d3dcb8")
    s.box((164,705,461,1162),"#d8cfaa")
    s.line([(164,697),(551,697)],ink,10)
    s.line([(689,697),(931,697)],ink,10)
    s.line([(461,697),(461,827)],ink,10)
    s.line([(461,967),(461,1170)],ink,10)
    s.line([(582,1169),(729,1169)],s.stock,18)
    for a,b,y in [(552,690,697),(584,728,1170)]:
        s.line([(a,y),(a,y-119)],ink,6)
        s.draw.arc((a-119,y-119,a+119,y+119),270,357,ink,4)
    s.draw.arc((335,834,587,1086),269,358,ink,4)
    s.line([(461,960),(587,960)],ink,6)
    t(411,606,"KITCHEN",69,"narrow",ink,"mm")
    t(310,820,"BREAKER",57,"narrow",ink,"mm")
    t(310,885,"ROOM",57,"narrow",ink,"mm")
    for x in [721,803,885]:
        s.box((x-33,559,x+33,634),None,ink,4)
        s.circle(x,596,22,None,ink,4)
    s.box((211,1004,353,1101),None,ink,4)
    for x in range(231,352,33):
        s.line([(x,1022),(x,1085)],ink,8)
    t(724,799,"HALL",57,"struck",green,"mm")
    for y in (887,955,1023):
        for x in (653,766):
            s.box((x,y,x+93,y+38),None,green,4)
    s.arrow([(652,1085),(652,1241)],red,11,43)
    t(540,1297,"SOUTH   /   STOCK PENS",63,"narrow",red,"mm")
    t(540,1372,"High ground",63,"reg",ink,"mm")
    # A yard lever plate distinguishes the dead-end sand drag from the main line.
    def track(path):
        for x,y,a in walk(path,42):
            s.line([(x+47*math.sin(a),y-47*math.cos(a)),(x-47*math.sin(a),y+47*math.cos(a))],"#887554",10)
        for u in (-1,1):
            s.line([(x+u*26*math.sin(a),y-u*26*math.cos(a)) for x,y,a in walk(path,6)],ink,8)
    track([(1497,535),(1497,686),(1259,906),(1259,1115)])
    track([(1497,535),(1497,686),(1742,906),(1742,1115)])
    for x in (1497,1555):
        s.line([(x,514),(x,613)],s.stock,39)
    s.box((1454,532,1538,734),ink)
    s.line([(1497,542),(1497,702)],s.stock,5)
    s.arrow([(1497,553),(1497,705)],s.stock,9,36)
    t(1237,594,"LEVER",55,"struck",green,"mm")
    s.arrow([(1338,594),(1435,594)],green,6,24)
    # Shapes, words and path geometry all convey the selection.
    s.draw.polygon([(1258,702),(1360,878),(1156,878)],s.stock,outline=red,width=12)
    s.line([(1258,765),(1258,829)],red,10)
    s.circle(1258,849,7,red)
    s.draw.polygon([(1742,696),(1846,798),(1742,900),(1638,798)],"#fffdeb",outline=ink,width=10)
    for k in range(105):
        s.circle(s.rng.randint(1161,1356),s.rng.randint(1040,1119),s.rng.randint(2,6),"#a6976d")
    s.line([(1161,1121),(1356,1121)],red,12)
    s.line([(1161,1141),(1356,1141)],red,8)
    s.arrow([(1742,1081),(1742,1167)],ink,9,35)
    t(1261,1225,"TRIANGLE",59,"narrow",red,"mm")
    t(1733,1225,"WHITE DIAMOND",55,"narrow",ink,"mm")
    t(1261,1304,"Sand drag",59,"reg",ink,"mm")
    t(1733,1304,"Through road",59,"reg",ink,"mm")
    t(1261,1371,"STOP",58,"struck",red,"mm")
    # The ford is on the river to the west. The high trail links the forest
    # service road to the cemetery, northeast of the camp.
    river=spline([(2105,483),(2114,573),(2053,734),(2099,868),(2112,1037),(2057,1155),(2118,1210)])
    s.line(river,BLUE,75)
    s.line(river,"#81a5a4",67)
    for x,y,a in walk(river,24):
        s.line([(x-9,y),(x+9,y)],"#e6eed8",3)
    for x,y in [(2365,553),(2394,806),(2764,1120),(2828,1011),(2811,1178),(2207,604)]:
        s.line([(x-25,y+19),(x,y-33),(x+25,y+19),(x-25,y+19)],green,5)
        s.line([(x,y+1),(x,y+46)],green,5)
    trail=spline([(2352,1080),(2488,1090),(2582,977),(2683,948),(2786,772),(2726,654)])
    s.line(trail,green,40)
    s.line(trail,"#f4edcf",27)
    s.dash(trail,green,6,28)
    for x in (2640,2721,2800):
        s.line([(x,572),(x,647)],ink,8)
        s.line([(x-27,597),(x+27,597)],ink,8)
    t(2656,523,"CEMETERY",57,"narrow",ink,"mm")
    t(2480,724,"HIGH TRAIL",59,"narrow",green,"mm")
    s.arrow([(2471,779),(2583,863),(2668,864)],green,7,30)
    s.dash([(2037,967),(2270,983)],red,9)
    for i in (-1,1):
        s.line([(2050,966-60*i),(2172,966+60*i)],red,15)
    t(2258,888,"FORD",59,"narrow",red,"mm")
    s.draw.polygon([(2304,979),(2403,1136),(2205,1136)],s.stock,outline=ink,width=8)
    s.line([(2304,979),(2304,1136)],ink,5)
    t(2310,1181,"CAMP",57,"narrow",ink,"mm")
    t(2454,1293,"FOREST SERVICE RD TO CEMETERY",57,"narrow",green,"mm")
    t(2449,1371,"Low river ford unsafe",59,"reg",red,"mm")
    s.line([(74,1434),(2926,1434)],ink,5)
    s.line([(1936,1434),(1936,1929)],ink,5)
    t(139,1512,"RESPONSE TIMES",64,"narrow",green)
    for i,(unit,number,duration) in enumerate(TIMES):
        y=1625+i*108
        s.line([(132,y-56),(1880,y-56)],"#998d66",3)
        t(155,y,unit,63,"narrow",ink)
        t(502,y,number,57,"struck",green)
        t(866,y,duration,62,"reg",ink,limit=996)
    # White copies for the crews. Somebody has gone over the two dangers in red.
    s.photocopy("#eeeee9",skew=-.38,shift=(-3,5),streaks=[(.119,.22),(.872,.30)],dark=.06)
    s.drag([s.at(1253,690),s.at(1372,886),s.at(1144,888),s.at(1246,694)],RED,width=14)
    s.drag([s.at(2042,902),s.at(2112,968),s.at(2182,1032)],RED,width=15)
    s.drag([s.at(2180,904),s.at(2110,966),s.at(2046,1034)],RED,width=15)
    # A motel message slip tucked into the field guide. The tree is another
    # way to match a caller's description if the player missed the ice noise.
    green = "#245248"
    s.box((1985,1483,2896,1909),"#af9e78")
    s.box((1976,1474,2887,1900),"#faf1d8")
    s.box((1993,1494,2869,1882),None,green,4)
    s.box((2004,1505,2858,1871),None,green,2)
    x0,y0=2112,1541
    s.box((x0-9,y0+83,x0+9,y0+222),green)
    for dy,w,h in [(0,45,85),(37,61,95),(75,75,102),(121,89,85)]:
        s.draw.polygon([(x0,y0+dy),(x0+w,y0+dy+h),(x0,y0+dy+h-17),(x0-w,y0+dy+h)],green)
    t(2112,1817,"F2",50,"struck",green,"mm")
    s.line([(2228,1533),(2228,1849)],green,3)
    t(2541,1574,"PINE REST",76,"serif",green,"mm")
    t(2541,1647,"MOTOR COURT   •   6211",39,"struck",green,"mm")
    s.line([(2278,1696),(2805,1696)],"#a3a180",3)
    t(2538,1740,"Room 6 is by",72,"clerk",BLUE,"mm",angle=2)
    t(2541,1812,"the ice machine.",72,"clerk",BLUE,"mm",angle=2)
    for x,y,sign in [(2009,1507,-1),(2857,1866,-1)]:
        s.draw.polygon([(x+a,y+b*sign) for a,b in [(-91,-28),(29,90),(91,30),(-28,-91)]], "#d7c899")
        s.line([(x-88,y-26*sign),(x+28,y+89*sign)],"#af9f76",3)
    words = ["Bellwether County • Field approaches • Night crew", "North is up.", "",
             "G2   Grange Hall", "Kitchen to the north. Breaker room to the west. The south exit leads to the stock pens on high ground.", "",
             "D3   Packing spur", "Triangle lever • Sand drag. Stops the train.", "White diamond lever • Through road.", "",
             "F4   Fir Bend Camp", "Take the high trail along Forest Service Road to the old cemetery. The low river ford west of camp is unsafe.", "",
             "Response times"]
    words += [f"{unit} • {number} • {duration}" for unit,number,duration in TIMES]
    words += ["", "F2   Pine Rest Motor Court • 6211", "A pine tree is printed on a motel message slip.", "Handwritten in blue • Room 6 is by the ice machine."]
    return s, "\n".join(words), [("x",1020), ("x",1981)], .92


TESTIMONY = [
    ("Q.","Who authorized the SOUTH release at 00:42?"),
    ("A.","I did. To save the packing floor."),
    ("Q.","You knew it would go through Fir Bend Camp."),
    ("A.","I had the list. All the cabins were empty."),
    ("Q.","And the bunkhouse?"),
    ("A.","Six orchard hands. They weren’t on the list."),
    ("Q.","Had they called before the board fire at 00:51?"),
    ("A.","I’d written down all six names."),
    ("",  "One man made me spell his twice."),
]


def staple(s, x, y):
    """Rust bleeding around the two small holes of a flat staple."""
    for off in (-65,65):
        for _ in range(32):
            r = s.rng
            s.circle(x+off+r.randint(-24,22),y+r.randint(-15,19)-off*.17,r.randint(1,7),r.choice(["#b89669","#cca77d","#b47d4a"]))
        s.circle(x+off,y-off*.17,11,"#553924")
    s.line([(x-69,y+13),(x+68,y-9)],"#664933",8)
    s.line([(x-66,y+9),(x+65,y-13)],"#a8a493",6)
    s.line([(x-62,y+7),(x+59,y-14)],"#e2dac0",3)


@page
def inquest():
    s = Form("#e9d3b1", 1651)
    t = s.text
    ink, purple, rule = "#382e29", "#48374a", "#ab826c"
    # Red-ruled legal paper, extracted from a witness statement.
    s.line([(244,0),(244,2000)],rule,5)
    for x in (257,2802):
        s.line([(x,0),(x,2000)],rule,3)
    staple(s,137,134)
    s.line([(320,314),(2733,314)],ink,6)
    s.line([(320,327),(2733,327)],ink,3)
    t(321,125,"CORONER’S INQUEST",95,"serif",ink)
    t(326,235,"BELLWETHER COUNTY    /    EXCHANGE FIRE",52,"struck",ink)
    t(2734,137,"EXHIBIT C",66,"struck",purple,"rm")
    t(2734,240,"FIRE   16 NOV 1965",55,"typed",purple,"rm")
    t(327,417,"JEAN PARR   (J.P.)   /   BOARD SUPERVISOR",62,"struck",purple)
    s.line([(320,494),(2735,494)],rule,4)
    for n,(role,words) in enumerate(TESTIMONY):
        y=588+n*103+(n//2)*30
        t(193,y,"%02d" % (n+1),43,"typed","#806458","rm")
        t(320,y,role,67,"struck",ink)
        t(492,y,words,68,"typed",purple,limit=2242)
    s.drag([(466,1148),(752,1160),(1135,1152),(1192,1163)],RED)
    s.line([(320,1642),(2734,1642)],ink,3)
    t(324,1736,"WARNING SHEET   /   ERASED",61,"struck",ink)
    t(327,1846,"Original withheld from file.",66,"typed",purple)
    s.stamp(2281,1790,"WITHHELD",101,-4,RED,"narrow")
    t(189,1889,"C–7",42,"struck",ink,"rm")
    words = ["Coroner’s inquest • Bellwether County • Exhibit C",
             "Exchange fire • 16 November 1965", "Jean Parr (J.P.) • Board supervisor", ""]
    words += [(prefix+"   " if prefix else "")+sentence for prefix,sentence in TESTIMONY]
    words += ["", "The words “Six orchard hands” are crossed out in red.", "Warning sheet erased. Original withheld from file.", "Stamped WITHHELD."]
    return s, "\n".join(words), [("x", 1601), ("y", 739), ("y", 1394)], 1.31


@page
def relief():
    s = Form("#ede1c6", 1406)
    t = s.text
    ink, dark, line = "#36291f", "#772c20", "#92694f"
    # A two-colour letterpress procedure card. The operator's entry time has
    # to be recovered from the register in the other file.
    s.box((58,54,2942,1946),None,dark,8)
    s.box((74,71,2926,1929),None,line,3)
    for x in (117,2883):
        for y in (116,1884):
            s.holes.append((x,y,13))
    s.line([(133,394),(2861,394)],ink,8)
    s.line([(133,405),(2861,405)],ink,3)
    t(1500,163,"B E L L W E T H E R    T E L E P H O N E    E X C H A N G E",46,"bold",dark,"mm")
    t(1500,288,"Night Relief Test",130,"serif",ink,"mm")
    # The format example deliberately uses a different time from the log.
    t(178,512,"I.    VERIFICATION",69,"serif",dark)
    t(176,633,"Use the time of the first entry in the relief register for Board No. 2.",64,"sans",ink,limit=2360)
    t(176,735,"Dial four digits on the local line. Keep any leading zeroes.",64,"sans",ink)
    s.box((181,819,1637,1022),"#e4ceaa",line,4)
    t(243,919,"EXAMPLE",51,"struck",dark)
    t(597,919,"14:06",79,"struck",ink)
    s.arrow([(945,919),(1136,919)],dark,7,31)
    t(1280,919,"1406",79,"struck",ink)
    t(2255,905,"Use the beige phone.  — Kit",82,"kit",BLUE,"mm",angle=3)
    s.line([(146,1100),(2854,1100)],line,3)
    t(179,1207,"II.   DUPLICATE TRAFFIC",69,"serif",dark)
    t(177,1323,"If two parties claim the desk, hold both connections for the record.",64,"sans",ink,limit=2588)
    for i,(source,dst,details) in enumerate([
        ("06   OLD","06   SHUNT","Isolate the old line."),
        ("05   DESK","05   TAPE","Make a live recording.")
    ]):
        y=1494+163*i
        for x,w,name in [(182,541,source),(1050,593,dst)]:
            s.box((x,y-64,x+w,y+64),None,ink,5)
            t(x+w/2,y,name,65,"struck",ink,"mm")
        s.arrow([(739,y),(1023,y)],dark,8,38)
        t(1770,y,details,71,"italic",ink)
    s.line([(146,1785),(2854,1785)],line,3)
    t(185,1859,"KEEP WITH THE BOARD   /   NIGHT SUPERVISOR",42,"struck",dark)
    t(2802,1859,"B.T.E.    7–B    09 / 65",42,"struck",dark,"rm")
    words = ["Bellwether Telephone Exchange • Night relief test • September 1965",
             "Keep with the board • Night supervisor", "",
             "I. Verification", "Use the time of the first entry in the relief register for Board No. 2.",
             "Dial four digits on the local line. Keep any leading zeroes.",
             "Example • 14:06 becomes 1406.", "Kit wrote, “Use the beige phone.”", "",
             "II. Duplicate traffic",
             "If two parties claim the desk, hold both connections for the record.",
             "06 OLD to 06 SHUNT • Isolate the old line.",
             "05 DESK to 05 TAPE • Make a live recording."]
    return s, "\n".join(words), [("y", 1104)], 1.02


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("ids", nargs="*", help="Render selected pages. Default is all.")
    parser.add_argument("--proof", action="store_true", help="Small private previews without changing game assets")
    args = parser.parse_args()
    transcript_path = OUT / "transcripts.json"
    transcripts = json.loads(transcript_path.read_text())
    if args.proof:
        PROOFS.mkdir(parents=True, exist_ok=True)
    for key in args.ids or PAGES:
        if key not in PAGES:
            parser.error("Unknown page "+key)
        sheet, copy, folds, wear = PAGES[key]()
        if args.proof:
            sheet.img.resize((939, 626), Image.Resampling.LANCZOS).save(PROOFS / f"{key}.png")
            (PROOFS / f"{key}.txt").write_text(copy+"\n")
        else:
            sheet.finish(key, folds, wear)
            transcripts[key] = copy
    if not args.proof:
        transcript_path.write_text(json.dumps(transcripts, ensure_ascii=False, indent=2)+"\n")


if __name__ == "__main__":
    main()
