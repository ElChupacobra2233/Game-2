"""Validate unmodified exports on a dedicated Xvfb display with isolated profiles.
Reads the rendered output. Wait for visible changes instead of assuming a frame rate.
Requires Python Xlib and Pillow. Never use this on the user's interactive desktop.
"""
from pathlib import Path
from time import sleep, monotonic
import sys
from Xlib import display, XK, X, error
from Xlib.ext.xtest import fake_input
from PIL import Image

dest = Path(sys.argv[1])
dest.mkdir(exist_ok=True, parents=True)
d = display.Display(sys.argv[2])
root = d.screen().root

def windows():
    result = []
    for item in root.query_tree().children:
        try:
            if (item.get_wm_name() or '').strip() == "High Water Hotline" and item.get_attributes().map_state == X.IsViewable and item.get_geometry().width > 520:
                result.append(item)
        except error.BadWindow:
            # Wine creates and destroys a small helper window while starting.
            continue
    return result

def waitfor(event, seconds=100):
    deadline = monotonic() + seconds
    while monotonic() < deadline:
        result = event()
        if result:
            return result
        sleep(.23)
    raise TimeoutError(str(event))

window = waitfor(windows)[0]
window.set_input_focus(X.RevertToParent, X.CurrentTime)
d.sync()
bounds = window.get_geometry()
w, h = bounds.width, bounds.height
if abs(w/h - 16/9) > .01:
    raise ValueError('This image probe requires a 16:9 window')

def screen():
    frame = window.get_image(0, 0, w, h, X.ZPixmap, 0xffffffff)
    return Image.frombytes('RGB', (w, h), frame.data, 'raw', 'BGRX')

def area(im, box, test):
    # Coordinates in the 1280 x 720 design canvas.
    region = im.crop(tuple(int(c*(w/1280 if i%2 == 0 else h/720)) for i,c in enumerate(box)))
    points = region.resize((35, 20))
    values = [(points.getpixel((x,y))) for y in range(20) for x in range(35)]
    return sum(test(r,g,b) for r,g,b in values) / len(values)

red = lambda r,g,b: r>104 and r>g*1.8 and r>b*1.65
amber = lambda r,g,b: r>100 and b<r*.67 and r>g*1.09
paper = lambda r,g,b: r>165 and g>148 and b>110 and b<r
lit = lambda r,g,b: r>139 and g>133 and b>105
green = lambda r,g,b: g>92 and r<g*.85 and b<g*.88
desk = lambda im: area(im,(821,388,945,550),red)>.18 and area(im,(942,450,1096,565),lit)>.18
title = lambda im: area(im,(83,222,514,350),red)>.30
terminal = lambda im: area(im,(550,90,1050,256),green)>.075 and not desk(im)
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
        im = waitfor(ready)
    except TimeoutError:
        screen().save(dest/(name+'-failed.png'))
        raise AssertionError('Frame not visible: '+name) from None
    im.save(dest/(name+'.png'))
    print(name, w, h, flush=True)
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
            area(im,(821,388,945,550),red)<.07 and
            area(im,(942,450,1096,565),lit)<.09 and
            area(im,(580,140,922,450),red)>.004)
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

capture('boot', title)
if '--extended' in sys.argv:
    click(430,400)
    capture('extended',lambda im: not title(im) and area(im,(75,125,544,201),lit)>.115 and area(im,(80,222,568,257),amber)>.02)
    click(212,485)
else:
    key('Return')
capture('start', desk)
key('e')
capture('terminal',terminal)
key('Escape')
capture('back',desk)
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
capture('restored',desk)
key('f')
key('Escape')
capture('paused',pause)
# Last row of the pause menu with manual and retry slots.
click(154,645)
waitfor(lambda:not windows(),45)
print('Clean close request processed')
