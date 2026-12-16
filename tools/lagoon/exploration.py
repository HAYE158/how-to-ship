"""Fourth pass. Terrain and habitat assets for the three approved paths."""
from math import sin, cos, tau, pi, hypot
import random
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from highlands import smooth
from grotto import pod, leaflet

rng = random.Random(72046)
d = bpy.data


def routes(x,z):
    # East approaches meet the existing high ground on either side of the arch.
    low = [(-96,4.4,7.4),(-100,5,6.35),(-105,5,4.27),(-112,4,1.12),
           (-115,2.7,.16),(-121,2.4,.16),(-124,1,.16),(-125,-4,.16),(-124,-9,.21)]
    high = [(-124,-10,.24),(-124,-15.7,1.48),(-114,-16,1.75),
            (-108,-16,3.9),(-100,-16,7.61),(-96,-16,8.76)]
    def distance(path):
        pairs=[]
        for (u,v,h),(a,b,k) in zip(path,path[1:]):
            t=max(0,min(1,((x-u)*(a-u)+(z-v)*(b-v))/((a-u)**2+(b-v)**2)))
            pairs.append((hypot(x-u-t*(a-u),z-v-t*(b-v)),h+(k-h)*t))
        return min(pairs)
    return min(distance(low),distance(high))


def shelf(geo,library):
    # Work on the original grid after baseline placement. Keep all tree anchors.
    for v in geo.vertices:
        x,y,h = v.co
        z=-y
        if not (-133<x<-93 and -23<z<11):
            continue
        r,level=routes(x,z)
        if r<5.1:
            h += (level-h)*smooth((5.1-r)/3.24)*smooth((-94-x)/4.)
        # A shallow basin holds water even at the minimum tide.
        radius=hypot((x+122.72)*.89,z+11.64)
        lagoon=-.5+.91*smooth((radius-1.08)/1.37)
        h += (lagoon-h)*smooth((5.-radius)/2.25)
        if -122.6<x<-114 and -8.3<z<.8:
            h=max(h,.087)
        v.co.z=h
    geo.update()
    tree=BVHTree.FromPolygons([v.co[:] for v in geo.vertices],[p.vertices[:] for p in geo.polygons])
    def floor(u,v):
        return tree.ray_cast((u,-v,38),(0,0,-1))[0].z
    # Shift obstructing rocks to the shoulder. Keep corals below low water.
    for o in sorted(d.collections['Scatter'].objects,key=lambda ob:ob.name):
        x,n,h=o.location
        z=-n
        if not (-133<x<-94 and -23<z<10):
            continue
        if o.name.startswith('P_Coral') and floor(x,z)>-1.1:
            z=10.7+rng.random()*2
            o.location=(x,-z,floor(x,z)-.09)
        elif o.name.startswith('P_Rock'):
            r,_=routes(x,z)
            if r<1.82+o.dimensions.x*.47 or hypot(x+123,z+12)<4:
                if z>0:
                    z=9.4+rng.uniform(-.5,1.4)
                elif z<-9:
                    z=-19.8-rng.random()*2
                else:
                    x=-129.8
            o.location=(x,-z,floor(x,z)-o.dimensions.z*.25)
        elif o.name.startswith(('P_Tree','P_Bush','P_Palm')):
            o.location.z = floor(x,z)-.17
    for o in list(d.collections['Lagoon • Shoreline'].objects)+list(library.objects):
        x,n,h=o.location
        if hypot(x+97.35,n-15.82)<2.4 and o.data.name in ('DriftTimber','WindSnag','Daisies','Agave'):
            new_n=n-2.52
            o.location=(x,new_n,floor(x,-new_n)+h-floor(x,-n))
    for o in list(library.objects):
        x,n,h=o.location
        if 68<x<76 and 33.05<-n<34.93 and o.data.name in ('Agave','Meadow'):
            o.location.y-=2.61
            o.location.z=floor(x,-o.location.y)-.03
        if -133<x<-94 and -23<-n<10:
            height=floor(x,-n)
            if height<.96 or routes(x,-n)[0]<1.27:
                d.objects.remove(o,do_unlink=True)
            else:
                o.location.z=height-.03


def scallop(Model,paint):
    m=Model()
    shell=[paint('Nacre',(.97,.824,.589)),paint('Opal',(.214,.754,.719)),
           paint('ShellEdge',(.96,.447,.127)),paint('ShellReef',(.056,.317,.397))]
    def at(i,j,top):
        t=j/9.
        a=(i/48-.5)*2.24
        ridge=.5+.5*cos(i*pi/2)
        radius=t*(.48+.029*ridge)
        return (.97*radius*sin(a),(-.032-(.151+.052*ridge)*sin(t*pi*.91)*cos(a*.72)) if top else .012+.052*sin(t*pi),
                radius*cos(a)-.19)
    for i in range(48):
        for j in range(9):
            for top in [False,True]:
                q=[at(i,j,top),at(i,j+1,top),at(i+1,j+1,top),at(i+1,j,top)]
                if j==0: q.pop()
                color=2 if j==8 else (i//2%2 if j>=5 else 1+i//2%2*2)
                m.face(q if top else q[::-1],shell[color])
        m.face([at(i,9,True),at(i+1,9,True),at(i+1,9,False),at(i,9,False)],shell[0])
    for i in [0,48]:
        for j in range(9):
            m.face([at(i,j,True),at(i,j+1,True),at(i,j+1,False),at(i,j,False)],shell[2])
    pod(m,(0,-.13,-.067),(.063,.073,.067),[shell[0]],12)
    return m.mesh('TideOpal')


def dress(Model,place,paint,ground,library,harvest,fern):
    rare=scallop(Model,paint)
    place(rare,(-122.7,11.62,-.23),0,1,harvest)
    white=paint('ShellMilk',(.962,.917,.76))
    peach=paint('ShellLip',(.88,.566,.317))
    stone=paint('RockForeshore',(.152,.207,.234))
    crust=paint('RockSalt',(.258,.286,.324))
    # Offset rows along a stepped plinth at the foot of the existing arch.
    m=Model()
    for level in range(3):
        z=.249+level*.255
        for i in range(20):
            u=(i+.081*sin(i*5+level))/19
            x=-115.-7.*u
            n=-1.24+.99*u**5+level*.213+.084*sin(9*u)
            size=.95+.129*sin(i*3.1+level*5.3)
            # Ribbed, alternating half-valves forming the tide lines.
            for j in range(10):
                pts=[(x,n,z-.06)]
                for k in (j,j+1):
                    a=-1.07+k*.214+.13*sin(i*1.72+level*3)
                    pts.append((x+.186*sin(a)*size,n-.075*sin(pi*k/10),z-.06+.213*cos(a)*size))
                m.face(pts,white if j%4 else peach)
        for i in range(24):
            def p(j,high):
                t=j/24.
                return (-114.8-7.37*t,-1.182+.88*t**5+level*.213+.085*sin(9*t)+.13*high,z-.21+.31*high)
            a,b,c,e=p(i,0),p(i,1),p(i+1,1),p(i+1,0)
            m.face([a,e,c,b],stone if (i+level)%3 else crust)
            m.face([b,c,(c[0],1.68,c[2]),(b[0],1.68,b[2])],crust)
    place(m.mesh('ShellLines'),(0,0,0),collection=library)
    m=Model()
    pod(m,(0,0,0),(.59,.46,.47),[stone,crust],9,.11)
    pebble=m.mesh('PoolSlab')
    # Mussel beds, sea fans and a few ochre sea stars flank the low path.
    coral=paint('StarOchre',(.951,.235,.072))
    wrack=paint('Kelp',(.053,.283,.14))
    m=Model()
    for i in range(10):
        def star(k):
            a=k*tau/10
            r=.123 if k%2 else .362
            return (cos(a)*r,sin(a)*r,.018)
        m.face([(0,0,.109),star(i),star(i+1)],coral if i%2 else peach)
    starfish=m.mesh('TideStar')
    m=Model()
    for i in range(12):
        a=i*2.4
        p=(.24*cos(a),.22*sin(a),0)
        pod(m,p,(.119,.116,.153),[stone,crust],7)
        if i%3==0:
            leaflet(m,p,a,.23,.085,rng.uniform(.27,.68),wrack)
    mussels=m.mesh('Wrack')
    for i in range(67):
        a=i*.185
        x=-119.5+(6.84+.63*sin(i*5.35))*cos(a)
        n=3.4+(7.36+.98*sin(i*6.5))*sin(a)
        if x>-115: continue
        ob=d.objects['Terrain'].ray_cast(Vector((x,n,28)),Vector((0,0,-1)))
        if ob[0] and -.36<ob[1].z<.62:
            q=ob[1]
            place(pebble,q-Vector((0,0,.071)),a,(rng.uniform(.32,1.82),rng.uniform(.46,1.14),rng.uniform(.27,.78)),library)
            size=rng.uniform(.52,1.02)
            if i%3:
                place(mussels,q+Vector((.28,-.24,0)),i*2.4,size,library)
    for x,n in [(-115.4,-1.76),(-120.7,-1.46),(-121.6,-2.23),(-123.7,3.1),(-124.55,8.9),(-122,9.58)]:
        ob=d.objects['Terrain'].ray_cast(Vector((x,n,25)),Vector((0,0,-1)))
        if ob[0]:
            place(starfish,ob[1],x,rng.uniform(.71,1.08),library)
    for i in range(38):
        a=i*tau/38
        if cos(a)<-.28 and abs(sin(a))<.71: continue
        x,n=-122.72+3.06*cos(a),11.64+2.71*sin(a)
        if routes(x,-n)[0]<1.34: continue
        place(pebble,(x,n,.31),a,rng.uniform(.76,1.52),library)
    for j in range(13):
        x=-114.7-j*.645
        n=.48+max(0,j-10)*.25
        place(pebble,(x,n,.51),rng.random()*tau,(1.34,1.32,1.34),library)
    for x,n in [(-106,18),(-113,17.7),(-110,13.5),(-115,13.8),(-104,18.1),(-109,-2.43)]:
        for i in range(5):
            u,v=x+rng.uniform(-.71,.71),n+rng.uniform(-.36,.36)
            ob=d.objects['Terrain'].ray_cast(Vector((u,v,28)),Vector((0,0,-1)))
            if ob[0] and ob[1].z>1:
                place(fern,ob[1],rng.random()*tau,rng.uniform(.73,1.18),library)
    tunnel(Model,place,paint,library)
    orchard(Model,place,paint,ground,library)


def tunnel(Model,place,paint,library):
    bark=d.materials['P3_WoodDark']
    bronze=d.materials['P3_WoodLight']
    green=paint('BushCopper',(.165,.393,.068))
    bud=paint('BushWind',(.422,.625,.155))
    amber=paint('AmberCap',(.815,.333,.061))
    # Paired tangles withdraw into the passage walls from the inside.
    for side,tag in [(-1,'L'),(1,'R')]:
        m=Model()
        for i in range(8):
            v=Vector((side*.33*i,.08*sin(i),4.7))
            for j in range(1,11):
                f=j*.1
                q=Vector((side*(i*.33+.172*sin(i+j*.84)-.15*f),.124*sin(j+i),4.7-4.74*f))
                m.rod(v,q,.117+.073*cos(i+f),bark if i%2 else bronze,7,.89)
                if j%2:
                    leaflet(m,q,rng.uniform(-pi,0),.39,.13,-.13,green if i%3 else bud)
                v=q
        place(m.mesh('Briar'+tag),(-30.22,47,10.76))
    m=Model()
    for j in range(6):
        u,v=rng.uniform(-.22,.22),rng.uniform(-.22,.22)
        z=rng.uniform(.17,.5)
        m.rod((u,v,-.13),(u,v,z),.048,bronze,6,.77)
        pod(m,(u,v,z),(.149,.159,.081),[bronze,amber],9,.22)
    fungi=m.mesh('HoneyMycena')
    for i in range(14):
        n=38+i
        x=-30.4+1.23*sin((n-38)*.365)+.95*smooth((n-45)/6)
        u=x+(-1 if i%2 else 1)*(1.54+.16*cos(.84*n))
        place(fungi,(u,n,10.46+1.03*smooth((n-38)/16)),rng.random()*tau,rng.uniform(.51,1.09),library)


def orchard(Model,place,paint,ground,library):
    bark=d.materials['P3_WoodDark']
    sap=d.materials['P3_WoodLight']
    wood=d.materials['P3_Wood']
    fern=paint('BushMoss',(.215,.419,.044))
    skin=paint('OrangePeel',(.977,.231,.019))
    flesh=paint('Pith',(1,.747,.271))
    # Hollow flared buttress facing the squirrel's last turn.
    tree=min((o for o in d.collections['Scatter'].objects if o.name.startswith('P_Tree')),
             key=lambda o:hypot(o.location.x-78.4,o.location.y+31.3))
    x,n=tree.location.xy
    z=ground(x,n)[0]
    m=Model()
    pod(m,(0,-.58,.47),(.71,.3,.54),[bark],12)
    for j in range(7):
        last=None
        for i in range(13):
            a=i*pi/12
            p=Vector((cos(a)*(.695+.034*j),-1.065+.119*j,.028+(.947+.091*j)*sin(a)))
            if last is not None:
                m.rod(last,p,.127,wood if j%2 else bark,8)
                if j==0:
                    m.rod(last+Vector((0,-.09,.02)),p+Vector((0,-.09,.02)),.052,sap,6)
                if i%2==0 and j in [1,4,5]:
                    leaflet(m,p,i,.42,.14,.22,fern)
            last=p
    for j in range(9):
        a=tau*j/9
        if sin(a)<-.57: continue
        base=Vector((.13*cos(a),.13*sin(a),1.96+rng.random()*.55))
        elbow=Vector((.89*cos(a),.89*sin(a),.43))
        root=Vector((1.77*cos(a+.29),1.77*sin(a+.29),-.095))
        m.rod(base,elbow,.218,wood,8,1.18)
        m.rod(elbow,root,.259,bark,8,.21)
    for j in range(30):
        a=tau*j/30
        leaflet(m,(.37*cos(a),-1.11+.25*sin(a),.065),a,.31,.104,.075,fern if j%4 else sap)
    place(m.mesh('OrchardHollow'),(x,n,z-.045),-.92)
    print('HOLLOW',x,z,-n)
    m=Model()
    for j in range(3):
        a=j*2.1
        def loop(t,s):
            angle=a+t*.81
            return ((.34*t+.05*s)*cos(angle),(.34*t+.05*s)*sin(angle),.022+.088*sin(4*t)**2)
        for i in range(8):
            t=i/8
            for side in [-1,1]:
                m.face([loop(t,0),loop(t,side),loop(t+.125,side),loop(t+.125,0)],skin if side==1 else flesh)
    peel=m.mesh('OrchardPeel')
    for x,z in [(65.46,32.4),(67.32,32.71),(69.57,33.46),(72.34,33.63),(74.51,33.79),(76.7,33.09)]:
        place(peel,(x,-z,ground(x,-z)[0]+.017),rng.random()*tau,rng.uniform(.86,1.23),library)
