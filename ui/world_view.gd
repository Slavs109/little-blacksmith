extends Control
## New map presentation for the Rebuild prototype. Native 2D isometric
## ground and depth-sorted original orthographic renders; never a 3D sim.
## Selection and placement preview are read-only: Main owns paid actions.
signal cell_selected(cell: Vector2i)
signal building_selected(id: int)
signal zoom_changed(value: float)

const MODEL_PATH := "res://assets/lookdev/"
const SCENIC_KEYS := ["tree_oak","tree_pine","tree_birch","terrain_rocks","scrub"]
const IMPROVEMENT_KEYS := ["house_tier2"]
const MODEL_KEYS := ["house","camp","tree","villager","farm","farmer","terrain_pine","well","mill","workshop","market","granary","hall","bakery","guard_post","lumber","quarry","storehouse"]
const GRASS := Color("#849952")
const GRASS_DARK := Color("#516e46")
const GRASS_LIGHT := Color("#a7b975")
const WARM_SOIL := Color("#a98a59")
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
var _scenic_models:Dictionary={}
var _improvement_models:Dictionary={}
var _construction_draw_state:Dictionary={}
var _ground_texture:Texture2D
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
const ANIM_BASE:="res://assets/lookdev/animated/premium_v2/"
const ANIM_SIZE:=128
const ANIM_PIVOT:=Vector2(64,112)
const ANIM_BODY:=94.0
const ANIM_FPS:Dictionary={"idle":3.0,"walk":12.0,"work":8.0,"guard":8.0}
const MINER_ART:="res://assets/lookdev/animated/profession_pilot/"
const MINER_WORK_FPS:=8.0/1.1
const WORK_STATES:Dictionary={"farm":"Farming","lumber":"Gathering","quarry":"Mining","bakery":"Baking","market":"Trading"}
const WORK_OUTPUTS:Dictionary={"farm":"grain","lumber":"wood","quarry":"stone","bakery":"food","market":"coins"}
const PRODUCTION_CUE_SECONDS:=1.10
const PRODUCTION_CUE_LIMIT:=6
var _resident_atlases:Dictionary={}
var _role_atlases:Dictionary={}
var _miner_atlases:Dictionary={}
var _task_draw_state:Dictionary={}
var _production_baseline:Dictionary={}
var _production_cues:Array[Dictionary]=[]
var _production_render_count:=0
const RAID_ART:="res://assets/lookdev/raid/"
var _raid_textures:Dictionary={}
var _raider_positions:Dictionary={}
var _raider_targets:Dictionary={}
var _raider_rows:Dictionary={}
var _raider_frames:Dictionary={}
var _raider_phases:Dictionary={}
var _raider_visual_state:Dictionary={}
var _raider_death_age:Dictionary={}
var _guard_attack_poses:Dictionary={}
var _seen_raid_hits:Dictionary={}
var _raid_visual_day:=-1
var _raid_loading_snapshot:=true
var _anim_phase:Dictionary={}
var _anim_frame:Dictionary={}
var _anim_state:Dictionary={}
var _anim_direction:Dictionary={}
var simulation_rate:float=1.0
var _effects:Array[Dictionary]=[]
var _visual_time:float=0.0
var _draw_budget:float=0.0
var _people_positions:Dictionary={}
var _people_targets:Dictionary={}
var _people_rows:Dictionary={}
var _terrain_cache:Dictionary={}
var _terrain_seed:=7
var _path_cache_key:=""
var _path_segments:Array[Vector2]=[]
var _path_nodes:Array[Vector2]=[]
var _scenic_trees:Array[Dictionary]=[]
var _render_stats:Dictionary={}

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	clip_contents=true
	texture_repeat=CanvasItem.TEXTURE_REPEAT_MIRROR
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists("res://assets/terrain/grass_albedo.png"):_ground_texture=load("res://assets/terrain/grass_albedo.png")
	for key:String in MODEL_KEYS:
		var path:=MODEL_PATH+key+".png"
		if not ResourceLoader.exists(path):continue
		var texture:=load(path) as Texture2D
		if texture!=null and mini(texture.get_width(),texture.get_height())>=48 and maxi(texture.get_width(),texture.get_height())<=1024:
			_models[key]=texture
	for key:String in SCENIC_KEYS:
		var path:=MODEL_PATH+key+".png"
		if ResourceLoader.exists(path):
			var texture:=load(path) as Texture2D
			if texture!=null and mini(texture.get_width(),texture.get_height())>=48 and maxi(texture.get_width(),texture.get_height())<=1024:
				_scenic_models[key]=texture
	for key:String in IMPROVEMENT_KEYS:
		var path:=MODEL_PATH+key+".png"
		if ResourceLoader.exists(path):
			var texture:=load(path) as Texture2D
			if texture!=null and mini(texture.get_width(),texture.get_height())>=48 and maxi(texture.get_width(),texture.get_height())<=1024:
				_improvement_models[key]=texture
	for state:String in ANIM_FPS:
		var path:=ANIM_BASE+"resident_"+state+".png"
		if ResourceLoader.exists(path):
			var texture:=load(path) as Texture2D
			if texture!=null and texture.get_size()==Vector2(1024,512):_resident_atlases[state]=texture
	for role in ["farmer","builder","guard"]:
		var atlases:Dictionary={}
		for state in ["idle","walk","work"]:
			var path:=ANIM_BASE+String(role)+"_"+String(state)+".png"
			if ResourceLoader.exists(path):
				var tex:=load(path) as Texture2D
				if tex!=null and tex.get_size()==Vector2(1024,512):atlases[state]=tex
		if atlases.size()==3:_role_atlases[role]=atlases
	for state in ["idle","walk","work"]:
		var path:=MINER_ART+"miner_"+String(state)+".png"
		if ResourceLoader.exists(path):
			var tex:=load(path) as Texture2D
			if tex!=null and tex.get_size()==Vector2(1024,512):_miner_atlases[state]=tex
	if _miner_atlases.size()!=3:_miner_atlases.clear()
	for key in ["guard_idle","guard_walk","guard_ready","guard_attack","raider_idle","raider_walk","raider_attack","raider_hurt","raider_death"]:
		var path:=RAID_ART+String(key)+".png"
		if ResourceLoader.exists(path):
			var tex:=load(path) as Texture2D
			if tex!=null and tex.get_size()==Vector2(1024,512):_raid_textures[key]=tex
	if _raid_textures.has("guard_idle") and _raid_textures.has("guard_walk") and _raid_textures.has("guard_ready"):
		_role_atlases["guard"]={"idle":_raid_textures.guard_idle,"walk":_raid_textures.guard_walk,"work":_raid_textures.guard_ready}
	resized.connect(_resize_view)

func _resize_view()->void:
	_update_projection()
	queue_redraw()

func set_world(value)->void:
	world=value
	_people_positions.clear()
	_people_targets.clear()
	_people_rows.clear()
	_anim_phase.clear();_anim_frame.clear();_anim_state.clear();_anim_direction.clear();_effects.clear()
	_production_baseline.clear();_production_cues.clear();_task_draw_state.clear()
	_clear_raider_visuals();_raid_loading_snapshot=true
	_terrain_cache.clear()
	_path_cache_key=""
	_path_segments.clear()
	_path_nodes.clear()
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
	_sync_production_feedback()
	_sync_residents()
	_sync_raiders()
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
	zoom=1.04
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

## Shared corner pigments are sampled in world space; no visible repeating
## diamond color seams. Beyond the legal map is a decorative landscape only.
func _scenic_terrain(cell:Vector2i)->String:
	var edge:=Vector2i(clampi(cell.x,0,grid_size.x-1),clampi(cell.y,0,grid_size.y-1))
	if _inside(cell):return _terrain(cell)
	var distance:=Vector2(cell-edge).length()
	var terrain:=_terrain(edge)
	if terrain=="water" and distance<5.0:return "water"
	return "grass"

func _tile_pigment(cell:Vector2i,corner:Vector2)->Color:
	var k:=Vector4i(cell.x,cell.y,roundi(corner.x*2),roundi(corner.y*2))
	if _terrain_cache.has(k):return _terrain_cache[k]
	var terrain:=_scenic_terrain(cell)
	var world_pos:=Vector2(cell)+corner
	var broad:=_smooth_noise(world_pos,6.2,3)
	var mid:=_smooth_noise(world_pos,2.8,19)
	var fine:=_smooth_noise(world_pos,.83,9)
	var grass:=GRASS.lerp(GRASS_DARK,smoothstep(.38,.85,broad)*.72)
	grass=grass.lerp(GRASS_LIGHT,smoothstep(.62,.12,broad)*.58)
	grass=grass.lerp(Color("#9b8352"),smoothstep(.60,.95,mid)*.29)
	grass=grass.lerp(Color("#364d3b"),smoothstep(.14,.65,fine)*.11)
	# Each shared corner has equal contribution from its adjacent ground
	# cells; wooded/rocky earth blends gradually instead of checkerboarding.
	var result:=grass
	if terrain not in ["water","pond","river"]:
		var forest_weight:=0.0
		var rock_weight:=0.0
		for oy in [-.5,.5]:
			for ox in [-.5,.5]:
				var t:=_scenic_terrain(Vector2i((world_pos+Vector2(ox,oy)).round()))
				if t=="forest":forest_weight+=.25
				elif t=="rock":rock_weight+=.25
		result=result.lerp(Color("#3a5740"),forest_weight*.45)
		result=result.lerp(Color("#8d8d71"),rock_weight*.35)
	match terrain:
		"water","pond","river":
			result=Color("#3d7775").lerp(Color("#28545f"),broad*.75)
			result=result.lerp(Color("#62a09a"),fine*.20)
		"sand","dirt","road","path":result=WARM_SOIL.lerp(Color("#c6a675"),fine*.45)
	if not _inside(cell):
		var edge:=Vector2i(clampi(cell.x,0,grid_size.x-1),clampi(cell.y,0,grid_size.y-1))
		var dist:=Vector2(cell-edge).length()
		var haze:=Color("#506952") if terrain!="water" else Color("#365e62")
		result=result.lerp(haze,clampf(.10+dist*.025,0.0,.52))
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

func _surface_cell(batch:Dictionary,cell:Vector2i,terrain:String,outer:bool)->void:
	if _ground_texture==null or terrain=="water":return
	var start:int=batch.points.size()
	# World UV is stable through pan and zoom, and mirrored at seams.
	for corner in [Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(.5,.5),Vector2(-.5,.5)]:
		var p:Vector2=Vector2(cell)+Vector2(corner)
		batch.points.append(project_cell(p))
		batch.uv.append(p/3.6)
		var tone:=_smooth_noise(p,5.7,17)
		var modulate:=Color(.92,.98,.97,.72).lerp(Color(.77,.85,.68,.67),tone)
		if terrain=="rock":modulate=Color(.94,.95,.84,.46)
		if terrain=="forest":modulate=Color(.76,.89,.74,.60)
		if outer:modulate.a*=.60
		batch.colors.append(modulate)
	for index in [0,1,2,0,2,3]:batch.indices.append(start+index)

func _submit_surface(batch:Dictionary)->void:
	if _ground_texture!=null and not batch.indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),batch.indices,batch.points,batch.colors,batch.uv,PackedInt32Array(),PackedFloat32Array(),_ground_texture.get_rid())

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
		_poly(batch,points,Color(.13,.17,.10,.20 if layer==0 else .29))

## Irregular shore ribbons are confined to actual water (or decorative
## continuation of that water outside the legal map). No gameplay cells move.
func _shore_bank(batch:Dictionary,cell:Vector2i)->void:
	for dir:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var neighbor:=cell+dir
		if _scenic_terrain(neighbor)=="water":continue
		var center:=Vector2(cell)
		var normal:=Vector2(dir)
		var tangent:=Vector2(-dir.y,dir.x)
		for i in 4:
			var a:=center+normal*.5+tangent*(-.5+float(i)*.25)
			var b:=center+normal*.5+tangent*(-.5+float(i+1)*.25)
			var wa:=.07+.14*_smooth_noise(a,1.5,27)
			var wb:=.07+.14*_smooth_noise(b,1.5,27)
			var c:=b-normal*wb
			var d:=a-normal*wa
			_poly(batch,PackedVector2Array([project_cell(a),project_cell(b),project_cell(c),project_cell(d)]),Color("#b2a479"))
			var e:=c-normal*.07
			var f:=d-normal*.07
			_poly(batch,PackedVector2Array([project_cell(d),project_cell(c),project_cell(e),project_cell(f)]),Color("#73a99a"))
			if i%2==0:
				var aa:=d-normal*.08
				var bb:=aa+(e-f)*.5
				_poly(batch,PackedVector2Array([project_cell(aa),project_cell(bb),project_cell(bb-normal*.015),project_cell(aa-normal*.015)]),Color(.75,.85,.73,.70))

func _oval(batch:Dictionary,at:Vector2,radii:Vector2,color:Color,points_count:=8)->void:
	var pts:=PackedVector2Array()
	for i in points_count:
		var theta:=float(i)*TAU/float(points_count)
		pts.append(at+Vector2(cos(theta),sin(theta))*radii)
	_poly(batch,pts,color)

func _grass_detail(batch:Dictionary,cell:Vector2i,at:Vector2,terrain:String)->void:
	var hash:=_seed_noise(cell.x,cell.y,21)
	if terrain=="water":
		for n in 2:
			var sample:=_seed_noise(cell.x,cell.y,72+n)
			var q:=at+_iso(Vector2((_seed_noise(cell.x,cell.y,66+n)-.5)*.62,(sample-.5)*.70))
			var reach:=tile_pixels*(.04+sample*.1)
			if not reduced_motion:q.x+=sin(_visual_time*.8+sample*TAU)*tile_pixels*.025
			_poly(batch,PackedVector2Array([q-Vector2(reach,0),q+Vector2(0,-tile_pixels*.008),q+Vector2(reach,0),q+Vector2(reach*.15,tile_pixels*.007)]),Color(.69,.84,.76,.12+sample*.21))
		return
	var q:=at+_iso(Vector2((_seed_noise(cell.x,cell.y,22)-.5)*.58,(_seed_noise(cell.x,cell.y,23)-.5)*.58))
	if terrain=="rock":
		var radius:=tile_pixels*(.075+hash*.10)
		_oval(batch,q,Vector2(radius,radius*.36),Color(.48,.50,.37,.15),7)
		return
	# Small clusters of broad-leaf meadow shapes and gold-green blades.
	# All decoration is projected consistently, and not tappable.
	var clump_count:=2 if hash<.65 else 1
	for j in clump_count:
		var f:=_seed_noise(cell.x,cell.y,45+j)
		var pos:=q+_iso(Vector2((f-.5)*.49,(_seed_noise(cell.x,cell.y,55+j)-.5)*.44))
		var h:=tile_pixels*(.04+f*.05)
		var ink:=Color("#455c36").lerp(Color("#78884d"),f*.75)
		for i in 3:
			var base:=pos+Vector2((i-1)*h*.34,0)
			_poly(batch,PackedVector2Array([base-Vector2(h*.12,0),base+Vector2((i-1)*h*.36,-h*(.55+f*.45)),base+Vector2(h*.14,0)]),ink)
		if hash<.13:
			var blossom:=pos+Vector2(h*.22,-h*.72)
			_oval(batch,blossom,Vector2(h*.20,h*.15),Color("#c1ad78"),5)
	if hash>.81:
		_oval(batch,q,Vector2(tile_pixels*.045,tile_pixels*.018),Color(.75,.68,.44,.31),6)

func _path_sites()->void:
	# Authoritative building positions are the only input; WorldSim is
	# never modified. A cached grass-only walking network joins real
	# approach cells, not occupied or water tiles.
	var key:=""
	for b:Dictionary in world.buildings:key+="%d:%d:%d:%d:%d;"%[b.id,b.x,b.y,b.width,b.height]
	if key==_path_cache_key:return
	_path_cache_key=key
	_path_segments.clear()
	_path_nodes.clear()
	if world.buildings.is_empty():return
	var camp:Dictionary=world.buildings[0]
	var root_cells:Array[Vector2i]=world._approach(camp)
	if root_cells.is_empty():return
	var root:Vector2i=root_cells[0]
	for candidate:Vector2i in root_cells:
		if _terrain(candidate)=="grass":
			root=candidate
			break
	var parent:Dictionary={root:root}
	var queue:Array[Vector2i]=[root]
	var head:=0
	while head<queue.size():
		var cell:Vector2i=queue[head]
		head+=1
		for d:Vector2i in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
			var n:=cell+d
			if parent.has(n) or not _inside(n) or _terrain(n)!="grass" or not world.building_at(n.x,n.y).is_empty():continue
			parent[n]=cell
			queue.append(n)
	var covered:Dictionary={}
	for b:Dictionary in world.buildings:
		var exits:Array[Vector2i]=world._approach(b)
		var best:=Vector2i(-1,-1)
		var best_cost:=100000
		for c:Vector2i in exits:
			if not parent.has(c):continue
			var cursor:=c
			var cost:=0
			while cursor!=root and cost<best_cost:
				cursor=parent[cursor]
				cost+=1
			if cost<best_cost:
				best=c
				best_cost=cost
		if best.x<0:continue
		_path_segments.append(_building_center(b))
		_path_segments.append(Vector2(best))
		var cursor:=best
		while cursor!=root and not covered.has(cursor):
			covered[cursor]=true
			var next:Vector2i=parent[cursor]
			_path_segments.append(Vector2(cursor))
			_path_segments.append(Vector2(next))
			_path_nodes.append(Vector2(cursor))
			cursor=next
	if not _path_segments.is_empty():_path_nodes.append(Vector2(root))

func _paths(batch:Dictionary)->void:
	_path_sites()
	# Soft worn paths, not uniform ruler-edged street strips. All curves stay
	# inside the original walkable corridor and remain purely decorative.
	for layer in 2:
		var color:=Color(.52,.43,.27,.23) if layer==0 else Color(.72,.59,.36,.44)
		var width:=.205 if layer==0 else .115
		for i in range(0,_path_segments.size(),2):
			var a:Vector2=_path_segments[i]
			var b:Vector2=_path_segments[i+1]
			if a.distance_squared_to(b)<.001:continue
			var d:Vector2=(b-a).normalized().orthogonal()
			var curve:=(_smooth_noise((a+b)*.5,1.45,82)-.5)*.14
			for j in range(4):
				var t0:=float(j)*.25
				var t1:=float(j+1)*.25
				var p:=a.lerp(b,t0)+d*sin(t0*PI)*curve
				var q:=a.lerp(b,t1)+d*sin(t1*PI)*curve
				var aw:=width*(.73+_smooth_noise(p,1.3,82)*.46)
				var bw:=width*(.73+_smooth_noise(q,1.3,82)*.46)
				_poly(batch,PackedVector2Array([project_cell(p+d*aw),project_cell(q+d*bw),project_cell(q-d*bw),project_cell(p-d*aw)]),color)
		for n:Vector2 in _path_nodes:
			_oval(batch,project_cell(n),Vector2(tile_pixels*width*.68,tile_pixels*width*.31),color,10)

func _draw_map()->void:
	var ground:=_batch()
	var landscape:=_batch()
	var surface:Dictionary=_batch()
	surface.uv=PackedVector2Array()
	var nature:=_batch()
	var banks:=_batch()
	var scenic_banks:=_batch()
	var details:=_batch()
	var trails:=_batch()
	var grid_lines:=PackedVector2Array()
	var visible:=0
	# Paint continuous surrounding countryside from the current camera's
	# inverted extents. It never enters terrain, hit, save, or build stats.
	var top_left:=screen_to_world(Vector2(-tile_pixels,-tile_pixels))
	var top_right:=screen_to_world(Vector2(size.x+tile_pixels,-tile_pixels))
	var bottom_left:=screen_to_world(Vector2(-tile_pixels,size.y+tile_pixels))
	var bottom_right:=screen_to_world(size+Vector2.ONE*tile_pixels)
	var low:=top_left.min(top_right).min(bottom_left).min(bottom_right).floor()
	var high:=top_left.max(top_right).max(bottom_left).max(bottom_right).ceil()
	var scenic_count:=0
	_scenic_trees.clear()
	for y in range(maxi(-60,int(low.y)),mini(grid_size.y+60,int(high.y)+1)):
		for x in range(maxi(-60,int(low.x)),mini(grid_size.x+60,int(high.x)+1)):
			var cell:=Vector2i(x,y)
			if _inside(cell):continue
			var at:=project_cell(Vector2(cell))
			if not _on_screen(at,tile_pixels):continue
			var terrain:=_scenic_terrain(cell)
			var start:int=landscape.points.size()
			for offset:Vector2 in [Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(.5,.5),Vector2(-.5,.5)]:
				landscape.points.append(project_cell(Vector2(cell)+offset))
				landscape.colors.append(_tile_pigment(cell,offset))
			for index in [0,1,2,0,2,3]:landscape.indices.append(start+index)
			_surface_cell(surface,cell,terrain,true)
			if terrain=="water":_shore_bank(scenic_banks,cell)
			if _seed_noise(x,y,47)<.40:_grass_detail(details,cell,at,terrain)
			# Decorative distant woodland beyond the legal boundary. The
			# subdued paint differentiates noninteractive surroundings.
			var nearest:=Vector2i(clampi(x,0,grid_size.x-1),clampi(y,0,grid_size.y-1))
			var dist:=Vector2(cell-nearest).length()
			if terrain=="grass" and dist>1.6:
				var canopy_noise:=_smooth_noise(Vector2(cell),5.0,87)
				var h:=_seed_noise(x,y,88)
				if canopy_noise>.57 and h<(.15 if zoom>=.75 else .07):
					var shift:=_iso(Vector2(_seed_noise(x,y,89)-.5,_seed_noise(x,y,91)-.5)*.5)
					_scenic_trees.append({"at":at+shift,"depth":at.y+shift.y,"kind":"scenic_tree","variant":h/.15})
			scenic_count+=1
	if _scenic_trees.size()>96:
		_scenic_trees.sort_custom(func(a,b):return (a.at as Vector2).distance_squared_to(size*.5)<(b.at as Vector2).distance_squared_to(size*.5))
		_scenic_trees.resize(96)
	_submit(landscape)
	_submit(scenic_banks)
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
			_surface_cell(surface,cell,terrain,false)
			if build_mode:
				var pts:=_diamond(at)
				grid_lines.append(pts[0]);grid_lines.append(pts[1])
				grid_lines.append(pts[1]);grid_lines.append(pts[2])
				if x==0 or y==grid_size.y-1:
					grid_lines.append(pts[2]);grid_lines.append(pts[3])
				if y==0 or x==grid_size.x-1:
					grid_lines.append(pts[3]);grid_lines.append(pts[0])
			if terrain=="water":_shore_bank(banks,cell)
			_grass_detail(details,cell,at,terrain)
			# Rock areas fade into the meadow rather than visible square tiles.
			if terrain=="rock":
				var q:=at+_iso(Vector2(_seed_noise(x,y,63)-.5,_seed_noise(x,y,64)-.5)*.20)
				_oval(nature,q,Vector2(tile_pixels*.25,tile_pixels*.11),Color(.36,.40,.27,.12),6)
	_submit(ground)
	_submit_surface(surface)
	_submit(banks)
	_submit(nature)
	_submit(details)
	_paths(trails)
	_submit(trails)
	if build_mode and not grid_lines.is_empty():
		draw_multiline(grid_lines,Color(.12,.21,.13,.32),1.0,true)
		var boundary:=PackedVector2Array([project_cell(Vector2(-.5,-.5)),project_cell(Vector2(grid_size.x-.5,-.5)),project_cell(Vector2(grid_size.x-.5,grid_size.y-.5)),project_cell(Vector2(-.5,grid_size.y-.5)),project_cell(Vector2(-.5,-.5))])
		draw_polyline(boundary,Color(.86,.76,.54,.68),2.2,true)
	_render_stats={"visible_tiles":visible,"ground_triangles":ground.indices.size()/3,"detail_triangles":nature.indices.size()/3+banks.indices.size()/3,"scenic_tiles":scenic_count,"scenic_triangles":landscape.indices.size()/3+scenic_banks.indices.size()/3,"brush_triangles":details.indices.size()/3,"trail_triangles":trails.indices.size()/3}

func _model(key:String,at:Vector2,height:float,modulate:=Color.WHITE)->bool:
	var texture:Texture2D=_improvement_models.get(key,_scenic_models.get(key,_models.get(key)))
	if texture==null:return false
	var width:=height*float(texture.get_width())/maxf(1.0,float(texture.get_height()))
	draw_texture_rect(texture,Rect2(at-Vector2(width*.5,height*(1.0-2.0/float(texture.get_height()))),Vector2(width,height)),false,modulate)
	_model_counts[key]=int(_model_counts.get(key,0))+1
	if key in ["tree_oak","tree_pine","tree_birch"]:
		_model_counts["tree"]=int(_model_counts.get("tree",0))+1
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

func _tree(at:Vector2,variant:float,opacity:=1.0,scenic:=false)->void:
	var height:=tile_pixels*(.91+variant*.41)*(.86 if scenic else 1.0)
	var key:="terrain_pine" if variant>.62 and _models.has("terrain_pine") else "tree"
	if variant>.67 and _scenic_models.has("tree_pine"):key="tree_pine"
	elif variant<.27 and _scenic_models.has("tree_birch"):key="tree_birch"
	elif _scenic_models.has("tree_oak"):key="tree_oak"
	if _models.has(key) or _scenic_models.has(key):
		var foliage:=Color(.77,.84,.73,opacity).lerp(Color(.98,.91,.72,opacity),variant)
		if scenic:foliage=foliage.lerp(Color(.60,.70,.64,.84),.78)
		draw_set_transform(at,0.0,Vector2(-1 if variant<.28 else 1,1))
		_model(key,Vector2.ZERO,height,foliage)
		draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
		return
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

func _rocks(at:Vector2,scale:=1.0,variant:=.5)->void:
	if _scenic_models.has("terrain_rocks"):
		var tint:=Color(.86,.88,.81).lerp(Color(1.0,.98,.91),variant)
		draw_set_transform(at,0.0,Vector2(-1 if variant<.5 else 1,1))
		_model("terrain_rocks",Vector2.ZERO,tile_pixels*(.28+variant*.17)*scale,tint)
		draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
		return
	var n:=2+int(variant*3.0)
	for i in n:
		var offset:=Vector2(sin(float(i)*2.4+variant*4.0),cos(float(i)*2.4+variant*4.0))*.22
		var p:=at+_iso(offset)*scale
		var h:=tile_pixels*(.09+float(posmod(i*3+int(variant*7.0),5))*.026)*scale
		var gray:=Color("#706e5c").lerp(Color("#a6a28b"),variant*.48)
		var left:=p+Vector2(-h*.88,0)
		var upper_left:=p+Vector2(-h*.60,-h*.68)
		var tip:=p+Vector2(h*.11,-h*(.82+variant*.34))
		var upper_right:=p+Vector2(h*.65,-h*.62)
		var right:=p+Vector2(h*.88,-h*.04)
		var bottom:=p+Vector2(h*.11,h*.29)
		draw_colored_polygon(PackedVector2Array([left,upper_left,tip,upper_right,right,bottom]),gray.darkened(.17))
		draw_colored_polygon(PackedVector2Array([left,upper_left,tip,bottom]),gray.lightened(.17))
		draw_colored_polygon(PackedVector2Array([tip,upper_right,right,bottom]),gray.darkened(.06))
		if i%2==0:
			draw_colored_polygon(PackedVector2Array([left,left.lerp(bottom,.6),tip.lerp(bottom,.77)]),Color("#667046"))

func _footprint_at(x:int,y:int,w:int,h:int)->PackedVector2Array:
	return PackedVector2Array([project_cell(Vector2(x-.5,y-.5)),project_cell(Vector2(x+w-.5,y-.5)),project_cell(Vector2(x+w-.5,y+h-.5)),project_cell(Vector2(x-.5,y+h-.5))])

func _catalog_size(kind:String)->Vector2i:
	if world!=null:
		for row:Dictionary in world.catalog():
			if String(row.type)==kind:return Vector2i(int(row.width),int(row.height))
	return Vector2i.ONE

func _building_center(row:Dictionary)->Vector2:
	return Vector2(float(row.x)+(float(row.width)-1.0)*.5,float(row.y)+(float(row.height)-1.0)*.5)

## Stage visuals use only the real saved progress. They are not additional
## simulation timers and never change building position, price or footprint.
func _construction_stage(progress:float)->int:
	if progress<.34:return 0
	if progress<.68:return 1
	return 2

func _construction_working(row:Dictionary)->bool:
	if not simulation_running or world==null:return false
	for resident:Dictionary in world.villagers:
		if bool(resident.alive) and int(resident.work_id)==int(row.id) and String(resident.state)=="Building":return true
	return false

func _timber(a:Vector2,b:Vector2,width:float)->void:
	# Three value bands imply aged wood thickness instead of black wire poles.
	draw_line(a,b,Color("#50402c"),width+1.4,true)
	draw_line(a,b,Color("#98734b"),maxf(1.8,width-.5),true)
	draw_line(a-Vector2(.5,.7),b-Vector2(.5,.7),Color("#c6a071"),maxf(1.0,width*.26),true)

func _scaffold(at:Vector2,row:Dictionary,stage:int,upgrading:bool)->void:
	var halfx:=float(row.width)*.40
	var halfy:=float(row.height)*.40
	var post_height:=tile_pixels*(.52 if stage==1 else .88)
	if upgrading:post_height=tile_pixels*1.02
	var base:Array[Vector2]=[]
	var top:Array[Vector2]=[]
	var beam:=maxf(2.5,tile_pixels*.040)
	for p:Vector2 in [Vector2(-halfx,-halfy),Vector2(halfx,-halfy),Vector2(halfx,halfy),Vector2(-halfx,halfy)]:
		var point:=at+_iso(p)
		base.append(point)
		top.append(point-Vector2(0,post_height))
	for i in 4:
		_prism(base[i],.074,.074,.035,Color("#807967"))
		_timber(base[i],top[i],beam)
	for side in [0,1,2,3]:
		var j:int=(side+1)%4
		_timber(top[side],top[j],beam)
		if stage>=2 or upgrading:
			_timber(base[side].lerp(top[side],.58),base[j].lerp(top[j],.58),beam*.74)
		if side==1 or side==2:
			var high:=top[j].lerp(base[j],.07)
			_timber(base[side].lerp(top[side],.08),high,beam*.69)
			# Small join pegs highlight structural joints.
			draw_circle(top[side],beam*.24,Color("#d1b17d"),true,-1,true)
	if stage>=2 or upgrading:
		# Ladder and plank staging runs up the visible face.
		var foot:=base[2].lerp(base[3],.26)+Vector2(0,tile_pixels*.07)
		var climb:=Vector2(-tile_pixels*.055,-post_height*.95)
		var spread:=Vector2(tile_pixels*.11,-tile_pixels*.035)
		_timber(foot,foot+climb,beam*.68)
		_timber(foot+spread,foot+spread+climb,beam*.68)
		for i in range(1,5):
			var p:=foot+climb*float(i)*.18
			_timber(p,p+spread,beam*.52)

func _site_block(batch:Dictionary,at:Vector2,sx:float,sy:float,height:float,color:Color)->void:
	var a:=at+_iso(Vector2(-sx,-sy))
	var b:=at+_iso(Vector2(sx,-sy))
	var c:=at+_iso(Vector2(sx,sy))
	var d:=at+_iso(Vector2(-sx,sy))
	var raised:=Vector2(0,-height*tile_pixels)
	_poly(batch,PackedVector2Array([b,c,c+raised,b+raised]),color.darkened(.22))
	_poly(batch,PackedVector2Array([c,d,d+raised,c+raised]),color.darkened(.06))
	_poly(batch,PackedVector2Array([a+raised,b+raised,c+raised,d+raised]),color.lightened(.12))

func _site_foundation(at:Vector2,row:Dictionary,stage:int)->void:
	var sx:=float(row.width)*.36
	var sy:=float(row.height)*.36
	var p:=PackedVector2Array([at+_iso(Vector2(-sx,-sy)),at+_iso(Vector2(sx,-sy)),at+_iso(Vector2(sx,sy)),at+_iso(Vector2(-sx,sy))])
	draw_colored_polygon(p,Color(.44,.33,.20,.78))
	# Distinct farm furrows and real building footprints, never dark fake
	# neighboring tiles. Farm stages progress from ploughed earth to rows.
	if String(row.type)=="farm":
		var rows:=3+stage*2
		for i in rows:
			var x:=lerpf(-sx+.06,sx-.06,float(i)/float(rows-1))
			var a:=at+_iso(Vector2(x,-sy+.05))
			var b:=at+_iso(Vector2(x,sy-.05))
			draw_line(a,b,Color("#56402a"),maxf(3.0,tile_pixels*.085),true)
			draw_line(a-Vector2(0,1),b-Vector2(0,1),Color("#b19a62"),maxf(1.4,tile_pixels*.03),true)
			if stage>=1:
				for j in range(2+stage):
					var q:=a.lerp(b,float(j+1)/float(4+stage))
					draw_line(q,q-Vector2(tile_pixels*.018,tile_pixels*.055),Color("#8b9a52"),maxf(1.0,tile_pixels*.022),true)
					draw_line(q,q+Vector2(tile_pixels*.030,-tile_pixels*.043),Color("#a5a95c"),1.4,true)
		return
	# Real masonry block row varying size and illumination. Blocks stay
	# within the inset site footprint even on a 1×1 building.
	var masonry:=_batch()
	var corners:Array[Vector2]=[Vector2(-sx,-sy),Vector2(sx,-sy),Vector2(sx,sy),Vector2(-sx,sy)]
	for i in 4:
		var j:=(i+1)%4
		var blocks:=maxi(2,roundi(corners[i].distance_to(corners[j])/.22))
		for n in blocks:
			var offset:=corners[i].lerp(corners[j],(float(n)+.5)/float(blocks))
			var shade:=Color("#949080").lerp(Color("#665f50"),_seed_noise(int(row.id)+i,n,29)*.50)
			var d:=.09 if float(row.width)>1.0 else .073
			_site_block(masonry,at+_iso(offset),d,d,.055+float(stage)*.013,shade)
	# Supply stack on a corner is present while the worksite exists, not
	# a resource object or a new tracked economy inventory.
	var stock:=at+_iso(Vector2(-sx*.56,sy*.42))
	for layer in 2:
		for i in 3:
			_site_block(masonry,stock+_iso(Vector2(float(i-1)*.085,0.0))-Vector2(0,float(layer)*tile_pixels*.045),.035,.12,.030,Color("#9a7448").lightened(float(i)*.06))
	_submit(masonry)

func _partial_model(key:String,front:Vector2,height:float,visible_fraction:float)->bool:
	var tex:Texture2D=_improvement_models.get(key,_models.get(key))
	if tex==null:return false
	var source_size:=Vector2(tex.get_size())
	var source_h:=source_size.y*clampf(visible_fraction,.24,.84)
	var width:=height*source_size.x/source_size.y
	var drawn_h:=height*source_h/source_size.y
	var bottom:=front+Vector2(0,height*2.0/source_size.y)
	draw_texture_rect_region(tex,Rect2(bottom-Vector2(width*.5,drawn_h),Vector2(width,drawn_h)),Rect2(Vector2(0,source_size.y-source_h),Vector2(source_size.x,source_h)),Color(.94,.91,.83,1.0))
	_model_counts["construction_partial_"+key]=int(_model_counts.get("construction_partial_"+key,0))+1
	return true

func _construction_effects(at:Vector2,row:Dictionary,working:bool)->int:
	if not working or reduced_motion:return 0
	# Bounded slow dust, each particle tied to an active real builder.
	# No timers accumulate offscreen; paused/reduced-motion has zero dust.
	var count:=3
	for i in count:
		var phase:=fmod(_visual_time*.9+float(i)*.31+float(int(row.id)%7)*.19,1.0)
		var side:=float(i-1)*tile_pixels*.16
		var p:=at+Vector2(side+phase*tile_pixels*.075,-tile_pixels*(.09+phase*.22))
		var radius:=tile_pixels*(.020+phase*.035)
		draw_circle(p,maxf(1.0,radius),Color(.74,.65,.48,.17*sin(phase*PI)),true,-1,true)
	return count

func _site_progress(at:Vector2,row:Dictionary,stage:int,upgrading:bool,working:bool)->void:
	var progress:=clampf(float(row.get("progress",0.0)),0.0,1.0)
	var bar_height:=.48 if stage==0 else (.88 if stage==1 else 1.19)
	if upgrading:bar_height=1.29
	if String(row.type)=="farm":bar_height=.49
	var bar_w:=maxf(42.0,tile_pixels*.62)
	var bar:=Rect2(at+Vector2(-bar_w*.5,-tile_pixels*bar_height),Vector2(bar_w,7.0))
	draw_rect(bar.grow(1.0),Color("#b8a575"),false,1.0)
	draw_rect(bar,Color("#29382e"))
	draw_rect(Rect2(bar.position,Vector2(bar.size.x*progress,bar.size.y)),Color("#e2bc71") if working else Color("#a28e66"))
	# Subtle stage ticks, always present even with reduced motion.
	for fraction in [.34,.68]:
		var x:float=bar.position.x+bar.size.x*float(fraction)
		draw_line(Vector2(x,bar.position.y),Vector2(x,bar.end.y),Color(.15,.18,.14,.6),1.0,true)

func _render_construction(row:Dictionary,at:Vector2,front:Vector2,upgrading:bool)->void:
	var progress:=clampf(float(row.get("progress",0.0)),0.0,1.0)
	var stage:=_construction_stage(progress)
	var working:=_construction_working(row)
	var kind:=String(row.type)
	if not upgrading:
		_site_foundation(at,row,stage)
		if kind!="farm":
			if stage>=2:
				var visual_height:=tile_pixels*(1.62 if kind=="house" else 1.22)
				_partial_model(kind,front if kind=="house" else at,visual_height,.50+progress*.26)
			if stage>=1:_scaffold(at,row,stage,false)
	elif kind=="farm":
		# Upgrade retains the original crop artwork and shows temporary
		# edge work stakes rather than fictitious extra building footprint.
		for p:Vector2 in [Vector2(-.65,-.65),Vector2(.65,.65)]:
			var q:=at+_iso(p)
			_timber(q,q-Vector2(0,tile_pixels*.20),maxf(2.0,tile_pixels*.025))
	else:
		_scaffold(at,row,stage,true)
	var dust:=_construction_effects(at,row,working)
	_site_progress(at,row,stage,upgrading,working)
	_construction_draw_state[int(row.id)]={"stage":stage,"progress":progress,"working":working,"dust":dust,"phase":_visual_time if dust>0 else 0.0,"upgrading":upgrading}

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
	var apron:=PackedVector2Array()
	for n in 4:
		var a:=footprint[n]
		var b:=footprint[(n+1)%4]
		for j in 3:
			var point:=a.lerp(b,float(j)/3.0)
			apron.append(point.lerp(at,.035+.055*_seed_noise(int(row.x)+n,int(row.y)+j,95)))
	if not complete or bool(row.get("upgrading",false)):
		draw_colored_polygon(apron,Color(.58,.43,.24,.42))
	if not complete:
		for n in 4:
			var edge:=footprint[n].lerp(footprint[(n+1)%4],.5)
			draw_circle(edge.lerp(at,.18),maxf(1.1,tile_pixels*.023),Color("#b8a17a"),true,-1,true)
	if level>1:
		var edged:=footprint.duplicate()
		edged.append(footprint[0])
		draw_polyline(edged,Color("#f5cf77"),3.5,true)
	if not complete:
		_render_construction(row,at,front,false)
		return
	match kind:
		"house","home":
			# The same 2×2 footprint and ground pivot; new volume appears
			# only after the authoritative simulation upgrades this dwelling.
			var upgraded:=false
			if level>=2:
				upgraded=_model("house_tier2",front,tile_pixels*1.78)
				if upgraded:_model_counts["house"]=int(_model_counts.get("house",0))+1
			if not upgraded and not _model("house",front,tile_pixels*1.62):_cottage(at,Color("#e2c08a"),Color("#397eae"),1.45)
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
			if not _model("lumber",at,tile_pixels*1.02):
				_tree(at+_iso(Vector2(-.17,-.15)),.38)
				for i in 3:
					var p:=at+_iso(Vector2(.2,float(i)*.15-.12))
					_prism(p,.16,.065,.065,Color("#b78148"))
		"quarry","stoneworks","mine":
			if not _model("quarry",at,tile_pixels*1.02):_rocks(at)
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
		_render_construction(row,at,front,true)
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

func _resident_workplace(row:Dictionary)->Dictionary:
	if world==null:return {}
	var id:=int(row.get("work_id",-1))
	if id<0 or id>=world.buildings.size():return {}
	var building:Dictionary=world.buildings[id]
	if int(building.id)!=id:return {}
	return building

func _resident_task(row:Dictionary)->String:
	# Actual authoritative task and current workplace agree. A stale job
	# name after a construction-completion/reassignment is not active work.
	if not bool(row.get("alive",false)):return ""
	var job:=_resident_workplace(row)
	if job.is_empty():return ""
	var state:=String(row.get("state",""))
	if state=="Building" and (not bool(job.complete) or bool(job.get("upgrading",false))):return "building"
	if not bool(job.complete) or bool(job.get("upgrading",false)):return ""
	var kind:=String(job.type)
	if String(WORK_STATES.get(kind,""))==state and not state.is_empty():return kind
	return ""

func _sync_production_feedback()->void:
	# The simulation still owns every production mutation. Observe only
	# exact consecutive second snapshots. A completed work-cycle AND
	# observed positive net stock are both necessary; if attribution is
	# ambiguous (multiple workers, capped goods, skipped ticks or mixed
	# source), intentionally skip the floating number rather than invent it.
	var now:Dictionary={"elapsed":int(world.elapsed),"resources":world.resources.duplicate(),"workers":{}}
	for row:Dictionary in world.villagers:
		now.workers[int(row.id)]={"work_id":int(row.work_id),"ticks":int(row.get("work_ticks",0))}
	if not _production_baseline.is_empty() and int(now.elapsed)==int(_production_baseline.elapsed)+1 and simulation_running and not reduced_motion:
		var candidates:Dictionary={}
		for row:Dictionary in world.villagers:
			var id:=int(row.id)
			var old:Dictionary=_production_baseline.workers.get(id,{})
			if old.is_empty() or int(old.work_id)!=int(row.work_id) or int(old.ticks)!=3 or int(row.get("work_ticks",0))!=0:continue
			var task:=_resident_task(row)
			var good:=String(WORK_OUTPUTS.get(task,""))
			if good.is_empty():continue
			var job:=_resident_workplace(row)
			if job.is_empty():continue
			if not candidates.has(good):candidates[good]=[]
			candidates[good].append({"worker":id,"id":int(job.id),"level":int(job.level),"task":task,"position":_building_center(job)})
		for good:String in candidates:
			if candidates[good].size()!=1:continue
			var item:Dictionary=candidates[good][0]
			var increase:int=int(now.resources.get(good,0))-int(_production_baseline.resources.get(good,0))
			var limit:=3+int(item.level)-1 if item.task=="market" else 2+int(item.level)-1
			if increase<=0 or increase>limit:continue
			# Conversion/export cues require actual spend evidence, too.
			# If simultaneous production masks it, skip rather than label
			# an unrelated grant or a nonexistent market sale.
			if item.task=="bakery" and int(_production_baseline.resources.get("grain",0))-int(now.resources.get("grain",0))<increase:continue
			if item.task=="market" and int(_production_baseline.resources.get("wood",0))-int(now.resources.get("wood",0))<2:continue
			_production_cues.append({"worker":int(item.worker),"id":int(item.id),"position":item.position,"good":good,"amount":increase,"elapsed":int(now.elapsed),"age":0.0})
			while _production_cues.size()>PRODUCTION_CUE_LIMIT:_production_cues.pop_front()
	_production_baseline=now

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
			# The one-worker quarry pilot uses the exposed outer side of
			# the SAME actual approach cell. Correct the sprite overlap
			# without moving occupancy, pathfinding, resource or saved x/y.
			if ids.size()==1 and _resident_task(current[id])=="quarry":
				var job:=_resident_workplace(current[id])
				var away:=Vector2(cell)-_building_center(job)
				if away.length_squared()>.001:local=(away.normalized()*.42).clamp(Vector2(-.43,-.43),Vector2(.43,.43))
			var target:=Vector2(cell)+local
			target=target.clamp(Vector2.ZERO,Vector2(grid_size-Vector2i.ONE))
			_people_targets[id]=target
			if not _people_positions.has(id):
				_people_positions[id]=target
				_anim_phase[id]=float(id%4)*.25
				_anim_frame[id]=id%8
				_anim_state[id]="idle"
				_anim_direction[id]=id%2
	for id in _people_positions.keys():
		if not current.has(id):
			_people_positions.erase(id)
			_people_targets.erase(id)
			_anim_phase.erase(id);_anim_frame.erase(id);_anim_state.erase(id);_anim_direction.erase(id)
	_people_rows=current

func _clear_raider_visuals()->void:
	_raider_positions.clear();_raider_targets.clear();_raider_rows.clear()
	_raider_frames.clear();_raider_phases.clear();_raider_visual_state.clear();_raider_death_age.clear()
	_guard_attack_poses.clear();_seen_raid_hits.clear();_raid_visual_day=-1

func _sync_raiders()->void:
	var wave:Dictionary=world.raid_wave
	if wave.is_empty():
		if _raid_visual_day>=0:_clear_raider_visuals()
		_raid_loading_snapshot=false
		return
	var initial:=_raid_loading_snapshot
	if int(wave.day)!=_raid_visual_day:
		_clear_raider_visuals();_raid_visual_day=int(wave.day)
	for unit:Dictionary in wave.units:
		var id:=int(unit.id)
		var target:=Vector2(unit.x,unit.y)
		if not _raider_positions.has(id):
			_raider_positions[id]=target;_raider_phases[id]=float(id%4);_raider_frames[id]=id%8
			_raider_visual_state[id]="idle"
			if int(unit.hp)==0:_raider_death_age[id]=2.0 if initial else 0.0
		elif int(unit.hp)==0 and not _raider_death_age.has(id):
			_raider_death_age[id]=0.0
		_raider_targets[id]=target;_raider_rows[id]=unit
	for hit:Dictionary in wave.hits:
		var key:="%d:%d:%d:%d"%[int(wave.day),int(hit.clock),int(hit.guard),int(hit.enemy)]
		if _seen_raid_hits.has(key):continue
		_seen_raid_hits[key]=true
		if initial:continue
		var direction:=_motion_direction(Vector2(hit.to[0]-hit.from[0],hit.to[1]-hit.from[1]),int(_anim_direction.get(int(hit.guard),0)))
		_guard_attack_poses[int(hit.guard)]={"age":0.0,"direction":direction,"position":Vector2(hit.to[0],hit.to[1])}
	_raid_loading_snapshot=false

func _advance_raider_visuals(delta:float)->bool:
	if _raider_rows.is_empty():return false
	var changed:=false
	for key in _guard_attack_poses.keys():
		if simulation_running:
			_guard_attack_poses[key].age=float(_guard_attack_poses[key].age)+delta*maxf(1.0,simulation_rate)
			if float(_guard_attack_poses[key].age)>.57:_guard_attack_poses.erase(key)
			changed=true
	for id in _raider_rows:
		var unit:Dictionary=_raider_rows[id]
		var p:Vector2=_raider_positions[id]
		var target:Vector2=_raider_targets[id]
		var step:=Vector2.ZERO
		if simulation_running and int(unit.hp)>0 and p.distance_squared_to(target)>.0001:
			var next:=p.move_toward(target,delta*1.12*maxf(1.0,simulation_rate))
			step=next-p;_raider_positions[id]=next;changed=true
		var state:="walk" if step.length_squared()>.000001 else ("attack" if unit.state=="Attacking" and simulation_running else "idle")
		var frame:=0
		if int(unit.hp)==0:
			var age:=float(_raider_death_age.get(id,0.0))
			if simulation_running:age+=delta*maxf(1.0,simulation_rate);_raider_death_age[id]=age
			# Authoritative hit happened now; brief visual contact timing
			# follows the actual swing then the actual source fall.
			state="hurt" if age<.28 else "death"
			frame=clampi(int(age*14.0),0,7) if state=="hurt" else clampi(int((age-.28)*7.0),0,7)
		elif simulation_running:
			var phase:=float(_raider_phases.get(id,0.0))
			if state!=String(_raider_visual_state.get(id,"idle")):phase=0.0
			phase+=step.length()/.62*8.0 if state=="walk" else delta*(14.0 if state=="attack" else 3.0)
			_raider_phases[id]=fmod(phase,8.0)
			frame=int(_raider_phases[id])
		else:frame=int(_raider_frames.get(id,0))
		if reduced_motion:frame=7 if state=="death" else 0
		if state!=String(_raider_visual_state.get(id,"")) or frame!=int(_raider_frames.get(id,-1)):changed=true
		_raider_visual_state[id]=state;_raider_frames[id]=frame
	return changed

func _draw_raider(row:Dictionary,at:Vector2)->void:
	var id:=int(row.id)
	var state:=String(_raider_visual_state.get(id,"idle"))
	var tex:Texture2D=_raid_textures.get("raider_"+state)
	var factor:=tile_pixels*.51/ANIM_BODY
	if tex!=null:
		var direction:=clampi(int(row.facing),0,3)
		var frame:=clampi(int(_raider_frames.get(id,0)),0,7)
		draw_texture_rect_region(tex,Rect2(at-ANIM_PIVOT*factor,Vector2.ONE*ANIM_SIZE*factor),Rect2(Vector2(frame,direction)*ANIM_SIZE,Vector2.ONE*ANIM_SIZE),Color.WHITE)
		_model_counts["raider_"+state]=int(_model_counts.get("raider_"+state,0))+1
	else:
		# Debug-only geometric fallback stays marked as an opponent; actual
		# release requires all real atlas files.
		draw_circle(at-Vector2(0,tile_pixels*.25),tile_pixels*.12,Color("#7d483f"))
	if int(row.hp)>0:
		draw_arc(at,tile_pixels*.16,0,TAU,20,Color(.86,.32,.22,.75),1.9,true)
		var p:=at-Vector2(0,tile_pixels*.59)
		draw_colored_polygon(PackedVector2Array([p+Vector2(-3,0),p+Vector2(0,4),p+Vector2(3,0),p+Vector2(0,-4)]),Color("#e6a06a"))

func _draw_guard_hit_effects()->void:
	if reduced_motion:return
	for item:Dictionary in _guard_attack_poses.values():
		var t:=float(item.age)
		if t<.17 or t>.48:continue
		var at:=project_cell(item.position as Vector2)-Vector2(0,tile_pixels*.22)
		var phase:=(t-.17)/.31
		for i in 4:
			var direction:=Vector2.from_angle(TAU*float(i)/4.0+.3)
			draw_line(at+direction*tile_pixels*.04,at+direction*tile_pixels*(.08+.11*phase),Color(1.0,.79,.43,.7*(1.0-phase)),1.8,true)

func announce_completion(row:Dictionary)->void:
	if reduced_motion:return
	_effects.append({"position":_building_center(row),"age":0.0,"id":int(row.id)})
	if _effects.size()>8:_effects.pop_front()
	queue_redraw()

func _draw_completion_effects()->void:
	if reduced_motion:return
	for item in _effects:
		var t:=clampf(float(item.age)/.9,0.0,1.0)
		var p:=project_cell(item.position)
		var radius:=tile_pixels*(.25+.40*t)
		var ring:=PackedVector2Array()
		for i in range(25):
			var a:=TAU*float(i)/24.0
			ring.append(p+Vector2(cos(a)*radius,sin(a)*radius*.42))
		draw_polyline(ring,Color(.93,.78,.40,.53*(1.0-t)),maxf(1.0,2.2*(1.0-t)),true)
		for i in range(10):
			var a:=TAU*float(i)/10.0+float(item.id)*.2
			var offset:=Vector2(cos(a)*radius*.65,sin(a)*radius*.29-t*tile_pixels*.55)
			var hue:=Color(.98,.83,.47,(1.0-t)*.83)
			draw_circle(p+offset,maxf(.9,tile_pixels*.034*(1.0-t*.65)),hue,true,-1,true)

func _motion_direction(delta:Vector2,previous:int)->int:
	if delta.length_squared()<.0009:return previous
	if absf(delta.y)>absf(delta.x):return 0 if delta.y>0.0 else 2
	return 1 if delta.x>0.0 else 3

func _resident_state(row:Dictionary,moving:bool)->String:
	if moving:return "walk"
	if not simulation_running:return "idle"
	var job:=String(row.get("state","Idle"))
	if job in ["Guarding","Intercepting"]:return "guard"
	if job in ["Building","Farming","Baking","Gathering","Mining","Trading","Working"]:return "work"
	return "idle"

func _process(delta:float)->void:
	if world==null or delta<=0.0:return
	var changed:=false
	if not reduced_motion:
		_visual_time=fmod(_visual_time+minf(delta,.2),120.0)
		for i in range(_effects.size()-1,-1,-1):
			_effects[i].age=float(_effects[i].age)+minf(delta,.2)
			if float(_effects[i].age)>=.9:_effects.remove_at(i)
			changed=true
	elif not _effects.is_empty():
		_effects.clear();changed=true
	if not simulation_running or reduced_motion:
		if not _production_cues.is_empty():_production_cues.clear();changed=true
	else:
		for i in range(_production_cues.size()-1,-1,-1):
			_production_cues[i].age=float(_production_cues[i].age)+minf(delta,.2)
			if float(_production_cues[i].age)>=PRODUCTION_CUE_SECONDS:_production_cues.remove_at(i)
			changed=true
	for id in _people_positions:
		var p:Vector2=_people_positions[id]
		var target:Vector2=_people_targets[id]
		var step:=Vector2.ZERO
		if simulation_running and p.distance_squared_to(target)>.0001:
			var next:=p.move_toward(target,minf(delta,.2)*1.12*maxf(1.0,simulation_rate))
			step=next-p
			_people_positions[id]=next
			_anim_direction[id]=_motion_direction(step,int(_anim_direction.get(id,0)))
			changed=true
		var state:=_resident_state(_people_rows[id],step.length_squared()>.000001)
		var task:=_resident_task(_people_rows[id])
		# Once the real worker reaches a valid work approach, face the
		# building rather than freeze a random previous walk direction.
		if state=="work" and not task.is_empty():
			var job:=_resident_workplace(_people_rows[id])
			var previous_dir:=int(_anim_direction.get(id,0))
			var heading:=_motion_direction(_building_center(job)-(_people_positions[id] as Vector2),previous_dir)
			if heading!=previous_dir:_anim_direction[id]=heading;changed=true
		var previous:=String(_anim_state.get(id,"idle"))
		if state!=previous:
			_anim_state[id]=state
			_anim_phase[id]=0.0 if state=="walk" else float(id%3)*.18
			changed=true
		# Gait advances from actual rendered distance rather than real time.
		# Work and guard advance only during their actual simulation states.
		# Decorative idle breathing persists while paused unless reduced motion.
		if reduced_motion:
			_anim_frame[id]=0
			continue
		var phase:=float(_anim_phase.get(id,0.0))
		if state=="walk":phase+=step.length()/.62*8.0
		else:
			var fps:=MINER_WORK_FPS if state=="work" and _resident_role(_people_rows[id])=="miner" else float(ANIM_FPS[state])
			phase+=minf(delta,.2)*fps
		_anim_phase[id]=fmod(phase,8.0)
		var frame:=int(_anim_phase[id])
		if frame!=int(_anim_frame.get(id,-1)):
			_anim_frame[id]=frame
			changed=true
	changed=_advance_raider_visuals(minf(delta,.2)) or changed
	_draw_budget+=delta
	if changed and _draw_budget>=1.0/30.0:
		_draw_budget=0.0
		queue_redraw()

func _resident_role(row:Dictionary)->String:
	var id:=int(row.get("work_id",-1))
	if world!=null and id>=0 and id<world.buildings.size():
		var job:Dictionary=world.buildings[id]
		if not bool(job.complete) or bool(job.get("upgrading",false)):return "builder"
		if job.type=="farm":return "farmer"
		if job.type=="guard_post":return "guard"
		if job.type=="quarry" and _miner_atlases.size()==3:return "miner"
		if job.type in ["lumber","quarry"]:return "builder"
	return "resident"

func _task_forward(direction:int)->Vector2:
	var d:Vector2=[Vector2(0,1),Vector2(1,0),Vector2(0,-1),Vector2(-1,0)][clampi(direction,0,3)]
	return _iso(d).normalized()

func _draw_work_feedback(row:Dictionary,at:Vector2,h:float,state:String,direction:int,role:String)->int:
	# Bounded tool-contact particles use real animation phase and the
	# assigned task. No items are transported, resources created, or
	# worker positions changed. Construction already has its own dust.
	var task:=_resident_task(row)
	if not simulation_running or reduced_motion or state!="work" or task not in ["farm","lumber","quarry","bakery"]:return 0
	if task=="quarry" and role!="miner":return 0 # no fictitious pickaxe impact on fallback
	var phase:=float(_anim_phase.get(int(row.id),0.0))/8.0
	var forward:=_task_forward(direction)
	var contact:=at+forward*h*.37-Vector2(0,h*.06)
	if task=="bakery":
		# Only an actually working baker kicks up a soft oven vapor cue;
		# no bread or food resource appears without measured stock gain.
		for i in 2:
			var t:=fmod(phase+float(i)*.48,1.0)
			var q:=contact+Vector2(sin(t*TAU)*h*.09,-h*(.16+t*.35))
			draw_circle(q,maxf(.8,h*(.025+t*.025)),Color(.88,.84,.71,.22*sin(t*PI)),true,-1,true)
		return 2
	# Source rig contact metadata: hoe=.42, chop=.48, mine=.46.
	# Existing builder uses hammer=.46 at lumber camp; this is wood
	# material work feedback, not a new scripted chopping action.
	var hit:=.42 if task=="farm" else .46
	var t:=(phase-hit)/.31
	if t<0.0 or t>=1.0:return 0
	var opacity:=.72*(1.0-t)
	for i in 3:
		var angle:float=float(i-1)*.62
		var travel:=forward.rotated(angle)*h*(.035+t*.25)-Vector2(0,h*.23*sin(t*PI))
		var q:=contact+travel
		var size_px:=maxf(1.4,h*.038*(1.0-t*.48))
		if task=="quarry":
			var shade:=Color(.74,.73,.64,opacity)
			draw_colored_polygon(PackedVector2Array([q+Vector2(-size_px,0),q+Vector2(0,-size_px),q+Vector2(size_px*.65,-size_px*.25),q+Vector2(size_px*.45,size_px*.65)]),shade)
		elif task=="lumber":
			draw_line(q,q+Vector2(size_px*1.3,-size_px*.55),Color(.76,.53,.29,opacity),maxf(1.0,size_px*.65),true)
		else:draw_circle(q,size_px,Color(.57,.43,.23,opacity*.80),true,-1,true)
	return 3

func _production_symbol(good:String,at:Vector2,alpha:float)->void:
	match good:
		"stone":
			draw_colored_polygon(PackedVector2Array([at+Vector2(-5,3),at+Vector2(-4,-3),at+Vector2(1,-5),at+Vector2(5,-1),at+Vector2(4,4)]),Color(.65,.74,.72,alpha))
			draw_colored_polygon(PackedVector2Array([at+Vector2(-5,3),at+Vector2(-4,-3),at+Vector2(1,-5),at+Vector2(1,2)]),Color(.88,.91,.87,alpha))
		"grain":
			draw_line(at+Vector2(-3,5),at+Vector2(3,-5),Color(.85,.70,.38,alpha),1.7,true)
			for i in 3:
				var q:=at+Vector2(float(i-1)*2,-float(i-1)*3)
				draw_circle(q+Vector2(-2,-1),1.7,Color(.98,.83,.44,alpha),true,-1,true)
				draw_circle(q+Vector2(2,1),1.7,Color(.91,.72,.31,alpha),true,-1,true)
		"wood":
			draw_line(at+Vector2(-4,3),at+Vector2(3,-3),Color(.40,.25,.15,alpha),7.0,true)
			draw_circle(at+Vector2(-4,3),3.0,Color(.84,.62,.35,alpha),true,-1,true)
			draw_arc(at+Vector2(-4,3),1.6,0,TAU,12,Color(.52,.35,.20,alpha),.9,true)
		"food":
			draw_circle(at,5,Color(.89,.62,.30,alpha),true,-1,true)
			draw_line(at+Vector2(-3,-2),at+Vector2(0,2),Color(1,.84,.53,alpha),1.4,true)
			draw_line(at+Vector2(0,-4),at+Vector2(3,0),Color(1,.84,.53,alpha),1.4,true)
		"coins":
			draw_circle(at,5,Color(.72,.48,.16,alpha),true,-1,true)
			draw_circle(at-Vector2(.5,.4),3.8,Color(.97,.77,.36,alpha),true,-1,true)
			draw_arc(at,2.4,0,TAU,14,Color(.66,.43,.16,alpha),.9,true)

func _draw_production_feedback()->void:
	_production_render_count=0
	if not simulation_running or reduced_motion:return
	var safe:=_safe()
	for item:Dictionary in _production_cues:
		var t:=clampf(float(item.age)/PRODUCTION_CUE_SECONDS,0.0,1.0)
		var p:=project_cell(item.position)-Vector2(0,tile_pixels*(.82+.27*t))
		var r:=Rect2(p-Vector2(25,11),Vector2(50,22))
		if not safe.encloses(r):continue
		if _occlusions.any(func(occlusion):return r.intersects(occlusion)):continue
		var opacity:=minf(1.0,(1.0-t)*2.0)
		draw_rect(r,Color(.13,.20,.15,.66*opacity))
		draw_rect(r,Color(.83,.72,.44,.58*opacity),false,1.1)
		_production_symbol(String(item.good),p-Vector2(16,0),opacity)
		var font:=ThemeDB.fallback_font
		var label:="+%d"%int(item.amount)
		draw_string_outline(font,p+Vector2(-6,5),label,HORIZONTAL_ALIGNMENT_LEFT,-1,14,2,Color(.12,.15,.11,opacity))
		draw_string(font,p+Vector2(-6,5),label,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color(.95,.87,.64,opacity))
		_production_render_count+=1

func _resident(row:Dictionary,at:Vector2)->void:
	var id:=int(row.get("id",0))
	var age:=int(row.get("age",30))
	var h:=tile_pixels*(.48 if age>=18 else .36)*(1.0+float(posmod(id*3,5)-2)*.015)
	var state:=String(_anim_state.get(id,"idle"))
	var role:=_resident_role(row)
	if _guard_attack_poses.has(id) and _raid_textures.has("guard_attack") and not reduced_motion:
		var attack:Dictionary=_guard_attack_poses[id]
		var frame:=clampi(int(float(attack.age)*14.0),0,7)
		var factor:=h/ANIM_BODY
		draw_texture_rect_region(_raid_textures.guard_attack,Rect2(at-ANIM_PIVOT*factor,Vector2.ONE*ANIM_SIZE*factor),Rect2(Vector2(frame,int(attack.direction))*ANIM_SIZE,Vector2.ONE*ANIM_SIZE),Color.WHITE)
		_model_counts["villager"]=int(_model_counts.get("villager",0))+1
		_model_counts["guard_attack"]=int(_model_counts.get("guard_attack",0))+1
		return
	var role_frames:Dictionary=_miner_atlases if role=="miner" else _role_atlases.get(role,{})
	var shape_state:="work" if state=="guard" else state
	var tex:Texture2D=role_frames.get(shape_state,_resident_atlases.get(state))
	if tex!=null:
		var direction:=clampi(int(_anim_direction.get(id,0)),0,3)
		var frame:=clampi(int(_anim_frame.get(id,0)),0,7)
		var factor:=h/ANIM_BODY
		var dest:=Rect2(at-ANIM_PIVOT*factor,Vector2.ONE*ANIM_SIZE*factor)
		var tint:Color=[Color(1,1,1),Color(.90,.96,.88),Color(.99,.95,.86),Color(.88,.95,1)][posmod(id,4)]
		draw_texture_rect_region(tex,dest,Rect2(Vector2(frame,direction)*ANIM_SIZE,Vector2.ONE*ANIM_SIZE),tint)
		_model_counts["villager"]=int(_model_counts.get("villager",0))+1
		_model_counts["animated_"+state]=int(_model_counts.get("animated_"+state,0))+1
		_model_counts["role_"+role]=int(_model_counts.get("role_"+role,0))+1
		var task:=_resident_task(row)
		var particles:=_draw_work_feedback(row,at,h,state,direction,role)
		_task_draw_state[id]={"role":role,"state":state,"task":task,"direction":direction,"frame":frame,"atlas":"miner_"+shape_state if role=="miner" else role+"_"+shape_state,"particles":particles}
		return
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
	draw_rect(Rect2(Vector2.ZERO,size),Color("#566951"))
	if world==null or size.x<40 or size.y<40:return
	_update_projection()
	_model_counts.clear()
	_task_draw_state.clear()
	_construction_draw_state.clear()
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
	for item:Dictionary in _scenic_trees:
		items.append(item)
		_shadow(shadows,item.at,Vector2(tile_pixels*.24,tile_pixels*.08))
	# Terrain objects correspond to actual real terrain cells.
	for y in grid_size.y:
		for x in grid_size.x:
			var cell:=Vector2i(x,y)
			var at:=project_cell(Vector2(cell))
			if not _on_screen(at,tile_pixels*1.6):continue
			var terrain:=_terrain(cell)
			if terrain in ["forest","wood","woods"]:
				var n:=_seed_noise(x,y,37)
				var shift:=_iso(Vector2((_seed_noise(x,y,35)-.5)*.27,(_seed_noise(x,y,36)-.5)*.27))
				at+=shift
				items.append({"depth":at.y,"at":at,"kind":"tree","variant":n})
				_shadow(shadows,at,Vector2(tile_pixels*.30,tile_pixels*.105))
				if _scenic_models.has("scrub") and n>.44:
					var shrub:=at+_iso(Vector2(-.26,.30))
					items.append({"depth":shrub.y,"at":shrub,"kind":"scrub","variant":n})
			elif terrain in ["stone","rock","mountain","quarry"]:
				items.append({"depth":at.y,"at":at,"kind":"rock","variant":_seed_noise(x,y,77)})
				_shadow(shadows,at,Vector2(tile_pixels*.27,tile_pixels*.09))
	var buildings=world.get("buildings")
	var visible_buildings:Array[Vector2]=[]
	if buildings is Array:
		for row in buildings:
			if not row is Dictionary:continue
			var at:=project_cell(_building_center(row))
			var breadth:=maxf(float(row.width),float(row.height))
			if not _on_screen(at,tile_pixels*2.1):continue
			visible_buildings.append(at)
			items.append({"depth":at.y+tile_pixels*.25*(float(row.width)+float(row.height)-2.0),"at":at,"kind":"building","row":row})
			_shadow(shadows,at,Vector2(tile_pixels*.40,tile_pixels*.13)*breadth)
	for id in _people_positions:
		var at:=project_cell(_people_positions[id])
		if not _on_screen(at,tile_pixels):continue
		items.append({"depth":at.y+.1,"at":at,"kind":"person","row":_people_rows[id]})
		_shadow(shadows,at,Vector2(tile_pixels*.10,tile_pixels*.04))
	for id in _raider_positions:
		var at:=project_cell(_raider_positions[id])
		if not _on_screen(at,tile_pixels):continue
		items.append({"depth":at.y+.12,"at":at,"kind":"raider","row":_raider_rows[id]})
		_shadow(shadows,at,Vector2(tile_pixels*.13,tile_pixels*.045))
	_submit(shadows)
	items.sort_custom(func(a,b):return float(a.depth)<float(b.depth))
	for item:Dictionary in items:
		var at:Vector2=item.at
		match String(item.kind):
			"tree":
				var fade:=1.0
				for position:Vector2 in visible_buildings:
					var cover:=at-position
					if absf(cover.x)<tile_pixels*.42 and cover.y>tile_pixels*.04 and cover.y<tile_pixels*.78:
						fade=.58;break
				if selected_building_id>=0 or (build_mode and _inside(preview_cell)):
					var focus:=project_cell(Vector2(selected_cell))
					var difference:=at-focus
					if absf(difference.x)<tile_pixels*.60 and difference.y>0.0 and difference.y<tile_pixels*1.0:fade=.32
				_tree(at,float(item.variant),fade)
			"scenic_tree":_tree(at,float(item.variant),.85,true)
			"rock":_rocks(at,.90,float(item.variant))
			"scrub":_model("scrub",at,tile_pixels*(.18+float(item.variant)*.10),Color(.88,.92,.82))
			"building":
				_building_visual(item.row,at)
				var id:=int(item.row.get("id",-1))
				var breadth:=maxf(float(item.row.width),float(item.row.height))
				var front:=at+Vector2(0,tile_pixels*.25*(float(item.row.width)+float(item.row.height)-2.0))
				_building_hits.append({"id":id,"cell":Vector2i(int(item.row.x),int(item.row.y)),"rect":Rect2(front-Vector2(tile_pixels*.43*breadth,tile_pixels*.80*breadth),Vector2(tile_pixels*.86*breadth,tile_pixels*.86*breadth))})
				if id==selected_building_id:
					draw_arc(at,tile_pixels*.34,0,TAU,30,Color("#ffe082"),2.7,true)
			"person":_resident(item.row,at)
			"raider":_draw_raider(item.row,at)
	_draw_completion_effects()
	_draw_guard_hit_effects()
	_draw_production_feedback()
	_render_stats.scenic_entities=_scenic_trees.size()
	_render_stats.entity_count=items.size()-_scenic_trees.size()
	_render_stats.shadow_triangles=shadows.indices.size()/3
	_render_stats.model_keys=_model_counts.duplicate()
	_render_stats.construction_sites=_construction_draw_state.duplicate(true)
	_render_stats.resident_tasks=_task_draw_state.duplicate(true)
	_render_stats.production_cues=_production_render_count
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
