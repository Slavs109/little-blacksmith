extends SceneTree
var game
var checks:=0
var failures:=0
func _initialize():run.call_deferred()
func ck(v:bool,label:String):
	checks+=1
	if not v:failures+=1;printerr("FAIL ",label)
func settle():
	await process_frame;await process_frame
func tap(button:BaseButton):
	await settle()
	ck(button.is_visible_in_tree() and not button.disabled,"visible action "+str(button.name))
	if game._scroll.is_ancestor_of(button):
		game._scroll.ensure_control_visible(button);await settle()
	if DisplayServer.get_name()=="headless":button.pressed.emit()
	else:
		var at:=button.get_global_rect().get_center()
		for pressed_value in [true,false]:
			var ev:=InputEventScreenTouch.new();ev.index=0;ev.position=at;ev.pressed=pressed_value;Input.parse_input_event(ev);Input.flush_buffered_events();await process_frame
	await settle()
func shot(label:String):
	var folder:=OS.get_environment("REBUILD_RECOVERY_SHOTS")
	if DisplayServer.get_name()=="headless" or folder.is_empty():return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(folder)
	var im:=root.get_texture().get_image()
	ck(im!=null and im.get_size()==root.size and im.save_png(folder.path_join(label+".png"))==OK,"actual render "+label)
func place(kind:String)->int:
	for radius in range(22):
		for y in range(game.sim.grid_height):
			for x in range(game.sim.grid_width):
				if absi(x-10)+absi(y-7)==radius and game.sim.place(kind,x,y):return game.sim.buildings.size()-1
	return -1
func run():
	game=load("res://main.tscn").instantiate();root.add_child(game);await settle();game.set_process(false)
	for n in range(6):ck(place("farm")>0,"legal construction "+str(n))
	game.world.sync_world();game._refresh()
	ck(game._goal_action.text=="Relief","contextual relief CTA")
	await tap(game._goal_action)
	ck(game._drawer_mode=="overview" and game._relief_action.visible,"relief found in ledger")
	await shot("01-emergency-supplies")
	await tap(game._relief_action)
	ck(game.sim.resources.wood>=6 and not game._relief_action.visible,"actual relief applied once")
	game._building_selected(1);await settle()
	ck(game._cancel_action.visible,"unfinished building has cancellation")
	await shot("02-cancel-construction")
	await tap(game._cancel_action)
	ck(game._confirm_dialog.visible and game.sim.buildings.size()==7,"explicit confirmation protects state")
	await shot("03-confirm-cancellation")
	game._confirm_dialog.canceled.emit();game._confirm_dialog.hide();await settle()
	ck(game.sim.buildings.size()==7,"cancel confirmation keeps original structure")
	await tap(game._cancel_action)
	game._confirm_dialog.confirmed.emit();game._confirm_dialog.hide();await settle()
	ck(game.sim.buildings.size()==6 and game.sim.resources.wood==11,"confirmed cancellation returns actual supplies")
	ck(game._read_world(game.AUTOSAVE_FILE).snapshot()==game.sim.snapshot(),"automatic lifecycle snapshot exact")
	game.feedback.stop();game.ambient.set_enabled(false)
	for drain in range(12):
		await process_frame
		if DisplayServer.get_name()!="headless":OS.delay_msec(20)
	game.queue_free();await process_frame
	print("RECOVERY_UI_TEST ",checks," checks / ",failures," failures")
	quit(1 if failures else 0)
