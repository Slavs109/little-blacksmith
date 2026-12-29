"""Pack lossless directional render atlases, measure source pose motion and make review assets."""
import argparse, pathlib, hashlib, json, math
from PIL import Image,ImageDraw
parser=argparse.ArgumentParser()
parser.add_argument('frames',type=pathlib.Path)
parser.add_argument('target',type=pathlib.Path)
parser.add_argument('preview',type=pathlib.Path)
a=parser.parse_args()
a.target.mkdir(parents=True,exist_ok=True);a.preview.mkdir(parents=True,exist_ok=True)
states={'idle':('idle_peasant_rig',3),'walk':('walk_peasant_rig',12),'work':('work_peasant_rig',8),'guard':('ready_peasant_rig',8)}
directions=['SW','SE','NE','NW']
meta={'schema':1,'source_model':'Slavs109/Sprite-studio@7de9ce2078f1636b03102495f9079fac9a94ce7f:assets/3d/exports-glb/peasant.glb','source_model_sha256':'f77c34ae4de2db002fb5ec67776bb1372dd0e9c56d231d11e3389537fe4ed64d','source_license':'CC0 studio source','rig_bones':43,'frame_width':128,'frame_height':128,'columns':8,'rows':4,'frame_count':8,'direction_rows':{'SW':0,'SE':1,'NE':2,'NW':3},'direction_map':{'+y':0,'+x':1,'-y':2,'-x':3},'pivot':[64,112],'nominal_visible_height_px':105,'ortho_scale':2.4,'states':{},'note':'In-place, geometry-derived baked frames; root projection fixed. Runtime translation speed and gait phase still require coordinated testing.'}
records=json.loads((a.frames/'bone_samples.json').read_text())
contact=Image.new('RGB',(8*128+92,4*128+20),'#93b982')
d=ImageDraw.Draw(contact)
report={'frame_count':0,'states':{},'fixed_pivot':[64,112]}
for state_no,(state,(action,fps)) in enumerate(states.items()):
 atlas=Image.new('RGBA',(1024,512)); frames=[]
 bounds=[]; digests=set(); separate=[set() for _ in range(4)]
 for direction in range(4):
  for i in range(8):
   im=Image.open(a.frames/f'{state}-{direction}-{i}.png').convert('RGBA')
   assert im.size==(128,128)
   bb=im.getchannel('A').getbbox()
   assert bb and 0<bb[0]<bb[2]<128 and 0<bb[1]<bb[3]<128, (state,direction,i,bb)
   assert im.getchannel('A').getextrema()==(0,255)
   digest=hashlib.sha256(im.tobytes()).hexdigest()
   assert digest not in separate[direction], (state,direction,i,'duplicate frame')
   separate[direction].add(digest);digests.add(digest);bounds.append(bb)
   atlas.paste(im,(i*128,direction*128))
   if direction==0:
    contact.paste(im,(92+i*128,state_no*128+20),im)
    frames.append(im)
 report['frame_count']+=32
 name=f'resident_{state}.png'; p=a.target/name
 atlas.save(p,optimize=True)
 meta['states'][state]={'texture':name,'fps':fps,'frame_count':8,'loop':True,'source_action':action,'sha256':hashlib.sha256(p.read_bytes()).hexdigest()}
 report['states'][state]={'unique_rgba_frames':len(digests),'bounds_inclusive_min_exclusive_max':[min(b[0] for b in bounds),min(b[1] for b in bounds),max(b[2] for b in bounds),max(b[3] for b in bounds)],'sha256':meta['states'][state]['sha256']}
 # Verify leg and arm changes in original pose sample data, not noise-only frames.
 rr=[r for r in records if r['state']==state]
 excursion={key:max(math.dist(r[key],rr[0][key]) for r in rr) for key in ['root','left','right','hand_l','hand_r']}
 report['states'][state]['world_bone_excursion']=excursion
 assert excursion['root']<.00001
 if state=='walk':
  assert min(excursion['left'],excursion['right'])>.1 and max(excursion['hand_l'],excursion['hand_r'])>.1
 if state=='work':
  assert max(excursion['hand_l'],excursion['hand_r'])>.1
 d.text((8,20+state_no*128+52),state.upper(),fill='#183a2a')
d.text((10,2),'Resident action contact sheet • 8 samples each • southwest',fill='#183a2a')
contact.save(a.preview/'resident_action_contact.png')
preview=[]
for frame in range(24):
 img=Image.new('RGB',(4*128,4*128),'#93b982')
 for j,(state,(_,fps)) in enumerate(states.items()):
  idx=int(frame*fps/12)%8
  for direction in range(4):
   im=Image.open(a.frames/f'{state}-{direction}-{idx}.png').convert('RGBA')
   img.paste(im,(direction*128,j*128),im)
 preview.append(img)
preview[0].save(a.preview/'resident_animation_preview.gif',save_all=True,append_images=preview[1:],duration=83,loop=0,optimize=True)
(a.target/'resident_atlas.json').write_text(json.dumps(meta,indent=2)+'\n')
(a.preview/'asset_validation.json').write_text(json.dumps(report,indent=2)+'\n')
(a.preview/'bone_samples.json').write_text(json.dumps(records,indent=2)+'\n')
print(json.dumps(report,indent=2))
