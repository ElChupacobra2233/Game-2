"""Release input smoke on a dedicated Xvfb, never on the user's display.
Pass test-specific XDG_DATA_HOME and/or WINEPREFIX to the executable separately.
Requires Python Xlib and Pillow. No instrumentation in the shipped binary.
"""
from pathlib import Path
from time import sleep, monotonic
import sys
from Xlib import display, XK, X, protocol
from Xlib.ext.xtest import fake_input
from PIL import Image
dest=Path(sys.argv[1])
dest.mkdir(exist_ok=True,parents=True)
d=display.Display(sys.argv[2])
root=d.screen().root

def windows():
    return [w for w in root.query_tree().children if (w.get_wm_name() or '').strip()=="High Water Hotline" and w.get_attributes().map_state==X.IsViewable and w.get_geometry().width>520]

def waitfor(event,seconds=70):
    t=monotonic()
    while monotonic()-t<seconds:
        result=event()
        if result: return result
        sleep(.16)
    raise TimeoutError(str(event))

window=waitfor(windows)[0]
window.set_input_focus(X.RevertToParent,X.CurrentTime)
d.sync()
bounds=window.get_geometry()
w,h=bounds.width,bounds.height

def screen():
    frame=window.get_image(0,0,w,h,X.ZPixmap,0xffffffff)
    return Image.frombytes('RGB',(w,h),frame.data,'raw','BGRX')

def capture(name):
    im=screen()
    im.save(dest/(name+'.png'))
    print(name,w,h,flush=True)
    return im

def key(sym,hold=.16,pause=1.8):
    k=d.keysym_to_keycode(XK.string_to_keysym(sym))
    assert k
    fake_input(d,X.KeyPress,k)
    d.sync()
    sleep(hold)
    fake_input(d,X.KeyRelease,k)
    d.sync()
    sleep(pause)

def is_title():
    im=screen()
    pixels=[im.getpixel((int(w*x/1280),int(h*y/720))) for x in range(83,514,9) for y in range(222,350,11)]
    return sum(r>130 and r>g*2 for r,g,b in pixels)>150

waitfor(is_title)
capture("boot")
key('Return',pause=3.8)
capture("start")
key('e')
capture("terminal")
key('Escape')
key('Tab')
capture("notebook")
key('Escape')
key('F5')
key('F9')
capture("restore")
key('Right')
key('Return')
key('f')
key('s',hold=.8,pause=1.2)
capture("motion")
key('Escape')
capture("paused")
# Quit button at the bottom of the pause menu, with a manual save and checkpoint.
pos=root.translate_coords(window,0,0)
fake_input(d,X.MotionNotify,x=pos.x+int(154*w/1280),y=pos.y+int(645*h/720))
d.sync()
sleep(1)
fake_input(d,X.ButtonPress,1)
d.sync()
sleep(.2)
fake_input(d,X.ButtonRelease,1)
d.flush()
waitfor(lambda:not windows(),30)
print("Clean close request processed")
