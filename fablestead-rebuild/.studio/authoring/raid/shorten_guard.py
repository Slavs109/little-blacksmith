import bpy,os
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE')
g=bpy.data.objects['gear'];f=float(os.environ.get('GEAR_FACTOR','.44'))
p=rig.data.bones['tool'].head_local
for v in g.data.vertices:
 if any(g.vertex_groups[w.group].name=='tool' and w.weight>.95 for w in v.groups):
  v.co=p+(v.co-p)*f
out=os.environ['OUT_GUARD'];bpy.ops.wm.save_as_mainfile(filepath=out)
print('guard attack retains source rig with shortened held prop at original grip',f)
