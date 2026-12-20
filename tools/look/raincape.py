"""Sew the dark county oilskin seen only through the dispatch camera.

Sections follow a figure bending from the hip. Each is (height, centre X,
centre Z, half width, half depth) in metres. Flat-fell seams sit on the
actual folded surfaces. The far side of the hood is a continuous blackout
lining. There is no reveal inside, even on the large return.
"""
from pathlib import Path
from math import pi
import sys
import numpy as np
from scipy.interpolate import PchipInterpolator

root=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(root/'tools/desk'))
from model import node, objects, surface, rope, joins, unit, write

OIL=('191e20','Oil')
SHELL=('141a1d','Oil')
LINING=('07090c','Felt')
WELT=('363737','Oil')
ROLL=('24282b','Oil')
SLEEVE=('202326','Oil')
RNG=np.random.default_rng(196506)

def stitch(points, size=.00168, textile=WELT):
    rope(points, size, textile, 7, 2)

def shoulder(pts):
    pts=np.asarray(pts,float).copy()
    y=pts[...,1]
    rise=np.clip((y-1.026)/.382,.0,1.)
    rise=rise*rise*(3.-2.*rise)
    pts[...,2]-=.034*rise
    pts[...,1]+=.086*rise
    return pts

def cut(sections, material=OIL, kind='body', count=88, rows=80, close=True, phase=0.):
    rows=np.linspace(0,len(sections)-1,rows)
    y,x,z,w,d=PchipInterpolator(np.arange(len(sections)),sections)(rows).T[:,:,None]
    if kind=='hood':
        w*=.827
        d*=.812
    p=rows[:,None]/rows[-1]
    a=np.linspace(.0,2*pi,count,endpoint=False)[None,:]
    sin,cos=np.sin,np.cos
    # Cut into the bias. Long channels break up at the elbows and neck.
    s=0.6*sin(5*a+2.7*p+phase)+0.3*cos(3*a+5*p)+.24*sin(3*a-1.4*p)
    pleats=sin(11*a+s-.8*p)+.56*sin(18*a+1.5*s+2*p)+.27*cos(28*a+1.2*s-p)
    tension=sin(7*a+6*p-1.)+.46*cos(10*a-10*p)
    wrinkle=.66*sin(25*a+13*p+2*s)+.38*sin(36*a-32*p)
    if kind=='hood':
        fold=(.0056*pleats*(1-p)+.0039*tension+.0022*wrinkle
              +.005*sin(27*p+2*sin(4*a)+5*s)*np.exp(-((p-.34)/.22)**2))
        # Dented crown and raised front lip.
        y=y+.008*s+.014*sin(a)*p-.012*np.exp(-((p-.884)/.119)**2)*cos(a)**12
    elif kind=='arm':
        arm=np.exp(-((p-.49)/.184)**2)
        crush=.012*arm*(sin(42*p+2*s+phase)+.49*cos(68*p+5*s))
        fold=.0034*pleats+.002*tension+.0018*wrinkle+crush
        y=y+.006*s
    elif kind=='body':
        fold=.012*pleats*(1-p)+.0051*wrinkle+.0045*tension
        fold+=.012*sin(31*p+sin(a+1)*3+2*s)*np.exp(-((p-.52)/.116)**2)
        y=y+.016*s*(1-p)+.008*cos(3*a)*p
    elif kind=='cape':
        y=y+.006*s+.03*cos(2*a)*(1-p)
        fold=.0054*pleats+.006*tension+.003*wrinkle+.004*sin(p*32+3*s)
    else: fold=.0013*tension
    fold=fold*np.clip(np.minimum(w,d)*17.,.0,1.)
    u=x+(w+fold)*cos(a)
    v=z+(d+fold)*sin(a)
    pts=np.stack((u,y+0.*u,v),-1)
    # Under load the shoulders hunch high. Keep the sleeve in its armhole
    # and the upper edge of the rain flap tucked under the hood facing.
    pts=shoulder(pts)
    along=np.gradient(pts,axis=0)
    across=np.roll(pts,-1,axis=1)-np.roll(pts,1,axis=1)
    n=unit(np.cross(along,across))
    assert np.isfinite(n).all() and (np.linalg.norm(n,axis=-1)>.98).all()
    faces=joins(len(pts),count)
    if close:
        fan=np.array([[0,i,i+1] for i in range(1,count-1)])
        faces=np.vstack((faces,fan,(len(pts)-1)*count+fan[:,::-1]))
    # Local metres keep the field scale constant over different pattern pieces.
    uv=np.stack((u+.42*v,y+0.*u+.27*v),-1)
    surface(pts,n,faces,material,uv)
    return pts+n*.0018

def roll(pts,row=0,size=.0026,material=ROLL):
    r=pts[row]
    stitch(np.vstack((r,r[0])),size,material)

def cape():
    with node('Oilskin'):
        shell=cut([
            (.31,0.,.033,.248,.195),(.328,0.,.033,.246,.193),
            (.477,-.019,.027,.251,.204),(.717,-.016,.019,.223,.183),
            (.886,.0,.009,.221,.172),(1.013,.016,-.022,.201,.157),
            (1.084,.013,-.062,.189,.148),(1.152,.012,-.119,.213,.168),
            (1.256,.007,-.195,.243,.186),(1.319,.0,-.272,.213,.168),
            (1.365,.0,-.306,.169,.154),(1.398,.0,-.346,.122,.131),
            (1.422,.0,-.351,.087,.092)],count=96,rows=81)
        roll(shell,0)
        for at in [7,23,25,41,70,72]:
            stitch(shell[:,at],.00137)
        # Storm flap and shoulder yoke. Its lower edge stands loose of the back.
        flap=cut([
            (1.135,.004,-.112,.245,.204),(1.152,.006,-.121,.248,.205),
            (1.254,.002,-.19,.275,.222),(1.317,.0,-.244,.269,.203),
            (1.352,.0,-.283,.253,.186),(1.392,.0,-.319,.193,.156),
            (1.411,.0,-.344,.101,.104)],ROLL,'cape',96,40)
        roll(flap,0,.0035,SHELL)
        roll(flap,1,.00108,WELT)
        for at in [2,46]:
            stitch(flap[:,at],.0023,ROLL)
        for side in (-1.,1.):
            sleeve=cut([
                (.637,side*.261,-.149,.066,.06),(.676,side*.255,-.157,.063,.058),
                (.754,side*.274,-.146,.079,.073),(.865,side*.269,-.157,.086,.079),
                (1.005,side*.281,-.155,.083,.079),(1.086,side*.266,-.185,.075,.085),
                (1.222,side*.225,-.222,.097,.119),(1.293,side*.215,-.247,.083,.105),
                (1.335,side*.203,-.262,.058,.083),
                (1.353,side*.188,-.273,.026,.025)],SLEEVE,'arm',48,59,phase=2*side)
            roll(sleeve,0,.0036,ROLL)
            roll(sleeve,4,.0016,SHELL)
            stitch(sleeve[:,5 if side>0 else 20],.00125)
            # Below the camera edge, black rubber gloves and sea boots.
            cut([(.492,side*.265,-.185,.023,.014),
                 (.518,side*.265,-.177,.035,.042),
                 (.582,side*.259,-.179,.04,.06),
                 (.617,side*.251,-.167,.038,.05),
                 (.711,side*.26,-.15,.037,.045)],LINING,'plain',24,19)
            offset=.15*side
            cut([(.021,side*.128,offset-.054,.067,.141),
                 (.06,side*.128,offset-.054,.066,.14),
                 (.108,side*.128,offset-.022,.057,.102),
                 (.154,side*.128,offset,.06,.071),
                 (.424,side*.134,offset,.069,.075),
                 (.544,side*.13,offset,.081,.073)],SHELL,'plain',24,17)
        # The hood hangs over a second layer of rubberised wool. The
        # front is angled into the desk so only a sliver of lining reads.
        cowl=cut([
            (1.289,.01,-.369,.139,.155),(1.313,.014,-.36,.149,.168),
            (1.367,.011,-.359,.154,.164),(1.427,.004,-.374,.143,.157),
            (1.479,.0,-.405,.137,.167),(1.534,-.011,-.436,.125,.163),
            (1.572,-.017,-.45,.112,.138),(1.607,-.021,-.448,.074,.09),
            (1.623,-.019,-.428,.036,.048),(1.626,-.018,-.417,.003,.006)],
            SHELL,'hood',76,58)
        roll(cowl,0,.0031,ROLL)
        for at in [9,17,21,29,48,66]:
            stitch(cowl[:-6,at],.00143,ROLL)
        roll(cowl,9,.0017,SHELL)
        # Heavy doubled folds under the jaw, with a recess that stays dark.
        chin=cut([
            (1.324,-.014,-.497,.06,.053),(1.366,-.012,-.528,.09,.062),
            (1.447,-.018,-.53,.092,.075),(1.49,-.021,-.538,.098,.079),
            (1.526,-.019,-.526,.079,.068),(1.555,-.011,-.5,.054,.041)],
            LINING,'plain',40,19)
        for at in [1,19]:
            stitch(chin[:,at],.0048,SHELL)
        # Short strings lie against the coat, with catches below the heavy hem.
        for side in (-1.,1.):
            stitch(shoulder([(side*.079,1.405,-.574),(side*.08,1.354,-.58),
                    (side*.086,1.268,-.565),(side*.085,1.238,-.562)]),.0024,SHELL)
    objects.pop('Stationery',None)
    write(root/'game/watch/oilskin.glb')

if __name__=='__main__':cape()
