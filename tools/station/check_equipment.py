"""Check the local receiver, return and lamp masks in fixed Godot views.

Capture 16:9 frames first via tools/station/inspect.gd in --force --bare mode.
Pass this tool the output folder. Pixel checks complement the logic tests.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image


def inspect(folder: Path):
    def read(name):
        image = Image.open(folder/f'{name}.png').convert('RGB')
        assert image.width*9 == image.height*16 and image.height >= 720, 'Use 16:9 at 720p or higher'
        return np.asarray(image.resize((1280,720), Image.Resampling.BOX), dtype='int16')

    idle = read('meter')
    service = read('meter_rx')
    beige = read('meter_tel')
    red = read('meter_red')
    out = read('meter_outage')
    # Axis-aligned crops at the printed plate in the fixed meter camera.
    points = [(576,208),(623,211),(678,215)]
    def indicators(frame):
        delta = (frame-idle).max(axis=2)
        return tuple(np.count_nonzero(delta[y-11:y+11,x-11:x+11]>95)>70 for x,y in points)

    assert indicators(service) == (True,True,False), 'RX and LOG should respond to a radio report'
    assert indicators(beige) == (False,True,True), 'LOG and TEL should respond to the beige line'
    assert not any(indicators(red)), 'The red phone registered in the local office'
    assert np.abs(red[40:252,456:861]-idle[40:252,456:861]).mean() < 1., 'The future changed the local repeater'
    digits = np.s_[55:150,530:698,0]
    assert np.count_nonzero(idle[digits]>185)>560, 'Frequency is too dark to read'
    assert np.count_nonzero(np.abs(idle[digits]-service[digits])>90)>170, 'The repeater stayed on WEATHER'
    assert np.count_nonzero(out[digits]>185)<8, 'The backlight survived loss of supply'
    bank = read('fluorescent').mean(axis=2)
    spent = read('fluorescent_outage').mean(axis=2)
    assert np.count_nonzero(bank>181)>21100, 'Fewer than three visible lamps'
    assert np.count_nonzero(spent>181)<12, 'The spent bank still shines in the outage'
    print('VHF readout, radio, both phones, mains outage and overhead return checked.')


if __name__ == '__main__':
    inspect(Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[2]/'build/station')
