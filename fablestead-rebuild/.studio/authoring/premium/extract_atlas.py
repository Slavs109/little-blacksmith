"""Extract original generated RGBA atlas cells; retain true alpha, exact 2px border."""
from pathlib import Path
from PIL import Image
import hashlib,json,sys,os
atlas=Path(sys.argv[1]);dest=Path(sys.argv[2]);cols=int(sys.argv[3]);rows=int(sys.argv[4]);names=sys.argv[5:]
assert len(names)==cols*rows
im=Image.open(atlas).convert("RGBA")
w,h=im.size
row_bounds=json.loads(os.environ.get('ATLAS_ROW_BOUNDS',json.dumps([round(i*h/rows) for i in range(rows+1)])))
col_bounds=json.loads(os.environ.get('ATLAS_COL_BOUNDS',json.dumps([round(i*w/cols) for i in range(cols+1)])))
assert row_bounds[0]==0 and row_bounds[-1]==h and col_bounds[0]==0 and col_bounds[-1]==w

components=None
if os.environ.get("ATLAS_COMPONENTS")=="1":
 import numpy as np
 from scipy.ndimage import label,find_objects
 alpha_all=np.asarray(im.getchannel('A'))
 labels,_=label(alpha_all>=4)
 bins=np.bincount(labels.ravel())
 found=[(i+1,sl) for i,sl in enumerate(find_objects(labels)) if sl and bins[i+1]>500]
 assert len(found)==rows*cols,(len(found),rows*cols)
 found.sort(key=lambda item:(item[1][0].start+item[1][0].stop)/2)
 components=[]
 for y in range(rows):
  parts=found[y*cols:(y+1)*cols]
  parts.sort(key=lambda item:(item[1][1].start+item[1][1].stop)/2)
  components.extend(parts)
manifest=dest/'manifest.json'
data=json.loads(manifest.read_text())
for idx,key in enumerate(names):
 if key=='-':continue
 col,row=idx%cols,idx//cols
 box=(col_bounds[col],row_bounds[row],col_bounds[col+1],row_bounds[row+1])
 if components is not None:
  component,sl=components[idx]
  box=(sl[1].start,sl[0].start,sl[1].stop,sl[0].stop)
 cell=im.crop(box)
 if components is not None:
  selected=np.asarray(cell.getchannel('A')).copy()
  selected[labels[sl]!=component]=0
  cell.putalpha(Image.fromarray(selected))
 # The image model can leave faint alpha=1..3 speckles across transparent cells.
 # Clear only this <1.2% opacity noise; preserve all visible antialiasing.
 alpha=cell.getchannel('A').point(lambda v:0 if v<4 else v)
 cell.putalpha(alpha);used=alpha.getbbox()
 assert used is not None, key
 print(key,box,used)
 crop=cell.crop(used)
 # Actual source pixels retained, no scaling or fake transparency.
 out=Image.new('RGBA',(crop.width+4,crop.height+4),(0,0,0,0));out.paste(crop,(2,2))
 assert out.width<=1024 and out.height<=1024 and out.width>=48 and out.height>=48,(key,out.size)
 path=dest/(key+'.png');out.save(path,optimize=True)
 data['records'][key]={'path':'assets/lookdev/'+path.name,'source_render_sha256':hashlib.sha256(atlas.read_bytes()).hexdigest(),'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'size':list(out.size),'pivot':[.5,1-2/out.height],'alpha_bbox':[2,2,out.width-2,out.height-2],'origin_camera':'original generated orthographic 2:1-style illustration; bottom-center terrain pivot','source':'original AI-generated premium lookdev atlas; exact cell crop, alpha preserved','atlas_cell':list(box),'source_alpha_bbox':list(used),'transparent_noise_floor':3}
data['status']='premium golden-slice internal lookdev, exact in-game owner approval pending; artwork provenance recorded'
manifest.write_text(json.dumps(data,indent=2)+'\n')
