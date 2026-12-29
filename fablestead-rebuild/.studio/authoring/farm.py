import bpy, math, random, os
from mathutils import Vector
from pathlib import Path
OUT=Path(os.environ.get("LOOKDEV_OUT",str(Path(__file__).parent)))
random.seed(37)
def mat(name,c,rough=.75):
 m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough
 return m
def assign(o,m):
 o.data.materials.append(m);return o
def bevel(o,r=.06):
 q=o.modifiers.new('Soft hand-shaped edges','BEVEL');q.width=r;q.segments=3
 q=o.modifiers.new('Stable face normals','WEIGHTED_NORMAL');return o
def box(n,p,s,m,r=.06,rot=(0,0,0)):
 bpy.ops.mesh.primitive_cube_add(size=1,location=p);o=bpy.context.object;o.name=n;o.dimensions=s;o.rotation_euler=rot
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);assign(o,m)
 if r:bevel(o,r)
 return o
def ell(n,p,s,m,ico=False):
 if ico:bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,location=p)
 else:bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=10,location=p)
 o=bpy.context.object;o.name=n;o.scale=s;assign(o,m)
 for poly in o.data.polygons:poly.use_smooth=True
 return o
def beam(n,a,b,th,m):
 a,b=Vector(a),Vector(b);v=b-a
 o=box(n,(a+b)/2,(th,th,v.length),m,th*.20);o.rotation_euler=v.to_track_quat('Z','Y').to_euler();return o
def mesh(n,verts,faces,m,r=0):
 d=bpy.data.meshes.new(n);d.from_pydata(verts,[],faces);d.update();o=bpy.data.objects.new(n,d);bpy.context.collection.objects.link(o);assign(o,m)
 if r:bevel(o,r)
 return o
def prism(n,outline,y0,y1,m,r=.02):
 N=len(outline);vs=[(x,y,z) for y in [y0,y1] for x,z in outline]
 faces=[tuple(range(N-1,-1,-1)),tuple(range(N,2*N))]+[(i,(i+1)%N,(i+1)%N+N,i+N) for i in range(N)]
 return mesh(n,vs,faces,m,r)
def material_set():
 return {k:mat(k,c) for k,c in {
 'pale plaster':(.86,.63,.35),'gold plaster':(.89,.70,.44),'wood':(.22,.082,.035),'warm wood':(.38,.17,.065),'dark wood':(.10,.042,.025),
 'stone':(.39,.34,.29),'stone light':(.52,.47,.38),'stone dark':(.27,.28,.25),'soil':(.35,.20,.085),'grass':(.26,.39,.09),'moss':(.39,.51,.13),
 'glass':(.055,.18,.26),'glass highlight':(.17,.39,.48),'iron':(.24,.26,.28),'brass':(.76,.43,.13),
 'red1':(.30,.050,.018),'red2':(.45,.080,.025),'red3':(.58,.14,.038),'red4':(.38,.064,.022),
 'blue1':(.19,.31,.35),'blue2':(.27,.42,.43),'blue3':(.35,.50,.47),
 'cloth':(.84,.62,.30),'cloth light':(.95,.76,.43),'cloth red':(.60,.19,.085),
 'leaf deep':(.035,.15,.015),'leaf dark':(.055,.23,.018),'leaf middle':(.12,.32,.025),'leaf light':(.23,.42,.04),
 'bark':(.29,.13,.045),'bark light':(.43,.22,.075)
 }.items()}
def ground(m,sx,sy):
 pass # no rectangular ground tile; engine draws terrain and contact shadow
def stones(m,x,y,z,count):
 for i in range(count):
  ell('Loose foundation stone',(x+i*.16,y,z),(.10,.07,.075),random.choice([m['stone'],m['stone light'],m['stone dark']]),True)
def cottage(m):
 ground(m,3.6,3.1)
 box('Masonry plinth',(0,0,.29),(2.75,2.31,.33),m['stone dark'],.10)
 for side in [-1,1]:
  for i in range(9):
   box('Chamfered masonry block',(-1.18+i*.295,side*1.05,.38),(.27,.24,.27),random.choice([m['stone'],m['stone light']]),.045)
  for i in range(7):box('Side masonry',(side*1.28,-.85+i*.28,.38),(.25,.26,.27),random.choice([m['stone'],m['stone light']]),.045)
 prism('Golden plaster gable',[(-1.23,.45),(1.23,.45),(1.23,1.82),(0,2.65),(-1.23,1.82)],-.99,.99,m['pale plaster'],.075)
 for x in [-1.22,1.22]:
  for y in [-1.03,1.03]:beam('Heavy oak corner', (x,y,.48),(x,y,1.86),.18,m['wood'])
 for y in [-1.055,1.055]:
  beam('Lintel rail',(-1.26,y,1.77),(1.26,y,1.77),.16,m['warm wood'])
  for s in [-1,1]:
   beam('Gable brace',(0,y,2.58),(s*1.27,y,1.78),.16,m['wood'])
  beam('Gable kingpost',(0,y,1.8),(0,y,2.5),.13,m['warm wood'])
 for x in [-1.26,1.26]:
  beam('Wall horizontal sill',(x,-.99,.63),(x,.99,.63),.13,m['wood'])
  beam('Wall upper timber',(x,-1.07,1.75),(x,1.07,1.75),.14,m['wood'])
 # Thick blue-grey lower roof edge, independently layered terracotta curved shingles.
 half=1.53;ridge=2.79;eave=1.76;theta=math.atan2(ridge-eave,half);length=math.hypot(half,ridge-eave)
 for s in [-1,1]:
  rot=(0,s*theta,0)
  box('Roof structural skirt',(s*half/2,0,(ridge+eave)/2),(length+.12,2.65,.20),m['blue1'],.09,rot)
  for row in range(6):
   t=(row+.43)/6; x=s*half*t; z=ridge-(ridge-eave)*t+.13
   for col in range(9):
    y=-1.19+col*.297+(0.035 if row%2 else 0)
    box('Rounded overlapping earthen shingle',(x,y,z+random.uniform(-.015,.015)),(length/6+.105,.29,.12),m[random.choice(['red1','red2','red3','red4'])],.049,rot)
  beam('Deep eave fascia',(s*1.56,-1.36,1.78),(s*1.56,1.36,1.78),.19,m['dark wood'])
 for j in range(9):
  ell('Terracotta ridge cap',(0,-1.21+j*.30,2.89),(.19,.18,.13),m['red3'])
 # chimney
 box('Chimney block',(.67,.45,2.74),(.48,.48,.94),m['stone'],.07)
 for z in [2.53,2.73,2.93]:
  box('Raised chimney mortar lip',(.67,.45,z),(.51,.51,.045),m['stone light'],.012)
 box('Chimney top',(.67,.45,3.22),(.63,.63,.18),m['stone dark'],.06)
 box('Chimney aperture',(.67,.45,3.32),(.37,.37,.025),m['dark wood'],.03)
 # arched entry
 arch=[(-.36,.43),(.36,.43),(.36,1.12)]+[(.36*math.cos(t),1.12+.32*math.sin(t)) for t in [i*math.pi/10 for i in range(1,11)]]
 prism('Carved entry surround',[(x*1.19,.42+(z-.43)*1.09) for x,z in arch],-1.14,-1.00,m['warm wood'],.045)
 prism('Arched plank door',arch,-1.19,-1.13,m['wood'],.025)
 for x in [-.19,0,.19]:beam('Door plank seam',(x,-1.207,.48),(x,-1.207,1.30 if x==0 else 1.23),.025,m['dark wood'])
 ell('Brass latch',(.20,-1.25,.89),(.055,.035,.055),m['brass'])
 box('Stone front step',(0,-1.29,.23),(.97,.43,.17),m['stone light'],.07)
 # side reading window and front flank windows
 def window_front(x):
  box('Deep window frame',(x,-1.07,1.22),(.43,.18,.51),m['wood'],.045)
  box('Blue glass pane',(x,-1.17,1.22),(.30,.035,.38),m['glass'],.018)
  beam('Window cross',(x-.15,-1.2,1.22),(x+.15,-1.2,1.22),.055,m['warm wood'])
  beam('Window cross',(x,-1.2,1.03),(x,-1.2,1.41),.055,m['warm wood'])
  box('Window sill',(x,-1.22,.96),(.50,.24,.095),m['warm wood'],.026)
 for x in [-.78,.78]:window_front(x)
 for y in [-.45,.40]:
  box('Side inset timber', (1.28,y,1.24),(.20,.54,.60),m['wood'],.045)
  box('Side blue glass',(1.39,y,1.24),(.035,.39,.43),m['glass'],.018)
  beam('Side pane cross',(1.43,y-.18,1.24),(1.43,y+.18,1.24),.055,m['warm wood'])
  beam('Side pane cross',(1.43,y,1.02),(1.43,y,1.46),.055,m['warm wood'])
 # barrel & flower pot
 for y in [-.78,.62]:
  ell('Oak cask',(1.5,y,.40),(.19,.18,.26),m['warm wood'])
  for z in [.28,.49]:
   bpy.ops.mesh.primitive_torus_add(major_radius=.175,minor_radius=.022,major_segments=24,minor_segments=8,location=(1.5,y,z));assign(bpy.context.object,m['iron'])
 for x in [-1.50,-1.34,1.45]:ell('Moss tuft',(x,-1.24,.18),(.17,.08,.06),m['moss'],True)
def camp(m):
 ground(m,3.15,2.65)
 # Canvas, layered roof panels formed from curved cross-section.
 outline=[(-1.2,.25),(-1.08,.67),(-.68,1.14),(0,1.76),(.68,1.14),(1.08,.67),(1.2,.25)]
 # shell halves with segmented fabric shape and contrasting seams
 for s in [-1,1]:
  for i,(a,b) in enumerate(zip(outline[3:],outline[4:])):
   if s==-1: a=(-a[0],a[1]);b=(-b[0],b[1])
   vs=[(a[0],-1.03,a[1]),(b[0],-1.11,b[1]),(b[0],1.11,b[1]),(a[0],1.03,a[1])]
   o=mesh('Soft canvas panel',vs,[(0,1,2,3)],m['cloth light' if i%2==0 else 'cloth'],0)
   mod=o.modifiers.new('Real fabric thickness','SOLIDIFY');mod.thickness=.035
   beam('Canvas piping',(a[0],-1.05,a[1]),(a[0],1.05,a[1]),.045,m['cloth red'])
 for x in [-1.17,1.17]:
  beam('Side canvas hem',(x,-1.10,.25),(x,1.10,.25),.055,m['cloth red'])
 prism('Rear canvas closure',outline+[(1.2,.24),(-1.2,.24)],.96,1.03,m['cloth'],.023)
 # dark front entrance flaps as real fabric edges
 for s in [-1,1]:
  prism('Raised entry flap',[(0,1.72),(s*1.16,.25),(s*.51,.25),(s*.23,.93)],-1.10,-1.05,m['cloth red'],.022)
  beam('Entry pole',(s*.67,-1.14,.21),(s*.67,-1.14,1.16),.095,m['wood'])
  beam('Gorro rope',(s*1.12,-.86,.55),(s*1.47,-1.10,.17),.022,m['warm wood'])
  ell('Ground stake',(s*1.46,-1.1,.23),(.06,.06,.13),m['wood'])
 beam('Ridge rope',(0,-1.12,1.80),(0,1.12,1.80),.06,m['warm wood'])
 box('Rolled entrance mat',(0,-1.15,.20),(.84,.32,.065),m['warm wood'],.025)
 for x,y in [(1.30,.35),(-1.32,.45)]:
  box('Supply crate',(x,y,.35),(.38,.42,.39),m['warm wood'],.045)
  for t in [-.12,.12]:box('Crate bands',(x+t,y,.56),(.055,.42,.045),m['wood'],.015)
def tree(m):
 ground(m,2.45,2.20)
 beam('Main bark trunk',(0,0,.19),(.05,.03,2.05),.43,m['bark'])
 for a in [0,1.7,3.2,4.7]:
  beam('Root flare',(0,0,.38),(.65*math.cos(a),.60*math.sin(a),.20),.15,m['bark'])
 for a in [0,2.0,4.2]:
  beam('Branch',(.02,0,1.0),(.72*math.cos(a),.64*math.sin(a),1.8),.24,m['bark light'])
 for c in [(0,0,2.42,.85),(.72,.08,2.03,.65),(-.66,-.10,2.0,.68),(.1,.62,2.12,.66),(.08,-.64,2.2,.59),(0,0,2.91,.54)]:
  x,y,z,r=c
  ell('Rounded canopy volume',(x,y,z),(r,r*.90,r*.82),m[random.choice(['leaf dark','leaf middle','leaf deep'])],True)
  for j in range(6):
   a=j*math.tau/6+random.random()*.4
   p=(x+.51*r*math.cos(a),y+.48*r*math.sin(a),z+.28*r+random.uniform(-.08,.13))
   ell('Clustered foliage tuft',p,(r*.46,r*.42,r*.38),m[random.choice(['leaf middle','leaf middle','leaf dark','leaf light'])],True)
 for i in range(7):
  a=i*math.tau/7;ell('Forest floor moss',(.73*math.cos(a),.67*math.sin(a),.19),(.16,.11,.06),m['moss'],True)
def farm(m):
 # Soil and planted crop rows constitute the resource itself, not a generic tile.
 box('Rounded raised cultivated plot',(0,0,.16),(3.0,2.6,.22),m['soil'],.12)
 for x in [-.99,-.33,.33,.99]:
  box('Raised rich furrow',(x,0,.28),(.46,2.30,.15),m['wood'],.12)
  for j in range(6):
   y=-.92+j*.36
   for dx in [-.08,.06]:
    h=random.uniform(.35,.48);p=(x+dx,y,.34)
    beam('Wheat stalk',p,(p[0]+dx*.35,y+.04,h+.34),.027,m['moss'])
    ell('Golden grain head',(p[0]+dx*.35,y+.04,h+.34),(.061,.045,.12),m['cloth light'])
    for side in [-1,1]:beam('Wheat leaf',(p[0],y,.46),(p[0]+side*.12,y+.04,.54),.025,m['leaf middle'])
 for x in [-1.47,1.47]:
  for y in [-1.22,0,1.22]:box('Weathered fence post',(x,y,.42),(.16,.16,.53),m['warm wood'],.035)
  for y in [-.61,.61]:
   beam('Old field rails',(x,y-.57,.38),(x,y+.57,.38),.10,m['warm wood'])
 # Scarecrow: original simple character-shaped farming prop.
 beam('Scarecrow stake',(1.17,.89,.29),(1.17,.89,1.38),.075,m['wood'])
 beam('Scarecrow crossbar',(.81,.89,1.02),(1.52,.89,1.02),.075,m['wood'])
 ell('Stitched canvas torso',(1.17,.89,.95),(.22,.13,.24),m['cloth red'])
 ell('Straw head',(1.17,.89,1.29),(.13,.11,.15),m['cloth'])
 ell('Broad brim',(1.17,.89,1.42),(.23,.19,.055),m['warm wood'])
 ell('Hat crown',(1.17,.89,1.47),(.12,.11,.08),m['warm wood'])
 for x in [.95,1.39]:ell('Loose sleeve',(x,.89,1.02),(.15,.07,.07),m['cloth red'])
def light(n,pos,energy,color,size,target=(0,0,1.1)):
 d=bpy.data.lights.new(n,'AREA');d.energy=energy;d.color=color;d.shape='DISK';d.size=size;o=bpy.data.objects.new(n,d);bpy.context.collection.objects.link(o);o.location=pos;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
def render(key,fn,scale,z):
 bpy.ops.wm.read_factory_settings(use_empty=True);m=material_set();fn(m)
 for obj in list(bpy.context.scene.objects):obj.location.z-=.15
 sc=bpy.context.scene
 d=bpy.data.cameras.new('Orthographic game camera');d.type='ORTHO';d.ortho_scale=scale
 c=bpy.data.objects.new('Orthographic game camera',d);bpy.context.collection.objects.link(c);c.location=(6.2,-8.1,6.4);c.rotation_euler=(Vector((0,0,z))-c.location).to_track_quat('-Z','Y').to_euler();sc.camera=c
 light('Warm upper-left key',(-4,-5,7),850,(1,.81,.58),3.7)
 light('Cool forward fill',(5,-4,3.5),330,(.68,.84,1),5)
 light('Soft amber rim',(1,4,6),650,(1,.90,.70),4)
 sc.world=bpy.data.worlds.new('Soft environment');sc.world.use_nodes=True;sc.world.node_tree.nodes['Background'].inputs[0].default_value=(.35,.45,.55,1);sc.world.node_tree.nodes['Background'].inputs[1].default_value=.18
 sc.render.engine='CYCLES';sc.cycles.samples=64;sc.cycles.use_denoising=False
 sc.render.threads_mode='FIXED';sc.render.threads=4
 sc.render.resolution_x=512;sc.render.resolution_y=512;sc.render.resolution_percentage=100;sc.render.film_transparent=True
 sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGBA'
 sc.view_settings.view_transform='AgX';sc.view_settings.look='AgX - Medium High Contrast';sc.view_settings.exposure=-.25
 sc.render.filepath=str(OUT/'renders'/('lookdev_'+key+'.png'))
 bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'models'/('lookdev_'+key+'.blend')))
 bpy.ops.render.render(write_still=True)
 print('GOLDEN_ASSET_COMPLETE',key,flush=True)
for key,fn,sc,z in [('farm',farm,4.5,.65)]:
 render(key,fn,sc,z)
