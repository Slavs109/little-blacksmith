extends SceneTree
## Validate the actual authored golden sprite source and engine imports.
var checks:=0
var fails:=0
func _initialize(): run.call_deferred()
func ck(condition:bool,label:String)->void:
	checks+=1
	if not condition:
		fails+=1
		print("FAIL: ",label)
func run()->void:
	var m=JSON.parse_string(FileAccess.get_file_as_string("res://assets/lookdev/manifest.json"))
	ck(m is Dictionary and m.get("records",{}).size()==16,"sixteen actual original pilot sprites")
	if fails>0:quit(1);return
	for key in m.records:
		var row:Dictionary=m.records[key]
		var p:String="res://"+String(row.path)
		var im:=Image.new()
		var decoded:=im.load_png_from_buffer(FileAccess.get_file_as_bytes(p))
		ck(decoded==OK and not im.is_empty(),key+" source PNG actual decode")
		if decoded!=OK or im.is_empty():continue
		ck(FileAccess.get_sha256(p)==row.sha256,key+" exact original crop hash")
		ck(im.get_width()==int(row.size[0]) and im.get_height()==int(row.size[1]),key+" original size")
		ck(im.detect_alpha()!=Image.ALPHA_NONE,key+" genuine transparent cutout")
		var rect:=im.get_used_rect()
		ck(rect.position==Vector2i(2,2) and rect.end==im.get_size()-Vector2i(2,2),key+" exact transparent border")
		var tex=load(p) as Texture2D
		ck(tex!=null and tex.get_size()==Vector2(im.get_size()),key+" actual engine texture")
		ck(absf(float(row.pivot[1])-(1.0-2.0/im.get_height()))<.0001 and float(row.pivot[0])==.5,key+" ground pivot")
	print("REBUILD_ASSET_VALIDATION ",checks," checks ",fails," failures")
	quit(1 if fails else 0)
