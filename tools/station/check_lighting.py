"""Fast checks for the room-space visibility bake. No rendering required."""
import numpy as np
from PIL import Image
from bake import FINISHES, transport


def check():
    # A clear path stays visible even when a light sits close to a corner.
    empty=np.zeros((23,17,15),dtype='float32')
    clear=transport(empty,np.array([1,3,12]))
    assert np.allclose(clear,1.,atol=1.e-5)
    # A board between lamp and wall ought to leave the near face lit and
    # throw the far face into shadow on every axis, in either direction.
    for axis in range(3):
        for direction in [-1,1]:
            barrier=np.zeros((23,23,23),dtype='float32')
            np.moveaxis(barrier,axis,0)[11,4:19,4:19]=1.
            source=np.array([11,11,11])
            source[axis]-=7*direction
            lit=transport(barrier,source)
            on_axis=np.moveaxis(lit,axis,0)
            assert on_axis[11,11,11]>.98
            assert on_axis[11+direction*6,11,11]<.18
            assert on_axis[11+direction,1,1]>.93
            assert np.allclose(lit,np.flip(lit,axis=(axis+1)%3),atol=1.e-4)
    texture=np.asarray(Image.open(FINISHES/'contact_volume.png'))
    assert texture.shape==(2560,3456,3)
    # R contains ambient contact, G contains work lights, B is standby.
    field=texture.reshape(8,320,12,288,3).transpose(0,2,1,3,4).reshape(96,320,288,3)
    assert all(int(np.ptp(field[:,:,:,k]))>78 for k in range(3))
    assert np.count_nonzero(np.abs(field[...,1].astype('int16')-field[...,2])>18)>5000
    # The annex uses X coordinates beyond the former room boundary.
    assert int(np.ptp(field[:,194:285,259:,0]))>70
    print('Light transport checks passed. Packed room field shape',field.shape)


if __name__=='__main__':
    check()
