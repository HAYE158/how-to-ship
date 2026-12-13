"""Read-only comparison of v2 and v3 in Blender, with a common horizontal mask."""
from pathlib import Path
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

source = Path(bpy.data.filepath)
assert source.name == 'lagoon_island_v3.blend'
mesh = bpy.data.objects['Terrain'].data
with bpy.data.libraries.load(str(source.with_name('lagoon_island_v2.blend')),link=False) as (_,dest):
    dest.objects = ['Terrain']


def grid(mesh):
    tree = BVHTree.FromPolygons([v.co[:] for v in mesh.vertices],[f.vertices[:] for f in mesh.polygons])
    def hit(x,z):
        p=tree.ray_cast((x,-z,50),(0,0,-1))[0]
        return p.z if p else -16.
    return np.array([[hit(x,z) for x in range(-139,140)] for z in range(-110,110)])


def residue(h):
    adjacent = sum(np.roll(h, offset, axis) for axis in (0,1) for offset in (-1,1))
    return np.abs(h-adjacent*.25)


z,x=np.mgrid[-110:110,-139:140]
before,after=grid(dest.objects[0].data),grid(mesh)
for zone,area in [('inner',np.hypot(x,z)<46),('outer',np.hypot(x,z)>65)]:
    mask=area & (abs(before)<1.2) & (np.hypot(x+30.4,z)>13)
    results=[residue(h)[mask].mean() for h in (before,after)]
    print('COAST', zone, mask.sum(), *results)
    assert results[1]<results[0]
