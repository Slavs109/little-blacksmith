"""Adjust studio CC0 43-joint models toward more mature fantasy proportions.
Start from golden village .blend, then import exact modular role GLBs as needed.
No animation edits, skin weights, rig hierarchy or protected assets.
"""
import bpy, os, pathlib, math, colorsys, json
from mathutils import Vector
ROLE=os.environ.get('ROLE','resident')
GLB=os.environ.get('ROLE_GLB')
OUT=pathlib.Path(os.environ['V2_BLEND'])
original=next(o for o in bpy.data.objects if o.type=='ARMATURE')
if GLB:
 for o in list(bpy.data.objects):
  if o.type in ('MESH','ARMATURE'):bpy.data.objects.remove(o,do_unlink=True)
 for a in list(bpy.data.actions):
  bpy.data.actions.remove(a,do_unlink=True)
 bpy.ops.import_scene.gltf(filepath=GLB)
rig=next(o for o in bpy.data.objects if o.type=='ARMATURE')
assert len(rig.data.bones)==43
# Original GLB-based skin weighting remains unchanged; the smaller, redesigned
# head volume uses the same neck attachment in bind space, with a smooth neck seam.
head_measure={}
for o in bpy.data.objects:
 if o.type!='MESH' or o.parent!=rig:continue
 base=o.name.split('.')[0]
 if base in ('body','face','hair','headwear'):
  before=[v.co.copy() for v in o.data.vertices]
  for v in o.data.vertices:
   co=v.co
   if base=='body':
    # Preserve neck below chin and all limb/torso coordinates.
    w=max(0.,min(1.,(co.z-1.10)/0.09))
   else:w=1.0
   s=1.-.23*w
   co.x*=s;co.y*=s
   co.z=1.14+(co.z-1.14)*s
  head_measure[base]=sum((v.co-b).length>1e-5 for v,b in zip(o.data.vertices,before))
 # The long original hand tools extend outside the tight resident sprite
 # during work swings. Scale the tool-weighted geometry about its original
 # attachment bone, preserving the hand grip and all actual motion.
 if base=='gear' and ROLE in ('farmer','builder'):
  factor=.42 if ROLE=='farmer' else .78
  for v in o.data.vertices:
   if any(o.vertex_groups[g.group].name=='tool' and g.weight>.95 for g in v.groups):
    pivot=rig.data.bones['tool'].head_local
    v.co=pivot+(v.co-pivot)*factor
 # Vertex colors are original; richer muted natural clothing/leather/hair,
 # retaining individual job palette distinctiveness.
 if base in ('outfit','hair','headwear'):
  for attr in o.data.color_attributes:
   for el in attr.data:
    rgb=tuple(el.color_srgb[:3])
    h,s,v=colorsys.rgb_to_hsv(*rgb)
    # Guard helmet's iron and brass survive; damp only brighter fabric colors.
    if base=='headwear' and s<.18:continue
    rgb=colorsys.hsv_to_rgb(h,s*.78,v*.91)
    # Distinguish the enemy at phone scale without enemy-type overlays:
    # source slate outfit -> deep rust marsh-clan fabric, matte muted
    # hood. Keep skin, face, metal, leather and source silhouette.
    if ROLE=='raider' and base=='outfit' and rgb[2]>rgb[0]+.025 and .20<rgb[0]<.45:
     rgb=(.49,.19,.15)
    if ROLE=='raider' and base=='headwear':
     rgb=tuple(c*.78 for c in rgb)
    el.color_srgb=(*rgb,el.color_srgb[3])
for mat in bpy.data.materials:
 if mat.use_nodes:
  p=mat.node_tree.nodes.get('Principled BSDF')
  if p:
   p.inputs['Roughness'].default_value=.84 if 'gloss' not in mat.name.lower() else .67
   # Preserve the existing material distinction on metals.
   p.inputs['Metallic'].default_value=.18 if 'metal' in mat.name.lower() else 0.
for o in bpy.data.objects:
 if o.type=='MESH' and o.parent!=rig:o.hide_render=True
print('V2_MATURE_MODEL',ROLE,rig.name,'head changed vertices',head_measure,'bones',len(rig.data.bones),'objects',[o.name for o in bpy.data.objects if o.parent==rig],flush=True)
bpy.context.view_layer.update()
OUT.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=str(OUT))
