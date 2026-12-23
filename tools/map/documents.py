"""County dispatch extension card and the surviving carbon of the flood inquest."""
import sys
from printshop import Sheet, RED, BLACK, DARK, GREEN, BLUE, LEAD

def directory(town=False):
    """The page of the green book. The new night has no breaker to look for, so its
    page comes without the note about it. The rest is the same sheet, dot for dot."""
    s = Sheet(paper="#ffffff",seed=97)
    label,box,line,circle = s.label,s.box,s.line,s.circle
    line([(186,85),(186,1915)],DARK,4)
    s.seal(368,235,120)
    label(551,161,"BELLWETHER COUNTY",113,"narrow",DARK,"lm")
    label(553,284,"EMERGENCY COMMUNICATIONS     /     NIGHT DESK",55,"bold",DARK,"lm")
    s.stamp(2457,195,"INTERNAL USE",82,-3,BLACK,"narrow")
    label(2725,339,"ISSUED   11 / 01 / 97",40,"struck",BLACK,"rm")
    line([(275,391),(2860,391)],DARK,10)
    line([(275,413),(2860,413)],DARK,3)
    # Read the cab telephone number in its own column, well clear of the map code.
    headers = [
        (494,"01     LOCAL LINES","BEIGE PHONE    /    DIAL FOUR DIGITS"),
        (1073,"02     RADIO","VHF    /    MHz")
    ]
    for y,title,note in headers:
        box((275,y-53,2860,y+53),GREEN)
        label(317,y-3,title,70,"narrow","#ffffff","lm")
        label(2815,y,note,48,"bold","#ffffff","rm")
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
                box((275,y-64,2860,y+64),"#dedede")
            line([(275,y+65),(2860,y+65)],"#7d806b",3)
            label(320,y,grid,52,"struck",GREEN,"lm")
            label(493,y-2,title,74,"narrow",BLACK,"lm")
            label(1219,y,who,61,"typed",BLACK,"lm")
            label(1843,y,site,53,"reg",BLACK,"lm")
            label(2763,y,num,92,"struck",DARK,"rm")
        for x in [446,1166,1790,2400]:
            line([(x,y0-73),(x,y0+340)],"#7d806b",3)
    # Outdated lines are marked as such. The crossed-out extension still answers.
    line([(275,1650),(2860,1650)],DARK,4)
    label(301,1605,"RETIRED    /    D3    Old Telephone Exchange",47,"struck",BLACK,"lm")
    label(2708,1606,"EXT. 0009      VHF 150.9",52,"struck",BLACK,"rm")
    label(2845,1932,"BCES    14–C      •      1 OF 1",33,"struck",BLACK,"rm")
    # Copied for tonight on white three-hole stock. The binder of the original had
    # two other holes. What Kit wrote on it is ink.
    s.photocopy("#f3f0e6",skew=-.46,shift=(5,-4),ghosts=[(66,618,36),(63,1382,36)],streaks=[(.713,.34)])
    s.holes = [(94,y,41) for y in (275,1000,1725)]
    s.loop(*s.at(2656,897),150,56,BLUE,.06,"ball",6.5)
    label(*s.at(2915,888),"beds?",50,"kit",BLUE,angle=8)
    s.drag([s.at(*spot) for spot in [(290,1622),(1085,1605),(1730,1592),(2390,1610),(2766,1596)]],RED,width=11)
    if not town:
        label(1466,1716,"Dispatch, the tower and the old exchange are on one breaker.",80,"kit",BLUE,angle=1)
        label(1425,1824,"Battery keeps local radio up. Valley calls roll over.    — Kit",80,"kit",BLUE,angle=1)
    s.finish("directory_town" if town else "directory",[("y",1025)],.88,"--proof" in sys.argv)

def archive():
    stock = "#eedab7"
    s = Sheet(paper=stock,seed=65)
    label,box,line,circle = s.label,s.box,s.line,s.circle
    ink = "#1e1c24"
    purple = "#241c3a"
    # Faint worn tractor feed, carbon copy type and horizontal ruled ledger.
    for x in [57,2943]:
        line([(x+(-48 if x>1500 else 48),23),(x+(-48 if x>1500 else 48),1977)],"#b4a286",2)
        s.holes += [(x,y,18) for y in range(54,1980,89)]
    label(219,142,"BELLWETHER   •   TELEPHONE EXCHANGE",84,"serif",ink,"lm")
    label(223,248,"RELIEF REGISTER   /   BOARD NO. 2",59,"struck",ink,"lm")
    label(2730,253,"16 NOV 1965",67,"struck",purple,"rm")
    s.stamp(2360,133,"FILE COPY",73,4,RED,"narrow")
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
            label(x,y,t,64,"typed",purple,"lm")
    s.loop(416,675,164,54,RED,-.03)
    s.loop(416,935,164,57,RED,.05)
    s.drag([(353,737),(244,784),(247,844),(348,884)],RED)
    s.drag([(321,862),(349,888),(355,855)],RED)
    s.drag([(1030,672),(1562,681),(2061,668),(2652,687)],RED,width=13)
    label(2040,1350,"Cross out the second name before filing.",78,"orders",RED,angle=2)
    s.stamp(751,1441,"WITHHELD",77,-6,RED,"narrow")
    line([(224,1545),(2781,1545)],ink,4)
    label(273,1620,"TEST PAIR    0009    /    150.9 MHz",61,"struck",ink,"lm")
    # In the pencil that lay on the board.
    label(1462,1740,"If two of us report for duty, bolt the door.",100,"rowe",LEAD,angle=1,room=1560)
    label(1578,1862,"Ask for the first entry.     — R. Rowe",100,"rowe",LEAD,angle=1,room=1270)
    label(2760,1932,"FORM 11-B    03/62",34,"struck",ink,"rm")
    s.finish("archive",[("x",1474),("y",1510),("y",515)],1.36,"--proof" in sys.argv)

if __name__ == "__main__":
    directory()
    directory(town=True)
    archive()
