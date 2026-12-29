extends SceneTree
## Actual native view framing and HUD-safe label regression. No simulation
## changes, and GUI routing tests use real viewport event injection.
var game
var view
var checks:=0
var failures:=0
var out:=""
func _initialize()->void:
	run.call_deferred()
func ok(value:bool,label:String)->void:
	checks+=1
	if not value:
		failures+=1
		print("FAIL: ",label)
func frame(name:String)->void:
	view.queue_redraw()
	await process_frame
	await process_frame
	if DisplayServer.get_name()=="headless" or out.is_empty():return
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var width:=int(OS.get_environment("FABLE_FULLSCREEN_WIDTH"))
	ok(im!=null and im.get_size()==Vector2i(width,720),"real native viewport "+name)
	if im!=null:
		DirAccess.make_dir_recursive_absolute(out)
		ok(im.save_png(out.path_join(name+".png"))==OK,"real capture "+name)
	print("FULLSCREEN_CAMERA_FRAME ",name," viewport=",view.size," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
func touch(index:int,p:Vector2,pressed:bool)->void:
	var e:=InputEventScreenTouch.new()
	e.index=index
	e.position=view.get_global_transform()*p
	e.pressed=pressed
	root.push_input(e,true)
	await process_frame
func drag(index:int,p:Vector2,relative:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=index
	e.position=view.get_global_transform()*p
	e.relative=relative
	root.push_input(e,true)
	await process_frame
func run()->void:
	out=OS.get_environment("FABLE_FULLSCREEN_SHOTS")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	await process_frame
	await process_frame
	game.set_speed(0)
	game.set_process(false)
	view=game.view
	view.set_process(false)
	var full:=Rect2(Vector2.ZERO,view.size)
	if OS.get_environment("FABLE_FULLSCREEN_EXPECT_FULL")=="1":
		ok(view.get_global_rect().position.distance_to(game.get_global_rect().position)<.1 and view.size.distance_to(game.size)<.1,"village map occupies full actual root")
	var saved:Dictionary=game.sim.snapshot()
	var original_safe:=view._safe_rect as Rect2
	var original_occlusions:Array[Rect2]=view._label_occlusions.duplicate()
	var safe:=Rect2(Vector2(8,8),Vector2(maxf(100,view.size.x*.68-16),maxf(100,view.size.y-16)))
	var focus:=Vector2(10,10)
	view.focus_world(focus,.85)
	var old_origin:Vector2=view._origin
	var old_pan:Vector2=view.pan
	var old_zoom:float=view.zoom
	view.set_safe_area(safe)
	view._fit()
	ok(view._origin.distance_to(old_origin)<.0001 and view.pan==old_pan and view.zoom==old_zoom,"HUD change preserves visual camera")
	view.focus_world(focus,.85)
	ok(view._project(focus).distance_to(safe.get_center())<.001,"explicit focus puts target in free viewport")
	view.zoom_by(1.12)
	ok(view._project(focus).distance_to(safe.get_center())<.001,"button zoom preserves free-area world anchor")
	view.focus_world(focus,1.0)
	var point:=safe.get_center()+Vector2(30,12)
	var world:Vector2=view._unproject(point)
	view._zoom_at(point,1.2)
	ok(view._project(world).distance_to(point)<.001,"pinch/wheel uses actual cursor anchor")
	# The selected label is first and free of both HUD and competing labels.
	var hud:=Rect2(safe.position+Vector2(8,8),Vector2(94,42))
	var requests:Array[Dictionary]=[
		{"id":"selected","text":"Ivo · Farming","anchor":safe.get_center(),"priority":100,"important":true},
		{"id":"other","text":"Woodlot","anchor":safe.get_center()+Vector2(6,0),"priority":30,"important":false},
		{"id":"hood","text":"Camp","anchor":hud.get_center(),"priority":20,"important":false}]
	var huds:Array[Rect2]=[hud]
	var labels:Array[Dictionary]=view._layout_labels(requests,view.size,safe,huds)
	ok(labels.any(func(row):return row.id=="selected"),"selected label retained in free viewport")
	for i in labels.size():
		var rect:Rect2=labels[i].rect
		ok(safe.encloses(rect) and not rect.grow(2).intersects(hud),"label stays inside safe bounds, outside HUD")
		for j in range(i):
			ok(not rect.grow(1).intersects(labels[j].rect),"label geometry nonoverlap")
	# An unrelated release (originated on a control) must never become a
	# map tap, cancel another finger or complete a map selection.
	var first:=InputEventScreenTouch.new()
	first.index=0
	first.position=safe.get_center()
	first.pressed=true
	view._gui_input(first)
	var stray:=InputEventScreenTouch.new()
	stray.index=1
	stray.position=safe.get_center()+Vector2(10,10)
	stray.pressed=false
	view._gui_input(stray)
	ok(view._touches.has(0) and view._touches.size()==1,"unowned release does not complete another gesture")
	var end:=InputEventScreenTouch.new()
	end.index=0
	end.position=first.position
	end.pressed=false
	view._touch_drag=true
	view._gui_input(end)
	ok(view._touches.is_empty(),"real touch release clears map gesture")
	view.set_safe_area(original_safe,original_occlusions)
	view.focus_world(focus,.75)
	ok(game.sim.snapshot()==saved,"safe framing and gestures preserve authoritative simulation")
	await frame("01-map-safe-framing")
	if OS.get_environment("FABLE_FULLSCREEN_EXPECT_FULL")=="1":
		game._close_inspector()
		await process_frame
		var camera_before:Vector2=view._origin
		var closed:Rect2=view._safe_area()
		ok(not game._inspector.visible,"floating inspector starts hideable")
		game._toggle_tab("Build")
		await process_frame
		await process_frame
		ok(game._inspector.visible,"actual Build drawer opens")
		ok(view._safe_area().size.x<closed.size.x and view._origin.distance_to(camera_before)<.001,"drawer constricts free area without camera jump")
		view.focus_world(focus,.75)
		ok(view._project(focus).distance_to(view._safe_area().get_center())<.001,"actual drawer focus targets uncovered region")
		await frame("03-map-inspector")
		if DisplayServer.get_name()!="headless":
			# Touch and drag on an actual blocking inspector blank edge.
			# It cannot pan or select the full-screen village behind it.
			var rect:Rect2=game._inspector.get_global_rect()
			var a:Vector2=rect.position+Vector2(5,52)-view.get_global_rect().position
			var b:Vector2=a+Vector2(0,25)
			var original_pan:Vector2=view.pan
			await touch(0,a,true)
			await drag(0,b,b-a)
			await touch(0,b,false)
			ok(view.pan==original_pan and view._touches.is_empty(),"native inspector captures touch; no map drag")
			var top:Rect2=game._header_overlay.get_global_rect()
			var t:Vector2=top.position+Vector2(4,4)-view.get_global_rect().position
			await touch(0,t,true)
			await touch(0,t,false)
			ok(view._touches.is_empty() and view.pan==original_pan,"native header touch cannot pan map")
		camera_before=view._origin
		game._close_inspector()
		await process_frame
		ok(not game._inspector.visible and view._origin.distance_to(camera_before)<.001,"closing drawer does not jump camera")
		ok(view._safe_area().size.x>closed.size.x-1,"drawer close restores free area")
		view.focus_world(focus,.75)
	if DisplayServer.get_name()!="headless" and OS.get_environment("FABLE_FULLSCREEN_EXPECT_FULL")=="1":
		var open:Rect2=view._safe_area()
		var a:=open.get_center()+Vector2(-60,50)
		var b:=a+Vector2(85,25)
		var last_pan:Vector2=view.pan
		await touch(0,a,true)
		await drag(0,b,b-a)
		await touch(0,b,false)
		ok(view.pan.distance_to(last_pan)>10,"actual uncovered viewport pans via touch")
		ok(view._touches.is_empty(),"actual drag touch cleaned")
		var p:=open.get_center()+Vector2(-55,25)
		var q:=open.get_center()+Vector2(55,25)
		var last_zoom:float=view.zoom
		await touch(0,p,true)
		await touch(1,q,true)
		await drag(1,q+Vector2(50,0),Vector2(50,0))
		await touch(1,q+Vector2(50,0),false)
		await touch(0,p,false)
		ok(view.zoom>last_zoom+.12,"actual uncovered viewport pinch zooms")
		ok(view._touches.is_empty(),"pinch releases cleanly")
		ok(game.sim.snapshot()==saved,"native drag and pinch never buy or change simulation")
		await frame("02-map-pinch")
	print("FULLSCREEN_CAMERA checks=",checks," failures=",failures)
	if is_instance_valid(game.audio):game.audio.stop()
	await create_timer(.35).timeout
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	quit(1 if failures else 0)
