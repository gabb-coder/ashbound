# What fills the yard: how the work stood when it stopped. The middle, the
# great stacks propped up, the tramway, the belt between the middle and the
# buildings. Read by build_yard_plan.py after yard.py.
STOOD=[]
def put(name,kind,x,z,yaw=0,size=None,burn=.3,y=0,seed=0,tilt=None):
    if kind in ('stack_high','crates_high','covered_stack','baulk_stack','barrels_high','goods_low','tarred_shed','trestle_slab'): STOOD.append((kind,x,z,yaw))
    sx,h,sz=size or STOCK[kind]
    box(name,x,z,sx,h,sz,yaw,burn,kind,y,seed,tilt)
# Tall or no higher than 0.9: nobody gets onto the one or is safe on the other.
STOCK=dict(stack_high=(3.4,2.9,1.7),crates_high=(2.9,2.9,1.9),covered_stack=(4.2,2.9,2.3),plank_rack=(3.8,2.95,.6),
 trestle_slab=(3.2,.9,1.4),barrels_lying=(2.1,.62,.95),tower_section=(4.4,4.6,2.95),mast_crane=(9,12,2.4),works_shed=(8,3.9,4.6),
 raking_shore=(3.4,9,5),works_scaffold=(3.9,9.7,1.5),tram_van=(3.8,2.95,1.9),tram_low=(3.6,.9,1.6),tram_tipped=(3.6,.9,1.6),
 tram_rails=(9,.17,1.4),tram_turntable=(5,.15,5),tram_buffer=(1.4,.95,1.7),works_slabs=(2.6,.9,1.4),works_block=(2.6,.9,1.3),
 barrels_high=(2.25,2.85,1.5),baulk_stack=(4.6,2.85,1.7),goods_low=(3.4,.95,1.9),tarred_shed=(4.4,3.8,3.2),hoist_post=(3.4,8,.9),ladder_up=(.6,6,1.6),
 mason_tent=(3.3,3.12,2.7),cart_loaded=(3.7,1.05,1.5),block_rolled=(4.3,1.05,1.3),
 fallen_course=(2.6,.9,1.2),straw_down=(2.8,.1,2.2),cornice_row=(3,.6,.9))
def fallen(name,x,z,yaw,size=(4.4,4.6,2.95),seed=1,burn=.4):
    """Courses of a stack that came down whole and lie on their side."""
    fx,fz=loc(x,z,yaw,0,-size[1]/2); put(name,'tower_section',fx,fz,yaw,size,burn,y=size[2]/2-.12,seed=seed,tilt=(90,0))

# --- W1 the west side of the middle: stacks in rows with alleys, the crane ----
put('W1 sawn stone in its row','stack_high',-24,-17,2,seed=1)
put('W1 sawn stone in its row','stack_high',-24.2,-12.1,-2,seed=2)
put('W1 cases of finished work','crates_high',-17.2,-15,8,seed=1)
put('W1 the mast crane','mast_crane',-21.2,-7.95,24,seed=1,burn=.4)
put('W1 a slab half sawn','trestle_slab',-19.2,-1.4,-12,seed=1)
put('W1 goods under a sheet','covered_stack',-26.2,.5,82,seed=1)
# --- W2 the north-west: a head that came down, goods beside the way in --------
fallen('W2 the head of a stack',-23.4,-26.4,-24,seed=2)
put('W2 baulks laid up to season','baulk_stack',-16.2,-23.7,14,seed=2)
put('W2 cases of finished work','crates_high',-26,-46,-14,seed=2)
put('W2 barrels on their planks','barrels_high',-18.6,-61.4,96,seed=3)
fallen('W2 the head of a stack',-26.6,-63.5,30,(4.6,5.2,3.1),4)
# --- W3 the north-east lies under the lamp's long lines: low, but for the lane -
put('W3 slabs','works_slabs',13.9,-41.4,86,seed=1)
put('W3 a wagon tipped over','tram_tipped',19.4,-39.2,28,seed=1)
put('W3 sawn stone','stack_high',20,-54.4,94,seed=4)
put('W3 sawn stone','stack_high',24.3,-63,94,seed=3)
# --- W4 the south of the middle ------------------------------------------------
put('W4 goods under a sheet','covered_stack',-14.4,13.8,80,seed=4)
put('W4 a slab half sawn','trestle_slab',-11.2,6.4,24,seed=2)
put('W4 cases of finished work','crates_high',-21.8,10,-8,seed=4)
put('W4 sawn stone','stack_high',-20.4,18.2,62,seed=5)
put('W4 sawn stone','stack_high',19,9.9,-44,seed=6)
put('W4 cases of finished work','crates_high',18.4,20.4,-18,seed=5)
put('W4 barrels on their planks','barrels_high',26,19.2,-40,seed=5)
# --- W4b what was in hand nearest to the lanes, 14 to 20 m from where players
# start: to the east, the south-east, the south-west and the north-east ---------
put('W4 a mason at his bench','mason_tent',14,3.6,-78,seed=1)
put('W4 a cart loaded to go','cart_loaded',13.5,15.5,152,seed=2)
put('W4 a block on its rollers','block_rolled',-7.6,10.3,31,seed=1)
put('W4 what was being packed','goods_low',14.4,-14,12,seed=0)
# --- W5 the east of the middle and the tramway ----------------------------------
put('W5 cases of finished work','crates_high',23.5,-9.45,4,seed=6)
put('W5 sawn stone','stack_high',31.4,-25.4,86,seed=7)
put('W5 goods under a sheet','covered_stack',24.8,-3.2,-45,seed=6)
TRACK=-19.4; SIDING=31
put('W5 the turntable','tram_turntable',SIDING,TRACK,seed=1)
for i in range(2): put('W5 rails of the siding','tram_rails',SIDING,TRACK+2.4+4.35+8.7*i,90,(8.7,.17,1.4),seed=i)
put('W5 a van on the siding','tram_van',SIDING,-11,90,seed=0)
put('W5 a wagon on the siding','tram_low',SIDING,-3.9,90,seed=1)
for i in range(8): put('W5 rails to the east gate','tram_rails',SIDING+2.4+4.42+8.84*i,TRACK,0,(8.84,.17,1.4),seed=i)
put('W5 a van on the line','tram_van',57,TRACK,0,seed=1)
put('W5 a wagon on the line','tram_low',66.4,TRACK,0,seed=2)
put('W5 a van on the line','tram_van',84,TRACK,0,seed=2)
put('W5 a wagon tipped over','tram_tipped',47,-16.4,-20,seed=2)
# --- W6 the great stacks, propped up --------------------------------------------
def lean(name,kind,tower,side,along,size=None,seed=1,burn=.4):
    size=size or STOCK[kind]
    x,z,yaw=by_level(tower,along,size[2]/2-(.1 if kind=='raking_shore' else -.35),side); put(name,kind,x,z,yaw,size,burn,seed=seed)
for name,kind,tower,side,along in(('W6 shores against a stack','raking_shore','MonolithA',1,0),('W6 a scaffold on a stack','works_scaffold','MonolithA',0,-.9),
 ('W6 shores against a stack','raking_shore','MonolithC',1,0),('W6 a scaffold on a stack','works_scaffold','MonolithC',0,.6),
 ('W6 shores against a stack','raking_shore','MonolithD',3,0),('W6 a scaffold on a stack','works_scaffold','MonolithD',0,.4),
 ('W6 shores against a stack','raking_shore','MonolithE',1,0),('W6 a scaffold on a stack','works_scaffold','MonolithE',2,0),
 ('W6 shores against a stack','raking_shore','MonolithF',2,0),('W6 a scaffold on a stack','works_scaffold','MonolithF',1,-.6)):
    lean(name,kind,tower,side,along,seed=ord(tower[-1])-64)
# Under the ramp's high end; nothing solid may be added to the course (YardKeepClear).
for z,h in((-15.9,1.98),(-13.8,1.2)): put('W6 a trestle under the ramp','ramp_trestle',8,z,0,(3.5,h,.5),.1,seed=1)
# --- W7 the belt round the middle: open sheds, racks, walls -----------------------
for i,(x,z,yaw) in enumerate(((20.6,38,-88),(-21.6,27.6,92),(47,8.6,250),(51,50.4,176),(-64.4,8.4,90),(52.4,-60,236))):
    put('W7 an open shed','works_shed',x,z,yaw,burn=(.4,.6,.5,.3,.6,.5)[i],seed=i+1)
for i,(x,z,yaw) in enumerate(((-58,43,20),(49,-33.4,82))): put('W7 planks put up to dry','plank_rack',x,z,yaw,burn=.4,seed=i+1)
run('W7 division wall','z',-30.4,[(6,14,H)])
for i,(kind,x,z,yaw) in enumerate((('barrels_lying',-29.4,3.4,40),('trestle_slab',36.6,8.4,20),('stack_high',46.4,-40,86),('crates_high',-36,-15.6,20),
 ('baulk_stack',-34.4,41,80),('stack_high',16.4,29.4,88),('crates_high',-17.4,45.4,6),('stack_high',-44,32.4,-3),('barrels_high',58,10.4,70))):
    put('W7 stock of the yard',kind,x,z,yaw,seed=i+7)
# --- W9 small sheds of the trades, hoists, ladders: what stands up between the stock
for i,(x,z,yaw,seed) in enumerate(((19,49.4,-90,0),(-32,17,102,6),(43.4,-3.2,-92,5),(-20.6,-79.6,48,3),(-6.7,-121,8,3))):
    put('W9 a tarred shed, shut','tarred_shed',x,z,yaw,burn=(.3,.4,.2,.5,.4)[i],seed=seed)
for x,z,yaw,seed in((15.9,41.4,96,1),(-33.6,-2.4,-40,2),(34.6,4.3,20,3),(-15.6,-101.4,30,4),(6.3,-125,-160,5)): put('W9 a hoist','hoist_post',x,z,yaw,burn=.4,seed=seed)
for tower,side,along in(('MonolithF',3,.9),('MonolithC',3,-1),('MonolithE',3,-.6)):
    x,z,yaw=by_level(tower,along,.75,side); put('W9 a ladder against a stack','ladder_up',x,z,yaw,burn=.3,seed=side)
# North of the arch, to both sides of the way in and beyond it.
put('W9 what was being packed','goods_low',-15.8,-66.6,84,seed=2)
put('W9 what was being packed','goods_low',15.6,-63.4,-80,seed=1)
put('W9 a wagon tipped over','tram_tipped',16.4,-84,-34,seed=3)
put('W9 sawn stone','stack_high',7,-114.6,12,seed=2)
put('W9 baulks laid up to season','baulk_stack',13.4,-121,-20,seed=4)
# --- W8 chips and straw between it all ---------------------------------------------
for i,(x,z,yaw) in enumerate(((-20.6,-14.6,0),(-17.4,-.2,30),(-9,18.6,0),(22,-6.4,50),(16,-42.6,0),(28.6,-6,90),(-22.6,14,0),(6.4,29.4,20),(-7.4,37,70),(3.4,46,-30),(-10.8,20.4,110))): put('W8 chips where stone was cut','chip_spread',x,z,yaw,(3.6,.12,2.8),0,seed=i+3)
for i,(x,z,yaw) in enumerate(((19.5,-9,-40),(-12.4,7.6,20),(-25,4.4,70),(9.6,38.4,10))): put('W8 straw the goods were packed in','straw_down',x,z,yaw,seed=i+2)
