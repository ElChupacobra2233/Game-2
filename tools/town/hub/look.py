"""Several pictures of build/hub on one: python3 tools/town/hub/look.py OUT A B C D"""
import sys
from PIL import Image
pics = [Image.open(f"build/hub/{n}.png").convert("RGB") for n in sys.argv[2:]]
w, h = pics[0].size
o = Image.new("RGB", (w*2, h*((len(pics)+1)//2)))
for i, p in enumerate(pics): o.paste(p, (w*(i % 2), h*(i//2)))
o.save(f"build/hub/{sys.argv[1]}.png")
