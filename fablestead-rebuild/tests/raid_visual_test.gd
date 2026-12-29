extends SceneTree
var game
var map
var checks:=0
var failures:=0
func _initialize():run.call_deferred()
func ck(v:bool,label:String):
	checks+=1
	if not v:failures+=1;printerr("FAIL ",label)
func _unique_count(values:Array)->int:
	var set:Dictionary={}
	for value in values:set[value]=true
	return set.size()
func screenshot(name:String):
	var path:=OS.get_environment("REBUILD_RAID_SHOTS")
	if path.is_empty() or DisplayServer.get_name()=="headless":return
	map.queue_redraw();await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(path)
	var im:=root.get_texture().get_image()
	ck(im!=null and im.save_png(path.path_join(name+".png"))==OK,"native raid screenshot "+name)
func run():
	game=load("res://main.tscn").instantiate();root.add_child(game);await process_frame;await process_frame
	game.set_process(false);game.set_speed(1);map=game.world;map.set_process(false)
	ck(map._raid_textures.size()==9,"all nine actual native combat atlases")
	for key in map._raid_textures:
		var im:Image=map._raid_textures[key].get_image()
		ck(im.get_size()==Vector2i(1024,512),"raid atlas actual dimensions "+key)
		var unique:Dictionary={}
		for row in range(4):
			var row_hashes:Array[String]=[]
			for frame in range(8):
				var tile:=im.get_region(Rect2i(Vector2i(frame,row)*128,Vector2i(128,128)))
				var bounds:=tile.get_used_rect()
				ck(bounds.size.x>10 and bounds.size.y>20 and bounds.position.x>0 and bounds.end.x<128,"actual intact raid RGBA "+key)
				var digest:=tile.get_data().hex_encode().sha256_text()
				row_hashes.append(digest);unique[digest]=true
			if key in ["guard_attack","raider_attack","raider_hurt"]:
				ck(row_hashes[0]==row_hashes[7] and row_hashes.slice(0,7).size()==7 and _unique_count(row_hashes.slice(0,7))==7,"one-shot recovers to same stance with seven distinct poses "+key)
		ck(unique.size()==(28 if key in ["guard_attack","raider_attack","raider_hurt"] else 32),"all directional sampled poses as authored "+key)
	# True paid watch post and actual worker completion.
	ck(game.sim.place("guard_post",8,7),"actual paid watch")
	game.sim.tick(30);ck(game.sim.buildings[1].complete,"actual completed watch")
	while game.sim.day<3 or game.sim.clock<18:game.sim.tick(1)
	map.sync_world();game._refresh()
	ck(map._raider_positions.size()==1,"actual visual raider spawned")
	ck(game.sim.raid_wave.units[0].hp==1,"spawn actual HP")
	var states:Dictionary={};var guard_frames:Dictionary={};var enemy_frames:Dictionary={};var captured:=false;var n:=0
	while game.sim.clock<38:
		var snapshot:Dictionary=game.sim.snapshot()
		map.sync_world();game._refresh()
		for sub in range(20):
			map._process(.05)
			if map._raider_rows.size()>0:
				var state:String=map._raider_visual_state[0]
				states[state]=true
				if not enemy_frames.has(state):enemy_frames[state]={}
				enemy_frames[state][map._raider_frames[0]]=true
			for id in map._guard_attack_poses:
				var pose:Dictionary=map._guard_attack_poses[id]
				guard_frames[clampi(int(float(pose.age)*14),0,7)]=true
				if not captured:
					captured=true;map.focus_cell(Vector2i(pose.position.round()),1.65)
				if DisplayServer.get_name()!="headless" and sub%3==0:
					await screenshot("contact-%03d"%n);n+=1
			if int(game.sim.clock) in [18,21,27,32,36] and sub==12:
				if game.sim.clock==18:map.focus_cell(Vector2i(map._raider_positions[0].round()),1.35)
				await screenshot("raid-clock-%02d"%int(game.sim.clock))
		ck(game.sim.snapshot()==snapshot,"visual animation never changes authoritative sim")
		game.sim.tick(1)
	ck(game.sim.last_raid.protected and game.sim.last_raid.rules==3,"actual guard repelled wave")
	ck(states.has("walk") and enemy_frames.walk.size()>1,"actual moving raider uses evolving walk frames")
	ck(states.has("hurt") and states.has("death") and enemy_frames.death.size()>1,"actual hit drives hurt and death frames")
	ck(guard_frames.size()>=5,"actual melee hits trigger one-shot guard strike")
	game.sim.tick(3);map.sync_world();ck(map._raider_positions.is_empty(),"resolved raid visuals cleaned")
	var undefended=preload("res://sim/world_sim.gd").new()
	undefended.initialize(7);game.sim=undefended;map.set_world(undefended);map.simulation_running=true
	while undefended.day<3 or undefended.clock<18:undefended.tick(1)
	var attack_frames:Dictionary={}
	while undefended.clock<36:
		map.sync_world()
		for sub in range(20):
			map._process(.05)
			if map._raider_visual_state.get(0,"")=="attack":attack_frames[map._raider_frames[0]]=true
		undefended.tick(1)
	ck(attack_frames.size()>1 and not undefended.last_raid.protected and undefended.last_raid.loss.food>0,"actual unguarded attacker animates and causes resource damage")
	game.feedback.stop();game.ambient.set_enabled(false)
	for i in range(12):
		await process_frame
		if DisplayServer.get_name()!="headless":OS.delay_msec(20)
	game.queue_free();await process_frame
	print("RAID_VISUAL_TEST ",checks," checks / ",failures," failures; states=",states," guard_frames=",guard_frames.keys())
	quit(1 if failures else 0)
