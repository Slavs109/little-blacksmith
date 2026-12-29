extends SceneTree
## Actual new WorldSim + new native full-root map. Real paid construction,
## active placement geometry and viewport touch; no mutation on inspect.
var game
var map
var checks:=0
var failures:=0
var shot_dir:=""
func _initialize()->void:
	run.call_deferred()
func ok(value:bool,label:String)->void:
	checks+=1
	if not value:
		failures+=1
		print("FAIL: ",label)
func shot(name:String)->void:
	map.queue_redraw()
	await process_frame
	await process_frame
	await process_frame
	ok(map.size.distance_to(game.size)<.01,"map full root "+name)
	var stats:Dictionary=map._render_stats
	ok(int(stats.visible_tiles)>0 and int(stats.visible_tiles)<=22*16,"actual bounded visible terrain")
	ok(int(stats.ground_triangles)<=22*16*2 and int(stats.detail_triangles)<=22*16*4,"native bounded ground detail")
	print("REBUILD_VIEW ",name," ",JSON.stringify(stats))
	if DisplayServer.get_name()=="headless" or shot_dir.is_empty():return
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var width:=int(OS.get_environment("REBUILD_VIEW_WIDTH"))
	ok(img!=null and img.get_size()==Vector2i(width,720),"native viewport "+name)
	if img!=null:
		DirAccess.make_dir_recursive_absolute(shot_dir)
		ok(img.save_png(shot_dir.path_join(name+".png"))==OK,"real screenshot "+name)
	print("REBUILD_FRAME ",name," draw_calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
func touch(index:int,point:Vector2,pressed:bool)->void:
	var e:=InputEventScreenTouch.new()
	e.index=index
	e.position=map.get_global_transform()*point
	e.pressed=pressed
	root.push_input(e,true)
	await process_frame
func drag(index:int,point:Vector2,relative:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=index
	e.position=map.get_global_transform()*point
	e.relative=relative
	root.push_input(e,true)
	await process_frame
func find_site(kind:String,near:Vector2i)->Vector2i:
	var best:=Vector2i(-1,-1)
	var dist:=INF
	for y in game.sim.grid_height:
		for x in game.sim.grid_width:
			var p:=Vector2i(x,y)
			var d:=Vector2(p-near).length_squared()
			if d<dist and game.sim.can_place(kind,x,y):
				best=p
				dist=d
	return best
func advance(seconds:int)->void:
	# WorldSim authoritative tick consumes actual elapsed seconds.
	for i in seconds:game.sim.tick(1.0)
	map.sync_world()
	map.simulation_running=true
	for i in 100:map._process(.05)
	map.simulation_running=false
	game._refresh()
func run()->void:
	shot_dir=OS.get_environment("REBUILD_VIEW_SHOTS")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	await process_frame
	game.set_process(false)
	game.set_speed(0)
	map=game.world
	map.set_process(false)
	ok(game.sim.buildings.size()==1 and game.sim.buildings[0].type=="camp","actual new initial camp")
	ok(map.grid_size==Vector2i(22,16),"canonical grid dimensions")
	var expect_models:=OS.get_environment("REBUILD_VIEW_NO_ART")!="1"
	if expect_models:
		for key in ["house","camp","farm","tree","villager","bakery","guard_post","lumber","quarry","market","storehouse","well"]:
			ok(map._models.has(key),"premium native building "+key)
		for key in ["tree_oak","tree_pine","tree_birch","terrain_rocks"]:
			ok(map._scenic_models.has(key),"premium scenic asset "+key)
	else:ok(map._models.is_empty(),"native geometry fallback without render images")
	var before:Dictionary=game.sim.snapshot()
	map.focus_cell(Vector2i(10,7),.82)
	var target:Vector2=map.project_cell(Vector2(10,7))
	ok(map.screen_to_world(target).distance_to(Vector2(10,7))<.001,"projection invertible")
	var old_origin:Vector2=map.screen_origin
	var safe:Rect2=map._safe()
	var occlusion:Array[Rect2]=map._occlusions.duplicate()
	map.set_safe_area(Rect2(safe.position,Vector2(safe.size.x*.7,safe.size.y)))
	map._update_projection()
	ok(map.screen_origin.distance_to(old_origin)<.001,"HUD changes don't jump world camera")
	map.set_safe_area(safe,occlusion)
	map.focus_cell(Vector2i(10,7),.82)
	var anchor:=safe.get_center()+Vector2(20,22)
	var w:Vector2=map.screen_to_world(anchor)
	map._zoom_at(anchor,1.0)
	ok(map.project_cell(w).distance_to(anchor)<.001,"cursor anchored zoom")
	map.reset_camera()
	await shot("01-founding")
	if expect_models:
		for key:String in ["camp","tree","villager"]:ok(int(map._model_counts.get(key,0))>0,"actual original "+key+" drawn")
	ok(game.sim.snapshot()==before,"view never alters initial simulation")
	# Actual viewport gesture only in exposed map. No accidental building.
	if DisplayServer.get_name()!="headless":
		var clear:Rect2=map._safe()
		var a:=clear.get_center()+Vector2(-45,65)
		var b:=a+Vector2(74,19)
		var pan:Vector2=map.pan_offset
		await touch(0,a,true);await drag(0,b,b-a);await touch(0,b,false)
		ok(map.pan_offset.distance_to(pan)>10,"native touch pans")
		ok(map._touch_points.is_empty(),"drag cleanup")
		var p:=clear.get_center()+Vector2(-55,30)
		var q:=clear.get_center()+Vector2(55,30)
		var zoom:float=map.zoom
		await touch(0,p,true);await touch(1,q,true)
		await drag(1,q+Vector2(45,0),Vector2(45,0))
		await touch(1,q+Vector2(45,0),false);await touch(0,p,false)
		ok(map.zoom>zoom+.08,"native pinch zoom")
		ok(map._touch_points.is_empty(),"pinch cleanup")
		ok(game.sim.snapshot()==before,"native pan and pinch don't spend")
	# Land tap chooses an actual real site. Preview entire exact footprint,
	# no resource charge until separate explicit action.
	var site:=find_site("farm",Vector2i(8,5))
	ok(site.x>=0,"actual valid farm site")
	map.set_build_mode(true)
	map.focus_cell(site,1.0)
	map.set_preview("farm",site,true)
	ok(map._catalog_size("farm")==Vector2i(2,2),"real farm footprint")
	ok(game.sim.snapshot()==before,"preview is read-only")
	await shot("02-placement-preview")
	ok(game.sim.place("farm",site.x,site.y),"actual paid farm placement")
	map.sync_world()
	map.set_build_mode(false)
	map.set_selected_cell(Vector2i(-1,-1))
	await shot("03-construction")
	advance(24)
	ok(game.sim.buildings.any(func(b):return b.type=="farm" and b.complete),"actual resident-built field")
	for kind:String in ["bakery","house","guard_post"]:
		var cell:=find_site(kind,Vector2i(11,5))
		ok(cell.x>=0 and game.sim.place(kind,cell.x,cell.y),"actual paid "+kind)
		advance(24)
		ok(game.sim.buildings.any(func(b):return b.type==kind and b.complete),"actual completed "+kind)
	map.reset_camera()
	await shot("04-growing-defense")
	if expect_models:
		for key:String in ["house","farm"]:ok(int(map._model_counts.get(key,0))>0,"actual new "+key+" drawn")
		for key:String in ["bakery","guard_post"]:
			if map._models.has(key):ok(int(map._model_counts.get(key,0))>0,"actual new "+key+" drawn")
	var grown:Dictionary=game.sim.snapshot()
	var home:Dictionary={}
	for b:Dictionary in game.sim.buildings:
		if String(b.type)=="house":home=b
	ok(not home.is_empty(),"actual house exists")
	if not home.is_empty():
		map.focus_cell(Vector2i(home.x,home.y),.95)
		map._inspect(map.project_cell(map._building_center(home)))
		ok(game.sim.snapshot()==grown,"building inspect doesn't modify save")
		await shot("05-inspect")
	print("REBUILD_WORLD_VIEW checks=",checks," failures=",failures)
	game.ambient.set_enabled(false);game.feedback.stop()
	for frame in range(12):
		await process_frame
		if DisplayServer.get_name()!="headless":OS.delay_msec(20)
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
