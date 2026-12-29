extends SceneTree
## Optional private-source fixture. Public native fallback is tested separately.
## No source archive references are embedded in this test.
const KEYS=["terrain_pine","terrain_rocks","terrain_stump"]
const ROOT="res://assets/studio/"
var checks:=0
var failures:=0
func ck(v:bool,label:String)->void:
	checks+=1
	if not v:
		failures+=1
		push_error(label)
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var manifest_path:=ROOT+"terrain_manifest.json"
	var present:=0
	for key in KEYS:
		if FileAccess.file_exists(ROOT+key+".png"):
			present+=1
	if not FileAccess.file_exists(manifest_path) and present==0:
		print("TERRAIN_PROP_VALIDATION SKIP optional private artwork absent; use public native fallback visual test")
		quit(0)
		return
	ck(present==KEYS.size() and FileAccess.file_exists(manifest_path),"all optional private files and manifest present, or none")
	if failures>0:
		quit(1)
		return
	var manifest=JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	ck(manifest is Dictionary and manifest.get("records",{}).size()==KEYS.size(),"exact three supplemental props")
	if failures>0:
		quit(1)
		return
	for k in KEYS:
		ck(manifest.records.has(k),k+" inventory key")
		if not manifest.records.has(k):continue
		var row:Dictionary=manifest.records[k]
		var p:String=ROOT+String(k)+".png"
		var im:=Image.new()
		var decode:=im.load_png_from_buffer(FileAccess.get_file_as_bytes(p))
		ck(decode==OK and not im.is_empty(),k+" actual PNG decode")
		if decode!=OK or im.is_empty():continue
		ck(im.get_width()==row.size[0] and im.get_height()==row.size[1],k+" recorded pixel dimensions")
		ck(FileAccess.get_sha256(p)==row.sha256,k+" exact PNG file hash")
		ck(im.detect_alpha()!=Image.ALPHA_NONE,k+" actual transparent alpha")
		var b:=im.get_used_rect()
		ck(b.position==Vector2i(2,2) and b.end==im.get_size()-Vector2i(2,2),k+" exact 2px transparent border")
		im.convert(Image.FORMAT_RGBA8)
		var hash:=HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(im.get_data())
		ck(hash.finish().hex_encode()==row.pixel_rgba_sha256,k+" exact decoded RGBA pixel hash")
		var a_min:=255
		var a_max:=0
		var count:=0
		var pixels:=im.get_data()
		for i in range(3,pixels.size(),4):
			var a:=int(pixels[i])
			a_min=mini(a_min,a);a_max=maxi(a_max,a)
			if a>0:count+=1
		ck(a_min==row.alpha_min and a_max==row.alpha_max and count==row.nonzero_alpha_pixels,k+" measured alpha range and used pixel count")
		var tex:=ImageTexture.create_from_image(im)
		ck(tex!=null and tex.get_size()==Vector2(im.get_size()),k+" actual native ImageTexture")
		var sprite:=Sprite2D.new();sprite.texture=tex;root.add_child(sprite)
		ck(sprite.get_rect().size==Vector2(im.get_size()),k+" native Sprite2D bounds")
		sprite.queue_free()
		ck(row.pivot[0]==.5 and absf(row.pivot[1]-(1.0-2.0/im.get_height()))<.0001,k+" exact ground pivot")
		print("TERRAIN_PROP ",k," size=",im.get_size()," bounds=",b," alpha=",a_min,"..",a_max," count=",count)
	print("TERRAIN_PROP_VALIDATION checks=",checks," failures=",failures)
	quit(1 if failures else 0)
