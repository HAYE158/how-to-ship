"""Blender background pass on lagoon_island_v7.blend. Export local edits for bake_river.gd."""
import bpy, math, json, random, sys
from pathlib import Path
from mathutils import Vector
from math import sin, cos, tau, hypot
root = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from grotto import leaflet
from voyage import creek
source = Path(bpy.data.filepath)
assert source.name == "lagoon_island_v7.blend"
rng = random.Random(147)
scene = bpy.context.scene
stage = root / ".checks/lagoon"
stage.mkdir(exist_ok=True,parents=True)
out = {}
def ramp(x):
    t = min(1,max(0,x))
    return t*t*(3-2*t)
def axis(v):
    return [round(k,6) for k in (v[0],v[2],-v[1])]
def level(n):
    return creek(n)[1]+.32*ramp((n-20.6)/1.06)-.18*ramp((8.6-n)/1.55)
terrain = bpy.data.objects["Terrain"].data
changes = []
for v in terrain.vertices:
    x,n,y = v.co
    if not (6<n<24 and 11<x<20):
        continue
    mid = creek(n)[0]
    edge = abs(x-mid)
    weight = ramp((2.36-edge)/1.18)*ramp((n-6)/1.88)*ramp((24-n)/1.55)
    if weight==0:
        continue
    bed = level(n)-.42+.71*ramp((edge-.38)/1.15)+.016*sin(x*9+n)
    if n>21.55:
        bed += .56*ramp((n-21.55)/1.1)
    v.co.z = min(y,bed)*weight+y*(1-weight)
    if v.co.z!=y:
        changes.append([x,-n,v.co.z])
out["heights"] = changes
terrain.update()
class Model:
    def __init__(self):
        self.vertices,self.faces,self.cols = [],[],[]
    def face(self,points,color):
        self.faces.append(list(range(len(self.vertices),len(self.vertices)+len(points))))
        self.vertices.extend(points)
        self.cols.append(color)
    def save(self,name):
        mesh = bpy.data.meshes.new(name+"_v9")
        mesh.from_pydata(self.vertices,[],self.faces)
        obj = bpy.data.objects.get(name)
        if obj:
            obj.data=mesh
        else:
            obj=bpy.data.objects.new(name,mesh)
            scene.collection.objects.link(obj)
        colors=list(dict.fromkeys(self.cols))
        for rgb in colors:
            mat=bpy.data.materials.new(name+"Palette")
            mat.diffuse_color=(*rgb,1)
            mesh.materials.append(mat)
        for poly,c in zip(mesh.polygons,self.cols):
            poly.material_index=colors.index(c)
        mesh.update()
        mesh.calc_loop_triangles()
        arr=[]
        for tri in mesh.loop_triangles:
            if tri.area<1e-8:
                continue
            arr.append([*[axis(mesh.vertices[i].co) for i in reversed(tri.vertices)],axis(tri.normal),self.cols[tri.polygon_index]])
        out[name]=arr

bank=Model()
rocks=Model()
def rock(target,x,n,y,w,d,h,wet=False):
    sides=rng.randint(6,9)
    angles=[tau*(i+rng.uniform(-.15,.15))/sides for i in range(sides)]
    ring=[]
    tilt=rng.uniform(-.24,.24)
    for k,(r,z) in enumerate([(.79,-.9),(1,-.14),(.83,.54),(.5,.89)]):
        pts=[]
        for angle in angles:
            s=r*rng.uniform(.84,1.13)
            pts.append((x+w*(s*cos(angle)+tilt*z),n+d*s*sin(angle),y+h*(z+.13*sin(angle)+rng.uniform(-.09,.09))))
        if ring:
            for i in range(sides):
                a=(.52+.23*k)*rng.uniform(.86,1.07)
                c=(.065,.121,.128) if wet else (.15,.207,.205)
                target.face([ring[i-1],ring[i],pts[i],pts[i-1]],tuple(v*a for v in c))
        else:
            target.face(pts[::-1],(.043,.074,.078))
        ring=pts
    target.face(ring,(.156,.27,.136) if rng.random()<.52 else (.242,.29,.255))

# Recessed throat. The two buttresses carry the ledge over the dark spring.
for spec in [(15.83,21.72,2.44,.78,.76,.94),(17.85,21.95,2.26,.53,.65,1.01),
             (16.89,22.68,2.45,1.23,.53,1.01),(16.83,21.99,3.23,1.21,.78,.54),
             (15.31,21.08,2.13,.59,.64,.67),(16.96,22.34,3.65,.66,.52,.35),
             (16.13,20.81,2.01,.47,.49,.36),(17.5,21.22,2.05,.35,.51,.44)]:
    rock(rocks,*spec,True)
for side in [-1,1]:
    for j in range(24):
        n=8.56+(j+rng.random())*.51
        mid=creek(n)[0]
        w=rng.uniform(.17,.51)
        x=mid+side*(.88+.13*sin(n*1.67)+rng.uniform(-.1,.29))
        y=level(n)-.077
        rock(bank,x,n,y,w,rng.uniform(.15,.48),w*.78, j%4==0)
        if j%3!=0:
            for k in range(rng.randrange(3,8)):
                leaflet(bank,Vector((x+side*.16,n,y+w*.23)),k*2.4,rng.uniform(.15,.38),.055,rng.uniform(.17,.53),(.13,.36,.126))
for x,n,r in [(-.36,18.,.245),(.46,15.2,.29),(-.52,12.3,.33),(.57,10.06,.34)]:
    rock(bank,creek(n)[0]+x,n,level(n)-.067,r,r*1.13,r,True)
for j in range(27):
    x=rng.uniform(15.3,17.37)
    y=3.58-abs(16.78-x)*.47
    for k in range(5):
        leaflet(bank,Vector((x,21.82+rng.uniform(-.32,.35),y)),k*2.46,.36,.067,rng.uniform(.12,.44),(.095,.29,.125))
rocks.save("SpringVent")
bank.save("RushBank")
water=Model()
def point(i,j):
    n=7.08+i*.084
    x=creek(n)[0]
    width=(1.24+.12*sin(1.67*n)+.33*ramp((10.-n)/1.7))*(1-.65*ramp((n-20.42)/1.05))
    return (x+width*(j/8-1),n,level(n))
for i in range(182):
    for j in range(16):
        water.face([point(i,j),point(i,j+1),point(i+1,j+1),point(i+1,j)],(.04,.42,.43))
water.save("RainCreek")
(stage/"river.json").write_text(json.dumps(out,separators=(',',':')),encoding="utf8")
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(source.with_name("lagoon_island_v9.blend")),compress=True,copy=True)
print("SPRING",len(changes),len(out["SpringVent"]),len(out["RainCreek"]))
