# What stands close outside the boundary wall, on the level ground round the
# yard: seen over the wall from inside and near by from without. Read by
# build_yard_plan.py after corners.py; it goes into yard_beyond.tres.

# The ground out here is level within a hand or two (TerrainSettings): what stands on it is let in.
def sunk(x,z): return round(-.012*math.hypot(max(abs(x)-128,0),max(-192-z,z-128,0)),2)
def out(name,kind,x,z,yaw,seed):
    # Let in by so much, and as much higher: it ends as high up as it would inside.
    sx,h,sz=STOCK[kind]; y=sunk(x,z); put(name,kind,x,z,yaw,(sx,h-y,sz),y=y,seed=seed)
# --- N the ropeway: the house it ran out of and the last tower still up ---------
HOUSE=(-44,-148); TOWER=(-17,-201); HEAD=12.2; EAVES=6.9
dx,dz=TOWER[0]-HOUSE[0],TOWER[1]-HOUSE[1]; LINE=math.degrees(math.atan2(-dz,dx)); span=math.hypot(dx,dz)
put('N1 the ropeway house','ropeway_house',*HOUSE,LINE,(9,9.5,7),.5,seed=1)
put('N1 a tower of the ropeway','ropeway_tower',*TOWER,LINE,(4.6,12.5,4.6),.4,seed=1)
SAG=3.6; rise=HEAD-EAVES
put('N1 the ropeway','ropeway_cable',HOUSE[0]+dx/2,HOUSE[1]+dz/2,LINE,(math.hypot(span,rise),SAG,3),0,y=(HEAD+EAVES)/2-SAG,seed=1,tilt=(0,math.degrees(math.atan2(rise,span))))
for share,side,seed in((.36,1,1),(.7,-1,3)):
    x,z=loc(HOUSE[0]+dx*share,HOUSE[1]+dz*share,LINE,0,side*1.45)
    put('N1 a tray of the ropeway','ropeway_tray',x,z,LINE+90,(1.5,2.6,1.1),.1,y=EAVES+rise*share-SAG*(1-(2*share-1)**2)-2.65,seed=seed)
x,z=loc(*TOWER,LINE,8,0); put('N1 where the ropeway was torn off','ropeway_cable_down',x,z,LINE,(16,12.2,3),0,seed=1)
x,z=11.5,-206; put('N2 a tower that lost its head','ropeway_tower',x,z,LINE+8,(4.6,9.6,4.6),.9,y=sunk(x,z),seed=2,tilt=(2,-3))
building('N2',"N2 the ropemen's house",(25.5,-204.5),-12,(10,7),3.6,.55,[(S,1.5,3.7,0,2.4,WHOLE),(S,5.4,6.8,1.3,2.4,WHOLE),(EA,2,4.6,0,SKY,FALLEN),(N,4,5.2,1.3,2.4,WHOLE)],gable=6.8,left=(1,.4),roof=1,trusses=(3,6),burn=.6,seed=21)
for kind,x,z,yaw,seed in(('stack_high',-8,-207.6,4,1),('stack_high',-8.4,-211.6,2,2),('covered_stack',-26,-207,10,3),('mast_crane',-30,-201,-28,2),('tarred_shed',7.6,-211.8,8,1),('tram_low',14.6,-196.6,-12,3),
 ('baulk_stack',37.6,-201,60,2),('stack_high',-42,-203,90,4),('trestle_slab',-10.6,-198,30,2),('barrels_lying',18.4,-199.6,-20,3),('plank_rack',18.2,-210.6,10,2),('crates_high',-37,-208.4,-10,5),('works_slabs',6.6,-203.6,80,4),('tram_tipped',-22,-194.6,40,3)):
    out('N3 goods at the ropeway',kind,x,z,yaw,seed)
# --- E the tramway goes on past the gate, with what stood along it --------------
for i in range(5): put('E1 rails of the tramway','tram_rails',SIDING+2.4+4.42+8.84*(8+i),TRACK,0,(8.84,.17,1.4),seed=i)
put('E1 a van on the line','tram_van',131,TRACK,0,seed=3); put('E1 a wagon on the line','tram_low',137,TRACK,0,seed=4); put('E1 a van off the line','tram_van',142,-24.6,38,seed=4)
building('E2','E2 engine house of the tramway',(138,-52),8,(15,10),6,.7,[(W,3,7,0,4.4,WHOLE),(S,2,4,1.2,4.2,WHOLE),(S,6.5,8.5,1.2,4.2,WHOLE),(S,10,13.6,0,SKY,FALLEN),(N,4,6,1.2,4.2,WHOLE),(N,9,11,1.2,4.2,WHOLE)],gable=10.6,left=(1,.6),roof=1,trusses=(3,7,11),burn=.6,seed=22)
for kind,x,z,yaw,seed in(('mast_crane',138.4,-35.4,60,3),('stack_high',134,-9.6,86,3),('stack_high',138.8,-9.2,92,4),('barrels_high',143,-3,20,3),('crates_high',127.4,-46.6,12,2),('stack_high',144.4,-32,60,5),('covered_stack',134.6,-27.6,-150,6),('works_slabs',130,-24.6,-12,5),('barrels_lying',131.4,-34,30,4),('trestle_slab',142,-14.4,24,3),('goods_low',127,-37.4,100,1),('works_shed',146,-41,-70,3),('tram_tipped',137.4,-24.8,-24,4)):
    out('E3 stone by the tramway',kind,x,z,yaw,seed)
building('E4','E4 tram shed',(135,-74),0,(11,22),5.4,.7,[(S,2,5,0,4,WHOLE),(S,6,9,0,4,WHOLE),(W,3,5,1.4,3.4,WHOLE),(W,8,10,1.4,3.4,WHOLE),(W,13,19,0,SKY,FALLEN),(EA,8,10,1.4,3.4,WHOLE)],ridge='Z',gable=10,left=(1,.5),roof=1,trusses=(3,7.5,12),burn=.7,seed=23)
# --- W, S long roofs over the wall ----------------------------------------------
building('S1','S1 the long store outside the wall',(-54,134.5),0,(26,9),5.2,.7,[(N,3,6,0,3.6,WHOLE),(N,10,12,1.4,3.4,WHOLE),(N,15,21,0,SKY,FALLEN),(S,4,6,1.4,3.4,WHOLE)],gable=9.8,left=(1,.6),roof=1,trusses=(4,9,22),burn=.6,seed=24)
building('S2','S2 the carters\' stable',(48,134),0,(20,8),4.6,.6,[(N,3,6,0,3.4,WHOLE),(N,9,12,0,3.4,WHOLE),(N,14,18,0,SKY,FALLEN)],gable=8.6,left=(.5,1),roof=1,trusses=(8,13),burn=.7,seed=25)
building('W1','W1 the store of the west gate',(-135,30),0,(10,24),5.4,.7,[(EA,3,6,0,3.8,WHOLE),(EA,10,16,0,SKY,FALLEN),(EA,19,21,1.4,3.4,WHOLE),(N,3.4,6.4,0,3.6,WHOLE)],ridge='Z',gable=10,left=(.6,1),roof=1,trusses=(3,8,20),burn=.6,seed=26)
building('W2','W2 the smithy outside the wall',(-134.5,-44),0,(9,18),4.8,.6,[(EA,2,5,0,3.6,WHOLE),(EA,9,14,0,SKY,FALLEN),(S,3,6,0,3.4,WHOLE)],ridge='Z',gable=8.8,left=(1,.3),roof=1,trusses=(12,15),burn=.7,seed=27)
