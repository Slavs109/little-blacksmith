"""One bounded miner lookdev pass after reusing original v2 mature head/material process.
Original exact CC0 43-joint miner GLB with existing studio work clip; keep weights.
"""
import bpy, os, pathlib
rig=next(o for o in bpy.data.objects if o.type=="ARMATURE")
assert len(rig.data.bones)==43 and "tool" in rig.data.bones
changed=0
for o in bpy.data.objects:
    if o.type!="MESH" or o.parent!=rig or o.name.split(".")[0]!="gear":continue
    # Maintain hand grip: shorten only fully tool-weighted geometry about
    # original attachment pivot. The pickaxe head still reads at game zoom.
    pivot=rig.data.bones["tool"].head_local
    for v in o.data.vertices:
        if any(o.vertex_groups[g.group].name=="tool" and g.weight>.95 for g in v.groups):
            v.co=pivot+(v.co-pivot)*.74
            changed+=1
assert changed>0,"exact studio pickaxe geometry must be present"
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=os.environ["MINER_BLEND"])
print("MINER_TOOL vertices",changed,"rig_bones",len(rig.data.bones),flush=True)
