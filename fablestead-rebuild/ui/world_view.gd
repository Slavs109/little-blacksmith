extends Control
## New map presentation for the Rebuild prototype. Native 2D isometric
## ground and depth-sorted original orthographic renders; never a 3D sim.
## Selection and placement preview are read-only: Main owns paid actions.
signal cell_selected(cell: Vector2i)
signal building_selected(id: int)
signal zoom_changed(value: float)

const MODEL_PATH := "res://assets/lookdev/"
const MODEL_KEYS := ["house","camp","tree","villager","farm","farmer","terrain_pine","well","mill","workshop","market","granary","hall","bakery","guard_post"]
const GRASS := Color("#78b94a")
const GRASS_DARK := Color("#4b963b")
const GRASS_LIGHT := Color("#a6ce62")
const WARM_SOIL := Color("#c79959")
const INK := Color("#283a32")

var world
var grid_size:=Vector2i(22,16)
var zoom:=.78
var camera_center:=Vector2(10.5,7.5)
var pan_offset:=Vector2.ZERO
var tile_pixels:=84.0
var screen_origin:=Vector2.ZERO
var build_mode:=false
var selected_cell:=Vector2i(-1,-1)
var selected_building_id:=-1
var preview_cell:=Vector2i(-1,-1)
var preview_type:=""
var preview_valid:=false
var reduced_motion:=false
var simulation_running:=true
var _safe_rect:=Rect2()
var _occlusions:Array[Rect2]=[]
var _models:Dictionary={}
var _model_counts:Dictionary={}
# Manifest-approved exact alpha crop pivots (source PNGs untouched).
const MODEL_PIVOTS:Dictionary={"house":.994382,"camp":.993976,"tree":.994638,"villager":.991304,"farm":.992832,"guard_post":.994565,"bakery":.993921}
var _building_hits:Array[Dictionary]=[]
var _touch_points:Dictionary={}
var _gesture_drag:=false
var _gesture_multi:=false
var _gesture_start:=Vector2.ZERO
var _mouse_active:=false
var _mouse_start:=Vector2.ZERO
var _mouse_previous:=Vector2.ZERO
var _mouse_dragged:=false
var _touch_stamp:=-1000
var _people_positions:Dictionary={}
var _people_targets:Dictionary={}
var _people_rows:Dictionary={}
var _terrain_cache:Dictionary={}
var _terrain_seed:=7
var _render_stats:Dictionary={}

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	clip_contents=true
	for key:String in MODEL_KEYS:
		var path:=MODEL_PATH+key+".png"
		if not ResourceLoader.exists(path):continue
		var texture:=load(path) as Texture2D
		if texture!=null and mini(texture.get_width(),texture.get_height())>=48 and maxi(texture.get_width(),texture.get_height())<=1024:
			_models[key]=texture
	resized.connect(_resize_view)

func _resize_view()->void:
	_update_projection()
	queue_redraw()

func set_world(value)->void:
	world=value
	_people_positions.clear()
	_people_targets.clear()
	_people_rows.clear()
	_terrain_cache.clear()
	_terrain_seed=int(world.seed) if world!=null else 7
	selected_cell=Vector2i(-1,-1)
	selected_building_id=-1
	preview_cell=Vector2i(-1,-1)
	preview_type=""
	preview_valid=false
	sync_world()
	reset_camera()

func sync_world()->void:
	if world==null:return
	# WorldSim contract: terrain cells and real structure/resident rows.
	# Read only; no new resource, schedule, pathfinding or construction rule.
	_sync_grid()
	_sync_residents()
	queue_redraw()

func _sync_grid()->void:
	var w=world.get("grid_width")
	var h=world.get("grid_height")
	if w!=null and h!=null:
		grid_size=Vector2i(clampi(int(w),1,100),clampi(int(h),1,100))

func set_build_mode(enabled:bool)->void:
	build_mode=enabled
	if not enabled:
		preview_type=""
		preview_cell=Vector2i(-1,-1)
	queue_redraw()

func set_selected_cell(cell:Vector2i)->void:
	selected_cell=cell
	selected_building_id=-1
	queue_redraw()

func set_preview(type:String,cell:Vector2i,valid:bool)->void:
	preview_type=type
	preview_cell=cell
	preview_valid=valid
	selected_cell=cell
	queue_redraw()

func set_safe_area(rect:Rect2,occlusions:Array[Rect2]=[])->void:
	if rect==_safe_rect and occlusions==_occlusions:return
	_safe_rect=rect
	_occlusions=occlusions.duplicate()
	queue_redraw()

func _safe()->Rect2:
	var full:=Rect2(Vector2.ZERO,size)
	var r:=full.intersection(_safe_rect)
	return r if r.size.x>=100 and r.size.y>=100 else full

func _tile_base()->float:
	return clampf(size.y*.128,68.0,100.0)

func reset_camera()->void:
	# Center is a readable founding view, not a tiny whole-island map.
	# Explicit zoom-out still reveals every real tile.
	camera_center=Vector2(grid_size-Vector2i.ONE)*.5
	if world!=null:
		for row:Dictionary in world.buildings:
			if String(row.type)=="camp":
				camera_center=_building_center(row)
				break
	zoom=.86
	pan_offset=_safe().get_center()-size*.5
	_update_projection()
	zoom_changed.emit(zoom)
	queue_redraw()

func focus_cell(cell:Vector2i,focus_zoom:float=0.0)->void:
	camera_center=Vector2(cell)
	pan_offset=_safe().get_center()-size*.5
	if focus_zoom>0.0:zoom=clampf(focus_zoom,.45,2.0)
	_update_projection()
	_clamp_camera()
	zoom_changed.emit(zoom)
	queue_redraw()

func zoom_by(factor:float)->void:
	if factor>0.0:_zoom_at(_safe().get_center(),zoom*factor)

func set_zoom(value:float)->void:
	_zoom_at(_safe().get_center(),value)

func _update_projection()->void:
	tile_pixels=_tile_base()*zoom
	screen_origin=size*.5+pan_offset-_iso(camera_center)

func _iso(world_pos:Vector2)->Vector2:
	return Vector2(world_pos.x-world_pos.y,(world_pos.x+world_pos.y)*.5)*tile_pixels*.5

func project_cell(cell:Vector2)->Vector2:
	return screen_origin+_iso(cell)

func screen_to_world(point:Vector2)->Vector2:
	var p:Vector2=point-screen_origin
	var d:=p/tile_pixels
	return Vector2(d.x+2.0*d.y,2.0*d.y-d.x)

func _cell_at(point:Vector2)->Vector2i:
	return Vector2i(screen_to_world(point).round())

func _inside(cell:Vector2i)->bool:
	return cell.x>=0 and cell.y>=0 and cell.x<grid_size.x and cell.y<grid_size.y

func _clamp_camera()->void:
	var anchor:=_safe().get_center()
	var w:=screen_to_world(anchor)
	var bounded:=Vector2(clampf(w.x,-.6,float(grid_size.x)-.4),clampf(w.y,-.6,float(grid_size.y)-.4))
	pan_offset+=anchor-project_cell(bounded)
	_update_projection()

func _drag_map(delta:Vector2)->void:
	pan_offset+=delta
	_update_projection()
	_clamp_camera()
	queue_redraw()

func _zoom_at(anchor:Vector2,value:float)->void:
	_update_projection()
	var under:=screen_to_world(anchor)
	zoom=clampf(value,.45,2.0)
	_update_projection()
	pan_offset+=anchor-project_cell(under)
	_update_projection()
	_clamp_camera()
	zoom_changed.emit(zoom)
	queue_redraw()

func _on_screen(at:Vector2,margin:=0.0)->bool:
	return Rect2(Vector2(-margin,-margin),size+Vector2.ONE*margin*2.0).has_point(at)

func _seed_noise(x:int,y:int,salt:int)->float:
	return float(posmod((x*73856093)^(y*19349663)^(_terrain_seed*83492791)^(salt*131071),104729))/104728.0

func _smooth_noise(p:Vector2,period:float,salt:int)->float:
	var q:=p/period
	var base:=Vector2i(q.floor())
	var f:=q-Vector2(base)
	f=f*f*(Vector2(3,3)-f*2.0)
	return lerpf(lerpf(_seed_noise(base.x,base.y,salt),_seed_noise(base.x+1,base.y,salt),f.x),lerpf(_seed_noise(base.x,base.y+1,salt),_seed_noise(base.x+1,base.y+1,salt),f.x),f.y)

func _terrain(cell:Vector2i)->String:
	if world==null or not _inside(cell):return "grass"
	return String(world.terrain_at(cell.x,cell.y))

func _tile_pigment(cell:Vector2i,corner:Vector2)->Color:
	var k:=Vector4i(cell.x,cell.y,roundi(corner.x*2),roundi(corner.y*2))
	if _terrain_cache.has(k):return _terrain_cache[k]
	var terrain:=_terrain(cell)
	var world_pos:=Vector2(cell)+corner
	var broad:=_smooth_noise(world_pos,5.0,3)
	var fine:=_smooth_noise(world_pos,1.7,9)
	var grass:=GRASS.lerp(GRASS_DARK,smoothstep(.34,.86,broad)*.78).lerp(GRASS_LIGHT,smoothstep(.62,.12,broad)*.64)
	grass=grass.lerp(GRASS_LIGHT,fine*.07)
	var result:=grass
	match terrain:
		"forest","wood","woods":result=grass.lerp(Color("#4e9b3e"),.35)
		"stone","rock","mountain","quarry":result=grass.lerp(Color("#a1b09c"),.27+broad*.12)
		"water","pond","river":result=Color("#41b8c8").lerp(Color("#278eb3"),broad)
		"sand","dirt","road","path":result=WARM_SOIL.lerp(Color("#e1b875"),fine*.6)
	_terrain_cache[k]=result
	return result


func _batch()->Dictionary:
	return {"points":PackedVector2Array(),"colors":PackedColorArray(),"indices":PackedInt32Array()}

func _poly(batch:Dictionary,points:PackedVector2Array,color:Color)->void:
	var start:int=batch.points.size()
	for point in points:
		batch.points.append(point)
		batch.colors.append(color)
	for i in range(1,points.size()-1):
		batch.indices.append(start)
		batch.indices.append(start+i)
		batch.indices.append(start+i+1)

func _submit(batch:Dictionary)->void:
	if not batch.indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),batch.indices,batch.points,batch.colors)

func _diamond(at:Vector2,scale:=1.0)->PackedVector2Array:
	var hw:=tile_pixels*.5*scale
	var hh:=tile_pixels*.25*scale
	return PackedVector2Array([at-Vector2(0,hh),at+Vector2(hw,0),at+Vector2(0,hh),at-Vector2(hw,0)])

func _solid_diamond(at:Vector2,color:Color,outline:=Color.TRANSPARENT,scale:=1.0)->void:
	var points:=_diamond(at,scale)
	draw_colored_polygon(points,color)
	if outline.a>0.0:
		points.append(points[0])
		draw_polyline(points,outline,1.4,true)

func _shadow(batch:Dictionary,at:Vector2,radii:Vector2)->void:
	for layer in 2:
		var points:=PackedVector2Array()
		var scale:=1.25 if layer==0 else .72
		var move:=Vector2(tile_pixels*.09,tile_pixels*.04) if layer==0 else Vector2.ZERO
		for i in 14:
			var angle:=float(i)*TAU/14.0
			points.append(at+move+Vector2(cos(angle),sin(angle))*radii*scale)
		_poly(batch,points,Color(.10,.20,.08,.16 if layer==0 else .23))

func _shore_bank(batch:Dictionary,cell:Vector2i)->void:
	# A sandy bank is a thin native decoration strictly inside real water
	# tiles. Placement and the authoritative grid remain unchanged.
	for dir:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var neighbor:=cell+dir
		if not _inside(neighbor) or _terrain(neighbor)=="water":continue
		var center:=Vector2(cell)
		var normal:=Vector2(dir)
		var tangent:=Vector2(-dir.y,dir.x)*.5
		var a:=center+normal*.5+tangent
		var b:=center+normal*.5-tangent
		var c:=b-normal*.13
		var d:=a-normal*.13
		_poly(batch,PackedVector2Array([project_cell(a),project_cell(b),project_cell(c),project_cell(d)]),Color("#d8c48a"))
		var e:=c-normal*.075
		var f:=d-normal*.075
		_poly(batch,PackedVector2Array([project_cell(d),project_cell(c),project_cell(e),project_cell(f)]),Color("#81c4b1"))

func _draw_map()->void:
	var ground:=_batch()
	var nature:=_batch()
	var banks:=_batch()
	var grid_lines:=PackedVector2Array()
	var visible:=0
	# Grid itself is authoritative; background is decorative color only.
	var corners:=PackedVector2Array([project_cell(Vector2(-.5,-.5)),project_cell(Vector2(grid_size.x-.5,-.5)),project_cell(Vector2(grid_size.x-.5,grid_size.y-.5)),project_cell(Vector2(-.5,grid_size.y-.5))])
	var lip:=Vector2(0,tile_pixels*.17)
	var shadow:=PackedVector2Array()
	for p in corners:shadow.append(p+lip+Vector2(6,7))
	draw_colored_polygon(shadow,Color("#75a580"))
	draw_colored_polygon(PackedVector2Array([corners[1],corners[2],corners[2]+lip,corners[1]+lip]),Color("#657d3c"))
	draw_colored_polygon(PackedVector2Array([corners[2],corners[3],corners[3]+lip,corners[2]+lip]),Color("#99854c"))
	for y in grid_size.y:
		for x in grid_size.x:
			var cell:=Vector2i(x,y)
			var at:=project_cell(Vector2(cell))
			if not _on_screen(at,tile_pixels):continue
			visible+=1
			var terrain:=_terrain(cell)
			var start:int=ground.points.size()
			for offset:Vector2 in [Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(.5,.5),Vector2(-.5,.5)]:
				ground.points.append(project_cell(Vector2(cell)+offset))
				ground.colors.append(_tile_pigment(cell,offset))
			for index in [0,1,2,0,2,3]:ground.indices.append(start+index)
			if build_mode:
				var pts:=_diamond(at)
				grid_lines.append(pts[0]);grid_lines.append(pts[1])
				grid_lines.append(pts[1]);grid_lines.append(pts[2])
				if x==0 or y==grid_size.y-1:
					grid_lines.append(pts[2]);grid_lines.append(pts[3])
				if y==0 or x==grid_size.x-1:
					grid_lines.append(pts[3]);grid_lines.append(pts[0])
			if terrain=="water":_shore_bank(banks,cell)
			# Tiny native vegetation/shore marks; not resource objects.
			var hash:=_seed_noise(x,y,21)
			if terrain in ["grass","plain","land","forest","wood","woods"] and hash<.45:
				var q:=at+Vector2((_seed_noise(x,y,22)-.5)*tile_pixels*.46,(_seed_noise(x,y,23)-.5)*tile_pixels*.16)
				var h:=tile_pixels*.065
				for i in 3:
					var p:=q+Vector2((i-1)*h*.45,0)
					_poly(nature,PackedVector2Array([p-Vector2(h*.18,0),p+Vector2((i-1)*h*.38,-h),p+Vector2(h*.18,0)]),Color("#4d9138").lerp(Color("#9fc850"),float(i)*.20))
			elif terrain in ["stone","rock","mountain","quarry"]:
				var patch:=PackedVector2Array()
				for i in 9:
					var angle:=float(i)*TAU/9.0
					var radius:=.24+_seed_noise(x+i,y,42)*.1
					patch.append(at+_iso(Vector2(cos(angle),sin(angle))*radius))
				_poly(nature,patch,Color("#8eaa8b").lerp(Color("#b5b7a2"),hash*.35))
			elif terrain in ["water","pond","river"] and hash<.5:
				var q:=at+Vector2((hash-.25)*tile_pixels*.3,0)
				_poly(nature,PackedVector2Array([q-Vector2(tile_pixels*.14,0),q+Vector2(0,-tile_pixels*.015),q+Vector2(tile_pixels*.14,0),q+Vector2(0,tile_pixels*.015)]),Color(.72,.95,.92,.55))
	_submit(ground)
	_submit(banks)
	_submit(nature)
	if build_mode and not grid_lines.is_empty():draw_multiline(grid_lines,Color(.20,.33,.10,.30),1.0,true)
	_render_stats={"visible_tiles":visible,"ground_triangles":ground.indices.size()/3,"detail_triangles":nature.indices.size()/3+banks.indices.size()/3}

func _model(key:String,at:Vector2,height:float,modulate:=Color.WHITE)->bool:
	var texture:Texture2D=_models.get(key)
	if texture==null:return false
	var width:=height*float(texture.get_width())/maxf(1.0,float(texture.get_height()))
	draw_texture_rect(texture,Rect2(at-Vector2(width*.5,height*float(MODEL_PIVOTS.get(key,.985))),Vector2(width,height)),false,modulate)
	_model_counts[key]=int(_model_counts.get(key,0))+1
	return true

# Native original chunky dimensional fallbacks for structures without
# rendered assets. Faces share the exact map projection; no copied models.
func _prism(at:Vector2,sx:float,sy:float,height:float,color:Color)->void:
	var a:=at+_iso(Vector2(-sx,-sy))
	var b:=at+_iso(Vector2(sx,-sy))
	var c:=at+_iso(Vector2(sx,sy))
	var d:=at+_iso(Vector2(-sx,sy))
	var up:=Vector2(0,-height*tile_pixels)
	draw_colored_polygon(PackedVector2Array([b,c,c+up,b+up]),color.darkened(.18))
	draw_colored_polygon(PackedVector2Array([c,d,d+up,c+up]),color.darkened(.07))
	draw_colored_polygon(PackedVector2Array([a+up,b+up,c+up,d+up]),color.lightened(.10))

func _cottage(at:Vector2,body:Color,roof:Color,scale:=1.0)->void:
	var sx:=.38*scale
	var sy:=.35*scale
	var height:=.52*scale
	_prism(at,sx,sy,height,body)
	var roof_base:=Vector2(0,-height*tile_pixels)
	var p:=at+roof_base
	var a:=p+_iso(Vector2(-sx-.065,-sy-.065))
	var b:=p+_iso(Vector2(sx+.065,-sy-.065))
	var c:=p+_iso(Vector2(sx+.065,sy+.065))
	var d:=p+_iso(Vector2(-sx-.065,sy+.065))
	var peakA:=p+_iso(Vector2(-sx-.065,0))+Vector2(0,-tile_pixels*.25*scale)
	var peakB:=p+_iso(Vector2(sx+.065,0))+Vector2(0,-tile_pixels*.25*scale)
	draw_colored_polygon(PackedVector2Array([a,b,peakB,peakA]),roof.lightened(.11))
	draw_colored_polygon(PackedVector2Array([peakA,peakB,c,d]),roof.darkened(.05))
	draw_colored_polygon(PackedVector2Array([b,c,peakB]),body.lightened(.05))
	draw_line(peakA,peakB,roof.lightened(.25),2.1,true)
	var door:=at+_iso(Vector2(.05,sy))
	draw_colored_polygon(PackedVector2Array([door+Vector2(-4,1),door+Vector2(5,-3),door+Vector2(5,-tile_pixels*.20),door+Vector2(-4,-tile_pixels*.18)]),Color("#75513a"))
	draw_circle(door+Vector2(2,-tile_pixels*.09),1.4,Color("#f0c270"))

func _tree(at:Vector2,variant:float)->void:
	var height:=tile_pixels*(.97+variant*.37)
	var key:="terrain_pine" if variant>.62 and _models.has("terrain_pine") else "tree"
	if _model(key,at,height):return
	var trunk:=Color("#976641")
	_prism(at,.07,.07,.42,trunk)
	var p:=at-Vector2(0,height*.53)
	draw_circle(p,height*.31,Color("#43843e"),true,-1,true)
	draw_circle(p-Vector2(height*.10,height*.04),height*.27,Color("#71b84b"),true,-1,true)
	draw_circle(p-Vector2(height*.09,height*.15),height*.18,Color("#98cc63"),true,-1,true)

func _crop(at:Vector2,level:int)->void:
	_solid_diamond(at,Color("#ad773e"),Color("#82532e"),.90)
	var rows:=3 if level<=1 else 4
	for row in rows:
		var x:=lerpf(-.29,.29,float(row)/float(rows-1))
		for col in 3:
			var y:=lerpf(-.28,.28,float(col)/2.0)
			var p:=at+_iso(Vector2(x,y))
			var h:=tile_pixels*(.09 if level<=1 else .13)
			draw_line(p,p-Vector2(0,h),Color("#548f35"),2.2,true)
			draw_circle(p-Vector2(0,h),h*.34,Color("#d3df65"),true,-1,true)

func _rocks(at:Vector2,scale:=1.0)->void:
	for i in 3:
		var p:=at+_iso(Vector2((i-1)*.20,.08*float(i%2)))*scale
		var h:=tile_pixels*(.105+float(i%2)*.06)*scale
		draw_colored_polygon(PackedVector2Array([p+Vector2(-h,0),p+Vector2(-h*.6,-h*.8),p+Vector2(h*.35,-h),p+Vector2(h,0),p+Vector2(0,h*.28)]),Color("#82958d"))
		draw_colored_polygon(PackedVector2Array([p+Vector2(-h,0),p+Vector2(-h*.6,-h*.8),p+Vector2(h*.35,-h),p+Vector2(h*.16,0)]),Color("#b5c3ae"))

func _footprint_at(x:int,y:int,w:int,h:int)->PackedVector2Array:
	return PackedVector2Array([project_cell(Vector2(x-.5,y-.5)),project_cell(Vector2(x+w-.5,y-.5)),project_cell(Vector2(x+w-.5,y+h-.5)),project_cell(Vector2(x-.5,y+h-.5))])

func _catalog_size(kind:String)->Vector2i:
	if world!=null:
		for row:Dictionary in world.catalog():
			if String(row.type)==kind:return Vector2i(int(row.width),int(row.height))
	return Vector2i.ONE

func _building_center(row:Dictionary)->Vector2:
	return Vector2(float(row.x)+(float(row.width)-1.0)*.5,float(row.y)+(float(row.height)-1.0)*.5)

func _building_visual(row:Dictionary,at:Vector2)->void:
	var kind:=String(row.get("type","house"))
	var level:=int(row.get("level",1))
	var complete:=bool(row.get("complete",true))
	var footprint:=_footprint_at(int(row.x),int(row.y),int(row.width),int(row.height))
	var footprint_width:=float(row.width)
	var footprint_height:=float(row.height)
	var broad:=maxf(footprint_width,footprint_height)
	var front:=at+Vector2(0,tile_pixels*.25*(footprint_width+footprint_height-2.0))
	# An occupied apron exactly matches simulation footprint, no clipping
	# or new placeable cell. Large sprites root near its visible front.
	draw_colored_polygon(footprint,Color("#c9ae76"))
	if level>1:
		var edged:=footprint.duplicate()
		edged.append(footprint[0])
		draw_polyline(edged,Color("#f5cf77"),3.5,true)
	if not complete:
		_solid_diamond(at,Color("#c69a64"),Color("#6e5843"),.9)
		_prism(at,.30,.30,.10,Color("#bfa577"))
		for p:Vector2 in [Vector2(-.3,-.3),Vector2(.3,-.3),Vector2(.3,.3),Vector2(-.3,.3)]:
			var q:=at+_iso(p)
			draw_line(q,q-Vector2(0,tile_pixels*.43),Color("#846245"),3.0,true)
		var progress:=clampf(float(row.get("progress",0.0)),0.0,1.0)
		var bar:=Rect2(at+Vector2(-tile_pixels*.25,-tile_pixels*.53),Vector2(tile_pixels*.5,5))
		draw_rect(bar,Color("#314237"))
		draw_rect(Rect2(bar.position,Vector2(bar.size.x*progress,bar.size.y)),Color("#eac267"))
		return
	if level>1:
		_solid_diamond(at+Vector2(0,3),Color("#d9bc83"),Color("#886b45"),1.06)
	match kind:
		"house","home":
			if not _model("house",front,tile_pixels*1.62):_cottage(at,Color("#e2c08a"),Color("#397eae"),1.45)
		"camp","tent":
			if not _model("camp",front,tile_pixels*1.33):
				var tip:=at-Vector2(0,tile_pixels*.56)
				draw_colored_polygon(PackedVector2Array([at+Vector2(-tile_pixels*.38,0),tip,at+Vector2(tile_pixels*.38,0)]),Color("#e1b77c"))
				draw_colored_polygon(PackedVector2Array([at,tip,at+Vector2(tile_pixels*.38,0)]),Color("#b9874e"))
		"farm","field":
			if not _model("farm",front,tile_pixels*.93):_crop(at,level)
			if level>1:
				var edge:=footprint.duplicate()
				edge.append(footprint[0])
				draw_polyline(edge,Color("#e5c36b"),2.5,true)
		"lumber","lumberyard","woodlot","sawmill":
			_tree(at+_iso(Vector2(-.17,-.15)),.38)
			for i in 3:
				var p:=at+_iso(Vector2(.2,float(i)*.15-.12))
				_prism(p,.16,.065,.065,Color("#b78148"))
		"quarry","stoneworks","mine":_rocks(at)
		"road","path":_solid_diamond(at,Color("#d6be89"),Color("#a69667"),.92)
		"well":
			if not _model("well",at,tile_pixels*.85):
				_prism(at,.23,.23,.17,Color("#a5b1a2"))
				draw_ellipse_water(at-Vector2(0,tile_pixels*.20),tile_pixels*.18)
		"hall","townhall","town_hall","keep","headquarters":
			if not _model("hall",at,tile_pixels*1.45):
				_cottage(at,Color("#b9c3ba"),Color("#4876a5"),1.25)
				_prism(at+_iso(Vector2(-.26,-.26)),.13,.13,.85,Color("#a7b4ae"))
		"guard_post":
			# Original timber watch post. The sim owns staffing and raids;
			# this is a visible building only, no fake troops or attack.
			if not _model("guard_post",at,tile_pixels*1.22):
				_prism(at,.24,.24,.62,Color("#9e7546"))
				_prism(at,.34,.34,.68,Color("#ba9463"))
				_cottage(at-Vector2(0,tile_pixels*.64),Color("#d5bc85"),Color("#4e7688"),.55)
			var staffed:=false
			for resident:Dictionary in world.villagers:
				if bool(resident.alive) and int(resident.work_id)==int(row.id) and String(resident.state)=="Guarding":staffed=true;break
			if staffed:
				var tip:=at+Vector2(tile_pixels*.25,-tile_pixels*1.02)
				draw_line(tip,tip+Vector2(0,19),Color("#6a5138"),2.0,true)
				draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(15,5),tip+Vector2(0,10)]),Color("#e6b956"))
		"mill","workshop","market","granary","storehouse","storage","warehouse","bakery":
			if not _model(kind,at,tile_pixels*1.24):
				var roof:Color={"mill":Color("#b77940"),"workshop":Color("#a55846"),"market":Color("#4a9d77"),"granary":Color("#c18b45"),"bakery":Color("#b9704e")}.get(kind,Color("#5d859d"))
				_cottage(at,Color("#dfbc87"),roof,1.20 if broad>1.0 else 1.0)
		_:_cottage(at,Color("#d3b895"),Color("#607e95"))
	if bool(row.get("upgrading",false)):
		var bar:=Rect2(at+Vector2(-tile_pixels*.26,-tile_pixels*.84),Vector2(tile_pixels*.52,6))
		draw_rect(bar,Color("#314237"))
		draw_rect(Rect2(bar.position,Vector2(bar.size.x*clampf(float(row.get("progress",0.0)),0.0,1.0),bar.size.y)),Color("#eac267"))
	if level>1:
		var p:=front+Vector2(tile_pixels*.34,-tile_pixels*.24)
		draw_circle(p,7.2,Color("#755332"),true,-1,true)
		draw_circle(p,5.4,Color("#f6cc66"),true,-1,true)
		draw_string(ThemeDB.fallback_font,p+Vector2(-3,4),str(level),HORIZONTAL_ALIGNMENT_LEFT,-1,10,INK)

func draw_ellipse_water(at:Vector2,r:float)->void:
	var pts:=PackedVector2Array()
	for i in 18:
		var a:=float(i)*TAU/18.0
		pts.append(at+Vector2(cos(a)*r,sin(a)*r*.45))
	draw_colored_polygon(pts,Color("#449cb9"))

func _sync_residents()->void:
	var current:Dictionary={}
	var groups:Dictionary={}
	var rows=world.get("villagers") if world!=null else null
	if not rows is Array:return
	for row in rows:
		if not row is Dictionary or not bool(row.get("alive",true)):continue
		var id:=int(row.id)
		var cell:=Vector2i(int(row.x),int(row.y))
		if not groups.has(cell):groups[cell]=[]
		groups[cell].append(id)
		current[id]=row
	for cell:Vector2i in groups:
		var ids:Array=groups[cell]
		ids.sort()
		var columns:=mini(3,ids.size())
		for i in ids.size():
			var id:=int(ids[i])
			# Screen-space ranks keep two/three people sharing one real
			# BFS cell readable. All offsets remain inside that exact cell.
			var sx:=(float(i%columns)-float(columns-1)*.5)*.24
			var sy:=(float(i/3)*.11)-(.065 if (cell.x+cell.y)%2==0 else 0.0)
			var local:=Vector2(sx+2.0*sy,2.0*sy-sx).clamp(Vector2(-.43,-.43),Vector2(.43,.43))
			var target:=Vector2(cell)+local
			target=target.clamp(Vector2.ZERO,Vector2(grid_size-Vector2i.ONE))
			_people_targets[id]=target
			if not _people_positions.has(id):_people_positions[id]=target
	for id in _people_positions.keys():
		if not current.has(id):
			_people_positions.erase(id)
			_people_targets.erase(id)
	_people_rows=current

func _process(delta:float)->void:
	if not simulation_running or world==null or delta<=0.0:return
	var changed:=false
	for id in _people_positions:
		var p:Vector2=_people_positions[id]
		var target:Vector2=_people_targets[id]
		if p.distance_squared_to(target)>.0001:
			_people_positions[id]=p.move_toward(target,minf(delta,.2)*1.8)
			changed=true
	if changed:queue_redraw()

func _resident(row:Dictionary,at:Vector2)->void:
	var id:=int(row.get("id",0))
	var age:=int(row.get("age",30))
	var h:=tile_pixels*(.43 if age>=18 else .32)*(1.0+float(posmod(id*3,5)-2)*.015)
	var key:="farmer" if String(row.get("job",""))=="farmer" and _models.has("farmer") else "villager"
	if _models.has(key):
		var facing:=1.0 if id%2==0 else -1.0
		var d:Vector2=(_people_targets.get(id,Vector2.ZERO) as Vector2)-(_people_positions.get(id,Vector2.ZERO) as Vector2)
		if absf(d.x-d.y)>.04:facing=signf(d.x-d.y)
		draw_set_transform(at,0.0,Vector2(facing,1.0))
		_model(key,Vector2.ZERO,h)
		draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
		return
	# Native rounded original prototype silhouette, not copied character
	# art. Real identity selects muted colorful cloth; no invented gender.
	var cloth:Color=[Color("#c26e49"),Color("#49999b"),Color("#6d8fc3"),Color("#d0a653")][posmod(id,4)]
	draw_line(at-Vector2(h*.1,h*.06),at+Vector2(h*.1,-h*.06),Color("#5d4637"),3.2,true)
	draw_circle(at-Vector2(0,h*.44),h*.20,cloth,true,-1,true)
	draw_circle(at-Vector2(h*.02,h*.72),h*.19,Color("#eaca9c"),true,-1,true)
	draw_arc(at-Vector2(h*.02,h*.75),h*.20,PI,TAU,10,Color("#674a32"),2.7,true)

func _draw()->void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#b7dfb2"))
	if world==null or size.x<40 or size.y<40:return
	_update_projection()
	_model_counts.clear()
	_building_hits.clear()
	_draw_map()
	var selected:=preview_cell if build_mode and _inside(preview_cell) else selected_cell
	if _inside(selected):
		var okay:=preview_valid if build_mode and preview_type!="" else true
		var color:=Color("#ffe082") if okay else Color("#ed9471")
		var footprint_size:=_catalog_size(preview_type) if build_mode and preview_type!="" else Vector2i.ONE
		for yy in footprint_size.y:
			for xx in footprint_size.x:
				var cell:=selected+Vector2i(xx,yy)
				if not _inside(cell):continue
				var at:=project_cell(Vector2(cell))
				_solid_diamond(at,Color(color.r,color.g,color.b,.40),color,.92)
		var corners:=_footprint_at(selected.x,selected.y,footprint_size.x,footprint_size.y)
		for i in 4:
			draw_line(corners[i],corners[i].lerp(corners[(i+1)%4],.28),Color("#fff5cf"),3,true)
		if build_mode and preview_type!="":
			var at:=project_cell(Vector2(selected)+Vector2(footprint_size-Vector2i.ONE)*.5)
			# Low, transparent footprint preview only; no actual construction.
			var bar:=Rect2(at-Vector2(tile_pixels*.26,tile_pixels*.36),Vector2(tile_pixels*.52,8))
			draw_rect(bar,Color(color.r,color.g,color.b,.60))
	var items:Array[Dictionary]=[]
	var shadows:=_batch()
	# Terrain objects correspond to actual real terrain cells.
	for y in grid_size.y:
		for x in grid_size.x:
			var cell:=Vector2i(x,y)
			var at:=project_cell(Vector2(cell))
			if not _on_screen(at,tile_pixels*1.6):continue
			var terrain:=_terrain(cell)
			if terrain in ["forest","wood","woods"]:
				items.append({"depth":at.y,"at":at,"kind":"tree","variant":_seed_noise(x,y,37)})
				_shadow(shadows,at,Vector2(tile_pixels*.30,tile_pixels*.105))
			elif terrain in ["stone","rock","mountain","quarry"]:
				items.append({"depth":at.y,"at":at,"kind":"rock"})
				_shadow(shadows,at,Vector2(tile_pixels*.27,tile_pixels*.09))
	var buildings=world.get("buildings")
	if buildings is Array:
		for row in buildings:
			if not row is Dictionary:continue
			var at:=project_cell(_building_center(row))
			var breadth:=maxf(float(row.width),float(row.height))
			if not _on_screen(at,tile_pixels*2.1):continue
			items.append({"depth":at.y+tile_pixels*.25*(float(row.width)+float(row.height)-2.0),"at":at,"kind":"building","row":row})
			_shadow(shadows,at,Vector2(tile_pixels*.40,tile_pixels*.13)*breadth)
	for id in _people_positions:
		var at:=project_cell(_people_positions[id])
		if not _on_screen(at,tile_pixels):continue
		items.append({"depth":at.y+.1,"at":at,"kind":"person","row":_people_rows[id]})
		_shadow(shadows,at,Vector2(tile_pixels*.10,tile_pixels*.04))
	_submit(shadows)
	items.sort_custom(func(a,b):return float(a.depth)<float(b.depth))
	for item:Dictionary in items:
		var at:Vector2=item.at
		match String(item.kind):
			"tree":_tree(at,float(item.variant))
			"rock":_rocks(at,.8)
			"building":
				_building_visual(item.row,at)
				var id:=int(item.row.get("id",-1))
				var breadth:=maxf(float(item.row.width),float(item.row.height))
				var front:=at+Vector2(0,tile_pixels*.25*(float(item.row.width)+float(item.row.height)-2.0))
				_building_hits.append({"id":id,"cell":Vector2i(int(item.row.x),int(item.row.y)),"rect":Rect2(front-Vector2(tile_pixels*.43*breadth,tile_pixels*.80*breadth),Vector2(tile_pixels*.86*breadth,tile_pixels*.86*breadth))})
				if id==selected_building_id:
					draw_arc(at,tile_pixels*.34,0,TAU,30,Color("#ffe082"),2.7,true)
			"person":_resident(item.row,at)
	_render_stats.entity_count=items.size()
	_render_stats.shadow_triangles=shadows.indices.size()/3
	_render_stats.model_keys=_model_counts.duplicate()
	# Selected tile location is still visually obvious above geometry.
	if _inside(selected):
		var at:=project_cell(Vector2(selected))
		var label:="(%d, %d)"%[selected.x,selected.y]
		_selected_label(at-Vector2(0,tile_pixels*.37),label)

func _selected_label(at:Vector2,label:String)->void:
	var f:=ThemeDB.fallback_font
	var w:=f.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+14
	var safe:=_safe()
	var rect:=Rect2(at-Vector2(w*.5,20),Vector2(w,22))
	rect.position.x=clampf(rect.position.x,safe.position.x+4,maxf(safe.position.x+4,safe.end.x-w-4))
	rect.position.y=clampf(rect.position.y,safe.position.y+4,maxf(safe.position.y+4,safe.end.y-26))
	if rect.get_center().distance_to(at)>90:return
	for occlusion:Rect2 in _occlusions:
		if rect.intersects(occlusion):return
	draw_rect(rect,Color("#263c39"))
	draw_rect(rect,Color("#dcb86c"),false,1.0)
	draw_string(f,rect.position+Vector2(7,15),label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#fff2ce"))

func _inspect(point:Vector2)->void:
	var cell:=_cell_at(point)
	if not build_mode:
		for i in range(_building_hits.size()-1,-1,-1):
			var hit:Dictionary=_building_hits[i]
			if hit.rect.has_point(point):
				selected_cell=hit.cell
				selected_building_id=int(hit.id)
				building_selected.emit(selected_building_id)
				queue_redraw()
				return
	if not _inside(cell):return
	var building:Dictionary=world.building_at(cell.x,cell.y)
	if not build_mode and not building.is_empty():
		selected_cell=Vector2i(int(building.x),int(building.y))
		selected_building_id=int(building.id)
		building_selected.emit(selected_building_id)
		queue_redraw()
		return
	selected_cell=cell
	selected_building_id=-1
	cell_selected.emit(cell)
	queue_redraw()

func _gui_input(event:InputEvent)->void:
	if event is InputEventScreenTouch:
		_touch_stamp=Time.get_ticks_msec()
		if event.pressed:
			_touch_points[event.index]=event.position
			if _touch_points.size()==1:
				_gesture_start=event.position
				_gesture_drag=false
				_gesture_multi=false
			else:
				_gesture_drag=true
				_gesture_multi=true
		else:
			if not _touch_points.has(event.index):return
			var click:=_touch_points.size()==1 and not _gesture_drag and not _gesture_multi
			_touch_points.erase(event.index)
			if click:_inspect(event.position)
			if _touch_points.is_empty():
				_gesture_drag=false
				_gesture_multi=false
		accept_event()
		return
	if event is InputEventScreenDrag:
		_touch_stamp=Time.get_ticks_msec()
		if not _touch_points.has(event.index):return
		var old:Vector2=_touch_points[event.index]
		_touch_points[event.index]=event.position
		if _touch_points.size()>=2:
			var ids:=_touch_points.keys()
			var other:Vector2=_touch_points[ids[0] if ids[0]!=event.index else ids[1]]
			var distance:=old.distance_to(other)
			if distance>8.0:_zoom_at((old+other)*.5,zoom*event.position.distance_to(other)/distance)
			_drag_map((event.position-old)*.5)
			_gesture_drag=true
		elif _gesture_drag:_drag_map(event.position-old)
		elif event.position.distance_to(_gesture_start)>10:
			_gesture_drag=true
			_drag_map(event.position-_gesture_start)
		accept_event()
		return
	if Time.get_ticks_msec()-_touch_stamp<160:return
	if event is InputEventMagnifyGesture:
		_zoom_at(event.position,zoom*event.factor)
		accept_event()
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom_at(event.position,zoom*(1.13 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.13))
			accept_event()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				_mouse_active=true
				_mouse_dragged=false
				_mouse_start=event.position
				_mouse_previous=event.position
			else:
				if _mouse_active and not _mouse_dragged:_inspect(event.position)
				_mouse_active=false
			accept_event()
	elif event is InputEventMouseMotion and _mouse_active:
		if _mouse_dragged:_drag_map(event.position-_mouse_previous)
		elif event.position.distance_to(_mouse_start)>10:
			_mouse_dragged=true
			_drag_map(event.position-_mouse_start)
		_mouse_previous=event.position
		accept_event()
