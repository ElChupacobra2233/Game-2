"""A worn receiver under grazing light. Units on the coating sample are mm."""
from math import pi
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, zoom
from model import OUT

SPAN = 186
SIDE = 1024


def surface():
    """Lint trails, rub marks, skin oil and orange peel, stored independently."""
    rng = np.random.default_rng(19780903)
    def cast(scale):
        size = int(SIDE / scale)
        field = rng.standard_normal((size, size)).astype('f')
        field = gaussian_filter(field, 1.45, mode="wrap")
        field /= field.std()
        if scale > 1:
            field = zoom(field,scale,order=3,mode="grid-wrap",grid_mode=True)
        return field

    def layer():
        img = Image.new("L",(SIDE,SIDE))
        return img, ImageDraw.Draw(img)

    lint, lint_line = layer()
    cut, cut_line = layer()
    swirls, swipe = layer()

    def path(pen,pixels,tone,thickness=1):
        x,y = np.asarray(pixels).T * (SIDE / SPAN)
        for x0 in ([0,-SIDE] if x.max()>=SIDE else [0,SIDE] if x.min()<0 else [0]):
            for y0 in ([0,-SIDE] if y.max()>=SIDE else [0,SIDE] if y.min()<0 else [0]):
                pen.line(list(zip(x+x0,y+y0)),fill=int(tone),width=thickness)

    def axes(a):
        dx = np.array([np.cos(a),np.sin(a)])
        return dx,dx[::-1]*[-1.,1.]

    # Brushing the cloth leaves clusters of short fibres. The longer
    # threads turn back on themselves, some with a frayed split end.
    for i in range(294):
        anchor = rng.uniform(0.,SPAN,2)
        brush = rng.uniform(-pi,pi)
        for j in range(int(rng.integers(3,12))):
            start = anchor + rng.normal(0.,1.97,2)
            major,minor = axes(brush+rng.normal(0.,.94))
            length = min(2.98,rng.lognormal(-.83,.69))
            steps = np.linspace(.0,1.,10)[:,None]
            strand = start + major*steps*length
            arc = rng.normal(.0, .68)
            strand += minor*(np.sin(steps*pi)*arc*length*.36 + rng.normal(.0,.034,(10,1)))
            path(lint_line,strand,rng.integers(88,247),2 if length>.76 else 1)
            if length>.94:
                end = strand[-1]
                path(lint_line,[end,end-major*.27+minor*.29],138)
    # One or two long tracks from a hard object. Most are only visible
    # at a grazing angle. Later a parallel pair cuts through the enamel.
    for i in range(40):
        start = rng.uniform(0.,SPAN,2)
        major,minor = axes(rng.uniform(-.46,.87)+pi*.5*(i%4==2))
        length = rng.uniform(3.,27.)
        bow = rng.uniform(-.06,.05)
        for j in range(int(rng.integers(1,5))):
            t = np.linspace(-.75,rng.uniform(-.21,.75),20)[:,None]
            track = start + major*length*t
            track += minor*(.38*j+bow*length*t*t+rng.normal(0.,.048,t.shape))
            path(cut_line,track,rng.integers(57,212))
    # Partly wiped fingerprint loops alter the reflection, never the
    # printed artwork. These are parametric arcs, not biometric data.
    for i in range(52):
        center = rng.uniform(0.,SPAN,2)
        u,v = axes(rng.uniform(-pi,pi))
        roll = rng.uniform(.31,.97)
        for j in range(int(rng.integers(8,21))):
            width = 1.1+j*.436
            t = np.linspace(-roll*1.41,roll*2.8,35)[:,None]
            radial = np.cos(t)*u+np.sin(t)*v*1.43
            ridge = center+radial*width+u*(.094*np.sin(t*3.)-.19*width)
            path(swipe,ridge,81+65*np.cos(j*.2),1)

    def blur(img, radius):
        return gaussian_filter(np.asarray(img,dtype='f'),radius,mode='wrap')

    threads, tool, rub = blur(lint,.47),blur(cut,.51),blur(swirls,.68)
    pools, aged = cast(16), cast(8)
    peel, pips = cast(2), cast(1)
    # The enamel levels imperfectly near a corner. Coherent irregular
    # islands between the high spots retain a little polishing residue.
    bloom = np.maximum(.0,pips*.49+peel*.76+aged*.32+pools*.18-1.06)**2
    film = threads + np.minimum(1.,bloom)*66.
    score = tool + np.maximum(.0,peel*.46+aged*.64-1.33)*69.
    oil = 95.+pools*24.+aged*12.+rub
    height = 140.+peel*16.+pips*9.5+aged*11.-tool*.33+threads*.21
    rgba = np.dstack([film,score,oil,height])
    return np.clip(rgba,1.,255.).astype('uint8')


def make():
    Image.fromarray(surface()).save(OUT/'polish.png')


if __name__ == '__main__':
    make()
