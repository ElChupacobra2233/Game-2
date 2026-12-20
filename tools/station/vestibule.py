"""Original resilient tile, worn semigloss and internally lit exit sign.

Alpha in the opaque wall and floor sheets represents roughness. Inputs use
metres, so seams match period 12-inch tiles. No image or data downloads.
"""
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image, ImageDraw, ImageFont

def build(output):
    n=1024
    y,x=np.mgrid[:n,:n].astype('float32')
    r=np.random.default_rng(911732)
    def field(horizontal,vertical):
        value=gaussian_filter(r.standard_normal((n,n)).astype('float32'),(vertical,horizontal),mode='wrap')
        return value/max(.0001,value.std())

    def save(name,image):
        if isinstance(image,np.ndarray):
            image=Image.fromarray(np.clip(image,0,255).astype('uint8'))
        image.save(output/(name+'.png'),optimize=True)

    # Broken and streaked aggregate in waxed vinyl. Four rows of four
    # repeating pieces each with a different factory grain direction.
    stripe=field(13.,.6)+field(31.,2.5)*.6
    coarse=field(5,2)*.4+field(6,.6)*.8
    rng_scale=.63+field(54,47)*.2
    grain=(stripe+coarse)*rng_scale
    tiles=r.uniform(-6,7,(4,4))
    tone=np.zeros((n,n))
    for u in range(4):
        for v in range(4):
            section=np.s_[v*256:(v+1)*256,u*256:(u+1)*256]
            tone[section]=tiles[v,u]+np.rot90(grain[section],(u+v)%2)*5.6
    speckle=field(.56,.93)
    gap=np.minimum(np.minimum(x%256,256-x%256),np.minimum(y%256,256-y%256))
    worn=np.exp(-gap*.14)
    offset=np.where(gap<1.1,-27.,np.where((x%256==2)|(y%256==2),7.,0.))
    flecks=np.clip((field(1.45,.64)-1.67)*1.28,0.,1.)*36.
    gloss=field(16,17)+field(1.1,3.)*.41+field(12.,.42)*.19
    tone+=speckle*5.6+field(24.,23.)*4.+flecks+offset-worn*10.
    tone-=np.clip((coarse-1.6)*1.6,0.,1.)*29.
    floor=np.array([123.,116.,96.])+tone[...,None]
    rough=131+gloss*17.+worn*51.+speckle*4.+flecks
    save('linoleum',np.dstack([floor,np.clip(rough,54,233)]))

    # Old enamel gets chalky near the ceiling and retains dirt above the
    # guard rail. Warm substrate shows where the surface has split.
    h=(1-y/n)*2.85
    drip=field(1.7,46)*.8+field(.512,22)*.41
    soil=np.maximum(drip-.54,0.)*np.clip((2.6-h)*1.45,.25,1.)
    chips=field(.58,.72)+field(5.,4.)*.65+field(20.,9.)*.42
    dapple=field(2.,1.4)*2.3+field(38.,65.)*6.4+field(.2,.2)*3.
    band=np.exp(-abs(h-1.088)*12.)+np.exp(-abs(h-2.61)*7.)
    stain=np.clip(field(32.,29.)+field(1.2,1.)*.26-.6,0.,1.)*band
    texture=np.array([93.,117.,116.])+(dapple-soil*7.3)[...,None]
    texture-=stain[...,None]*(11,21,26)
    texture-=band[...,None]*(6,5,4)
    line=np.abs((x+37)%512-256)
    texture-=np.exp(-line[...,None]*.65)*(13,16,15)
    texture+=np.exp(-abs(line[...,None]-3.))*(7,8,7)
    patches=(chips+band*.92+stain*.7>4.17)
    texture[patches]=np.array([133,116,88])+dapple[patches,None]
    rough=145+field(7.,15.)*10.-drip*11.+band*19.
    save('hall',np.dstack([texture,np.clip(rough,83.,205.)]))

    # Deep ruby opal glass around inset letters catches more light at
    # the center. The metal enclosure supplies a real projected edge.
    image=Image.new('RGB',(768,288),'#2b110c')
    draw=ImageDraw.Draw(image)
    draw.rounded_rectangle((9,10,758,277),radius=11,outline='#913820',width=4)
    face=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf',225)
    draw.text((384,133),'E X I T',font=face,fill='#fe4623',anchor='mm')
    sig=np.asarray(image).astype('float32')
    val=np.maximum(sig[:,:,0]-32.,0.)
    bleed=gaussian_filter(val,13.)+gaussian_filter(val,3.)*.3
    sig+=bleed[...,None]*(.342,.08,.033)
    sig+=field(.45,.45)[:288,:768,None]*4.
    sig+=(np.cos(np.arange(768)*1.25)*.018*sig[:,:,0])[...,None]
    save('exit',sig)


if __name__=='__main__':
    build(Path(__file__).resolve().parents[2]/'game'/'world'/'finishes')
