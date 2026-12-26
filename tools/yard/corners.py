# What the corners of the middle are filled with, so that nobody who stands in
# one looks over bare ground: an old paved way in from the east den, floors of
# work places long given up, low stacks beside them, and what lay about. Most
# of it lies flat. Read by build_yard_plan.py after ground.py.

def flags(name,x,z,sx,sz,yaw,seed,grown=True):
    """One old floor with what grows in its joints."""
    box(name,x,z,sx,.1,sz,yaw,kind='works_floor',seed=seed)
    if grown: box(name+', grown over',x,z,sx*.7,.17,sz*.7,yaw,0,'joint_growth',seed=seed)
def row(kind,name,spots,h,burn=0):
    for i,(x,z,sx,sz,yaw) in enumerate(spots): box(name,x,z,sx,h,sz,yaw,burn,kind,seed=i)

# --- C1 the south-east: the way in from the east den, paved once ----------------
for i,(x,z) in enumerate(((40,21.4),(34.4,15.6),(29,9.8),(24,4.6),(45.4,27.4))):
    flags('C1 flags of the old way in',x,z,7.6,5,-46,i+1,i<4)
for i,(x,z) in enumerate(((34,21.6),(27.4,14.6),(41.6,15.4),(45,34.2))): box('C1 kerb of the old way in',x,z,8.6,.14,.28,-46,kind='kerb_line',seed=i+2)
flags('C1 flags beside the way in',37.8,26,6,4.8,-38,8); flags('C1 flags beside the way in',33.2,30.4,6,4.6,-60,10,False)
put('C1 slabs beside the way in','works_slabs',30.6,24.6,-50,seed=3)
put('C1 barrels that rolled off','barrels_lying',41.4,12.4,38,seed=2)
row('works_slabs','C1 slabs laid down',((36.6,28.6,2.4,1.3,-40),(27.4,20.6,2.2,1.2,-60)),.28)
row('spill','C1 stones by the way in',((33.4,27.4,3.4,2.2,20),(43.8,17.6,3,2,70)),.24,.1)
row('barrow_run','C1 planks for the barrows',((36.4,24.4,7.2,.75,-24),),.05,.4)
row('wood_waste','C1 what the carpenters left',((29.4,29.6,3,2.2,30),),.15,.3)
row('chip_spread','C1 chips where stone was cut',((31.8,20.4,4,3,10),(38,11,3.6,2.8,60)),.12)

# --- C2 the north-east: a cutter's floor between the slab and the saw house -----
for i,(x,z,sx,sz,yaw) in enumerate(((36.4,-52.4,8,6,8),(33,-46.4,7,5.4,20),(40.6,-46.6,6,5,-12),(28.6,-49,6,4.6,30))): flags("C2 a cutter's floor",x,z,sx,sz,yaw,i+4,i<3)
flags("C2 a cutter's floor",38.4,-57.4,6.4,4.4,-20,9); flags("C2 a cutter's floor",42.6,-58,5,4.6,15,11,False)
put('C2 slabs waiting for the saw','works_slabs',36.6,-48.8,12,seed=1)
put('C2 a block waiting for the saw','works_block',41.6,-52.6,-24,seed=2)
row('works_slabs','C2 slabs laid down',((33.6,-51.4,2.4,1.3,50),),.28)
row('kerb_line',"C2 kerb of the cutter's floor",((32,-55.4,9,.28,14),(43.6,-49.6,8,.28,84)),.14)
row('sleepers_sunk','C2 the sledge way to the saw',((34.6,-41.4,9,2.2,64),),.09)
row('tools_down','C2 tools left lying',((38.2,-50.4,2,1.4,30),),.1)
row('chip_spread','C2 chips where stone was cut',((37.8,-55,4.4,3.2,0),(30.4,-45,3.8,2.8,40)),.12)
row('straw_down','C2 packing straw',((40.4,-49.6,2.8,2.2,60),),.1)

# --- C3 the north-west, behind the great stack ----------------------------------
for i,(x,z,sx,sz,yaw) in enumerate(((-37.4,-56.6,7,5,18),(-29,-45,7,5.4,-8),(-36.4,-44.4,6,5,12))): flags('C3 a floor given up',x,z,sx,sz,yaw,i+2,i>0)
flags('C3 a floor given up',-42.4,-54.8,6,4.6,-12,8); flags('C3 a floor given up',-33.4,-61.4,6,4.6,26,9,False)
row('chip_spread','C3 chips where stone was cut',((-39.4,-52.4,4,2.8,20),(-34.4,-58.6,3.6,2.6,60)),.12)
put('C3 slabs nobody came for','works_slabs',-38.6,-47.4,70,seed=2)
row('kerb_line','C3 kerb of the floor',((-31.6,-41.6,9,.28,-8),),.14)
row('sleepers_sunk','C3 the sledge way',((-29.6,-37.2,8,2.2,40),),.09)
row('spill','C3 stones by the floor',((-33.4,-47,3.4,2.4,30),),.24,.1)

# --- C4 the south-west, between the sheds ---------------------------------------
for i,(x,z,sx,sz,yaw) in enumerate(((-29.4,31.6,6,5.4,6),(-27.6,24,6,5,-10))): flags('C4 a floor given up',x,z,sx,sz,yaw,i+5)
flags('C4 a floor given up',-34.6,27.6,6,4.8,-24,12); flags('C4 a floor given up',-24.6,33.4,5.4,4.6,16,13,False)
row('straw_down','C4 packing straw',((-32.2,33.4,2.8,2.2,60),),.1)
row('kerb_line','C4 kerb of the floor',((-26.4,28,8,.28,84),),.14)
row('works_slabs','C4 slabs laid down',((-31.4,27.4,2.2,1.2,80),),.28)
row('chip_spread','C4 chips where stone was cut',((-28.6,27.4,3.8,2.8,20),),.12)

# --- C5 round Vent Six, which Chapter 1 looks at from close by ------------------
for i,(x,z,sx,sz,yaw) in enumerate(((-14.6,-34.4,6,5,-14),(-24.4,-34,5.4,4.6,18),(-15.4,-41.6,5,4.6,8))): flags('C5 flags about the vent',x,z,sx,sz,yaw,i+1)
row('kerb_line','C5 kerb by the vent',((-18.6,-32.6,7.4,.28,-16),),.14)
row('barrow_run','C5 planks for the barrows',((-22.6,-32.2,6,.75,-52),),.05,.4)
row('works_slabs','C5 a slab laid down',((-25.6,-39.4,2.2,1.2,74),),.28)
row('spill','C5 stones by the vent',((-24,-42.6,3,2.2,30),),.2,.1)

# --- C6 bare spots between the flags where players start --------------------------
for i,(x,z,sx,sz,yaw) in enumerate(((7.6,2.6,7,4.4,4),(12.4,-.4,5,3.6,-6),(19.6,-.6,6,4.6,-14),(-3.4,1.4,5,3.4,8))): box('C6 flags between the floors',x,z,sx,.05,sz,yaw,kind='works_floor',seed=i+3)
