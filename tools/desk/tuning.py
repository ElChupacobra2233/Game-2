"""Two opposing finger pads for Bellwether's VHF receiver.

Millimetres relative to the axis on the top of the black centre cap.
The knurled brass ring is 48.86 mm in diameter. The two pads make contact
at its outer edge, clear of the four silk-screened preset buttons.
Run skin_build.py afterwards. It puts the operator's own hand here.
"""
import numpy as np
from model import OUT,objects,write,rot_x,rot_y,rot_z
import press

BEND=(0.445,.74,-.74)
FRAME=np.array([[1.,0.,0.],[0.,0.,-1.],[0.,1.,0.]])@rot_y(BEND[0])@rot_z(BEND[1])@rot_x(BEND[2])
ORIGIN=np.array([28.,26.,42.])-FRAME@[67.,47.,-2.]
def joint(x,y,z,r):
    return [*((np.array([x,y,z])-ORIGIN)@FRAME),r]

DIGITS=[d.copy() for d in press.DIGITS]
DIGITS[0][3:]=np.array([
    joint(12.6,39.3,40.6,9.83),joint(-1.6,53.6,34.4,10.28),
    joint(-8.8,51.4,22.3,8.84),joint(-15.3,44.,13.,8.49),
    joint(-16.3,35.6,5.6,7.51),joint(-14.35,28.68,-1.43,7.91)])
DIGITS[4][3:]=np.array([
    joint(59.,5.5,57.8,15.35),joint(49.,-6.1,45.7,13.7),joint(37.7,-17.9,32.,12.28),
    joint(29.4,-26.9,18.5,11.09),joint(23.7,-28.9,8.5,10.26),
    joint(16.86,-29.49,-1.28,9.81)])
PLATES=press.PLATES[:]
PLATES[0]=(np.array([-.88,.71,.14])@FRAME,10.57,11.92)
PLATES[4]=(np.array([.349,-1.,.3])@FRAME,12.94,13.11)

def skin(draft=False):
    press.skin(draft,digits=DIGITS,plates=PLATES,pinching=True)

if __name__=='__main__':
    del objects["Stationery"]
    skin()
    write(OUT/"tuning.glb")
