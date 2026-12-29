extends SceneTree
## 0.2 actual native entry, founding/construction/upgrade/economy, real
## viewport pan/pinch/tap and GL evidence. Honest desktop input, not Android OS.
var game
var checks:=0
var failures:=0
func _initialize()->void:
	run.call_deferred()
func ok(v:bool,label:String)->void:
	checks+=1
	if not v:
		failures+=1
		print("FAIL: ",label)
func shot(name:String)->void:
	var dir:=OS.get_environment("FABLESTEAD_FOUNDER_SHOTS")
	if DisplayServer.get_name()=="headless" or dir.is_empty():return
	DirAccess.make_dir_recursive_absolute(dir)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var expect_width:=int(OS.get_environment("FABLESTEAD_RENDER_WIDTH")) if not OS.get_environment("FABLESTEAD_RENDER_WIDTH").is_empty() else 1280
	ok(im!=null and im.get_size()==Vector2i(expect_width,720),"real native viewport size "+name)
	if im!=null:ok(im.save_png(dir.path_join(name+".png"))==OK,"genuine rendered frame "+name)
	print("FABLE02_SHOT ",name," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," nodes=",Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
func _site(id:String)->Dictionary:
	for row:Dictionary in game.sim.build_options():
		if row.id==id:return row
	return {}
func _build(id:String)->void:
	var row:=_site(id)
	var before:Dictionary=game.sim.resources.duplicate(true)
	var count:int=game.sim.buildings.size()
	game._select_site(id)
	game._locate_site()
	ok(not row.is_empty() and not game._build_action.disabled,"real available build "+id)
	game._build_action.pressed.emit()
	ok(game.sim.buildings.size()==count+1 and bool(_site(id).built),"native paid construction "+id)
	if row.type!="scout":
		for key in row.cost:
			ok(int(game.sim.resources[key])==int(before[key])-int(row.cost[key]),"exact construction cost "+id+" "+String(key))
	else:
		ok(int(game.sim.resources.food)==int(before.food)-4 and int(game.sim.resources.coins)==int(before.coins)-2 and int(game.sim.resources.tools)==int(before.tools)+2 and int(game.sim.resources.wood)>int(before.wood),"scout cost and actual cache reward")
func _upgrade(id:int)->void:
	game._select_building(id)
	var row:Dictionary=game.sim.building_upgrade(id)
	var before:Dictionary=game.sim.resources.duplicate(true)
	var level:int=game.sim.buildings[id].level
	ok(not row.is_empty() and not game._upgrade_action.disabled,"real available upgrade "+str(id))
	game._upgrade_action.pressed.emit()
	ok(int(game.sim.buildings[id].level)==level+1,"actual building level increased")
	for key in row.cost:ok(int(game.sim.resources[key])==int(before[key])-int(row.cost[key]),"exact upgrade cost "+String(key))
func _touch(index:int,point:Vector2,pressed:bool)->void:
	var e:=InputEventScreenTouch.new()
	e.index=index
	e.position=game.view.get_global_transform()*point
	e.pressed=pressed
	root.push_input(e,true)
	await process_frame
func _drag(index:int,point:Vector2,relative:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=index
	e.position=game.view.get_global_transform()*point
	e.relative=relative
	root.push_input(e,true)
	await process_frame
func run()->void:
	if OS.get_environment("XDG_DATA_HOME").is_empty() or FileAccess.file_exists("user://fablestead_slot_1.json"):
		ok(false,"fresh isolated data directory")
		quit(1)
		return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	ok(game.sim.founding and game.sim.buildings.size()==1 and game.sim.buildings[0].type=="camp","actual founding starts from camp only")
	ok(game.sim.households.all(func(h):return int(h.home)<0),"unhoused families are real")
	ok(game.speed==0 and game._active_tab=="Build" and game._goal_focus_id=="founding_home","founding guided by real shelter state")
	ok(game.view._bounds==Vector2i(24,20) and game.view._sites.size()>8,"larger planned world with real site rows")
	ok(game._resource_values.grain.text=="0","real grain inventory")
	var expected_art:=0
	for key:String in game.view.ART_KEYS:
		if ResourceLoader.exists(game.view.ART_DIR+key+".png"):expected_art+=1
	ok(game.view._asset_count==expected_art and expected_art in [0,14],"14 original private assets or public geometry fallback")
	await shot("01-founding")
	# Actual native map interaction: drag, pinch, wheel, no sim mutation or
	# unintended site/building selection.
	var original:Dictionary=game.sim.snapshot()
	var pan:Vector2=game.view.pan
	var zoom:float=game.view.zoom
	if DisplayServer.get_name()!="headless":
		var a:Vector2=game.view.size*.5+Vector2(-80,30)
		var b:Vector2=a+Vector2(92,32)
		await _touch(0,a,true)
		await _drag(0,b,b-a)
		await _touch(0,b,false)
		ok(game.view.pan.distance_to(pan)>10,"native touch drag pans world")
		ok(game.sim.snapshot()==original and game._selected_site_id=="house_0","drag cannot spend/select plot")
		var c:Vector2=game.view.size*.5-Vector2(45,0)
		var d:Vector2=game.view.size*.5+Vector2(45,0)
		await _touch(0,c,true)
		await _touch(1,d,true)
		await _drag(1,d+Vector2(65,0),Vector2(65,0))
		await _touch(1,d+Vector2(65,0),false)
		await _touch(0,c,false)
		ok(game.view.zoom>zoom*1.2,"native two-finger pinch changes zoom")
		ok(game.sim.snapshot()==original and game.sim.buildings.size()==1,"pinch never builds")
		await shot("02-pinch-map")
		var old_zoom:float=game.view.zoom
		await create_timer(.22).timeout
		var wheel:=InputEventMouseButton.new()
		wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed=true
		wheel.position=game.view.get_global_transform()*(game.view.size*.5)
		root.push_input(wheel,true)
		await process_frame
		ok(game.view.zoom<old_zoom,"native wheel zoom")
	else:
		game.view._pan_by(Vector2(92,32))
		ok(game.view.pan.distance_to(pan)>10,"pan transforms real view")
		game.view.zoom_by(1.22)
		ok(game.view.zoom>zoom,"accessible zoom transforms real view")
		ok(game.sim.snapshot()==original,"map transform cannot mutate simulation")
	game._focus_camp()
	game._quick_goal()
	ok(game._selected_site_id=="house_0" and game._active_tab=="Build","first objective locates real home plot")
	if DisplayServer.get_name()!="headless":
		var farm_position:=_site("farm")
		game.view.focus_world(Vector2(farm_position.x,farm_position.y),1.0)
		await process_frame
		await RenderingServer.frame_post_draw
		var farm_hit:=false
		for hit:Dictionary in game.view._site_hits:
			if hit.id=="farm":
				await _touch(0,hit.point,true)
				await _touch(0,hit.point,false)
				farm_hit=true
				break
		ok(farm_hit and game._selected_site_id=="farm" and game.sim.snapshot()==original,"actual tap changes selected site without spending")
		game._quick_goal()
		await process_frame
		await RenderingServer.frame_post_draw
		var hit_found:=false
		for hit:Dictionary in game.view._site_hits:
			if hit.id=="house_0":
				await _touch(0,hit.point,true)
				await _touch(0,hit.point,false)
				hit_found=true
				break
		ok(hit_found and game._selected_site_id=="house_0" and game.sim.buildings.size()==1,"actual tap selects plot without building")
	await shot("03-home-plot")
	await _build("house_0")
	var home_id:int=game.sim.households[0].home
	ok(home_id>0 and game.sim.buildings[home_id].type=="house","construction gives actual family a home")
	var cap:int=game.sim.buildings[home_id].capacity
	await _upgrade(home_id)
	ok(game.sim.buildings[home_id].capacity==cap+2,"home upgrade actually increases family capacity")
	await shot("04-home-upgraded")
	await _build("farm")
	var farm_id:int=int(_site("farm").building_id)
	await _build("lumber")
	await _build("mill")
	await _build("road_west")
	await _build("road_east")
	await _build("well")
	await _build("scout_cache")
	await _upgrade(farm_id)
	game._focus_camp()
	game.view.zoom_by(.70)
	game._show_tab("Build")
	await shot("05-growing-village")
	game._show_tab("Goals")
	await process_frame
	var improve:Dictionary=game._goal_widgets["improve"]
	ok(not improve.action.disabled,"real goal eligible after actual improvements")
	var old_tools:int=game.sim.resources.tools
	improve.action.pressed.emit()
	ok("improve" in game.sim.claimed_goals and int(game.sim.resources.tools)==old_tools+2,"native reward claim grants actual tools")
	improve.action.pressed.emit()
	ok(int(game.sim.resources.tools)==old_tools+2,"repeat claim cannot grant again")
	await shot("06-milestones")
	game.sim.step_day()
	game.view.sync_people()
	game._refresh()
	ok(bool(game.sim.last_report.farm_road_connected) and int(game.sim.last_report.grain_transport_loss)==0,"actual paired roads protect grain transport")
	ok(int(game.sim.last_report.grain_milled)>0 and game.sim.villagers.any(func(v):return v.job=="miller"),"real mill workers convert grain")
	ok(game._resource_values.grain.text==str(int(game.sim.resources.grain)),"live grain resource display")
	game.sim.step_day()
	game.sim.step_day()
	game.sim.step_day()
	game._refresh()
	ok(game._dilemma_overlay.visible and game.speed==0 and game._dilemma_choices[1].id=="accept_b","real caravan dilemma pauses and shows choices")
	await shot("07-dilemma")
	ok(game.save_slot(2),"genuine pending caravan saves")
	var pending_snapshot:Dictionary=game.sim.snapshot()
	var meal:int=game.sim.resources.food
	var coins:int=game.sim.resources.coins
	ok(not game._dilemma_choices[1].button.disabled,"actual affordable caravan choice")
	game._dilemma_choices[1].button.pressed.emit()
	ok(not game._dilemma_overlay.visible and game.sim.pending_dilemma.is_empty(),"explicit choice resolves, no automatic choice")
	ok(int(game.sim.resources.food)==meal+12 and int(game.sim.resources.coins)==coins-8,"actual dilemma cost and reward")
	game._show_tab("People")
	game.select_villager(1)
	game.set_language("es")
	ok(game._tab_buttons.Build.text=="Obras" and game._resource_values.grain.get_parent().get_child(0).text=="Grano","Spanish native construction and grain labels")
	await shot("08-people-spanish")
	game._show_settings()
	ok(game._settings_overlay.visible and game.speed==0,"settings pause time")
	var slider:=game._settings_overlay.find_child("Volume_music",true,false) as HSlider
	var ambient:float=game.audio.category_level(&"ambience") if is_instance_valid(game.audio) else 0.0
	if slider!=null and is_instance_valid(game.audio):
		slider.value=.25
		ok(is_equal_approx(game.audio.category_level(&"music"),.25) and is_equal_approx(game.audio.category_level(&"ambience"),ambient),"independent native music slider")
	else:
		ok(false,"actual audio settings node present")
	game._motion_toggle.button_pressed=true
	game._motion_toggle.toggled.emit(true)
	ok(game.view.reduced_motion,"reduced decorative motion actually active")
	await shot("09-settings")
	game._close_settings()
	game.set_language("en")
	game._select_site("market")
	game._refresh()
	ok(game.save_slot(1),"founded village exact slot write")
	var snapshot:Dictionary=game.sim.snapshot()
	game.new_settlement(19,"shared","easy")
	game._selected_site_id="stale"
	game._selected_upgrade_id="stale"
	game._active_dilemma_id="stale"
	ok(game.load_slot(1),"founded village exact slot reload")
	ok(game.sim.snapshot()==snapshot,"real buildings, resources, events, upgrades and goals preserved")
	ok(game._selected_site_id!="stale" and game._selected_upgrade_id!="stale" and game._active_dilemma_id!="stale","successful load clears stale UI context")
	ok(game.load_slot(2),"genuine pending event reload")
	ok(game.sim.snapshot()==pending_snapshot and game._dilemma_overlay.visible and game.speed==0,"saved pending caravan reopens correctly")
	ok(is_instance_valid(game.audio) and not game.audio.paused,"game-clock pause does not suppress audio feedback")
	if is_instance_valid(game.audio):game.audio.stop()
	await create_timer(.35).timeout
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	print("FABLE02_UI %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
