extends SceneTree
## Actual main.tscn entry point and real simulation binding. Headless verifies
## logical/native controls; GL additionally pushes an actual touchscreen event
## and captures 1280×720 frames. No claim about Android device touch/FPS.
var game
var checks:=0
var failures:=0
func _initialize()->void:
	_run.call_deferred()
func ok(condition:bool,label:String)->void:
	checks+=1
	if not condition:
		failures+=1
		print("FAIL: ",label)
func _run()->void:
	if OS.get_environment("XDG_DATA_HOME").is_empty():
		ok(false,"isolated user data required")
		quit(1)
		return
	# Testing uses dedicated OS data dirs and does not touch user-owned saves.
	for slot in [1,2,3]:
		if FileAccess.file_exists("user://fablestead_slot_%d.json"%slot):
			ok(false,"fresh save fixture directory required")
			quit(1)
			return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_speed(0)
	ok(game.sim.villagers.size()==16,"native entry point actual simulation 16 residents")
	ok(game.sim.buildings.size()==1 and game.sim.buildings[0].type=="camp","new game starts at bare founding camp")
	# Previous 0.1 UI behavior remains independently checked on the explicitly
	# established simulation compatibility fixture.
	game.sim.initialize(7,"mixed","normal",16,false)
	game.view.set_simulation(game.sim)
	game._refresh_roster()
	game._refresh()
	var expected_art:=0
	for key: String in game.view.ART_KEYS:
		if ResourceLoader.exists(game.view.ART_DIR+key+".png"):expected_art+=1
	ok(game.view._asset_count==expected_art and expected_art in [0,14],"real fourteen-texture private art or complete public geometry fallback")
	ok(game._resource_values.food.text==str(int(game.sim.resources.food)),"header food is live sim")
	ok(game._date_label.text.contains("Spring"),"date reads real simulation season")
	ok(game._speed_buttons[0].button_pressed and game.speed==0,"pause time control")
	game.select_villager(3)
	ok(game._resident_name.text==game.sim.villagers[3].name,"selected register row real name")
	ok(game._resident_meta.text.contains(str(game.sim.villagers[3].age)) and game._resident_household.text.contains("Home"),"real age and family data")
	ok(int(game._stat_bars.health[0].value)==int(game.sim.villagers[3].health),"health bar bound to actual person")
	var worker:Dictionary={}
	for v:Dictionary in game.sim.villagers:
		if v.job=="farmer":
			worker=v
			break
	ok(not worker.is_empty() and worker.state=="Farming","actual work state")
	var id:=int(worker.id)
	var home:Vector2=game.view._locations[id]
	var goal:Vector2=game.view._targets[id]
	ok(home.distance_to(goal)>1.0,"real farm target differs from house")
	var snapshot:Dictionary=game.sim.snapshot()
	game.view.time_speed=1
	game.view._process(.40)
	game.view.time_speed=0
	ok((game.view._locations[id] as Vector2).distance_to(home)>.2,"native visual movement follows real state destination")
	ok(game.sim.snapshot()==snapshot,"visual movement does not mutate simulation")
	# Actual work→home state transition; state and destination must change.
	game.sim.tick(12.0)
	game.view.sync_people()
	ok(game.sim.villagers[id].state=="Sleeping" and (game.view._targets[id] as Vector2).distance_to(goal)>1.0,"scheduled real work/home target")
	game.sim.initialize(7,"mixed","normal",16,false)
	game.view.set_simulation(game.sim)
	game._refresh_roster()
	game._refresh()
	# Allow presentation to move at actual 1x simulation clock while preserving
	# deterministic freeze during screenshot capture.
	game.view.time_speed=1
	for i in 10:
		game.view._process(.5)
	game.view.time_speed=0
	game.select_villager(0)
	await _shot("01-settlement")
	if DisplayServer.get_name()!="headless":
		# Use actual rendered hit map and feed touch coordinates through root
		# viewport event dispatch, not a direct call to select_villager.
		var found:=false
		for hit:Dictionary in game.view._hits:
			if int(hit.id)==game.selected_id:continue
			var point: Vector2=hit.point
			var nearest:=true
			for other:Dictionary in game.view._hits:
				if other.id!=hit.id and point.distance_to(other.point)<7: nearest=false
			if not nearest:continue
			if not Rect2(Vector2.ZERO,game.view.size).has_point(point):continue
			var ev:=InputEventScreenTouch.new()
			ev.index=0
			ev.position=game.view.get_global_transform()*point
			ev.pressed=true
			root.push_input(ev,true)
			await process_frame
			ev.pressed=false
			root.push_input(ev,true)
			await process_frame
			if int(game.selected_id)==int(hit.id):
				found=true
				break
		ok(found,"actual rendered native touchscreen event selects resident")
		await _shot("02-resident")
	game._show_tab("Policies")
	game._ration.select(0)
	game._ration.item_selected.emit(0)
	ok(game.sim.policies.ration=="frugal","real ration option applies policy")
	game._tax_up.pressed.emit()
	ok(int(game.sim.policies.tax)==15,"real tax +5 button applies policy")
	game._priority.select(1)
	game._priority.item_selected.emit(1)
	ok(game.sim.policies.priority=="food","real job priority option applies policy")
	await _shot("03-policies")
	game._show_tab("Market")
	var food:=int(game.sim.resources.food)
	var coins:=int(game.sim.resources.coins)
	game._buy.pressed.emit()
	ok(int(game.sim.resources.food)==food+5 and int(game.sim.resources.coins)==coins-10,"actual buy button executes 5 food at price 2")
	game._sell.pressed.emit()
	ok(int(game.sim.resources.food)==food and int(game.sim.resources.coins)==coins-5,"actual sell button real transaction")
	await _shot("04-market")
	game.set_language("es")
	ok(game._resource_values.food.get_parent().get_child(0).text=="Comida","Spanish resource labels")
	ok(game._tab_buttons.Policies.text=="Políticas" and game._buy.text=="Comprar","Spanish actual interactive buttons")
	ok(game._event.text.begins_with("Evento (EN)"),"generated event text explicitly labeled English")
	game._show_tab("People")
	await _shot("05-spanish")
	game._show_new()
	ok(game._new_overlay.visible and game.speed==0,"new seed confirmation pauses current sim")
	game._new_seed.text="garbage"
	game._confirm_new()
	ok(game._new_overlay.visible and not game._new_error.text.is_empty(),"invalid seed is rejected")
	game._new_seed.text="31"
	game._new_economy.select(1)
	game._new_difficulty.select(2)
	game._confirm_new()
	game.set_speed(0)
	ok(not game._new_overlay.visible and int(game.sim.seed)==31 and game.sim.economy=="private" and game.sim.difficulty=="hard","new seed dialog uses exact approved choices")
	game.select_villager(4)
	ok(game.save_slot(1),"slot one verified native save")
	var old:Dictionary=game.sim.snapshot()
	game.sim.step_day()
	ok(game.save_slot(1),"slot one second save retains a backup")
	game.sim.step_day()
	ok(game.save_slot(1),"slot one third save updates backup")
	var latest:Dictionary=game.sim.snapshot()
	ok(game.save_slot(2),"independent slot two save")
	game.new_settlement(47,"shared","easy")
	ok(game.load_slot(2),"slot two verified native restore")
	ok(game.sim.snapshot()==latest and game.selected_id==4 and game.speed==0,"slot round-trip preserves sim + selected person")
	var before:Dictionary=game.sim.snapshot()
	ok(not game.load_slot(3) and game.sim.snapshot()==before,"missing slot does not replace current sim")
	# Deliberate corruption of test slot only; current data cannot destroy prior valid backup.
	var bad:=FileAccess.open("user://fablestead_slot_1.json",FileAccess.WRITE)
	bad.store_string("bad json")
	bad.close()
	ok(game.load_slot(1),"corrupt test slot recovers verified backup")
	ok(int(game.sim.day)==int(old.day)+1,"backup is previous saved day not fabricated")
	game.new_settlement(7,"mixed","normal")
	game.sim.initialize(7,"mixed","normal",16,false)
	game.view.set_simulation(game.sim)
	game.set_language("en")
	game.set_speed(0)
	for i in 36:
		game.sim.step_day()
	game.view.sync_people(true)
	game._refresh_roster()
	game._refresh()
	ok(game.sim.season=="Winter" and game._date_label.text.contains("Winter"),"actual 36-day seasonal transition renders winter")
	await _shot("06-winter")
	game._show_new()
	await _shot("07-new-world")
	game._cancel_new()
	game.queue_free()
	await process_frame
	print("FABLESTEAD_UI %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
func _shot(name:String)->void:
	var dir:=OS.get_environment("FABLESTEAD_UI_SHOTS")
	if DisplayServer.get_name()=="headless" or dir.is_empty():return
	DirAccess.make_dir_recursive_absolute(dir)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var pixels:=root.get_texture().get_image()
	ok(pixels!=null and pixels.get_size()==Vector2i(1280,720),"actual GL screenshot at 1280x720")
	if pixels!=null:ok(pixels.save_png(dir.path_join(name+".png"))==OK,"render saved "+name)
	print("FABLESTEAD_SHOT ",name," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," nodes=",Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
