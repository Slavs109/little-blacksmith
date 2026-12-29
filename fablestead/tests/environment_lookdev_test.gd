extends SceneTree
## Native fixed-camera presentation evidence; identical scene setup before/after.
var game
var out: String
var checks:=0
var failures:=0
var candidate:=false
func _initialize()->void:
	run.call_deferred()
func ok(value:bool,label:String)->void:
	checks+=1
	if not value:
		failures+=1
		print("FAIL: ",label)
func capture(name:String)->void:
	var snapshot:Dictionary=game.sim.snapshot()
	game._refresh()
	game.view.queue_redraw()
	await process_frame
	await process_frame
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		ok(img!=null and img.get_width()>=1280 and img.get_height()==720,"real GL viewport")
		if not out.is_empty():
			DirAccess.make_dir_recursive_absolute(out)
			ok(img.save_png(out.path_join(name+".png"))==OK,"actual "+name)
		print("LOOKDEV_FRAME ",name," view=",game.view.size," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	if candidate:
		var detail:Dictionary=game.view._lookdev_stats
		var fingerprint:String=game.view._lookdev_fingerprint()
		game.view.queue_redraw()
		await process_frame
		await process_frame
		print("LOOKDEV_DETAIL ",name," ",JSON.stringify(detail))
		ok(int(detail.ground_tiles)>0 and int(detail.ground_tiles)<=1000,"bounded visible ground")
		ok(int(detail.detail_triangles)<=3000 and int(detail.trees)<=28 and int(detail.props)<=6,"bounded decorative geometry")
		ok(int(detail.invalid_details)==0,"decorations never occupy plot, road or footprint")
		ok(int(detail.shared_corner_mismatches)==0,"adjacent corner colors agree")
		ok(game.view._lookdev_fingerprint()==fingerprint,"stable detail fingerprint")
	ok(snapshot==game.sim.snapshot(),"painting preserves authoritative sim")
func run()->void:
	out=OS.get_environment("FABLE_LOOKDEV_SHOTS")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_speed(0)
	game.set_process(false)
	game.view.set_process(false)
	candidate=game.view.has_method("_lookdev_fingerprint")
	game.sim.initialize(7,"mixed","normal",16,true)
	game.view.set_simulation(game.sim)
	game.view.focus_world(Vector2(10,10),.85)
	game.view.show_plots(true)
	await capture("01-founding")
	for id in ["house_0","house_1","farm","lumber","mill","road_west","road_east","well"]:
		ok(game.sim.build_site(id),"actual construction "+id)
	game.view.set_simulation(game.sim)
	game.view.focus_world(Vector2(11.5,9.5),.68)
	game.view.show_plots(false)
	await capture("02-grown")
	game.view.show_plots(true)
	game.view.focus_world(Vector2(17,8),1.0)
	await capture("03-east")
	game.sim.season="Autumn"
	game.view.focus_world(Vector2(11.5,9.5),.68)
	game.view.show_plots(false)
	await capture("04-autumn")
	game.sim.season="Winter"
	await capture("05-winter")
	if candidate:
		var seeds:Dictionary={}
		for seed in [7,23,123,7]:
			game.sim.initialize(seed,"mixed","normal",16,true)
			game.view.set_simulation(game.sim)
			game.view.focus_world(Vector2(12,10),.45)
			await capture("seed-%d"%seed)
			var fingerprint:String=game.view._lookdev_fingerprint()
			if seeds.has(seed):ok(fingerprint==seeds[seed],"same seed and layout exact deterministic reproduction")
			else:
				ok(not seeds.values().has(fingerprint),"different seed changes visual composition")
				seeds[seed]=fingerprint
	print("LOOKDEV_CHECKS ",checks," failures=",failures)
	if is_instance_valid(game.audio):game.audio.stop()
	await create_timer(.35).timeout
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	quit(1 if failures else 0)
