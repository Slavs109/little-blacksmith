import bpy, pathlib, os, math
from mathutils import Vector
OUT=pathlib.Path(os.environ['LOOKDEV_OUT'])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(pathlib.Path(os.environ['PEASANT'])))
for o in bpy.data.objects:
 if o.type=='ARMATURE':
  print('RIG',o.name,len(o.data.bones))
  a=next((a for a in bpy.data.actions if 'idle' in a.name.lower()),None)
  if a:
   o.animation_data_create();o.animation_data.action=a
   for track in o.animation_data.nla_tracks:track.mute=True
   print('NATIVE_POSE_ACTION',a.name,tuple(a.frame_range));bpy.context.scene.frame_set(int(a.frame_range[0]+(a.frame_range[1]-a.frame_range[0])*.30))
for m in bpy.data.materials:
 if m.use_nodes:
  p=m.node_tree.nodes.get('Principled BSDF')
  if p:
   p.inputs['Roughness'].default_value=.87
   p.inputs['Metallic'].default_value=0.0
bpy.context.view_layer.update()
dg=bpy.context.evaluated_depsgraph_get();corners=[]
for o in bpy.data.objects:
 if o.type=='MESH':
  e=o.evaluated_get(dg)
  corners.extend([e.matrix_world@Vector(c) for c in e.bound_box])
lo=Vector(tuple(min(c[i] for c in corners) for i in range(3)));hi=Vector(tuple(max(c[i] for c in corners) for i in range(3)));ctr=(lo+hi)*.5
print('NATIVE_BOUNDS',list(lo),list(hi))
h=hi.z-lo.z
sc=bpy.context.scene
def light(n,pos,energy,color,size):
 d=bpy.data.lights.new(n,'AREA');d.energy=energy;d.color=color;d.shape='DISK';d.size=size*h;o=bpy.data.objects.new(n,d);bpy.context.collection.objects.link(o);o.location=ctr+Vector(pos)*h;o.rotation_euler=(ctr-o.location).to_track_quat('-Z','Y').to_euler()
d=bpy.data.cameras.new('Orthographic game camera');d.type='ORTHO';d.ortho_scale=h*1.5;c=bpy.data.objects.new('Orthographic game camera',d);bpy.context.collection.objects.link(c);c.location=ctr+Vector((6.2,-8.1,5.1))*h;c.rotation_euler=(ctr-c.location).to_track_quat('-Z','Y').to_euler();sc.camera=c
light('Warm key',(-2,-2,3),1100*h*h/4,(1,.77,.52),2)
light('Cool fill',(2,-2,1.4),580*h*h/4,(.71,.86,1),2.5)
light('Warm rim',(0,2,3),850*h*h/4,(1,.92,.72),2)
sc.world=bpy.data.worlds.new('Soft environment');sc.world.use_nodes=True;sc.world.node_tree.nodes['Background'].inputs[0].default_value=(.35,.45,.55,1);sc.world.node_tree.nodes['Background'].inputs[1].default_value=.35
sc.render.engine='CYCLES';sc.cycles.samples=64;sc.cycles.use_denoising=False
sc.render.threads_mode='FIXED';sc.render.threads=4
sc.render.resolution_x=512;sc.render.resolution_y=512;sc.render.resolution_percentage=100;sc.render.film_transparent=True
sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGBA'
sc.view_settings.view_transform='AgX';sc.view_settings.look='AgX - Medium High Contrast'
sc.render.filepath=str(OUT/'renders'/'lookdev_villager.png')
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'models'/'lookdev_villager.blend'))
bpy.ops.render.render(write_still=True)
print('GOLDEN_ASSET_COMPLETE villager',flush=True)
