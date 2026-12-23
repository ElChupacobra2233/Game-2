"""Validate unmodified exports on a dedicated Xvfb display with isolated profiles.
Reads the rendered output. Wait for visible changes instead of assuming a frame rate.
Use --handset to call the motel after restoring the desk, with --extended for the longer shift.
Use --early-log on slow displays to open the notebook while the chapter card is visible.
Requires Python Xlib and Pillow. Never use this on the user's interactive desktop.
"""
from pathlib import Path
from time import sleep, monotonic
import os
import sys
from Xlib import display, XK, X, error
from Xlib.ext.xtest import fake_input
from PIL import Image
from dial_readback import dial_readback

dest = Path(sys.argv[1])
dest.mkdir(exist_ok=True, parents=True)
d = display.Display(sys.argv[2])
root = d.screen().root

def windows():
    result = []
    for item in root.query_tree().children:
        try:
            if (item.get_wm_name() or '').strip() in {"High Water Hotline","High Water Hotline (DEBUG)"} and item.get_attributes().map_state == X.IsViewable and item.get_geometry().width > 520:
                result.append(item)
        except error.BadWindow:
            # Wine creates and destroys a small helper window while starting.
            continue
    return result

# Cold software drivers can spend minutes compiling the first room and
# tens of seconds on one frame. Keep input timing and all pixel tests fixed.
boot_seconds = int(os.environ.get("HWH_NATIVE_BOOT_TIMEOUT","260"))
frame_seconds = int(os.environ.get("HWH_NATIVE_FRAME_TIMEOUT","260"))
close_seconds = int(os.environ.get("HWH_NATIVE_FRAME_TIMEOUT","45"))
if boot_seconds <= 0:
    raise ValueError("HWH_NATIVE_BOOT_TIMEOUT must be positive")
if frame_seconds <= 0:
    raise ValueError("HWH_NATIVE_FRAME_TIMEOUT must be positive")
started = monotonic()

def waitfor(event, seconds=frame_seconds):
    deadline = monotonic() + seconds
    while monotonic() < deadline:
        result = event()
        if result:
            return result
        sleep(.23)
    raise TimeoutError(str(event))

window = waitfor(windows, boot_seconds)[0]
window.set_input_focus(X.RevertToParent, X.CurrentTime)
d.sync()
bounds = window.get_geometry()
w, h = bounds.width, bounds.height
if abs(w/h - 16/9) > .01:
    raise ValueError('This image probe requires a 16:9 window')

def screen():
    frame = window.get_image(0, 0, w, h, X.ZPixmap, 0xffffffff)
    return Image.frombytes('RGB', (w, h), frame.data, 'raw', 'BGRX')

def wait_for_capture(previous):
    # The first two ticks after pointer capture deliberately ignore recenter
    # motion. A slow renderer can show the same desk for many polls. Require
    # two fresh frames of rain, grain or reflected light before one real turn.
    def new_frame():
        current = screen().tobytes()
        if current != previous:
            return current
    previous = previous.tobytes()
    for _ in range(2):
        previous = waitfor(new_frame)

def area(im, box, test):
    # Coordinates in the 1280 x 720 design canvas.
    region = im.crop(tuple(int(c*(w/1280 if i%2 == 0 else h/720)) for i,c in enumerate(box)))
    points = region.resize((35, 20))
    values = [(points.getpixel((x,y))) for y in range(20) for x in range(35)]
    return sum(test(r,g,b) for r,g,b in values) / len(values)

red = lambda r,g,b: r>104 and r>g*1.8 and r>b*1.65
amber = lambda r,g,b: r>100 and b<r*.67 and r>g*1.09
# The open book lies in the light of the desk lamp and is never white.
paper = lambda r,g,b: r>96 and g>88 and b>70 and r*.64<b<r and g>r*.86
lit = lambda r,g,b: r>139 and g>133 and b>105
resin = lambda r,g,b: r>44 and g<r*.49 and b<r*.5
ledger = lambda r,g,b: r>125 and g>94 and b>48 and b<r
dark = lambda r,g,b: r<30 and g<26 and b<22
desk = lambda im: area(im,(899,445,1122,597),resin)>.30 and area(im,(545,519,677,556),ledger)>.66
title = lambda im: area(im,(83,222,514,350),red)>.30
def entry_card(im):
    # The chapter title sits on top of the blotter. Prove we can use
    # Tab while it is on screen, then check the full desk on return.
    return (not title(im) and area(im,(899,445,1122,597),resin)>.30 and
            area(im,(61,530,451,592),lit)>.24 and
            area(im,(545,519,677,556),ledger)<.25)

def terminal(im):
    # The gold selection and both ruled edges of the terminal are
    # recognizable through reflections and lightning.
    return (area(im,(630,96,988,198),amber) > .22 and
            area(im,(271,54,1020,100),amber) > .02 and
            area(im,(264,541,1015,587),amber) > .05)
notebook = lambda im: area(im,(184,222,527,521),paper)>.72 and area(im,(774,232,1087,464),paper)>.72
confirm = lambda im: area(im,(381,397,549,437),red)>.55 and area(im,(698,397,898,437),red)>.55
pause = lambda im: area(im,(75,123,472,197),lit)>.13 and not title(im)

def capture(name, predicate):
    def ready():
        im = screen()
        if predicate(im):
            return im
        return None
    try:
        im = waitfor(ready, boot_seconds if name=="boot" else frame_seconds)
    except TimeoutError:
        screen().save(dest/(name+'-failed.png'))
        raise AssertionError('Frame not visible: '+name) from None
    im.save(dest/(name+'.png'))
    print(name, w, h, f"{monotonic()-started:.2f}s", flush=True)
    return im

def key(sym,hold=.16):
    k = d.keysym_to_keycode(XK.string_to_keysym(sym))
    assert k
    fake_input(d, X.KeyPress, k)
    d.sync()
    sleep(hold)
    fake_input(d, X.KeyRelease, k)
    d.sync()

def walk_back():
    # A key held for a fixed wall time can be missed when two events fall
    # into a single long software-rendered frame. Wait for the paper and
    # phone to move out of their initial positions, then release the key.
    k = d.keysym_to_keycode(XK.string_to_keysym("s"))
    assert k
    fake_input(d, X.KeyPress, k)
    d.sync()
    try:
        capture("motion",lambda im:
            area(im,(545,519,677,556),ledger)<.36 and
            area(im,(883,423,1181,635),resin)<.24)
    finally:
        fake_input(d, X.KeyRelease, k)
        d.sync()

def click(x,y):
    pos = root.translate_coords(window,0,0)
    fake_input(d,X.MotionNotify,x=pos.x+round(x*w/1280),y=pos.y+round(y*h/720))
    d.sync()
    sleep(.4)
    fake_input(d,X.ButtonPress,1)
    d.sync()
    sleep(.24)
    fake_input(d,X.ButtonRelease,1)
    d.sync()

def aimed_at_terminal(im):
    # The room can light the glass from behind. Check the amber rows
    # and the interaction prompt instead of counting unlit pixels.
    phosphor = lambda r,g,b: r > 62 and g > 24 and b < r*.4 and r > g*1.09
    hint = (548,406,732,429)
    return (area(im,(567,296,705,387),phosphor) > .017 and
            area(im,hint,lit) > .033 and area(im,hint,dark) > .36 and
            not desk(im))

def turn_to_terminal():
    # The captured camera consumes the same physical delta at every resolution.
    fake_input(d, X.MotionNotify, detail=1, x=-285, y=-25)
    d.sync()
    capture("aim", aimed_at_terminal)

capture('boot', title)
if '--extended' in sys.argv:
    click(430,400)
    capture('extended',lambda im: not title(im) and area(im,(75,125,544,201),lit)>.115 and area(im,(80,222,568,257),amber)>.02)
    click(212,485)
else:
    key('Return')
if '--early-log' in sys.argv:
    capture('chapter-card',entry_card)
else:
    capture('start', lambda im: not title(im) and desk(im))
key('Tab')
capture('notebook',notebook)
key('Escape')
capture('desk',desk)
key('F5')
capture('saved',lambda im: desk(im) and area(im,(512,97,752,143),amber)>.016)
walk_back()
key('F9')
capture('restore',confirm)
if '--mouse-restore' in sys.argv:
    click(815,414)
else:
    key('Right')
    key('Return')
wait_for_capture(capture('restored',desk))
turn_to_terminal()
key('e')
capture('terminal',terminal)
key('Escape')
wait_for_capture(capture('back',aimed_at_terminal))

def aimed_at_beige(im):
    # The CRT is now to the right. The beige set crosses the centre line.
    hint = (548,406,732,429)
    phosphor = lambda r,g,b: r>62 and g>24 and b<r*.46 and r>g*1.09
    # Its shell is out of the lamp's cone and dimmer than the keys of the terminal.
    ivory = lambda r,g,b: r>70 and g>r*.8 and r*.5<b<r*.86
    return (area(im,hint,lit)>.026 and area(im,hint,dark)>.3 and
            area(im,(752,221,905,293),phosphor)>.16 and area(im,(589,335,708,388),ivory)>.095)

def phone_register(im):
    lcd = lambda r,g,b: r>65 and g>72 and g>r and b<g*.77
    return area(im,(641,189,897,231),lcd)>.58

def call_from_desk():
    fake_input(d,X.MotionNotify,detail=1,x=-156,y=95)
    d.sync()
    capture("aim-phone",aimed_at_beige)
    key('e')
    capture("beige",phone_register)
    # Wait for the exact prefix. A dark border in the pickup animation
    # used to satisfy all four checks with an empty register.
    number = "6211"
    for index, digit in enumerate(number, 1):
        key(digit)
        capture(f'digit-{index}', lambda im: phone_register(im) and
                dial_readback(im) == number[:index])
    green = lambda r,g,b:g>78 and g>r*1.42 and g>b*1.22
    capture('number',lambda im: phone_register(im) and dial_readback(im) == number and
            area(im,(840,474,916,550),green)>.11)
    key('Return')
    # What is chosen on the panel beside the telephone lies on a dark amber bar.
    slate = lambda r,g,b: r<44 and g<50 and b<52
    capture('motel',lambda im: not phone_register(im) and area(im,(781,188,1197,227),amber)>.42 and
            area(im,(781,140,1120,184),slate)>.55)
    key('Escape')
    capture('returned',aimed_at_beige)

if '--handset' in sys.argv:
    call_from_desk()

key('f')
key('Escape')
capture('paused',pause)
# Last row of the pause menu with manual and retry slots.
click(154,645)
waitfor(lambda:not windows(),close_seconds)
print('Clean close request processed')
