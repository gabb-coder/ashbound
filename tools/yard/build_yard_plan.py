"""Writes src/world/yard/yard_plan.tres, yard_litter.tres and yard_beyond.tres from yard.py, works.py,
ground.py, corners.py, beyond.py and north.py, where all that stands in and just outside the works
yard is put down by hand, in canonical metres (x east, z south).

    python3 tools/yard/build_yard_plan.py        (from the project's root)

Not read by the game. The level's own pieces (sandbox.tscn) are read, not
copied, so that what faces them stands where they do."""
import math
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..', '..')
OUT = os.path.join(ROOT, 'src/world/yard/%s.tres')
# What is only drawn and lies flat on the ground goes into a plan of its own,
# which is drawn near by alone (yard_litter_view.tres).
LITTER=('spill','skirt','works_floor','chip_spread','kerb_line','straw_down','rope_down','tools_down','wood_waste','sleepers_sunk','slates_down','roof_down','vent_heave','tram_rails','tram_turntable',
    'rails_set','barrow_run','drain_cover','joint_growth','wall_growth','ladder_down','wheel_down')
N,EA,S,W=0,1,2,3
WHOLE,BROKEN,FALLEN=0,1,2
SKY=99.0
subs=[]; ents=[]; BUILT={}
def f(v):
    s='%.3f'%v; s=s.rstrip('0').rstrip('.') if '.' in s else s
    if s=='-0': s='0'
    return s if '.' in s else s+'.0'
def v3(a): return 'Vector3(%s)'%', '.join(f(x).removesuffix('.0') for x in a)
def v2(a): return 'Vector2(%s)'%', '.join(f(x).removesuffix('.0') for x in a)
flat=set()
def sub(id,script,props):
    if dict(props).get('kind','').strip('&"') in LITTER: flat.add(id)
    subs.append('[sub_resource type="Resource" id="%s"]\nscript = ExtResource("%s")\n%s'%(id,script,''.join('%s = %s\n'%p for p in props)))
def entry(id,name,props):
    sub(id,'3_entry',[('resource_name','"%s"'%name)]+props); ents.append(id)
def building(id,name,at,yaw,foot,h,t,openings,tops=None,ridge='X',gable=0,left=(1,1),roof=0,trusses=(),rf=(0,0),burn=.6,seed=1,material=None):
    ids=[]; BUILT[id]=(at,yaw,foot,t,openings)
    for i,(side,a,b,sill,head,state) in enumerate(openings):
        oid='%s_open_%d'%(id,i+1); ids.append(oid)
        p=[]
        if side: p.append(('side',side))
        p+= [('from',f(a)),('to',f(b))]
        if sill: p.append(('sill',f(sill)))
        p.append(('head',f(head)))
        if state: p.append(('state',state))
        sub(oid,'5_opening',p)
    p=[]
    if material: p.append(('material','&"%s"'%material))
    p+=[('footprint',v2(foot)),('wall_height',f(h)),('wall_thickness',f(t))]
    if tops: p.append(('wall_tops','PackedVector2Array(%s)'%', '.join(f(c).removesuffix('.0') for t_ in tops for c in t_)))
    if ids: p.append(('openings','Array[ExtResource("5_opening")]([%s])'%', '.join('SubResource("%s")'%i for i in ids)))
    if ridge=='Z': p.append(('ridge',1))
    if gable: p.append(('gable_height',f(gable)))
    if left!=(1,1): p.append(('gable_left',v2(left)))
    if roof: p.append(('roof',roof))
    if trusses: p.append(('trusses','PackedFloat32Array(%s)'%', '.join(f(x).removesuffix('.0') for x in trusses)))
    if rf!=(0,0): p+=[('roof_from',f(rf[0])),('roof_to',f(rf[1]))]
    p+=[('burn',f(burn)),('from_seed',seed)]
    sub(id+'_spec','4_building',p)
    e=[('building','SubResource("%s_spec")'%id),('at',v3((at[0],0,at[1])))]
    if yaw: e.append(('yaw_deg',f(yaw)))
    entry(id,name,e)
def recipe(id,name,kind,x,z,yaw=0,seed=1,y=0):
    e=[('kind','&"%s"'%kind),('at',v3((x,y,z)))]
    if yaw: e.append(('yaw_deg',f(yaw)))
    e.append(('from_seed',seed)); entry(id,name,e)
cnt={}
# What a thing is drawn as, by what it is called.
KINDS=(('broken','works_pier_broken'),('pier','works_pier'),('post','post'),('crate','crate'),('bench','bench'),('trough','trough'),('sawn block','works_block'),('slab block','works_slabs'),('slabs','works_slabs'),('block by','works_block'),('block waiting','block_rough'))
def box(name,x,z,sx,h,sz,yaw=0,burn=0,kind='box',y=0,seed=0,tilt=None):
    if kind=='box': kind=next((k for word,k in KINDS if word in name),kind)
    k=name.split(',')[0].split(' ')[0]; cnt[k]=cnt.get(k,0)+1
    e=[('kind','&"%s"'%kind),('at',v3((x,y,z)))]
    if yaw: e.append(('yaw_deg',f(yaw)))
    if tilt: e.append(('tilt_deg',v2(tilt)))
    e+=[('from_seed',seed or cnt[k]),('size',v3((sx,h,sz)))]
    if burn: e.append(('burn',f(burn)))
    entry('%s_%d'%(k,cnt[k]),name,e)

# the level's own pieces: name -> (basis columns, origin, size)
def level(path=os.path.join(ROOT, 'src/world/sandbox.tscn')):
    s=open(path).read(); out={}
    for m in re.finditer(r'\[node name="(\w+)" type="CSGBox3D" parent="([^"]*)"[^\]]*\]\n(.*?)(?=\n\[)',s,re.S):
        t=re.search(r'transform = Transform3D\(([^)]*)\)',m[3]); z=re.search(r'size = Vector3\(([^)]*)\)',m[3])
        v=[float(x) for x in t[1].split(',')]; out[m[1]]=([v[0:3],v[3:6],v[6:9]],v[9:12],[float(x) for x in z[1].split(',')])
    return out
def mul(a,b): return [[sum(a[i][k]*b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
def col(a,j): return [a[i][j] for i in range(3)]
def loc(cx,cz,yaw,x,z):
    a=math.radians(yaw); return (cx+x*math.cos(a)+z*math.sin(a), cz-x*math.sin(a)+z*math.cos(a))
def rot(axis,deg):
    c,s=math.cos(math.radians(deg)),math.sin(math.radians(deg))
    return {'x':[[1,0,0],[0,c,-s],[0,s,c]],'y':[[c,0,s],[0,1,0],[-s,0,c]],'z':[[c,-s,0],[s,c,0],[0,0,1]]}[axis]
def euler(b):  # YXZ, degrees: tilt x, yaw, tilt z
    x=math.asin(max(-1,min(1,-b[1][2]))); y=math.atan2(b[0][2],b[2][2]); z=math.atan2(b[1][0],b[1][1])
    return [math.degrees(v) for v in(x,y,z)]

LEVEL=level()
def on_level(name,label,kind,size,up=0.0,seed=1,turn=None,shift=(0,0,0),burn=0,ash=None):
    """Puts a module where a piece of the level stands: its foot `up` m along
    the piece's own upright from the middle of the piece's foot."""
    b,o,s=LEVEL[name]
    foot=[o[i]+b[i][1]*(up-s[1]/2)+sum(b[i][j]*shift[j] for j in range(3)) for i in range(3)]
    if turn: b=mul(b,turn)
    x,y,z=euler(b)
    e=[('kind','&"%s"'%kind),('at',v3(foot))]
    if abs(y)>1e-3: e.append(('yaw_deg',f(y)))
    if abs(x)>1e-3 or abs(z)>1e-3: e.append(('tilt_deg',v2((x,z))))
    e+=[('from_seed',seed),('size',v3(size))]
    if burn: e.append(('burn',f(burn)))
    if ash is not None: e.append(('ash',f(ash)))
    entry('L_%s_%s'%(name,kind),label,e)

def by_level(name,along,out,side=0):
    """x, z and yaw of a spot `out` m from side `side` of a piece's foot (0 its
    own +z, then on round to the left), `along` it."""
    b,o,s=LEVEL[name]
    foot=[o[i]-b[i][1]*s[1]/2 for i in range(3)]
    yaw=math.degrees(math.atan2(b[0][2],b[2][2]))+90*side
    x,z=loc(foot[0],foot[2],yaw,along,s[2 if side%2==0 else 0]/2+out)
    return x,z,yaw

for part in ('yard.py','works.py','ground.py','corners.py'): exec(open(os.path.join(HERE, part)).read())
# What stands outside the boundary wall has blocks of its own.
within=set(ents)
exec(open(os.path.join(HERE, 'beyond.py')).read())
# Flat, so that it goes into the litter; it faces what beyond.py put down.
exec(open(os.path.join(HERE, 'north.py')).read())

head='[gd_resource type="Resource" script_class="SceneryArrangement" load_steps=%d format=3]\n\n'
ext='''[ext_resource type="Script" path="res://src/world/scenery/scenery_arrangement.gd" id="1_arrangement"]
[ext_resource type="Script" path="res://src/world/scenery/scenery_entry.gd" id="3_entry"]
%s
'''
buildings='''[ext_resource type="Script" path="res://src/world/scenery/kit/building_spec.gd" id="4_building"]
[ext_resource type="Script" path="res://src/world/scenery/kit/building_opening.gd" id="5_opening"]
'''
PLANS={name:[i for i in ents if (i in flat)==(name=='yard_litter') and (i in flat or (i in within)==(name=='yard_plan'))] for name in('yard_plan','yard_litter','yard_beyond')}
for name,ids in PLANS.items():
    # An entry's building and its openings are called after it and come before it.
    is_flat=name=='yard_litter'; own=[]; held=[]
    for s in subs:
        held.append(s); id=re.search(r'id="([^"]*)"',s)[1]
        if id not in ents: continue
        if id in ids: own+=held
        held=[]
    body='\n'.join(own)+'\n[resource]\nscript = ExtResource("1_arrangement")\nentries = Array[ExtResource("3_entry")]([%s])\n'%', '.join('SubResource("%s")'%i for i in ids)
    open(OUT%name,'w').write(head%(len(own)+(3 if is_flat else 5))+ext%('' if is_flat else buildings)+body)
    print(name,len(ids),'entries')
