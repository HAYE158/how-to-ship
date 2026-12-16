"""Third pass: shore smoothing, a real subtractive grotto and habitat geometry.
All authoring positions are in Blender's east, north, elevation frame.
"""
from math import hypot, sin, cos, pi, tau, sqrt, atan
import random
import bpy
import bmesh
import numpy as np
from mathutils import Vector
from highlands import trail, smooth, in_clearing

R = random.Random(30091)
d = bpy.data
CX = -30.4


def approach(x, y):
    # Keep a dry path from the inner beach to the east side of the spring.
    t = min(1,max(0,(3-x)/23))
    dy = y-(13.5-6*t)
    return hypot(x-(3-23*t),dy), 1.51+8.82*smooth(t)


def waterway(x,y):
    return approach(x,y)[0]<2.65 or (-38<x<-19 and -5<y<12.5)


def reserved(x,y):
    return (waterway(x,y)
            or (23<x<55 and -11<y<22) or in_clearing(x,y))


def soften(mesh):
    v = np.array([p.co[:] for p in mesh.vertices]).reshape(209,273,3)
    x,y,z=v.transpose(2,0,1)
    def blurred(a):
        t=np.pad(a,1,mode='edge')
        return (4*a+2*(t[2:,1:-1]+t[:-2,1:-1]+t[1:-1,:-2]+t[1:-1,2:])+
                t[:-2,:-2]+t[:-2,2:]+t[2:,2:]+t[2:,:-2])/16
    mask = (z>-3.8)&(z<12)&(blurred(z<0)>0)
    # A band on either side of zero, including both shores and the lower cliff lip.
    coast = mask.copy()
    for _ in range(4):
        coast |= blurred(coast.astype(float))>.01
    coast &= (z>-4.5)&(z<13)
    blend = .74*coast*np.clip((13-z)/4,0,1)
    blend *= np.clip((np.hypot(x-47,y+6)-8)/6,0,1)
    rough = lambda: np.mean(np.abs(z-blurred(z))[coast])
    before=rough()
    for _ in range(4):
        z += (blurred(z)-z)*blend
    print('SHORE samples',coast.sum(),'height residual %.4f -> %.4f'%(before,rough()))
    for vertex,p in zip(mesh.vertices,v.reshape(-1,3)):
        u,n,h=p
        distance, grade=approach(u,n)
        h += (grade-h)*smooth((6.4-distance)/4.2)
        # The spillway is higher than the lagoon. The outer rim is notched below.
        if abs(u-CX)<9 and -4<n<12:
            ledge=10.67+max(0,n-6)*.63
            h += (ledge-h)*smooth((9-abs(u-CX))/3)*smooth((n+2.7)/4)*smooth((12-n)/4)
        if -28<u<-18 and 2<n<11:
            h += (10.25-h)*smooth(min(u+28,-18-u,n-2,11-n)/2)
        if -2.1<n<2.1 and abs(u-CX)<4.85:
            channel=max(.32,9.09-.64*(2-n)**2)
            h += (min(h,channel)-h)*smooth((4.85-abs(u-CX))/2.42)
        vertex.co.z=h
    mesh.update()


def surface(y):
    return 10.04-.019*max(0,24-y)


def stream(y):
    return CX+.44*sin((y-2)*.24)


def wet_width(y):
    return (1.43+.18*sin(.55*y))*(1-smooth((y-35)/1.7))+4.58*smooth((y-15)/10)*smooth((37-y)/6)


def carve(terrain,paint):
    # A closed cutter with a shallow U-shaped bed, benches and a vaulted ceiling.
    # Its cross-section widens under the arena. All heights are authored in metres.
    verts,faces=[],[]
    sections = list(range(-4,59))
    for y in sections:
        lake = smooth((y-14)/10)*smooth((39-y)/5)
        water = surface(y)
        mid = stream(y)
        w = max(.3,wet_width(y))
        bank = w+1.18
        half = 5.08 + 4.62*lake+.31*cos(y*.63)
        floor = water+.35
        bed = water-.44-.64*lake+1.04*smooth((y-35)/2.5)
        ring = [(mid-half,floor+.16),(mid-bank,floor),(mid-w,water+.01),
                (mid-.76*w-.02,bed+.1),(mid,bed),(mid+.76*w+.02,bed+.13),
                (mid+w,water+.01),(mid+bank,floor),(mid+half,floor+.13)]
        if y>=37:
            ring=[(mid+half*(j-4)/4, floor+.105*abs((j-4)/4)**3) for j in range(9)]
        for i in range(17):
            a = i*pi/16
            radius = half+.34*sin(i*4.6+y*.57)+.14*sin(i+y*1.74)
            top = (5.45+2.43*lake)*sin(a)**.81+.43*sin(i*2+y*.56)+.18*cos(i*1.64+y*2.71)
            ring.append((mid+radius*cos(a),floor+1.32+top))
        if y>=38:
            # Keep a single watertight cutter. Narrow the north end into a
            # winding, dry fissure, continuing through the northern hillside.
            t = smooth((y-37)/3)
            x = -30.4+1.23*sin((y-38)*.365)+.95*smooth((y-45)/6)
            floor = 10.39+1.03*smooth((y-38)/16)
            width = 1.86+.22*cos(.84*y)
            passage = [(x+width*(i-4)/4, y, floor+.08*abs((i-4)/4)**3) for i in range(9)]
            for i in range(17):
                a = i*pi/16
                r = width+.21*sin(i*2.7+y*.8)
                passage.append((x+r*cos(a),y,floor+1.5+(2.47+.34*cos(y))*sin(a)**.81+.21*sin(i*2+y*.7)))
            ring = [(u+(q-u)*t,z+(h-z)*t) for (u,z),(q,_,h) in zip(ring,passage)]
        ring_start=len(verts)
        verts.extend((u,y,z) for u,z in ring)
        count=len(ring)
        if ring_start:
            for i in range(count):
                a,b=ring_start+i,ring_start+(i+1)%count
                faces.append((a-count,a,b,b-count))
        else:
            faces.append(tuple(range(count)))
    faces.append(tuple(reversed(range(ring_start,ring_start+count))))
    volume=d.meshes.new('VaultCutter')
    volume.from_pydata(verts,[],faces)
    bm=bmesh.new()
    bm.from_mesh(volume)
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(volume)
    bm.free()
    stone = paint('VaultBasalt',(.156,.197,.215))
    terrain.data.materials.append(stone)
    volume.materials.append(terrain.data.materials[0])
    volume.materials.append(stone)
    for poly in volume.polygons:
        poly.material_index=1
    cutter=d.objects.new('VaultCutter',volume)
    bpy.context.scene.collection.objects.link(cutter)
    mod=terrain.modifiers.new('Spring gallery','BOOLEAN')
    mod.object=cutter
    mod.operation='DIFFERENCE'
    mod.solver='EXACT'
    mod.use_hole_tolerant=True
    bpy.context.view_layer.objects.active=terrain
    bpy.context.view_layer.update()
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter,do_unlink=True)
    bpy.data.meshes.remove(volume)
    mesh=terrain.data
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>3])
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.calc_area()<.000001],context='FACES')
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    count=sum(p.material_index==1 for p in mesh.polygons)
    print('VAULT',count,'faces',len(mesh.polygons))
    assert count>1000 and len(mesh.polygons)>110000
    return mesh,np.array([max(0,1-trail(*v.co.xy)[0]/3.4) for v in mesh.vertices],dtype='f')


def flow(Model,place,paint):
    spring=paint('Spring',(.032,.355,.363))
    fall=paint('Fall',(.27,.726,.755))
    m=Model()
    for j in range(140):
        a=2+j*.25
        b=a+.25
        def p(y,t):
            return (stream(y)+(wet_width(y)+.075)*t,y,surface(y))
        for i in range(10):
            s=i/5-1
            m.face([p(a,s),p(a,s+.2),p(b,s+.2),p(b,s)],spring)
    place(m.mesh('SpringPool'),(0,0,0))
    m=Model()
    # A ballistic sheet. The profile begins tangent to the stream at the lip.
    def plume(t,u):
        return (CX+u*(wet_width(2)+.075+.43*t)+.14*t*sin(u*17),
                2-5.35*t-.33*t*cos(u*12),surface(2)-10.02*t*t)
    for i in range(32):
        for j in range(24):
            t=i/32
            s=j/12-1
            m.face([plume(t,s),plume(t+1/32,s),plume(t+1/32,s+1/12),plume(t,s+1/12)],fall)
    place(m.mesh('LagoonFalls'),(0,0,0))


def pod(m,ctr,scale,colors,n=10,pear=0):
    # Faceted fruit with a taper at the stem, also used for clumps of foliage.
    center=Vector(ctr)
    def point(a,b):
        r=cos(b)*(1-pear*sin(b))
        return center+Vector((scale[0]*cos(a)*r,scale[1]*sin(a)*r,scale[2]*sin(b)))
    for j in range(6):
        b=-pi/2+j*pi/6
        for i in range(n):
            a=i*tau/n
            pts=[point(a,b),point(a+tau/n,b),point(a+tau/n,b+pi/6),point(a,b+pi/6)]
            if j==0: pts.pop(0)
            if j==5: pts.pop()
            m.face(pts,colors[min(len(colors)-1,int((j+R.random())*len(colors)/6))])


def leaflet(m,p,a,length,width,height,mat):
    v=Vector((cos(a),sin(a),0))
    w=Vector((-sin(a),cos(a),0))
    p=Vector(p)
    tip=p+v*length+Vector((0,0,height))
    q=(p+tip)*.5
    rib=q+Vector((0,0,width*.78))
    for side in [-1,1]:
        edge=q+side*width*w
        m.face([p,rib,edge],mat)
        m.face([edge,rib,tip],mat)


def foods(Model,paint):
    stalk=paint('Stem',(.18,.072,.018))
    green=paint('Calyx',(.122,.394,.044))
    light=paint('Vein',(.315,.57,.06))
    m=Model()
    berries=[paint('Ruby',(.49,.008,.038)),paint('Rose',(.96,.021,.066)),paint('Blush',(1,.122,.092))]
    for j in range(6):
        a=j*2.4
        r=.087 if j else .015
        x,y=r*cos(a),r*sin(a)
        z=j*.037-.109
        pod(m,(x,y,z),(.082,.082,.083),berries)
        m.rod((x,y,z),(0,0,.136),.01,stalk,5)
        pod(m,(x,y,z+.079),(.022,.022,.009),[stalk],6)
    for i in range(4):
        leaflet(m,(0,0,.131),i*1.75,.165,.061,.037,green if i%2 else light)
    m.rod((0,0,.08),(.027,.018,.21),.016,stalk)
    berry=m.mesh('BerryCluster')
    m=Model()
    pod(m,(0,0,0),(.238,.236,.282),
        [paint('HuskBase',(.316,.111,.029)),paint('Husk',(.594,.292,.067)),paint('HuskLime',(.68,.60,.136))],14,.13)
    for j in range(13):
        a=j*tau/13
        v=Vector((cos(a),sin(a),0))
        last=None
        for i in range(7):
            b=(i-3)*pi/6
            q=v*(.238*cos(b)*(1-.13*sin(b)))+Vector((0,0,.282*sin(b)))
            if last is not None:
                m.rod(last,q,.0055,stalk,4,.56)
            last=q
    for a in (0,2.1,4.2):
        leaflet(m,(0,0,.278),a,.114,.059,-.04,green)
    m.rod((0,0,.218),(0,0,.365),.045,stalk,8,.7)
    coconut=m.mesh('Coconut')
    m=Model()
    pod(m,(0,0,0),(.18,.177,.214),[paint('Flame',(.873,.093,.011)),
        paint('Apricot',(1,.39,.023)),paint('Honey',(1,.724,.092))],14,.28)
    m.rod((0,0,.17),(.044,0,.30),.022,stalk,7,.6)
    leaflet(m,(.032,0,.254),.64,.253,.092,-.048,green)
    leaflet(m,(.032,0,.239),3.72,.164,.067,-.012,light)
    return [berry,coconut,m.mesh('OrchardFruit')]


def brushwood(Model,paint):
    wood=d.materials['P3_Wood']
    bark=d.materials['P3_WoodDark']
    bone=d.materials['P3_WoodLight']
    m=Model()
    leaves=[paint('BushHeart',(.023,.11,.038)),paint('BushJade',(.036,.242,.085)),
            paint('BushBud',(.194,.422,.046)),paint('BushLight',(.413,.596,.066))]
    for j in range(9):
        a=2.4*j
        x,y=.525*sin(a),.525*cos(a)
        p=(x,y,.54+.08*sin(4*a)) if j else (0,0,.86)
        m.rod((0,0,-.09),p,.046,bark,6,.52)
        pod(m,p,(.455,.45,.446),leaves[:3],7)
        for i in range(16):
            b=i*2.4
            z=R.uniform(-.15,.4)
            r=sqrt(.42**2-z*z)
            leaflet(m,(p[0]+r*cos(b)*.84,p[1]+r*sin(b)*.84,p[2]+z),
                    b,.285,.102,.11+z*.48,leaves[R.choice([1,1,2,2,3])])
    shrub=m.mesh('BerryHedge')
    m=Model()
    m.rod((0,0,-.25),(.16,-.08,1.75),.294,bark,10,.67)
    m.rod((.16,-.08,1.72),(-.17,.19,3.15),.206,wood,9,.53)
    for i in range(7):
        a=2.4*i
        pos=Vector((.1,0,1.24+.245*i))
        if i>4: pos.x=-.08
        elbow=pos+Vector((cos(a)*.76,sin(a)*.76,.54))
        m.rod(pos,elbow,.112,wood,7,.52)
        m.rod(elbow,elbow+Vector((cos(a-.36)*.24,sin(a-.36)*.24,.56)),.062,bone,6,.3)
        if i%2:
            m.rod(elbow,elbow+Vector((cos(a+.6)*.51,sin(a+.6)*.51,.069)),.052,wood,6,.36)
        m.rod((0,0,.61),(cos(a)*.74,sin(a)*.74,-.12),.157,bark,7,.46)
    tree=m.mesh('WindSnag')
    m=Model()
    m.rod((-1.48,0,.24),(1.48,0,.24),.296,bark,13,.92)
    for j in range(10):
        a=pi*j/10
        m.rod((-1.46,cos(a)*.284,.24+sin(a)*.284),(1.455,cos(a)*.26,.24+sin(a)*.26),.041,wood,5,.68)
    for side in [-1,1]:
        for i,mat in enumerate([bone,wood,bone,wood,bone,bark]):
            x=side*(1.479+i*.004)
            m.rod((x,0,.24),(x+.005*side,0,.24),.231-i*.038,mat,14)
        m.rod((side*.52,0,.24),(side*.79,side*.234,.748),.097,wood,7,.49)
    return shrub,tree,m.mesh('DriftTimber')


def ecology(Model,place,paint,ground,library,blossom,fern):
    harvest=d.collections.new('Lagoon • Harvest preview')
    bpy.context.scene.collection.children.link(harvest)
    fruit=foods(Model,paint)
    hedge,snag,log=brushwood(Model,paint)
    candidates=[[],[],[]]
    def register(index,o,points,animal=0):
        # Keep distribution independent of preview rotations and later cave dressing.
        candidates[index].append((o,points,animal,[R.random()*tau for p in points[:3]]))
    objects=sorted(d.collections['Scatter'].objects,key=lambda o:o.name)
    obstacles=[(*o.location.xy,min(3.4,max(.8,o.dimensions.x*.47))) for o in objects
               if o.name.startswith(('P_Tree','P_Palm','P_Rock','P_Bush'))]
    def clear(x,y,margin):
        return all((u-x)**2+(v-y)**2>(r+margin)**2 for u,v,r in obstacles)
    picks=[]
    for o in list(library.objects):
        x,y,z=o.location
        if waterway(x,y):
            d.objects.remove(o,do_unlink=True)
        elif o.data==fern and z>1.45 and not reserved(x,y) and ground(x,y)[1]>.91:
            picks.append(o)
    R.shuffle(picks)
    # Leave the primary trail, the landing and the combat disc unobstructed.
    patches=[place(hedge,(33.55,7.33,ground(33.55,7.33)[0]-.035),.07,1,library)]
    for o in picks:
        x,y,z=o.location
        if not clear(x,y,.25) or any(hypot(x-p.location.x,y-p.location.y)<4.6 for p in patches):
            continue
        o.data=hedge
        o.scale=(R.uniform(.88,1.17),)*3
        o.rotation_euler.z=R.random()*tau
        patches.append(o)
    logs=[(31.62,7.9,-.78)]
    for o in picks:
        x,y,z=o.location
        if (o.data==hedge or len(logs)>=19 or not clear(x,y,.77) or ground(x,y)[1]<.969
            or hypot(x+30.4,y-30.4)<14 or trail(x,y)[0]<3.7
            or any(hypot(x-u,y-v)<15 for u,v,a in logs)
            or any(hypot(x-p.location.x,y-p.location.y)<2.3 for p in patches)):
            continue
        logs.append((x,y,R.random()*tau))
    for i,(x,y,a) in enumerate(logs):
        h=ground(x,y)[0]
        wood=place(log,(x,y,h-.072),a,R.uniform(.88,1.18))
        wood.rotation_euler.y=-atan((ground(x+cos(a),y+sin(a))[0]-ground(x-cos(a),y-sin(a))[0])*.5)
        u,v=x-1.58*sin(a),y+1.58*cos(a)
        if i==0: u,v=30.1,8.67
        z,up=ground(u,v)
        if (i%3!=1 and up>.85 and not reserved(u,v)) or i==0:
            place(snag,(u,v,z-.04),a,R.uniform(.82,1.23))
        for j in range(25):
            t=R.uniform(-1.96,1.96)
            r=R.choice([-1,1])*R.uniform(.52,1.46)
            u,v=x+cos(a)*t-sin(a)*r,y+sin(a)*t+cos(a)*r
            z,up=ground(u,v)
            if up>.76 and z>.55 and not in_clearing(u,v):
                place(blossom if j%6 else fern,(u,v,z-.026),R.random()*tau,R.uniform(.57,1.19),library)
    bpy.context.view_layer.update()
    for i,o in enumerate(patches):
        points=[(.98*cos(j*1.257),.98*sin(j*1.257),.67+.126*cos(j*3)) for j in range(5)]
        points.append((.26,-.23,1.26))
        register(0,o,points,1+i%2 if i%5==0 or i==1 else 0)
    # Extract sockets before replacing the old non-interactive coconuts.
    palms={}
    variants={}
    for o in objects:
        name=o.data.name
        if name.startswith('P_Palm'):
            if name not in palms:
                bm=bmesh.new()
                bm.from_mesh(o.data)
                faces=[f for f in bm.faces if o.data.materials[f.material_index].name=='P3_Coco']
                c=sum((f.calc_center_median() for f in faces),Vector())/len(faces)
                palms[name]=[c+Vector((cos(a)*.368,sin(a)*.368,-.143)) for a in (.1,2.19,4.29)]
                bmesh.ops.delete(bm,geom=faces,context='FACES')
                bm.to_mesh(o.data)
                bm.free()
            register(1,o,palms[name])
        if name.startswith('P_Tree') and (R.random()<.21 or hypot(o.location.x-36.6,o.location.y-24.7)<2
                                         or (72<o.location.x<85 and -42<o.location.y<-29)):
            if name not in variants:
                mesh=o.data.copy()
                mesh.name=name.replace('Tree','TreeFruit')
                for i,mat in enumerate(mesh.materials):
                    if 'Leaf' in mat.name:
                        r,g,b=mat.diffuse_color[:3]
                        mesh.materials[i]=paint('LeafOrchard',(r*1.32,g*1.04,b*.79))
                # The fruit stems meet the underside of the original crown.
                from mathutils.bvhtree import BVHTree
                tree=BVHTree.FromPolygons([v.co[:] for v in mesh.vertices],[f.vertices[:] for f in mesh.polygons])
                points=[]
                for j in range(7):
                    a=tau*j/7
                    r=1.49 if name[-1]!='3' else 1.27
                    p=tree.ray_cast((r*cos(a),r*sin(a),1),(0,0,1))[0]
                    if p: points.append(p-Vector((0,0,.184)))
                assert len(points)>=4
                variants[name]=(mesh,points)
            o.data,points=variants[name]
            register(2,o,points)
    sockets=[]
    foliage=hedge.copy()
    foliage.name='WildHedge'
    for j,mat in enumerate(foliage.materials):
        if mat.name.startswith('Bush'):
            r,g,b=mat.diffuse_color[:3]
            foliage.materials[j]=paint('BushLaurel',(r*.68,g*.88,b*1.32))
    # Keep the three showcase plants and one near the squirrel's hollow.
    # Farthest-point spacing leaves continuous stretches of non-bearing forest.
    for kind,group in enumerate(candidates):
        pos=[o.location.xy.copy() for o,_,_,_ in group]
        anchors=[[(33.55,7.33)],[(40.58,19.36)],[(36.63,24.66),(77.5,-32.)]][kind]
        keep={min(range(len(group)),key=lambda i:(pos[i]-Vector(a)).length_squared) for a in anchors}
        while len(keep)<(30,15,18)[kind]:
            keep.add(max(range(len(group)),key=lambda i:min((pos[i]-pos[j]).length_squared for j in keep)))
        for i,(o,points,animal,angles) in enumerate(group):
            o['bears_fruit']=i in keep
            if i not in keep:
                if kind==0:
                    o.data=foliage
                if kind==2:
                    o.data=d.meshes[o.data.name.replace('TreeFruit','Tree')]
                points=[]
            if points or kind==0:
                sockets.append((o,kind,points,animal,angles))
    print('HABITAT replaced',len(patches)-1,'logs',len(logs))
    return harvest,fruit,sockets


def bake_harvest(harvest,fruit,sockets,place,stage):
    # The shelf and stream builders adjust the height of the plants. Resolve
    # local sockets only once every tree and shrub is on the finished ground.
    import json
    bpy.context.view_layer.update()
    def godot(p):
        return [round(c,4) for c in (p[0],p[2],-p[1])]
    sites=[]
    for o,kind,points,animal,angles in sockets:
        locations=[o.matrix_world @ Vector(p) for p in points]
        sites.append(dict(type=kind if locations else -1,base=godot(o.matrix_world.translation),
                          points=list(map(godot,locations)),animal=animal))
        for point,angle in zip(locations,angles):
            place(fruit[kind],point,angle,1,harvest)
    print('HABITAT sites',
          [sum(s['type']==i for s in sites) for i in range(3)],'dens',sum(bool(s['animal']) for s in sites))
    (stage/'sites.json').write_text(json.dumps(sites),encoding='utf8')


def vault_details(Model,place,paint,library,fern):
    from mathutils.bvhtree import BVHTree
    terrain=d.objects['Terrain'].data
    bvh=BVHTree.FromPolygons([v.co[:] for v in terrain.vertices],[f.vertices[:] for f in terrain.polygons],all_triangles=True)
    m=Model()
    rock=paint('RockMineral',(.207,.184,.172))
    slate=paint('RockRidge',(.195,.254,.265))
    profiles=[(-.86,.75),(-.54,1),(-.11,.98),(-.04,.90),(.03,.96),(.52,.96),(.71,.81),(.76,.54)]
    prev=[]
    for j,(z,r) in enumerate(profiles):
        ring=[]
        for k in range(12):
            a=k*tau/12
            t=(r+.04*cos(a*3.74-j*.12)+.045*sin(a*4+j*.4))
            x=cos(a)*t+.15*z
            y=sin(a)*t-.14*z
            ring.append((x,y,z+.12*x-.104*y+.044*cos(a*3+j*.7)))
        if prev:
            for k in range(12):
                m.face([prev[k-1],prev[k],ring[k],ring[k-1]],rock if j in (2,4,5) else slate)
        else:
            m.face(ring[::-1],rock)
        prev=ring
    m.face(prev,slate)
    cobble=m.mesh('SpringShale')
    m=Model()
    m.rod((0,0,.1),(.094,.041,-1.36),.46,slate,7,.12)
    m.rod((0,.08,-.036),(-.25,-.24,-.83),.279,rock,6,.14)
    stalactite=m.mesh('Calcite')
    for j in range(88):
        y=R.uniform(14,37.5)
        t=smooth((y-14)/10)*smooth((39-y)/5)
        s=R.choice([-1,1])
        x=stream(y)+s*(4.99+4.6*t-R.random()*.64)
        scale=R.uniform(.36,1.21)
        place(cobble,(x,y,surface(y)+.41),R.random()*tau,(scale,scale,scale*1.44),library)
        if j%3==0:
            place(fern,(x-s*.55,y,surface(y)+.35),R.random()*tau,scale*1.28,library)
        k=R.uniform(-.9,.9)
        p=bvh.ray_cast((stream(y)+k*(5.08+4.62*t),y,12.1),(0,0,1))[0]
        if p and p.z<21:
            place(stalactite,(p.x,p.y,p.z+.24),R.random()*tau,R.uniform(.51,1.68),library)
    for j in range(32):
        s=1 if j%2 else -1
        scale=R.uniform(.34,1.27)
        y=R.uniform(4,34)
        place(cobble,(stream(y)+s*(wet_width(y)+.16),y,surface(y)-.07),R.random()*tau,
              (scale*.55,scale*.72,scale*.53),library)

    # Offset buttresses frame the cataract without closing the access shelf.
    m=Model()
    vine=paint('BushIvy',(.064,.254,.055))
    gold=paint('BushTip',(.235,.432,.054))
    for i in range(5):
        a=R.uniform(-.44,.44)
        last=(a,0,.04)
        for j in range(R.randrange(4,13)):
            q=(a+.08*sin(j*1.72),-.18-.049*j,-.187*j)
            m.rod(last,q,.015,vine,4)
            leaflet(m,q,3.14*(j%2)-.34,.32,.131,-.153,R.choice([vine,gold]))
            last=q
    ivy=m.mesh('LipIvy')
    for side in (-1,1):
        for j in range(4):
            for k in range(4):
                s=R.uniform(1.88,3.46) if k else R.uniform(1.51,1.93)
                x=CX+side*(3.64+2.57*k+R.uniform(-.46,.46))
                h=1.28+2.47*j+R.uniform(-.81,.49)
                y=.31*h-.95+R.uniform(-.55,.44)
                if k==0: y+=.73
                scale=R.uniform(1.89,2.75)
                block=place(cobble,(x,y,h),R.uniform(-.53,.53),(s,2.48,scale),library)
                block.rotation_euler.y=sin(4.65*k+j+side)*.137
                if j==3 or R.random()<.26:
                    place(ivy,(x,y-1.88,h+scale*.71),R.uniform(-.45,.45),R.uniform(1.06,1.94),library)
                if j==3:
                    place(fern,(x,y-1.33,h+scale*.61),R.random()*tau,R.uniform(1.3,2.46),library)
        for j in range(6):
            x=CX+side*(2.77+j*1.43)
            y=10.45+R.uniform(-.67,.67)
            p=bvh.ray_cast((x,y,26),(0,0,-1))[0]
            if p and p.z>12.5:
                place(ivy,(x,y,p.z+.07),0,R.uniform(1.,1.98),library)
