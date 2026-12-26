# --- Buildings ---------------------------------------------------------------
building('Y1','Y1 long hall',(-58,-32),0,(36,12),6,.7,[
 (N,3,4.4,1.4,3,WHOLE),(N,9,10.4,1.4,3,WHOLE),(N,16,17.4,1.4,3,WHOLE),(N,23,24.4,1.4,3,WHOLE),(N,27,32,.9,SKY,FALLEN),
 (EA,4.3,7.7,0,4,WHOLE),
 (S,2,5,0,4.2,WHOLE),(S,8,11,0,4.2,WHOLE),(S,14,17,0,4.2,WHOLE),(S,18,25,0,SKY,FALLEN),(S,28,31,0,4.2,WHOLE)],
 gable=10.8,left=(.5,1),roof=1,trusses=(3.5,8.5,13.5),burn=.9,seed=1)
for x,z in((-46,-29.4),): box('Y1b sawn block in the long hall',x,z,2.6,.9,1.4)
building('Y2','Y2 tool-dressing shed',(-41,10),0,(10,8),3.6,.6,[
 (N,3,8.4,0,SKY,WHOLE),(EA,3.2,4.8,1.4,2.7,WHOLE),(W,5,8,0,SKY,FALLEN)],ridge='Z',gable=6.4,left=(0,1),burn=.8,seed=2)
recipe('Y2_derrick',"Y2 mason's derrick",'stone_derrick',-53,13)
building('Y3','Y3 cart shed',(74,5.5),0,(24,7),6.4,.6,[
 (N,3,4.4,3.8,5.2,WHOLE),(N,8,9.4,3.8,5.2,WHOLE),(N,14,17,0,SKY,FALLEN),(N,19,20.4,3.8,5.2,WHOLE),(EA,3.6,7,.9,SKY,FALLEN)],
 tops=((6.4,5),(4.6,3.4),(0,0),(6.2,3.4)),roof=3,rf=(0,13),burn=.6,seed=3)
# The last one of either row is burnt down to a stub nobody runs into.
for i,h in enumerate((3.4,3.3,3.4,3.1,.3)): box('Y3b post of the cart shed',66+4*i,8.8,.3,h,.3,burn=.7)
recipe('Y3_cart_1','Y3 cart in the shed','hand_cart',69.8,5.7,100,1)
recipe('Y4','Y4 water tank','water_tank',56,-30,8)
building('Y5','Y5 tool shed',(-38,26),0,(5,4),3,.5,[(N,1,3.2,0,2.4,WHOLE),(EA,1.1,3.5,0,SKY,FALLEN)],gable=4.7,left=(1,0),burn=.7,seed=5)
building('Y6','Y6 oil store',(67.7,27.5),0,(3.4,3),3,.1,[],tops=((3,3),(3,3),(0,0),(0,0)),burn=.5,seed=6,material='iron')
recipe('Y6_drums','Y6 oil drums','oil_drums',61.6,26.6)
recipe('Y7','Y7 weighbridge','weighbridge',74,20)
building('Y8','Y8 slab store',(22.5,68),0,(11,24),5,.7,[
 (N,4,7,0,3.6,WHOLE),(EA,4,5.4,1.4,3,WHOLE),(EA,11,17,0,SKY,FALLEN),
 (W,3,6.4,0,3.8,WHOLE),(W,10,13.4,0,SKY,FALLEN),(W,17.6,21,0,3.8,WHOLE)],
 ridge='Z',gable=8.8,left=(.7,1),roof=1,trusses=(17.4,21),burn=.6,seed=8)
for x,z in((18.45,64.2),(26.55,62)): box('Y8b slab block inside',x,z,1.4,.9,2.4)
building('Y9',"Y9 wheelwright's",(-22.5,62),0,(11,24),4,.6,[
 (S,4,7,0,SKY,WHOLE),(W,5,6.4,1.4,2.8,WHOLE),(W,12,15.4,0,SKY,FALLEN),(W,19,20.4,1.4,2.8,WHOLE)],
 tops=((4,4),(0,0),(4,4),(4,4)),ridge='Z',gable=7.4,left=(1,0),burn=.8,seed=9)
for i,h in enumerate((3.8,3.7,.3,3.8,3.2)): box("Y9b post of the wheelwright's front",-17.2,54.4+3.8*i,.3,h,.3,burn=.8)
for i in range(3): recipe('Y9_rack_%d'%(i+1),'Y9 rack of charred baulks','baulk_rack',-31.4,54+6.2*i,90+(2,-4,6)[i],i+1)
recipe('Y9_cart',"Y9 cart before the wheelwright's",'hand_cart',-20.4,45.8,70,3)
building('Y16','Y16 lime store',(84,-88),0,(12,20),5,.7,[
 (EA,9,14,0,SKY,FALLEN),(S,4.5,7.5,0,3.4,WHOLE),(W,3,4.4,1.4,3,WHOLE),(W,8,12,0,4,WHOLE)],
 ridge='Z',gable=9.4,left=(1,.4),burn=.5,seed=16)
# A lodge at either gate, the masons' own row behind the first stack, and what
# the second line is seen through.
building('Y34','Y34 lodge of the south gate',(-19.6,104.65),0,(5.6,6.1),3.4,.5,[
 (N,1.6,4,0,2.5,WHOLE),(EA,1.4,2.7,1.4,2.5,WHOLE),(W,2.2,5,0,SKY,FALLEN)],ridge='Z',gable=5.6,left=(1,.6),roof=1,trusses=(1.6,3.4),burn=.5,seed=11)
building('Y35','Y35 lodge of the east gate',(100.85,9.2),0,(5.7,6),3.4,.5,[
 (W,1.2,3.6,0,2.5,WHOLE),(S,1.6,2.9,1.4,2.5,WHOLE),(N,2,4.8,0,SKY,FALLEN)],ridge='X',gable=5.4,left=(1,0),burn=.6,seed=12)
building('Y36',"Y36 the masons' row",(-47,-72),8,(20,5.6),3.2,.55,[
 (S,2,4.2,0,2.4,WHOLE),(S,5,6,1.4,2.3,WHOLE),(S,8.8,11,0,2.4,WHOLE),(S,13.5,18.5,0,SKY,FALLEN),
 (N,3,4.2,1.4,2.3,WHOLE),(N,9,13,0,SKY,FALLEN),(EA,1.6,4,0,SKY,FALLEN)],
 ridge='X',gable=5.6,left=(1,0),roof=1,trusses=(3,6.4),burn=.7,seed=13)
building('Y37','Y37 saw house',(65,-75.5),-6,(15,9),4.2,.6,[
 (S,2,5,0,3.2,WHOLE),(S,8,13,0,SKY,FALLEN),(W,3,6,0,SKY,WHOLE),(N,4,5.4,1.4,2.8,WHOLE),(N,9,10.4,1.4,2.8,WHOLE)],
 tops=((4.2,4.2),(4,2.8),(4.2,4.2),(4.2,4.2)),ridge='X',gable=7.4,left=(1,0),roof=1,trusses=(3.4,6.6),burn=.7,seed=14)
box('Y37b frame saw over its last block',63,-75.9,4.6,3.4,2.4,-6,.5,'saw_frame')
box('Y37b block waiting for the saw',54.6,-73,2.6,.9,1.3,80)
box('Y38 loading platform',75,-16,11,1,2.45,3,.7,'loading_dock')
for i,h in enumerate((3.6,3.1)): box('Y38b post of its roof',71+5*i,-17.6,.26,h,.26,3,burn=.8,kind='post')
building('Y28',"Y28 masons' lodge",(74,46),-9,(12,8),3.6,.6,[
 (N,4,7,0,SKY,WHOLE),(EA,2.5,5.5,0,SKY,FALLEN),(S,2,3.4,1.4,2.4,WHOLE)],
 tops=((3.6,3.6),(3,3),(3.6,3),(3.6,3.6)),gable=7,left=(1,0),burn=.6,seed=28)
building('Y29','Y29 tile store',(-68,62),12,(10,18),4.4,.6,[
 (EA,2,5,0,3,WHOLE),(EA,12,16,0,SKY,FALLEN),(S,3.5,6.5,0,3,WHOLE),(W,8,11,0,SKY,FALLEN)],
 tops=((4.4,4.4),(4.4,3),(4,4),(4.4,4.4)),ridge='Z',gable=8.2,left=(1,.2),roof=1,trusses=(2.5,5.5),burn=.6,seed=29)
x,z=loc(-68,62,12,9,-2.3); recipe('Y29_tiles','Y29 stacks of tiles','tile_stack',x,z,12,1)
# --- Plant and stock ---------------------------------------------------------
recipe('Y15','Y15 loading gantry','loading_gantry',-27,-98)
box('Y15b chips under the gantry',-25.5,-95.4,5,.14,3.6,20,kind='chip_spread')
recipe('Y18','Y18 sheerlegs','sheerlegs',38,-25)
recipe('Y19','Y19 kerb stock','kerb_stock',37,-1)
recipe('Y20_cart_1','Y20 hand cart','hand_cart',20,27.2,-25,5)
recipe('Y21','Y21 bankers','banker_row',-33,-7)
box('Y30 spoil tip',-76,-104,12,1,10.4,20,0,'mound'); box('Y30 what ran down from the tip',-69,-100.6,7,.28,5,30,.1,'spill'); box('Y30 what ran down from the tip',-82,-101,6,.28,5,100,.1,'spill')
recipe('Y31','Y31 weathering racks','weathering_rack',-52,-120,6)
recipe('Y32','Y32 cart stand','cart_stand',60,62,20)
# --- Walls: whole 2.8, broken 0.9. Rubble (0.3) and gaps are not solid. -------
H,B=2.8,.9
def run(name,ax,c,parts):
    for a,b,h in parts:
        m,l=(a+b)/2,b-a
        kind='yard_wall' if h>B else 'yard_wall_broken'
        if ax=='x': box(name,m,c,l,h,.6,180 if c>0 else 0,burn=.3,kind=kind)
        else: box(name,c,m,l,h,.6,-90 if c>0 else 90,burn=.3,kind=kind)
run('Y14S boundary, south','x',108,[(-100,-90,H),(-86,-70,H),(-70,-62,B),(-58,-36,H),(-31.5,-26,H),(-26,-19,B),(-19,-15.75,H),(15.75,22,H),(33,56,H),(60,64,H),(64,72,B),(76,90,H),(94,104,H)])
run('Y14E boundary, east','z',104,[(-128,-119,H),(-115,-100,H),(-100,-90,B),(-86,-79,H),(-75,-58,H),(-58,-50,B),(-46,-22,H),(-9,12.5,H),(27.5,50,H),(65,89,H),(94,107.7,H)])
run('Y14W boundary, west','z',-100,[(-143,-126,H),(-126,-118,B),(-114,-108,H),(-104,-80,H),(-70,-65,H),(-61,-44,H),(-44,-37,B),(-30,-6.7,H),(6.7,16,H),(20,36,H),(36,45,B),(49,56,H),(60,84,H),(94,107.7,H)])
run('Y14N boundary, north','x',-160,[(-84,-72,H),(-72,-64,B),(-60,-36,H),(-26,-5.3,H),(5.3,26.5,H),(30,39,B),(43,66,H)])
for x in(-15,15): box('Y10 pier of the south gate',x,108,1.5,6,1.5)
for x in(-4.6,4.6): box('Y11 pier of the north gate',x,-160,1.4,4.8,1.4)
box('Y11b fallen cap of the north gate',7.6,-157,1.6,.6,1.2,20)
box('Y12 pier of the east gate',104,13.2,1.4,5,1.4); box('Y12 pier of the east gate, broken',104,26.8,1.4,3,1.4)
box('Y13 pier of the west gate',-100,-6,1.4,5,1.4); box('Y13 pier of the west gate, broken',-100,6,1.4,3.6,1.4)
run('Y22 division wall','z',-50,[(22,32,H),(32,38,B)]); 
run('Y22 division wall','x',34,[(66,76,H),(76,82,B)]); run('Y22 division wall','z',40,[(56,66,H)])

# --- The level's own pieces, faced -------------------------------------------
TOWERS=(('MonolithA',3.4,.6),('MonolithB',2.2,.5),('MonolithC',4.2,.7),('MonolithD',2.8,.4),('MonolithE',2.0,.5),('MonolithF',3.2,.4))
# Sides nobody looks at from the middle have no more than the small stones.
TURNED_AWAY=(('A',1),('C',2),('C',3),('D',2),('F',3))
for i,(n,crown,burn) in enumerate(TOWERS):
    s=LEVEL[n][2]; seed=i+8*(i%3)
    on_level(n,'The great stack %s'%n[-1],'stone_tower',s,seed=seed,burn=burn)
    on_level(n,'What is left of its head','tower_crown',(s[0]-.1,crown,s[2]-.1),up=s[1],seed=seed,burn=burn)
    for k,share in enumerate((.42,.78)): on_level(n,'An iron band round it','tower_strap',(s[0],.16,s[2]),up=round(s[1]*share,2),seed=i+k*3)
    # What came off its head lies at its foot, most of it on two sides.
    for side in range(4):
        big=side in ((2,3) if n[-1]=='B' else ((-i)%4,(1-i)%4)); long=s[0 if side%2==0 else 2]
        x,z,yaw=by_level(n,(-1)**(side+i)*.4,.55 if big else .3,side)
        if big: box('S%s stones at the foot of a stack'%n[-1],x,z,min(long+1.2,6.4) if big else 2.4,.3 if big else .22,2.6 if big else 1.2,yaw,.3,'spill')
        if big and not (n[-1] in 'BE' and side!=2) and (n[-1],side) not in TURNED_AWAY:
            x,z,yaw=by_level(n,(-1)**side*long*.22,.56,side)
            box('S%s a fallen course'%n[-1],x,z,(2.6,2.0)[side%2],(.95,.8)[(side+i)%2],1.15,yaw+(4,-5,3,-4)[side],.3,'fallen_course')
for n in('ArchLeft','ArchRight'):
    s=LEVEL[n][2]
    on_level(n,'A pier of the arch','stone_tower',(s[0],s[1]-.55,s[2]),seed=3 if n=='ArchLeft' else 6,burn=.35)
    on_level(n,'What its lintel beds on','arch_pad',(s[0],.55,s[2]),up=s[1]-.55,seed=2)
    on_level(n,'An iron band round it','tower_strap',(s[0],.16,s[2]),up=9.4 if n=='ArchLeft' else 4.6,seed=1)
    side=3 if n=='ArchLeft' else 1
    x,z,yaw=by_level(n,.4,.3,side); box('SX stones by the arch',x,z,4.6,.28,1.7,yaw,.3,'spill')
on_level('ArchLintel','The lintel of the arch','arch_lintel',LEVEL['ArchLintel'][2],seed=1,burn=.4)
on_level('ArchLintel','What is left over it','parapet_ruin',(25.4,1.5,4.2),up=3,seed=4,burn=.5)
on_level('Wall','The high wall','works_wall',LEVEL['Wall'][2],seed=2,burn=.35)
for n in('Curb','StepLow','StepMid','StepHigh','Ramp','FallenSlab'):
    on_level(n,'Worn stone over the course','slab_faced',LEVEL[n][2],seed=len(n)%8)
on_level('PlankBarrier','Boards of the barrier','planks_faced',LEVEL['PlankBarrier'][2],seed=1)
on_level('SteelPlate','A frame round the plate','plate_faced',LEVEL['SteelPlate'][2],seed=1)

# --- The ground --------------------------------------------------------------
VENTS=((6.5,-17),(-7,-20),(15,-3),(-15,3),(1,11),(-20,-38),(24,-44))
FLOORS=((-1,-4,7,6),(10,4,6,5),(-10,14,6,5),(17,-14,6,6),(-19,-10,5,7),(0,-36,5,8),(9,-46,5,6),(-10,-46,6,5),(22,-28,6,4),(-20,20,5,4),(2.4,21,3,2.5),(2.4,30,5,5),(3,47,5.4,6),(2.6,64,5,7),(3,84,5.4,6),(-8.6,46,4,5),(-3.6,7,4.4,4),(4,5,3.4,3),(6.6,16.4,3.4,3),(2.4,39,5,3),(14.4,24.4,3.4,2.6),(-22,2,3.4,5.4),(18,-7.6,4.4,3.2),(-58,-21,16,3.6),(74,12.6,12,2.4),(-41,2,7,2.6),(-30,2,8,2.6),(0,-57,4,7),(0,-160,4,14),(48,20,8,2.6))
def floor(name,x,z,rx,rz,seed,yaw=0,high=.1):
    n=max(1,round(rx/5.5)); m=max(1,round(rz/5.5))
    for i in range(n):
        for j in range(m):
            box(name,x-rx+rx/n*(2*i+1),z-rz+rz/m*(2*j+1),2*rx/n+.6,high,2*rz/m+.4,yaw,kind='works_floor',seed=seed+i*3+j)
# Nothing grows in a floor under .08 (kit_works_floor.gd): not where players are put
# down, and not in the west, where no other plant is and one would cost a draw.
for i,(x,z,rx,rz) in enumerate(FLOORS): floor('G1 what is left of the floor',x,z,rx,rz,i,high=.05 if -9<x<12 and -9<z<15 else .075 if x<-50 else .1)
for i,(x,z) in enumerate(VENTS): box('G2 broken ground round a vent',x,z,7.2 if i!=4 else 6.4,.16 if i!=4 else .05,7.2 if i!=4 else 6.4,(20*i)%360,kind='vent_heave',seed=i)
def kerbs(name,ax,c,a,b):
    n=round((b-a)/10); l=(b-a)/n
    for i in range(n):
        m=a+l*(i+.5); x,z=(c,m) if ax=='x' else (m,c)
        if any(math.hypot(max(abs(vx-x)-(l/2 if ax=='z' else 0),0),max(abs(vz-z)-(l/2 if ax=='x' else 0),0))<2.2 for vx,vz in VENTS): continue
        box(name,x,z,l,.14,.28,90 if ax=='x' else 0,kind='kerb_line',seed=i+int(abs(c)*3))
for c in(-6.6,6.6): kerbs('G3 kerb of the lane in','x',c,27,106)
for c in(-4.6,4.6): kerbs('G3 kerb of the lane north','x',c,-66,-27)
for c in(16.4,23.6): kerbs('G3 kerb of the east road','z',c,60,103)
for c in(-3.4,3.4): kerbs('G3 kerb of the west road','z',c,-99,-28)

# --- Boundary: stays, lamps, what fell in the gaps ---------------------------
GAPS=dict(S=(108,((-88,1),(-33.8,-1),(27,1),(58,-1),(92,1))),E=(104,((-117,1),(-77,-1),(-15,1),(57,-1),(91.5,1))),W=(-100,((-116,1),(-75,1),(-63,-1),(18,1),(88,1))),N=(-160,((-62,1),(-31,-1),(28.2,1),(41,-1))))
for side,(c,at) in GAPS.items():
    for i,(m,way) in enumerate(at):
        x,z=(m+way*1.2,c) if side in 'SN' else (c,m+way*1.2)
        box('B2 stones in a gap',x,z,2.8,.26,2.2,0 if side in 'SN' else 90,.2,'spill')
for i,(x,z) in enumerate(((62,14.6),(-15.6,72),(-60,-5.2),(-22,-66.4))): box('B3 lamp post, dead',x,z,.5,(4.4,4.5,4.3,4.4)[i],.5,37*i,kind='lamp_post')

# --- Lean-tos in the corners --------------------------------------------------
box('B4 lean-to on the long hall',-44,-24.8,5.4,3,2.4,0,.7,'lean_to')
box('B4 lean-to on the slab store',29.2,60.2,5,3,2.4,90,.5,'lean_to')
box('B4 lean-to on the tile store',-74.3,64,5.4,3.1,2.4,-78,.5,'lean_to')

# --- Inside -------------------------------------------------------------------
def inside(name,cx,cz,yaw,items):
    for kind,x,z,sx,h,sz,turn,burn in items:
        px,pz=loc(cx,cz,yaw,x,z); box(name,px,pz,sx,h,sz,yaw+turn,burn,kind)
inside('I1 in the long hall',-58,-32,0,[('roof_down',-5,1.6,5.6,.28,4.6,0,.8),('roof_down',10.5,-1,5.2,.28,4.4,40,.9),('stone_rack',-13.5,-5.0,3.4,1.1,.6,0,.4),('chip_spread',-11,2.6,4.2,.12,3,10,0),('wood_waste',4,3,3.4,.15,2.4,60,.6),('cornice_row',2.6,-4.7,2.8,.75,.7,4,0),('mould_boards',-13.5,5.35,2.6,1.6,.09,180,0),('straw_down',-3,-3.2,2.6,.1,2,20,0)])
inside('I2 in the tool-dressing shed',-41,10,0,[('roof_down',-2.2,-1.6,3.6,.26,2.8,10,.8),('tools_down',2.4,-1.4,2,.1,1.4,30,0)])
inside('I3 in the cart shed',74,5.5,0,[('straw_down',-8.6,.6,3,.1,2.2,0,0),('roof_down',1.4,-.4,4.6,.28,3.6,20,.6),('wood_waste',9,.4,3,.14,2.2,30,.4)])
inside('I5 in the tool shed',-38,26,0,[('roof_down',.5,.2,2.8,.24,2,0,.6)])
inside('I8 in the slab store',22.5,68,0,[('roof_down',0,-7.4,4.8,.28,4.4,0,.7),('roof_down',.6,2.2,4.6,.28,4,60,.7),('chip_spread',-1.6,7.6,4,.12,3.2,0,0),('stone_rack',4.6,-10.4,3,1.1,.6,-90,.3),('tools_down',-1.8,-2.6,2,.1,1.4,70,0),('sleepers_sunk',0,5,6,.09,2.2,90,0)])
inside('I9 in the wheelwright\'s',-22.5,62,0,[('wood_waste',-1,4.6,4.4,.15,3.2,10,.4),('roof_down',.8,-6.4,4.6,.28,4.6,80,.9),('wood_waste',1,9,3,.14,2.4,70,.2),('mould_boards',-4.85,9.4,2.4,1.6,.09,90,.2)])
for z in(58.4,65.8): box('I9 a wheel on its peg',-27.45,z,1.1,1.1,.24,90,.3,'wheel',1.6)
inside('I16 in the lime store',84,-88,0,[('roof_down',0,5,5.6,.28,5,15,.6),('sacks_burst',-3.4,-7.6,2,.26,1.4,20,0),('roof_down',1.4,-4.4,4.6,.28,4,70,.6)])
inside('I28 in the masons\' lodge',74,46,-9,[('roof_down',1.4,.6,4.6,.28,3.6,10,.7),('chip_spread',-2.6,-.4,3.4,.12,2.6,0,0)])
inside('I29 in the tile store',-68,62,12,[('slates_down',.4,-5,4,.2,3.4,0,.3),('roof_down',0,3.4,4.8,.28,4.6,30,.6)])
inside('I34 in the south lodge',-19.6,104.65,0,[('roof_down',.6,.8,3,.24,2.6,20,.5),('tools_down',1.2,-1.4,2,.1,1.4,20,0)])
inside('I35 in the east lodge',100.85,9.2,0,[('roof_down',-.4,.4,3,.24,2.8,60,.6)])
inside('I36 in the masons\' row',-47,-72,8,[('roof_down',5.4,0,4.4,.28,3.2,0,.8),('stone_rack',-8.6,-1.95,2.2,1.05,.55,0,.4),('chip_spread',-5.4,.3,3.4,.12,2.6,0,0),('straw_down',-1.4,.6,2.4,.1,1.8,0,0),('tools_down',-7,1,2,.1,1.4,0,0)])
inside('I37 in the saw house',65,-75.5,-6,[('roof_down',4.4,.6,4.8,.28,4.2,10,.8),('wood_waste',-1,2,3.6,.14,2.4,0,0),('sleepers_sunk',-2,0,8,.09,2.4,0,0)])

# What has come off the walls lies along their feet, now inside, now outside.
def feet():
    k=0
    for id,((cx,cz),yaw,(w,d),t,openings) in BUILT.items():
        for side in range(4):
            long=w if side in (N,S) else d
            ways=sorted((a,b) for s,a,b,sill,head,state in openings if s==side and sill<1)
            at=t; parts=[]
            for a,b in ways+[(long-t,long)]:
                if a-at>2.4: parts.append((at+.3,a-.3))
                at=max(at,b)
            for a,b in parts:
                k+=1
                if k%2 and b-a<7: continue
                size=min(b-a,3.2+k%3); m=a+size/2 if k%2 else b-size/2
                inner=k%3!=2; off=t+.42 if inner else -.42
                x,z=(m-w/2,(off if side==N else d-off)-d/2) if side in (N,S) else ((w-off if side==EA else off)-w/2,m-d/2)
                px,pz=loc(cx,cz,yaw,x,z)
                turn={N:0,EA:-90,S:180,W:90}[side]+(0 if inner else 180)
                box('I0 stones along the foot of a wall',px,pz,round(size,2),.24,(1.1,.9,1.3)[k%3],yaw+turn,.3,'skirt',seed=k%8)
                if k%2 and side!=N: continue
                # Outside, at the other end of the same stretch, dead grass.
                size=min(b-a,3.4); m=b-size/2 if k%2 else a+size/2
                x,z=(m-w/2,(-.27 if side==N else d+.27)-d/2) if side in (N,S) else ((w+.27 if side==EA else -.27)-w/2,m-d/2)
                px,pz=loc(cx,cz,yaw,x,z)
                box('I0 grass along the foot of a wall',px,pz,round(size,2),.26,.55,yaw+{N:180,EA:90,S:0,W:-90}[side],0,'wall_growth',seed=k%8)
feet()

# --- What was put down between ------------------------------------------------
for x,z,l,yaw,i in((-24,-22,9,60,1),(20.5,-20,8,-35,2),(-13,-34,8,20,3),(14,-36,9,75,4),(-16,12,7,-20,5),(24,6,8,95,6),(16.6,19,8,20,7),(-34,-16,9,10,8),(36,-34,9,-30,9),(-30,-62,9,60,10),(52,-46,8,0,11),(-52,2,8,90,12)): box('G4 sleepers of a sledge way',x,z,l,.09,2.2,yaw,0,'sleepers_sunk',seed=i)
for x,z,a,b,yaw,i in((-31,-10.6,5,3.6,10,1),(-23,-4,4,3,60,2),(23,-24,4.4,3.2,30,3),(26,-8,4,3,-20,4),(-22,14,4.6,3.2,0,5),(13.5,12.5,3.4,2.6,45,6),(-12.6,-27,3.8,2.8,20,7),(12,-28,3.6,2.8,0,8),(33,-36.5,4,3,40,9),(-37,-24,4.6,3.4,-15,10),(40,4.6,4,3,0,11),(18,-41,3.6,2.8,70,12),(56,-52.6,4.6,3.2,0,13),(70,-47,4,3,20,14),(-46,20,4,3,50,15),(18,50,4.4,3,10,16),(-16.5,40,4,3,80,17)): box('G5 chips where a block was dressed',x,z,a,.12,b,yaw,0,'chip_spread',seed=i)
for x,z,yaw,i in((-24.6,-8,20,1),(25.5,-12.4,80,2),(-14,18,-30,3),(13,20.6,10,4),(-29.6,-4,120,5),(39,-22,45,6)): box('G6 tools left lying',x,z,2,.1,1.4,yaw,0,'tools_down',seed=i)
for x,z,i in((22.6,-31.6,1),(-23,6,2),(35.6,-21.6,3),(-50,8.4,4),(11,-41,5),(-15.2,33,6)): box('G7 a rope',x,z,1.6,.15,1.6,50*i,0,'rope_down',seed=i)
for x,z,i in((22,26,1),(-17,-31,2),(27,14.6,3),(-31,21,4),(64,-13,5),(-19,55,6)): box('G8 packing straw',x,z,2.8,.1,2.2,70*i,0,'straw_down',seed=i)

# --- Scattered: what lies between, thinner toward the middle -------------------
for i,(x,z) in enumerate(((-18.5,-15),(-22,-19),(20.6,-7),(24.5,-16),(18.6,9),(22,1.6),(-19,9.4),(-24,3.4),(-13.6,-25),(16.6,-24.6),(-17,-46),(16,-47),(27.6,-30),(-25.6,-29),(-20.6,16),(20,22.4),(12,22),(-9,21),(-33,-34),(37,-46),(-44,-3),(46,-14),(44,10),(-38,18),(-15.4,50),(15.6,56),(-17.4,84),(17,88),(58,-40),(-70,-52),(66,-70),(-30,-80))):
    box('G9 stones here and there',x,z,(3.4,2.6,4.2)[i%3],.16,(2.2,3,2.4)[i%3],47*i,.1,'spill',seed=i)
