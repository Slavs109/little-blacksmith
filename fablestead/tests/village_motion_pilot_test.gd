extends SceneTree
## Fixed-seed native presentation pilot. Same fixture works against the
## restored 0.2 baseline (metrics only) and the candidate (assertions).
## This is actual paper-cutout motion, not a skeletal gait or Android FPS test.
var game
var checks:=0
var failures:=0
var candidate:=false
var metrics:Dictionary={}
var out:=""
func _initialize()->void:
	run.call_deferred()
func ok(value:bool,label:String)->void:
	checks+=1
	if not value:
		failures+=1
		print("FAIL: ",label)
func shot(name:String)->void:
	if DisplayServer.get_name()=="headless" or out.is_empty():return
	DirAccess.make_dir_recursive_absolute(out)
	game.view.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	ok(im!=null and im.get_size()==Vector2i(1280,720),"real GL fixed-camera 1280x720 "+name)
	if im!=null:ok(im.save_png(out.path_join(name+".png"))==OK,"capture written "+name)
	metrics[name+"_draw_calls"]=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if candidate:
		var labels:Array=game.view._label_rects
		for i in labels.size():
			var a:Rect2=labels[i].rect
			ok(Rect2(Vector2.ZERO,game.view.size).encloses(a),"actual visible label within map")
			for j in range(i):
				ok(not a.grow(1).intersects(labels[j].rect),"actual label geometry nonoverlapping")
		ok(labels.any(func(row):return row.id=="person_%d"%game.selected_id),"selected resident label survives crowd")
		metrics[name+"_label_count"]=labels.size()
		metrics[name+"_hidden"]=game.view._hidden_label_count
func _build(id:String)->void:
	# Actual sim construction entry; the camera fixture does not alter rules.
	ok(game.sim.build_site(id),"real staged construction "+id)
func _prepare_motion()->int:
	game.sim.initialize(7,"mixed","normal",16,true)
	for key in ["house_0","house_1","farm","lumber","mill","road_west","road_east","well"]:
		_build(key)
	# Actual bed-time and next morning work schedule, no handcrafted target.
	game.sim.tick(12.0)
	game.view.set_simulation(game.sim)
	game.view.set_process(false)
	game.view.time_speed=0
	game.view.focus_world(Vector2(11.5,9.5),.68)
	game.view.show_plots(false)
	for v:Dictionary in game.sim.villagers:
		if v.job=="farmer" and int(v.household)==0:
			return int(v.id)
	return -1
func _start_work(id:int)->Dictionary:
	game.sim.tick(12.0)
	game.view.sync_people()
	game.view.selected_id=id
	var row:Dictionary=game.sim.villagers[id]
	ok(row.state=="Farming","actual worker state becomes Farming")
	var start:Vector2=game.view._locations[id]
	var target:Vector2=game.view._targets[id]
	ok(start.distance_to(target)>4.0,"long actual home to farm itinerary")
	game.view.time_speed=1
	return {"start":start,"target":target,"snapshot":game.sim.snapshot()}
func _speed_replay(id:int,rate:int,cap:float)->Dictionary:
	var samples:Array[float]=[]
	var path_distance:=0.0
	var first:Vector2=game.view._locations[id]
	var prev:=first
	var arrival:=0.0
	var dt:=1.0/float(rate)
	var count:=ceili(cap*rate)
	for frame in count:
		game.view._process(dt)
		var pos:Vector2=game.view._locations[id]
		var speed:=pos.distance_to(prev)/dt
		samples.append(speed)
		path_distance+=pos.distance_to(prev)
		prev=pos
		if pos.distance_to(game.view._targets[id])<=.009:
			arrival=(frame+1)*dt
			break
	var max_speed:=0.0
	for speed:float in samples:max_speed=maxf(max_speed,speed)
	var end:=samples[-2] if samples.size()>1 else 0.0
	return {"arrival":arrival,"first":samples[0],"quarter":samples[mini(samples.size()-1,roundi(rate*.25)-1)],"max":max_speed,"penultimate":end,"distance":path_distance,
		"position":[prev.x,prev.y],"samples":samples.size()}
func run()->void:
	out=OS.get_environment("FABLE_MOTION_SHOTS")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_speed(0)
	game.set_process(false)
	game.view.set_process(false)
	candidate=game.view.has_method("_motion_pose")
	var id:=_prepare_motion()
	ok(id>=0,"actual farmer exists in housed family")
	if id<0:
		quit(1)
		return
	game.select_villager(id)
	game.view.show_plots(false)
	game._refresh()
	if candidate:
		ok(game.view._motion_mode(id)=="idle","bed-time stand mode")
	await shot("01-idle")
	var work:=_start_work(id)
	if candidate:
		ok(game.view._motion_mode(id)=="walk","work assignment creates actual visual walk")
		var route:Array=game.view._motion[id].route
		ok(not route.is_empty(),"native A* itinerary populated")
		for p:Vector2 in route:
			ok(not game.view._route_grid.is_point_solid(Vector2i(p.round())),"visual itinerary avoids occupied cell")
		metrics.route_waypoints=route.size()
	metrics.start=[work.start.x,work.start.y]
	metrics.target=[work.target.x,work.target.y]
	for i in 36:game.view._process(1.0/60.0)
	game._refresh()
	if candidate:
		ok(game.view._motion_mode(id)=="walk","actual moving cutout in transit")
		var pose:Dictionary=game.view._motion_pose(id)
		ok(absf(float(pose.tilt))<=.05 and absf(float(pose.bob))<=1.81,"restrained paper cutout sway")
	await shot("02-walk-600ms")
	for i in 120:game.view._process(1.0/60.0)
	await shot("03-walk-2600ms")
	# Finish the same actual itinerary, preserving real sim state.
	for i in 1100:game.view._process(1.0/60.0)
	game._refresh()
	ok((game.view._locations[id] as Vector2).distance_to(game.view._targets[id])<=.009,"actual visual arrival")
	ok(game.sim.snapshot()==work.snapshot,"presentation never changes simulation/save")
	if candidate:
		ok(game.view._motion_mode(id)=="work" and absf(float(game.view._motion[id].speed))<.001,"arrival settles in work mode without moving")
		game.view.reduced_motion=true
		var pose:Dictionary=game.view._motion_pose(id)
		ok(float(pose.bob)==0.0 and float(pose.tilt)==0.0,"reduced-motion transform neutral")
		game.view.reduced_motion=false
	await shot("04-work-arrival")
	# Native comparison: same independent sim seed and actual work itinerary
	# at 30/60 Hz, measuring start/brake/arrival, not wall-clock CPU/GPU FPS.
	id=_prepare_motion()
	var a:=_start_work(id)
	var r60:=_speed_replay(id,60,25.0)
	ok(game.sim.snapshot()==a.snapshot,"60 Hz visual replay preserves state")
	id=_prepare_motion()
	var b:=_start_work(id)
	var r30:=_speed_replay(id,30,25.0)
	ok(game.sim.snapshot()==b.snapshot,"30 Hz visual replay preserves state")
	metrics.replay60=r60
	metrics.replay30=r30
	print("MOTION_METRICS ",JSON.stringify(metrics))
	ok(float(r60.arrival)>0 and float(r30.arrival)>0,"both fixed-step replays reach actual work site")
	if candidate:
		ok(float(r60.first)<.15 and float(r60.quarter)>float(r60.first)+.6,"actual start accelerates")
		ok(float(r60.max)<=1.66,"speed stays below intended walk cap")
		ok(float(r60.penultimate)<.55,"actual arrival decelerates before stop")
		ok(absf(float(r60.arrival)-float(r30.arrival))<=.05,"30/60 Hz arrival time deterministic within one frame")
		var requests:Array[Dictionary]=[]
		for i in 20:
			requests.append({"id":"row%d"%i,"text":"Work plot %d"%i,"anchor":Vector2(100,80),"priority":100 if i==0 else 50,"important":i==0})
		var rects:Array=game.view._layout_labels(requests,Vector2(220,160))
		ok(rects.size()>1 and rects.size()<requests.size(),"crowded labels allocated or honestly omitted")
		ok(rects[0].id=="row0","selected label receives first priority")
		ok(rects==game.view._layout_labels(requests,Vector2(220,160)),"deterministic label placement")
		for i in rects.size():
			for j in range(i):
				ok(not (rects[i].rect as Rect2).grow(1).intersects(rects[j].rect),"synthetic crowded layout no overlap")
		# Reduced motion still follows the same actual itinerary; pause freezes.
		id=_prepare_motion()
		var c:=_start_work(id)
		game.view.reduced_motion=true
		var start:Vector2=game.view._locations[id]
		game.view._process(.5)
		ok(start.distance_to(game.view._locations[id])>.25,"reduced-motion still moves to work")
		var pose:Dictionary=game.view._motion_pose(id)
		ok(float(pose.bob)==0.0 and float(pose.tilt)==0.0,"reduced motion disables decorative walk pose")
		var stopped:Vector2=game.view._locations[id]
		game.view.time_speed=0
		game.view._process(1.0)
		ok(game.view._locations[id]==stopped,"pause freezes motion")
		ok(game.sim.snapshot()==c.snapshot,"reduced-motion option changes no simulation")
	# No live sound objects left behind in native GL capture teardown.
	if is_instance_valid(game.audio):game.audio.stop()
	await create_timer(.35).timeout
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	print("VILLAGE_MOTION_PILOT candidate=",candidate," %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
