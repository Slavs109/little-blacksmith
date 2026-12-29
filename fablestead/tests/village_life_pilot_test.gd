extends SceneTree
## Exact fixed-seed before/after native presentations driven by actual
## resident schedule and paid construction. No alternate simulation.
var game
var view
var checks:=0
var failures:=0
var candidate:=false
var out:=""
func _initialize()->void:
	run.call_deferred()
func ok(v:bool,label:String)->void:
	checks+=1
	if not v:
		failures+=1
		print("FAIL: ",label)
func settle()->void:
	view.time_speed=1
	for i in 1200:view._process(1.0/60.0)
	view.time_speed=0
func measure(name:String)->void:
	var points:Array[Vector2]=[]
	for v:Dictionary in game.sim.villagers:
		if not bool(v.alive):continue
		points.append(view._project(view._locations[v.id])/view._tw)
	var min_dist:=INF
	var crowd:=0
	for i in points.size():
		for j in range(i):
			var d:=points[i].distance_to(points[j])
			min_dist=minf(min_dist,d)
			if d<.39:crowd+=1
	print("LIFE_SPACING ",name," min=",min_dist," crowded_pairs=",crowd," count=",points.size())
	if candidate and name in ["01-founding","02-eating","03-sleeping"]:
		ok(min_dist>=.36 and crowd==0,"camp slots separated at gameplay projection")
func shot(name:String)->void:
	game._refresh()
	view.queue_redraw()
	await process_frame
	await process_frame
	await process_frame
	measure(name)
	if DisplayServer.get_name()=="headless" or out.is_empty():return
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var width:=int(OS.get_environment("FABLE_LIFE_WIDTH"))
	ok(im!=null and im.get_size()==Vector2i(width,720),"real native viewport "+name)
	if im!=null:
		DirAccess.make_dir_recursive_absolute(out)
		ok(im.save_png(out.path_join(name+".png"))==OK,"actual capture "+name)
	print("LIFE_FRAME ",name," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
func prepare()->void:
	game.sim.initialize(7,"mixed","normal",16,true)
	view.set_simulation(game.sim)
	view.focus_world(Vector2(10,10),1.0)
	view.show_plots(false)
	view.set_process(false)
	game.set_process(false)
	game.set_speed(0)
func run()->void:
	out=OS.get_environment("FABLE_LIFE_SHOTS")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	await process_frame
	view=game.view
	candidate=view.has_method("_resident_style")
	prepare()
	var before:Dictionary=game.sim.snapshot()
	settle()
	ok(game.sim.snapshot()==before,"decorative settling preserves authoritative sim")
	await shot("01-founding")
	game.sim.tick(4.0)
	view.sync_people()
	settle()
	ok(game.sim.villagers.all(func(v):return not bool(v.alive) or String(v.state)=="Eating"),"actual noon schedule Eating")
	await shot("02-eating")
	game.sim.tick(8.0)
	view.sync_people()
	settle()
	ok(game.sim.villagers.all(func(v):return not bool(v.alive) or String(v.state)=="Sleeping"),"actual evening schedule Sleeping")
	await shot("03-sleeping")
	prepare()
	for id in ["house_0","house_1","farm","lumber","mill","road_west","road_east","well"]:
		ok(game.sim.build_site(id),"actual paid construction "+id)
	view.set_simulation(game.sim)
	view.focus_world(Vector2(11.5,9.5),.85)
	view.show_plots(false)
	settle()
	await shot("04-grown")
	# Separate actual funded fresh build proves level-specific appearance.
	prepare()
	ok(game.sim.build_site("house_0"),"actual level 1 home")
	ok(game.sim.build_site("farm"),"actual level 1 field")
	view.set_simulation(game.sim)
	view.focus_world(Vector2(11,7),.85)
	view.show_plots(false)
	settle()
	await shot("05-level-one")
	var home_id:=int(game.sim.households[0].home)
	var farm_id:=-1
	for b:Dictionary in game.sim.buildings:
		if b.type=="farm":farm_id=int(b.id)
	ok(game.sim.upgrade_building(home_id),"actual paid home level 2")
	ok(game.sim.upgrade_building(farm_id),"actual paid field level 2")
	view.set_simulation(game.sim)
	view.focus_world(Vector2(11,7),.85)
	view.show_plots(false)
	settle()
	await shot("06-level-two")
	if candidate:
		var seen:Dictionary={}
		for v:Dictionary in game.sim.villagers:
			var style:Dictionary=view._resident_style(v)
			ok(style==view._resident_style(v),"stable resident style")
			seen[style.palette]=true
			ok(float(style.height_scale)>.45 and float(style.height_scale)<1.15,"age-scaled modest silhouette")
			var loc:Vector2=view._locations[v.id]
			ok(not view._route_grid.is_point_solid(Vector2i(loc.round())),"actual feet on unoccupied grid")
		ok(seen.size()>=4,"genuine visual palette variety")
		print("LIFE_WARDROBE ",view._wardrobe_pixels," derived=",view._resident_variants.size())
		if view._asset_count>0:
			ok(view._resident_variants.size()==8 and int(view._wardrobe_pixels.get("villager",0))>100 and int(view._wardrobe_pixels.get("farmer",0))>100,"actual bounded original-pigment variants")
			for key:String in ["villager","farmer"]:
				var original:Image=view._textures[key].get_image()
				var changed:Image=view._resident_variants[key+"1"].get_image()
				if original!=null and changed!=null:
					ok(original.get_size()==changed.get_size(),"same silhouette dimensions")
					for p:Vector2i in [Vector2i(0,0),Vector2i(original.get_width()/2,original.get_height()/4),Vector2i(original.get_width()/2,original.get_height()-2)]:
						ok(original.get_pixelv(p)==changed.get_pixelv(p),"alpha, face and lower silhouette unchanged")
		else:ok(view._resident_variants.is_empty(),"public geometry fallback has no private derivatives")
		var target_before:Dictionary=view._targets.duplicate(true)
		view.sync_people()
		ok(view._targets==target_before,"unchanged schedule preserves deterministic slots")
		view.reduced_motion=true
		for id in view._motion:
			var pose:Dictionary=view._motion_pose(int(id))
			ok(float(pose.bob)==0.0 and float(pose.tilt)==0.0,"reduced motion removes decoration")
		var cues:=0
		for v:Dictionary in game.sim.villagers:
			if not bool(v.alive):continue
			var style:Dictionary=view._resident_style(v)
			if not String(style.cue).is_empty():cues+=1
		ok(cues>0,"real activity cues")
	print("VILLAGE_LIFE checks=",checks," failures=",failures)
	if is_instance_valid(game.audio):game.audio.stop()
	await create_timer(.35).timeout
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	quit(1 if failures else 0)
