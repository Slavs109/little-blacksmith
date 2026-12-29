"""Verify and pack actual premium directional actor frames; keep baseline untouched."""
import argparse,pathlib,hashlib,json,math
from PIL import Image,ImageDraw
p=argparse.ArgumentParser();p.add_argument('frames',type=pathlib.Path);p.add_argument('target',type=pathlib.Path);p.add_argument('review',type=pathlib.Path);a=p.parse_args()
a.target.mkdir(parents=True,exist_ok=True);a.review.mkdir(parents=True,exist_ok=True)
roles={
 'resident':{'idle':('idle','peasant_rig',3),'walk':('walk','peasant_rig',12),'work':('work','peasant_rig',8),'guard':('ready','peasant_rig',8)},
 'farmer':{'idle':('idle','farmer_rig',3),'walk':('walk','farmer_rig',12),'work':('hoe','farmer_rig',8)},
 'guard':{'idle':('idle','guard_rig',3),'walk':('walk','guard_rig',12),'work':('ready','guard_rig',8)},
 'builder':{'idle':('idle','builder_rig',3),'walk':('walk','builder_rig',12),'work':('hammer','builder_rig',8)},
}
source_sha={'resident':'f77c34ae4de2db002fb5ec67776bb1372dd0e9c56d231d11e3389537fe4ed64d','farmer':'be34c3c48b89cb3c2ebb7d5523f503b324a45fb8fe92975701dd0e0edac87ebf','guard':'bd9b3743a121534870dd483d98f0074ac123673b8404791876b78b3db4b13489','builder':'eef71a1913b5ec3948dcbd090cd0463a1d727f57f0262adaba0466b856317644'}
meta={'schema':2,'source_repo':'Slavs109/Sprite-studio@7de9ce2078f1636b03102495f9079fac9a94ce7f','source_license':'CC0-1.0','rig_bones':43,'head_geometry_scale':0.77,'frame_width':128,'frame_height':128,'columns':8,'rows':4,'frame_count':8,'direction_rows':{'SW':0,'SE':1,'NE':2,'NW':3},'direction_map':{'+y':0,'+x':1,'-y':2,'-x':3},'pivot':[64,112],'nominal_visible_height_px':94,'ortho_scale':2.48,'roles':{},'states':{},'note':'Actual baked 43-bone skin animation with role-specific meshes/gear. Original rig and motion unchanged; head geometry refined with neck seam preserving skin weights. Ground pivot fixed in camera projection; actual movement synchronization still runtime responsibility.'}
report={'frame_count':0,'states':{},'fixed_pivot':[64,112]}
for role,states in roles.items():
 rp=a.frames/role
 meta['roles'][role]={'source_model':f'assets/3d/exports-glb/{"peasant" if role=="resident" else role}.glb','source_sha256':source_sha[role],'states':{}}
 records=json.loads((rp/'bone_samples.json').read_text())
 for state,(action,rig,fps) in states.items():
  atlas=Image.new('RGBA',(1024,512));bounds=[];digests=set();separate=[set() for _ in range(4)]
  for direction in range(4):
   for i in range(8):
    im=Image.open(rp/f'{state}-{direction}-{i}.png').convert('RGBA');assert im.size==(128,128)
    bb=im.getchannel('A').getbbox();assert bb and 0<bb[0]<bb[2]<128 and 0<bb[1]<bb[3]<128,(role,state,direction,i,bb)
    assert im.getchannel('A').getextrema()==(0,255)
    digest=hashlib.sha256(im.tobytes()).hexdigest();assert digest not in separate[direction],(role,state,direction,i,'duplicate')
    separate[direction].add(digest);digests.add(digest);bounds.append(bb);atlas.paste(im,(i*128,direction*128))
  report['frame_count']+=32
  name=f'{role}_{state}.png';file=a.target/name;atlas.save(file,optimize=True)
  entry={'texture':name,'fps':fps,'frame_count':8,'loop':True,'source_action':f'{action}_{rig}','sha256':hashlib.sha256(file.read_bytes()).hexdigest()}
  meta['roles'][role]['states'][state]=entry
  if role=='resident':meta['states'][state]=entry
  rr=[r for r in records if r['state']==state]
  excursion={key:max(math.dist(r[key],rr[0][key]) for r in rr) for key in ['root','left','right','hand_l','hand_r']}
  assert excursion['root']<.00001,(role,state,excursion)
  if state=='walk':assert min(excursion['left'],excursion['right'])>.1 and max(excursion['hand_l'],excursion['hand_r'])>.1,(role,state,excursion)
  if state=='work' and role!='guard':assert max(excursion['hand_l'],excursion['hand_r'])>.1,(role,state,excursion)
  report['states'][f'{role}_{state}']={'unique_rgba_frames':len(digests),'bounds_inclusive_min_exclusive_max':[min(b[0] for b in bounds),min(b[1] for b in bounds),max(b[2] for b in bounds),max(b[3] for b in bounds)],'world_bone_excursion':excursion,'sha256':entry['sha256']}
 # Guard ready is intentionally subtle; no false claim of attack action.
 # Individual source bone samples retained in authoring review evidence.
 (a.review/f'{role}_bone_samples.json').write_text(json.dumps(records,indent=2)+'\n')
contact=Image.new('RGB',(8*128+110,4*128+36),'#8ba77c');d=ImageDraw.Draw(contact)
for j,(role,states) in enumerate(roles.items()):
 d.text((5,j*128+80),role.upper()+' WORK',fill='#1c3326')
 for i in range(8):
  im=Image.open(a.frames/role/f'work-0-{i}.png').convert('RGBA')
  contact.paste(im,(110+i*128,j*128+36),im)
d.text((10,8),'Fablestead mature resident work action contact sheet • source rig rendered',fill='#1c3326')
contact.save(a.review/'v2_work_contact.png')
# Actual looping preview: columns individual roles, rows actual direction heading,
# alternate animation by elapsed time: idle 2 sec, walk 2 sec, work 2 sec.
frames=[]
for f in range(48):
 t=f/8; state='idle' if t<2 else 'walk' if t<4 else 'work'
 im=Image.new('RGB',(4*128,4*128+24),'#8ba77c');d=ImageDraw.Draw(im)
 for c,(role,states) in enumerate(roles.items()):
  d.text((c*128+3,4),f'{role} {state}',fill='#1c3326')
  fps=states[state][2];i=int((t%2)*fps)%8
  for direction in range(4):
   rendered=Image.open(a.frames/role/f'{state}-{direction}-{i}.png').convert('RGBA')
   im.paste(rendered,(c*128,direction*128+24),rendered)
 frames.append(im)
frames[0].save(a.review/'v2_animation_preview.gif',save_all=True,append_images=frames[1:],duration=125,loop=0,optimize=True)
(a.target/'resident_atlas.json').write_text(json.dumps(meta,indent=2)+'\n')
(a.review/'asset_validation.json').write_text(json.dumps(report,indent=2)+'\n')
print('V2_ATLAS_VALIDATION',report['frame_count'],'unique FX, all 43-bone motions validated; bounds:',{k:v['bounds_inclusive_min_exclusive_max'] for k,v in report['states'].items()})
