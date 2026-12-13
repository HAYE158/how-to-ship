"""Second pass, in Blender space. Godot (x,y,z) = (east, elevation, -north)."""
import math
import random
from math import cos, sin, hypot, tau
import bpy
from mathutils import Vector
import numpy as np

CENTER = (-30.4,30.4)
HEIGHT = 23.48
PATH = [(36,13,1.5),(37,20,1.88),(30,25,2.63),(22,26,4.15),(15,30,6.6),
        (9,35,9.75),(1,37,12.8),(-7,35,16.85),(-14,32,20.85),(-19,30.4,23.48)]
RNG = random.Random(51273)
data = bpy.data


def smooth(t):
    t = min(1.,max(0.,t))
    return t*t*(3-2*t)


def widen(x,y):
    # Keep the landing, camp and boss center fixed. Displace coast and offshore props together.
    k = 1 + .055*smooth((hypot(x,y)-54)/22)
    return x*k, y*k


def trail(x,y):
    best, height = 1e6, 0
    if x < -30 or x > 48 or y < 2 or y > 48:
        return best, height
    for (u,v,h),(s,t,k) in zip(PATH,PATH[1:]):
        dx,dy = s-u,t-v
        f = max(0,min(1,((x-u)*dx+(y-v)*dy)/(dx*dx+dy*dy)))
        dist = hypot(x-u-f*dx,y-v-f*dy)
        if dist < best:
            best, height = dist, h+(k-h)*f
    return best, height


def land_area(mesh):
    # Clip every crossing triangle at zero; count only the dry part of its XY projection.
    pos = np.array([v.co[:] for v in mesh.vertices])
    idx = np.empty(len(mesh.polygons)*3,'i')
    mesh.polygons.foreach_get('vertices',idx)
    a,b,c = pos[idx.reshape(-1,3)].transpose(1,0,2)
    area = np.abs(np.cross(b-a,c-a)[:,2])*.5
    h = np.sort(np.stack((a[:,2],b[:,2],c[:,2])),axis=0)
    keep = h[0] >= 0
    low = (h[1] < 0) & (h[2] > 0)
    high = (h[0] < 0) & (h[1] >= 0)
    top = h[2,low]**2/((h[2,low]-h[1,low])*(h[2,low]-h[0,low]))
    base = h[0,high]**2/((h[0,high]-h[1,high])*(h[0,high]-h[2,high]))
    return float(area[keep].sum()+area[low]@top+area[high]@(1-base))


def sculpt(mesh):
    before = land_area(mesh)
    path_weights = []
    for v in mesh.vertices:
        x,y,h = v.co
        x,y = widen(x,y)
        radius = hypot(x-CENTER[0],y-CENTER[1])
        if radius < 27:
            plateau = HEIGHT+.032*sin((x+30.4)*.48)*cos(y*.46)+.018*sin((y-30.4)*.7)
            h += (plateau-h)*smooth((26-radius)/14)
        d, grade = trail(x,y)
        if d < 8:
            h += (grade-h)*smooth((8-d)/5.7)
        # Shallow sand shelf with a deeper tidal channel at the southern outlet.
        if h < -.85:
            bay = hypot((x+4)/52, (y+14)/32) + .03*sin(x*.16+y*.23)
            floor = -1.23+.116*sin(.27*x+.11*y)+.094*cos(.37*y)
            h += max(0,floor-h)*smooth((1.03-bay)/.26)
        v.co = (x,y,h)
        path_weights.append(max(0,1-d/3.4))
    mesh.update()
    after = land_area(mesh)
    print('LAND m2 %.2f -> %.2f (%+.2f%%)' % (before,after,(after/before-1)*100))
    assert 1.08 <= after/before <= 1.15
    for ob in [data.objects['P_Wreck_i'],data.objects['P_Arch_i'],data.objects['Foam']]:
        if ob.name=='Foam':
            for v in ob.data.vertices:
                v.co.xy = widen(*v.co.xy)
        else:
            ob.location.xy = widen(*ob.location.xy)
    for name, u,v in [('MK_BossBadger',*CENTER),('MK_BadgerEntry',-21.9,30.4)]:
        marker = data.objects.new(name,None)
        marker.location=(u,v,HEIGHT)
        bpy.context.scene.collection.objects.link(marker)
    return np.array(path_weights,dtype='f')


def spacing(trees):
    xy = np.array([t.location.xy[:] for t in trees])
    dist = np.linalg.norm(xy[:,None,:]-xy[None,:,:],axis=2)
    np.fill_diagonal(dist,np.inf)
    return float(dist.min(axis=1).mean()),float(dist.min())


def plan_grove(ground,exclude):
    objects = sorted(data.collections['Scatter'].objects,key=lambda o:o.name)
    trees = [o for o in objects if o.name.startswith(('P_Palm','P_Tree'))]
    before = spacing(trees)
    for o in objects:
        o.location.xy = widen(*o.location.xy)
    chosen = []
    def available(x,y):
        if exclude(x,y) or hypot(x+30.4,y-30.4)<15.6 or trail(x,y)[0] < 3.1:
            return False
        if 24 < x < 50 and -8 < y < 19:
            return False
        z,nz = ground(x,y)
        return z>=1.245 and nz>.74 and all((x-u)**2+(y-v)**2 >= 5.84**2 for u,v in chosen)
    for ob in trees:
        x,y = ob.location.xy
        if not available(x,y):
            # Expand the search only on conflict, preserving the original grove layout.
            for j in range(1,16000):
                a = j*2.399963
                r = .54*math.sqrt(j) + max(0,j-4400)*.004
                u,v = x+cos(a)*r,y+sin(a)*r
                if available(u,v):
                    x,y=u,v
                    break
            else:
                raise ValueError('Tree spacing failed: '+ob.name)
        chosen.append((x,y))
        ob.location = (x,y,ground(x,y)[0]-.19)
    for ob in objects:
        if not ob.name.startswith(('P_Rock','P_Bush')):
            continue
        x,y = ob.location.xy
        if exclude(x,y) or hypot(x+30.4,y-30.4) < 14.2 or trail(x,y)[0] < 3.2:
            for i in range(96):
                a = i*2.399963
                u,v = x+cos(a)*(4+i*.27),y+sin(a)*(4+i*.27)
                h,n = ground(u,v)
                if h>2 and n>.72 and hypot(u+30.4,v-30.4)>14.2 and trail(u,v)[0]>3.8 and not exclude(u,v):
                    ob.location=(u,v,h-.12)
                    break
        elif ob.name.startswith('P_Bush'):
            ob.location.z = ground(x,y)[0]-.12
    after = spacing(trees)
    print('TREES %d: mean %.3f -> %.3f min %.3f -> %.3f' % (len(trees),before[0],after[0],before[1],after[1]))
    assert after[0] > before[0]*1.08


def in_clearing(x,y):
    return hypot(x+30.4,y-30.4)<10.85 or trail(x,y)[0]<1.37


def blade(model, origin, direction, side, high, width, fall, colors, count=4):
    """Folded ribbon, with fixed root, central keel and a drooping tip."""
    up = Vector((0,0,1))
    prev = None
    for j in range(count+1):
        f = j/count
        mid = origin + direction*(.16*f+.84*f*f)+up*(high*f-fall*f*f*f)
        w = width*(.21+.79*sin(math.pi*f**.81)**.67)
        if j==count:
            for h in (0,1):
                model.face([prev[h],mid,prev[h+1]],colors[-1])
            break
        row = [mid+side*w,mid+up*(w*.33),mid-side*w]
        if prev:
            for h in (0,1):
                model.face([prev[h],row[h],row[h+1],prev[h+1]],colors[min(len(colors)-1,j-1)])
        prev = row


def meadow(Model, colors):
    g = Model()
    for i in range(16):
        a = i*2.4
        f = Vector((cos(a),sin(a),0))
        v = Vector((-sin(a),cos(a),0))
        length = RNG.uniform(.21,.58)
        blade(g,f*RNG.uniform(.03,.235)-Vector((0,0,.064)),f*RNG.uniform(.10,.39),v,
              length*1.36,RNG.uniform(.018,.044),length*RNG.uniform(.18,.84),colors)
    return g.mesh('Meadow')


def islands(mesh, tag):
    """Connected components of a prototype grouped by material family."""
    parts = []
    for p in mesh.polygons:
        if not mesh.materials[p.material_index].name.startswith(tag):
            continue
        ids = set(p.vertices)
        for other in list(parts):
            if not other.isdisjoint(ids):
                ids |= other
                parts.remove(other)
        parts.append(ids)
    return [[mesh.vertices[i].co.copy() for i in sorted(part)] for part in parts]


def foliage(Model, mesh, highlights):
    m = Model()
    palm = mesh.name.startswith('P_Palm')
    for poly in mesh.polygons:
        mat = mesh.materials[poly.material_index]
        if mat.name.startswith('P3_Frond'):
            continue
        m.face([mesh.vertices[i].co.copy() for i in poly.vertices],mat)
    if palm:
        # Derive the eight curved ribs from the old two-strip fronds. Tear both
        # sides into individual hanging leaflets that narrow towards the tip.
        for k, group in enumerate(islands(mesh,'P3_Frond')):
            # Vertices may be stored out of order. Coconut center locates the stem end.
            start = sum((p for g in islands(mesh,'P3_Coco') for p in g),Vector())/36
            order = sorted(group,key=lambda v:(v-start).length)
            spine = [sum(order[i:i+3],Vector())/3 for i in range(0,24,3)]
            shade = data.materials['P3_Frond2' if k%2 else 'P3_Frond']
            for j,(p,q) in enumerate(zip(spine,spine[1:])):
                m.rod(p,q,.049-.004*j,shade,5,.78)
                axis = (q-p).normalized()
                side = Vector((-axis.y,axis.x,0)).normalized()
                for i in range(3):
                    t = (j+i/3)/7
                    span = (.11+.62*sin(t*math.pi)**.72)*RNG.uniform(.82,1.14)
                    for sign in (-1,1):
                        root = p.lerp(q,(i+.07*(1+sign))/3)
                        direct = side*sign*span + axis*(.28+.31*t)
                        color = highlights[1] if RNG.random()<.22 else shade
                        blade(m,root,direct,axis,.054,.145-.075*t,.10+.24*span,
                              [shade,color,color],3)
        return m
    # Keep the dense original leaf mass for shadow and add lighter sprays on its surface.
    for group in islands(mesh,'P3_Leaf'):
        center = sum(group,Vector())/len(group)
        for j,p in enumerate(group):
            normal = (p-center).normalized()
            if normal.z < -.88:
                continue
            tangent = Vector((-normal.y,normal.x,0)).normalized()
            pos = p-normal*RNG.uniform(.05,.21)
            if normal.z<-.28:
                m.rod(pos-normal*.26, pos+normal*.17,.022,data.materials['P3_Bark'],4,.4)
            tone = highlights[0] if normal.z<-.13 else RNG.choice(highlights)
            for side in (-1,0,1):
                vec = (normal*.83+tangent*side*.87+Vector((0,0,RNG.uniform(-.21,.42)))).normalized()
                across = Vector((-vec.y,vec.x,.16)).normalized()
                reach = RNG.uniform(.35,.72)
                mid = pos+vec*reach*.54
                tip = pos+vec*reach-Vector((0,0,.13))
                rib = mid+Vector((0,0,.082))
                for sign in (-1,1):
                    edge = mid+sign*across*RNG.uniform(.113,.183)
                    m.face([pos,edge,rib],tone)
                    m.face([rib,edge,tip],tone if j%3 else highlights[1])
    return m


def weathered(Model, mesh):
    """Asymmetric shoulders, chipped double rim and a recessed seam on each boulder."""
    m = Model()
    for k,part in enumerate(islands(mesh,'P3_Rock')):
        arr=np.array([p[:] for p in part])
        x,y,z=arr.mean(axis=0)
        rx,ry,rz=np.ptp(arr,axis=0)*.5
        mat=mesh.materials[k%3]
        n=11
        warp=[RNG.uniform(.80,1.07) for _ in range(n)]
        phase=RNG.uniform(0,tau)
        tilt=RNG.uniform(-.27,.22)
        offset=RNG.uniform(-.21,.21)
        prev=None
        for j,(h,size) in enumerate([(-.95,.62),(-.58,.93),(.12,1),(.22,.896),
                                      (.29,.974),(.77,.82),(.93,.65),(1.0,.37)]):
            ring=[]
            for i in range(n):
                a=phase+tau*i/n+.067*h
                # The fissure runs out on one side, so the fracture is never a perfect belt.
                chipped = .077*(1+sin(a+phase)) if j==3 else 0.
                radius=(.24+.76*warp[i])*(size+chipped)*RNG.uniform(.977,1.026)
                u,v=cos(a),sin(a)
                ring.append((x+rx*(math.copysign(abs(u)**.91,u)*radius+offset*h),
                             y+ry*(math.copysign(abs(v)**.91,v)*radius-.08*h),
                             z+rz*(h+tilt*u-.14*v+.057*sin(a*4+j*.28))))
            if prev:
                for i in range(n):
                    m.face([prev[i-1],prev[i],ring[i],ring[i-1]],mesh.materials[1] if j==3 and i%4 else mat)
            else:
                m.face(ring[::-1],mat)
            prev=ring
        m.face(prev,mat)
    return m


def replace_prototypes(Model, paint):
    import bmesh
    arch = data.objects['P_Arch'].data
    bm = bmesh.new()
    bm.from_mesh(arch)
    bmesh.ops.subdivide_edges(bm,edges=list(bm.edges),cuts=2,use_grid_fill=True,smooth=.27)
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bm.normal_update()
    for v in bm.verts:
        x,y,z = v.co
        v.co += v.normal * (.12*sin(1.74*x+z)*cos(y*.82+z*2.34)+.06*cos(x*2.13+y*.96))
    bm.to_mesh(arch)
    bm.free()
    arch.update()
    arch.calc_loop_triangles()
    print('TRI P_Arch 600 ->',len(arch.loop_triangles))
    highlights = [paint('LeafShade',(.056,.186,.05)),paint('LeafSun',(.188,.402,.064)),
                  paint('LeafSpring',(.332,.507,.083)),paint('LeafMid',(.094,.304,.093))]
    for series,n in [('Tree',3),('Palm',3),('Rock',4)]:
        for i in range(1,n+1):
            name='P_'+series+str(i)
            old=data.objects[name].data
            model = weathered(Model,old) if series=='Rock' else foliage(Model,old,highlights)
            old.name=name+'_source'
            mesh=model.mesh(name)
            old.calc_loop_triangles()
            mesh.calc_loop_triangles()
            print('TRI',name,len(old.loop_triangles),'->',len(mesh.loop_triangles))
            old.user_remap(mesh)
            data.meshes.remove(old)
    bpy.context.view_layer.update()


def dress_hill(Model, place, ground, library, grass, fern, flowers, rocks, paint):
    poppy = flowers.copy()
    poppy.name = 'WildPoppy'
    for i,mat in enumerate(poppy.materials):
        if mat.name in ('Canvas','Marigold'):
            poppy.materials[i] = data.materials['Vermilion']
    # Short tussocks around the rim break up the edge without obscuring movement.
    for i in range(1450):
        angle = RNG.uniform(0,tau)
        r = RNG.uniform(6.5,11.6)+sin(5*angle)*.56
        x,y = CENTER[0]+r*cos(angle),CENTER[1]+r*sin(angle)
        if trail(x,y)[0]<1.45 or sin(.83*x)+sin(1.33*y)+cos(2.4*x-1.2*y)<.21:
            continue
        h,_ = ground(x,y)
        place(grass,(x,y,h-.012),angle,(.81,.81,RNG.uniform(.13,.32)),library)
    # Low open meadow and broken flower drifts; avoid the central floor and walkable trail.
    for i in range(3500):
        a = RNG.uniform(0,tau)
        r = RNG.uniform(10.85,25.3)
        x,y = CENTER[0]+r*cos(a),CENTER[1]+r*sin(a)
        if in_clearing(x,y) or sin(x*.89)+cos(y*1.21) < -.94:
            continue
        h,slope = ground(x,y)
        if slope < .68:
            continue
        proto=RNG.choices([grass,flowers,fern,poppy],[13,3,1,2])[0]
        place(proto,(x,y,h-.018),a,RNG.uniform(.57,1.18),library)
    for i in range(800):
        x,y = RNG.uniform(-18,35), RNG.uniform(14,41)
        dist,_ = trail(x,y)
        if 1.6<dist<5.8 and not in_clearing(x,y):
            h,_=ground(x,y)
            place(RNG.choice([grass,grass,flowers]),(x,y,h-.02),RNG.uniform(0,tau),RNG.uniform(.5,1.13),library)
    # Place a few cairns at the edge. The east and lake-facing sightlines remain open.
    for j,a in enumerate([.34,1.26,1.67,2.62,3.01,3.96,5.16,5.92]):
        x,y=CENTER[0]+12.68*cos(a),CENTER[1]+12.68*sin(a)
        h,_=ground(x,y)
        for k in range(2+(j%3==0)):
            size=[.86,.58,.36][k]
            place(rocks[0],(x+k*.04,y,h+[-.13,.37,.71][k]),a+.47*k,(size,size*.84,size*.79))
    # A woven badge identifies the clearing from either direction, with no UI.
    cloth = paint('Ochre',(.74,.205,.029))
    charcoal = paint('Slate',(.032,.044,.057))
    linen = data.materials['Canvas']
    oak = data.materials['P3_WoodDark']
    rope = data.materials['P3_Rope']
    m = Model()
    m.rod((0,0,-.46),(0,0,3.38),.112,oak,9,.77)
    m.rod((0,0,3.34),(0,0,3.64),.14,rope,7,.18)
    m.rod((-.96,-.14,3.12),(.96,-.14,3.12),.065,oak,8)
    for z in [1.12,1.19,1.26,3.2,3.27]:
        m.rod((0,0,z),(0,0,z+.056),.125,rope,8)
    for x in (-.665,.665):
        m.rod((x,-.14,3.16),(x,-.14,2.89),.038,rope)
    place_post = m.mesh('TrailPost')
    fabric = Model()
    def panel(points,depth,mat):
        fabric.face([(x,-depth,z) for x,z in points],mat)
    panel([(-.76,3),(-.74,1.65),(0,1.27),(.74,1.65),(.76,3)],.17,cloth)
    for side in (-1,1):
        def edge(points,depth,mat):
            panel([(x*side,z) for x,z in points],depth,mat)
        edge([(0,1.33),(.74,1.71),(.74,1.79),(0,1.42)],.19,linen)
        edge([(0,2.78),(.33,2.64),(.51,2.79),(.52,2.34),(.14,1.94),(0,1.85)],.20,charcoal)
        edge([(0,2.78),(.15,2.72),(.075,2.26),(.17,2.03),(0,1.98)],.22,linen)
        edge([(.37,2.44),(.27,2.30),(.19,2.34)],.22,linen)
    banner = fabric.mesh('BadgerPennant')
    for x,y,rot in [(-18.4,27.55,1.54),(-18.4,33.3,1.59),(-42.8,31.3,1.46)]:
        h,_ = ground(x,y)
        place(place_post,(x,y,h),rot)
        place(banner,(x,y,h),rot)
