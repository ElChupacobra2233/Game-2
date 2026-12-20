"""Use Blender's local BVH to bake short-range occlusion into console mouldings."""
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import numpy as np
from math import pi,sin,cos,sqrt
import sys

source, target = sys.argv[-2:]
data = np.load(source)
scene = BVHTree.FromPolygons(data['v'].tolist(),data['f'].tolist(),all_triangles=True)
# A Fibonacci sphere is sampled against the surface normal in world space.
rays = []
for i in range(32):
    y=(i+.5)/16-1
    r=sqrt(1-y*y)
    a=i*pi*(3-sqrt(5))
    rays.append(Vector((r*cos(a),y,r*sin(a))))
occlusion=[]
for vertex,normal in zip(data['v'].tolist(),data['n'].tolist()):
    n=Vector(normal)
    start=Vector(vertex)+n*.00072
    blocked=total=0.
    for ray in rays:
        dot=n.dot(ray)
        if dot>.02:
            total+=dot
            dist=scene.ray_cast(start,ray,.068)[3]
            if dist is not None:
                blocked+=dot*(1.-dist/.068)
    occlusion.append(blocked/max(total,.01))
np.save(target,np.array(occlusion))
