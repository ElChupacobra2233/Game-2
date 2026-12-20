"""Apply the fingertip and nail checks to the second pose and its two contacts."""
from unittest import main
import numpy as np
import test_press
import tuning


class TuningStudy(test_press.FingertipStudy):
    digits = tuning.DIGITS

    @classmethod
    def setUpClass(cls):
        tuning.skin(True)
        cls.palm = tuning.objects["Grip"]["Palm"][0]
        cls.nails = tuning.objects["Grip"]["Nail"]

    def test_contact(self):
        # Depth is measured from the wheel face in mm. A compliant pad can
        # settle fractionally into the valleys of the knurled brass edge.
        x,y,z = ((self.palm[0]*1000.)@tuning.FRAME.T+tuning.ORIGIN).T
        r = np.hypot(x,y)
        self.assertGreater(z.min(),-13.)
        self.assertGreater(np.maximum(r-19.,z+1.5).min(),4.)
        gap = np.maximum(r-24.43,z+2.35)
        for side in [y<0.,y>0.]:
            self.assertAlmostEqual(gap[side].min(),0.,delta=.4)
            self.assertGreater(np.sum(gap[side]<.46),2)
        for nail in self.nails:
            x,y,z = ((nail[0]*1000.)@tuning.FRAME.T+tuning.ORIGIN).T
            self.assertGreater(np.hypot(x,y).min(),32.)


if __name__ == "__main__":
    main()
