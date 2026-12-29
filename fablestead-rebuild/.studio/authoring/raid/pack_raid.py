"""Validate and pack guard/undead motion pilots from true original skeletal renders."""
import argparse,pathlib,hashlib,json,math
from PIL import Image,ImageDraw
p=argparse.ArgumentParser();p.add_argument('frames',type=pathlib.Path);p.add_argument('target',type=pathlib.Path);p.add_argument('review',type=pathlib.Path);a=p.parse_args()
a.target.mkdir(parents=True,exist_ok=True);a.review.mkdir(parents=True,exist_ok=True)
states={
 'guard':{'attack':('attack_guard_rig',14,False),'idle':('idle_guard_rig',3,True),'walk':('walk_guard_rig',12,True),'ready':('ready_guard_rig',8,True)},
 'raider':{'idle':('idle_faction_undead_rig',3,True),'walk':('walk_faction_undead_rig',12,True),'attack':('attack_faction_undead_rig',14,False),'hurt':('hurt_faction_undead_rig',14,False),'death':('die_faction_undead_rig',7,False)}
}
meta={'schema':1,'source_repo':'Slavs109/Sprite-studio@7de9ce2078f1636b03102495f9079fac9a94ce7f','source_license':'CC0-1.0','rig_bones':43,'frame_width':128,'frame_height':128,'columns':8,'rows':4,'frame_count':8,'direction_rows':{'SW':0,'SE':1,'NE':2,'NW':3},'direction_map':{'+y':0,'+x':1,'-y':2,'-x':3},'pivot':[64,112],'nominal_visible_height_px':94,'ortho_scale':2.48,'roles':{},'source_clip_index':'assets/3d/animations/clip_index.json','attack_source_hit_progress':.48,'note':'One-shot clips include both endpoints. Attack/hurt/death are not loops; hit timing authoritative in game. Death preserves authored bone pitch and height, planar corpse recentered around actor anchor. Guard role uses compact 0.45x tool geometry with unchanged attachment/grip for all supplied states.'}
sources={'guard':'bd9b3743a121534870dd483d98f0074ac123673b8404791876b78b3db4b13489','raider':'15d0096c5bbf8625e27a18c37ec1eec2c06fc302509770c1c442d617b516f30f'}
report={'frame_count':0,'states':{},'fixed_pivot':[64,112]}
for role,role_states in states.items():
 rp=a.frames/role
 meta['roles'][role]={'source_model':f'assets/3d/exports-glb/{"guard" if role=="guard" else "faction_undead"}.glb','source_sha256':sources[role],'states':{}}
 records=json.loads((rp/'bone_samples.json').read_text())
 for state,(action,fps,loop) in role_states.items():
  atlas=Image.new('RGBA',(1024,512));bounds=[];digests=set();per_dir=[]
  for direction in range(4):
   frame_hashes=[]
   for i in range(8):
    im=Image.open(rp/f'{state}-{direction}-{i}.png').convert('RGBA');assert im.size==(128,128)
    bb=im.getchannel('A').getbbox();assert bb and 0<bb[0]<bb[2]<128 and 0<bb[1]<bb[3]<128,(role,state,direction,i,bb)
    assert im.getchannel('A').getextrema()==(0,255)
    digest=hashlib.sha256(im.tobytes()).hexdigest();frame_hashes.append(digest);digests.add(digest);bounds.append(bb);atlas.paste(im,(i*128,direction*128))
   # Non-loop attack and hurt can return to exact rest pose at final frame.
   # Verify at least six distinct pose image frames, then verify real bone
   # motion in source samples below rather than relying on render variance.
   unique=len(set(frame_hashes));assert unique>=6,(role,state,direction,unique)
   per_dir.append(unique)
  report['frame_count']+=32
  name=f'{role}_{state}.png';file=a.target/name;atlas.save(file,optimize=True)
  entry={'texture':name,'fps':fps,'frame_count':8,'loop':loop,'source_action':action,'sha256':hashlib.sha256(file.read_bytes()).hexdigest()}
  if state=='attack':entry['hit_progress']=.48;entry['source_duration_seconds']=.52
  if state=='death':entry['anchor']='actor origin, recentered fall around cell'
  meta['roles'][role]['states'][state]=entry
  rr=[r for r in records if r['state']==state]
  assert len(rr)==8
  excursion={key:max(math.dist(r[key],rr[0][key]) for r in rr) for key in ['root','left','right','hand_l','hand_r']}
  planar_root=max(math.hypot(r['root'][0],r['root'][1]) for r in rr)
  if state!='death':assert planar_root<.0001,(role,state,planar_root)
  if state=='walk':assert min(excursion['left'],excursion['right'])>.1,(role,state,excursion)
  if state in ('attack','hurt','death'):assert max(excursion['hand_l'],excursion['hand_r'])>.1,(role,state,excursion)
  report['states'][f'{role}_{state}']={'unique_rgba_hashes':len(digests),'unique_per_direction':per_dir,'bounds_inclusive_min_exclusive_max':[min(b[0] for b in bounds),min(b[1] for b in bounds),max(b[2] for b in bounds),max(b[3] for b in bounds)],'world_bone_excursion':excursion,'max_planar_root':planar_root,'sha256':entry['sha256']}
 (a.review/f'{role}_bone_samples.json').write_text(json.dumps(records,indent=2)+'\n')
contact=Image.new('RGB',(8*128+128,5*128+28),'#90ae7d');d=ImageDraw.Draw(contact)
for j,(role,state) in enumerate([('guard','attack'),('raider','walk'),('raider','attack'),('raider','hurt'),('raider','death')]):
 d.text((3,j*128+65),f'{role} {state}'.upper(),fill='#20342a')
 for i in range(8):
  im=Image.open(a.frames/role/f'{state}-0-{i}.png').convert('RGBA')
  contact.paste(im,(128+i*128,j*128+28),im)
d.text((7,7),'Raid pilot native Blender contact sheet - southwest',fill='#20342a')
contact.save(a.review/'raid_source_contact.png')
# show paired actors in source animation with stable timing (no invented gameplay)
gif=[]
for f in range(40):
 t=f/12
 gs='ready' if t<.7 else 'attack' if t<1.45 else 'ready'
 rs='walk' if t<.7 else 'attack' if t<1.45 else 'hurt' if t<2.1 else 'death'
 state_pair=[('guard',gs,max(0,t-(0 if gs=='ready' else .7))),('raider',rs,max(0,t-(0 if rs=='walk' else .7 if rs=='attack' else 1.45 if rs=='hurt' else 2.1)))]
 im=Image.new('RGB',(4*128,2*128+26),'#90ae7d');d=ImageDraw.Draw(im)
 d.text((4,3),f'Guard {gs} / raider {rs}; source pose demonstration',fill='#20342a')
 for j,(role,state,phase) in enumerate(state_pair):
  _,fps,loop=states[role][state]
  i=int(phase*fps)%8 if loop else min(7,int(phase*fps))
  for direction in range(4):
   rendered=Image.open(a.frames/role/f'{state}-{direction}-{i}.png').convert('RGBA')
   im.paste(rendered,(direction*128,j*128+26),rendered)
 gif.append(im)
gif[0].save(a.review/'raid_source_animation_preview.gif',save_all=True,append_images=gif[1:],duration=83,loop=0,optimize=True)
(a.target/'raid_atlas.json').write_text(json.dumps(meta,indent=2)+'\n')
(a.review/'asset_validation.json').write_text(json.dumps(report,indent=2)+'\n')
print('RAID_ATLAS_VALIDATION',report['frame_count'],'frames; bounds:',{k:v['bounds_inclusive_min_exclusive_max'] for k,v in report['states'].items()})
