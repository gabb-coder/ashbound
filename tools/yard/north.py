# What lies on the ground in the north-west, between the gantry, the ropeway's
# house and the lane out: where stone was set down, the way the sledges took it
# to the ropeway, and what was left when that stopped. All of it is only drawn
# and lies flat: packs and players cross here. Read by build_yard_plan.py last.
def laid(kind,name,spots,h,burn=0):
    """Low stock of a kind that is solid where it stands higher: litter, too."""
    for x,z,sx,sz,yaw in spots: row(kind,name,((x,z,sx,sz,yaw),),h,burn); flat.add(ents[-1])

# --- C7 the loading place under the gantry and the hoist, paved once ------------
for i,(x,z,sx,sz,yaw) in enumerate(((-26.6,-98.4,9,6.6,4),(-18.4,-98.2,7.4,5.8,-8),(-14.4,-104.8,6.4,5,24))): flags('C7 flags of the loading place',x,z,sx,sz,yaw,i+3)
flags('C7 flags of the loading place',-34.4,-101.6,6.4,4.8,-22,7,False)
row('kerb_line','C7 kerb of the loading place',((-22.4,-94.2,9.4,.28,-3),(-33.4,-97.2,6.4,.28,66)),.14)
row('chip_spread','C7 chips where stone was cut',((-20.8,-102.8,4.6,3.2,40),(-31.6,-95.4,3.8,2.8,-20)),.12)
row('wood_waste','C7 wedges and split boards',((-11.4,-99.8,3.4,2.4,20),),.15,.3)
row('spill','C7 stones that broke',((-13,-95.6,3.4,2.4,30),),.26,.1)
row('tools_down','C7 tools left lying',((-23.2,-103.6,2,1.4,-30),),.1)
row('straw_down','C7 straw from the packing',((-29.2,-103.4,2.8,2.2,50),),.1)
laid('works_slabs','C7 slabs laid down',((-22.6,-107.2,2.4,1.3,30),(-36.6,-105.8,2.3,1.3,-24)),.28)
# Between it and the racks.
flags('C7 a floor given up',-42.4,-99.4,7,5.4,14,4)
row('spill','C7 stones that broke',((-39.6,-109.6,3.8,2.6,60),(-47.8,-103.4,3.4,2.4,10)),.28,.1)
row('chip_spread','C7 chips where stone was cut',((-43.4,-105.2,4.2,3,75),),.12)

# --- C8 the sledge way from there to where the trays went out ---------------------
way=curve([(-27.6,-103.2),(-29.4,-112),(-33.6,-122),(-39,-132),(-44.6,-139.4),(-46.6,-143.2)],7.2)
for i in range(0,len(way)-2,2):
    a,b=way[i],way[i+2]; l=math.dist(a,b)
    spot=((a[0]+b[0])/2,(a[1]+b[1])/2,round(l*.97,2),2.2,round(math.degrees(math.atan2(-(b[1]-a[1]),b[0]-a[0])),2)); k=i//2
    box('C8 sleepers of the sledge way',spot[0],spot[1],spot[2],.09,spot[3],spot[4],0,'sleepers_sunk',seed=k+1)
    if k%3!=1: box('C8 what grows between the sleepers',spot[0],spot[1],spot[2],.2,2.6,spot[4],0,'joint_growth',seed=k+2)
row('spill','C8 stones that came off a sledge',((-30.2,-118.4,3.6,2.4,70),(-43.4,-133.2,3.2,2.4,10)),.28,.1)
row('ladder_down','C8 a ladder left lying',((-37.8,-122.6,4.4,.56,64),),.12,.3)
row('chip_spread','C8 chips by the way',((-36.6,-134.8,4.2,3,60),),.12)
# Beside it, toward the lane: what the sledges were mended with, and a halt.
laid('poles_down','C8 poles for the runners',((-20.2,-113.2,3.6,1.5,-34),(-17.2,-118.4,3.2,1.4,18)),.28,.3)
row('wood_waste','C8 wedges and split boards',((-22.8,-116,3.4,2.4,10),),.15,.3)
laid('works_slabs','C8 slabs set down on the way',((-26.2,-121.2,2.4,1.3,72),(-24.6,-128.8,2.2,1.3,58),(-34.2,-130.4,2.4,1.2,62)),.28)
flags('C8 a floor given up',-18.8,-130.8,6.8,5.2,-30,11)

# --- C8b before the ropeway's house: half its roof lies at its foot ----------------
def by_house(x,z): return loc(*HOUSE,LINE,x,z)
x,z=by_house(-7.8,.4); flags("C8 flags before the ropeway's house",x,z,6.4,6,LINE,4)
for x,z,sx,sz,turn,i in((-2.8,5.9,5.4,4.2,8,2),(-1.8,-5.7,4.8,3.8,-14,5)):
    px,pz=by_house(x,z); box("C8 what came off its roof",px,pz,sx,.28,sz,LINE+turn,.6,'roof_down',seed=i)
for x,side,l,i in((1.6,1,5.2,1),(2.4,-1,4.4,4)):
    px,pz=by_house(x,side*(3.5+.27)); box('C8 grass along the foot of its walls',px,pz,l,.28,.6,LINE+(0 if side>0 else 180),0,'wall_growth',seed=i)

# --- C8c the racks, where stone was left out to weather ------------------------------
flags('C8 flags before the racks',-51.4,-115.8,8,5,6,5); flags('C8 flags beside the racks',-57.6,-122.6,6,4.8,-14,2,False)
row('chip_spread','C8 chips by the racks',((-47.4,-122.4,4.2,3,30),),.12)
row('wood_waste','C8 props of the racks',((-56,-117.6,3.2,2.3,-20),),.15,.3)
row('spill','C8 stones by the racks',((-50.2,-126.4,3.8,2.6,50),(-56.4,-133.8,4.2,2.8,20)),.28,.1)
laid('works_slabs','C8 slabs laid out in rows',tuple((-54+4*i-.1*z+dx,-111+z-.42*i,2.4,1.3,6+t) for i,z,dx,t in((-2,0,.2,2),(-1,.2,0,-3),(1,0,-.2,1),(2,-.1,.1,4),(-1,4,.3,-2),(0,4.2,0,3),(2,3.9,-.2,-4))),.28)
laid('poles_down','C8 poles by the racks',((-61.8,-128.2,3.6,1.5,40),),.28,.3)
flags('C8 a floor given up',-54.6,-139.4,7,5.4,28,9); flags('C8 a floor given up',-27.6,-141.6,7,5.2,-16,6)
row('straw_down','C8 straw from the packing',((-31.6,-136.6,2.8,2.2,20),),.1)
row('rope_down','C8 a rope',((-39.4,-141.8,1.6,1.6,40),),.15)

# --- C9 the lane out to the north gate, and the shed beside it -------------------------
flags('C9 flags before the shed',-6.4,-116.8,7,4.6,8,3); flags('C9 what is left of the lane',.6,-125.6,7.4,6.4,3,8)
flags('C9 what is left of the lane',-.8,-137.4,8,7,-4,10); flags('C9 flags beside the lane',-14.8,-139.6,6.4,5,20,1)
flags('C9 what is left of the lane',1,-101.6,7.6,6.6,-3,7,False); flags('C9 what is left of the lane',-1.2,-111,8,6.8,4,12)
for x,z,i in((-4.6,-131.6,2),(4.6,-141.4,5),(4.6,-106,8),(-4.6,-109.4,3)): box('C9 kerb of the lane north',x,z,9.6,.14,.28,90,kind='kerb_line',seed=i)
row('barrow_run','C9 planks for the barrows',((-1.6,-119.6,7.2,.75,-14),),.05,.4)
row('wood_waste','C9 what the carpenters left',((-12.2,-117.8,3.4,2.4,60),),.15,.3)
row('spill','C9 stones by the lane',((-10.6,-130.4,3.6,2.6,40),(-20.6,-124.6,3.4,2.4,80),(14.4,-133.6,3.8,2.6,-20)),.26,.1)
flags('C9 flags under the hoist by the lane',10.4,-128.2,7,5.4,-18,13); laid('works_slabs','C9 slabs laid down',((17.2,-128.4,2.4,1.3,-34),(-11.2,-109.4,2.4,1.3,16)),.28)
row('chip_spread','C9 chips where stone was cut',((6.8,-119,4,2.9,-20),),.12)
# Flags where grass stands in joints that were not there: by the road out.
flags('C9 flags by the road out',-4.4,-189,7.4,5.2,-4,12,False); flags('C9 flags by the road out',4,-190.2,5.4,4.6,6,14,False)

# --- C10 dead grass along the boundary, on its inner side ------------------------------
for i,(x,l) in enumerate(((-54.6,5.4),(-41.8,5.8),(-21.8,5.6),(-12.4,6.4))): box('C10 grass along the foot of the wall',x,-159.43,l,.3,.6,0,0,'wall_growth',seed=i+3)

# --- C11 what fills the stretches between: more old floor, and grass where soil gathered -
for x,z,sx,sz,yaw,i in((-46.6,-131.2,6.8,5.2,-24,2),(-43.8,-116.4,6.2,4.8,40,6),(-33.4,-112.6,6,4.8,-12,9),(-9.6,-125.8,6,4.8,-22,13),(9.8,-106.8,6.6,5,12,1),(-62.4,-117,6.4,5,18,4),(6.4,-116.2,5.6,4.4,-10,8)): flags('C11 a floor given up',x,z,sx,sz,yaw,i)
row('chip_spread','C11 chips and grit',((-19.4,-92.6,4.6,3.2,-24),(-30.4,-135,4.2,3,30),(-24.8,-112,3.8,2.8,-50),(-52.4,-131.6,4,2.8,12)),.12)
row('spill','C11 stones that broke',((-26.8,-90.8,3.6,2.4,-30),(-37.6,-117.6,3.4,2.4,20),(-22.6,-137.2,3.8,2.6,-40),(4.4,-134.4,3.2,2.4,60),(5.6,-123,3.2,2.2,-15)),.28,.1)
row('wood_waste','C11 wedges and split boards',((-41.2,-126.8,3.4,2.4,50),(9.4,-117.8,3.2,2.2,-30)),.15,.3)
laid('poles_down','C11 poles left lying',((17.4,-117.4,3.6,1.5,64),(-31.6,-150.6,3.4,1.4,-20)),.28,.3)
# In the lee of what lies there, a strip each; on open ground a swathe.
for i,(x,z,l,yaw) in enumerate(((-34.4,-131.5,2.6,62),(-26.4,-120.2,2.6,72),(-22.8,-93.6,5.2,177),(-49.6,-112.1,2.8,5),(-45.9,-111.4,2.6,10),(17.6,-127.5,2.6,146),(-20.6,-112.1,3.4,-34),(-60.9,-127.4,3.4,40))): box('C11 grass in the lee of it',x,z,l,.28,.6,yaw,0,'wall_growth',seed=i+1)
row('joint_growth','C11 grass on open ground',((-38.6,-146.6,5,3.6,30),(-25.4,-132.6,5,4,-10),(-57,-129,5.4,4,20),(-12.8,-112.8,4.6,3.4,40),(12.6,-140,5.4,4,-20)),.27)
