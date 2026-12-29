import bpy,math
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view
sc=bpy.context.scene;r=next(o for o in bpy.data.objects if o.type=='ARMATURE')
cam=sc.camera; D=Vector((6.2,-8.1,5.1)).normalized();Q=(-D).to_track_quat('-Z','Y'); up=Q@Vector((0,1,0));cam.data.ortho_scale=2.48
cam.location=up*((112-64)/128*2.48)+D*10;cam.rotation_euler=Q.to_euler()
for t in r.animation_data.nla_tracks:t.mute=True
a=bpy.data.actions['hoe_farmer_rig'];r.animation_data.action=a
failures=[]
for f in range(8):
 sample=(a.frame_range[1]-a.frame_range[0])*f/8;sc.frame_set(int(sample),subframe=sample-int(sample))
 for d in range(4):
  r.rotation_euler=(0,0,d*math.pi/2);bpy.context.view_layer.update()
  dep=bpy.context.evaluated_depsgraph_get(); pts=[]
  for o in bpy.data.objects:
   if o.type!='MESH' or o.parent!=r:continue
   ev=o.evaluated_get(dep); mesh=ev.to_mesh()
   for v in mesh.vertices:
    p=world_to_camera_view(sc,cam,ev.matrix_world@v.co);pts.append((p.x*128,(1-p.y)*128))
   ev.to_mesh_clear()
  b=[min(p[0] for p in pts),min(p[1] for p in pts),max(p[0] for p in pts),max(p[1] for p in pts)]
  if min(b[:2])<1 or max(b[2:])>127:failures.append((f,d,b))
assert not failures, failures
print('PROJECTION_DONE 32 poses fit within atlas with geometry margin')
