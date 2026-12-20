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


def journal():
    """Sewn register lying open, with all movable writing left to Godot."""
    w, h = 2100, 1174
    mid = w // 2
    book = Copy((w,h),"#292a21",seed=2353)
    # Semi-gloss bottle-green buckram and a gilt rim worn through at the corners.
    for n,col in enumerate(("#29372e","#63705a","#394235","#56614f","#30382d")):
        m = 2*n
        book.draw.rounded_rectangle((m,m,w-m,h-m),radius=20-m,fill=col)
    for _ in range(1400):
        x,y = book.rng.randint(0,w-1),book.rng.randint(0,h-1)
        if book.rng.random()<.5:
            y=book.rng.choice((book.rng.randint(0,15),h-book.rng.randint(0,15)))
        else:
            x=book.rng.choice((book.rng.randint(0,17),w-book.rng.randint(0,17)))
        length = book.rng.randint(1,9)
        book.line([(x,y),(x+length,y+length)],book.rng.choice(("#293521","#59634c","#3c493c")),1)
    # Stock at each leaf edge. Short strips of ragged yellowed paper remain visible.
    for side in (-1,1):
        def point(u,y):
            curve = np.exp(-u/85.)
            return int(mid+u*side),round(y+(18-14*y/h)*curve + 1.4*np.sin(u/153))
        for layer,col in enumerate(("#302715","#a28d68","#dbbf8a","#877351","#e7d4a4","#bdaa80","#8c7b5c","#d5c69c","#a18c6a","#eee2c1")):
            near = 8+layer*2
            far = mid-near
            top,bottom = 23-layer,h-near
            d=book.rng.randint(4,10)
            outline=[point(u,top) for u in range(0,far-18,11)]
            outline.extend((point(far-d,top),point(far-2,top+3),point(far,top+9)))
            outline.extend(point(far+3*np.sin(y/132.),y) for y in range(top+22,bottom-22,17))
            outline.extend((point(far-2,bottom-9), point(far-d,bottom-1)))
            outline.extend(point(u,bottom) for u in range(far-18,0,-12))
            outline.append(point(0,bottom))
            book.draw.polygon(outline,col)
        # Bleached blue-grey ledger rules. Bend only near the sewn spine.
        for row in range(19):
            y = 142 + 55*row
            path = [point(u,y) for u in range(15,1016,7)]
            book.line(path,"#879d99" if row==0 else "#b3bfaf",3)
            if row==0:
                book.line([point(u,y+6) for u in range(15,1016,7)],"#b1b7a0",1)
        for x in (mid+side*982,mid+side*975):
            book.line([(x,20),(x,1146)],"#bc7d67" if x in (68,2032) else "#d3ac8a",2)
    # Cloth rub and a dark trough between the leaves with curved highlights.
    a = np.asarray(book.img,dtype=np.float32)
    y,x = np.ogrid[:h,:w]
    d = abs(x - mid + 1.15*np.sin(y/68))
    relief = -24*np.exp(-d/73.) -70*np.exp(-d/12.) -45*np.exp(-d/2.7)
    relief += 8*np.exp(-((d-79.)/37.)**2) - 7*np.exp(-((d-118.)/39.)**2)
    relief += 17*np.exp(-((d-45.)/22.)**2) + 4*np.exp(-((d-127.)/87.)**2)
    relief += 5*np.exp(-((d-969)/16.)**2) - 13*np.exp(-((d-1019)/5.)**2)
    relief += (2*np.cos(x/42.+y/245)+np.sin(x/19.+y/102.)) * np.clip((d-766)/160.,0.,1.)
    # Yellowing follows the exposed edge. Butter marks, shallow ripples and
    # creases fade away completely before reaching the large-print columns.
    lip = np.minimum(np.minimum(x,w-1-x),np.minimum(y,h-1-y))
    gutter = np.exp(-np.maximum(0,lip-16)*.039)
    waves = .79+.17*np.sin(.024*x+.027*y)+.13*np.cos(.08*x-.045*y)
    relief -= 28*gutter*waves
    relief += 9*np.exp(-((lip-34.)/9.)**2)
    relief -= 12*np.exp(-np.hypot(x-61,y-1096)/77.)
    relief -= 10*np.exp(-np.hypot(x-2030,y-1025)/95.)
    a += relief[:,:,None]*np.array([.90,1.,1.18])
    book.img=Image.fromarray(np.clip(a,0,255).astype(np.uint8))
    book.draw=ImageDraw.Draw(book.img)
    # Nine paired needle holes and short lengths of waxed linen thread.
    for y in range(79,1112,126):
        d=book.rng.uniform(-1.5,1.5)
        for z in (y,y+68):
            book.draw.ellipse((mid-7,z-4,mid+7,z+4),"#54412c")
        path=spline([(mid-2,y),(mid+d,y+12),(mid+1,y+47),(mid+1,y+68)])
        for shift,width,shade in [(2,6,"#6f5c3d"),(0,4,"#e1d2a1"),(-1,1,"#fff1c6")]:
            book.line([(u+shift,v) for u,v in path],shade,width)
        for t in range(6,65,8):
            book.line([(mid-2,y+t),(mid+2,y+t+2)],"#94815c",1)
    # The lower right corner is dog-eared, outside the log and button rectangles.
    # A curved paper edge, sharp and bright where it creases and casting a
    # wide shadow near the free corner. The bottom line meets the fold.
    shadow=Image.new("L",(w,h))
    ImageDraw.Draw(shadow).polygon([(1948,1146),(2057,1037),(1955,1044)],104)
    book.img.paste((62,45,23),(0,0,w,h),shadow.filter(ImageFilter.GaussianBlur(9)))
    dog=[(1959,1148),(2072,1039),(2071,1148)]
    book.draw.polygon(dog,"#ae9167")
    pen(book,1977,1143,2067,"#d9c798",3)
    for k in range(118):
        r=k/117.
        x1=round(1965.-6.*r-2.5*np.sin(r*np.pi))
        y1=round(1051.+97.*r)
        x2=round(1965.+107.*r)
        y2=round(1051.-12.*r)
        tint=int(8*np.sin(r*5.)-16*np.exp(-((r-.9)/.15)**2))
        book.line([(x1,y1),(x2,y2)],(239+tint,225+tint,187+tint),2)
    book.line([(1959,1148),(1962,1072),(1965,1051),(2072,1039)],"#fef0c5",2)
    book.line([(1960,1146),(2071,1039)],"#c8af81",3)
    book.line([(1968,1141),(2065,1048)],"#fdf2c9",2)
    book.stain(50,1060,163,strength=.34)
    book.stain(1957,19,69,strength=.16)
    # Graphite scuffs at old clamp marks near the head of the book.
    for k in [440,456,1630,1645,1668]:
        for _ in range(25):
            u = k+book.rng.randint(-4,5)
            v = book.rng.randint(18,49)
            book.line([(u,v),(u+1,v+book.rng.randint(2,9))],book.rng.choice(("#cdbe9f","#dbcfb4","#d2c6a8")),1)
    return book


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
           "coat_ticket":receipt,"coat_stub":stub,"ticket":hanging,"journal":journal}
    transcripts={}
    for name in args.pages or pages:
        if name not in pages:
            ap.error(f"Unknown print {name}")
        item=pages[name]()
        if isinstance(item,tuple):
            item,transcripts[name]=item
        if args.proof:
            h=587 if name=="journal" else min(item.h,625)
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
