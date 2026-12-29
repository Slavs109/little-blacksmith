import bpy,math,os,json,pathlib
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view
SC=bpy.context.scene;r=next(o for o in bpy.data.objects if o.type=='ARMATURE');role=os.environ['ROLE']
cam=SC.camera; D=Vector((6.2,-8.1,5.1)).normalized();Q=(-D).to_track_quat('-Z','Y'); up=Q@Vector((0,1,0));cam.data.ortho_scale=2.48
cam.location=up*((112-64)/128*2.48)+D*10;cam.rotation_euler=Q.to_euler()
r.rotation_mode='XYZ'
for t in r.animation_data.nla_tracks:t.mute=True
states={'attack':'attack'} if role=='guard' else {'idle':'idle','walk':'walk','attack':'attack','hurt':'hurt','death':'die'}
failures=[];bounds={}
for state,label in states.items():
 a=bpy.data.actions[label+'_'+r.name];r.animation_data.action=a
 all_points=[]
 for f in range(8):
  sample=a.frame_range[0]+(a.frame_range[1]-a.frame_range[0])*f/(7 if state in ('attack','hurt','death') else 8)
  SC.frame_set(int(sample),subframe=sample-int(sample))
  root=r.pose.bones['root']; root.location.x=0;root.location.z=0
  bpy.context.view_layer.update()
  if state=='death':
   head=r.pose.bones['head'].head
   root.location+=root.bone.matrix_local.to_3x3().inverted()@Vector((-head.x*.54,-head.y*.54,0.0))
   bpy.context.view_layer.update()
  for d in range(4):
   r.rotation_euler=(0,0,d*math.pi/2);bpy.context.view_layer.update()
   dep=bpy.context.evaluated_depsgraph_get(); pts=[]
   for o in bpy.data.objects:
    if o.type!='MESH' or o.parent!=r:continue
    ev=o.evaluated_get(dep); mesh=ev.to_mesh()
    for v in mesh.vertices:
     p=world_to_camera_view(SC,cam,ev.matrix_world@v.co);pts.append((p.x*128,(1-p.y)*128))
    ev.to_mesh_clear()
   b=[min(p[0] for p in pts),min(p[1] for p in pts),max(p[0] for p in pts),max(p[1] for p in pts)]
   all_points.extend(pts)
   if min(b[:2])<1 or max(b[2:])>127:failures.append(dict(role=role,state=state,frame=f,direction=d,bounds=b))
 bounds[state]=[min(p[0] for p in all_points),min(p[1] for p in all_points),max(p[0] for p in all_points),max(p[1] for p in all_points)]
print('GEOMETRY_PROJECTION',role,bounds,'FAILURES',len(failures),failures[:12],flush=True)
out=pathlib.Path(os.environ['BOUNDS_OUT']);out.write_text(json.dumps({'role':role,'bounds':bounds,'failures':failures},indent=2))
