"""Run with Blender on lagoon_island.blend. Write only the refined copy and staging data."""
from pathlib import Path
import json
import sys
import math
import random
from math import sin, cos, tau, pi
import bpy
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
import numpy as np

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.dont_write_bytecode = True
import highlands as high
import grotto
import exploration
import voyage
source = Path(bpy.data.filepath)
assert source.name == 'lagoon_island.blend'
stage = root / '.checks/lagoon'
stage.mkdir(exist_ok=True, parents=True)
d = bpy.data
rng = random.Random(1374)
rand = rng.uniform
detail = d.collections.new('Lagoon • Shoreline')
bpy.context.scene.collection.children.link(detail)
library = d.collections.new('Lagoon • Groundcover')
bpy.context.scene.collection.children.link(library)
terrain = d.objects['Terrain']
geo = terrain.data
path_weights = high.sculpt(geo)
grotto.soften(geo)
bvh = BVHTree.FromPolygons([v.co[:] for v in geo.vertices],
                            [f.vertices[:] for f in geo.polygons], all_triangles=True)


def ground(x, y):
    p, normal, _, _ = bvh.ray_cast((x, y, 45), (0, 0, -1))
    return (p.z, normal.z) if p else (-25, 0)


high.plan_grove(ground,grotto.waterway)


def place(mesh, xyz, angle=0, scale=1, collection=detail):
    obj = d.objects.new(mesh.name, mesh)
    collection.objects.link(obj)
    obj.location = xyz
    obj.rotation_euler.z = angle
    obj.scale = (scale,) * 3 if isinstance(scale, (int, float)) else scale
    return obj


def paint(name, color):
    mat = d.materials.new(name)
    mat.diffuse_color = (*color, 1)
    node = mat.node_tree.nodes.get('Principled BSDF')
    node.inputs['Base Color'].default_value = (*color, 1)
    node.inputs['Roughness'].default_value = .86
    return mat


reed = paint('Reed', (.24, .41, .068))
lime = paint('Lime', (.49, .61, .095))
sage = paint('Sage', (.056, .275, .104))
teal = paint('Sea glass', (.012, .30, .32))
cream = paint('Canvas', (.95, .76, .46))
rust = paint('Vermilion', (.85, .12, .045))
gold = paint('Marigold', (.99, .51, .053))
wood = d.materials['P3_Wood']
cedar = d.materials['P3_WoodLight']
dark = d.materials['P3_WoodDark']
rope = d.materials['P3_Rope']


class Model:
    def __init__(self):
        self.verts, self.faces, self.mats = [], [], []

    def face(self, points, mat):
        self.faces.append(list(range(len(self.verts), len(self.verts)+len(points))))
        self.verts.extend(points)
        self.mats.append(mat)

    def rod(self, a, b, radius, mat, n=7, taper=1):
        a, b = Vector(a), Vector(b)
        q = (b-a).to_track_quat('Z', 'Y')
        ring = [q @ Vector((radius*cos(tau*i/n), radius*sin(tau*i/n), 0)) for i in range(n)]
        self.face([a+v for v in reversed(ring)], mat)
        self.face([b+v*taper for v in ring], mat)
        for i, v in enumerate(ring):
            u = ring[i-1]
            self.face([a+u, a+v, b+v*taper, b+u*taper], mat)

    def box(self, origin, half, mat, yaw=0, pitch=0):
        rot = Matrix.Rotation(yaw, 3, 'Z') @ Matrix.Rotation(pitch, 3, 'Y')
        x, y, z = half
        pts = [Vector(origin)+rot @ Vector((a*x, b*y, c*z)) for c in (-1, 1)
               for a, b in ((-1,-1),(1,-1),(1,1),(-1,1))]
        for face in ((0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)):
            self.face([pts[i] for i in face], mat)

    def mesh(self, name):
        mesh = d.meshes.new(name)
        mesh.from_pydata(self.verts, [], self.faces)
        mats = list(dict.fromkeys(self.mats))
        for mat in mats:
            mesh.materials.append(mat)
        for face, mat in zip(mesh.polygons, self.mats):
            face.material_index = mats.index(mat)
        mesh.update()
        return mesh


# Scattered leaf rosettes have a defined rib so they catch sunlight from both sides.
def rosette(name, n, length, width, height, colors, flowers=False):
    plant = Model()
    for i in range(n):
        a = i*2.4 + rand(-.35, .35)
        f = Vector((cos(a), sin(a), 0))
        v = Vector((-sin(a), cos(a), 0))
        k = rand(.47, 1.10)
        base = f * rand(.01, .1) - Vector((0, 0, .055))
        rib = base + f*(length*.42*k) + Vector((0, 0, height*.75*k))
        tip = base + f*(length*k) + Vector((0, 0, height*rand(.52, 1.25)*k))
        for side in (-1, 1):
            edge = rib + v*(width*side*k) - Vector((0, 0, width*.45*k))
            points = [base, rib, edge] if side == 1 else [base, edge, rib]
            top = [rib, tip, edge] if side == 1 else [rib, edge, tip]
            plant.face(points, colors[0])
            plant.face(top, rng.choice(colors))
    if flowers:
        for i in range(3):
            x, y, z = rand(-.24,.24), rand(-.21,.21), rand(.28,.5)
            plant.rod((0,0,-.02), (x,y,z), .012, sage, 4)
            for j in range(5):
                a = j*tau/5
                plant.face([(x,y,z), (x+.063*cos(a-.5),y+.063*sin(a-.5),z+.022),
                            (x+.105*cos(a),y+.105*sin(a),z+.038),
                            (x+.063*cos(a+.5),y+.063*sin(a+.5),z+.022)], gold if i else cream)
    return plant.mesh(name)


high.replace_prototypes(Model,paint)
grass = high.meadow(Model, [sage,reed,reed,lime])
fern = rosette('Agave', 13, .59, .13, .76, [sage, reed])
blossom = rosette('Daisies', 8, .34, .074, .25, [sage, reed], True)
pebbles = Model()
for i in range(5):
    x, y, r = rand(-.55,.55), rand(-.32,.32), rand(.035,.18)
    pebbles.rod((x,y,-.09), (x+r*.12,y,r*.46), r,
                rng.choice((d.materials['P3_Rock3'], rope, cream)), 6, .66)
shingle = pebbles.mesh('Shingle')
for _ in range(10500):
    x, y = rand(-132, 126), rand(-95, 106)
    z, up = ground(x, y)
    if z < .09 or up < .79 or (25 < x < 54 and -9 < y < 19):
        continue
    patch = sin(x*.51+y*.08) + cos(y*.77) + .6*sin((x-y)*1.2)
    if z < 1.52:
        if patch < 1.2:
            continue
        mesh = shingle
    elif patch > -.2:
        mesh = rng.choices([grass, fern, blossom], [6, 2, 1])[0]
    else:
        continue
    for j in range(rng.randint(1, 4)):
        u, v = x+rand(-.95,.95), y+rand(-.95,.95)
        h, nz = ground(u, v)
        if h > .04 and nz > .77 and not high.in_clearing(u,v):
            place(mesh, (u, v, h-.015), rand(0, tau), rand(.54,1.52), library)

# Frame the approach without blocking the gap between hut, benches and pier.
for x, y, count in [(26,15,17),(32,18,25),(33,13,8),(27,11,8),(35,5.7,8),
                    (33,3,5),(41,13,12),(42,17,22),(50,12,23),(51,4,10),
                    (53,1,12),(48,-3,9),(54,-7,15),(24,6,9),(38,20,15)]:
    for j in range(count):
        u, v = x+rand(-1.4,1.4), y+rand(-1.1,1.1)
        if high.in_clearing(u,v):
            continue
        z, _ = ground(u,v)
        place(rng.choice([grass, fern, blossom, grass]), (u,v,z-.025),
              rand(0,tau), rand(.46,1.19), library)
for _ in range(86):
    x, y = rand(22,55), rand(-12,6)
    z, _ = ground(x,y)
    if .13 < z < .94:
        place(shingle, (x,y,z-.018), rand(0,tau), rand(.55,1.1), library)

place(d.objects['P_Bench_i'].data, (37.0,10.65,ground(37,10.65)[0]-.03), -.74,.91)
# End grain and tied lashings on all four seats. Fit the timber into the ground by 5 cm.
ties = Model()
for side in (-1,1):
    end = side*1.30
    ties.rod((end,0,.3),(end+side*.01,0,.3),.224,cedar,8)
    ties.rod((end+side*.01,0,.3),(end+side*.018,0,.3),.147,wood,8)
    for i in range(3):
        start=side*(.865 + .052*i)
        ties.rod((start,0,.30),(start+side*.043,0,.30),.307,rope,9)
ties_mesh = ties.mesh('SeatDetails')
for bench in list(detail.objects)+list(d.collections['Props'].objects):
    if bench.data == d.objects['P_Bench_i'].data:
        bench.location.z = ground(*bench.location.xy)[0]-.05
        place(ties_mesh,bench.location,bench.rotation_euler.z,tuple(bench.scale))
for i in ('P_Crate_i', 'P_Crate_i.001','P_Crate_i.002','P_Crate_i.003','P_Crate_i.004'):
    obj = d.objects[i]
    obj.location.z = ground(*obj.location.xy)[0] + (.83 if i.endswith('004') else -.064)

# A slatted landing bridges the step between the pier's first plank and the sand.
pier = d.objects['P_Pier_i']
ramp = Model()
for i in range(9):
    ramp.box((-.19-i*.36,0,.009-i*.038), (.173,1.47,.066), wood if i%3 else cedar, pitch=-.105)
for y in (-1.2,1.2):
    ramp.box((-1.6,y,-.28),(1.64,.092,.124), dark, pitch=-.105)
place(ramp.mesh('Landing'), pier.location, pier.rotation_euler.z)
port = Model()
flags = Model()


def garland(a, b, n, drop):
    def anchor(t):
        return Vector(a).lerp(Vector(b), t) - Vector((0,0,sin(pi*t)*drop))
    for i in range(n):
        left, right = anchor(i/n), anchor((i+1)/n)
        port.rod(left, right,.021,rope,5)
        tip = (left+right)/2 + Vector((.035,-.08,-.47 - .07*sin(i*2)))
        flags.face([left.lerp(right,.13),right.lerp(left,.13),tip], [rust,cream,teal,gold][i%4])


for x,y,h in [(27,11.35,4.71),(35,11.6,4.98),(49,-5.95,4.6),(53,-8.1,4.54)]:
    port.rod((x,y,ground(x,y)[0]-.25),(x,y,h+.19),.098,wood,8,.78)
    for k in range(3):
        port.rod((x,y,h-.15+k*.065),(x,y,h-.10+k*.065),.105,rope,8)
    port.rod((x,y,h+.13),(x,y,h+.28),.103,teal,8)
garland((27,11.35,4.71),(35,11.6,4.98),13,.73)
garland((49,-5.95,4.6),(53,-8.1,4.54),8,.44)
place(port.mesh('Rigging'), (0,0,0))
place(flags.mesh('Pennants'), (0,0,0))
# Shade the hut doorway with a scalloped canvas awning.
hut = d.objects['P_Hut_i']
porch = Model()
for i in range(4):
    porch.box((0,-2.37-i*.32,.38-.056*i), (1.15,.152,.087), cedar if i%2 else wood)
for side in (-1,1):
    porch.rod((side*1.62,-2.72,.05),(side*1.62,-2.72,2.83),.073,wood)
    for j in range(2):
        porch.rod((side*1.62,-2.72,2.33+j*.08),(side*1.62,-2.72,2.39+j*.08),.089,rope)
for i in range(9):
    x = (i-4)*.406
    mat = teal if i%2==0 else cream
    porch.face([(x-.203,-1.72,3.16),(x-.203,-2.96,2.65),
                (x+.203,-2.96,2.65),(x+.203,-1.72,3.16)],mat)
    porch.face([(x-.203,-2.96,2.65),(x-.17,-2.96,2.46),(x,-2.96,2.38),
                (x+.17,-2.96,2.46),(x+.203,-2.96,2.65)], mat)
place(porch.mesh('Porch'),hut.location,hut.rotation_euler.z)

# Restore ground contact on the actual triangulated surface rather than a height function.
# Keep each coral close to its source, but favour submerged shelves over cliffs and beaches.
for ob in sorted(d.collections['Scatter'].objects,key=lambda o:o.name):
    x,y = ob.location.xy
    z, slope = ground(x,y)
    if ob.name.startswith('P_Coral'):
        candidates = []
        for i in range(1, 55):
            for j in range(20):
                angle = tau*(j/20+.032*i)
                u,v = x+cos(angle)*i*.56, y+sin(angle)*i*.56
                h,n = ground(u,v)
                if -2.12 < h < -.96 and n > .6 and not (30<u<50 and -20<v<-8):
                    candidates.append((abs(h+1.31)+.02*i,u,v,h))
            if len(candidates)>6:
                break
        if candidates:
            _,x,y,z = min(candidates)
        ob.location = (x,y,z-.103)
        ob.scale *= min(.68, (-z+rand(.02,.46))/max(.1,ob.dimensions.z))
    elif ob.name.startswith('P_Rock'):
        ob.location.z = z - ob.dimensions.z*(.27 if slope < .72 else .13)
        if z < -1.2:
            ob.scale.z *= min(1.65, 1+(-z-1.2)*.36)
    elif ob.name.startswith(('P_Tree','P_Bush','P_Palm')):
        ob.location.z = min(ob.location.z, z-.17)

# Rope-bound boxes and mooring lanterns pick out the jetty at walking height.
kit = Model()
for x,y in [(1.32,-1.52),(1.32,1.52),(18.24,-1.52),(18.24,1.52)]:
    kit.rod((x,y,-1),(x,y,1.05),.115,dark)
    kit.rod((x,y,.49),(x,y,.73),.139,rope)
    kit.rod((x,y,1.02),(x,y,1.14),.235,teal,6)
    kit.rod((x,y,1.14),(x,y,1.47),.144,cream,6)
    kit.rod((x,y,1.47),(x,y,1.64),.259,teal,6,.24)
    for a in (0,pi/2,pi,3*pi/2):
        dx,dy=.145*cos(a),.145*sin(a)
        kit.rod((x+dx,y+dy,1.12),(x+dx,y+dy,1.48),.018,dark,4)
for x,y in [(3.6,-1.1),(4.42,-1.15),(16.9,1.02)]:
    kit.box((x,y,.38),(.37,.35,.30),cedar)
    for k in [-.21,.21]:
        kit.box((x+k,y,.38),(.045,.36,.314),rope)
    for k in [-.25,.25]:
        kit.box((x,y,.38+k),(.377,.364,.046),dark)
place(kit.mesh('Moorings'),pier.location,pier.rotation_euler.z)

# The distant offshore silhouettes form a second, cooler plane behind the arch.
islets = Model()
slate = paint('Basalt',(.107,.201,.24))
mist = paint('Moss',(.167,.305,.222))
for x,y,h,w in [(-425,197,45,82),(-389,248,66,56),(-460,292,29,63),
                (340,147,32,43),(370,115,56,66),(422,141,39,44),
                (88,-462,25,46),(139,-480,45,39),(-95,445,43,66),(-144,480,31,61)]:
    for i in range(10):
        dx,dy = x+rand(-w,w), y+rand(-w*.6,w*.6)
        k = rand(.31,.93)*(1-.6*abs(dx-x)/w)
        r = w*rand(.39,.81)
        tip = dx+rand(-.17,.17)*r
        islets.rod((tip,dy,-9),(tip,dy,h*k),r,slate,7,.32)
        islets.rod((tip,dy,h*k-1),(tip,dy,h*k+rand(3,11)),r*.34,mist,7,.31)
place(islets.mesh('OuterIslets'),(0,0,0))

# A torn triangle of sail remains on the wreck.
wreck = d.objects['P_Wreck_i']
old_sail = Model()
old_sail.face([(.0,.0,4.63),(-.4,.0,1.76),(-3.7,.0,1.25)],cream)
old_sail.face([(.0,.0,4.65),(-3.7,.0,1.25),(-3.89,.0,1.49)],rust)
place(old_sail.mesh('Salvage'),wreck.location,wreck.rotation_euler.z).rotation_euler=wreck.rotation_euler
cairn = d.objects['P_Rock1'].data.copy()
cairn.name='Cairn'
high.dress_hill(Model,place,ground,library,grass,fern,blossom,[cairn],paint)
voyage.clear_ridge()
harvest,fruit,sockets = grotto.ecology(Model,place,paint,ground,library,blossom,fern)
exploration.shelf(geo,library)
surface_height=voyage.reshape(geo,library)
grotto.bake_harvest(harvest,fruit,sockets,place,stage)
geo,path_weights = grotto.carve(terrain,paint)
grotto.flow(Model,place,paint)
grotto.vault_details(Model,place,paint,library,fern)
exploration.dress(Model,place,paint,ground,library,harvest,fern)
voyage.dress(Model,place,paint,library,harvest,surface_height)
bpy.context.view_layer.update()

# Build a portable staging buffer. Positions and instance axes both use (x,z,-y).
# Mesh colors are linear. The first texture coordinate encodes the shading family.
basis = Matrix(((1,0,0,0),(0,0,1,0),(0,-1,0,0),(0,0,0,1)))
groups = {}
out = open(stage/'island.bin','wb')


def write_block(data):
    offset = out.tell()
    out.write(data.tobytes())
    return [offset, out.tell()-offset]


def axis(ary):
    return ary[:,[0,2,1]] * np.array([1,1,-1],dtype='f')


def terrain_gradients(mesh,ids,corners,inside,colors,faces):
    # Average shared corners by area, keeping the two sides of each cave rim
    # independent. A single diffusion pass softens isolated biome triangles.
    normal=np.empty_like(faces)
    polygons=ids.reshape(-1,3)
    size=len(mesh.vertices)
    area=np.empty(len(mesh.loop_triangles),'f')
    mesh.loop_triangles.foreach_get('area',area)
    for material in (0,1):
        mask=np.repeat(inside==material,3)
        keys=ids[mask]
        weights=np.repeat(np.clip(area[inside==material],.002,3.),3)
        total=np.maximum(np.bincount(keys,weights,minlength=size),1.e-8)
        def average(values):
            return np.stack([np.bincount(keys,w*weights,minlength=size)/total for w in values.T],axis=1)
        normals=average(faces[mask])
        normals/=np.maximum(1.e-7,np.linalg.norm(normals,axis=1,keepdims=True))
        normal[mask]=normals[keys]
        if material==0:
            base=average(colors[mask,:3])
            around=base[polygons[inside==0]].mean(axis=1)
            base=.46*base+.54*average(np.repeat(around,3,axis=0))
            colors[mask,:3]=base[keys]
        else:
            colors[mask]=(.154,.198,.218,1)
    original=np.empty_like(colors)
    original[corners]=colors
    mesh.color_attributes['Col'].data.foreach_set('color',original.ravel())
    mesh.polygons.foreach_set('use_smooth',np.ones(len(mesh.polygons),dtype=bool))
    return normal


def convert(mesh):
    mesh.calc_loop_triangles()
    count = len(mesh.loop_triangles)
    ids = np.empty(count*3, 'i')
    mesh.loop_triangles.foreach_get('vertices',ids)
    # Godot front faces are clockwise.
    order = np.arange(count*3).reshape((-1,3))[:,[0,2,1]].flatten()
    xyz = np.empty(len(mesh.vertices)*3,'f')
    mesh.vertices.foreach_get('co',xyz)
    xyz = xyz.reshape(-1,3)[ids]
    normals = np.empty(count*3, 'f')
    mesh.loop_triangles.foreach_get('normal', normals)
    normals = np.repeat(normals.reshape(-1,3),3,axis=0)
    uv = np.zeros((count*3,2),'f')
    if mesh == geo:
        colors = np.zeros((count*3,4),'f')
        corners=np.empty(count*3,'i')
        mesh.loop_triangles.foreach_get('loops',corners)
        original_colors=np.empty((len(mesh.loops),4),'f')
        geo.color_attributes['Col'].data.foreach_get('color',original_colors.ravel())
        colors=original_colors[corners]
        uv[:,0] = 1
        uv[:,1] = path_weights[ids]
        inside=np.empty(count,'i')
        mesh.loop_triangles.foreach_get('material_index',inside)
        vault=np.repeat(inside==1,3)
        uv[vault,0]=9
        normals=terrain_gradients(mesh,ids,corners,inside,colors,normals)
        # Bake soft grounding under foliage, seats and crates into the sand.
        shade = np.ones(len(geo.vertices),'f')
        positions = np.array([v.co.xy[:] for v in geo.vertices],dtype='f')
        for obj in list(d.collections['Scatter'].objects)+list(d.collections['Props'].objects)+list(detail.objects):
            if obj.location.z < .05 or obj.type != 'MESH' or 'Pier' in obj.name:
                continue
            radius = min(4,max(obj.dimensions.x,obj.dimensions.y)*.53)
            if radius < .1:
                continue
            delta = positions - np.array(obj.location.xy[:],dtype='f')
            dist = (delta[:,0]**2+delta[:,1]**2) / radius**2
            shade *= 1-.27*np.exp(-dist*1.4)
        colors[:,:3] *= np.maximum(.50,shade[ids,None])
    else:
        indices = np.empty(count, 'i')
        mesh.loop_triangles.foreach_get('material_index', indices)
        indices = np.repeat(indices,3)
        colors = np.ones((count*3,4),'f')
        for k, material in enumerate(mesh.materials):
            tag = material.name.removeprefix('P3_')
            sel = indices==k
            colors[sel,:3] = material.diffuse_color[:3]
            if tag.startswith(('Frond','Leaf','Bush')) or tag in ('Lime','Reed','Sage','Marigold'):
                uv[sel,0] = 2
                uv[sel,1] = np.clip(xyz[sel,2] / max(.15,xyz[:,2].max()),0,1)
            if tag.startswith(('Wood','Roof','Trunk','Bark','Rope')):
                uv[sel,0] = 3
            if tag.startswith('Fire'):
                uv[sel,0] = 4
            if tag.startswith('Rock') or tag in ('Earth','GrassCap'):
                uv[sel,0] = 6
            if mesh.name in ('SpringShale','Calcite') and tag.startswith('Rock'):
                uv[sel,0] = 9
            if tag.startswith('Leaf'):
                uv[sel,0] = 7
            if tag.startswith('Frond'):
                uv[sel,0] = 8
            if mesh.name == 'RidgeRibbon':
                uv[sel,0] = 5
                uv[sel,1] = np.clip(-xyz[sel,0]*.47,0,1)
            if mesh.name == 'Pennants':
                uv[sel,0] = 5
                uv[sel,1] = np.tile([0.,0.,1.], count)[sel]
            if mesh.name == 'BadgerPennant':
                uv[sel,0] = 5
                uv[sel,1] = np.clip((3.-xyz[sel,2])*.5,0,1)
    return [write_block(data[order]) for data in (axis(xyz),axis(normals),colors,uv)]


def include(o, batch):
    if o.type != 'MESH':
        return
    name = o.data.name
    if name not in groups:
        groups[name] = dict(buffers=convert(o.data), category=batch, instances=[])
    mat = basis @ o.matrix_world @ basis.transposed()
    groups[name]['instances'].append([o.name, [n for i in range(4) for n in mat.col[i][:3]]])


include(terrain, 'terrain')
for col, batch in [(d.collections['Props'],'prop'),(detail,'prop'),
                   (d.collections['Scatter'],'scatter'),(library,'groundcover'),(harvest,'food')]:
    for obj in sorted(col.objects,key=lambda o:o.name):
        include(obj, batch)
assert sum(len(g['instances']) for g in groups.values() if g['category']=='scatter') == 984
sites=json.loads((stage/'sites.json').read_text(encoding='utf8'))
for category,prefix,expected in [(-1,'WildHedge',60),(0,'BerryHedge',30),(1,'P_Palm',15),(2,'P_TreeFruit',18)]:
    plants=[s for s in sites if s['type']==category]
    bases=[row[1][9:12] for key,g in groups.items() if key.startswith(prefix) for row in g['instances']]
    assert len(plants)==expected
    for site in plants:
        assert bool(site['points'])==(category>=0)
        assert sum(math.dist(site['base'],p)<.002 for p in bases)==1, site['base']
print('ALIGNED',len(sites),'plant origins within 2 mm')
# Seamless, band-limited noise at three scales for material grain, clouds and swells.
noise_rng = np.random.default_rng(992)
freq = np.fft.fftfreq(256)*256
radius = freq[None,:]**2 + freq[:,None]**2
channels = []
for band in (5,19,84):
    white = noise_rng.normal(size=(256,256))
    layer = np.fft.ifft2(np.fft.fft2(white)*np.exp(-radius/band**2)).real
    channels.append(np.clip(128+layer*49/layer.std(),0,255))
write_block(np.stack(channels,axis=-1).astype('uint8'))
out.close()
(stage/'layout.json').write_text(json.dumps(groups,ensure_ascii=False),encoding='utf-8')
print('BATCHES',len(groups),'GROUNDCOVER',len(library.objects))
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(source.with_name('lagoon_island_v6.blend')),
                           compress=True, copy=True)
