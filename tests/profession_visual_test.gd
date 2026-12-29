extends SceneTree
## Actual paid work sites and real stock gains, no forged world states.
## Desktop native frames optional; no Android device certification.
var game
var map
var checks:=0
var failures:=0
var shots:=""
var observed:Dictionary={}
var captures:Dictionary={}
var production_goods:Dictionary={}
var unique_events:Dictionary={}
var mining_frames:Dictionary={}
var stock_cap_skips:=0
var TASKS:Dictionary={"farm":"grain","lumber":"wood","quarry":"stone","bakery":"food","market":"coins"}
func _initialize()->void:run.call_deferred()
func ck(v:bool,label:String)->void:
	checks+=1
	if not v:
		failures+=1
		print("FAIL: ",label)
func frame(label:String="")->void:
	map.queue_redraw();await process_frame;await process_frame
	if DisplayServer.get_name()!="headless" and not label.is_empty() and not shots.is_empty():
		await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image()
		DirAccess.make_dir_recursive_absolute(shots)
		ck(im!=null and im.save_png(shots.path_join(label+".png"))==OK,"actual native screenshot "+label)
		print("PROFESSION_FRAME ",label," draw_calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
func nearest(kind:String,anchor:Vector2i)->Vector2i:
	var site:=Vector2i(-1,-1)
	var closest:=INF
	for y in game.sim.grid_height:
		for x in game.sim.grid_width:
			var p:=Vector2i(x,y)
			var d:=Vector2(p-anchor).length_squared()
			if d<closest and game.sim.can_place(kind,x,y):site=p;closest=d
	return site
func sample_tick()->void:
	var before:Dictionary=game.sim.snapshot()
	game.sim.tick(1.0);map.sync_world()
	var after:Dictionary=game.sim.snapshot()
	for cue:Dictionary in map._production_cues.duplicate(true):
		if int(cue.elapsed)!=int(after.elapsed):continue
		var key:="%d/%d/%s"%[int(cue.elapsed),int(cue.worker),String(cue.good)]
		ck(not unique_events.has(key),"no duplicate production event")
		unique_events[key]=true
		var good:=String(cue.good)
		ck(int(after.resources[good])-int(before.resources[good])==int(cue.amount) and int(cue.amount)>0,"actual measured positive stock change")
		var id:=int(cue.worker)
		var v:Dictionary=after.villagers[id]
		var old:Dictionary=before.villagers[id]
		var job:Dictionary=after.buildings[int(cue.id)]
		ck(v.alive and int(v.work_id)==int(cue.id) and old.work_id==v.work_id and int(old.work_ticks)==3 and int(v.work_ticks)==0,"actual worker completed real cycle")
		ck(String(TASKS.get(String(job.type),""))==good,"real product and site identity")
		production_goods[good]=int(production_goods.get(good,0))+1
		if not captures.has("production_"+good):
			captures["production_"+good]=true
			map.focus_cell(Vector2i(int(job.x),int(job.y)),1.25)
			game._refresh();map._process(.2);await frame("production-"+good)
			if DisplayServer.get_name()!="headless":ck(map._production_render_count>0,"real visible product reward")
		ck(game.sim.snapshot()==after,"cue drawing and movement never mutate simulation")
	# Check same-tick refresh cannot replay a reward.
	var count:int=map._production_cues.size()
	map.sync_world()
	ck(map._production_cues.size()==count,"same tick sync doesn't emit a duplicate")
	# At a full stock / real finished cycle, any absent gain must not have a cue.
	var limits:Dictionary=game.sim.storage_limits()
	for v:Dictionary in after.villagers:
		if not v.alive or int(v.work_id)<0:continue
		var old:Dictionary=before.villagers[int(v.id)]
		if int(old.work_ticks)!=3 or int(v.work_ticks)!=0 or old.work_id!=v.work_id:continue
		var task:String=String(TASKS.get(String(after.buildings[int(v.work_id)].type),""))
		if task.is_empty() or before.resources[task]!=limits[task] or after.resources[task]!=before.resources[task]:continue
		stock_cap_skips+=1
		ck(not map._production_cues.any(func(e):return int(e.elapsed)==int(after.elapsed) and String(e.good)==task),"no invented capped output")
	for sub in 12:
		map._process(1.0/12.0)
		for id in map._anim_state:
			if map._anim_state[id]!="work":continue
			var row:Dictionary=map._people_rows[id]
			var task:String=map._resident_task(row)
			if task.is_empty():continue
			var direction:int=map._anim_direction[id]
			var workplace:Dictionary=map._resident_workplace(row)
			var heading:int=map._motion_direction(map._building_center(workplace)-(map._people_positions[id] as Vector2),direction)
			ck(heading==direction,"stationary active worker faces actual work site")
			var role:String=map._resident_role(row)
			observed[task]=true
			var phase:float=float(map._anim_phase[id])/8.0
			if task=="quarry":
				ck(role=="miner","real quarry worker uses distinct miner role")
				mining_frames[int(map._anim_frame[id])]=true
				var cell:=Vector2(float(row.x),float(row.y))
				var stance:Vector2=(map._people_targets[id] as Vector2)-cell
				ck(absf(stance.x)<=.4301 and absf(stance.y)<=.4301,"visible stance remains in actual authoritative cell")
				ck(stance.dot((cell-map._building_center(workplace)).normalized())>.30,"quarry worker exposed at outer approach edge")
				if phase<.20 and not captures.has("quarry_lift"):
					captures["quarry_lift"]=true
					map.focus_cell(Vector2i((map._people_positions[id] as Vector2).round()),1.25)
					game._refresh();await frame("work-quarry-lift")
			var target_phase:float=.42 if task=="farm" else .46
			var want_frame:=task in ["farm","quarry","lumber","bakery"] and (task=="bakery" or (phase>=target_phase and phase<target_phase+.24))
			if not want_frame or captures.has(task):continue
			captures[task]=true
			map.focus_cell(Vector2i((map._people_positions[id] as Vector2).round()),1.25)
			game._refresh();await frame("work-"+task)
			var shown:Dictionary=map._task_draw_state.get(id,{})
			ck(not shown.is_empty() and shown.task==task and shown.state=="work","actual visible task-state rendering")
			ck(int(shown.particles)>0 and int(shown.particles)<=3,"bounded actual task particles")
			if task=="quarry":
				ck(shown.atlas=="miner_work" and map._model_counts.get("role_miner",0)>0,"distinct native miner frame drawn")
				map.focus_cell(Vector2i((map._people_positions[id] as Vector2).round()),1.70)
				await frame("work-quarry-close")
				game.set_speed(0);map._process(.10);await frame("work-quarry-paused")
				ck(map._task_draw_state.get(id,{}).get("particles",-1)==0 and map._production_cues.is_empty(),"pause disables work animation particles and rewards")
				game.set_speed(1);map.reduced_motion=true;map._process(.10);await frame("work-quarry-reduced")
				ck(map._task_draw_state.get(id,{}).get("particles",-1)==0 and int(map._anim_frame[id])==0,"reduced motion freezes active worker feedback")
				map.reduced_motion=false
				map.focus_cell(Vector2i((map._people_positions[id] as Vector2).round()),1.25)
func build(kind:String,anchor:Vector2i)->bool:
	var at:=nearest(kind,anchor)
	ck(at.x>=0,"legal actual "+kind+" site")
	if at.x<0:return false
	ck(game.sim.place(kind,at.x,at.y),"actual paid "+kind)
	var id:=int(game.sim.buildings[-1].id)
	map.sync_world()
	for t in 96:
		await sample_tick()
		if game.sim.buildings[id].complete:return true
	return false
func run()->void:
	shots=OS.get_environment("FABLESTEAD_PROFESSION_SHOTS")
	game=load("res://main.tscn").instantiate()
	root.add_child(game);await process_frame;await process_frame
	game.set_process(false);game.set_speed(0);map=game.world;map.set_process(false)
	ck(map._miner_atlases.size()==3 and map._role_atlases.size()==3,"one separate miner atlas set, original role table intact")
	var manifest={}
	if FileAccess.file_exists("res://assets/lookdev/animated/profession_pilot/miner_atlas.json"):
		manifest=JSON.parse_string(FileAccess.get_file_as_string("res://assets/lookdev/animated/profession_pilot/miner_atlas.json"))
		ck(int(manifest.rig_bones)==43 and int(manifest.pivot[0])==64 and int(manifest.pivot[1])==112,"real verified reusable rig/pivot")
	for state in ["idle","walk","work"]:
		var tex:Texture2D=map._miner_atlases.get(state)
		ck(tex!=null and tex.get_size()==Vector2(1024,512),"actual imported miner "+state)
		if tex==null:continue
		var im:=tex.get_image()
		var digests:Dictionary={}
		for d in 4:
			for f in 8:
				var cell:=im.get_region(Rect2i(Vector2i(f,d)*128,Vector2i(128,128)))
				var box:=cell.get_used_rect()
				ck(box.size.y>35 and box.size.x>15 and box.position.x>0 and box.position.y>0 and box.end.x<128 and box.end.y<128,"real unclipped miner cell")
				digests[cell.get_data().hex_encode().sha256_text()]=true
		ck(digests.size()==32,"all 32 distinct miner frames per state")
		var p:="res://assets/lookdev/animated/profession_pilot/miner_"+String(state)+".png"
		if not manifest.is_empty() and FileAccess.file_exists(p):ck(FileAccess.get_sha256(p)==manifest.states[state].sha256,"exact new pilot texture hash")
	game.set_speed(1)
	var before:Dictionary=game.sim.snapshot()
	ck(await build("farm",Vector2i(8,4)),"actual completed farm")
	ck(await build("bakery",Vector2i(7,7)),"actual completed bakery")
	ck(await build("quarry",Vector2i(15,9)),"actual completed quarry")
	ck(await build("lumber",Vector2i(6,6)),"actual completed lumber site")
	for t in 180:
		await sample_tick()
		if observed.has("quarry") and observed.has("farm") and observed.has("lumber") and production_goods.has("stone") and production_goods.has("grain") and production_goods.has("wood") and mining_frames.size()>=5 and stock_cap_skips>0:break
	for task in ["quarry","farm","lumber","bakery"]:
		ck(observed.has(task) and captures.has(task),"real observed working "+task)
	for good in ["stone","grain","wood"]:
		ck(production_goods.has(good),"actual positive output cue "+good)
	ck(mining_frames.size()>=5,"real articulated mining advances multiple frames")
	ck(stock_cap_skips>0,"naturally observed full-stock cycle without phantom output")
	game.set_speed(0);map._process(.15);await frame("paused")
	ck(map._production_cues.is_empty(),"no leftover transient on pause")
	var saved:Dictionary=game.sim.snapshot()
	var restored=WorldSim.new();ck(restored.restore(saved),"real save restored after activity")
	map.set_world(restored);map.simulation_running=true
	map.sync_world();map._process(.1);await frame("restored")
	ck(map._production_cues.is_empty(),"no historical replay on restore")
	ck(restored.snapshot()==saved,"visual system never mutates saved state")
	ck(before.resources.wood>0,"initial true economy observed")
	game.feedback.stop();game.ambient.set_enabled(false)
	for i in 8:await process_frame
	print("PROFESSION_VISUAL_TEST ",checks," checks / ",failures," failures; actual tasks=",observed," output cues=",production_goods," mine frames=",mining_frames.size()," full-stock skipped=",stock_cap_skips)
	game.queue_free();await process_frame;quit(1 if failures else 0)
