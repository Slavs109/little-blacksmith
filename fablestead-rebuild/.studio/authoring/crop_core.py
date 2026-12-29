from pathlib import Path
from PIL import Image,ImageDraw
import hashlib,json
r=Path(__file__).parent;t=r/'staged/assets/lookdev'; t.mkdir(parents=True,exist_ok=True)
manifest={}
canvas=Image.new('RGB',(610,370),(29,41,36));d=ImageDraw.Draw(canvas)
for n,k in enumerate(('guard_post','bakery')):
 src=r/'renders'/f'lookdev_{k}.png'
 if not src.exists():continue
 im=Image.open(src).convert('RGBA');a=im.getchannel('A').point(lambda n:0 if n<3 else n);im.putalpha(a);bb=a.getbbox();crop=im.crop(bb);out=Image.new('RGBA',(crop.width+4,crop.height+4));out.alpha_composite(crop,(2,2));p=t/f'{k}.png';out.save(p)
 assert out.mode=='RGBA' and out.getbbox()==(2,2,out.width-2,out.height-2)
 manifest[k]={'path':f'assets/lookdev/{k}.png','source_render_sha256':hashlib.sha256(src.read_bytes()).hexdigest(),'sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'size':[out.width,out.height],'pivot':[.5,(out.height-2)/out.height],'alpha_bbox':out.getbbox(),'origin_camera':'orthographic 3/4; same V2 golden camera/light/pipeline, approximate terrain pivot','source':'original editable native Blender authored geometry'}
 out.thumbnail((280,300));canvas.paste(out,(n*305+(305-out.width)//2,40+(300-out.height)//2),out);d.text((n*305+15,16),k.replace('_',' ').title(),fill='white')
(t/'manifest.json').write_text(json.dumps({'status':'golden internal pilot; exact owner and in-game review pending','records':manifest},indent=2)+'\n')
canvas.save(r/'core-review.jpg',quality=92)
print(json.dumps(manifest,indent=2))
