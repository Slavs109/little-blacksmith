extends SceneTree
## Fresh rebuild native scene and actual authoritative resource/defense loop.
## Rendered tests inject screen-touch events through the native input pipeline.
var game
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func ok(v:bool,label:String)->void:
	checks+=1
	if not v:
		failures+=1
		print("FAIL: ",label)
func settle()->void:
	await process_frame
	await process_frame
func shot(name:String)->void:
	var path:=OS.get_environment("REBUILD_UI_SHOTS")
	if DisplayServer.get_name()=="headless" or path.is_empty():return
	await settle()
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(path)
	var im:=root.get_texture().get_image()
	ok(im!=null and im.get_size()==root.size,"actual viewport "+name)
	if im!=null:ok(im.save_png(path.path_join(name+".png"))==OK,"screenshot "+name)
func click(b:BaseButton)->void:
	await settle()
	ok(b.is_visible_in_tree() and not b.disabled,"available "+String(b.name))
	if game._scroll.is_ancestor_of(b):
		game._scroll.ensure_control_visible(b)
		await settle()
		if DisplayServer.get_name()!="headless":ok(game._scroll.get_global_rect().encloses(b.get_global_rect()),"button inside scroll clip "+String(b.name))
	if DisplayServer.get_name()=="headless":
		b.pressed.emit()
		await settle()
		return
	var at:=b.get_viewport().get_screen_transform()*b.get_global_transform_with_canvas()*(b.size*.5)
	for down:bool in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=0;ev.position=at;ev.pressed=down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await process_frame
	await settle()
func select_cell(cell:Vector2i)->void:
	game.world.focus_cell(cell,.98)
	await settle()
	if DisplayServer.get_name()=="headless":game._cell_selected(cell)
	else:
		var at:Vector2=game.world.project_cell(Vector2(cell))
		for down:bool in [true,false]:
			var e:=InputEventScreenTouch.new()
			e.index=0;e.position=at;e.pressed=down
			root.push_input(e,true)
			await process_frame
	await settle()
func site(kind:String,near:Vector2i)->Vector2i:
	var best:=Vector2i(-1,-1)
	var nearest:=INF
	for y in game.sim.grid_height:
		for x in game.sim.grid_width:
			var p:=Vector2i(x,y)
			var distance:=Vector2(p-near).length_squared()
			if distance<nearest and game.sim.can_place(kind,x,y):
				nearest=distance;best=p
	return best
func actual_seconds(seconds:int)->void:
	# Advance authoritative native simulation through main process, not a UI
	# side model. Automatic scene processing disabled to isolate fixed steps.
	game.set_speed(1)
	for frame:int in seconds*4:game._process(.25)
	game.set_speed(0)
	game.world.sync_world()
	game._refresh()
func complete_build(kind:String,near:Vector2i)->void:
	if game._drawer_mode!="build":await click(game._nav_buttons.build)
	await click(game._catalog_buttons[kind])
	var before:Dictionary=game.sim.snapshot()
	var cell:=site(kind,near)
	ok(cell.x>=0,"real valid site "+kind)
	if cell.x<0:return
	await select_cell(cell)
	ok(game._selected_cell==cell and game.world.preview_valid and not game._place_action.disabled,"native placement preview "+kind)
	ok(game.sim.snapshot()==before,"site tap never spends "+kind)
	var spec:Dictionary=game._find_type(kind)
	await click(game._place_action)
	ok(game.sim.buildings.size()==before.buildings.size()+1,"one explicit placement "+kind)
	for key in spec.cost:ok(int(game.sim.resources[key])==int(before.resources[key])-int(spec.cost[key]),"actual cost "+kind+" "+String(key))
	var b:Dictionary=game.sim.buildings[-1]
	ok(not bool(b.complete),"construction initially incomplete "+kind)
	var limit:=60
	var waited:=0
	while not bool(game.sim.buildings[-1].complete) and waited<limit:
		actual_seconds(1)
		waited+=1
	ok(bool(game.sim.buildings[-1].complete),"workers actually complete "+kind+" within bounded "+str(waited)+"s")
func run()->void:
	if not OS.get_environment("XDG_DATA_HOME").contains("fablestead-rebuild") or FileAccess.file_exists("user://settlement_rebuild_v1.json"):
		ok(false,"fresh isolated rebuild save directory");quit(1);return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.set_process(false)
	game.set_speed(0)
	ok(game.world.size.is_equal_approx(game.size),"actual full-root map")
	ok(not game._drawer.visible and game.sim.buildings.size()==1,"fresh world-only founding")
	ok(game._threat_line.text.contains("0/1"),"actual initial guard requirement")
	game.set_speed(1)
	ok(game._clock_status.text=="RUNNING" and game._message.text.begins_with("Village active"),"running status consistent")
	game.set_speed(0)
	ok(game._clock_status.text=="PAUSED" and game._message.text.begins_with("Village paused"),"pause status consistent")
	var initial:Dictionary=game.sim.snapshot()
	await shot("01-new-world")
	await click(game._goal_action)
	ok(game._drawer_mode=="build" and game._selected_type=="farm" and game._place_action.disabled,"goal opens true recommended farmhouse plan")
	ok(game._build_footer.visible and not game._scroll.is_ancestor_of(game._place_action) and game._drawer.get_global_rect().encloses(game._place_action.get_global_rect()),"sticky confirm stays visible outside catalog scroll")
	ok(game.sim.snapshot()==initial,"goal review nonspending")
	await select_cell(Vector2i(10,7))
	ok(game._selected_cell==Vector2i(10,7) and not game.world.preview_valid and game._place_action.disabled,"occupied camp invalid preview")
	ok(game.sim.snapshot()==initial,"invalid preview nonspending")
	var p:=site("farm",Vector2i(8,5))
	ok(p.x>=0,"valid real field site")
	await select_cell(p)
	ok(game._selected_cell==p and game.world.preview_valid and not game._place_action.disabled,"valid field preview")
	ok(game.sim.snapshot()==initial,"valid preview nonspending")
	await shot("02-field-preview")
	await click(game._place_action)
	var field:Dictionary=game.sim.buildings[-1]
	ok(field.type=="farm" and not field.complete and game.sim.buildings.size()==2,"explicit field construction started")
	ok(int(game.sim.resources.wood)==int(initial.resources.wood)-5 and int(game.sim.resources.stone)==int(initial.resources.stone)-2,"actual field exact cost")
	var building_in_progress:Dictionary=game.sim.snapshot()
	await click(game._goal_action)
	ok(game._drawer_mode=="inspect" and game._selected_building==int(field.id),"goal inspects existing incomplete project instead of duplicate")
	ok(game.sim.snapshot()==building_in_progress,"progress inspection nonspending")
	await shot("03-construction")
	await click(game._speed_buttons[1])
	ok(game.speed==1 and game.world.simulation_running,"time control starts authoritative simulation")
	actual_seconds(24)
	ok(game.sim.buildings[1].complete,"actual construction completed from running time")
	await complete_build("bakery",Vector2i(10,5))
	await complete_build("house",Vector2i(7,7))
	await click(game._watch_action)
	ok(game._drawer_mode=="build" and game._selected_type=="guard_post","watch action opens actual guard post plan")
	await complete_build("guard_post",Vector2i(12,7))
	ok(game.sim.buildings.any(func(b):return b.type=="guard_post" and b.complete),"watch post built by actual workers")
	var guide:Dictionary=game.sim.objective()
	ok(int(guide.current)>=3,"actual objective reflects completed structures")
	game._close_drawer()
	game.world.reset_camera()
	await shot("04-growing-village")
	var threat:Dictionary=game.sim.threat_status()
	actual_seconds(maxi(1,int(threat.seconds)+1))
	var resolved:Dictionary=game.sim.last_raid
	ok(not resolved.is_empty() and bool(resolved.protected),"staffed watch post resolved actual scheduled threat")
	ok(bool(game.sim.protected_once),"actual defense progress persists")
	await click(game._nav_buttons.overview)
	ok(game._overview_text.text.contains("Threat repelled") or game._overview_text.text.contains("threat repelled"),"actual defense outcome displayed")
	ok(game._overview_text.text.contains("Beds occupied 6/6") and game._overview_text.text.contains("Free beds 0") and game._overview_text.text.contains("Roster 6/24"),"bed capacity and resident roster distinct")
	await shot("05-defense-ledger")
	await click(game._nav_buttons.people)
	ok(game._people_text.text.contains(String(game.sim.villagers[0].name)) and game._people_text.text.contains("Hunger"),"actual named citizen needs visible")
	await shot("06-people")
	# Save and reload through actual native settings action.
	game.set_speed(3)
	await click(game._nav_buttons.gear)
	ok(game._settings.visible and game.speed==0,"settings pauses actual world")
	var saved:Dictionary=game.sim.snapshot()
	ok(game.save_world(),"verified write fresh separate save")
	actual_seconds(3)
	game.set_speed(0)
	ok(game.load_world() and game.sim.snapshot()==saved,"exact native save restore")
	await click(game._sound_toggle)
	ok(game.feedback.muted,"real feedback mute button")
	await click(game._sound_toggle)
	ok(not game.feedback.muted,"feedback mute reversible")
	game.set_language("es")
	ok(game._nav_buttons.build.text=="Obras" and game._threat_line.text.begins_with("Amenaza"),"localized real interface")
	ok(game._message.text=="Aldea cargada.","retranslate previous actual load notification")
	game._refresh_overview()
	ok(game._event_text.text.contains("Día") and not game._event_text.text.contains("Threat repelled") and not game._event_text.text.contains("Construction complete"),"Spanish event history uses actual localized records")
	await shot("07-settings-spanish")
	game._close_settings()
	ok(not game._settings.visible and game.speed==0,"loaded world remains paused")
	game.feedback.stop();game.ambient.set_enabled(false)
	for frame:int in range(8):
		await process_frame
		if DisplayServer.get_name()!="headless":OS.delay_msec(15)
	game.queue_free()
	await process_frame
	print("REBUILD_UI %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
