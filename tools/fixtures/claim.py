"""Draw the personal-effects insert for claim 582. All dimensions are printer dots.

The 3D drawer's metal floor, chewed pen, forms and clipped test card are also
built in tools/desk/props.py. Here we are looking directly down at that stack.
Nothing on a plate is sampled from the player's writing or the screen.
"""
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/map"))
from evidence import Copy
from printshop import font, spline

OUT = ROOT / "game/campaign"
RNG = np.random.default_rng(582)
INK = "#312c37"
VERD = "#344c46"
SAFETY = "#943829"


def mottling(size, freq):
    w, h = size
    field = RNG.standard_normal((max(h // freq, 2), max(w // freq, 2)), np.float32)
    return np.asarray(Image.fromarray(field).resize(size, Image.Resampling.BICUBIC))


def age(s, folds=(), amount=1.):
    size = s.img.size
    x, y = np.arange(s.w)[None, :], np.arange(s.h)[:, None]
    edge = np.minimum(np.minimum(x, s.w-x), np.minimum(y, s.h-y))
    tooth = 4*mottling(size, 1) + 2*mottling(size, 4) + 3*mottling(size, 83) + 2*mottling(size, 231)
    tooth -= 22*np.exp(-edge/20.)+6*np.exp(-edge/100.)
    for k in folds:
        p = x-k+.018*y
        tooth -= 15*np.exp(-np.abs(p-6)/11.)
        tooth += 15*np.exp(-np.abs(p)/4.)
    fiber = np.array(s.img, np.float32)
    fiber += amount*tooth[:, :, None]*[.74, .95, 1.24]
    s.img = Image.fromarray(fiber.clip(0, 255).astype('uint8'))
    s.draw = ImageDraw.Draw(s.img)
    return s


def dispatch_form(i):
    form = Copy((856, 1130), "#e1dac0", seed=94+i)
    form.label(41, 67, "INCIDENT RECORD", 56, "narrow", VERD, "lm")
    form.label(817, 63, "97-B", 49, "rubber", SAFETY, "rm")
    form.box((38, 125, 818, 1081), None, VERD, 3)
    for n, field in enumerate(("UNIT","PRIORITY","ADDRESS","CALL BACK","DETAILS","","","RESPONSE","","TIME","STATUS")):
        top = 125 + n*87
        form.label(49, top+40, field, 24, "narrow", VERD, "lm")
        form.line([(39, top+87), (816, top+87)], "#77816e", 2)
    form.line([(197, 126),(197, 1080)],VERD,2)
    form.stain(35, 332, 168, strength=.83)
    return age(form, [478+i*7])


def lot_card():
    s = Copy((930, 536), "#c49d63", seed=188)
    s.box((17,17,912,519),None,"#333323",5)
    s.box((26,26,903,125),"#333323")
    s.label(478,77,"LINE TEST     /     WEST LOT",54,"narrow","#edd695")
    s.label(470,202,"PUBLIC PHONE",57,"narrow",VERD)
    s.label(470,348,"0188",188,"rubber",VERD)
    s.label(470,476,"RING FROM CONSOLE",40,"bold",VERD)
    s.stain(768, 508, 140)
    return age(s,[211,662])


def pen(s):
    """The ballpoint catches a white reflection on its left rim."""
    w, h = 56, 632
    x = np.linspace(-1,1,w)[None,:]
    y = np.arange(h)[:,None]
    level = (15 + 17*np.exp(-abs(x-.57)*9) + 82*np.exp(-abs(x+.51)*5)
             + 102*np.exp(-abs(x+.59)*60) + 46*np.exp(-abs(x-.9)*45)
             + 4*mottling((w,h),1))
    level = np.where((y>482)&(y<504), level*2+77, level)
    level += 21*np.exp(-abs(y-507.)/2)-17*np.exp(-abs(y-511.)/1.5)
    rgb = np.dstack([level*.94,level,.97*level]).clip(2,255).astype("uint8")
    tile = Image.new("RGBA", (120,760))
    d = ImageDraw.Draw(tile)
    d.polygon([(35,65),(85,65),(67,12),(56,12)],"#70695b")
    for x, color in [(52,"#d5d2b9"),(47,"#bdb8a0"),(79,"#35362e"),(42,"#68665c")]:
        d.line([(62,16),(x,65)],color,5)
    d.line([(61,2),(61,13)],"#3d392e",6)
    d.rounded_rectangle((33,638,87,708),13,"#151612")
    tile.paste(Image.fromarray(rgb),(32,61))
    for _ in range(67):
        tx = int(RNG.integers(34,79))
        ty = int(RNG.integers(578,697))
        d.line([(tx,ty),(tx+7,ty-4)],"#3f3e39" if tx<61 else "#252323",2)
        d.line([(tx,ty+2),(tx+6,ty-2)],"#0b0c09",2)
    mount(s.img, tile.rotate(-4.8,Image.Resampling.BICUBIC,expand=True), (18,145))


def mount(target, source, pos):
    shadow = Image.new('L',target.size)
    shadow.paste(source.getchannel('A'),(pos[0]+10,pos[1]+18))
    target.paste("#180d07",(0,0,*target.size),shadow.filter(ImageFilter.GaussianBlur(9)).point(lambda n:n*.76))
    target.paste(source,pos,source.getchannel('A'))


def drawer():
    s = Copy((1600,1072),"#55544a",seed=582)
    for i in range(250):
        p = s.rng.randrange(s.w),s.rng.randrange(s.h)
        run = s.rng.randrange(4,108)
        s.line([p,(p[0]+run,p[1]+s.rng.randint(-18,18))],s.rng.choice(["#43433b","#605f55","#5e584e"]),1)
    for i in range(520):
        x,y=s.rng.randrange(s.w),s.rng.randrange(s.h)
        s.circle(x,y,s.rng.randrange(1,4),s.rng.choice(["#494943","#65645d","#a98e64","#2f2c22"]))
    for i, tone in enumerate(("#1b1c16","#303027","#27241c","#797662","#434438","#666556","#868474","#484943")):
        s.box((i*5,i*5,s.w-i*5,s.h-i*5),None,tone,6)
    s.stain(1550,354,198)
    for i in range(3):
        s.mount(dispatch_form(i),(189+i*91,-186+i*58),-3+i*3)
    # The test instructions on the card under the receipt have expired.
    # Turn one of the forms over it before filing in the final chapter.
    s.mount(lot_card(),(517,290),-5.75)
    s.mount(dispatch_form(3),(448,10),6.)
    loop = Image.new("RGBA",(260,690))
    path=spline([(155,248),(148,91),(136,66),(118,59),(97,72),(92,113),
                 (103,521),(123,566),(149,563),(173,537),(170,465),(158,146)])
    for dx,dy,col,width in [(8,13,"#423624",28),(0,0,"#252b2a",26),(-1,0,"#828376",19),
                            (-5,-2,"#f0ead3",7),(9,0,"#bab8a7",3)]:
        ImageDraw.Draw(loop).line([(x+dx,y+dy) for x,y in path],col,width,joint="curve")
    loop=loop.rotate(-6,Image.Resampling.BICUBIC,expand=True)
    mount(s.img,loop.resize((141,314),Image.Resampling.LANCZOS),(1311,279))
    pen(s)
    s = age(s)
    x,y = np.arange(s.w)[None,:],np.arange(s.h)[:,None]
    edge = np.minimum(np.minimum(x,s.w-x),np.minimum(y,s.h-y))
    falloff = (1.03 - .29*np.exp(-abs(edge-39)/36.) - .35*np.exp(-y/117.)
               - .29*(x/s.w)**3 - .14*(y/s.h)**3 + .02*mottling(s.img.size,130))
    data = np.asarray(s.img)*falloff[:,:,None]
    face = Image.fromarray(data.clip(0,255).astype("uint8")).convert("RGBA")
    mask = Image.new("L",s.img.size)
    ImageDraw.Draw(mask).rounded_rectangle((0,0,s.w-1,s.h-1),21,255)
    face.putalpha(mask)
    face.save(OUT/"claim_drawer.webp",quality=92,method=6)


def button(hollow):
    # Metal die with a rolled lip, reflected green wall, brass edge, sunken
    # socket or convex male stud. The warmer source is above the left hand.
    size=224
    x,y=(np.arange(size)-104.)[None,:],(np.arange(size)-99.)[:,None]
    r=np.hypot(x,y)/75.
    a=np.arctan2(y,x)
    height=np.exp(-((r-.84)/.1)**2)*11+np.exp(-((r-.45)/.075)**2)*6
    height+=8*np.tanh((.98-r)*32)
    height+=(-11 if hollow else 26)*np.sqrt((1-(r/.42)**2).clip(0,1))
    height+=.08*mottling((size,size),1)
    dy,dx=np.gradient(height)
    nz=1/np.sqrt(dx*dx+dy*dy+1)
    rx,ry,rz=-dx*nz*2*nz,-dy*nz*2*nz,2*nz*nz-1
    age_map=mottling((size,size),6)
    val=(83.+46*rz-30*rx-32*ry+6*age_map+5*mottling((size,size),1)+5*np.sin(a*140))
    val+=149*np.exp(-np.abs(ry+.42*rx+.47)*23)
    val+=77*np.exp(-np.abs(ry+.32*rx-.86)*26)
    val+=42*np.exp(-np.abs(rx-.2)*18)
    val-=41*np.exp(-np.abs(r-.595)*31)
    if hollow:
        val*=np.where(r<.32,.19,1.)
    mat=np.dstack([val*1.24+.15*val.clip(170,255),val*.92+3.,val*.56+(val-170).clip(0)*.71])
    alpha=((1.-r)*72).clip(0,1)
    shade=175*np.exp(-(np.hypot(x-9,y-18)/80.)**9)+55*np.exp(-(np.hypot(x-15,y-21)/94.)**3)
    rgb=mat*alpha[:,:,None]+np.array([24.,12.,6.])*(1-alpha[:,:,None])
    return Image.fromarray(np.dstack([rgb,shade*(1-alpha)+255*alpha]).clip(0,255).astype("uint8"))


def property_envelope():
    s=Copy((1220,650),"#c69d63",seed=3)
    s.box((43,39,1176,605),None,VERD,4)
    s.box((52,48,1167,598),None,VERD,2)
    s.label(102,105,"BELLWETHER COUNTY    /    PERSONAL EFFECTS",32,"bold",VERD,"lm")
    s.label(100,215,"COUNTY PROPERTY",89,"narrow",VERD,"lm")
    s.label(103,315,"CONTENTS",29,"rubber",VERD,"lm")
    s.label(1118,110,"582",66,"rubber",SAFETY,"rm")
    for y in (278,402,549):
        s.line([(99,y),(926,y)],"#745b36",3)
    s.label(103,446,"RECEIVED BY",29,"rubber",VERD,"lm")
    s.line([(970,48),(962,598)],"#715536",2)
    for y in (242,458):
        s.circle(1068,y+8,60,"#75533b")
        s.circle(1064,y,60,"#9b4934","#673526",3)
        s.circle(1064,y,12,"#564027","#dcc57a",4)
    for ofs,col in [(4,"#564027"),(0,"#d6c297")]:
        s.line(spline([(1024,556+ofs),(1038,503+ofs),(1074,445+ofs),(1052,337+ofs),
                       (1056,235+ofs),(1076,237+ofs),(1062,390+ofs),(1054,461+ofs),
                       (1070,473+ofs),(1103,528+ofs)]),col,5)
    s.stain(85,595,87)
    return age(s,[202,962]).img


def lettering(words,size,maxw,height,color,opacity):
    mask=Image.new("L",(maxw,height))
    d=ImageDraw.Draw(mask)
    face=font("ink",size)
    assert face.getlength(words)<maxw
    d.text((maxw//2,height//2),words,opacity,face,anchor="mm")
    texture=Image.new("RGBA",mask.size,color)
    texture.putalpha(Image.fromarray((np.asarray(mask)*(.94+.09*mottling(mask.size,2))).clip(0,255).astype("uint8")))
    return texture


def marks():
    # These regions are referenced by game/campaign/ticket.gd.
    sheet=Image.new("RGBA",(1280,1000))
    sheet.paste(property_envelope(),(0,0))
    sheet.paste(button(False),(0,656))
    sheet.paste(button(True),(224,656))
    sheet.paste(lettering("Why is my coat wet?",69,565,104,"#243442",223),(480,656))
    sheet.paste(lettering("Can I have my coat now?",58,748,82,"#303648",235),(480,775))
    sheet.paste(lettering("One raincoat. Two night dispatchers.",47,742,82,INK,250),(0,896))
    # A hand with an unidentifiable name. The second impression is reversed.
    signature=Image.new("RGBA",(520,111))
    d=ImageDraw.Draw(signature)
    path=spline([(12,89),(57,30),(95,16),(114,26),(79,59),(38,103),(69,46),(87,21),
                 (79,77),(128,49),(131,67),(144,39),(119,83),(168,59),(203,78),
                 (278,18),(313,18),(257,58),(195,68),(244,83),(301,58),(291,77),
                 (333,51),(288,94),(367,72),(392,69),(383,83),(408,80),(484,37),
                 (321,71),(95,99),(490,83)])
    d.line(path,fill=INK,width=5)
    sheet.paste(signature,(750,878))
    sheet.save(OUT/"claim_marks.webp",quality=96,method=6)


if __name__=="__main__":
    drawer()
    marks()
