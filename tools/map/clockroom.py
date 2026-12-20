"""Print the relief timecard, repair claim checks and open duty book in paper coordinates."""
from argparse import ArgumentParser
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from binder import PROOFS
from evidence import Copy
import printshop
from printshop import OUT, font, spline

MILK = "#efe1b9"
PINE = "#214e42"
RULE = "#526d54"
OXIDE = "#973827"
RIBBON = "#382449"
TICKET = "#ead3a7"
CLERK = "#193956"


def pen(s, x1, y, x2, color=RULE, width=3):
    s.line([(x1, y), (x2, y)], color, width)


def clock(s, x, y, minute):
    """Independent print wheels date the punch. The same worn letters strike both rows."""
    box = Image.new("L", (690, 236))
    d = ImageDraw.Draw(box)
    for size, text, base in [(53,"SAT  NOV 15 1997",44),(126, f"11:{minute} PM",150)]:
        face = "rubber"
        f = font(face, size)
        start = (box.width - f.getlength(text)) / 2
        for i, c in enumerate(text):
            d.text((start + i*f.getlength("M"), base + (i*7+3)%5-2), c,
                   font=f, fill=237-int(i*(i+3))%8, anchor="lm")
    # Bleed below a fresh ribbon and dark skips at the same positions on the rolls.
    mask = np.asarray(box, dtype=np.float32)
    noise = np.random.default_rng(1147)
    grain = noise.uniform(.88, 1.11, mask.shape)
    grain[noise.random(mask.shape)<.042] *= .57
    grain[[48,85,159,160,192,197],:] *= .66
    ink = Image.fromarray(np.clip(mask*grain, 0, 255).astype(np.uint8)).rotate(
        .62, Image.Resampling.BICUBIC)
    rect = (x-box.width//2, y-box.height//2, x+box.width//2, y+box.height//2)
    for shift, alpha in [(3, .26),(0, 1.)]:
        layer = ink.filter(ImageFilter.GaussianBlur(1)).point(lambda v: v*alpha) if shift else ink
        s.img.paste(RIBBON, tuple(p+shift for p in rect), layer)


def card(late=False):
    s = Copy((1600,2400), MILK, seed=1147)
    s.stain(1490,1980,198,strength=.64)
    s.stain(60,175,62,strength=.48)
    s.seal(186,166,96,PINE)
    s.text(318,124,"BELLWETHER COUNTY",85,"narrow",PINE,limit=920)
    s.text(320,213,"DISPATCH   /   NIGHT OFFICE",47,"rubber",PINE)
    s.text(1490,103,"PAYROLL",51,"narrow",PINE,"rm")
    s.text(1490,191,"A  73",72,"rubber",OXIDE,"rm")
    pen(s,94,292,1507,PINE,7)
    pen(s,94,303,1507,PINE,2)
    s.text(98,398,"TIME CARD",135,"narrow",PINE,limit=614)
    s.text(1490,374,"SATURDAY",47,"bold",PINE,"rm")
    s.text(1490,441,"NOVEMBER 15, 1997",59,"bold",PINE,"rm")
    pen(s,94,499,1507,RULE,4)
    s.text(102,574,"ASSIGNMENT",45,"narrow",PINE)
    s.typed(445,576,"NIGHT DISPATCHER",95,ink="#302e2c",bold=True)
    pen(s,94,654,1507,PINE,6)
    # Seven-inch cards have room for repeated arrivals on split shifts.
    s.box((95,671,1505,1944),None,PINE,6)
    s.box((95,671,1505,855),PINE)
    for x, key, detail in [(447,"IN","ON DUTY"),(1153,"OUT","OFF DUTY")]:
        s.label(x,734,key,100,"narrow",MILK)
        s.label(x,815,detail,43,"bold",MILK)
    s.line([(800,682),(800,843)],MILK,4)
    s.line([(800,854),(800,1942)],PINE,6)
    for y in [1127,1399,1671]:
        pen(s,95,y,1505,PINE,4)
        s.box((58,y-3,87,y+3),RULE)
        s.box((1513,y-3,1542,y+3),RULE)
    # Sharp, slightly offset alignment pips for the timeclock guide.
    for y in range(903,1940,272):
        for x in [42,1540]:
            s.box((x,y,x+18,y+71),PINE)
    s.text(98,2012,"TOTAL HOURS",47,"narrow",PINE)
    pen(s,389,2032,757,PINE,3)
    s.text(828,2012,"INITIALS",47,"narrow",PINE)
    pen(s,1042,2032,1504,PINE,3)
    pen(s,94,2103,1507,PINE,6)
    s.label(800,2182,"USE ONE CARD PER SHIFT",58,"bold",OXIDE)
    s.label(800,2306,"I N S E R T   T H I S   E N D   F I R S T",38,"rubber",PINE)
    for x in (113,174,235,1365,1426,1487):
        s.draw.polygon([(x-19,2307),(x+19,2307),(x,2335)],PINE)
        s.box((x-8,2270,x+8,2310),PINE)
    clock(s,448,991,"47")
    if late:
        clock(s,448,1263,"56")
    text = ("Bellwether County • Dispatch / Night office\nPayroll time card A 73\n"
            "Saturday, November 15, 1997\nAssignment   Night dispatcher\n\n"
            "IN • On duty\nSAT NOV 15 1997   11:47 PM\n")
    if late:
        text += "SAT NOV 15 1997   11:56 PM\n"
    text += ("\nOUT • Off duty\nNo punches.\n\n"
             "Total hours and initials blank.\nUse one card per shift. Insert this end first.")
    return s, text


def receipt():
    s = Copy((1100,640),TICKET,seed=582)
    s.stain(1074,546,103,strength=.62)
    s.label(269,72,"Glover’s",81,"italic",PINE)
    s.label(269,130,"UNIFORM REPAIR",31,"bold",PINE)
    s.label(649,94,"SAT 15 NOV 1997",37,"rubber",CLERK)
    s.label(852,104,"No.",30,"serif",OXIDE)
    s.label(942,99,"582",68,"rubber",OXIDE)
    pen(s,86,162,1014,PINE,3)
    pen(s,86,169,1014,PINE,2)
    s.label(550,212,"DESK COPY  •  KEEP IN DRAWER",48,"narrow",PINE)
    pen(s,86,250,1014,PINE)
    s.label(320,291,"Bellwether County",40,"bold",PINE)
    s.label(621,288,"Kit",58,"ink",CLERK,angle=2)
    s.label(850,288,"Amber slicker",47,"ink",CLERK,angle=-1)
    pen(s,87,323,1014,RULE,2)
    s.label(550,368,"One brass snap / Reflective tape",56,"ink",CLERK,angle=.65)
    pen(s,86,414,1014,PINE)
    return s


def stub():
    s = Copy((1100,210),TICKET,seed=1543)
    s.label(219,85,"582",77,"rubber",OXIDE)
    s.label(219,156,"LEAVE ON GARMENT",29,"narrow",PINE)
    s.line([(372,33),(372,181)],PINE,3)
    s.label(704,68,"Punch your half any way you like.",46,"ink",CLERK,angle=.5)
    s.label(715,143,"Mine goes on the coat. — Kit",49,"ink",CLERK,angle=.5)
    return s


def hanging():
    s = Copy((1200,1800),TICKET,seed=582)
    s.stain(58,1406,170,strength=.8)
    # Top quarter remains threaded onto the peg when the ticket tears away.
    # The eyelet is centred exactly at (0.5, 0.065) in the UV layout.
    for dy,r,col in [(5,89,"#8f6b3c"), (0,87,"#a98555"), (0,75,"#b99567"),
                     (3,58,"#4c391c"),(0,55,"#90673b"),(-1,48,"#dbc281"),
                     (0,40,"#775d36"),(0,35,"#211c14")]:
        s.circle(600,117+dy,r,col)
    s.label(260,120,"CLAIM",70,"narrow",PINE)
    s.label(940,120,"CHECK",70,"narrow",PINE)
    s.img.paste(stub().img,(50,206))
    for x in range(12,1201,32):
        s.box((x,447,x+19,455),"#f5e1b5")
        s.box((x,446,x+19,451),"#714727")
    s.label(600,600,"Glover’s",208,"italic",PINE)
    s.label(600,758,"UNIFORM REPAIR",72,"bold",PINE)
    pen(s,72,846,1128,PINE,6)
    s.label(600,907,"DESK COPY  •  KEEP IN DRAWER",63,"narrow",PINE)
    pen(s,72,971,1128,PINE,6)
    s.label(353,1065,"No. 582",88,"rubber",OXIDE)
    s.label(847,1066,"SAT 15 NOV 1997",53,"rubber",CLERK)
    pen(s,72,1158,1128,RULE)
    s.label(472,1242,"Bellwether County",73,"bold",PINE)
    s.label(965,1237,"Kit",101,"ink",CLERK,angle=-3)
    pen(s,72,1327,1128,RULE)
    s.label(599,1407,"Amber slicker",97,"ink",CLERK,angle=1.3)
    pen(s,72,1496,1128,RULE)
    s.label(598,1577,"One brass snap / Reflective tape",73,"ink",CLERK,angle=1.3)
    pen(s,72,1664,1128,PINE,5)
    return s


def main():
    ap=ArgumentParser(description=__doc__)
    ap.add_argument("pages",nargs="*")
    ap.add_argument("--proof",action="store_true")
    ap.add_argument("--out",type=Path,default=OUT)
    args=ap.parse_args()
    destination=PROOFS if args.proof else args.out
    destination.mkdir(exist_ok=True,parents=True)
    printshop.OUT=destination
    pages={"timecard":lambda:card(False),"timecard_late":lambda:card(True),
           "coat_ticket":receipt,"coat_stub":stub,"ticket":hanging}
    transcripts={}
    for name in args.pages or pages:
        if name not in pages:
            ap.error(f"Unknown print {name}")
        item=pages[name]()
        if isinstance(item,tuple):
            item,transcripts[name]=item
        if args.proof:
            h=min(item.h,625)
            item.img.resize((round(h*item.w/item.h),h),Image.Resampling.LANCZOS).save(destination/f"{name}.png")
        else:
            item.finish(name,wear=1.16 if name.startswith("timecard") else .92)
        print("Printed",name,flush=True)
    if transcripts and not args.proof:
        path=destination/"transcripts.json"
        full=json.loads(path.read_text()) if path.exists() else {}
        full.update(transcripts)
        path.write_text(json.dumps(full,ensure_ascii=False,indent=2)+"\n")


if __name__=="__main__":
    main()
