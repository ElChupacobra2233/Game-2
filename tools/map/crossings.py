"""Original two-ink road inspection card. No photographs or external graphics."""
import argparse
import json
import math
from pathlib import Path

import printshop
from printshop import Sheet, PAPER, BLUE, LEAD, RED, spline

INK = "#173d40"
MID = "#60827b"
MIST = "#b1bda0"
SKY = "#e8e4c7"
RED_INK = "#9f3925"
RUST = "#bc5833"
W, H = 880, 620
CX = W//2


class Plate(Sheet):
    """A relief illustration viewed east from a vehicle on the west bank."""
    def __init__(self, seed):
        super().__init__((W, H), SKY, seed)

    def stroke(self, pts, color=INK, width=4):
        self.line(pts, color, width)

    def shape(self, pts, color, border=None, width=3):
        self.draw.polygon(pts, color, border, width)

    def pine(self, x, y, h, color):
        r = self.rng
        self.stroke([(x, y), (x, y-h)], color, max(1, int(h*.035)))
        for i in range(9):
            b = y-h+i*h*.096
            span = h*(.033+i*.015)*r.uniform(.88, 1.24)
            self.shape([(x, b), (x-span, b+h*.17), (x-1, b+h*.12),
                        (x+span, b+h*.165)], color)

    def skyline(self, high=0):
        r = self.rng
        for _ in range(86):
            x, y = r.randint(-60, W), r.randrange(14, 205)
            self.stroke([(x, y), (x+r.randrange(16, 155), y)], "#c0c8ac", r.choice([1, 1, 2, 3]))
        # Three separate Cascade ridgelines. Pine crowns are denser in the cuts.
        for layer, tone in enumerate([MIST, MID, INK]):
            base = 128+layer*72
            def ridge(x):
                return base+42*math.sin(x/152+layer)+14*math.sin(x/34-layer)+8*math.cos(x/15+layer)
            pts = [(x, ridge(x)+r.uniform(-7, 7)) for x in range(-6, W+7, 6)]
            self.shape(pts+[(W, 405), (-5, 405)], tone)
            for x, y in pts:
                if layer<2:
                    v = r.uniform(11, 70)
                    self.stroke([(x,y+4), (x-v*.45, y+v)], SKY if not layer else MIST, 2)
                else:
                    h = 25+high*abs(x-CX)/CX+r.uniform(0, 46)
                    self.pine(x, min(341,y)+25, h, tone)
        for _ in range(42):
            x = r.randint(0,W)
            y = r.randint(308, 385)
            self.stroke([(x, y), (x+r.randrange(8, 96),y)], r.choice([MIST,MID]),2)

    def highway(self, horizon=306, width=441, double=True):
        r=self.rng
        self.shape([(CX-12,horizon),(CX+12,horizon),(CX+width,H),(CX-width,H)],MIST,INK,5)
        for _ in range(1000):
            y=r.uniform(horizon+25,H)
            k=(y-horizon)/(H-horizon)
            x=CX+r.uniform(-width*.95,width*.95)*k
            self.stroke([(x,y),(x+(x-CX)*.03,y+r.uniform(.5,5))], r.choice([SKY,MID,MID]), r.choice([1,1,2]))
        for d in [-1,1]:
            self.shape([(CX+d*9,horizon),(CX+d*(width-35),H),(CX+d*(width-16),H)],SKY)
        if double:
            for v,w in [(.09,.12),(.15,.19),(.24,.30),(.39,.49),(.62,.78),(.94,1)]:
                self.shape([(CX-11*v,horizon+v*(H-horizon)),(CX+11*v,horizon+v*(H-horizon)),
                            (CX+11*w,horizon+w*(H-horizon)),(CX-11*w,horizon+w*(H-horizon))],SKY,INK,1)

    def pole(self,x,y,h):
        self.stroke([(x, y), (x, y-h)],INK,round(.043*h))
        for dy in [.07,.15]:
            top = y-h+dy*h
            self.stroke([(x-.17*h,top),(x+.17*h,top)],INK,max(4,round(h*.026)))
            for dx in [-.14,.14]:
                self.stroke([(x+dx*h,top),(x+dx*h,top-.04*h)],INK,max(4,round(h*.031)))

    def poles(self,poles):
        for x,y,h in poles:self.pole(x,y,h)
        for (x,y,h),(a,b,c) in zip(poles,poles[1:]):
            for sign in [-1,1]:
                i,j = x+sign*.14*h, y-h*.965
                m,n = a+sign*.14*c, b-c*.965
                self.stroke(spline([(i,j),((i+m)/2,(j+n)/2+26),(m,n)]), INK, 3)

    def rail(self,d,height):
        # Heavy galvanized safety rail, foreshortened toward the centre.
        def post(v):
            return CX+d*(32+477*v), 316+310*v
        for v in [.012,.04,.08,.132,.208,.316,.486,.715,1]:
            x,y=post(v)
            h=height*v+16
            self.box((x-15*v-1,y-h,x+15*v+1,y),INK)
            self.stroke([(x,y-h+4),(x,y-4)],SKY,round(5*v)+1)
        for ratio in [.32,.93]:
            def tip(v):
                x,y=post(v)
                return x,y-ratio*(height*v+16)
            self.stroke([tip(0),tip(1)],INK,9)
            self.stroke([tip(.25),tip(1)],SKY,3)

    def chevron(self,x,y,side):
        self.box((x-25,y-60,x+25,y+60),RUST,INK,5)
        for d in (-42,-13,16):
            self.stroke([(x-18*side,y+d+16),(x+19*side,y+d-2)],SKY,10)

    def dam(self):
        self.skyline(58)
        self.box((0,340,W,H),MID)
        for i in range(110):
            x,y=self.rng.randint(0,W),self.rng.randint(344,H)
            self.stroke([(x,y),(x+self.rng.randint(7,58),y)],MIST,3)
        self.poles([(850,348,309),(717,328,195),(612,308,129),(545,305,89)])
        self.highway(290,459,False)
        # Dam control house, outlets and deep concrete piers.
        self.shape([(0, 128),(211,177),(298,214),(296,376),(0,547)],MID,INK,7)
        self.shape([(0,128),(211,177),(211,438),(0,548)],MIST,INK,6)
        for x in range(10,209,20):
            self.stroke([(x,167+x*.2),(x,534-x*.5)],MID,2)
        for x in [9,59,110,160]:
            t=179+x*.21
            self.shape([(x,t),(x+41,t+9),(x+41,274),(x,274)],INK)
            self.stroke([(x+6,t+10),(x+36,t+16)],SKY,6)
            self.stroke([(x+8,t+15),(x+8,262)],MID,3)
        self.shape([(0,109),(224,161),(310,204),(293,220),(207,184),(0,137)],INK)
        self.shape([(0,119),(216,170),(284,202),(203,178)],SKY)
        for y in range(237,348,16):
            self.stroke([(224,y),(283,y+(300-y)*.35)],INK,4)
        self.box((19,297,175,363),SKY,INK,6)
        self.label(97,330,"HYDRO",42,"narrow",INK)
        for d in [-1,1]:
            self.rail(d,174)
            self.chevron(CX+d*161,337,d)
        self.stroke([(746,490),(746,140)],INK,16)
        self.shape([(746,38),(862,150),(746,262),(633,150)],SKY,INK,8)
        self.shape([(746,48),(851,150),(746,252),(644,150)],None,RED_INK,6)
        self.label(746,126,"ONE",39,"narrow",INK)
        self.label(746,168,"LANE",39,"narrow",INK)

    def warehouse(self):
        # Facade on the south (right) side of the eastbound road.
        self.shape([(W,160),(680,216),(585,280),(585,365),(W,486)],MID,INK,5)
        self.shape([(W,160),(680,216),(680,407),(W,486)],MIST,INK,6)
        for x in range(691,W,14):
            self.stroke([(x,219-(x-680)*.24),(x,400+(x-680)*.36)],MID,2)
        self.shape([(W,148),(669,206),(565,280),(659,249),(W,182)],INK)
        self.box((700,229,877,288),SKY,INK,5)
        self.label(790,259,"CO-OP",47,"narrow",INK)
        for i in range(4):
            for j in range(3 if i>1 else 2):
                x,y=541+i*87, 362+35*i-45*j
                self.box((x,y,x+85,y+44),SKY,INK,5)
                self.box((x+7,y+8,x+76,y+18),MID)
                for yy in (23,30):
                    self.stroke([(x+6,y+yy),(x+78,y+yy)],INK,2)
                self.box((x+28,y+9,x+53,y+13),INK)

    def station(self):
        self.shape([(0,180),(170,220),(254,273),(254,347),(0,433)],MIST,INK,7)
        self.shape([(0,161),(148,198),(270,274),(156,248),(0,199)],INK)
        self.box((11,234,113,399),INK)
        for y in range(248,297,12):
            self.stroke([(20,y),(102,y)],MIST,4)
        self.box((131,254,183,308),RUST,INK,4)
        self.label(157,282,"2",48,"narrow",SKY)
        self.stroke([(106,194),(106,78)],INK,10)
        for x in [58,152]:
            self.shape([(106,85),(x,64),(x,119),(106,102)],SKY,INK,6)
        self.box((95,58,117,123),INK)
        self.stroke([(88,202),(106,133),(126,207)],INK,4)

    def crossing(self):
        self.skyline(27)
        self.box((0,348,W,H),MID)
        self.highway(301,520)
        for d in [-1,1]:
            self.stroke([(CX+d*22,329),(CX+d*63,307),(CX+d*66,267)],INK,6)
            self.stroke([(CX+d*66,267),(CX,268)],INK,5)
        self.station()
        self.warehouse()
        # Ties and steel running rails in the stockyard foreground.
        for x in range(-30,912,61):
            self.stroke([(x,444+(x-440)*.013),(x-21,504+(x-440)*.012)],INK,23)
        for y in (454,492):
            self.stroke([(-1,y-6),(W,y+6)],INK,13)
            self.stroke([(-1,y-9),(W,y+3)],SKY,5)
        # White crossbuck, twin lamps, bell housing and raised gate.
        self.stroke([(259,456),(259,58)],INK,22)
        self.stroke([(255,447),(255,58)],SKY,6)
        self.draw.pieslice((227,27,291,97),180,360,INK)
        self.box((221,60,297,69),INK)
        for d in [-1,1]:
            a=(259-116,145+d*65)
            b=(259+116,145-d*65)
            self.stroke([a,b],INK,36)
            self.stroke([a,b],SKY,25)
        self.stroke([(179,259),(335,259)],INK,13)
        for x in (210,308):
            self.circle(x,258,40,SKY,INK,5)
            self.circle(x,258,33,INK)
            self.circle(x,258,21,RED_INK)
            self.circle(x-6,250,6,SKY)
        self.stroke([(106,417),(20,15)],INK,26)
        for i in range(10):
            x,y=106-8.6*i,417-40.2*i
            self.stroke([(x,y),(x-8.6,y-40.2)],SKY if i%2 else RED_INK,17)
        self.box((62,336,163,440),MIST,INK,7)
        self.circle(105,369,21,SKY,INK,5)
        self.circle(105,369,9,INK)
        self.stroke([(0,444),(177,444)],INK,8)

    def quarry(self):
        self.skyline(85)
        self.box((0,341,W,H),MID)
        self.highway(310,433)
        # Basalt cut, with survey stakes and loose blocks at the foot.
        r=self.rng
        for x in [45,85,136,210]: self.pine(x,146,r.randrange(90,160),INK)
        self.shape([(0,62),(129,115),(161,89),(214,176),(268,193),(303,286),
                    (352,311),(295,403),(0,572)],INK)
        for i in range(9):
            x=i*31-16
            y=70+i*9+i*i*1.39
            for j in range(6):
                z=y+j*(67-i*4)+r.randint(-18,15)
                self.shape([(x,z),(x+28,z-6),(x+22,z+28),(x-15,z+55)],
                           r.choice([MID,MID,MIST,SKY]))
                self.stroke([(x+15,z+9),(x-5,z+30)],INK,3)
        for i in range(80):
            x=r.randrange(0,274)
            y=520-x*.34+r.randrange(-36,67)
            self.shape([(x,y),(x+9,y-14),(x+23,y-11),(x+32,y+3)],r.choice([MIST,MID]),INK)
        # Crusher bin on a trestle with the conveyor running up behind it.
        self.stroke([(537,309),(786,120)],INK,27)
        self.stroke([(551,292),(771,124)],SKY,4)
        for j in range(4):
            x=630+j*53
            self.stroke([(x,376),(x,255-j*39)],INK,8)
        self.shape([(663,110),(857,110),(802,253),(721,253)],MIST,INK,9)
        self.box((657,88,863,125),MID,INK,7)
        for y in [142,157,172,187,202,217]:
            self.stroke([(690+(y-142)*.41,y),(836-(y-142)*.41,y)],MID,5)
        self.stroke([(723,254),(837,405),(837,203),(696,386),(696,199)],INK,10)
        self.shape([(555,389),(727,292),(W,353),(W,551)],INK)
        for i in range(310):
            x=r.randint(650,W)
            y=r.randint(321,510)
            if 301+abs(x-724)*.49<y<520-abs(x-W)*.5:self.stroke([(x,y),(x+10,y-3)],MID,4)
        self.rail(1,111)
        self.rail(-1,111)
        # The county crew has dropped the striped bridge gate.
        for x in (108,763):
            self.box((x-21,300,x+21,552),SKY,INK,7)
            self.circle(x,293,29,INK)
            self.circle(x,293,20,RUST)
            self.circle(x-6,287,6,SKY)
        self.box((63,373,807,456),SKY,INK,6)
        for x in range(75,754,95):
            self.shape([(x,380),(x+44,380),(x+84,449),(x+40,449)],RED_INK)
        self.box((301,349,577,467),SKY,INK,8)
        self.label(440,389,"ROAD",43,"narrow",INK)
        self.label(440,432,"CLOSED",49,"narrow",INK)

    def relief(self):
        # Scattered dry paper within solid ink fields and horizontal roller marks.
        for _ in range(2600):
            x,y=self.rng.randrange(W),self.rng.randrange(H)
            self.stroke([(x,y),(x+self.rng.randint(1,7),y)],SKY,1)
        self.box((0,0,W-1,H-1),None,INK,7)


def footway(page):
    line,box,label=page.line,page.box,page.label
    box((78,1512,2922,1814),None,INK,5)
    box((78,1512,341,1814),INK)
    label(209,1624,"D2",113,"narrow",PAPER)
    label(209,1724,"FOOT",42,"rubber",PAPER)
    label(394,1582,"SERVICE WALK",56,"narrow",INK,"lm")
    label(394,1660,"Above the water main.",49,"reg",INK,"lm")
    label(394,1729,"No vehicle access.",49,"reg",INK,"lm")
    line([(912,1549),(912,1772)],INK,3)
    label(1127,1573,"FIRE 2",40,"narrow",INK)
    label(1996,1573,"MOTOR COURT",40,"narrow",INK)
    # Elevation of the pipe catwalk, north face. A steel truss spans the river.
    box((988,1674,2113,1691),INK)
    box((991,1697,2111,1733),MIST,INK,5)
    line([(992,1707),(2110,1707)],SKY,6)
    for i in range(13):
        x=1002+i*91
        line([(x,1677),(x,1608)],INK,5)
        box((x-6,1694,x+6,1736),MID,INK,4)
        if i<12:
            line([(x,1675),(x+90,1610)],INK,3)
            line([(x,1610),(x+90,1675)],INK,3)
    line([(996,1608),(2101,1608)],INK,8)
    for x in (1001,1183,1911,2093):
        box((x-19,1737,x+19,1796),INK)
    for x in range(1195,1902,35):
        page.draw.arc((x,1743,x+36,1778),5,175,fill=BLUE,width=5)
    line([(2181,1549),(2181,1772)],INK,3)
    label(2534,1617,"Six minutes in boots.",61,"tess",BLUE,angle=2)
    label(2667,1711,"— Tess",57,"tess",BLUE,angle=3)


def render():
    page=Sheet(seed=615)
    line,box,label=page.line,page.box,page.label
    box((27,26,2973,1974),None,INK,7)
    box((38,37,2962,1963),None,INK,2)
    page.seal(157,146,76,INK)
    label(274,120,"RIVER APPROACHES",103,"narrow",INK,"lm")
    label(277,207,"BELLWETHER COUNTY      /      PUBLIC WORKS",41,"narrow",INK,"lm")
    line([(1153,73),(1153,224)],INK,4)
    label(1215,113,"FROM THE WEST BANK",56,"narrow",INK,"lm")
    label(1215,194,"Use grid letters with the county road index.",44,"reg",INK,"lm")
    page.stamp(2241,152,"FIELD COPY",49,6)
    label(2841,116,"PW / 14",54,"rubber",INK,"rm")
    label(2841,191,"AUG  1997",44,"type",INK,"rm")
    line([(78,262),(2922,262)],INK,5)
    records=[
        ("E1","NORTH FORK", "DECK   11 FT", "ONE LANE",
         "Last turn at the dam gate.", "No shoulder beyond the gate.", "No room to pass.", "dam"),
        ("E2","MAIN HIGHWAY", "DECK   24 FT", "TWO LANES",
         "Freight gate at the co-op.", "Upper apron off the west road.", "Mind the bins on the right.", "crossing"),
        ("E4","SOUTH TURN", "DECK   18 FT", "LOAD POSTED",
         "Loose gravel under the lip.", "Swing gate on the west side.", "11/15   Closed by supper.", "quarry"),
    ]
    for i,(grid,name,width,lanes,a,b,note,scene) in enumerate(records):
        x=78+982*i
        y=411
        box((x,293,x+W,414),INK)
        label(x+80,352,grid,80,"narrow",PAPER)
        line([(x+157,311),(x+157,395)],MIST,3)
        label(x+197,353,name,58,"narrow",PAPER,"lm")
        illustration=Plate(1945+i)
        getattr(illustration,scene)()
        illustration.relief()
        page.img.paste(illustration.img,(x,y))
        box((x,1030,x+W,1134),None,INK,5)
        label(x+26,1082,width,45,"rubber",INK,"lm")
        label(x+W-27,1082,lanes,47,"narrow",INK,"rm")
        label(x+24,1207,a,54,"reg",INK,"lm")
        label(x+24,1284,b,54,"reg",INK,"lm")
        line([(x,1336),(x+W,1336)],MID,2)
        label(x+W*.48,1407,note,66,"crew",RED if i==2 else LEAD,angle=1+2*i)
        if i==2:
            page.drag([(2192,1468),(2384,1469),(2665,1439),(2815,1430)],RED,"pencil",7)
        if i!=2:
            for j in range(295,1485,34): line([(x+931,j),(x+931,j+17)],MID,2)
    footway(page)
    label(1434,1885,"Don’t ask them east or west. Ask what they drove past.   — Kit",65,"kit",BLUE,angle=.55)
    return page


COPY="""Bellwether County • Public Works • Field copy PW / 14 • August 1997
River approaches from the west bank. Use grid letters with the county road index.

E1   North Fork
A narrow dam deck between railings. A hydro building on the left. A sign reads ONE LANE.
11 ft wide • One lane
Last turn at the dam gate. No shoulder beyond the gate.
In pencil • No room to pass.

E2   Main highway
A raised rail gate, crossbuck, bell and two lights. Behind it, a fire house marked 2 has horns on its roof. Wooden bins are stacked by the co-op on the right.
24 ft wide • Two lanes
Freight gate at the co-op. Upper apron off the west road.
In pencil • Mind the bins on the right.

E4   South turn
A rock cut, a stone hopper and a striped gate with a ROAD CLOSED sign.
18 ft wide • Load posted
Loose gravel under the lip. Swing gate on the west side.
In red pencil • 11/15   Closed by supper.

D2   Service walk
A catwalk on the water main between Fire 2 and the motor court. No vehicle access.
Six minutes in boots.    — Tess

Don’t ask them east or west. Ask what they drove past.    — Kit"""


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",type=Path,default=printshop.OUT)
    parser.add_argument("--proof",action="store_true")
    args=parser.parse_args()
    printshop.OUT=args.output
    args.output.mkdir(parents=True,exist_ok=True)
    page=render()
    page.finish("crossings",[("x",1010),("x",1994),("y",1500)],.91,args.proof)
    if not args.proof:
        path=args.output/"transcripts.json"
        data=json.loads(path.read_text()) if path.exists() else {}
        data["crossings"]=COPY
        path.write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n")


if __name__=="__main__":
    main()
