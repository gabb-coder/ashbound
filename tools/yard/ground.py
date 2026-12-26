# What is let into the ground and what grows out of it, for the lanes where
# nothing may stand. Read by build_yard_plan.py after works.py.

# --- R1 the tramway's old line from the south gate, flush among its setts ------
def curve(points,step):
    """Points every `step` m or so along a smooth line through `points`."""
    fine=[]
    for i in range(len(points)-1):
        a,b,c,d=points[max(i-1,0)],points[i],points[i+1],points[min(i+2,len(points)-1)]
        for k in range(24):
            t=k/24; fine.append(tuple(.5*(2*b[j]+(c[j]-a[j])*t+(2*a[j]-5*b[j]+4*c[j]-d[j])*t*t+(3*b[j]-a[j]-3*c[j]+d[j])*t**3) for j in(0,1)))
    fine.append(points[-1]); far=[0]
    for p,q in zip(fine,fine[1:]): far.append(far[-1]+math.dist(p,q))
    n=round(far[-1]/step)*2; out=[]; i=0
    for k in range(n+1):
        want=far[-1]*k/n
        while i<len(far)-2 and far[i+1]<want: i+=1
        t=(want-far[i])/max(far[i+1]-far[i],1e-9); out.append(tuple(fine[i][j]+(fine[i+1][j]-fine[i][j])*t for j in(0,1)))
    return out   # every other one is the middle of a piece
line=curve([(SIDING,TRACK+19.8),(29.6,6),(25,10.8),(18,12.6),(11,12.2),(5.2,12.8),(.4,15),(-2.4,18.6),(-3.5,24),(-3.6,31),(-3.6,104)],4.4)
for i in range(0,len(line)-2,2):
    a,m,b=line[i],line[i+1],line[i+2]
    l=math.dist(a,b); dx,dz=(b[0]-a[0])/l,(b[1]-a[1])/l
    bow=(m[0]-(a[0]+b[0])/2)*-dz+(m[1]-(a[1]+b[1])/2)*dx    # toward the piece's own +z
    if bow<0: dx,dz,bow=-dx,-dz,-bow
    x,z=(a[0]+b[0])/2-dz*bow/2,(a[1]+b[1])/2+dx*bow/2
    box('R1 rails among their setts',x,z,round(l,2),.05,round(1.9+bow,3),math.degrees(math.atan2(-dz,dx)),0,'rails_set',seed=i//2%8)

# --- R2 dead grass and moss: in the joints of the floors, where nobody walks ----
LOW=((-4,-1,8,11),(-2,6,12,20),(-13.5,-18,10.5,-3),(-16,82,10,104))
def flat_to(x,z,rx,rz,high): return .05 if any(x+rx>a and x-rx<c and z+rz>b and z-rz<d for a,b,c,d in LOW) else high
for i,(x,z,rx,rz) in enumerate(((-4.6,3.4,4,3),(5,4.6,4,3),(-1.2,-1.6,5,2.4),(-7.6,8.4,3,3.4),(10.6,8.6,3,3),(-9,16.6,4,3.4),(14.6,13,3.4,3),(3.4,24.6,5,3),(-6,28,4,4),(-2,37,5,4),(8.6,33,3,4),(-7,47,3,5),(1,55,4,5),(-5,66,4,5),(6.8,72,3,5),(-2,80,5,4),
 (-16.6,-3.4,2.8,3),(-20.6,4.6,3,3.4),(-24.4,-6.6,3,3),(-29,-13,3,3),(-19.6,-19.4,3,2.6),(-12.6,-29,3.4,3),(17.4,-8.4,3.4,2.6),(21,2.4,3.4,3),(14.4,-16.6,3,3),(22.6,-17,3.4,3),(28,-14.6,2.4,4),(17.4,-28.6,3.4,2.6),
 (-4.6,-34,4,3),(4.6,-41,4,4),(-8.4,-47,4,3.4),(8.6,-52,4,3.4),(-9.6,-60,3,5),(9.4,-60,3,5),(-6.4,-80,4,4),(7,-83,4,4),(-5.6,-98,4,4),(6,-104,4,4),(124.4,-34,3,3),(126.4,-28.6,2.6,2.4),(3.6,-187,4,2.6),(-4.4,-189,3.6,2.4))):
    box('R2 what grows between the flags',x,z,2*rx,flat_to(x,z,rx,rz,(.17,.13,.2)[i%3]),2*rz,(12*i)%30-15 if flat_to(x,z,rx,rz,1)>.05 else 0,0,'joint_growth',seed=i)

# --- R3 the same along the foot of what stands about: two sides of each ---------
for i,(kind,x,z,yaw) in enumerate(STOOD):
    sx,h,sz=STOCK[kind]
    for side in ((0,3) if i%2 else (0,1)):
        long,out=((sx,sz) if side%2==0 else (sz,sx))
        px,pz=loc(x,z,yaw+90*side,(-.1,.12)[i%2]*long,out/2+.27)
        # In front of a door it is trodden down, and on the course nothing is added.
        if kind=='tarred_shed' and side==0 or any(a-1<px<c+1 and b-1<pz<d+1 for a,b,c,d in LOW): continue
        box('R3 grass along the foot of the stock',px,pz,round(long*.86,2),(.26,.2,.3)[i%3],.55,yaw+90*side,0,'wall_growth',seed=i+side)
for n,(b,o,s) in LEVEL.items():
    if not n.startswith(('Monolith','Arch','FallenSlab')) or n=='ArchLintel': continue
    for side in range(4):
        x,z,yaw=by_level(n,.1*s[0],.24,side); box('R3 grass along the foot of a stack',x,z,round(s[0 if side%2==0 else 2]*.7,2),.28,.6,yaw,0,'wall_growth',seed=len(n)+side)

# --- R4 what the work left in the lanes -------------------------------------------
for i,(x,z,l,yaw) in enumerate(((-10.6,4.6,7.2,16),(-8.4,24,7.2,70),(10.6,26.4,6,-52),(-23.2,-2.6,7.2,64),(19.6,-3.6,6,-24),(-8,40.6,7.2,84),(-9.4,-39,7.2,38),(12,-46.4,6,80),(9.4,-68,7.2,78),(-18.6,-10.6,5,4))):
    box('R4 planks for the barrows',x,z,l,.05,.75,yaw,.4,'barrow_run',seed=i)
for i,(x,z,yaw) in enumerate(((1.7,3.7,0),(-7.6,1.4,90),(11.6,-1.4,20),(1.6,31.4,0),(2.4,-47,0),(-14,8,40))): box('R4 a drain',x,z,1.2,.05,.9,yaw,0,'drain_cover',seed=i)
for i,(x,z,yaw) in enumerate(((-7.2,11.7,30),(13.6,21,0),(-16.8,6.6,70),(20.4,-13.6,10),(-6,-52,0),(125.6,-29.6,0))): box('R4 a wheel that came off',x,z,1.3,.14,1.3,yaw,.3,'wheel_down',seed=i)
for i,(x,z,yaw) in enumerate(((-10.4,19.4,-34),(12.8,6,58),(17.4,-46.4,20),(-20.4,-3.8,100),(7.6,-57,66),(-6.6,-190,24))): box('R4 a ladder left lying',x,z,4.4,.12,.56,yaw,.3,'ladder_down',seed=i)
for i,(x,z,yaw) in enumerate(((-5.6,15.6,20),(7.4,15.4,70),(1.4,43,0),(-8.8,-3.2+4,40),(4.8,-33,60))): box('R4 a rope',x,z,1.6,.05 if i<4 else .15,1.6,yaw,0,'rope_down',seed=i+2)
for i,(x,z,yaw) in enumerate(((-6.4,10.4,20),(9.4,1.6,80),(0,27,140),(15,17.6,30),(-13,24.6,0),(2,61,60),(-6,-26.4-14,20))): box('R4 chips and grit',x,z,4.2,.05 if i<2 else .12,3,yaw,0,'chip_spread',seed=i+1)
for i,(x,z,yaw) in enumerate(((-12.4,15.6,0),(15.4,-10.6,30),(-18,-26.6,20),(24.4,16.4,50),(-29,-1.4,80))): box('R4 straw from the packing',x,z,2.8,.1,2.2,yaw,0,'straw_down',seed=i)
