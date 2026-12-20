"""County dispatch extension card and the surviving carbon of the flood inquest."""
import sys
from printshop import Sheet, PAPER, RED, BLACK, DARK, GREEN, BLUE, font
from PIL import Image, ImageDraw

def directory():
    s = Sheet(seed=97)
    label,box,line,circle = s.label,s.box,s.line,s.circle
    # Photocopied on three-hole stock with a punched edge on the left.
    for y in [275,1000,1725]:
        circle(94,y,43,"#c0ae8d")
        circle(91,y-6,40,"#322f29")
        circle(93,y-9,37,"#151917")
    line([(186,85),(186,1915)],"#b48f75",4)
    s.seal(368,235,120)
    label(551,161,"BELLWETHER COUNTY",113,"narrow",DARK,"lm")
    label(553,284,"EMERGENCY COMMUNICATIONS     /     NIGHT DESK",55,"bold",DARK,"lm")
    s.stamp(2457,195,"INTERNAL USE",82,-3)
    label(2725,339,"ISSUED   11 / 01 / 97",40,"rubber",BLACK,"rm")
    line([(275,391),(2860,391)],DARK,10)
    line([(275,413),(2860,413)],DARK,3)
    # Read the cab telephone number in its own column, well clear of the map code.
    headers = [
        (494,"01     LOCAL LINES","BEIGE PHONE    /    DIAL FOUR DIGITS"),
        (1073,"02     RADIO","VHF    /    MHz")
    ]
    for y,title,note in headers:
        box((275,y-53,2860,y+53),GREEN)
        label(317,y-3,title,70,"narrow",PAPER,"lm")
        label(2815,y,note,48,"rubber",PAPER,"rm")
    phones = [
        ("B2","School Bus 7","Cal Mercer","cab","2174"),
        ("B3","Medic 3","Lenora Pike","County Hospital","3103"),
        ("F2","Pine Rest Motel","Ora Bell","front desk","6211"),
    ]
    radio = [
        ("B3","Sheriff","Vega","county patrol","155.7"),
        ("D2","Fire 2","Tess","double siren","154.3"),
        ("G1","Weather","Valley tower","flood bulletin","162.4"),
    ]
    for rows, y0 in [(phones,624),(radio,1203)]:
        for i,(grid,title,who,site,num) in enumerate(rows):
            y = y0+i*137
            if i%2 == 0:
                box((275,y-64,2860,y+64),"#e6dec0")
            line([(275,y+65),(2860,y+65)],"#7d806b",3)
            label(320,y,grid,52,"rubber",GREEN,"lm")
            label(493,y-2,title,74,"narrow",BLACK,"lm")
            label(1219,y,who,61,"type",BLACK,"lm")
            label(1843,y,site,53,"reg",BLACK,"lm")
            label(2763,y,num,92,"rubber",DARK,"rm")
        for x in [446,1166,1790,2400]:
            line([(x,y0-73),(x,y0+340)],"#7d806b",3)
    s.ring(2663,899,166,58,BLUE,.08)
    label(2862,906,"beds?",42,"ink",BLUE,angle=8)
    # Outdated lines are marked as such. The crossed-out extension still answers.
    line([(275,1650),(2860,1650)],DARK,4)
    label(301,1605,"RETIRED    /    D3    Old Telephone Exchange",47,"rubber",BLACK,"lm")
    label(2708,1606,"EXT. 0009      VHF 150.9",52,"rubber",BLACK,"rm")
    s.scribble([(297,1620),(1085,1605),(1730,1592),(2390,1610),(2752,1599)],RED,5)
    label(1466,1720,"Dispatch, the tower and the old exchange are on one breaker.",76,"ink",BLUE,angle=1)
    label(1425,1828,"Battery keeps local radio up. Valley calls roll over.    — Kit",76,"ink",BLUE,angle=1)
    label(2845,1932,"BCES    14–C      •      1 OF 1",31,"rubber",GREEN,"rm")
    s.finish("directory",[("y",1025)],.88,"--proof" in sys.argv)

def archive():
    stock = "#e9d5b1"
    s = Sheet(paper=stock,seed=65)
    label,box,line,circle = s.label,s.box,s.line,s.circle
    ink = "#34313c"
    purple = "#554870"
    # Faint worn tractor feed, carbon copy type and horizontal ruled ledger.
    for x in [57,2943]:
        line([(x+(-48 if x>1500 else 48),23),(x+(-48 if x>1500 else 48),1977)],"#b4a286",2)
        for y in range(54,1980,89):
            circle(x,y,20,"#d0b992")
            circle(x,y-4,18,"#3a3632")
            circle(x,y-7,15,"#211e1d")
    label(219,142,"BELLWETHER   •   TELEPHONE EXCHANGE",84,"serif",ink,"lm")
    label(223,248,"RELIEF REGISTER   /   BOARD NO. 2",59,"rubber",ink,"lm")
    label(2730,253,"16 NOV 1965",67,"rubber",purple,"rm")
    s.stamp(2360,133,"FILE COPY",73,4,RED)
    line([(220,335),(2780,335)],ink,7)
    line([(220,348),(2780,348)],ink,3)
    for x,t in [(263,"TIME"),(663,"OPR."),(1052,"RECORD OF INTERRUPTION")]:
        label(x,413,t,55,"narrow",ink,"lm")
    for y in range(478,1300,131):
        line([(220,y),(2780,y)],"#a69276",4)
    for x in (220,614,1002,2780):
        line([(x,348),(x,1264)],"#a69276",4)
    entries = [
        ("00.37","J.P.","Water over bottom step. Mains out."),
        ("00.51","J.P.","R. ROWE presumed dead in board fire."),
        ("00.55","J.P.","East pair burned through. No dial."),
        ("01.00","R.R.","Took relief. Why is my coat wet?"),
        ("01.01","R.R.","A woman outside wants my chair."),
        ("01.03","R.R.","She has the same key."),
    ]
    for i,record in enumerate(entries):
        y = 543+i*131
        for x,t in zip((263,663,1052),record):
            label(x,y,t,64,"type",purple,"lm")
    s.ring(416,675,164,54,RED,-.03)
    s.ring(416,935,164,57,RED,.05)
    s.scribble([(353,737),(244,784),(247,844),(348,884)],RED,6)
    s.scribble([(321,864),(347,890),(353,859)],RED,6)
    s.scribble([(1044,674),(1562,679),(2061,670),(2631,685)],RED,5)
    label(2040,1350,"Cross out the second name before filing.",72,"ink",RED,angle=2)
    s.stamp(751,1441,"WITHHELD",77,-6,RED)
    line([(224,1545),(2781,1545)],ink,4)
    label(273,1620,"TEST PAIR    0009    /    150.9 MHz",61,"rubber",ink,"lm")
    label(1462,1748,"If two of us report for duty, bolt the door.",94,"ink",BLUE,angle=1)
    label(1578,1863,"Ask for the first entry.     — R. Rowe",89,"ink",BLUE,angle=1)
    label(2760,1932,"FORM 11-B    03/62",34,"rubber",ink,"rm")
    s.finish("archive",[("x",1474),("y",1510),("y",515)],1.36,"--proof" in sys.argv)

if __name__ == "__main__":
    directory()
    archive()
