"""Builds the car that Vega drives past the station, for game/storm/patrol.gd.

The same sedan as the one in the lot (car_sedan.py), off the same sheets, with
fewer triangles because she never comes nearer than fifty metres. It is one draw.
UV2.x tells what a face belongs to, in eighths: paint 0, a pane 1, tail lamp 2,
corner lamp 3, head lamp 4, beacon red 5 or blue 6, something that turns 7.

    game/storm/car_patrol.glb
"""
import sys
import numpy as np
sys.dont_write_bytecode = True
from lot_kit import STORM
from car_shop import *
from car_sedan import Car,sheets

PART = dict(Body=0,Glass=1,Tail=2,Marker=3,Headlamp=4,Beacon=5)
WHEEL = 7


def main():
    s = sheets()
    car = Car(s,.30)
    car.metal(); car.fittings(); car.bar()
    # Her wheels turn, so they are a part of their own.
    body,car.part["Body"] = car.part["Body"],Works(s)
    car.wheels()
    wheels,car.part["Body"] = car.part["Body"],body
    car.part["Wheels"] = wheels
    car.light([None],pose((0.,0.,0.),0.),0.)
    whole = Works(s)
    for name,m in car.part.items():
        kind = WHEEL if name=="Wheels" else PART[name]
        cols = [np.vstack(c) for c in m.cols]
        cols[5] = cols[5].copy()
        cols[5][:,0] = kind/8.
        if name=="Beacon": cols[5][:,0] = np.where(cols[0][:,0]>0.,5.,6.)/8.
        whole.faces.append(np.vstack(m.faces)+whole.count)
        for a,b in zip(whole.cols,cols): a.append(b)
        whole.count += m.count
    ship(STORM/"car_patrol.glb",[("CountyPatrol",[("Unit",whole,None)])])


if __name__=="__main__": main()
