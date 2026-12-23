"""Lyle's work order as a picture of its own, for the corkboard at home. It is the
slip that hangs under Kit's mailbox, painted by the same hand, only finer.

    python tools/town/kit/order.py      writes game/town/papers/order.png
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image
sys.dont_write_bytecode = True
import yard_paint
from lot_kit import display

OUT = Path(__file__).resolve().parents[3]/"game/town/papers/order.png"

class Page:
	def place(self,name,paint,gain=1.,wrap=False):
		slope = paint.slopes(gain)			# Creases and waves, in soft light from above on the left.
		shade = np.clip(1.+.35*(slope[...,1]-slope[...,0]),.7,1.2)[...,None]
		# At home it has dried: paler than out there.
		page = np.clip(display(np.clip(paint.colour*1.45,0.,1.)*shade),0.,1.)
		OUT.parent.mkdir(parents=True,exist_ok=True)
		Image.fromarray(np.round(page*255).astype(np.uint8)).save(OUT,optimize=True)
		print(OUT.name,page.shape,OUT.stat().st_size//1024,"KB")

if __name__=="__main__": yard_paint.order(Page(),8000)
