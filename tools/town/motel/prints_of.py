"""The papers of room six: python tools/town/motel/prints_of.py"""
import sys
from math import sin, cos, pi
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2]/"kit"))
from prints import *

sheet = Prints("motel", density=2000)


@sheet.page("rules", .203, .279)
def rules(c):
    c.paper("d9cfb2", .35)
    c.box(6, 6, 197, 273, line="2f4a36", mm=.8)
    c.text(101, 24, "PINE REST MOTOR COURT", 8.5, BOLD, "2f4a36", anchor="mm")
    c.text(101, 36, "On the river road, Bellwether, Wash.", 3.6, SANS, "2f4a36", anchor="mm")
    c.line(22, 43, 181, 43, .5, "2f4a36")
    c.text(101, 56, "HOUSE RULES", 7, BOLD, anchor="mm")
    lines = ["Check out by 11 A.M.", "Quiet after 10 P.M. The walls are pine.", "Muddy boots stay on the porch.", "No cooking in the rooms.",
             "Heater: turn the knob to PILOT, never OFF.", "Ice is free. The machine sticks. Hit it low.", "Lock your door. Use the chain.", "In high water stay upstairs and wait",
             "for the bell. Do not cross the pipe", "in the dark."]
    y = 74
    for i, line in enumerate(lines):
        if i not in (8, 9): c.text(18, y, f"{i+1}.", 4.2, TYPE)
        c.text(30, y, line, 4.2, TYPE); y += 14.5 if i < 7 else 9
    c.text(101, 238, "O. BELL, Prop.", 4.6, SANS, "2f4a36", anchor="mm")
    c.text(101, 252, "Office: dial 0", 5.5, BOLD, "2f4a36", anchor="mm")
    c.damp(178, 250, 42, strength=.4); c.age(.8)


@sheet.page("pad", .102, .152)
def pad(c):
    c.paper("ded7c0", .1)
    c.text(51, 11, "PINE REST MOTOR COURT", 4.4, BOLD, "2f4a36", anchor="mm")
    c.text(51, 18, "Bellwether, Washington", 2.4, SANS, "2f4a36", anchor="mm")
    c.line(8, 23, 94, 23, .3, "2f4a36")
    c.hand(12, 32, "10:52.\nSit up.\nSlow breaths.\nChain off.", 9.2, "1c2130", shake=.35, weight=2, spacing=1.75)
    c.age(.25)


@sheet.page("calendar", .254, .406)
def calendar(c):
    c.paper("d8d0b8", .3)
    # A river and firs, printed in two inks.
    rng = c.rng
    c.box(10, 10, 244, 172, fill="b3b39a")
    c.shape([(10, 96), (60, 62), (104, 88), (150, 48), (206, 84), (244, 66), (244, 172), (10, 172)], "8d9a8b")
    c.shape([(10, 128), (90, 112), (170, 122), (244, 108), (244, 172), (10, 172)], "61776a")
    for i in range(46):
        x, h = rng.uniform(12, 242), rng.uniform(16, 42); y = 172-rng.uniform(0, 34)
        for k in range(5): c.shape([(x-h*.05*(k+2), y-h*k*.18), (x+h*.05*(k+2), y-h*k*.18), (x, y-h*(k*.18+.34))], "33483c")
    c.shape([(96, 172), (128, 140), (150, 128), (158, 128), (170, 144), (190, 172)], "a9b5ad")
    c.box(10, 10, 244, 172, line="4a4636", mm=.3)
    c.text(127, 186, "BELLWETHER FEED & FUEL", 6.4, BOLD, "7a4a26", anchor="mm")
    c.text(127, 196, "Heating oil - seed - propane   West Bench", 3.2, SANS, "7a4a26", anchor="mm")
    c.text(127, 214, "NOVEMBER 1997", 9, BOLD, anchor="mm")
    for i, d in enumerate("SMTWTFS"): c.text(27+i*33.4, 230, d, 4.4, BOLD, anchor="mm")
    for r in range(7): c.line(10, 236+r*27, 244, 236+r*27, .25)
    for k in range(8): c.line(10+k*33.43, 236, 10+k*33.43, 398, .25)
    for day in range(1, 31):
        i = day+5			# The first is a Saturday.
        x, y = 10+(i % 7)*33.43, 236+(i//7)*27
        c.text(x+3, y+3, str(day), 5.2, SANS)
        if day < 15: c.line(x+8, y+23, x+28, y+7, .7, "28324a")
        if day in (4, 11, 18, 25): c.hand(x+14, y+9.5, "O2", 8.5, "1f2a48", shake=.3, weight=2)
    c.hole(127, 5, 2.2); c.damp(40, 380, 60, strength=.35); c.age(.55)


@sheet.page("oxygen", .254, .178)
def oxygen(c):
    c.paper("d6d0b6", .4)
    c.box(5, 5, 249, 173, line="2f4a36", mm=2.4)
    c.text(127, 46, "OXYGEN", 25, BOLD, "2f4a36", anchor="mm")
    c.text(127, 84, "IN USE", 17, BOLD, "2f4a36", anchor="mm")
    c.text(127, 118, "NO SMOKING - NO OPEN FLAME", 8.4, BOLD, anchor="mm")
    c.text(127, 150, "Bellwether County Home Health", 5, SANS, "2f4a36", anchor="mm")
    c.age(.6)


@sheet.page("label", .150, .100)
def label(c):
    c.paper("cfd3c0", .5)
    c.box(0, 0, 150, 27, fill="2f5a3c")
    c.text(75, 14, "OXYGEN, COMPRESSED, U.S.P.", 7.6, BOLD, "dfe0cf", anchor="mm")
    c.text(75, 37, "UN 1072", 6.4, BOLD, anchor="mm")
    c.shape([(26, 40), (43, 57), (26, 74), (9, 57)], "c7b24a"); c.text(26, 57, "OXIDIZER", 2.7, BOLD, anchor="mm")
    c.text(52, 48, "WARNING: HIGH PRESSURE GAS.\nVIGOROUSLY ACCELERATES COMBUSTION.\nKeep oil and grease away.\nOpen valve slowly.", 3.0, SANS)
    c.text(75, 84, "Bellwether County Home Health   Cyl. 0417", 3.2, TYPE, anchor="mm")
    c.age(.5)


@sheet.page("dial", .052, .052, 5000)
def dial(c):
    c.paper("dcd9cc", .5, .01)
    c.round(25.9)
    c.disc(26, 26, 25.6, line="1b1b1a", mm=.5)
    for i in range(31):
        a = (225-270*i/30)*pi/180
        r = 17.5 if i % 10 == 0 else 19 if i % 5 == 0 else 20.4
        c.line(26+r*cos(a), 26-r*sin(a), 26+22.6*cos(a), 26-22.6*sin(a), .95 if i % 10 == 0 else .7 if i % 5 == 0 else .4)
    for k, words in enumerate(("0", "1000", "2000", "3000")):
        a = (225-270*k/3)*pi/180
        c.text(26+12.9*cos(a), 26-12.9*sin(a), words, 3.7, BOLD, anchor="mm")
    c.text(26, 30.6, "OXYGEN", 2.1, BOLD, "2f5a3c", anchor="mm"); c.text(26, 40.0, "PSI", 3.0, BOLD, anchor="mm"); c.text(26, 44.4, "USE NO OIL", 1.8, BOLD, anchor="mm")
    c.age(.25)


@sheet.page("pills", .078, .038, 3000)
def pills(c):
    c.paper("dedacb", .5)
    c.text(4, 4, "BELLWETHER DRUG", 3.0, BOLD); c.text(4, 9.4, "BELL, AMOS", 3.4, TYPE)
    c.text(4, 15.4, "ONE TABLET AT NIGHT\nFOR BREATHING", 2.4, TYPE); c.text(4, 25, "Dr. Haskell      11-03-97", 2.1, TYPE)
    c.line(3, 30, 75, 30, .3); c.text(4, 32, "KEEP OUT OF REACH OF CHILDREN", 1.7, SANS); c.age(.3)


@sheet.page("number", .046, .046, 3000)
def number(c):
    c.paper("d8d0b8", .3); c.round(22.9)
    c.text(23, 11, "PINE REST", 2.6, BOLD, "2f4a36", anchor="mm"); c.text(23, 24, "6", 11, BOLD, anchor="mm"); c.text(23, 37, "Office 0", 2.6, SANS, anchor="mm"); c.age(.5)


@sheet.page("picture", .50, .36, 900)
def picture(c):
    """The lake that hangs in every room of the court."""
    c.paper("a8a88e", .5)
    rng = c.rng
    for i in range(60): c.box(0, i*3, 500, i*3+3.2, fill=("%02x%02x%02x" % tuple(int(v) for v in (150+i*.7, 158+i*.4, 148-i*.2))))
    c.shape([(0, 150), (70, 96), (120, 124), (190, 52), (236, 92), (290, 70), (372, 138), (430, 112), (500, 146), (500, 200), (0, 200)], "7d8a84")
    c.shape([(172, 72), (190, 52), (214, 74), (198, 82), (188, 74)], "c3c6b8"); c.shape([(272, 80), (290, 70), (312, 88), (296, 92)], "bfc2b4")
    c.shape([(0, 186), (150, 170), (330, 178), (500, 164), (500, 214), (0, 214)], "4d5f4e")
    for i in range(50): c.box(0, 206+i*3, 500, 209.4+i*3, fill=("%02x%02x%02x" % tuple(int(v) for v in (112-i*.6, 126-i*.6, 118-i*.5))))
    for i in range(70):
        x, y = rng.uniform(0, 500), rng.uniform(212, 340); c.line(x, y, x+rng.uniform(10, 60), y, .6, "93a096")
    for i in range(40):
        x, h = rng.choice([rng.uniform(-10, 150), rng.uniform(350, 510)]), rng.uniform(60, 170); y = 360-rng.uniform(0, 60)
        for k in range(8): c.shape([(x-h*.022*(k+3), y-h*(k*.115)), (x+h*.022*(k+3), y-h*(k*.115)), (x, y-h*(k*.115+.24))], "2c3d31")
    c.age(.7)


@sheet.page("guide", .130, .190)
def guide(c):
    c.paper("cdbf9a", .6)
    c.box(0, 0, 130, 34, fill="6b3b26"); c.text(65, 17, "COUNTY TV WEEK", 8.6, BOLD, "e0d6b8", anchor="mm")
    c.box(10, 44, 120, 142, fill="7f8674"); c.shape([(10, 142), (48, 88), (74, 112), (98, 74), (120, 100), (120, 142)], "4d5a4c")
    c.text(65, 156, "Nov. 15 - 21, 1997", 5, SANS, anchor="mm"); c.text(65, 170, "HIGH WATER: WHAT TO WATCH FOR", 5, BOLD, anchor="mm"); c.age(.5)


if __name__ == "__main__": sheet.save()
