extends Control
## Native paper-craft isometric scene; maps real simulation states to walking
## destinations. Art textures are original staged studio PNGs, never a second sim.
signal villager_selected(id: int)
const ART_DIR := "res://assets/studio/"
const ART_KEYS := ["house","farm","workshop","tree","villager","farmer","granary","fountain","bridge","market","merchant","woodcutter"]
const WORK_TYPES := {"farmer":"farm","woodcutter":"lumber","artisan":"workshop","merchant":"market"}
const WORK_STATES := ["Farming","Tending stores","Gathering wood","Crafting","Trading"]
const SEASON_GRASS := {"Spring":[Color("#9eaf73"),Color("#aab77d"),Color("#a4b479")],"Summer":[Color("#839d60"),Color("#94a96b"),Color("#8aa163")],"Autumn":[Color("#b6a06d"),Color("#c4b17b"),Color("#b5ad77")],"Winter":[Color("#dce3df"),Color("#ccd9d7"),Color("#d4dedb")]}
var sim
var selected_id := 0
var time_speed := 1
var language := "en"
var _textures := {}
var _locations := {}
var _targets := {}
var _hits: Array[Dictionary] = []
var _bounds := Vector2i(13,9)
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
	_sync_bounds()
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
		var radius:=.38+float(posmod(id,3))*.17
		if v.state=="Playing":
			theta+=float(sim.day%7)*.2
			radius+=.2
		target+=Vector2(cos(theta),sin(theta))*radius+Vector2(.24,.26)
		_targets[id]=target
		if reset or not _locations.has(id):
			_locations[id]=home+Vector2(cos(theta),sin(theta))*radius+Vector2(.24,.26)
	for id in _locations.keys():
		if not valid.has(id):
			_locations.erase(id)
			_targets.erase(id)
	queue_redraw()

func _sync_bounds() -> void:
	var maximum:=Vector2i(12,8)
	for b: Dictionary in sim.buildings:
		maximum.x=maxi(maximum.x,int(b.x)+1)
		maximum.y=maxi(maximum.y,int(b.y)+1)
	_bounds=maximum+Vector2i.ONE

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
	var total:=float(_bounds.x+_bounds.y)
	_tw=maxf(12.0,minf((size.x-52.0)*2.0/total,(size.y-114.0)*4.0/total))
	var height:=total*_tw*.25
	_origin=Vector2(size.x*.5-float(_bounds.x-_bounds.y)*_tw*.25,maxf(80.0,(size.y-height)*.5)+_tw*.25)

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
		"farm": return "farm"
		"workshop": return "workshop"
		"market": return "market" if _textures.has("market") else "granary"
		"lumber": return "tree"
		_: return "house"

func _draw_building(row: Dictionary,at: Vector2,tint: Color) -> void:
	var kind:=String(row.type)
	var key:=_building_key(kind)
	_ellipse(at+Vector2(0,1),Vector2(_tw*.47,_tw*.17),Color(0.17,.23,.12,.27))
	if kind=="farm":
		for i in 4:
			draw_line(at+Vector2(-_tw*.30+i*8,-11),at+Vector2(-_tw*.03+i*8,2),Color("#795d38"),2.5,true)
	var tall:=_tw*1.5 if kind!="lumber" else _tw*1.65
	if not _sprite(key,at+Vector2(0,3),tall,tint):
		# Small native silhouette only if missing original sprite; not a
		# representation of approved production art, explicitly counted in UI.
		var a:=at-Vector2(_tw*.34,_tw*.70)
		draw_rect(Rect2(a,Vector2(_tw*.68,_tw*.68)),Color("#dbc9a1"))
		draw_colored_polygon(PackedVector2Array([a+Vector2(-7,4),a+Vector2(_tw*.34,-_tw*.31),a+Vector2(_tw*.68+7,4)]),Color("#a26840"))
	if kind!="house":
		var name:=String(row.name)
		if language=="es":
			name={"farm":"Campos","workshop":"Taller","market":"Mercado","lumber":"Bosque"}.get(kind,name)
		_caption(name,at+Vector2(0,7),true)

func _draw_person(v: Dictionary,at: Vector2,tint: Color) -> void:
	var id:=int(v.id)
	var child:=int(v.age)<18
	var h:=_tw*(.61 if not child else .47)
	var moving: bool=_targets.has(id) and (_locations[id] as Vector2).distance_squared_to(_targets[id])>.01
	var bob:=absf(sin(_phase+float(id)*1.1))*2.0 if moving and time_speed>0 else 0.0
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
	if id==selected_id:
		_caption(String(v.name),at-Vector2(0,h+21),true)
	_hits.append({"id":id,"point":at-Vector2(0,h*.43),"radius":maxf(18.0,h*.47)})

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#e2e6cf"))
	if sim==null or size.x<30 or size.y<30:
		return
	_fit()
	_hits.clear()
	var palette: Array=SEASON_GRASS.get(sim.season,SEASON_GRASS.Spring)
	var dim:=Color(.81,.86,.94) if float(sim.hour)<7 or float(sim.hour)>=20 else Color.WHITE
	# Whole plate shadow + colored paper layers, all derived from actual map bounds.
	var first:=_project(Vector2.ZERO)
	var last:=_project(Vector2(_bounds.x-1,_bounds.y-1))
	var corners:=PackedVector2Array([first+Vector2(0,-_tw*.25),_project(Vector2(_bounds.x-1,0))+Vector2(_tw*.5,0),last+Vector2(0,_tw*.25),_project(Vector2(0,_bounds.y-1))+Vector2(-_tw*.5,0)])
	var shadow:=PackedVector2Array()
	for p in corners: shadow.append(p+Vector2(0,10))
	draw_colored_polygon(shadow,Color("#bbc49b"))
	var occupied:={}
	var roads:={}
	# Modest connected path decoration; no simulated pathfinding or collision
	# claims. Center route visually connects the actual district buildings.
	for b: Dictionary in sim.buildings:
		var bx:=int(b.x)
		var by:=int(b.y)
		occupied[Vector2i(bx,by)]=true
		for y in range(mini(by,5),maxi(by,5)+1): roads[Vector2i(bx,y)]=true
		for x in range(mini(bx,7),maxi(bx,7)+1): roads[Vector2i(x,5)]=true
	for y in _bounds.y:
		for x in _bounds.x:
			var p:=_project(Vector2(x,y))
			var hash_value:=posmod((x*29+y*47+_displayed_seed*3),3)
			var c:Color=palette[hash_value]
			if roads.has(Vector2i(x,y)): c=Color("#c9b082") if sim.season!="Winter" else Color("#b9c0b2")
			_diamond(p,c*dim,Color(.32,.38,.24,.12))
	# Stable empty-cell trees are scenic only and deliberately kept off homes,
	# work buildings and communication paths; their existence is not a resource rule.
	var items:Array[Dictionary]=[]
	var scenic:=0
	for y in _bounds.y:
		for x in _bounds.x:
			if scenic>=14: break
			var cell:=Vector2i(x,y)
			if occupied.has(cell) or roads.has(cell) or (x>0 and x<_bounds.x-1 and y>0 and y<_bounds.y-1): continue
			if posmod(x*13+y*37+_displayed_seed,4)!=0: continue
			items.append({"depth":_project(Vector2(x,y)).y,"kind":"tree","at":_project(Vector2(x,y))})
			scenic+=1
	for b: Dictionary in sim.buildings:
		var at:=_project(Vector2(float(b.x),float(b.y)))
		items.append({"depth":at.y,"kind":"building","at":at,"row":b})
	for v: Dictionary in sim.villagers:
		var id:=int(v.id)
		if not bool(v.alive) or not _locations.has(id):continue
		var at:=_project(_locations[id])
		items.append({"depth":at.y+0.1,"kind":"person","at":at,"row":v})
	items.sort_custom(func(a,b):return float(a.depth)<float(b.depth))
	for item: Dictionary in items:
		match item.kind:
			"tree":
				_ellipse(item.at,Vector2(_tw*.36,_tw*.13),Color(.19,.24,.14,.20))
				_sprite("tree",item.at,_tw*1.35,dim)
			"building": _draw_building(item.row,item.at,dim)
			"person": _draw_person(item.row,item.at,dim)
	if _asset_count==0:
		draw_string(ThemeDB.fallback_font,Vector2(12,size.y-10),"STAGED GEOMETRY FALLBACK",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#544535"))

func _gui_input(event: InputEvent) -> void:
	var at:=Vector2.INF
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		at=event.position
	elif event is InputEventScreenTouch and event.pressed:
		at=event.position
	if not at.is_finite():
		return
	var nearest:=-1
	var best:=INF
	for hit: Dictionary in _hits:
		var distance:float=at.distance_to(hit.point)
		if distance<float(hit.radius) and distance<best:
			best=distance
			nearest=int(hit.id)
	if nearest>=0:
		selected_id=nearest
		villager_selected.emit(nearest)
		queue_redraw()
		accept_event()
