"""Fictional storm packet copies. Wren's two field photographs are separate generated props."""
from argparse import ArgumentParser
import json
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from binder import Form, PROOFS
from printshop import Sheet, BLACK, GREEN, RED, BLUE, DARK, PAPER, OUT, font, spline

PURPLE = "#403458"
RUST = "#903426"
GRAY = "#51534e"
NAMES = ("Tomas Rios", "Pete Ames", "Wesley Du", "Joe Lim", "Manny Romero", "Glen Yates")
WORDS = ("Says the post office sent it back.", "Wants to know if the bus can turn.",
         "Does not want to leave the dog.", "Says the truck is up on blocks.",
         "Asks if this costs him anything.", "Would like the time, please.")
PHOTOS = {
    "wren": """Pine Rest Motel • Lost property photograph

A flash photograph of the ice machine by the green door to Room 6. Rainwater shines on the concrete.

There’s a small red school bag under the dispenser. WREN is written on the tag. Someone stitched a cloth rabbit to the pocket. The ear on the right is hanging by a few white threads.

One empty ice bucket stands next to the bag.""",
    "wren_late": """Pine Rest Motel • Lost property photograph

The ice machine by Room 6. The same red school bag. The tag still says WREN. The ear on the right is hanging by a few white threads.

There are two ice buckets now. One is empty. The second is full, with another tag tied to the handle.

The name on the second tag reads WREN in a mirror."""
}


class Copy(Form):
    def __init__(self, size, stock, seed=1):
        Sheet.__init__(self, size, paper=stock, seed=seed)
        self.stock = stock

    def typed(self, x, y, words, size, ink=PURPLE, bold=False, angle=0):
        """Typewheel baseline drift and a slightly uneven ribbon load."""
        face = "rubber" if bold else "type"
        step = font(face, size).getlength("M")
        for i, ch in enumerate(words):
            # Fixed typist error for each key, plus play in the carriage.
            shift = math.sin(ord(ch)*.709)*1.5 + self.rng.uniform(-1.8, 1.8)
            y0 = y + math.sin(angle)*i*step + shift
            self.label(x+step*i, y0, ch, size, face, ink, "lm")
            if self.rng.random() < .12:
                self.label(x+step*i+1, y0+1, ch, size, face, ink, "lm")

    def stain(self, x, y, radius, color="#783b1b", strength=.8):
        """An irregular wet edge left by a drying cup or a coin."""
        mask = Image.new("L", self.img.size)
        brush = ImageDraw.Draw(mask)
        for i in range(55):
            t0 = self.rng.uniform(-30,330)
            r = radius+self.rng.uniform(-.045,.07)*radius
            bound = (x-r, y-r*.92, x+r, y+r*.92)
            brush.arc(bound,t0,t0+self.rng.uniform(23,150),round(self.rng.uniform(9,45)*strength),3)
        brush.ellipse((x-radius,y-radius*.92,x+radius,y+radius*.92),outline=round(17*strength),width=10)
        for i in range(20):
            angle = self.rng.uniform(0,2*math.pi)
            r = self.rng.uniform(.7,1.32)*radius
            u, v = x+math.cos(angle)*r,y+math.sin(angle)*r
            d = self.rng.uniform(.005,.04)*radius
            brush.ellipse((u-d,v-d,u+d,v+d),round(self.rng.uniform(10,52)*strength))
        mask = mask.filter(ImageFilter.GaussianBlur(2))
        self.img.paste(color,(0,0,self.w,self.h),mask)

    def mount(self, piece, origin, angle=0, torn=False):
        """Set a drawn paper on another, with a deckled edge and two contact shadows."""
        x, y = origin
        w,h = piece.img.size
        cut = Image.new("L", piece.img.size, 255)
        brush = ImageDraw.Draw(cut)
        if torn:
            for edge in (0,h):
                points = [(i,edge+(-1 if edge else 1)*self.rng.randint(1,22)) for i in range(-1,w+15,6)]
                brush.polygon(points+[(w,edge),(0,edge)],fill=0)
        else:
            brush.polygon([(0,h),(0,h-22),(17,h)],fill=0)
            brush.polygon([(w,h),(w,h-6),(w-9,h)],fill=0)
        image = piece.img.convert("RGBA")
        image.putalpha(cut)
        image = image.rotate(angle, Image.Resampling.BICUBIC, expand=True)
        # Coordinates stay anchored at the center of the original sheet.
        x += (w-image.width)//2
        y += (h-image.height)//2
        alpha = image.getchannel("A")
        shade = Image.new("L",self.img.size)
        shade.paste(alpha,(x+8,y+16))
        for blur, value in [(24,.43),(7,.46)]:
            mask = shade.filter(ImageFilter.GaussianBlur(blur)).point(lambda t: int(t*value))
            self.img.paste("#221914",(0,0,self.w,self.h),mask)
        self.img.paste(image,(x,y),alpha)

    def clip(self, x, y, angle=0):
        # Bent steel wire on the edge of a clipped sheet.
        shape = [(34,104),(35,16),(24,-12),(0,-23),(-30,-12),(-44,23),(-43,270),
                 (-24,312),(12,322),(46,299),(57,260),(55,46),(49,0)]
        path = spline([(x+a+b*angle,y+b-a*angle) for a,b in shape])
        for dx,dy,color,width in [(8,9,"#826c51",17),(3,4,"#55473a",16),(0,0,"#303b3c",14),
                                  (-1,-1,"#9b9d8b",9),(-2,-2,"#f4ebcb",4)]:
            self.line([(a+dx,b+dy) for a,b in path],color,width)


def wallet(title, note, stock="#b59265", seed=1188):
    folder = Copy((3000,2000),stock,seed)
    folder.box((0,0,79,2000),"#403934")
    for x,c in [(64,"#1b2222"),(80,"#d5b786"),(96,"#815d3b"),(111,"#d0b282")]:
        folder.line([(x,0),(x,2000)],c,4)
    folder.label(280,57,title,41,"rubber","#463728","lm")
    folder.label(2858,57,note,41,"rubber","#463728","rm")
    for y in [320,1010,1730]:
        folder.circle(41,y,23,"#806651")
        folder.circle(41,y-5,18,"#151d21")
    return folder


def carbon(named=False):
    folder = wallet("BELLWETHER COUNTY     •     INQUEST     /     1965", "ATTACHMENT   C–2")
    record = Copy((2570,1718),"#c4d2c7",1646)
    ink, gray = "#324b51", "#849c98"
    for x in [48,2522]:
        record.dash([(x,14),(x,1704)],gray,2,18,.52)
    record.text(118,111,"BELLWETHER TELEPHONE EXCHANGE",83,"serif",ink)
    record.text(120,212,"PARTY LINE TRAFFIC     /     NIGHT SERVICE",53,"rubber",ink)
    record.stamp(2160,135,"CARBON  2",72,-3,PURPLE)
    record.line([(112,285),(2458,285)],ink,8)
    record.line([(112,300),(2458,300)],ink,2)
    headings = [(124,"DATE", "16 NOV 1965"), (740,"TIME", "00.46"), (1100,"LOCATION","FIR BEND BUNKHOUSE"), (2132,"OPR.","J.P.")]
    for x,title,entry in headings:
        record.text(x,357,title,42,"narrow",ink)
        record.typed(x,435,entry,70)
    record.box((110,509,2460,606),ink)
    for x,title in [(140,"NO."),(375,"NAME AS GIVEN"),(1130,"MESSAGE   /   NOTES TAKEN")]:
        record.text(x,557,title,49,"narrow","#dce0c6")
    for x in (112,323,1070,2458):
        record.line([(x,606),(x,1320)],gray,4)
    for i,(person, words) in enumerate(zip(NAMES,WORDS)):
        y=665+i*119
        record.line([(112,y+59),(2458,y+59)],gray,3)
        record.typed(159,y,f"{i+1:02d}",67)
        if named:
            record.typed(378,y,person,72,bold=True)
            record.typed(1133,y,words,59)
        else:
            # The impressions bleed through the untouched copy, but the
            # spelling cannot be read until the sworn traffic survives.
            for x,width in [(372,604),(1127,min(len(words)*34,1242))]:
                for j in range(8):
                    p = x+record.rng.randint(5,39)
                    yy = y+record.rng.randint(-19,20)
                    c = record.rng.choice(["#a3b6ac","#b6c0ba","#bac7bf","#acbebb"])
                    record.line([(p,yy),(p+width,yy+record.rng.randint(-9,9))],c,record.rng.randint(4,15))
            record.typed(379,y,"TEST",71,bold=True)
            record.typed(1133,y,"No subscriber.",59)
    for title,x in [("REPEAT",130),("TAKEN BY",1850)]:
        record.text(x,1404,title,47,"narrow",ink)
    if named:
        record.typed(394,1406,"Tomás Ríos",76,bold=True)
        record.typed(975,1409,"(spelling confirmed)",51)
        record.text(871,1575,"He said to keep both ways.",90,"ink",BLUE,"mm",angle=2)
    else:
        record.typed(398,1409,"NONE",69,bold=True)
        record.text(858,1575,"Charge to tests.  No individual slips.",83,"ink",RUST,"mm",angle=2)
    record.text(2230,1402,"J. Parr",95,"ink",BLUE,"mm",angle=5)
    record.line([(120,1480),(2448,1480)],gray,3)
    record.text(2454,1616,"FORM  4-B     /     KEEP BOTH COPIES",40,"rubber",ink,"rm")
    record.stain(2180,1635,182,strength=.66)
    folder.mount(record,(255,140),-.65)
    folder.clip(2098,138,.08)
    folder.text(280,1932,"BOARD NO. 2      /      HOLD FOR COUNTY ATTORNEY",41,"rubber","#533d2f")
    folder.text(2797,1928,"B–64",69,"narrow","#593f32","rm")
    text = ("Bellwether County • Inquest • Attachment C–2\n"
            "Bellwether Telephone Exchange • Night service • Carbon 2\n"
            "November 16, 1965 • 00:46 • Fir Bend bunkhouse • J.P.\n\n")
    if named:
        text += "Name as given • Message\n"
        text += "\n".join(f"{i+1:02d}   {name} • {words}" for i,(name,words) in enumerate(zip(NAMES,WORDS)))
        text += "\n\nRepeat   Tomás Ríos (spelling confirmed)\nIn blue ink   He said to keep both ways."
    else:
        text += ("Name as given • Message\nAll six rows are identical. Faint impressions show under the typing.\n\n"
                 "01–06   TEST • No subscriber.\nRepeat   NONE\n\nIn red pencil   Charge to tests. No individual slips.")
    text += "\nTaken by J. Parr. Keep both copies.\nBoard No. 2 • Hold for county attorney."
    return folder, text


def newspaper():
    """The clipping Mari keeps folded inside her service book."""
    paper = Copy((1000,1190),"#ded7be",1978)
    paper.text(500,85,"The Bellwether Herald",83,"serif",BLACK,"mm")
    paper.line([(35,145),(965,145)],BLACK,8)
    paper.text(52,190,"MONDAY, JULY 10, 1978",37,"bold",BLACK)
    paper.text(951,190,"SPORTS   •   7",37,"bold",BLACK,"rm")
    paper.line([(35,228),(965,228)],BLACK,3)
    paper.text(48,313,"Peaches rally",107,"serif",BLACK)
    paper.text(47,413,"in the ninth",107,"serif",BLACK)
    paper.text(53,510,"SUNDAY NIGHT   /   LEAGUE PLAY",39,"bold",BLACK)
    paper.box((53,557,955,607),BLACK)
    paper.text(68,581,"CLUB         1 2 3 4 5 6 7 8 9   R",42,"rubber",paper.stock)
    paper.typed(68,657,"DRY FALLS    2 0 1 0 0 0 2 0 0   5",42,BLACK)
    paper.line([(53,704),(955,704)],"#968e77",2)
    paper.typed(68,752,"BELLWETHER   0 0 0 0 1 1 0 0 4   6",42,BLACK)
    paper.line([(53,800),(955,800)],BLACK,4)
    paper.ring(811,750,34,43,RUST,.04)
    for i,words in enumerate(("Two down. Bases loaded. A fly ball",
                              "to right that everyone saw coming,",
                              "except the one man who needed to.",
                              "It was almost dark when it came",
                              "off the bat. The lights never came on.")):
        paper.text(51,860+58*i,words,52,"italic",BLACK,limit=900)
    return paper


def booth():
    folder = wallet("BELLWETHER COUNTY     •     STORM DUTY     /     LINE CREW", "WEST LOT     11–15–97",
                    stock="#9d9c84",seed=1550)
    ticket = Copy((1700,1710),"#ead699",1997)
    ticket.box((77,76,1623,262),"#274a49")
    # A pole and two wires, the emblem on carbon copies of line tickets.
    for offset in (0,37):
        ticket.scribble([(117,118+offset),(175,138+offset),(234,122+offset)],PAPER,7)
    ticket.line([(176,113),(176,219)],PAPER,8)
    ticket.text(265,166,"BELLWETHER  TELEPHONE",75,"narrow",PAPER)
    ticket.text(1565,173,"13–B",54,"rubber",PAPER,"rm")
    ticket.text(84,362,"FIELD TICKET",102,"narrow",DARK)
    ticket.text(1577,366,"Nº  52174",72,"rubber",RUST,"rm")
    ticket.line([(80,446),(1593,446)],GREEN,4)
    for i,(key,val) in enumerate([("DATE","SAT  15 NOV 1997"), ("SITE","WEST LOT / DISPATCH"),
                                  ("EQUIPMENT","COIN STATION"), ("LINE NO.",""), ("APPRENTICE","MARI PECK")]):
        y=511+i*110
        ticket.text(85,y,key,46,"narrow",GREEN)
        if val:
            ticket.typed(467,y,val,66,"#333d4a")
        else:
            # A washed-out field. The number must still be read at the booth
            # or requested through Lyle's dialogue.
            for _i in range(28):
                x=466+ticket.rng.randrange(207)
                yy=y+ticket.rng.randrange(-34,23)
                ticket.line([(x,yy),(x+238,yy+19)],ticket.rng.choice(["#bfaa78","#a99c71","#b1a777"]),9)
            ticket.text(1210,y,"read off glass",68,"ink",BLUE,"mm",angle=-3)
        ticket.line([(82,y+54),(1583,y+54)],"#9a956a",3)
    ticket.text(89,1071,"REPORTED FAULT",47,"narrow",GREEN)
    for i,line in enumerate(("Rings with receiver on hook.",
                             "Coin box empty. Glass fogged",
                             "on the inside.")):
        ticket.typed(86,1155+i*77,line,62,"#34394b")
    ticket.stain(860,815,194,"#4d6e57",.93)
    ticket.stain(1499,1142,103,"#33564c",1.28)
    ticket.line([(81,1400),(1583,1400)],DARK,4)
    ticket.text(86,1471,"NIGHT CONTACT",46,"narrow",GREEN)
    ticket.text(88,1572,"Lyle Fitch",89,"ink",BLUE)
    ticket.typed(1182,1558,"5036",90,DARK,True)
    ticket.ring(1291,1558,189,81,RUST,.08)
    folder.mount(ticket,(202,163),1.1)
    note = Copy((980,647),"#f4e5c4",1978)
    for y in range(90,631,93):
        note.line([(0,y),(980,y)],"#bbb6a2",2)
    note.line([(81,0),(81,642)],"#c99482",3)
    for i,line in enumerate(("Mari,","I saved the scores.","Call after supper and","I’ll read you the whole","game, even the outs.")):
        note.text(112,148+78*i,line,78,"ink",BLUE,limit=835)
    note.text(763,557,"Mom",83,"ink",BLUE,"mm",angle=6)
    folder.mount(note,(1860,1233),-3,True)
    folder.mount(newspaper(),(1828,128),-3.4,True)
    folder.clip(411,149,-.2)
    folder.text(236,1939,"DISPATCH COPY     /     KEEP WITH MAINTENANCE REPORT",41,"rubber","#383e3b")
    text = """Bellwether County • Storm duty • Line crew
Bellwether Telephone • Field ticket 52174 • November 15, 1997

West lot, Dispatch. Coin station. The line number washed off the copy. Someone wrote “read off glass.”
Apprentice   Mari Peck
Reported fault   Rings with receiver on hook. Coin box empty. Glass fogged on the inside.
Night contact   Lyle Fitch • 5036

A folded clipping from The Bellwether Herald, July 10, 1978
Peaches rally in the ninth. Dry Falls 5, Bellwether 6. The four runs scored in the final inning are circled.
“Two down. Bases loaded. A fly ball to right that everyone saw coming, except the one man who needed to. It was almost dark when it came off the bat. The lights never came on.”

A note on lined paper
Mari, I saved the scores. Call after supper and I’ll read you the whole game, even the outs.
Mom"""
    return folder,text


def growers_mark(card,x,y):
    # A two-color apple crate stencil, still used on the company stationery.
    fruit = [(-4,-51),(-40,-66),(-71,-39),(-68,16),(-43,64),(-10,72),(5,66),
             (34,73),(57,45),(74,-20),(49,-62),(12,-54),(-4,-51)]
    card.draw.polygon(spline([(x+a,y+b) for a,b in fruit]), fill=RUST)
    card.scribble([(x-3,y-40),(x-1,y-81),(x+15,y-99)],DARK,10)
    leaf = [(-5,-75),(-25,-100),(-78,-96),(-50,-72),(-5,-75)]
    card.draw.polygon(spline([(x+a,y+b) for a,b in leaf]),fill=GREEN)
    card.scribble([(x-48,y+4),(x-42,y+21),(x-32,y+42)],PAPER,7)


def sol(late=False):
    folder = wallet("STORM ROSTER     •     PACKING     /     COUNTY COPY", "NIGHT CREW     11–15–97",
                    stock="#aa8e6f",seed=6550)
    card = Copy((1200,1730),"#eee3c8",151197)
    card.box((60,65,1140,1669),None,GREEN,5)
    growers_mark(card,203,213)
    card.text(337,163,"BELLWETHER",99,"narrow",GREEN)
    card.text(341,263,"APPLE  PACKING",75,"narrow",GREEN)
    card.box((59,344,1140,448),GREEN)
    card.text(96,397,"EMPLOYEE TIME RECORD",57,"narrow",PAPER)
    card.text(1090,395,"037",57,"rubber",PAPER,"rm")
    card.text(95,513,"EMPLOYEE",43,"narrow",GREEN)
    card.typed(94,605,"LEVIN, SOL",84,DARK,True)
    card.text(95,710,"WEEK ENDING",43,"narrow",GREEN)
    card.typed(558,713,"11/16/97",61,DARK)
    for x in (332,734):
        card.line([(x,782),(x,1498)],GREEN,3)
    for i,day in enumerate(["DAY","MON","TUE","WED","THU","FRI","SAT","SUN"]):
        y = 826 + i*89
        card.line([(60,y-45),(1140,y-45)],GREEN,3)
        card.text(101,y,day,50,"narrow",GREEN)
    card.text(530,827,"IN",48,"narrow",GREEN,"mm")
    card.text(932,827,"OUT",48,"narrow",GREEN,"mm")
    for i,(arrive,leave) in enumerate([("18.04","02.10"),("18.00","02.13"),("–","–"),
                                        ("17.58","02.05"),("17.59","04.20"),("17.48","")]):
        for x,run in [(432,arrive),(830,leave)]:
            card.typed(x+card.rng.randint(-23,24),917+89*i,run,58,PURPLE,True,card.rng.uniform(-.045,.045))
    card.line([(60,1494),(1140,1494)],GREEN,4)
    card.text(102,1583,"FOREMAN",47,"narrow",GREEN)
    card.text(822,1583,"Ira Cole",90,"ink",BLUE,"mm",angle=5)
    card.stain(96,1477,175,strength=.95)
    folder.mount(card,(211,152),1.6)
    form = Copy((1398,1155),"#dad6bd",3)
    form.text(76,104,"HIGH WATER",102,"narrow",DARK)
    form.stamp(1020,113,"CREW  B",71,-4,RUST)
    form.text(81,228,"EMERGENCY ROLL     /     NIGHT",58,"rubber",DARK)
    form.line([(81,308),(1322,308)],GREEN,6)
    form.text(87,389,"REPORT TO",47,"narrow",GREEN)
    form.typed(474,388,"I. COLE  6550",66,DARK)
    for i,title in enumerate(("LOWER APRON","UPPER OFFICE")):
        y = 534+i*129
        form.box((98,y-34,170,y+38),None,GREEN,5)
        form.text(227,y,title,74,"narrow",BLACK)
        if late==bool(i):
            form.scribble([(80,y-34),(119,y+7),(177,y+41)],RUST,10)
            form.scribble([(91,y+35),(127,y-1),(170,y-49)],RUST,9)
            form.text(1116,y,"S. Levin",72,"ink",BLUE,"mm",angle=4)
    form.line([(81,773),(1322,773)],GREEN,5)
    hand = (("Stay up here by the phone.","She says the baby’s all right.") if late else
            ("Car seal broken again.","Take a light down with you."))
    for i,line in enumerate(hand):
        form.text(96,882+i*112,line,88,"ink",BLUE,limit=1213)
    folder.mount(form,(1453,169),-2.2)
    # The duplicate of the emergency contact slip. The original is in Sol's shoe.
    note = Copy((1260,576),"#edd291",97)
    note.text(66,91,"IF YOU CAN’T REACH ME",60,"narrow",RUST)
    note.line([(65,150),(1170,150)],RUST,3)
    note.text(71,266,"Bea, my sister",94,"ink",BLUE)
    note.typed(855,261,"4419",99,DARK,True)
    note.text(71,407,"East Ridge, till morning.",86,"ink",BLUE)
    note.text(1179,500,"CALL SLIP   /   DUPLICATE",35,"rubber","#735330","rm")
    folder.mount(note,(1550,1285),3.7,True)
    folder.text(221,1946,"PERSONNEL     /     COPY FOR STORM DESK",41,"rubber","#3a342c")
    assignment = ("Upper office. Stay up here by the phone. She says the baby’s all right." if late else
                  "Lower apron. Car seal broken again. Take a light down with you.")
    text = ("Bellwether Apple Packing • Personnel • Storm desk copy\n"
            "Employee time record 037 • Sol Levin • Week ending November 16, 1997\n"
            "Monday   18:04 to 02:10. Tuesday   18:00 to 02:13. Wednesday off.\n"
            "Thursday   17:58 to 02:05. Friday   17:59 to 04:20.\n"
            "Saturday   In at 17:48. Clock-out box empty. Sunday blank.\nForeman   Ira Cole\n\n"
            "High water • Crew B • Night roll\nReport to I. Cole • 6550\n"
            f"Marked in red   {assignment}\n\n"
            "Duplicate call slip\nIf you can’t reach me\nBea, my sister • 4419\nEast Ridge, till morning.")
    return folder,text


PAGES = {
    "carbon": lambda: carbon(False), "carbon_named": lambda: carbon(True),
    "booth": booth, "sol": lambda: sol(False), "sol_late": lambda: sol(True)
}


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("pages",nargs="*")
    parser.add_argument("--proof",action="store_true")
    parser.add_argument("--out",type=Path,default=OUT)
    args = parser.parse_args()
    destination = PROOFS if args.proof else args.out
    destination.mkdir(exist_ok=True,parents=True)
    import printshop
    printshop.OUT = destination
    path = destination/"transcripts.json"
    text = json.loads(path.read_text()) if path.exists() else {}
    text.update(PHOTOS)
    for key in args.pages or PAGES:
        if key not in PAGES:
            parser.error(f"Unknown form {key}")
        sheet,text[key] = PAGES[key]()
        folds = [("y",1044)] if key.startswith("carbon") else []
        if args.proof:
            sheet.img.resize((938,625),Image.Resampling.LANCZOS).save(destination/(key+".png"))
        else:
            sheet.finish(key,folds,1.29)
        print("Drew",key,flush=True)
    if not args.proof:
        path.write_text(json.dumps(text,ensure_ascii=False,indent=2)+"\n")


if __name__=="__main__":
    main()
