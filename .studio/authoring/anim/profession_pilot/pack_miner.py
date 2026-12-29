"""Pack/validate a single native CC0 miner profession pilot; v2 masters untouched."""
import argparse, hashlib,json,math
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
p=argparse.ArgumentParser()
p.add_argument("frames",type=Path);p.add_argument("out",type=Path);p.add_argument("proof",type=Path)
p.add_argument("--model",type=Path,required=True)
p.add_argument("--golden",type=Path,required=True)
a=p.parse_args()
a.out.mkdir(parents=True,exist_ok=True);a.proof.mkdir(parents=True,exist_ok=True)
sha=lambda x:hashlib.sha256(x.read_bytes()).hexdigest()
source_sha="2703df222cb3feccec395e1e5e3347b15b969256cb3d43b0da83ea82f48dffc4"
assert sha(a.model)==source_sha
samples=json.loads((a.frames/"bone_samples.json").read_text())
spec={"idle":("idle",3),"walk":("walk",12),"work":("mine",8/1.1)}
meta={"status":"single bounded miner lookdev pilot, owner exact art approval pending","source_repo":"Slavs109/Sprite-studio@7de9ce2078f1636b03102495f9079fac9a94ce7f","source_license":"CC0-1.0","source_model":"assets/3d/exports-glb/miner.glb","source_model_sha256":source_sha,"golden_scene_sha256":sha(a.golden),"rig_bones":43,"head_geometry_scale":.77,"tool_geometry_scale":.74,"frame_width":128,"frame_height":128,"columns":8,"rows":4,"pivot":[64,112],"nominal_visible_height_px":94,"direction_rows":{"SW":0,"SE":1,"NE":2,"NW":3},"ortho_scale":2.48,"states":{}}
for state,(action,fps) in spec.items():
 atlas=Image.new("RGBA",(1024,512))
 bounds=[];digests=set()
 for direction in range(4):
  for frame in range(8):
   im=Image.open(a.frames/f"{state}-{direction}-{frame}.png").convert("RGBA")
   b=im.getchannel("A").getbbox()
   assert im.size==(128,128) and b and 0<b[0]<b[2]<128 and 0<b[1]<b[3]<128
   assert im.getchannel("A").getextrema()==(0,255)
   h=hashlib.sha256(im.tobytes()).hexdigest()
   assert h not in digests
   digests.add(h);bounds.append(b)
   atlas.paste(im,(frame*128,direction*128))
 dst=a.out/f"miner_{state}.png"
 atlas.save(dst,optimize=True)
 rr=[r for r in samples if r["state"]==state]
 assert len(rr)==8
 excursion={k:max(math.dist(r[k],rr[0][k]) for r in rr) for k in ["root","left","right","hand_l","hand_r"]}
 assert excursion["root"]<.00001
 if state=="walk":assert min(excursion["left"],excursion["right"])>.1
 if state=="work":assert max(excursion["hand_l"],excursion["hand_r"])>.4
 meta["states"][state]={"texture":dst.name,"source_action":action+"_miner_rig","fps":fps,"loop":True,"sha256":sha(dst),"unique_rgba_frames":len(digests),"bounds":[min(x[0] for x in bounds),min(x[1] for x in bounds),max(x[2] for x in bounds),max(x[3] for x in bounds)],"bone_excursion":excursion}
(a.out/"miner_atlas.json").write_text(json.dumps(meta,indent=2)+"\n")
(a.proof/"miner_bone_samples.json").write_text(json.dumps(samples,indent=2)+"\n")
contact=Image.new("RGB",(1150,560),"#667c46")
draw=ImageDraw.Draw(contact)
draw.text((20,12),"Fablestead miner | actual Blender rig source poses (NOT in-game screenshots)",fill="#fcdf9a")
for direction in range(4):
 draw.text((10,direction*128+85),["SW","SE","NE","NW"][direction],fill="#fcdf9a")
 for frame in range(8):
  im=Image.open(a.frames/f"work-{direction}-{frame}.png").convert("RGBA")
  contact.paste(im,(65+frame*128,direction*128+42),im)
contact.save(a.proof/"miner_source_work_sheet.png")
seq=[]
for t in range(24):
 im=Image.new("RGB",(4*128,128),"#667c46")
 for d in range(4):
  fr=Image.open(a.frames/f"work-{d}-{t%8}.png").convert("RGBA")
  im.paste(fr,(d*128,0),fr)
 seq.append(im)
seq[0].save(a.proof/"miner_source_animation.gif",save_all=True,append_images=seq[1:],duration=138,loop=0,optimize=True)
print("MINER_ATLAS",sum(x["unique_rgba_frames"] for x in meta["states"].values()),"actual unique frames",meta["states"])
