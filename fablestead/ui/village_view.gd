extends Control
## Native paper-craft isometric scene; maps real simulation states to walking
## destinations. Art textures are original staged studio PNGs, never a second sim.
signal villager_selected(id: int)
signal building_selected(id: int)
signal site_selected(id: String)
signal zoom_changed(value: float)
const ART_DIR := "res://assets/studio/"
const ART_KEYS := ["house","farm","workshop","tree","villager","farmer","granary","fountain","bridge","market","merchant","woodcutter","camp","well"]
const WORK_TYPES := {"farmer":"farm","woodcutter":"lumber","artisan":"workshop","merchant":"market","miller":"mill"}
const WORK_STATES := ["Farming","Tending stores","Gathering wood","Crafting","Trading","Foraging","Gathering","Gathering supplies","Milling grain","Gathering sticks"]
# Presentation-only locomotion. Distances are map tiles, time is visual
# seconds (scaled by the existing 1×/4× controls). No new sim rule or rig.
const WALK_SPEED := 1.65
const WALK_ACCEL := 4.6
const WALK_BRAKE := 5.8
const MOTION_STEP := 1.0/60.0
const ARRIVAL_EPS := .008
const MAX_LABEL_OFFSET := 82.0
var sim
var selected_id := 0
var time_speed := 1
var language := "en"
var _textures := {}
var _locations := {}
var _targets := {}
var _motion := {} # id -> speed, travel phase, route, mode; never persisted
var _standing_signature:=""
var _standing_cache:Dictionary={}
var _route_grid: AStarGrid2D
var _route_key := ""
var _label_rects: Array[Dictionary] = []
var _hidden_label_count := 0
var _label_requests: Array[Dictionary] = []
var _hits: Array[Dictionary] = []
var _bounds := Vector2i(24,20)
var zoom := 1.0
var center_world := Vector2(10,10)
var pan := Vector2.ZERO
var selected_site := ""
var selected_building := -1
var _sites: Array[Dictionary] = []
var _building_hits: Array[Dictionary] = []
var _site_hits: Array[Dictionary] = []
var _touches := {}
var _touch_drag := false
var _multi_touch := false
var _tap_start := Vector2.ZERO
var _mouse_down := false
var _mouse_drag := false
var _mouse_at := Vector2.ZERO
var _last_touch_ms := -1000
var _plot_markers := true
var reduced_motion := false
var _tw := 64.0
var _origin := Vector2.ZERO
var _phase := 0.0
var _asset_count := 0
var _displayed_seed := 0
# HUD-safe geometry is presentation-only. The whole map still draws and
# handles available input behind the overlay controls; explicit focus
# places its target in the free viewport without jumping on drawer toggle.
var _safe_rect:=Rect2()
var _label_occlusions:Array[Rect2]=[]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	for key: String in ART_KEYS:
		var path := ART_DIR+key+".png"
		if ResourceLoader.exists(path):
			var tex := load(path) as Texture2D
			if tex != null:
				_textures[key]=tex
				_asset_count+=1
		# Optional owner-only terrain props are separate from the 14 original
	# sprite count; public code-only fallback keeps the same native layout.
	for key: String in ["terrain_pine","terrain_rocks","terrain_stump"]:
		var path:=ART_DIR+key+".png"
		if ResourceLoader.exists(path):
			var tex:=load(path) as Texture2D
			if tex!=null:_textures[key]=tex
	_prepare_resident_variants()
	resized.connect(queue_redraw)

func set_simulation(value) -> void:
	sim = value
	_displayed_seed = int(sim.seed)
	_locations.clear()
	_targets.clear()
	_motion.clear()
	_standing_signature=""
	_standing_cache.clear()
	_route_grid=null
	_route_key=""
	_sites.clear()
	selected_building=-1
	selected_site=""
	pan=_safe_center()-size*.5
	zoom=1.0
	center_world=Vector2(10,10)
	_sync_bounds()
	if sim.has_method("build_options"):
		sync_sites()
	if not sim.buildings.is_empty() and not sim.buildings.any(func(b):return b.type=="camp"):
		center_world=Vector2(6,4) # migrated established settlement
	_fit()
	zoom_changed.emit(zoom)
	sync_people(true)
	queue_redraw()

# Real residents are allocated stable visual standing places around their
# authoritative building, in the same isometric projection used to draw.
# Separate home and workplace cohorts mean lunch/shift does not reshuffle
# a family. Bounded candidates and fallback keep large legacy saves safe.
func _screen_world_offset(p:Vector2)->Vector2:
	return Vector2(p.x+2.0*p.y,2.0*p.y-p.x)

func _standing_positions(center:Vector2,count:int,kind:String,planned:Dictionary)->Array[Vector2]:
	var slots:Array[Dictionary]=[]
	for row in range(7):
		for col in range(-4,5):
			var p:=Vector2(float(col)*.65+float(row%2)*.325,-.76+float(row)*.43)
			# Keep the tall building silhouette open, and its footprint
			# entirely clear. Low crop fields allow a closer work apron.
			var clearance:=.48 if kind=="farm" else .86
			if absf(p.x)<clearance and p.y<.34:continue
			var at:=center+_screen_world_offset(p)
			if at.x<0 or at.y<0 or at.x>_bounds.x-1 or at.y>_bounds.y-1:continue
			var cell:=Vector2i(at.round())
			if _route_grid!=null and _route_grid.is_point_solid(cell):continue
			if planned.has(cell):continue
			slots.append({"at":at,"score":p.x*p.x+p.y*p.y*.82+maxf(0.0,-p.y)*.12})
	slots.sort_custom(func(a,b):return float(a.score)<float(b.score))
	var result:Array[Vector2]=[]
	for row:Dictionary in slots:
		if result.size()>=mini(count,48):break
		result.append(row.at)
	return result

func _resident_anchors()->Dictionary:
	# The real clock refreshes five times per second. Reuse the allocation
	# unless identities, households, jobs, buildings or planned sites change.
	var key:PackedStringArray=[str(_displayed_seed),_route_key]
	for h:Dictionary in sim.households:
		key.append("%d:%d"%[int(h.id),int(h.get("home",-1))])
	for v:Dictionary in sim.villagers:
		key.append("%d:%d:%d:%s:%d:%d"%[int(v.id),int(bool(v.alive)),int(v.household),String(v.job),int(v.get("home_x",1)),int(v.get("home_y",1))])
	for site:Dictionary in _sites:
		key.append("%s:%d:%d"%[String(site.id),int(site.x),int(site.y)])
	var signature:="|".join(key)
	if signature==_standing_signature:return _standing_cache
	_standing_signature=signature
	var homes:Dictionary={}
	var work:Dictionary={}
	var home_groups:Dictionary={}
	var work_groups:Dictionary={}
	var anchors:Dictionary={}
	var facilities:Dictionary={}
	var planned:Dictionary={}
	for site:Dictionary in _sites:
		planned[Vector2i(int(site.x),int(site.y))]=true
	for b:Dictionary in sim.buildings:
		if not facilities.has(String(b.type)):facilities[String(b.type)]=b
	for v:Dictionary in sim.villagers:
		if not bool(v.alive):continue
		var id:=int(v.id)
		var home:=Vector2(float(v.get("home_x",1)),float(v.get("home_y",1)))
		var household:=int(v.household)
		var home_kind:="camp"
		if household>=0 and household<sim.households.size():
			var home_id:=int(sim.households[household].get("home",-1))
			if home_id>=0 and home_id<sim.buildings.size():
				var b:Dictionary=sim.buildings[home_id]
				home=Vector2(float(b.x),float(b.y))
				home_kind=String(b.type)
		if not home_groups.has(home):home_groups[home]=[]
		home_groups[home].append(id)
		anchors[home]=home_kind
		if WORK_TYPES.has(String(v.job)):
			var kind:String=WORK_TYPES[String(v.job)]
			if facilities.has(kind):
				var b:Dictionary=facilities[kind]
				var at:=Vector2(float(b.x),float(b.y))
				if not work_groups.has(at):work_groups[at]=[]
				work_groups[at].append(id)
				anchors[at]=kind
	for index in 2:
		var cohort:Dictionary=home_groups if index==0 else work_groups
		var destination:Dictionary=homes if index==0 else work
		for anchor:Vector2 in cohort:
			var ids:Array=cohort[anchor]
			ids.sort()
			var slots:=_standing_positions(anchor,ids.size(),anchors[anchor],planned)
			for i in ids.size():
				var id:=int(ids[i])
				if i<slots.size():destination[id]=slots[i]
				else:
					# Oversized legacy gatherings may exceed the compact
					# apron. Deterministic bounded fallback is honest.
					var theta:=float(posmod(id*5,31))*TAU/31.0
					var radius:=1.3+float(posmod(id,7))*.36
					destination[id]=_clear_standing_point(anchor+Vector2(cos(theta),sin(theta))*radius)
	_standing_cache={"homes":homes,"work":work}
	return _standing_cache

func sync_people(reset := false) -> void:
	if sim == null:
		return
	_sync_bounds()
	var routes_changed:=_refresh_route_grid()
	var valid := {}
	var standing:=_resident_anchors()
	for v: Dictionary in sim.villagers:
		var id := int(v.id)
		if not bool(v.alive):
			_locations.erase(id)
			_targets.erase(id)
			_motion.erase(id)
			continue
		valid[id] = true
		var home:Vector2=standing.homes.get(id,Vector2(float(v.get("home_x",1)),float(v.get("home_y",1))))
		var target:=home
		if v.state in WORK_STATES and standing.work.has(id):target=standing.work[id]
		target=_clear_standing_point(target)
		var old_target:Vector2=_targets.get(id,Vector2.INF)
		_targets[id]=target
		if reset or not _locations.has(id):
			_locations[id]=_clear_standing_point(home)
			_motion[id]={"speed":0.0,"phase":float(id)*.93,"route":[],"mode":"idle","goal_mode":"idle","direction":Vector2.ZERO,"transition":0.0}
		var m:Dictionary=_motion[id]
		m.goal_mode="work" if v.state in WORK_STATES else "idle"
		if reset or routes_changed or not old_target.is_finite() or old_target.distance_squared_to(target)>.0004:
			m.route=_route_between(_locations[id],target)
			if (_locations[id] as Vector2).distance_to(target)<=ARRIVAL_EPS:
				m.speed=0.0
				m.mode=m.goal_mode
			else:
				m.mode="walk"
			m.transition=0.0
		elif (m.route as Array).is_empty():
			m.mode=m.goal_mode
	for id in _locations.keys():
		if not valid.has(id):
			_locations.erase(id)
			_targets.erase(id)
			_motion.erase(id)
	queue_redraw()

func _sync_bounds() -> void:
	var maximum:=Vector2i(23,19)
	for b: Dictionary in sim.buildings:
		maximum.x=maxi(maximum.x,int(b.x))
		maximum.y=maxi(maximum.y,int(b.y))
	_bounds=maximum+Vector2i.ONE

func sync_sites() -> void:
	_sites.clear()
	if sim!=null and sim.has_method("build_options"):
		for site:Dictionary in sim.build_options():
			if not bool(site.get("built",false)):
				_sites.append(site)
	queue_redraw()

func show_plots(on: bool) -> void:
	_plot_markers=on
	queue_redraw()

func set_safe_area(rect:Rect2,occlusions:Array[Rect2]=[]) -> void:
	# A drawer or HUD resize changes future framing and label placement,
	# not the current visual camera, scale, terrain layout or hit geometry.
	if rect==_safe_rect and occlusions==_label_occlusions:return
	_safe_rect=rect
	_label_occlusions=occlusions.duplicate()
	queue_redraw()

func _safe_area()->Rect2:
	var full:=Rect2(Vector2.ZERO,size)
	var safe:=full.intersection(_safe_rect)
	return safe if safe.size.x>=80 and safe.size.y>=80 else full

func _safe_center()->Vector2:
	return _safe_area().get_center()

func focus_world(at: Vector2,focus_zoom: float=0.0) -> void:
	center_world=at
	pan=_safe_center()-size*.5
	if focus_zoom>0:
		zoom=clampf(focus_zoom,.45,2.0)
	_fit()
	_clamp_pan()
	zoom_changed.emit(zoom)
	queue_redraw()

func zoom_by(factor: float) -> void:
	if factor>0:
		_zoom_at(_safe_center(),zoom*factor)

func _unproject(p: Vector2) -> Vector2:
	var d:Vector2=p-_origin
	return Vector2(d.x/_tw+2.0*d.y/_tw,2.0*d.y/_tw-d.x/_tw)

func _zoom_at(at:Vector2,wanted:float) -> void:
	_fit()
	var world:=_unproject(at)
	zoom=clampf(wanted,.45,2.0)
	_fit()
	pan+=at-_project(world)
	_fit()
	_clamp_pan()
	zoom_changed.emit(zoom)
	queue_redraw()

func _pan_by(amount: Vector2) -> void:
	pan+=amount
	_fit()
	_clamp_pan()
	queue_redraw()

func _clamp_pan() -> void:
	# Bound the center to the playable district, with a little paper margin.
	var anchor:=_safe_center()
	var at:=_unproject(anchor)
	var bounded:=Vector2(clampf(at.x,-.5,float(_bounds.x)-.5),clampf(at.y,-.5,float(_bounds.y)-.5))
	pan+=anchor-_project(bounded)
	_fit()

## Native bounded A* is a visual itinerary only. Actual work, arrivals,
## housing, production and collision rules belong to the deterministic sim.
## Rebuild only when real plot types/coordinates change, never each frame.
func _refresh_route_grid() -> bool:
	var key:PackedStringArray=[]
	key.append(str(_bounds))
	for b:Dictionary in sim.buildings:
		if not String(b.type) in ["road","discovery"]:
			key.append("%d:%d:%d:%s"%[int(b.id),int(b.x),int(b.y),String(b.type)])
	var signature:="|".join(key)
	if signature==_route_key and _route_grid!=null:return false
	_route_key=signature
	# Existing prototype maps are bounded; a pathological legacy fixture
	# retains direct presentation motion rather than allocating a giant grid.
	if _bounds.x*_bounds.y>3200:
		_route_grid=null
		return true
	_route_grid=AStarGrid2D.new()
	_route_grid.region=Rect2i(Vector2i.ZERO,_bounds)
	_route_grid.cell_size=Vector2.ONE
	_route_grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_route_grid.update()
	for b:Dictionary in sim.buildings:
		var p:=Vector2i(int(b.x),int(b.y))
		if not String(b.type) in ["road","discovery"] and _route_grid.is_in_boundsv(p):
			_route_grid.set_point_solid(p,true)
	return true

func _nearest_clear_cell(at:Vector2)->Vector2i:
	var start:=Vector2i(clampi(roundi(at.x),0,_bounds.x-1),clampi(roundi(at.y),0,_bounds.y-1))
	if _route_grid==null or not _route_grid.is_point_solid(start):return start
	var best:=start
	var distance:=INF
	# Stable row-major tie break, at most 25 samples.
	for y in range(-2,3):
		for x in range(-2,3):
			var cell:=start+Vector2i(x,y)
			if not _route_grid.is_in_boundsv(cell) or _route_grid.is_point_solid(cell):continue
			var d:=at.distance_squared_to(Vector2(cell))
			if d<distance:
				best=cell
				distance=d
	return best

func _clear_standing_point(at:Vector2)->Vector2:
	var p:=Vector2(clampf(at.x,0,float(_bounds.x-1)),clampf(at.y,0,float(_bounds.y-1)))
	if _route_grid==null:return p
	var rounded:=Vector2i(p.round())
	if not _route_grid.is_point_solid(rounded):return p
	var cell:=_nearest_clear_cell(p)
	return Vector2(cell) if not _route_grid.is_point_solid(cell) else p

func _route_between(from:Vector2,goal:Vector2)->Array[Vector2]:
	var route:Array[Vector2]=[]
	if from.distance_to(goal)<=ARRIVAL_EPS:return route
	if _route_grid!=null:
		var start:=_nearest_clear_cell(from)
		var finish:=_nearest_clear_cell(goal)
		if not _route_grid.is_point_solid(start) and not _route_grid.is_point_solid(finish):
			var cells:=_route_grid.get_id_path(start,finish,false)
			if not cells.is_empty():
				# Keep the path's first cell when recovering a sprite spawned
				# inside a newly built plot. Normal open-cell starts stay smooth.
				if from.distance_to(Vector2(start))>.75:route.append(Vector2(start))
				for i in range(1,cells.size()):
					route.append(Vector2(cells[i]))
	# The final standing point retains each individual offset. If native A*
	# returns no path, keep visual progress rather than changing real work.
	if route.is_empty() or route[-1].distance_to(goal)>ARRIVAL_EPS:
		route.append(goal)
	return route

func _process(delta: float) -> void:
	if sim==null or time_speed==0 or not is_finite(delta) or delta<=0.0:
		return
	var elapsed:=minf(delta,.5)*float(time_speed)
	var moved:=false
	# Fixed-sized integration steps also make 30/60 Hz replays comparable.
	while elapsed>0.000001:
		var dt:=minf(elapsed,MOTION_STEP)
		elapsed-=dt
		_phase=fmod(_phase+dt*2.5,TAU)
		for id in _motion:
			if not _locations.has(id):continue
			var m:Dictionary=_motion[id]
			var route:Array=m.route
			var pos:Vector2=_locations[id]
			# Never snap near a waypoint before integrating movement: that
			# introduced an extra displacement beyond the speed cap.
			while not route.is_empty() and pos.distance_to(route[0])<=.000001:
				route.pop_front()
			if route.is_empty():
				if m.speed>0.0:moved=true
				m.speed=0.0
				if m.mode!=m.goal_mode:
					m.mode=m.goal_mode
					m.transition=0.0
					moved=true
				var old_transition:=float(m.transition)
				m.transition=move_toward(old_transition,1.0,dt*5.0)
				if old_transition!=float(m.transition) and not reduced_motion:moved=true
				_locations[id]=pos
				continue
			var remain:=pos.distance_to(route[0])
			for i in range(1,route.size()):remain+=(route[i-1] as Vector2).distance_to(route[i])
			# Brake slightly before the continuous stopping-distance bound, then
			# ease into the final stance rather than clipping a fast last frame.
			var desired:=minf(WALK_SPEED,minf(.85*sqrt(2.0*WALK_BRAKE*remain),5.5*remain))
			var old_speed:=float(m.speed)
			var next_speed:=move_toward(old_speed,desired,dt*(WALK_ACCEL if desired>old_speed else WALK_BRAKE))
			var travel:=minf(remain,(old_speed+next_speed)*.5*dt)
			if remain<=ARRIVAL_EPS and next_speed<=.10:
				travel=remain # final sub-centimetre presentation settle only
			var left:=travel
			while left>0.000001 and not route.is_empty():
				var to:Vector2=route[0]
				var direction:=pos.direction_to(to)
				var segment:=pos.distance_to(to)
				m.direction=direction
				if segment<=left:
					pos=route.pop_front()
					left-=segment
				else:
					pos+=direction*left
					left=0.0
			_locations[id]=pos
			m.phase=fmod(float(m.phase)+(travel-left)*TAU/.90,TAU)
			m.speed=0.0 if route.is_empty() else next_speed
			var mode:String=m.goal_mode if route.is_empty() else "walk"
			if mode!=m.mode:
				m.mode=mode
				m.transition=0.0
			m.transition=move_toward(float(m.transition),1.0,dt*5.0)
			moved=true
	if moved:queue_redraw()

func _motion_mode(id:int)->String:
	var m:Dictionary=_motion.get(id,{})
	return String(m.get("mode","idle"))

func _motion_pose(id:int)->Dictionary:
	var m:Dictionary=_motion.get(id,{})
	var mode:=String(m.get("mode","idle"))
	var speed:=clampf(float(m.get("speed",0.0))/WALK_SPEED,0.0,1.0)
	if reduced_motion or time_speed==0:
		return {"bob":0.0,"tilt":0.0,"mode":mode}
	# These are modest, pivoted paper cutout poses. Do not imply an
	# anatomical articulated gait or a new authored multi-frame sprite.
	var phase:=float(m.get("phase",0.0))
	var direction:Vector2=m.get("direction",Vector2.ZERO)
	var side:=signf(direction.x-direction.y)
	var bob:=sin(phase)*sin(phase)*1.8*speed if mode=="walk" else 0.0
	var tilt:=side*(.028+.018*sin(phase))*speed if mode=="walk" else (.025*float(m.get("transition",1.0)) if mode=="work" else 0.0)
	return {"bob":bob,"tilt":tilt,"mode":mode}

func _project(p: Vector2) -> Vector2:
	return _origin+Vector2((p.x-p.y)*_tw*.5,(p.x+p.y)*_tw*.25)

func _fit() -> void:
	# Use a readable neighborhood camera at 1x instead of shrinking a 24x20
	# settlement into a postage stamp. Zoom out to review all planned plots.
	_tw=clampf(size.y*.175,55.0,76.0)*zoom
	var projected_center:=Vector2((center_world.x-center_world.y)*_tw*.5,(center_world.x+center_world.y)*_tw*.25)
	_origin=size*.5+pan-projected_center

func _on_screen(p: Vector2,extra:=0.0) -> bool:
	return Rect2(Vector2(-extra,-extra),size+Vector2.ONE*extra*2.0).has_point(p)

func _visible_tiles(extra:float)->Rect2i:
	# Inverse-projected viewport corners bound tile iteration even when a
	# migrated world is tall; never scan its entire rectangular world per pose.
	var lower:=Vector2.INF
	var upper:=-Vector2.INF
	for p in [Vector2(-extra,-extra),Vector2(size.x+extra,-extra),Vector2(size.x+extra,size.y+extra),Vector2(-extra,size.y+extra)]:
		var world:=_unproject(p)
		lower=lower.min(world)
		upper=upper.max(world)
	var a:=Vector2i(clampi(floori(lower.x),0,_bounds.x),clampi(floori(lower.y),0,_bounds.y))
	var b:=Vector2i(clampi(ceili(upper.x)+1,0,_bounds.x),clampi(ceili(upper.y)+1,0,_bounds.y))
	return Rect2i(a,(b-a).max(Vector2i.ZERO))

func _diamond(p: Vector2, color: Color, border := Color(0,0,0,0)) -> void:
	var hw:=_tw*.5
	var hh:=_tw*.25
	var points:=PackedVector2Array([p+Vector2(0,-hh),p+Vector2(hw,0),p+Vector2(0,hh),p+Vector2(-hw,0)])
	draw_colored_polygon(points,color)
	if border.a>0:
		var closed:=points.duplicate()
		closed.append(points[0])
		draw_polyline(closed,border,1.0,true)

func _ellipse(center: Vector2,radii: Vector2,color: Color) -> void:
	var points:=PackedVector2Array()
	for i in 20:
		var a:=float(i)*TAU/20.0
		points.append(center+Vector2(cos(a),sin(a))*radii)
	draw_colored_polygon(points,color)

func _sprite(key: String,at: Vector2,height: float,tint:=Color.WHITE) -> bool:
	var tex: Texture2D=_textures.get(key)
	if tex==null:
		return false
	var width:=height*float(tex.get_width())/maxf(1.0,float(tex.get_height()))
	draw_texture_rect(tex,Rect2(at-Vector2(width*.5,height),Vector2(width,height)),false,tint)
	return true

func _request_label(id:String,text:String,at:Vector2,priority:int,important:=false)->void:
	if not _on_screen(at,18):return
	_label_requests.append({"id":id,"text":text,"anchor":at,"priority":priority,"important":important})

func _layout_labels(requests:Array[Dictionary],viewport:Vector2,safe_bounds:=Rect2(),occlusions:Array[Rect2]=[])->Array[Dictionary]:
	var full:=Rect2(Vector2.ZERO,viewport)
	var safe:=full.intersection(safe_bounds)
	if safe.size.x<80 or safe.size.y<80:safe=full
	var rows:=requests.duplicate()
	rows.sort_custom(func(a,b):
		if int(a.priority)==int(b.priority):return String(a.id)<String(b.id)
		return int(a.priority)>int(b.priority)
	)
	var result:Array[Dictionary]=[]
	var font:=ThemeDB.fallback_font
	for row:Dictionary in rows:
		var fsize:=14 if bool(row.important) else 12
		var text:=String(row.text).replace("\n"," ")
		var max_width:=maxf(20.0,safe.size.x-12)
		var w:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fsize).x+12.0
		if w>max_width:
			while text.length()>1 and font.get_string_size(text+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,fsize).x+12.0>max_width:
				text=text.left(text.length()-1)
			text+="…"
			w=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fsize).x+12.0
		var h:=float(fsize)+7.0
		var anchor:Vector2=row.anchor
		var desired:=anchor-Vector2(w*.5,0)
		var offsets:Array[Vector2]=[Vector2.ZERO,Vector2(0,h+4),Vector2(0,-h-4),Vector2(w*.45+8,0),Vector2(-w*.45-8,0),Vector2(w*.45+8,h+4),Vector2(-w*.45-8,h+4),Vector2(w*.45+8,-h-4),Vector2(-w*.45-8,-h-4),Vector2(0,2*h+8),Vector2(0,-2*h-8)]
		# Selected labels are allocated first. Lower-priority labels can be
		# omitted if every nearby slot is occupied; tap/inspect remains.
		for offset in offsets:
			if offset.length()>MAX_LABEL_OFFSET:continue
			var p:=desired+offset
			p.x=clampf(p.x,safe.position.x+4.0,maxf(safe.position.x+4.0,safe.end.x-w-4))
			p.y=clampf(p.y,safe.position.y+4.0,maxf(safe.position.y+4.0,safe.end.y-h-4))
			if p.distance_to(desired)>MAX_LABEL_OFFSET:continue
			var rect:=Rect2(p,Vector2(w,h))
			if rect.end.x>safe.end.x-3 or rect.end.y>safe.end.y-3:continue
			var clear:=true
			for hud:Rect2 in occlusions:
				if rect.grow(2.0).intersects(hud):
					clear=false
					break
			if not clear:continue
			for prior:Dictionary in result:
				if rect.grow(2.0).intersects(prior.rect):
					clear=false
					break
			if clear:
				result.append({"id":row.id,"text":text,"rect":rect,"anchor":anchor,"desired":desired,"font_size":fsize,"priority":row.priority,"important":row.important})
				break
	return result

func _draw_labels()->void:
	_label_rects=_layout_labels(_label_requests,size,_safe_area(),_label_occlusions)
	_hidden_label_count=_label_requests.size()-_label_rects.size()
	var font:=ThemeDB.fallback_font
	# Leader lines are kept behind labels and bounded to the local displacement.
	for label:Dictionary in _label_rects:
		var rect:Rect2=label.rect
		var desired:Vector2=label.desired
		if rect.position.distance_to(desired)>7.0:
			var anchor:Vector2=label.anchor
			var endpoint:=Vector2(clampf(anchor.x,rect.position.x,rect.end.x),clampf(anchor.y,rect.position.y,rect.end.y))
			draw_line(anchor,endpoint,Color(.18,.24,.17,.65),1.0,true)
	for label:Dictionary in _label_rects:
		var rect:Rect2=label.rect
		var fsize:=int(label.font_size)
		draw_rect(rect,Color(.20,.25,.20,.92))
		if bool(label.important):
			draw_rect(rect,Color("#e9ce8b"),false,1.0)
		draw_string(font,rect.position+Vector2(6,fsize+1),String(label.text),HORIZONTAL_ALIGNMENT_LEFT,-1,fsize,Color("#fff2d8"))

func _selected_caption(v:Dictionary)->String:
	var id:=int(v.id)
	var mode:=_motion_mode(id)
	if mode=="walk":
		return String(v.name)+" · "+("En camino" if language=="es" else "Walking")
	var state:=String(v.state)
	if language=="es":
		state=String({"Farming":"Cultivando","Foraging":"Recolectando","Gathering sticks":"Recolectando ramas","Milling grain":"Moliendo grano","Gathering wood":"Leñando","Crafting":"Fabricando","Trading":"Comerciando","Tending stores":"Cuidando reservas","Playing":"Jugando","Eating":"Comiendo","Sleeping":"Durmiendo","At home":"En casa","Recovering":"Recuperándose","Resting":"Descansando"}.get(state,state))
	return String(v.name)+" · "+state

func _building_key(kind: String) -> String:
	match kind:
		"mill": return "farm"
		"farm": return ""
		"workshop": return "workshop"
		"market": return "market" if _textures.has("market") else "granary"
		"granary": return "granary"
		"camp": return "camp"
		"well": return "well"
		"road","discovery":return ""
		"lumber": return "tree"
		_: return "house"

func _building_name(row: Dictionary) -> String:
	var kind:=String(row.type)
	var name:=String(row.get("name",kind.capitalize()))
	if language=="es":
		name={"farm":"Campos","workshop":"Taller","market":"Mercado","lumber":"Bosque","granary":"Granero","camp":"Campamento","house":"Casa","mill":"Molino","well":"Pozo","road":"Camino","discovery":"Hallazgo"}.get(kind,name)
	return name

func _tree_fallback(at: Vector2,height: float) -> void:
	draw_rect(Rect2(at-Vector2(height*.06,height*.39),Vector2(height*.12,height*.39)),Color("#7d6040"))
	for i in 3:
		var cx:=at.x+(float(i)-1.0)*height*.15
		draw_circle(Vector2(cx,at.y-height*.43-float(i%2)*height*.18),height*.26,Color("#66814d"),true,-1,true)

func _camp(at:Vector2,height:float) -> void:
	var cloth:=Color("#d7bb86")
	var a:=at-Vector2(height*.38,height*.08)
	var b:=at+Vector2(height*.38,-height*.08)
	var top:=at-Vector2(0,height*.63)
	draw_colored_polygon(PackedVector2Array([a,b,top]),cloth)
	draw_polyline(PackedVector2Array([a,top,b,a]),Color("#61543b"),2.0,true)
	draw_colored_polygon(PackedVector2Array([at-Vector2(height*.13,height*.08),at+Vector2(height*.13,-height*.08),at-Vector2(0,height*.35)]),Color("#766448"))
	draw_line(at+Vector2(-height*.37,3),at+Vector2(-height*.2,8),Color("#705238"),3,true)
	draw_line(at+Vector2(-height*.24,3),at+Vector2(-height*.36,8),Color("#705238"),3,true)
	draw_colored_polygon(PackedVector2Array([at+Vector2(-height*.32,4),at+Vector2(-height*.23,4),at+Vector2(-height*.25,-height*.16)]),Color("#d49c4a"))

func _level(row:Dictionary)->int:
	var level:=int(row.get("level",1))
	var kind:=String(row.type)
	if kind in ["granary","workshop","market"] and sim!=null:
		level+=int(sim.upgrade_levels.get(kind,0))
	return level

func _draw_building(row: Dictionary,at: Vector2,tint: Color) -> void:
	var kind:=String(row.type)
	var key:=_building_key(kind)
	var level:=_level(row)
	_ellipse(at+Vector2(0,1),Vector2(_tw*.45,_tw*.16),Color(0.17,.23,.12,.24))
	if int(row.id)==selected_building:
		draw_arc(at,_tw*.46,0,TAU,32,Color("#f0cb71"),3.0,true)
	var tall:=_tw*1.30 if kind!="lumber" else _tw*1.43
	if kind=="house" and level>1:
		# Real level two comfort/capacity upgrade: paper-cut stone footing
		# and stepped apron, no additional building or collision claim.
		var lip:=Vector2(0,_tw*.095)
		_diamond(at+lip,Color("#9b8f77")*tint,Color("#665a47")*tint)
		_diamond(at+lip-Vector2(0,_tw*.045),Color("#d9c8a2")*tint,Color("#988469")*tint)
	if kind=="camp":
		if not _sprite("camp",at,tall,tint):_camp(at,tall)
	elif kind=="road":
		# Actual built logistics segments retain a visible stone treatment
		# distinct from purely decorative worn walking lanes.
		_diamond(at,Color("#a5a28e"),Color("#777d6c"))
		_diamond(at+Vector2(0,-1),Color("#bbb69e"))
		for i in 4:
			draw_line(at+Vector2(-_tw*.32+float(i)*_tw*.17,-_tw*.06-float(i)*_tw*.03),at+Vector2(-_tw*.03+float(i)*_tw*.17,_tw*.08-float(i)*_tw*.03),Color("#8c8a77"),1.4,true)
		tall=_tw*.35
	elif kind=="discovery":
		draw_rect(Rect2(at-Vector2(_tw*.18,_tw*.22),Vector2(_tw*.36,_tw*.22)),Color("#9e7547"))
		draw_rect(Rect2(at-Vector2(_tw*.18,_tw*.22),Vector2(_tw*.36,_tw*.22)),Color("#695236"),false,2)
		draw_rect(Rect2(at-Vector2(_tw*.035,_tw*.14),Vector2(_tw*.07,_tw*.08)),Color("#e1bc62"))
		tall=_tw*.42
	elif kind=="farm":
		# A distinct actual crop plot: the original windmill sprite is reserved
		# for the built mill so an unbuilt production chain is never implied.
		var season:=String(sim.season)
		var soil:=Color("#967245") if season!="Winter" else Color("#938e76")
		_diamond(at,soil*tint,Color("#6d5637")*tint)
		if level>1:
			_diamond(at,Color("#b49a6b")*tint,Color("#544b32")*tint)
		var rows:=6 if level>1 else 4
		var crop:=Color("#cabd73")
		if season=="Spring":crop=Color("#aebc6d")
		elif season=="Autumn":crop=Color("#dfbc69")
		elif season=="Winter":crop=Color("#b4a372")
		for i in rows:
			# Isometric furrows in the actual existing field footprint.
			var local_y:=lerpf(-.34,.34,float(i)/float(rows-1))
			var start:=at+Vector2((-.34-local_y)*_tw*.5,(-.34+local_y)*_tw*.25)
			var finish:=at+Vector2((.34-local_y)*_tw*.5,(.34+local_y)*_tw*.25)
			draw_line(start,finish,Color("#775938")*tint,2.4,true)
			for j in (5 if level>1 else 4):
				var sprout:=start.lerp(finish,float(j)/float(4 if level>1 else 3))
				var stem_h:=_tw*(.034 if season=="Winter" else (.096 if level>1 else .072))
				draw_line(sprout,sprout-Vector2(1,stem_h),crop*tint,2.0,true)
				if season!="Winter" and level>1:
					draw_line(sprout-Vector2(0,stem_h*.4),sprout-Vector2(3,stem_h*.75),crop.darkened(.12)*tint,1.3,true)
		tall=_tw*.46
	elif not _sprite(key,at+Vector2(0,3),tall,tint):
		# Public code-only branch uses clear, purpose-specific native silhouettes.
		if kind=="lumber":
			_tree_fallback(at,tall)
		else:
			var a:=at-Vector2(_tw*.34,_tw*.70)
			draw_rect(Rect2(a,Vector2(_tw*.68,_tw*.68)),Color("#dbc9a1"))
			var roof:Color={"farm":Color("#a58a4c"),"market":Color("#7b9473"),"granary":Color("#a5684d"),"workshop":Color("#8c7770")}.get(kind,Color("#a26840"))
			draw_colored_polygon(PackedVector2Array([a+Vector2(-7,4),a+Vector2(_tw*.34,-_tw*.31),a+Vector2(_tw*.68+7,4)]),roof)
			draw_rect(Rect2(at-Vector2(_tw*.10,_tw*.32),Vector2(_tw*.20,_tw*.32)),Color("#887553"))
	# Only actual owned upgrade levels earn this small physical trim and badge.
	if level>1:
		draw_line(at+Vector2(-_tw*.27,2),at+Vector2(_tw*.27,2),Color("#d5ae62"),3.0,true)
	_building_hits.append({"id":int(row.id),"point":at-Vector2(0,tall*.44),"radius":maxf(19.0,tall*.43)})
# Small runtime garment variants derived only from the existing private
# approved cutouts. The original alpha, ink, skin and metal stay untouched.
# No new external asset files or per-frame image processing.
const CLOTH_HUES := [0.035,.25,.56,.79,.095]
const CLOTH_COLORS := [Color("#985944"),Color("#688052"),Color("#54758c"),Color("#88718a"),Color("#b18a53")]
var _resident_variants:Dictionary={}
var _wardrobe_pixels:Dictionary={}

func _prepare_resident_variants()->void:
	for key:String in ["villager","farmer"]:
		var texture:Texture2D=_textures.get(key)
		if texture==null:continue
		var original:=texture.get_image()
		if original==null or original.is_empty():continue
		if original.is_compressed() and original.decompress()!=OK:continue
		original.convert(Image.FORMAT_RGBA8)
		var mask:PackedVector2Array=[]
		for y in range(floori(original.get_height()*.45),ceili(original.get_height()*.735)):
			for x in range(floori(original.get_width()*.30),ceili(original.get_width()*.78)):
				var c:=original.get_pixel(x,y)
				# Vest pigment only. Deliberately exclude bright skin, cream
				# shirt, buckle, dark line work and all facial/hat pixels.
				if c.a>.75 and c.h<(.068 if key=="farmer" else .055) and c.s>.38 and c.v>.25 and c.v<.79:
					mask.append(Vector2(x,y))
		if mask.is_empty():continue
		_wardrobe_pixels[key]=mask.size()
		for palette in range(1,CLOTH_HUES.size()):
			var variant:=original.duplicate() as Image
			for p:Vector2 in mask:
				var c:=original.get_pixelv(Vector2i(p))
				var changed:=Color.from_hsv(CLOTH_HUES[palette],minf(.54,c.s*.81),clampf(c.v*(1.05 if palette==4 else .91),0.0,1.0),c.a)
				variant.set_pixelv(Vector2i(p),changed)
			_resident_variants[key+str(palette)]=ImageTexture.create_from_image(variant)

func _resident_style(v:Dictionary)->Dictionary:
	var id:=int(v.id)
	var age:=int(v.age)
	# No gender field exists in the sim; do not infer gender from names.
	# Small proportions and pigment distinguish actual age and identity.
	var variation:=float(posmod(id*7+int(v.household)*3,9)-4)*.012
	var height_scale:=clampf(.54+float(age)*.022,.54,.90) if age<18 else (0.94 if age>=65 else 1.0)
	height_scale+=variation
	var palette:=posmod(id*3+int(v.household)*5+_displayed_seed,5)
	var key:="farmer" if String(v.job)=="farmer" else "villager"
	if String(v.job)=="merchant":key="merchant"
	if String(v.job)=="woodcutter":key="woodcutter"
	var cue:=""
	match String(v.state):
		"Eating":cue="meal"
		"Sleeping":cue="rest"
		"Recovering":cue="recover"
		"Foraging":cue="leaf"
		"Gathering sticks":cue="sticks"
		"Crafting","Milling grain":cue="work"
	var m:Dictionary=_motion.get(id,{})
	var direction:Vector2=m.get("direction",Vector2.ZERO)
	var facing:float=1.0 if posmod(id,2)==0 else -1.0
	if absf(direction.x-direction.y)>.08:facing=signf(direction.x-direction.y)
	return {"key":key,"palette":palette,"height_scale":height_scale,"facing":facing,"cue":cue}
	
func _resident_texture(key:String,palette:int)->Texture2D:
	var variant:Texture2D=_resident_variants.get(key+str(palette))
	return variant if variant!=null else _textures.get(key)

func _cue_mark(cue:String,at:Vector2,scale:float)->void:
	# Small state-bound illustrated symbols, no real item, resource,
	# interaction or new simulation. Do not make a crowd of text badges.
	var ink:=Color("#4a4c39")
	var ochre:=Color("#b99a64")
	match cue:
		"meal":
			draw_colored_polygon(PackedVector2Array([at+Vector2(-5,-3)*scale,at+Vector2(5,-3)*scale,at+Vector2(3,1)*scale,at+Vector2(-3,1)*scale]),ochre)
			draw_line(at+Vector2(-5,-3)*scale,at+Vector2(5,-3)*scale,ink,1.3,true)
		"rest":
			draw_arc(at,4.2*scale,.85,TAU-.85,12,Color("#e0d6aa"),2.0,true)
		"recover":
			draw_line(at-Vector2(3,0)*scale,at+Vector2(3,0)*scale,Color("#dfcf99"),2.1,true)
			draw_line(at-Vector2(0,3)*scale,at+Vector2(0,3)*scale,Color("#dfcf99"),2.1,true)
		"leaf":
			draw_colored_polygon(PackedVector2Array([at,at+Vector2(-1,-5)*scale,at+Vector2(5,-7)*scale,at+Vector2(4,-2)*scale]),Color("#7b8748"))
			draw_line(at,at+Vector2(4,-5)*scale,ink,1.0,true)
		"sticks":
			draw_line(at+Vector2(-4,1)*scale,at+Vector2(4,-5)*scale,Color("#7c593b"),2.2,true)
			draw_line(at+Vector2(-4,-1)*scale,at+Vector2(4,1)*scale,ochre,2.0,true)
		"work":
			draw_line(at+Vector2(-3,1)*scale,at+Vector2(3,-5)*scale,ink,2.0,true)


func _draw_person(v: Dictionary,at: Vector2,tint: Color) -> void:
	var id:=int(v.id)
	var style:=_resident_style(v)
	var h:=_tw*.67*float(style.height_scale)
	var pose:=_motion_pose(id)
	var bob:=float(pose.bob)
	var tilt:=float(pose.tilt)
	var key:=String(style.key)
	_ellipse(at,Vector2(h*.26,h*.10),Color(.15,.18,.12,.28))
	if id==selected_id:
		draw_arc(at, h*.39,0,TAU,32,Color("#f4d18a"),2.5,true)
		draw_arc(at,h*.43,0,TAU,32,Color("#49664a"),1.0,true)
	# Mirrored paper silhouettes follow the actual travel direction. At
	# rest the neutral transform preserves characteristic ink and scale.
	draw_set_transform(at-Vector2(0,bob),tilt,Vector2(float(style.facing),1.0))
	var texture:=_resident_texture(key,int(style.palette))
	if texture!=null:
		var width:=h*float(texture.get_width())/maxf(1.0,float(texture.get_height()))
		draw_texture_rect(texture,Rect2(Vector2(-width*.5,-h),Vector2(width,h)),false,tint)
	else:
		draw_circle(-Vector2(0,h*.70),h*.15,Color("#f2d5ab")*tint,true,-1,true)
		draw_rect(Rect2(-Vector2(h*.18,h*.55),Vector2(h*.36,h*.48)),CLOTH_COLORS[int(style.palette)]*tint)
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
	# Only actual stationary scheduled activities get a low-key symbol.
	# Sparse repeated cues keep the village readable and never imply new
	# inventory, object interaction, fatigue physics or crafting effects.
	if String(pose.mode)!="walk" and String(style.cue)!="" and zoom>=.68 and (id==selected_id or posmod(id,3)==0):
		var cue_at:=at+Vector2(h*.43,-h*.18)
		if String(style.cue) in ["rest","recover"]:cue_at=at+Vector2(h*.32,-h*.92)
		_cue_mark(String(style.cue),cue_at,clampf(_tw/76.0,.65,1.2))
	_hits.append({"id":id,"point":at-Vector2(0,h*.43),"radius":maxf(18.0,h*.47)})

# Native lookdev is a deterministic presentation layer: continuous shared
# corner colors and hand-cut detail triangles, never a change to map rules.
const MEADOW := {
	"Spring":[Color("#a2b279"),Color("#829859"),Color("#c6bc83")],
	"Summer":[Color("#9bae72"),Color("#778e53"),Color("#c4b677")],
	"Autumn":[Color("#b8aa77"),Color("#92935b"),Color("#dbbf8a")],
	"Winter":[Color("#d4ded3"),Color("#b8c7c3"),Color("#f0ead7")],
}
var _lookdev_stats:Dictionary={}
var _lookdev_cells:Array[Dictionary]=[]
var _terrain_key:=""
var _terrain_trees:Dictionary={}
var _terrain_ground:Dictionary={}

func _terrain_hash(x:int,y:int,salt:int)->float:
	# Stable integer arithmetic; no sim RNG consumption.
	return float(posmod((x*73856093)^(y*19349663)^(_displayed_seed*83492791)^(salt*42831),104729))/104728.0

func _terrain_noise(p:Vector2,scale:float,salt:int)->float:
	var q:=p/scale
	var a:=Vector2i(floori(q.x),floori(q.y))
	var f:=q-Vector2(a)
	f=f*f*(Vector2(3,3)-2*f)
	var top:=lerpf(_terrain_hash(a.x,a.y,salt),_terrain_hash(a.x+1,a.y,salt),f.x)
	var bottom:=lerpf(_terrain_hash(a.x,a.y+1,salt),_terrain_hash(a.x+1,a.y+1,salt),f.x)
	return lerpf(top,bottom,f.y)

func _meadow_color(p:Vector2,season:String)->Color:
	var colors:Array=MEADOW.get(season,MEADOW.Spring)
	var broad:=_terrain_noise(p,5.2,19)
	var fine:=_terrain_noise(p,2.0,71)
	var c:Color=(colors[0] as Color).lerp(colors[1],smoothstep(.38,.83,broad)*.74)
	c=c.lerp(colors[2],smoothstep(.65,.15,broad)*.62)
	return c.lerp(colors[2],fine*.09)

func _environment_layout(occupied:Dictionary,roads:Dictionary,planned:Dictionary)->void:
	var signature:=str(_displayed_seed)+":"+str(_bounds)+":"+str(occupied.keys())+":"+str(roads.keys())+":"+str(planned.keys())
	if signature==_terrain_key:return
	_terrain_key=signature
	_terrain_trees.clear()
	_terrain_ground.clear()
	# Cache an intentionally bounded full map; huge invalid/migrated geometry
	# keeps its safe continuous ground and roads without new decor allocation.
	if _bounds.x*_bounds.y>3200:return
	var candidates:Array[Dictionary]=[]
	for y in _bounds.y:
		for x in _bounds.x:
			var cell:=Vector2i(x,y)
			if occupied.has(cell) or roads.has(cell) or planned.has(cell):continue
			var edge:=mini(mini(x,_bounds.x-1-x),mini(y,_bounds.y-1-y))
			var patch:=_terrain_noise(Vector2(cell),4.2,103)
			var small:=_terrain_hash(x,y,113)
			var ground_clear:=true
			for b in occupied:
				if (b as Vector2i).distance_to(cell)<1.35:ground_clear=false;break
			if ground_clear:
				for b in planned:
					if (b as Vector2i).distance_to(cell)<1.25:ground_clear=false;break
			if ground_clear and (small<.48 or (patch>.63 and small<.78)):
				_terrain_ground[cell]={"style":"stone" if small<.1 else ("flower" if small>.34 and small<.43 else "grass"),"offset":Vector2(_terrain_hash(x,y,116)-.5,_terrain_hash(x,y,117)-.5)*.45,"r":small}
			# Forests gather near edges in natural pockets rather than a
			# tile-wide random scatter. Keep all exact planned sites clear.
			if edge>4 or patch<.45 or small>.67:continue
			var clear:=true
			for b in occupied:
				if (b as Vector2i).distance_to(cell)<2.25:clear=false;break
			if not clear:continue
			for b in planned:
				if (b as Vector2i).distance_to(cell)<1.85:clear=false;break
			if not clear:continue
			candidates.append({"cell":cell,"score":patch*.8+small*.2})
	candidates.sort_custom(func(a,b):return float(a.score)>float(b.score))
	for row:Dictionary in candidates:
		var cell:Vector2i=row.cell
		if _terrain_trees.size()>=28:break
		# Spacing keeps the inherited paper silhouettes distinct and
		# avoids a merged wall of foliage on the camera foreground.
		var clear:=true
		for other in _terrain_trees:
			if (other as Vector2i).distance_to(cell)<1.42:clear=false;break
		if not clear:continue
		_terrain_trees[cell]={"scale":.83+_terrain_hash(cell.x,cell.y,147)*.36,"pine":_terrain_hash(cell.x,cell.y,153)<.42,"shade":_terrain_hash(cell.x,cell.y,161)}
		_terrain_ground.erase(cell)
	# A handful of authentic small paper-cut accents reuse the studio
	# silhouettes where available. Their native geometry fallback remains a
	# grass/stone patch; these are decorative, not harvestable entities.
	var props:=0
	for cell:Vector2i in _terrain_ground:
		if props>=6:break
		var row:Dictionary=_terrain_ground[cell]
		if String(row.style)!="stone":continue
		var near_wood:=false
		for tree in _terrain_trees:
			if (tree as Vector2i).distance_to(cell)<2.1:near_wood=true;break
		if not near_wood:continue
		row.prop="terrain_stump" if props%3==0 else "terrain_rocks"
		props+=1

func _lookdev_fingerprint()->String:
	return str(_terrain_trees)+str(_terrain_ground)

func _batch_polygon(batch:Dictionary,points:PackedVector2Array,color:Color)->void:
	if points.size()<3:return
	var begin:int=batch.vertices.size()
	for p in points:
		batch.vertices.append(p)
		batch.colors.append(color)
	for i in range(1,points.size()-1):
		batch.indices.append(begin)
		batch.indices.append(begin+i)
		batch.indices.append(begin+i+1)

func _batch_draw(batch:Dictionary)->void:
	if not batch.indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),batch.indices,batch.vertices,batch.colors)

func _new_batch()->Dictionary:
	return {"vertices":PackedVector2Array(),"colors":PackedColorArray(),"indices":PackedInt32Array()}

func _path_tile(batch:Dictionary,cell:Vector2i,roads:Dictionary,radius:float,color:Color)->void:
	# Rounded worn lane shoulder and interior. Same width at shared
	# midpoint; visually joins actual presentation-route neighbors.
	var center:=Vector2(cell)
	var points:=PackedVector2Array()
	for i in 10:
		var angle:=float(i)*TAU/10.0
		points.append(_project(center+Vector2(cos(angle),sin(angle))*radius))
	_batch_polygon(batch,points,color)
	for direction:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		if not roads.has(cell+direction):continue
		var end:=center+Vector2(direction)*.5
		var side:=Vector2(-direction.y,direction.x)*radius
		_batch_polygon(batch,PackedVector2Array([_project(center+side),_project(end+side),_project(end-side),_project(center-side)]),color)

func _grass_detail(batch:Dictionary,cell:Vector2i,row:Dictionary,season:String,dim:Color)->void:
	var at:=_project(Vector2(cell)+(row.offset as Vector2))
	var h:=_tw*(.104+.035*float(row.r))
	var w:=_tw*.052
	if String(row.style)=="stone":
		var stone:=Color("#91977f") if season!="Winter" else Color("#a5b1ac")
		_batch_polygon(batch,PackedVector2Array([at+Vector2(-w*1.7,1),at+Vector2(-w*.3,-h*.48),at+Vector2(w*.8,-h*.6),at+Vector2(w*1.9,0),at+Vector2(0,h*.30)]),stone*dim)
		_batch_polygon(batch,PackedVector2Array([at+Vector2(-w*1.7,1),at+Vector2(-w*.3,-h*.48),at+Vector2(w*.8,-h*.6),at+Vector2(w*.1,0)]),stone.lightened(.16)*dim)
		return
	var shade:=Color("#667d48") if season!="Winter" else Color("#96a69a")
	if season=="Autumn":shade=Color("#867b4b")
	for blade in 3:
		var base:=at+Vector2((blade-1)*w,.3*blade)
		var tip:=base+Vector2((blade-1)*w*.7,-h*(.7+.15*float(blade%2)))
		_batch_polygon(batch,PackedVector2Array([base-Vector2(w*.35,0),tip,base+Vector2(w*.35,0)]),shade.lerp(Color("#d7d8a0"),float(blade)*.09)*dim)
	if String(row.style)=="flower" and season in ["Spring","Summer"]:
		var petal:=Color("#e4c887") if float(row.r)>.38 else Color("#eee0b9")
		var tip:=at+Vector2(w*.2,-h*.85)
		_batch_polygon(batch,PackedVector2Array([tip+Vector2(0,-w*.6),tip+Vector2(w*.55,0),tip+Vector2(0,w*.6),tip+Vector2(-w*.55,0)]),petal*dim)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#e1e5ca"))
	if sim==null or size.x<30 or size.y<30:
		return
	_fit()
	_hits.clear()
	_building_hits.clear()
	_site_hits.clear()
	_label_requests.clear()
	_label_rects.clear()
	_hidden_label_count=0
	var season:String=sim.season
	var dim:=Color(.81,.86,.94) if float(sim.hour)<7 or float(sim.hour)>=20 else Color.WHITE
	var first:=_project(Vector2.ZERO)
	var last:=_project(Vector2(_bounds.x-1,_bounds.y-1))
	var corners:=PackedVector2Array([first+Vector2(0,-_tw*.25),_project(Vector2(_bounds.x-1,0))+Vector2(_tw*.5,0),last+Vector2(0,_tw*.25),_project(Vector2(0,_bounds.y-1))+Vector2(-_tw*.5,0)])
	var shadow:=PackedVector2Array()
	for p in corners:shadow.append(p+Vector2(0,9))
	draw_colored_polygon(shadow,Color("#a7b394"))
	# Small layered paper-board cut edges, not a new terrain elevation.
	var lip:=Vector2(0,clampf(_tw*.12,3.0,8.0))
	var edge_light:=Color("#a8a171") if season!="Winter" else Color("#b6c3bd")
	var edge_dark:=Color("#879667") if season!="Winter" else Color("#a4b6af")
	draw_colored_polygon(PackedVector2Array([corners[1],corners[2],corners[2]+lip,corners[1]+lip]),edge_dark*dim)
	draw_colored_polygon(PackedVector2Array([corners[2],corners[3],corners[3]+lip,corners[2]+lip]),edge_light*dim)
	var occupied:={}
	var roads:={}
	var planned:={}
	for site:Dictionary in _sites:
		planned[Vector2i(int(site.x),int(site.y))]=site
	var hub:=Vector2i(10,10)
	if not sim.buildings.any(func(b):return b.type=="camp"):hub=Vector2i(7,5)
	for b:Dictionary in sim.buildings:
		var bx:=int(b.x)
		var by:=int(b.y)
		occupied[Vector2i(bx,by)]=true
		# Paths are presentation, not extra production or collision rules.
		for y in range(mini(by,hub.y),maxi(by,hub.y)+1):roads[Vector2i(bx,y)]=true
		for x in range(mini(bx,hub.x),maxi(bx,hub.x)+1):roads[Vector2i(x,hub.y)]=true
	var region:=_visible_tiles(_tw*1.5)
	var ground_points:=PackedVector2Array()
	var ground_colors:=PackedColorArray()
	var ground_indices:=PackedInt32Array()
	var shoulder:=_new_batch()
	var lane:=_new_batch()
	var details:=_new_batch()
	_environment_layout(occupied,roads,planned)
	_lookdev_stats={"ground_tiles":0,"detail_triangles":0,"trees":0,"invalid_details":0,"shared_corner_mismatches":0}
	_lookdev_cells.clear()
	var corners_seen:Dictionary={}
	var shown_plots:Array[Dictionary]=[]
	for y in range(region.position.y,region.end.y):
		for x in range(region.position.x,region.end.x):
			var p:=_project(Vector2(x,y))
			if not _on_screen(p,_tw):continue
			var cell:=Vector2i(x,y)
			var begin:=ground_points.size()
			# Adjacent cells share the exact same sampled world vertices,
			# removing the geometric checkerboard without a shader/texture.
			for offset:Vector2 in [Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(.5,.5),Vector2(-.5,.5)]:
				var world:=Vector2(cell)+offset
				var color:=_meadow_color(world,season)*dim
				ground_points.append(_project(world))
				ground_colors.append(color)
				var key:=Vector2i(world*2.0)
				if corners_seen.has(key) and corners_seen[key]!=color:_lookdev_stats.shared_corner_mismatches+=1
				corners_seen[key]=color
			for index in [0,1,2,0,2,3]:ground_indices.append(begin+index)
			_lookdev_stats.ground_tiles+=1
			if roads.has(cell):
				var path_edge:=Color("#a39775") if season!="Winter" else Color("#a3b0a7")
				var path_color:=Color("#cbbb97") if season!="Winter" else Color("#bec8bb")
				_path_tile(shoulder,cell,roads,.37,path_edge*dim)
				_path_tile(lane,cell,roads,.29,path_color*dim)
			if _terrain_ground.has(cell):
				if occupied.has(cell) or roads.has(cell) or planned.has(cell):_lookdev_stats.invalid_details+=1
				_grass_detail(details,cell,_terrain_ground[cell],season,dim)
				_lookdev_cells.append({"cell":cell,"type":"ground"})
			if planned.has(cell) and _plot_markers:
				shown_plots.append({"site":planned[cell],"point":p})
	# Four bounded native batches, no additional scene nodes. The base
	# also supplies continuous daylight/seasonal color to all terrain.
	if not ground_indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),ground_indices,ground_points,ground_colors)
	_batch_draw(shoulder)
	_batch_draw(lane)
	_batch_draw(details)
	# Small below-foot accents are painted before plot/building markers
	# and have no hit targets or gameplay flags.
	var prop_count:=0
	for cell:Vector2i in _terrain_ground:
		var row:Dictionary=_terrain_ground[cell]
		if not row.has("prop"):continue
		var at:=_project(Vector2(cell)+(row.offset as Vector2))
		if not _on_screen(at,_tw):continue
		if _sprite(String(row.prop),at,_tw*.25,dim):prop_count+=1
	_lookdev_stats.props=prop_count
	_lookdev_stats.detail_triangles=(shoulder.indices.size()+lane.indices.size()+details.indices.size())/3
	for item in shown_plots:
		var site:Dictionary=item.site
		var p:Vector2=item.point
		var active:=String(site.id)==selected_site
		var outline:=Color("#f6de9d") if active else Color(.32,.42,.26,.5)
		_diamond(p,Color(0.96,.85,.62,.43) if active else Color(.94,.94,.75,.16),outline)
		draw_line(p+Vector2(-_tw*.09,0),p+Vector2(_tw*.09,0),outline,2.0,true)
		draw_line(p+Vector2(0,-_tw*.07),p+Vector2(0,_tw*.07),outline,2.0,true)
		_site_hits.append({"id":String(site.id),"point":p,"radius":maxf(14.0,_tw*.38)})
		if active:
			var plot_title:=String(site.title)
			if language=="es":plot_title=String({"house":"Casa","farm":"Campo","lumber":"Bosque","workshop":"Taller","market":"Mercado","granary":"Granero","mill":"Molino","well":"Pozo","road":"Camino","scout":"Explorar"}.get(String(site.type),plot_title))
			_request_label("site_"+String(site.id),plot_title,p+Vector2(0,-_tw*.35),90,true)
	var items:Array[Dictionary]=[]
	# The deterministic woodland layout is cached across redraws. Depth
	# sorting and the original exact rendering/hit paths remain unchanged.
	for cell:Vector2i in _terrain_trees:
		var at:=_project(Vector2(cell))
		if not _on_screen(at,_tw*1.5):continue
		if occupied.has(cell) or roads.has(cell) or planned.has(cell):_lookdev_stats.invalid_details+=1
		var row:Dictionary=_terrain_trees[cell]
		items.append({"depth":at.y,"kind":"tree","at":at,"row":row})
		_lookdev_stats.trees+=1
		_lookdev_cells.append({"cell":cell,"type":"tree"})
	for b:Dictionary in sim.buildings:
		var at:=_project(Vector2(float(b.x),float(b.y)))
		if _on_screen(at,_tw*1.65):items.append({"depth":at.y,"kind":"building","at":at,"row":b})
	for v:Dictionary in sim.villagers:
		var id:=int(v.id)
		if not bool(v.alive) or not _locations.has(id):continue
		var at:=_project(_locations[id])
		if _on_screen(at,_tw):items.append({"depth":at.y+.1,"kind":"person","at":at,"row":v})
	items.sort_custom(func(a,b):return float(a.depth)<float(b.depth))
	for item:Dictionary in items:
		match item.kind:
			"tree":
				var scale:=float(item.row.scale)
				var tree_height:=_tw*1.30*scale
				var tree_dim:=dim.lerp(Color("#d0b286"),.26 if season=="Autumn" else 0.0)
				if season=="Winter":tree_dim=tree_dim.lerp(Color("#c9d4ce"),.40)
				tree_dim=tree_dim.lerp(Color("#b9c49c"),float(item.row.shade)*.20)
				_ellipse(item.at,Vector2(_tw*.34*scale,_tw*.12*scale),Color(.19,.24,.14,.22))
				var tree_key:="terrain_pine" if bool(item.row.pine) and _textures.has("terrain_pine") else "tree"
				if not _sprite(tree_key,item.at,tree_height,tree_dim):_tree_fallback(item.at,tree_height*.85)
			"building":
				_draw_building(item.row,item.at,dim)
				if item.row.type!="house" or int(item.row.id)==selected_building or _level(item.row)>1:
					var label:=_building_name(item.row)
					if _level(item.row)>1:label+=" · "+("Nv." if language=="es" else "Lv.")+str(_level(item.row))
					var important:=int(item.row.id)==selected_building
					var priority:=95 if important else (34 if String(item.row.type) in ["road","discovery"] else 60)
					_request_label("building_%d"%int(item.row.id),label,item.at+Vector2(0,8),priority,important)
			"person":
				_draw_person(item.row,item.at,dim)
				if int(item.row.id)==selected_id:
					_request_label("person_%d"%int(item.row.id),_selected_caption(item.row),item.at-Vector2(0,_tw*.69+23),100,true)
	_draw_labels()
	if _asset_count==0:
		draw_string(ThemeDB.fallback_font,Vector2(12,size.y-10),"GEOMETRY PREVIEW" if language=="en" else "VISTA GEOMÉTRICA",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#544535"))

func _tap(at:Vector2) -> void:
	var nearest:=-1
	var best:=INF
	for hit:Dictionary in _hits:
		var distance:float=at.distance_to(hit.point)
		if distance<float(hit.radius) and distance<best:
			best=distance
			nearest=int(hit.id)
	if nearest>=0:
		selected_id=nearest
		villager_selected.emit(nearest)
		queue_redraw()
		return
	for hit:Dictionary in _site_hits:
		if at.distance_to(hit.point)<float(hit.radius):
			selected_site=String(hit.id)
			site_selected.emit(selected_site)
			queue_redraw()
			return
	nearest=-1
	best=INF
	for hit:Dictionary in _building_hits:
		var distance:float=at.distance_to(hit.point)
		if distance<float(hit.radius) and distance<best:
			best=distance
			nearest=int(hit.id)
	if nearest>=0:
		selected_building=nearest
		building_selected.emit(nearest)
		queue_redraw()

func _gui_input(event:InputEvent) -> void:
	if event is InputEventScreenTouch:
		_last_touch_ms=Time.get_ticks_msec()
		if event.pressed:
			_touches[event.index]=event.position
			if _touches.size()==1:
				_tap_start=event.position
				_touch_drag=false
				_multi_touch=false
			else:
				_multi_touch=true
				_touch_drag=true
		else:
			# Release from a finger that began on a floating control must
			# never act as a map tap or complete another finger's drag.
			if not _touches.has(event.index):return
			var was_single:=_touches.size()==1
			_touches.erase(event.index)
			if was_single and not _touch_drag and not _multi_touch:_tap(event.position)
			if _touches.is_empty():
				_touch_drag=false
				_multi_touch=false
		accept_event()
		return
	if event is InputEventScreenDrag:
		_last_touch_ms=Time.get_ticks_msec()
		if not _touches.has(event.index):return
		var old:Vector2=_touches[event.index]
		if _touches.size()>=2:
			var ids:=_touches.keys()
			var other:Vector2=_touches[ids[1] if ids[0]==event.index else ids[0]]
			var old_dist:=old.distance_to(other)
			var new_dist:float=event.position.distance_to(other)
			var previous_mid:Vector2=(old+other)*.5
			var current_mid:Vector2=(event.position+other)*.5
			_touches[event.index]=event.position
			if old_dist>8.0:_zoom_at(previous_mid,zoom*new_dist/old_dist)
			_pan_by(current_mid-previous_mid)
			_touch_drag=true
		else:
			_touches[event.index]=event.position
			if not _touch_drag and event.position.distance_to(_tap_start)>8.0:
				_touch_drag=true
				_pan_by(event.position-_tap_start)
			elif _touch_drag:_pan_by(event.position-old)
		accept_event()
		return
	if Time.get_ticks_msec()-_last_touch_ms<150:return # emulated mouse duplicate
	if event is InputEventMagnifyGesture:
		_zoom_at(event.position,zoom*event.factor)
		accept_event()
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom_at(event.position,zoom*(1.16 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.16))
			accept_event()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				_mouse_down=true
				_mouse_drag=false
				_tap_start=event.position
				_mouse_at=event.position
			else:
				if _mouse_down and not _mouse_drag:_tap(event.position)
				_mouse_down=false
			accept_event()
	elif event is InputEventMouseMotion and _mouse_down:
		var old:=_mouse_at
		_mouse_at=event.position
		if not _mouse_drag and event.position.distance_to(_tap_start)>8.0:
			_mouse_drag=true
			_pan_by(event.position-_tap_start)
		elif _mouse_drag:_pan_by(event.position-old)
		accept_event()
