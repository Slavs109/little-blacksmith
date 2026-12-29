extends SceneTree
var game
var map
var checks:=0
var failures:=0
func _initialize():run.call_deferred()
func ck(v:bool,label:String):
	checks+=1
	if not v:failures+=1;printerr("FAIL ",label)
func place(kind:String)->int:
	for radius in range(22):
		for y in range(game.sim.grid_height):
			for x in range(game.sim.grid_width):
				if absi(x-10)+absi(y-7)==radius and game.sim.place(kind,x,y):return game.sim.buildings.size()-1
	return -1
func capture(n:int):
	var folder:=OS.get_environment("REBUILD_ANIM_SHOTS")
	if DisplayServer.get_name()=="headless" or folder.is_empty():return
	map.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(folder)
	ck(img!=null and img.save_png(folder.path_join("%03d.png"%n))==OK,"actual motion frame "+str(n))
func run():
	game=load("res://main.tscn").instantiate();root.add_child(game);await process_frame;await process_frame
	game.set_process(false);map=game.world;map.set_process(false);game.set_speed(0)
	ck(map._resident_atlases.size()==4,"four loaded actual resident textures")
	for state in ["idle","walk","work","guard"]:
		var tex:Texture2D=map._resident_atlases.get(state)
		ck(tex!=null and tex.get_size()==Vector2(1024,512),"atlas dimensions "+state)
		if tex==null:continue
		var image:=tex.get_image()
		var digests:Dictionary={}
		for row in 4:
			for frame in 8:
				var cell:=image.get_region(Rect2i(Vector2i(frame,row)*128,Vector2i(128,128)))
				var bounds:=cell.get_used_rect()
				ck(bounds.size.x>12 and bounds.size.y>35 and bounds.position.x>=0 and bounds.end.x<=128 and bounds.end.y<=128,"actual nonempty RGBA frame "+state)
				digests[cell.get_data().hex_encode().sha256_text()]=true
		ck(digests.size()==32,"all directional frames unique "+state)
	ck(map._role_atlases.size()==3,"three additional native occupational rigs")
	for role in ["farmer","builder","guard"]:
		var assets:Dictionary=map._role_atlases.get(role,{})
		for state in ["idle","walk","work"]:
			var tex:Texture2D=assets.get(state)
			ck(tex!=null and tex.get_size()==Vector2(1024,512),"actual role atlas "+role+" "+state)
			if tex==null:continue
			var im:=tex.get_image()
			var unique:Dictionary={}
			for row in 4:
				for frame in 8:
					var cell:=im.get_region(Rect2i(Vector2i(frame,row)*128,Vector2i(128,128)))
					var used:=cell.get_used_rect()
					ck(used.size.y>35 and used.size.x>10,"actual role frame "+role)
					unique[cell.get_data().hex_encode().sha256_text()]=true
			ck(unique.size()==32,"role frames unique "+role+" "+state)
	var snapshot:Dictionary=game.sim.snapshot()
	var first:int=map._anim_frame[0]
	map._process(.2);map._process(.2);map._process(.2)
	ck(map._anim_frame[0]!=first and game.sim.snapshot()==snapshot,"decorative idle while paused no world mutation")
	game.set_speed(1)
	ck(place("farm")>0 and place("bakery")>0 and place("house")>0 and place("guard_post")>0,"paid activity setup")
	map.sync_world()
	var observed:Dictionary={}
	var phases:Dictionary={}
	var directions:Dictionary={}
	var actual_roles:Dictionary={}
	var render_index:=0
	for n in range(160):
		game.sim.tick(1)
		map.sync_world()
		for sub in 12:
			map._process(1.0/12.0)
			for id in map._anim_state:
				var state:String=map._anim_state[id]
				observed[state]=true
				if not phases.has(state):phases[state]={}
				phases[state][int(map._anim_frame[id])]=true
				directions[int(map._anim_direction[id])]=true
				actual_roles[map._resident_role(map._people_rows[id])]=true
			if n in [4,5,12] and sub%3==0 and DisplayServer.get_name()!="headless":
				# Follow actual resident location at readable game zoom.
				var cell:=Vector2i(map._people_positions[0].round())
				map.focus_cell(cell,1.7)
				await capture(render_index);render_index+=1
		if observed.size()==4 and phases.get("guard",{}).size()>1 and n>20:break
	for state in ["idle","walk","work","guard"]:
		ck(observed.has(state) and phases[state].size()>1,"actual simulation-driven evolving "+state)
	ck(directions.size()>=3,"actual movement direction changes")
	for role in ["resident","builder","farmer","guard"]:ck(actual_roles.has(role),"actual resident duty role "+role)
	var before=game.sim.snapshot()
	map.reduced_motion=true;map._process(.3)
	var frozen:=true
	for id in map._anim_frame:frozen=frozen and map._anim_frame[id]==0
	ck(frozen and game.sim.snapshot()==before,"reduced motion freezes frames without gameplay change")
	game.feedback.stop();game.ambient.set_enabled(false)
	for drain in range(12):
		await process_frame
		if DisplayServer.get_name()!="headless":OS.delay_msec(20)
	game.queue_free();await process_frame
	print("ANIMATED_RESIDENT_TEST ",checks," checks / ",failures," failures observed=",observed," directions=",directions)
	quit(1 if failures else 0)
