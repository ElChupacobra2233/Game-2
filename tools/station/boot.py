"""Generate two pairs of impressions from one pair of county service boots.

Each 256 by 512 cell in the sheet packs the sole, pooled water and the
thin bright meniscus. Heel wear and a broken right lug survive every step.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, map_coordinates

OUT=Path(__file__).resolve().parents[2]/"game/world/finishes/boot.png"
R=np.random.default_rng(141582)
W,H=256,512
Y,X=np.mgrid[:H,:W].astype("float32")
SHEET=np.zeros((2*H,2*W,3),dtype="uint8")


def field(scale):
    n=gaussian_filter(R.standard_normal((H,W),dtype='float32'),scale)
    return n/n.std()


def boot(right,step):
    sole=Image.new("L",(W,H))
    d=ImageDraw.Draw(sole)
    # A flared ball, narrow instep and bevelled heel. Leave the arch
    # hollow so the heel picks up its own little pool at each stride.
    toe=[(111,28),(150,32),(178,48),(202,77),(219,132),(222,176),
         (216,213),(203,251),(195,274),(195,301),(185,311),(136,310),
         (116,307),(103,293),(91,264),(60,225),(41,188),(34,154),
         (35,99),(50,60),(79,36)]
    heel=[(71,334),(153,321),(184,326),(193,342),(200,395),(197,432),
          (182,464),(155,478),(110,481),(84,472),(66,450),(56,415),
          (53,379),(58,352)]
    d.polygon(toe,fill=255)
    d.polygon(heel,fill=242)
    envelope=np.asarray(sole).astype("float32")/255.
    for j in range(12):
        y=21+j*42
        d.line([(15,y-22),(121,y+24),(135,y+24),(238,y-18)],fill=0,width=10)
        for x in (29,218):
            d.line([(x,y),(126,y+42)],fill=94,width=3)
    for x in [72,126,181]:
        d.line([(x+.02*y+6*np.sin(.026*y),y) for y in range(0,H,3)],fill=0,width=8)
    for j in range(9):
        x=int(R.uniform(43,214))
        y=int(R.uniform(48,451))
        d.ellipse((x-2,y-3,x+3,y+3),fill=0)
    if right:
        d.polygon([(169,231),(235,201),(229,227),(168,254)],fill=0)
    else:
        d.polygon([(82,443),(138,471),(112,496),(66,470)],fill=0)
    blocks=np.asarray(sole).astype("float32")/255.
    pressure=np.clip(.95+.19*field(23)+.11*field(4)+.06*field(.9),0.,1.)
    pressure*=np.clip((526-Y)/79,.25,1.)
    dx=.74*field(2.4)+.41*field(.69)
    dy=.76*field(1.2)+.82*field(4.6)
    slip=1.04+.46*step
    blocks=map_coordinates(blocks,[Y+dy*slip,X+dx],order=1)
    full=map_coordinates(envelope,[Y+dy,X+dx],order=1)
    wet=np.maximum(.14*gaussian_filter(full,6.),gaussian_filter(blocks,(3.7*slip,1.9)))
    puddle=gaussian_filter(wet,7.)
    pool=np.clip(1.43*wet+(.22*field(8)+.08*field(.7))*puddle,0.,1.)
    # Water squeezed forward by the toe breaks across individual lugs,
    # while the heel leaves a small smear on the change of surface.
    drift=4.6+step*3.14+2.26*field(16.)
    blur=map_coordinates(blocks,[Y-drift,X-dx*2.21],order=1)
    glaze=np.clip(1.33*field(17.)+.78*field(3.)+.17,0.,1.)
    sweep=np.clip((Y-327.)/173.,0.,1.)
    smear=gaussian_filter(blur,(6.9,1.61))*glaze*(.56+.52*sweep)
    soak=gaussian_filter(full*pressure,11.3)
    wick=np.maximum(gaussian_filter(wet,4.),soak*.816)*np.clip(field(8.)*.47+.379,.0,1.)
    pool=np.maximum(pool,.973*smear+.42*wick)
    pressure*=np.clip(.941+.063*field(8.)-.17*sweep*(1.-glaze),.46,1.)
    print_ink=np.maximum(.24*pool+smear*.42,blocks*pressure)
    # A few fine droplets where a boot twisted under load.
    droplets=Image.new("L",(W,H))
    d=ImageDraw.Draw(droplets)
    for i in range(89):
        x=R.choice([R.uniform(9,83),R.uniform(183,242)])
        y=R.uniform(14,483)
        r=R.uniform(.74,2.38)+(1.21 if i%19==13 else 0.)
        d.ellipse((x-r,y-r,x+r,y+1.31*r),fill=R.integers(112,254).item())
    dots=np.asarray(droplets).astype("float32")/255.
    wet=np.maximum(.78*wet+.31*smear+.283*wick,dots)
    wet*=np.clip(.84+.18*field(6.4)+.13*field(1.9),.51,1.23)
    grad=np.gradient(gaussian_filter(wet,.91))
    edge=np.clip((np.maximum(0.,grad[0]+.53*grad[1])*7.2+.31*dots),0.,1.)
    packed=np.dstack((print_ink,np.maximum(pool,dots),edge))
    if not right:
        packed=packed[:,::-1,:]
    return (255.*np.clip(packed,0.,1.)).astype('uint8')


for j in range(2):
    for i in range(2):
        SHEET[j*H:(j+1)*H,i*W:(i+1)*W]=boot(bool(i),j)
Image.fromarray(SHEET).save(OUT)
