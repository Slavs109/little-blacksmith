extends SceneTree
var game
var map
var checks:=0
var failures:=0
func _initialize():run.call_deferred()
func ck(v:bool,label:String):
	checks+=1
	if not v:failures+=1;printerr("FAIL ",label)
func site(kind:String,anchor:Vector2i)->Vector2i:
	var best:=Vector2i(-1,-1);var distance:=INF
	for y in game.sim.grid_height:
		for x in game.sim.grid_width:
			var p:=Vector2i(x,y);var d:=Vector2(p-anchor).length_squared()
			if d<distance and game.sim.can_place(kind,x,y):best=p;distance=d
	return best
func build(kind:String,near:Vector2i)->int:
	var where:=site(kind,near)
	for t in range(5):
		if where.x>=0:break
		game.sim.tick(60);where=site(kind,near)
	if where.x<0:return -1
	if not game.sim.place(kind,where.x,where.y):return -1
	var id:int=game.sim.buildings.size()-1
	for i in range(120):
		game.sim.tick(1)
		if game.sim.buildings[id].complete:return id
	return -1
func capture(label:String,at:Vector2i,zoom:float):
	map.focus_cell(at,zoom)
	map.sync_world()
	map.simulation_running=true
	for i in range(40):map._process(.05)
	game._refresh()
	map.queue_redraw();await process_frame;await process_frame
	var d:=OS.get_environment("REBUILD_SHOWCASE_SHOTS")
	if DisplayServer.get_name()!="headless" and not d.is_empty():
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(d)
		var im:=root.get_texture().get_image()
		ck(im!=null and im.save_png(d.path_join(label+".png"))==OK,"actual living scene screenshot "+label)
		print("GOLDEN_FRAME ",label," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
func run():
	game=load("res://main.tscn").instantiate();root.add_child(game);await process_frame
	game.set_process(false);game.set_speed(0);map=game.world;map.set_process(false)
	await capture("01-founding",Vector2i(10,7),1.04)
	for item in [["farm",Vector2i(8,4)],["bakery",Vector2i(7,7)],["house",Vector2i(12,5)],["lumber",Vector2i(6,6)],["guard_post",Vector2i(13,9)]]:
		ck(build(item[0],item[1])>0,"actual placed and completed "+String(item[0]))
	while game.sim.day<3 or game.sim.clock<36:game.sim.tick(1)
	ck(game.sim.last_raid.protected and game.sim.goal_celebrated,"actual founding completed")
	await capture("02-hamlet",Vector2i(10,7),1.30)
	for item in [["quarry",Vector2i(15,9)],["market",Vector2i(10,11)],["storehouse",Vector2i(10,4)]]:
		ck(build(item[0],item[1])>0,"actual grew "+String(item[0]))
	var guard_id:=-1
	for b in game.sim.buildings:
		if b.type=="guard_post":guard_id=int(b.id);break
	for i in range(4):
		if game.sim.upgrade(guard_id):break
		game.sim.tick(60)
	for i in range(480):
		game.sim.tick(1)
		if game.sim.prosperity_claimed:break
	ck(game.sim.prosperity_claimed,"actual charter milestone earned")
	ck(game.sim.living_count()==6,"real settlement retained six settlers")
	await capture("03-charter-village",Vector2i(10,7),1.25)
	game._open_drawer("overview")
	await capture("04-charter-ledger",Vector2i(10,7),1.10)
	game.feedback.stop();game.ambient.set_enabled(false)
	for i in range(12):
		await process_frame
		if DisplayServer.get_name()!="headless":OS.delay_msec(20)
	game.queue_free();await process_frame
	print("PREMIUM_SHOWCASE_TEST ",checks," checks / ",failures," failures")
	quit(1 if failures else 0)
