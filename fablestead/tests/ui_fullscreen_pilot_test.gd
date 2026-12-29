extends SceneTree
## Actual bounded world overlay and native control dispatch. No owner saves.
var game
var checks:=0
var failures:=0
func _initialize()->void:
	run.call_deferred()
func ok(v:bool,msg:String)->void:
	checks+=1
	if not v:
		failures+=1
		print("FAIL: ",msg)
func settle()->void:
	await process_frame
	await process_frame
func shot(name:String)->void:
	var dir:=OS.get_environment("FABLESTEAD_FULLSCREEN_SHOTS")
	if DisplayServer.get_name()=="headless" or dir.is_empty():return
	await settle()
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(dir)
	var im:=root.get_texture().get_image()
	ok(im!=null and im.get_size()==root.size,"native fullscreen image "+name)
	if im!=null:ok(im.save_png(dir.path_join(name+".png"))==OK,"written "+name)
func click(button:BaseButton)->void:
	ok(button.is_visible_in_tree(),"visible control "+String(button.name))
	if DisplayServer.get_name()=="headless":
		button.pressed.emit()
		await settle()
		return
	# Real injected screen-touch event enters Godot's native Input pipeline and
	# project mouse-emulation config; no signal emission on rendered path.
	# This validates desktop native input dispatch, not a physical Android OS.
	var pos:Vector2=button.get_global_rect().get_center()
	for down:bool in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=0
		e.pressed=down
		e.position=pos
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame
	await settle()
func touch(index:int,at:Vector2,down:bool)->void:
	var e:=InputEventScreenTouch.new()
	e.index=index
	e.position=at
	e.pressed=down
	root.push_input(e,true)
	await process_frame
func drag(index:int,at:Vector2,relative:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=index
	e.position=at
	e.relative=relative
	root.push_input(e,true)
	await process_frame
func layout(locale:String)->void:
	game.set_language(locale)
	await settle()
	var world:Rect2=game.view.get_global_rect()
	ok(world.position.is_equal_approx(Vector2.ZERO) and world.size.is_equal_approx(game.size),"map covers complete viewport "+locale)
	var all_rects:Array[Rect2]=[]
	var covered:=0.0
	for panel:PanelContainer in [game._header_overlay,game._goal_overlay,game._status_overlay,game._zoom_overlay,game._dock_overlay,game._inspector]:
		if not panel.visible:continue
		var rect:=panel.get_global_rect()
		ok(world.encloses(rect),String(panel.name)+" inside viewport "+locale)
		ok(panel.mouse_filter==Control.MOUSE_FILTER_STOP,String(panel.name)+" stops pointer")
		for other:Rect2 in all_rects:ok(not rect.intersects(other),String(panel.name)+" disjoint visible panels")
		all_rects.append(rect)
		covered+=rect.get_area()
	ok(covered/world.get_area()<(.49 if game._inspector.visible else .30),"bounded overlay area "+locale)
	for b:Button in game._tab_buttons.values():
		ok(b.get_global_rect().size.y>=44 and game._dock_overlay.get_global_rect().encloses(b.get_global_rect()),"dock target inside "+String(b.name))
	for b:BaseButton in [game._goal_button,game._view_home,game._language_button]:
		ok(b.get_global_rect().size.y>=44,"44 logical-pixel target "+String(b.name))
func run()->void:
	if OS.get_environment("XDG_DATA_HOME").is_empty() or FileAccess.file_exists("user://fablestead_slot_1.json"):
		ok(false,"fresh isolated user data required");quit(1);return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.set_speed(0)
	var original:Dictionary=game.sim.snapshot()
	ok(not game._inspector.visible and game._active_tab=="Build","founding defaults to world, not sidebar")
	await layout("en")
	await layout("es")
	await layout("en")
	await shot("01-world-default")
	await click(game._tab_buttons.Build)
	ok(game._inspector.visible and game._active_tab=="Build","dock opens actual inspector")
	await layout("en")
	await layout("es")
	await layout("en")
	await click(game._tab_buttons.Build)
	ok(not game._inspector.visible,"same tab closes inspector")
	await click(game._goal_button)
	ok(game._inspector.visible and game._selected_site_id=="house_0","quick goal reveals actual house plot")
	ok(game.sim.snapshot()==original,"inspect and locate do not spend")
	await shot("02-build-inspector")
	await click(game._inspector_close)
	ok(not game._inspector.visible,"close button hides drawer")
	await click(game._tab_buttons.People)
	ok(game._inspector.visible and game._active_tab=="People","people dock opens")
	await click(game._tab_buttons.Policies)
	ok(game._active_tab=="Policies" and game._inspector.visible,"different dock changes panel")
	await click(game._inspector_close)
	ok(game.sim.snapshot()==original,"all dock navigation nonspending")
	if DisplayServer.get_name()!="headless":
		game._focus_camp()
		var at:Vector2=game.size*.5
		var pan:Vector2=game.view.pan
		var zoom:float=game.view.zoom
		await touch(0,at-Vector2(60,10),true)
		await drag(0,at+Vector2(35,20),Vector2(95,30))
		await touch(0,at+Vector2(35,20),false)
		ok(game.view.pan.distance_to(pan)>10,"exposed full-map actual screen drag")
		await touch(0,at-Vector2(45,0),true)
		await touch(1,at+Vector2(45,0),true)
		await drag(1,at+Vector2(100,0),Vector2(55,0))
		await touch(1,at+Vector2(100,0),false)
		await touch(0,at-Vector2(45,0),false)
		ok(game.view.zoom>zoom*1.2,"exposed full-map actual screen pinch")
		ok(game.sim.snapshot()==original,"drag/pinch never spends")
		await click(game._tab_buttons.Build)
		var before_pan:Vector2=game.view.pan
		var shield:Vector2=game._inspector_title.get_global_rect().get_center()
		await touch(0,shield,true)
		await drag(0,shield+Vector2(30,25),Vector2(30,25))
		await touch(0,shield+Vector2(30,25),false)
		ok(game.view.pan.is_equal_approx(before_pan),"drawer shields pointer from map")
		ok(game.sim.snapshot()==original,"drawer gesture nonspending")
		await click(game._inspector_close)
		await click(game._goal_button)
	else:
		await click(game._goal_button)
	var count:int=game.sim.buildings.size()
	var cost:int=int(game.sim.resources.wood)
	await click(game._build_action)
	ok(game.sim.buildings.size()==count+1 and int(game.sim.resources.wood)==cost-10,"explicit real Build spends exactly house cost once")
	await click(game._inspector_close)
	ok(game.save_slot(1),"save actual new house")
	var saved:Dictionary=game.sim.snapshot()
	await click(game._tab_buttons.People)
	ok(game.load_slot(1) and game.sim.snapshot()==saved and not game._inspector.visible,"load preserves save and returns full world")
	game.new_settlement(31,"mixed","normal")
	ok(not game._inspector.visible and game.sim.buildings.size()==1 and game.speed==0,"new seed world-first and paused")
	await shot("03-new-world")
	# Let the real mixer process stop before removing the last game scene.
	# An earlier immediate-free/quit run identified asynchronous Dummy driver
	# AudioStreamWAV/playback references at exit, so drain rather than suppress.
	if is_instance_valid(game.audio):
		game.audio.stop()
		for frame:int in range(8):
			await process_frame
			if DisplayServer.get_name()!="headless":OS.delay_msec(15)
	game.queue_free()
	await process_frame
	print("FABLESTEAD_FULLSCREEN_UI %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
