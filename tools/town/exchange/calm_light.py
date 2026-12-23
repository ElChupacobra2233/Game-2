"""The light of the exchange: tools/kit/light.py, with one stray ray less.

What hangs a hand's breadth from the bulb is hundreds of times brighter than the room. A
single ray that finds it leaves a bright dot on a dark wall. Nothing gives back more than
CAP here. Called like the kit's: python tools/town/exchange/calm_light.py [--draft|--middle]"""
import sys
from importlib import util
from pathlib import Path
import numpy as np

CAP = 3.
KIT = Path(__file__).resolve().parents[2]/"kit"
sys.path.insert(0, str(KIT))
spec = util.spec_from_file_location("light", KIT/"light.py")
light = util.module_from_spec(spec)
sys.modules["light"] = light
spec.loader.exec_module(light)
give = light.Room.give


def calm(self, falls):
    lit = falls.reshape(len(falls), self.groups, 3)
    most = (lit@light.LUMA)[..., None]
    give(self, (lit*np.minimum(1, CAP/np.maximum(most, 1e-9))).reshape(falls.shape))


light.Room.give = calm

if __name__ == "__main__":
    doses = {"--draft": ("draft", light.DRAFT), "--middle": ("middle", light.MIDDLE)}
    name, dose = next((doses[a] for a in sys.argv[1:] if a in doses), ("fine", light.FINE))
    light.bake("exchange", dict(dose, name=name))
