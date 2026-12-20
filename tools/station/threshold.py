"""County entry materials, mask for a palm against glass and film of water.

Run from the repository root with NumPy, Pillow and SciPy. No photographs
or external source images enter the maps. The gradients are packed linearly.
"""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import gaussian_filter, zoom

OUTPUT=Path(__file__).resolve().parents[2]/'game/world/finishes'


def fog(rng,shape,scale,stretch=1.):
    coarse=(max(2,int(shape[0]/(scale*stretch))),max(2,int(shape[1]/scale)))
    field=rng.standard_normal(coarse,dtype='float32')
    return zoom(field,(shape[0]/coarse[0],shape[1]/coarse[1]),order=2,mode='reflect')


def fade(low,high,x):
    t=np.clip((x-low)/(high-low),0.,1.)
    return t*t*(3.-2.*t)


def pack(name,*fields):
    rgba=np.dstack([np.clip(255.*v+.5,0,255).astype('uint8') for v in fields])
    if name in ['door_enamel','seepage']:
        # Preserve a millimetre-class pitch without paying for invisible
        # low bits in several packed channels.
        rgba=rgba & 252
    Image.fromarray(rgba).save(OUTPUT/(name+'.png'),compress_level=7)


def hand():
    # Project the swept rounded bones onto the wet surface. Each piece
    # carries a separate pressure profile, with pads near the distal joints.
    rng=np.random.default_rng(19651116)
    shape=(896,768)
    v,u=np.mgrid[:shape[0],:shape[1]].astype('float32')
    x=(u/shape[1]-.5)*.35
    y=(v/shape[0]-.5)*.425
    field=np.full(shape,-1.,dtype='float32')
    touch=np.zeros(shape,dtype='float32')
    def capsule(a,b,force):
        px,py=x-a[0],y-a[1]
        dx,dy=b[0]-a[0],b[1]-a[1]
        q=np.clip((px*dx+py*dy)/(dx*dx+dy*dy),.0,1.)
        radius=a[2]*(1.-q)+b[2]*q
        dist=radius-np.sqrt((px-q*dx)**2+(py-q*dy)**2)
        # A short, rounded blend softens the joins between fingers.
        bind=np.maximum(.0,1.-abs(dist-field)*185.)
        field[:]=np.maximum(field,dist)+.00136*bind**2
        touch[:]=np.maximum(touch,force*fade(-.0008,.0075,dist))
    digits=[
        [(-.036,-.019,.015),(-.052,-.043,.010),(-.062,-.066,.009),(-.072,-.079,.0084)],
        [(-.014,-.031,.016),(-.023,-.072,.011),(-.031,-.095,.009),(-.039,-.114,.0091)],
        [(.009,-.034,.016),(.012,-.079,.0115),(.017,-.109,.0098),(.021,-.132,.0095)],
        [(.031,-.027,.015),(.052,-.068,.0115),(.061,-.092,.009),(.069,-.109,.0088)],
        [(.03,.024,.022),(.057,.011,.016),(.076,-.008,.012),(.093,-.015,.0115)]]
    for finger in digits:
        for a,b,f in zip(finger,finger[1:],[.41,.67,1.]):
            capsule(a,b,f)
    # Forearm falls out of focus as it passes below the wired pane.
    capsule((-.007,.041,.03),(-.039,.142,.037),.19)
    capsule((-.031,.123,.046),(-.076,.246,.064),0.)
    for a,b,f in [
            ((-.019,-.018,.031),(.021,-.018,.025),.9),
            ((-.011,.009,.043),(.013,.012,.039),.37),
            ((-.011,.043,.031),(.014,.035,.026),.72),
            ((.022,.017,.03),(.017,.033,.029),.88)]:
        capsule(a,b,f)
    pinch=.42+.58*fade(.009,.038,np.hypot(x-.001,y+.001))
    skin=fog(rng,shape,12)*.00046+fog(rng,shape,3)*.00026
    touch*=pinch*fade(.102,.028,y)*(1.+.065*fog(rng,shape,13))
    # R maps a signed distance in metres, G the pressed skin, B a diffuse
    # penumbra and A the compressed wet boundary around each finger.
    silhouette=fade(-.001,.001,field+skin)
    rim=np.exp(-((field+skin-.0007)/.0027)**2)
    pack('impression',.5+8.*(field+skin),touch,gaussian_filter(silhouette,11.5),rim)


def surface():
    rng=np.random.default_rng(472)
    shape=(2048,1024)
    v,u=np.mgrid[:shape[0],:shape[1]].astype('float32')
    v/=shape[0]; u/=shape[1]
    coarse=fog(rng,shape,107)
    grain=fog(rng,shape,11,1.7)
    sand=fog(rng,shape,1)
    fade_run=fog(rng,shape,3,38)
    corrosion=fog(rng,shape,17)+.54*grain+.36*sand
    border=np.minimum.reduce([u,1-u,v*2.,(1-v)*2.])
    frame=np.maximum(abs(u-.5)-.388,abs(v-.266)*2.08-.407)
    dust=np.exp(-abs(frame)*38.)+np.exp(-border*36.)
    stress=.71*dust+.3*fade(.60,.92,v)+.18*coarse+.1*grain+.068*fade_run
    chips=fade(.902,1.49,stress+.273*corrosion)
    runs=np.exp(-((v-.474)*7.6)**2)*np.maximum(fade_run,0.)*fade(.08,.29,np.abs(u-.5))
    bruises=np.zeros(shape,dtype='float32')
    for a,b,rx,ry in [(.128,.495,.126,.093),(.842,.454,.109,.116),(.553,.737,.196,.134),(.195,.832,.144,.138),(.76,.793,.125,.048)]:
        bruises+=np.exp(-((u-a)/rx)**2-((v-b)/ry)**2)
    # Pin scratches, pointed taps from the ring of keys and scraping shoes.
    scratch=Image.new('L',(shape[1],shape[0]))
    d=ImageDraw.Draw(scratch)
    for i in range(1840):
        x,y=rng.uniform(0,shape[1]),rng.uniform(.362,1.)*shape[0]
        if i<380:
            x,y=rng.normal(123,61),rng.normal(1112,104)
        length=rng.exponential(6.)
        d.line(((x,y),(x+rng.normal(0,length),y+rng.normal(3,5))),fill=int(rng.integers(16,131)))
    scrape=np.asarray(scratch,dtype='float32')/255.
    color=1.-.029*runs+.135*coarse+.089*grain+.083*sand-.017*fade_run+.183*bruises-.39*dust
    iron=.355+.074*corrosion+.178*scrape
    warmth=fade(-1.16,1.34,corrosion)
    red=.294*color*(1.-chips)+iron*chips*(.56+.28*warmth)+.36*scrape
    green=.337*color*(1.-chips)+iron*chips*(.49+.014*warmth)+.31*scrape
    blue=.286*color*(1.-chips)+iron*chips*(.45-.132*warmth)+.28*scrape
    rough=.55+.12*grain+.08*sand-.172*bruises-.045*runs+.138*chips-.15*scrape
    pack('door_enamel',red,green,blue,rough)


def brass():
    """Dull, rubbed brass with the chrome worn through at screw heads."""
    rng=np.random.default_rng(7081)
    shape=(512,512)
    def speckle(width,height):
        seed=rng.standard_normal(shape,dtype='float32')
        field=gaussian_filter(seed,(height,width),mode='wrap')
        return field/max(field.std(),.0001)
    striae=speckle(12.,.34)
    tarnish=speckle(5.,5.)*.38+speckle(24.,17.)*.58
    pits=speckle(.74,.74)
    dark=fade(.442,1.68,tarnish+.26*pits)
    green=fade(1.124,2.176,tarnish+.28*pits)
    tooth=fade(1.71,2.68,pits)
    surface=.356+.02*striae+.046*tarnish-.087*dark+.023*pits-.102*tooth
    roughness=.408+.207*dark+.044*pits+.045*striae
    pack('threshold_brass',surface*1.68-.159*green,surface*1.305+.019*green,
        surface*.792+.045*green,roughness)


def endcap():
    """Stamped end of the road department's 4-drawer steel filing case."""
    from PIL import ImageFont
    rng=np.random.default_rng(9911)
    shape=(1536,320)
    v,u=np.mgrid[:shape[0],:shape[1]].astype('float32')
    dust=fog(rng,shape,3.)
    age=fog(rng,shape,59.)
    steel=fog(rng,shape,11.,3.9)
    abrade=fog(rng,shape,1.)
    edge=np.minimum.reduce((u,319.-u,v,1535.-v))
    oxide=fade(.746,1.77,np.exp(-edge/9.)+.14*age+.371*dust+.237*abrade)
    tint=.298+.021*age+.014*steel+.008*dust+.022*abrade
    # The cabinet's die leaves an uneven lip and three pairs of spot welds.
    inset=np.minimum.reduce((u-21.,298.-u,v-26.,1505.-v))
    tint+=.041*np.exp(-((inset-4.)/4.)**2)-.083*np.exp(-(inset/3.)**2)
    tint*=.67+.34*fade(0.,21.,edge)
    for x in (12.,307.):
        for y in (116.,741.,1425.):
            r=np.hypot(u-x,v-y)
            tint+=.061*np.exp(-((r-4.)/1.6)**2)-.072*np.exp(-((r-2.)/2.)**2)
    # One painted-over inventory sticker and the manila tape it left behind.
    ghost=np.minimum.reduce((u-48.,254.-u,v-461.-u*.046,541.+u*.046-v))
    stain=fade(-.3,1.3,ghost+1.28*dust)*.046
    tint+=stain-.042*np.exp(-((ghost+.7)/1.4)**2)
    scratches=Image.new('L',(shape[1],shape[0]))
    damage=ImageDraw.Draw(scratches)
    for i in range(640):
        x,y=rng.uniform(0,320),rng.uniform(0,1536)
        if i<191:y=rng.normal(1342,43)
        length=rng.exponential(5.)
        damage.line((x,y,x+rng.normal(0,length),y+rng.normal(2,4)),fill=int(rng.integers(21,190)))
    wear=np.asarray(scratches,dtype='float32')/255.
    chips=fade(.891,1.34,oxide*.79+wear*1.25+.164*abrade)
    rr=tint*1.026+.088*oxide+.171*chips+.11*wear+stain
    gg=tint*1.16-.117*oxide+.224*chips+.16*wear
    bb=tint*1.075-.152*oxide+.204*chips+.139*wear-stain
    profile=.546+.059*age+.072*steel-.048*abrade-.2*wear+.15*oxide-.21*chips
    # Riveted enamel plate on the upper shoulder. Ink shows through the wear.
    sign=Image.new('RGB',(320,1536),'black')
    d=ImageDraw.Draw(sign)
    d.rounded_rectangle((59,117,257,201),5,fill='#141e1d')
    d.rounded_rectangle((59,114,257,197),5,outline='#bcad8c',width=2,fill='#314439')
    d.line((64,161,252,161),fill='#ad9a76',width=2)
    def label(text,y,size):
        font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf',size)
        d.text((158,y),text,fill='#decfa4',font=font,anchor='mm')
    label('BELLWETHER',140,23)
    label('COUNTY   ROADS',178,16)
    for x in (69,247):
        d.ellipse((x-3,137,x+3,143),fill='#9b9074')
    plate=np.asarray(sign,dtype='float32')/255.
    mask=(plate[:,:,0]>.01)*(.9-.28*wear-.036*abrade)
    colors=[base*(1.-mask)+mask*plate[:,:,i] for i,base in enumerate((rr,gg,bb))]
    pack('file_end',*colors,profile-.112*mask)


def seepage():
    # x follows world X and z the length of the corridor.
    rng=np.random.default_rng(1187)
    shape=(2048,1024)
    v,u=np.mgrid[:shape[0],:shape[1]].astype('float32')
    x=(u/shape[1]-.5)*1.78
    z=4.*(1.+v/shape[0])
    coarse=fog(rng,shape,145)
    mid=fog(rng,shape,39)
    grit=fog(rng,shape,9)
    fine=fog(rng,shape,2)
    grains=fog(rng,shape,1)
    level=.125*coarse+.098*mid+.044*grit+.038*fine+.031*grains
    level+=.215+.31*fade(4.24,7.71,z)
    level+=.21*np.exp(-((x-.044*np.sin(z*3.1))/.305)**2)
    level+=.246*np.exp(-((x+.62)/.214)**2-((z-5.637)/.372)**2)
    channel=np.minimum(abs(np.mod(x,.3048)-.1524),abs(np.mod(z,.3048)-.1524))
    level+=.12*np.exp(-(channel/.0045)**2)
    # Islands of splashed water and small, low rings from the wet garment.
    drops=Image.new('L',(shape[1],shape[0]))
    d=ImageDraw.Draw(drops)
    for i in range(13100):
        x0,z0=rng.uniform(0,shape[1]),rng.uniform(0,shape[0])
        r=min(9.,.84+rng.exponential(.96))
        d.ellipse((x0-r,z0-r*.86,x0+r,z0+r*.86),fill=int(rng.integers(119,256)))
    beads=gaussian_filter(np.asarray(drops,dtype='float32')/255.,.63)
    height=.064*mid+.035*grit+.018*fine+.007*grains+.071*beads+.26*gaussian_filter(fade(.53,.637,level),3.)
    dz,dx=np.gradient(height)
    pack('seepage',.5+dx*4.7,.5+dz*5.1,level,beads)


if __name__=='__main__':
    hand()
    surface()
    brass()
    endcap()
    seepage()
