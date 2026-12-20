"""Build Bellwether's north wall finishes from the seed below.

The wood, iron and plaster repeat on world coordinates. Each alpha channel
stores roughness. The dial and its hands are separate in the game.
"""
from math import sin, cos, pi
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import map_coordinates

OUT = Path(__file__).resolve().parents[2] / "game/world/finishes"
N = 1024
Y, X = np.mgrid[0:N,0:N].astype("float32") / N
rng = np.random.default_rng(971116)


def noise(h, w=None):
    cells = rng.standard_normal((h,w or h),dtype="float32")
    field = map_coordinates(cells, (Y*h,X*(w or h)), mode="grid-wrap", order=3)
    return field / field.std()


def rgb(base, shade):
    return np.array(base,dtype="float32")+shade[...,None]


def finish(name, color, roughness=None):
    if roughness is not None:
        color = np.dstack((color,roughness))
    pixels = np.clip(np.round(color),0,255).astype(np.uint8)
    Image.fromarray(pixels).save(OUT/(name+".png"), compress_level=8)


def boards():
    # Narrow fir boards alternate in cut, interrupted by a handful of
    # elliptical knots. Build the veneer in a distorted coordinate system.
    warp = X + .0032*noise(5,12)+.00058*noise(14,27)
    seam = (X*14)%1
    grain = noise(3,161)*.64+noise(4,82)*.17
    wood = np.zeros_like(X)
    knots = np.zeros_like(X)
    for x,y,r in [(.179,.41,.012),(.182,.78,.008),(.393,.09,.009),
                  (.546,.51,.013),(.816,.79,.014),(.954,.25,.008)]:
        dx,dy=(X-x)/r,(Y-y)/r
        d = np.hypot(dx,dy*.38)
        warp -= .0091*dx*np.exp(-d*d*.47)
        timber = np.hypot(dx,dy*.67)+.061*noise(47)
        knots += (17*np.cos(25*timber)+38)*np.exp(-timber*timber*1.42)
    bands = np.sin(2*pi*(warp*204 + grain*.33 + .016*noise(51)))
    wood += 8*noise(13,594)+4*noise(69,813)+3*noise(644)
    wood += 6*grain-13*(.5+.5*bands)**4 - knots
    wood += rng.uniform(-8,12,14)[(14*X).astype(int)]
    wood -= 37*np.exp(-np.minimum(seam,1.-seam)*66)
    wood += 18*np.exp(-abs(seam-.031)*141)
    varnish = noise(9,46)+.47*noise(214)
    scratches = noise(22,627)>.0
    broken = np.clip((varnish+noise(23,340)-2.6)*.8,0,1)*scratches
    color = rgb((111,72,43),wood)+broken[...,None]*(47,41,32)
    finish("fir",color,127+varnish*17+broken*81-.44*wood)


def plaster():
    stipple = .7*noise(512)+.51*noise(877)
    cloud = .82*noise(6)+.57*noise(16)
    patina = .68*noise(32)+.13*noise(154)+.17*noise(7,58)
    leaks = .7*noise(5,131)+noise(5,27)
    thin = np.maximum(0.,leaks+stipple*.33-.94)
    chalk = np.maximum(stipple-1.3,0)
    pits = np.maximum(0.,-stipple+.33*patina-1.56)
    color = rgb((111,119,82),cloud*5.3+stipple*5.2+patina*4.6-40*pits)
    color -= thin[...,None]*(4,8,11)
    color += chalk[...,None]*(29,22,19)
    # Fine alligator checking in isolated spots by the old window seals.
    crust = noise(21)+stipple*.16+cloud*.22
    flake = np.clip((crust-2.54)*1.8,0,1)
    color += flake[...,None]*(65,50,48)
    finish("moss",color,210+stipple*7+cloud*8+20*flake)


def iron():
    # Two generations of paint over dark steel with shallow vertical pocks.
    bumpy = .71*noise(64)+.51*noise(476)+.5*noise(22,411)
    chips = np.clip((bumpy+.51*noise(45)-2.29)*2.3,0,1)
    grain = noise(691)*6+noise(6,512)*4+noise(24)*4
    paint = rgb((46,43,36),grain)
    paint += chips[...,None]*(67,52,33)
    finish("transom",paint,116+13*bumpy+76*chips)


def dial():
    page = Image.new("RGB",(N,N),"#f0e1c2")
    ink = "#282016"
    d = ImageDraw.Draw(page)
    def font(size, name="SansCondensed"):
        return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVu"+name+".ttf",size)
    for i in range(60):
        a=2*pi*i/60
        h = i%5==0
        length = 26 if h else 13
        width = 9 if h else 5
        d.line((512+455*sin(a),512-455*cos(a),512+(455-length)*sin(a),512-(455-length)*cos(a)), ink,width)
        if h:
            d.text((512+364*sin(a),512-364*cos(a)),str(i//5 or 12),
                   font=font(108),anchor="mm",fill=ink)
    d.text((512,344),"R A I N I E R",font=font(17,"Serif"),fill="#635a43",anchor="mm")
    d.text((512,656),"E L E C T R I C",font=font(12),fill="#726045",anchor="mm")
    d.text((512,934),"M A D E   I N   U . S . A .",font=font(8),fill="#534732",anchor="mm")
    d.ellipse((488,488,536,536),outline="#513e22",width=3)
    fiber = noise(518)*2+noise(87)+noise(8)*1.8
    age = .84*noise(136)+.49*noise(484)+noise(42)*.38
    age = np.maximum(0,age-2.27)
    pigment = np.asarray(page,dtype="float32")+fiber[...,None]-age[...,None]*(29,42,54)
    r = 2*np.hypot(X-.494,Y-.492)
    occlusion = .22*r**5+.44*r**21+.061*np.exp(-r*r/.029)
    finish("rainier",pigment*(1.-occlusion[...,None]))


if __name__=="__main__":
    boards()
    plaster()
    iron()
    dial()
