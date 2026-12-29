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
const SEASON_GRASS := {"Spring":[Color("#9eaf73"),Color("#aab77d"),Color("#a4b479")],"Summer":[Color("#839d60"),Color("#94a96b"),Color("#8aa163")],"Autumn":[Color("#b6a06d"),Color("#c4b17b"),Color("#b5ad77")],"Winter":[Color("#dce3df"),Color("#ccd9d7"),Color("#d4dedb")]}
var sim
var selected_id := 0
var time_speed := 1
var language := "en"
var _textures := {}
var _locations := {}
var _targets := {}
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
	resized.connect(queue_redraw)

func set_simulation(value) -> void:
	sim = value
	_displayed_seed = int(sim.seed)
	_locations.clear()
	_targets.clear()
	_sites.clear()
	selected_building=-1
	selected_site=""
	pan=Vector2.ZERO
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

func sync_people(reset := false) -> void:
	if sim == null:
		return
	_sync_bounds()
	var valid := {}
	for v: Dictionary in sim.villagers:
		var id := int(v.id)
		if not bool(v.alive):
			_locations.erase(id)
			_targets.erase(id)
			continue
		valid[id] = true
		var home := Vector2(float(v.get("home_x",1)),float(v.get("home_y",1)))
		var household := int(v.household)
		# Prefer the canonical household building rather than relying on saved
		# derived coordinates. Actual job and time-driven state determine work.
		if household >= 0 and household < sim.households.size():
			var h: Dictionary=sim.households[household]
			var home_id:=int(h.get("home",household))
			if home_id>=0 and home_id<sim.buildings.size():
				var b: Dictionary=sim.buildings[home_id]
				home=Vector2(float(b.x),float(b.y))
		var target:=home
		if v.state in WORK_STATES and WORK_TYPES.has(v.job):
			var kind: String=WORK_TYPES[v.job]
			for b: Dictionary in sim.buildings:
				if b.type==kind:
					target=Vector2(float(b.x),float(b.y))
					break
		# Small individual walking/standing offsets make family/work groups
		# selectable without changing production, occupation or resource state.
		var theta:=float(posmod(id*5,17))*TAU/17.0
		# Spread work groups and camp settlers across walkable visual approaches.
		# This is presentation spacing, not a second simulation/grid rule.
		var radius:=.59+float(posmod(id,4))*.20
		if household>=0 and household<sim.households.size() and int(sim.households[household].get("home",-1))<0:
			radius=1.0+float(posmod(id,4))*.40
		if v.state=="Playing":
			theta+=float(sim.day%7)*.2
			radius+=.2
		target+=Vector2(cos(theta),sin(theta))*radius+Vector2(.28,.35)
		_targets[id]=target
		if reset or not _locations.has(id):
			_locations[id]=home+Vector2(cos(theta),sin(theta))*radius+Vector2(.28,.35)
	for id in _locations.keys():
		if not valid.has(id):
			_locations.erase(id)
			_targets.erase(id)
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

func focus_world(at: Vector2,focus_zoom: float=0.0) -> void:
	center_world=at
	pan=Vector2.ZERO
	if focus_zoom>0:
		zoom=clampf(focus_zoom,.45,2.0)
	_fit()
	_clamp_pan()
	zoom_changed.emit(zoom)
	queue_redraw()

func zoom_by(factor: float) -> void:
	if factor>0:
		_zoom_at(size*.5,zoom*factor)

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
	var at:=_unproject(size*.5)
	var bounded:=Vector2(clampf(at.x,-.5,float(_bounds.x)-.5),clampf(at.y,-.5,float(_bounds.y)-.5))
	pan+=size*.5-_project(bounded)
	_fit()

func _process(delta: float) -> void:
	if sim==null or time_speed==0:
		return
	_phase=fmod(_phase+delta*7.0,TAU)
	var moved:=false
	var stride:=float(time_speed)*1.65
	for id in _targets:
		if _locations.has(id):
			var old: Vector2=_locations[id]
			var destination: Vector2=_targets[id]
			if old.distance_squared_to(destination)>.00001:
				_locations[id]=old.move_toward(destination,delta*stride)
				moved=true
	if moved:
		queue_redraw()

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

func _caption(text: String,at: Vector2,small := false) -> void:
	var font:=ThemeDB.fallback_font
	var fsize:=12 if small else 15
	var w:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fsize).x+12.0
	var rect:=Rect2(at-Vector2(w*.5,0),Vector2(w,float(fsize)+7))
	draw_rect(rect,Color(0.20,0.25,0.20,.86))
	draw_string(font,rect.position+Vector2(6,fsize+1),text,HORIZONTAL_ALIGNMENT_LEFT,-1,fsize,Color("#fff2d8"))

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
	if kind=="camp":
		if not _sprite("camp",at,tall,tint):_camp(at,tall)
	elif kind=="road":
		_diamond(at,Color("#a6a395"),Color("#797c70"))
		for i in 4:
			draw_line(at+Vector2(-_tw*.32+float(i)*_tw*.17,-_tw*.06-float(i)*_tw*.03),at+Vector2(-_tw*.03+float(i)*_tw*.17,_tw*.08-float(i)*_tw*.03),Color("#767b70"),2,true)
		tall=_tw*.35
	elif kind=="discovery":
		draw_rect(Rect2(at-Vector2(_tw*.18,_tw*.22),Vector2(_tw*.36,_tw*.22)),Color("#9e7547"))
		draw_rect(Rect2(at-Vector2(_tw*.18,_tw*.22),Vector2(_tw*.36,_tw*.22)),Color("#695236"),false,2)
		draw_rect(Rect2(at-Vector2(_tw*.035,_tw*.14),Vector2(_tw*.07,_tw*.08)),Color("#e1bc62"))
		tall=_tw*.42
	elif kind=="farm":
		# A distinct actual crop plot: the original windmill sprite is reserved
		# for the built mill so an unbuilt production chain is never implied.
		_diamond(at,Color("#a17d47"),Color("#785b39"))
		for i in 5:
			var start:=at+Vector2(-_tw*.36+float(i)*_tw*.14,-_tw*.04-float(i)*_tw*.035)
			var finish:=start+Vector2(_tw*.29,_tw*.145)
			draw_line(start,finish,Color("#7f5c38"),2.5,true)
			for j in 4:
				var sprout:=start.lerp(finish,float(j)/3.0)
				draw_line(sprout,sprout-Vector2(1,_tw*.075),Color("#d9c477"),2.0,true)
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
func _draw_person(v: Dictionary,at: Vector2,tint: Color) -> void:
	var id:=int(v.id)
	var child:=int(v.age)<18
	var h:=_tw*(.67 if not child else .50)
	var moving: bool=_targets.has(id) and (_locations[id] as Vector2).distance_squared_to(_targets[id])>.01
	var bob:=absf(sin(_phase+float(id)*1.1))*2.0 if moving and time_speed>0 and not reduced_motion else 0.0
	var key: String="farmer" if v.job=="farmer" else "villager"
	if v.job=="merchant" and _textures.has("merchant"): key="merchant"
	if v.job=="woodcutter" and _textures.has("woodcutter"): key="woodcutter"
	_ellipse(at,Vector2(h*.26,h*.10),Color(.15,.18,.12,.28))
	if id==selected_id:
		draw_arc(at, h*.39,0,TAU,32,Color("#f4d18a"),2.5,true)
		draw_arc(at,h*.43,0,TAU,32,Color("#49664a"),1.0,true)
	if not _sprite(key,at-Vector2(0,bob),h,tint):
		draw_circle(at-Vector2(0,h*.70+bob),h*.15,Color("#f2d5ab"),true,-1,true)
		draw_rect(Rect2(at-Vector2(h*.18,h*.55+bob),Vector2(h*.36,h*.48)),Color("#8a9a69"))
	_hits.append({"id":id,"point":at-Vector2(0,h*.43),"radius":maxf(18.0,h*.47)})

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#e1e5ca"))
	if sim==null or size.x<30 or size.y<30:
		return
	_fit()
	_hits.clear()
	_building_hits.clear()
	_site_hits.clear()
	var palette: Array=SEASON_GRASS.get(sim.season,SEASON_GRASS.Spring)
	var dim:=Color(.81,.86,.94) if float(sim.hour)<7 or float(sim.hour)>=20 else Color.WHITE
	var first:=_project(Vector2.ZERO)
	var last:=_project(Vector2(_bounds.x-1,_bounds.y-1))
	var corners:=PackedVector2Array([first+Vector2(0,-_tw*.25),_project(Vector2(_bounds.x-1,0))+Vector2(_tw*.5,0),last+Vector2(0,_tw*.25),_project(Vector2(0,_bounds.y-1))+Vector2(-_tw*.5,0)])
	var shadow:=PackedVector2Array()
	for p in corners:shadow.append(p+Vector2(0,8))
	draw_colored_polygon(shadow,Color("#b5c093"))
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
	var ground_lines:=PackedVector2Array()
	var shown_plots:Array[Dictionary]=[]
	for y in range(region.position.y,region.end.y):
		for x in range(region.position.x,region.end.x):
			var p:=_project(Vector2(x,y))
			if not _on_screen(p,_tw):continue
			var c:Color=palette[posmod(x*29+y*47+_displayed_seed*3,3)]
			var cell:=Vector2i(x,y)
			if roads.has(cell):c=Color("#c8b18a") if sim.season!="Winter" else Color("#bdc4b4")
			var corners2:=PackedVector2Array([p+Vector2(0,-_tw*.25),p+Vector2(_tw*.5,0),p+Vector2(0,_tw*.25),p+Vector2(-_tw*.5,0)])
			var begin:=ground_points.size()
			for point in corners2:
				ground_points.append(point)
				ground_colors.append(c*dim)
			for index in [0,1,2,0,2,3]:ground_indices.append(begin+index)
			# Two edges per tile; adjoining tiles share the other edges.
			ground_lines.append(corners2[0]);ground_lines.append(corners2[1])
			ground_lines.append(corners2[1]);ground_lines.append(corners2[2])
			if planned.has(cell) and _plot_markers:
				shown_plots.append({"site":planned[cell],"point":p})
	# One native indexed CanvasItem submission for all visible colored
	# diamonds, one line batch for seams. No extra per-tile scene nodes.
	if not ground_indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),ground_indices,ground_points,ground_colors)
	if not ground_lines.is_empty():
		draw_multiline(ground_lines,Color(.32,.38,.24,.09),1.0,true)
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
			_caption(plot_title,p+Vector2(0,-_tw*.35),true)
	var items:Array[Dictionary]=[]
	# Sparse woodland with no obscuring trees directly around camp/worksites.
	for y in range(region.position.y,region.end.y):
		for x in range(region.position.x,region.end.x):
			var cell:=Vector2i(x,y)
			var at:=_project(Vector2(x,y))
			if not _on_screen(at,_tw*1.5) or occupied.has(cell) or roads.has(cell) or planned.has(cell):continue
			if posmod((x*73856093)^(y*19349663)^(_displayed_seed*83492791),17)!=0:continue
			var clear:=true
			for b in occupied:
				if (b as Vector2i).distance_to(cell)<2.25:clear=false;break
			if not clear:continue
			for site_cell in planned:
				if (site_cell as Vector2i).distance_to(cell)<1.6:clear=false;break
			if clear:items.append({"depth":at.y,"kind":"tree","at":at})
	for b:Dictionary in sim.buildings:
		var at:=_project(Vector2(float(b.x),float(b.y)))
		if _on_screen(at,_tw*1.65):items.append({"depth":at.y,"kind":"building","at":at,"row":b})
	for v:Dictionary in sim.villagers:
		var id:=int(v.id)
		if not bool(v.alive) or not _locations.has(id):continue
		var at:=_project(_locations[id])
		if _on_screen(at,_tw):items.append({"depth":at.y+.1,"kind":"person","at":at,"row":v})
	items.sort_custom(func(a,b):return float(a.depth)<float(b.depth))
	var labels:Array[Dictionary]=[]
	var selected_label:Dictionary={}
	for item:Dictionary in items:
		match item.kind:
			"tree":
				_ellipse(item.at,Vector2(_tw*.32,_tw*.12),Color(.19,.24,.14,.18))
				if not _sprite("tree",item.at,_tw*1.26,dim):_tree_fallback(item.at,_tw*1.05)
			"building":
				_draw_building(item.row,item.at,dim)
				if item.row.type!="house" or int(item.row.id)==selected_building or _level(item.row)>1:
					var label:=_building_name(item.row)
					if _level(item.row)>1:label+=" · "+("Nv." if language=="es" else "Lv.")+str(_level(item.row))
					labels.append({"text":label,"at":item.at+Vector2(0,8)})
			"person":
				_draw_person(item.row,item.at,dim)
				if int(item.row.id)==selected_id:
					selected_label={"text":String(item.row.name),"at":item.at-Vector2(0,_tw*.69+17)}
	# Draw the inspected individual last: its label cannot disappear behind
	# the nearby structure. Other work labels are small and geographically tied.
	for label in labels:
		_caption(label.text,label.at,true)
	if not selected_label.is_empty():_caption(selected_label.text,selected_label.at,true)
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
