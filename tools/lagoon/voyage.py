"""Lagoon routes. Author all positions in Godot's horizontal (east,south) plane."""
from math import sin, cos, pi, tau, hypot, atan2
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import bpy
import random
from highlands import smooth
from grotto import pod, leaflet

data=bpy.data
rand=random.Random(13961)
RIDGE=[(-11.85,-54.31,12.17),(-14,-43.7,20.88),(-22.0,-49.75,26.97),(-32.35,-43.97,33.24)]
def p(x,z,y):
    return Vector((x,-z,y))


def creek(n):
    t=min(1,max(0,(n-8.6)/12.3))
    return 14.56+2.33*t+.48*sin(t*6.28),.07+1.96*t


def clear_ridge():
    # Prune before registering harvest sockets so fruit stays on the crown.
    for tree in data.collections['Scatter'].objects:
        if not tree.name.startswith(('P_Tree','P_Palm')):
            continue
        x,n,h=tree.location
        if min(hypot(x-u,n-v) for u,v in [(-14.9,50.7),(-9.3,48.4),(-8.7,54.6),(-24,45)])<.21:
            tree.scale*=.59
        # Keep the arch and the mast visible through the canopy at eye height.
        for tx,tz,ty in [(-112,-3.2,6.0),(53,63.3,2.1)]:
            u,v=tx+32.35,tz+43.97
            dx,dz=x+32.35,43.97-n
            t=(u*dx+v*dz)/(u*u+v*v)
            if not 0<t<1:
                continue
            gap=hypot(dx-u*t,dz-v*t)
            width=tree.dimensions.x*.5+1.45
            if gap<width:
                top=34.86+(ty-34.86)*t-1.1
                scale=max(.32,min(1.,(top-h)/tree.dimensions.z))
                tree.scale*=scale+(1-scale)*smooth((gap-width*.66)/(width*.34))


def reshape(mesh,library):
    for v in mesh.vertices:
        x,n,h=v.co
        z=-n
        if 52<x<81 and 47<z<69:
            # Wading bar with two landings. Leave the old hull and berth intact.
            gap=min(hypot(x-59.55,z-min(59.45,max(52,z))),
                    hypot(z-59.45,x-min(74,max(59.55,x))))
            deck=max(smooth((2.7-hypot(x-59.2,z-59.45))/1.3),
                     smooth((2.5-hypot(x-74,z-59.45))/1.4))
            h+=(max(-.31+.045*cos(2*x),-.31+.66*deck)-h)*smooth((4.8-gap)/3.15)*smooth((z-51)/4)
        if 9<x<22 and 7<n<23:
            mid,surface=creek(n)
            gap=abs(x-mid)
            bed=surface-.34+.55*smooth((gap-.25)/1.32)
            h+=(bed-h)*smooth((3.35-gap)/1.79)*smooth((n-7)/1.5)*smooth((23-n)/2)
        v.co.z=h
    mesh.update()
    tree=BVHTree.FromPolygons([v.co[:] for v in mesh.vertices],[f.vertices[:] for f in mesh.polygons])
    def level(x,z):
        return tree.ray_cast((x,-z,40),(0,0,-1))[0].z
    for o in list(data.collections['Scatter'].objects)+list(library.objects):
        x,n,h=o.location
        z=-n
        # Leave a navigable channel through the existing mouth of the lagoon.
        if o.name.startswith('P_Rock') and 14<x<25 and 36<z<54:
            x=12.15+.7*sin(z) if x<20 else 26.52+.72*sin(z)
            o.location=(x,-z,level(x,z)-o.dimensions.z*.36)
        if not (52<x<81 and 49<z<69 or 9<x<22 and 7<n<23):
            continue
        if o.name.startswith('P_Rock'):
            if abs(x-59.55)<3.6 and z>51: x=55.5 if x<59.55 else 64.5
            if abs(z-59.45)<3.1 and 58<x<78: z=64.84
            if abs(x-14.6)<3.4: x=10.5
            o.location=(x,-z,level(x,z)-o.dimensions.z*.21)
        elif o.name.startswith('P_Coral'):
            if level(x,z)>-.93: o.location=(x,-65.4,level(x,65.4)-.08)
        elif o.name.startswith('P_'):
            o.location.z=level(x,z)-.17
        elif o.data.name not in ['BerryHedge','WildHedge']:
            if level(x,z)<.1 or (7<n<23 and abs(x-creek(n)[0])<1.31):
                data.objects.remove(o,do_unlink=True)
            else:
                o.location.z=level(x,z)-.022
    return level


def dress(Model,place,paint,library,harvest,level):
    dark=data.materials['P3_WoodDark']
    warm=data.materials['P3_WoodLight']
    oak=data.materials['P3_Wood']
    hemp=data.materials['P3_Rope']
    brass=paint('Brass',(.89,.44,.073))
    ink=paint('Tarnished',(.031,.133,.139))
    salt=paint('SaltPaint',(.899,.82,.543))
    red=paint('OchrePaint',(.819,.137,.047))
    rock=paint('RockReef',(.171,.185,.21))
    # D: the two sides of the sight triangle occupy different depth planes.
    m=Model()
    for i in range(7):
        q=59.45+(i-3)*.52
        m.box(p(59.03,q,.354),(.992,.25,.062),[warm,oak][i%2])
    for i in range(9):
        z=57.47+.495*i
        if i in (2,3,4,5,6): continue
        m.rod(p(60.23,z,-1.61),p(60.32,z,3.03+.51*sin(i*2)),.27,oak,7,.86)
        m.rod(p(60.23,z,.04),p(60.82,z,-1.37),.132,dark)
    for i in range(5):
        y=.46+i*.21
        m.box(p(60.29,59.45,y),(.121,2.13,.099),dark if i%2 else oak)
    m.rod(p(60.34,57.44,3.49),p(60.39,61.53,3.01),.212,dark)
    m.rod(p(60.27,58.03,3.24),p(60.23,58.54,2.5),.12,warm,6,.21)
    m.rod(p(60.27,60.92,2.98),p(60.23,60.28,2.44),.139,oak,7,.17)
    for i in range(3):
        m.rod(p(60.12,59.45,.93+i*.092),p(60.12,59.45,1.+i*.092),.082,brass)
    place(m.mesh('Breach'),(0,0,0))
    m=Model()
    m.rod(p(64.2,57.81,-2.8),p(64.2,57.81,.85),.162,dark)
    m.rod(p(64.2,57.81,.85),p(64.2,59.45,3.06),.131,oak,8,.59)
    cord=Model()
    cord.rod(p(64.2,57.81,.85),p(64.2,61.09,.85),.049,hemp)
    # Add a float at the free end of the sight line.
    cord.rod(p(64.2,61.09,.85),p(64.2,61.09,-1.23),.071,oak)
    pod(cord,p(64.2,61.09,.08),(.191,.191,.245),[red,salt],9)
    place(cord.mesh('SightLine'),(0,0,0),collection=library)
    for j in range(4):
        m.rod(p(64.2,58.91+.067*j,2.33+.091*j),p(64.2,58.97+.067*j,2.41+.091*j),.139,salt if j%2 else red)
    # The far ridge and near broken spar meet in projection at the marked boards.
    a,b,c=p(69.2,59.45,4.08),p(69.2,62.73,-.34),p(69.2,60.71,-.48)
    for u,v in [(a,b),(b,c),(c,a)]:
        m.face([u,v,p(68.52,61.12,.54)],rock)
        m.face([v,u,p(70.45,61.25,.12)],rock)
    m.rod(a,b,.091,salt,6,.37)
    for j in range(4):
        pod(m,p(69.84+j*.68,61.2+j*.44,-.36),(.81,.72,1.24-.192*j),[rock],8)
    place(m.mesh('TransitReef'),(0,0,0))
    m=Model()
    for i in range(4):
        m.box((0,0,.083+.145*i),(.681,.416,.067),[oak,warm,oak,ink][i])
    for x in (-.53,.53):
        m.box((x,0,.297),(.051,.438,.319),brass)
        for z in [.094,.475]:
            pod(m,(x,-.445,z),(.043,.027,.043),[ink],6)
    m.box((0,-.446,.484),(.094,.037,.12),brass)
    m.box((0,0,.586),(.55,.33,.018),dark)
    for i in range(2):
        m.rod((-.34,i*.13-.08,.635),(.34,i*.13-.08,.635),.084,salt,9)
    chest=p(74,59.45,level(74,59.45))
    place(m.mesh('FlotsamChest'),chest)
    m=Model()
    m.box((0,-.42,.084),(.694,.438,.09),ink)
    for x in (-.53,.53):
        m.box((x,-.426,.089),(.057,.463,.11),brass)
    m.box((0,-.444,.19),(.204,.168,.02),brass,pi/4)
    place(m.mesh('ChartLid'),chest+Vector((0,.42,.587)))
    # E: timber switchbacks with a continuous walkable tread and rope edge.
    deck,rail=Model(),Model()
    def panel(a,b,width):
        v=b-a
        side=Vector((-v.y,v.x,0)).normalized()*width
        deck.face([a-side,b-side,b+side,a+side],oak)
        n=max(1,int(v.length/.392))
        for i in range(n):
            u=a+v*(i+.018)/n
            w=a+v*(i+.982)/n
            up=Vector((0,0,.026))
            rail.face([u-side+up,w-side+up,w+side+up,u+side+up],warm if i%4 else oak)
        for sign in (-1,1):
            offset=side*sign
            rail.rod(a+offset,b+offset,.128,dark)
            last=None
            for j in range(5):
                q=a+v*(.131+.738*j/4)+offset
                base=level(q.x,-q.y)
                top=q+Vector((0,0,.89))
                rail.rod((q.x,q.y,base-.22),top,.128,oak,8,.73)
                rail.rod(top,top+Vector((0,0,.098)),.116,hemp)
                if last is not None:
                    rail.rod(last,top,.039,hemp)
                    rail.rod(last-Vector((0,0,.42)),top-Vector((0,0,.42)),.035,hemp)
                last=top
    for j,(a,b) in enumerate(zip(RIDGE,RIDGE[1:])):
        start,end=p(*a),p(*b)
        axis=(end-start)
        axis.z=0
        axis/=max(abs(axis.x),abs(axis.y))
        if j: start+=axis*1.209
        end-=axis*(2.429 if j==2 else 1.209)
        panel(start,end,1.09)
    for i,(x,z,y) in enumerate(RIDGE[1:]):
        r=2.43 if i==2 else 1.21
        deck.face([p(x+dx*r,z+dz*r,y) for dx,dz in [(-1,1),(1,1),(1,-1),(-1,-1)]],oak)
        rail.box(p(x,z,y-.079),(r,r,.075),oak)
        for j in range(11):
            rail.box(p(x,z+(j-5)*r*.1818,y+.021),(r,r*.087,.022),warm if j%3 else oak)
        for dx in (-1,1):
            for dz in (-1,1):
                q=x+dx*r*.84
                s=z+dz*r*.84
                rail.rod(p(q,s,level(q,s)-.12),p(q,s,y),.215,dark,8,.86)
    place(deck.mesh('WindWalk'),(0,0,0))
    place(rail.mesh('WalkDetails'),(0,0,0),collection=library)
    m=Model()
    signals=[(-13.48,-51.04,15.06),(-14,-43.7,20.88),(-22,-49.75,26.97)]
    for i,(x,z,y) in enumerate(signals):
        x-=1.06
        m.rod(p(x,z,y-.35),p(x,z,y+3.46),.082,oak)
        for j in range(3):
            m.rod(p(x,z,y+2.87+j*.196),p(x,z,y+2.98+j*.196),.104,hemp)
    place(m.mesh('SignalPoles'),(0,0,0),collection=library)
    m=Model()
    for j in range(12):
        def stripe(i,b):
            return (-.196*i, .082*sin(i*.65), b*.203-.52*(i/12)**2)
        m.face([stripe(j,1),stripe(j,-1),stripe(j+1,-1),stripe(j+1,1)],salt if j in [2,3,9] else red)
    flag=m.mesh('RidgeRibbon')
    for x,z,y in signals:
        place(flag,p(x-1.06,z,y+3.16),collection=library)
    # F: unbroken southwest shoreline. Only natural reefs beyond the lagoon.
    m=Model()
    for i in range(64):
        x=-73+rand.uniform(-6,6)
        z=68.4+rand.uniform(-.82,.6)+.75*sin(x*.68)
        pod(m,p(x,z,level(x,z)),(.132,.134,.073),[salt,brass],7)
    for x,z,h in [(-85,80,2.3),(-82,82,1.2),(-88,83,.9),(-83,97,1.7),(-63,100,1.4),(-60,102,.68)]:
        pod(m,p(x,z,-.31),(3.1,2.61,h+.45),[rock],12)
        pod(m,p(x+2.4,z+1.2,-.19),(1.58,1.27,.71),[rock],9)
    place(m.mesh('FireflyReef'),(0,0,0),collection=library)
    brook(Model,place,paint,level,library)
    fish(Model,place,paint,harvest)


def brook(Model,place,paint,level,library):
    dark=data.materials['P3_WoodDark']
    oak=data.materials['P3_Wood']
    warm=data.materials['P3_WoodLight']
    reed=paint('BushRoof',(.097,.289,.126))
    moss=paint('BushFern',(.338,.461,.089))
    mark=paint('JadeRing',(.19,.87,.76))
    stream=paint('Runoff',(.074,.44,.447))
    m=Model()
    for j in range(78):
        n=8.56+j*.161
        def pt(f,i):
            u,h=creek(f)
            return p(u+i*(.77+.11*cos(f*2.1)),-f,h)
        m.face([pt(n,-1),pt(n,1),pt(n+.161,1),pt(n+.161,-1)],stream)
    place(m.mesh('RainCreek'),(0,0,0))
    m=Model()
    for i in range(38):
        n=8.83+.308*i
        mid,h=creek(n)
        x=mid+(-1 if i%2 else 1)*rand.uniform(.84,1.46)
        q=p(x,-n,level(x,-n))
        pod(m,q,(.358,.44,.186),[data.materials['RockReef']],8)
        for j in range(4):
            leaflet(m,q,j*1.7,.28,.064,rand.uniform(.22,.58),moss if i%3 else reed)
    place(m.mesh('RushBank'),(0,0,0),collection=library)
    m=Model()
    m.rod((-.61,0,0),(.62,.03,.03),.105,oak,8,.69)
    m.rod((-.28,0,0),(-.12,.34,.14),.065,warm,7,.47)
    for i in range(3):
        m.rod((.04+i*.13,.01,.01),(.106+i*.13,.01,.01),.108,mark)
    place(m.mesh('RainBranch'),p(14.6,-9.5,.22))
    # Fallen trunk and wind-torn roots; the same three mineral bands reappear.
    m=Model()
    start=p(17.74,-20.31,2.52)
    m.rod(start,p(20.88,-19.84,2.52),.61,dark,13,.77)
    for i in range(3):
        m.rod(p(18.48+.28*i,-20.2,2.54),p(18.61+.28*i,-20.18,2.54),.593,mark,13)
    for i in range(12):
        a=tau*i/12
        root=start+p(-.46,.97*sin(a),.95*cos(a))
        m.rod(start,root,.178,oak,7,.54)
        m.rod(root,root+p(.23,.44*sin(a),.46*cos(a)),.101,warm,6,.28)
    # A leaf-thatched lean-to above the bank.
    for x in (18.75,22.25):
        for z in (-18.9,-15.5):
            m.rod(p(x,z,level(x,z)-.18),p(x,z,4.46),.13,dark)
    m.rod(p(18.35,-17.2,5.43),p(22.65,-17.2,5.43),.132,oak)
    for s in [-1,1]:
        for j in range(18):
            x=18.27+j*.245
            a=p(x,-17.2,5.39)
            w=p(.252,0,0)
            b=p(x,-17.2+2.35*s,4.33+.062*sin(j))
            m.face([a,b,b+w,a+w],reed if j%3 else moss)
            m.rod(a,b,.045,warm)
            leaflet(m,b,-s*pi/2,.52,.157,-.52,reed)
    place(m.mesh('RootLodge'),(0,0,0))
    m=Model()
    for i in range(5):
        m.rod((0,-1.53,.22+i*.295),(.124,1.54,.76+i*.23),.13,oak,7,.75)
    place(m.mesh('RootGate'),p(22.5,-17.26,1.61))
    m=Model()
    # Dry stepping path from the far side of the shelter to camp.
    for j in range(25):
        t=j/24
        x=22.66+9.66*t
        z=-17.1+11.8*t+1.22*sin(t*pi)
        y=level(x,z)
        if j%3==0:
            pod(m,p(x,z,y-.033),(.53,.34,.079),[data.materials['RockSalt']],8)
        if j%3==1:
            leaflet(m,p(x+.61,z,y),t*12,.38,.13,.37,moss)
    place(m.mesh('RainPath'),(0,0,0),collection=library)


def fish(Model,place,paint,harvest):
    m=Model()
    deep=paint('NightScale',(.019,.143,.245))
    teal=paint('BlueScale',(.015,.538,.568))
    glow=paint('FireFin',(.094,.88,.621))
    ice=paint('MoonScale',(.71,.831,.645))
    pod(m,(0,0,0),(.378,.133,.168),[ice,teal,deep],14)
    for s in (-1,1):
        pod(m,(.226,.097*s,.039),(.041,.034,.046),[deep],8)
        for i in range(6):
            pod(m,(-.252+.079*i,s*.126*(1-.42*((i-3)/3)**2),.017),(.032,.017,.019),[glow],6)
        m.face([(-.26,0,0),(-.52,.039*s,.205*s),(-.465,0,0)],glow)
        m.face([(.058,.075*s,0),(-.18,.304*s,-.035),(-.11,.101*s,.082)],teal)
    m.face([(-.21,0,.072),(-.181,0,.265),(.12,0,.12)],glow)
    place(m.mesh('Moonfin'),p(-73,91,-.21),collection=harvest)
