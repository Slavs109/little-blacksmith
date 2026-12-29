extends SceneTree
## Tests authoritative work assignments, resource effects, save compatibility
## and actual touch delivery of council orders. No test-only alternate economy.
const Sim=preload("res://sim/world_sim.gd")
var checks:=0
var failures:=0
var game
func _initialize()->void:run.call_deferred()
func ck(value:bool,label:String)->void:
	checks+=1
	if not value:failures+=1;printerr("FAIL ",label)

func place_site(s,kind:String,anchor:Vector2i,far:bool=false)->int:
	var point:=Vector2i(-1,-1)
	var best:float=-1.0 if far else INF
	for y in range(s.grid_height):
		for x in range(s.grid_width):
			var p:=Vector2i(x,y)
			var d:=Vector2(p-anchor).length_squared()
			if (d>best if far else d<best) and s.can_place(kind,x,y):
				point=p;best=d
	if point.x<0 or not s.place(kind,point.x,point.y):return -1
	return s.buildings.size()-1

func fixture(seed:int):
	var s=Sim.new()
	s.initialize(seed)
	for item in [["farm",Vector2i(8,4)],["bakery",Vector2i(7,7)],["lumber",Vector2i(6,6)],["quarry",Vector2i(15,10)]]:
		var id:=place_site(s,item[0],item[1])
		ck(id>0,"valid production site "+String(item[0]))
		if id<0:return s
		for i in range(120):
			s.tick(1)
			if s.buildings[id].complete:break
		ck(bool(s.buildings[id].complete),"production site built through work")
	# Earn all construction materials through real free-play production.
	for i in range(600):
		s.tick(1)
		if s.resources.wood>=48 and s.resources.stone>=18 and s.clock==0 and s.day%3!=0:break
	ck(s.resources.wood>=48 and s.resources.stone>=18 and s.day%3!=0,"earned six cottage costs")
	for i in range(6):ck(place_site(s,"house",Vector2i(10,7),true)>0,"paid distant pending cottage")
	return s

func assignments(s)->Dictionary:
	var out={"food":0,"materials":0,"builders":0,"guards":0}
	for v in s.villagers:
		if not v.alive or v.work_id<0:continue
		var b:Dictionary=s.buildings[v.work_id]
		if not b.complete or b.upgrading:out.builders+=1
		elif b.type in ["farm","bakery"]:out.food+=1
		elif b.type in ["lumber","quarry"]:out.materials+=1
		elif b.type=="guard_post":out.guards+=1
	return out

func settle()->void:
	await process_frame
	await process_frame

func click(button:BaseButton)->void:
	await settle()
	ck(button.is_visible_in_tree() and not button.disabled,"policy touch target available")
	if game._scroll.is_ancestor_of(button):
		game._scroll.ensure_control_visible(button)
		await settle()
		if DisplayServer.get_name()!="headless":ck(game._scroll.get_global_rect().encloses(button.get_global_rect()),"touch target inside drawer")
	if DisplayServer.get_name()=="headless":button.pressed.emit()
	else:
		for down in [true,false]:
			var ev:=InputEventScreenTouch.new()
			ev.index=0;ev.position=button.get_viewport().get_screen_transform()*button.get_global_transform_with_canvas()*(button.size*.5);ev.pressed=down
			Input.parse_input_event(ev)
			Input.flush_buffered_events()
			await process_frame
	await settle()

func shot(name:String)->void:
	var path:=OS.get_environment("REBUILD_UI_SHOTS")
	if DisplayServer.get_name()=="headless" or path.is_empty():return
	await settle()
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(path)
	var im:=root.get_texture().get_image()
	ck(im!=null and im.get_size()==root.size,"actual viewport")
	if im!=null:ck(im.save_png(path.path_join(name+".png"))==OK,"evidence captured")

func run()->void:
	for seed in [7,23,47]:
		var base=fixture(seed)
		var start:Dictionary=base.snapshot()
		var baseline=Sim.new();var food=Sim.new();var mats=Sim.new()
		for s in [baseline,food,mats]:ck(s.restore(start),"same earned village")
		ck(food.set_labour_policy("provisions") and mats.set_labour_policy("materials"),"policy selected")
		ck(baseline.labour_forecast().builders==6 and baseline.labour_forecast().food==0,"balanced all pending builds first")
		ck(food.labour_forecast().builders==4 and food.labour_forecast().food==2,"food policy reserves farm and bakery")
		ck(mats.labour_forecast().builders==2 and mats.labour_forecast().food==2 and mats.labour_forecast().materials==2,"materials policy reserves essential producers")
		for s in [baseline,food,mats]:s.tick(1)
		var af=assignments(food);var am=assignments(mats)
		ck(af.food==2 and af.builders==4 and am.materials==2 and am.food==2 and am.builders==2,"forecast matches real work states")
		for s in [baseline,food,mats]:s.tick(7)
		ck(food.resources.food>baseline.resources.food,"food policy actually produces more cooked meals")
		ck(mats.resources.wood>baseline.resources.wood and mats.resources.stone>baseline.resources.stone,"materials council actually earns wood and stone")
		print("COUNCIL seed=",seed," balanced=",baseline.resources," food=",food.resources," materials=",mats.resources)
		var current=mats.snapshot()
		var clone=Sim.new()
		ck(clone.restore(JSON.parse_string(JSON.stringify(current))) and clone.snapshot()==current,"active policy exact JSON save")
		mats.tick(30);clone.tick(30)
		ck(mats.snapshot()==clone.snapshot(),"policy simulation deterministic resume")
		var before:Dictionary=clone.snapshot()
		var bad:Dictionary=before.duplicate(true);bad.labour_policy="unknown"
		ck(not clone.restore(bad) and clone.snapshot()==before,"malformed policy atomically rejected")
		ck(not clone.set_labour_policy("materials") and clone.snapshot()==before,"reselect policy does not reset jobs or spam events")
		ck(clone.set_labour_policy("balanced"),"player can restore construction priority")
		var old=start.duplicate(true);old.erase("labour_policy")
		ck(clone.restore(old) and clone.labour_policy=="balanced","legacy v1 defaults balanced")

	for value in Sim.LABOUR_POLICIES:
		var s=Sim.new();s.initialize(7)
		ck(s.place("guard_post",8,7),"actual local defense")
		s.tick(30)
		if value!="balanced":ck(s.set_labour_policy(value),"switch before raid")
		while s.day<3:s.step_day()
		ck(s.labour_forecast().guards>=1,"defense staffing preserved")
		while s.day==3 and s.clock<36:s.tick(1)
		ck(s.last_raid.protected,"policy retains actual raid defense")

	# Independent UI with real touch on desktop renderer and native save.
	if not OS.get_environment("XDG_DATA_HOME").contains("fablestead-rebuild") or FileAccess.file_exists("user://settlement_autosave_v1.json"):
		ck(false,"test sandbox must be isolated");quit(1);return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.set_process(false)
	game.set_speed(0)
	# Build the stress-test village via normal simulation methods, then display
	# that authoritative world; actual user touches select the orders.
	game.sim=fixture(7)
	game.world.set_world(game.sim)
	game._record_finishes(false)
	game._refresh()
	await click(game._nav_buttons.people)
	ck(game._policy_buttons.balanced.button_pressed,"balanced selected on entry")
	await click(game._policy_buttons.provisions)
	ck(game.sim.labour_policy=="provisions" and game._policy_buttons.provisions.button_pressed and not game._policy_buttons.balanced.button_pressed,"actual food policy touch and pressed state")
	ck(game._policy_forecast.text.contains("Food 2") and game._policy_forecast.text.contains("Builders 4"),"live policy forecast visible")
	await shot("01-food-first")
	await click(game._policy_buttons.materials)
	ck(game.sim.labour_policy=="materials" and game._policy_forecast.text.contains("Materials 2"),"actual material policy touch and forecast")
	game.set_speed(1)
	game._process(.25);game._process(.25);game._process(.25);game._process(.25)
	game.set_speed(0)
	ck(assignments(game.sim).materials==2,"UI order changes actual workers after running time")
	var restored=game._read_world(game.AUTOSAVE_FILE)
	ck(restored!=null and restored.labour_policy=="materials","automatic save includes actual UI choice")
	await shot("02-materials-first")
	game.set_language("es")
	ck(game._policy_buttons.provisions.text=="Comida" and game._policy_forecast.text.contains("Recursos 2"),"Spanish council controls")
	await shot("03-council-spanish")
	game.feedback.stop();game.ambient.set_enabled(false)
	for frame in range(12):
		await process_frame
		if DisplayServer.get_name()!="headless":OS.delay_msec(20)
	game.queue_free();await process_frame
	print("COUNCIL_POLICY_TEST ",checks," checks / ",failures," failures")
	quit(1 if failures else 0)
