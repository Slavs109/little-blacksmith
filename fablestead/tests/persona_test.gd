extends SceneTree
## Bounded reproducible model/scene personas, not human usability ratings.
## Dedicated XDG_DATA_HOME required. Tests only existing approved 0.2 feature scope.
const Sim = preload("res://sim/village_sim.gd")
const GOODS := ["food","wood","tools","coins","grain"]
const MAX_ACTIONS := 160
const DOWNSCOPE := 48
var checks:=0
var failures: Array[String]=[]
var persona:=""
var metrics:Dictionary={}
var game

func _initialize()->void:
	run.call_deferred()

func ck(condition:bool,label:String)->void:
	checks+=1
	if not condition:
		failures.append(persona+" "+label)
		printerr("FAIL ",persona," ",label)

func living(sim)->int:
	return sim.villagers.filter(func(v):return v.alive).size()

func totals(sim)->Dictionary:
	var out:Dictionary=sim.resources.duplicate(true)
	for hh in sim.households:
		out.food+=int(hh.food)
		out.coins+=int(hh.coins)
	return out

func valid_resources(sim, context:String)->void:
	for key:String in GOODS:
		ck(int(sim.resources.get(key,-1))>=0 and int(sim.resources.get(key,-1))<=Sim.MAX_RESOURCE,context+" stock "+key)
	for hh:Dictionary in sim.households:
		ck(int(hh.coins)>=0 and int(hh.food)>=0,context+" household nonnegative "+str(hh.id))

func check_day(sim)->Dictionary:
	var pre:=totals(sim)
	var report:Dictionary=sim.step_day()
	var post:=totals(sim)
	ck(post.food==pre.food+int(report.food_produced)-int(report.meals)-int(report.food_spoiled)-int(report.birth_food),"daily food conservation")
	ck(post.grain==pre.grain+int(report.grain_produced)-int(report.grain_milled)-int(report.grain_transport_loss),"daily grain conservation")
	ck(post.wood==pre.wood+int(report.wood_produced)-2*int(report.tools_produced)-int(report.heat_used),"daily wood conservation")
	ck(post.tools==pre.tools+int(report.tools_produced)-int(report.exported_tools),"daily tools conservation")
	ck(post.coins==pre.coins+int(report.trade_income),"daily coin conservation")
	valid_resources(sim,"day "+str(report.day))
	return report

func row_for(sim,id:String)->Dictionary:
	for row:Dictionary in sim.build_options():
		if row.id==id:return row
	return {}

func choose_ui(id:String)->bool:
	var row:=row_for(game.sim,id)
	if row.is_empty() or row.built:return false
	var before:Dictionary=game.sim.snapshot()
	game._select_site(id)
	game._locate_site()
	ck(game.sim.snapshot()==before,"inspect/locate is nonspending "+id)
	if game._build_action.disabled:
		ck(not row.available,"unavailable UI agrees with model "+id)
		return false
	var buildings:int=game.sim.buildings.size()
	var stock:Dictionary=game.sim.resources.duplicate()
	game._build_action.pressed.emit()
	if game.sim.buildings.size()!=buildings+1:
		ck(false,"native affordable construction "+id)
		return false
	ck(row_for(game.sim,id).built,"actual build occupies selected plot "+id)
	for key:String in row.cost:
		ck(int(game.sim.resources[key])==int(stock[key])-int(row.cost[key]),"UI cost exact "+id+" "+key)
	return true

func first_time_scene()->void:
	persona="BEGINNER"
	var results:Array=[]
	for seed:int in [7,31,47]:
		game.new_settlement(seed,"mixed","normal")
		await process_frame
		ck(game.speed==0 and game._active_tab=="Build" and game._goal_focus_id=="founding_home","new camp guided and paused")
		ck(game._goal_button.text=="Build","visible first-action prompt")
		var untouched:Dictionary=game.sim.snapshot()
		game._goal_button.pressed.emit()
		ck(game._selected_site_id=="house_0" and game._active_tab=="Build","quick goal reveals first home plot")
		ck(game.sim.snapshot()==untouched,"locate first goal does not spend")
		var wood:int=game.sim.resources.wood
		var coins:int=game.sim.resources.coins
		ck(not game._build_action.disabled,"first shelter affordable")
		game._build_action.pressed.emit()
		ck(game.sim.households[0].home>=0 and game.sim.resources.wood==wood-10 and game.sim.resources.coins==coins-5,"two explicit clicks lead to real home")
		ck(game._goal_focus_id!="founding_home","first goal advances")
		var built:Array[String]=["house_0"]
		# Follow visible documented hint: shelter, farm, woodlot, mill.
		for id:String in ["farm","lumber","mill"]:
			if choose_ui(id):built.append(id)
		ck(built.size()==4,"beginner can afford documented starter production chain")
		# A first real simulation week; decline rather than presume human choice.
		for i:int in 6:
			check_day(game.sim)
			game.view.sync_people()
			game._refresh()
			if game._dilemma_overlay.visible:
				var decline_index:=-1
				for j:int in game._dilemma_choices.size():
					if game._dilemma_choices[j].id=="decline":decline_index=j
				ck(decline_index>=0,"visible decline choice")
				if decline_index>=0:game._dilemma_choices[decline_index].button.pressed.emit()
				ck(not game._dilemma_overlay.visible,"explicit decline dismisses choice")
		ck(living(game.sim)==16,"beginner week retains initial population")
		ck(game.sim.last_report.grain_produced>0 and game.sim.last_report.grain_milled>0,"starter grain/mill produces real output")
		var summary={"seed":seed,"first_home_clicks":2,"built":built,"day":game.sim.day,"alive":living(game.sim),"food":game.sim.resources.food,"grain":game.sim.resources.grain,"wood":game.sim.resources.wood}
		results.append(summary)
		print("PERSONA_BEGINNER ",JSON.stringify(summary))
	metrics.beginner=results

func funded_build(sim,id:String,attempts:Dictionary)->bool:
	var row:=row_for(sim,id)
	if row.is_empty() or row.built:return false
	# Only real market trades. Retain winter wood/food reserve; never inject currency.
	if not row.available:
		var coin_need:int=maxi(0,int(row.cost.get("coins",0))-int(sim.resources.coins))
		if coin_need>0:
			var sale:int=mini(ceili(float(coin_need)/2.0),maxi(0,int(sim.resources.wood)-maxi(12,int(row.cost.get("wood",0)))))
			if sale>0 and sim.trade("wood",-sale):attempts.trades+=1
			else:
				var food_sale:int=mini(coin_need,maxi(0,int(sim.resources.food)-living(sim)*6))
				if food_sale>0 and sim.trade("food",-food_sale):attempts.trades+=1
		for key:String in ["wood","tools"]:
			var need:int=maxi(0,int(row.cost.get(key,0))-int(sim.resources[key]))
			if need>0 and sim.trade(key,need):attempts.trades+=1
	var pre:Dictionary=sim.snapshot()
	if sim.build_site(id):
		attempts.built+=1
		return true
	ck(sim.snapshot()==pre,"failed construction atomic "+id)
	attempts.blocked+=1
	return false

func efficiency_run(seed:int,economy:String,difficulty:String,verbose:bool)->Dictionary:
	var sim=Sim.new()
	sim.initialize(seed,economy,difficulty)
	var stats={"built":0,"trades":0,"blocked":0,"upgrades":0,"claims":0,"dilemmas":0}
	var start:="none"
	for day:int in DOWNSCOPE:
		var order:Array[String]=["farm","lumber","mill"]
		for hh:Dictionary in sim.households:order.append("house_%d"%int(hh.id))
		order.append_array(["road_west","road_east","workshop","market","granary","well","scout_cache"])
		# At most 3 successful construction actions per day, never advance through
		# unaffordable critical shelter/production by arbitrary direct state changes.
		var new_count:=0
		for id:String in order:
			var row:=row_for(sim,id)
			if row.is_empty() or row.built:continue
			if funded_build(sim,id,stats):
				new_count+=1
				if id.begins_with("house_") and start=="none":start=str(sim.day)
			if new_count>=3:break
		if sim.day>=5:
			for b:Dictionary in sim.buildings:
				if b.type=="farm" and int(b.level)==1:
					if sim.upgrade_building(int(b.id)):stats.upgrades+=1
			# Milestone progress can be claimed through public API only once.
			for goal:Dictionary in sim.goals():
				if goal.complete and not goal.claimed:
					if sim.claim_goal(String(goal.id)):stats.claims+=1
		if not sim.dilemma().is_empty():
			if sim.resolve_dilemma("decline"):stats.dilemmas+=1
		var report:=check_day(sim)
		ck(int(report.population)>=living(sim)-int(report.births),"daily reported population accounts for birth/death")
		if sim.day%12==1:
			var copy=Sim.new()
			var state:Dictionary=sim.snapshot()
			ck(copy.restore(JSON.parse_string(JSON.stringify(state))) and copy.snapshot()==state,"seasonal round-trip "+str(sim.day))
	if not sim.dilemma().is_empty():sim.resolve_dilemma("decline")
	var housed:int=sim.households.filter(func(h):return int(h.home)>=0).size()
	var out={"seed":seed,"economy":economy,"difficulty":difficulty,"day":sim.day,"housed":housed,"households":sim.households.size(),"alive":living(sim),"population":sim.villagers.size(),"winter":sim.completed_winter,"first_home_day":start,"actions":stats,"resources":sim.resources.duplicate(),"snapshot_sha256":JSON.stringify(sim.snapshot()).sha256_text()}
	if verbose:print("PERSONA_EFFICIENCY ",JSON.stringify(out))
	return out

func efficiency_persona()->void:
	persona="EFFICIENCY"
	var result:Array=[]
	# 9 combinations across staggered repeatable seeds, plus exact repeat
	# of normal mixed case. This is one bounded heuristic, not exhaustive balance.
	for economy:String in Sim.ECONOMIES:
		for difficulty:String in Sim.DIFFICULTIES:
			var seed:int=[7,31,47][Sim.DIFFICULTIES.find(difficulty)]
			result.append(efficiency_run(seed,economy,difficulty,true))
	var repeat_a:=efficiency_run(7,"mixed","normal",false)
	var repeat_b:=efficiency_run(7,"mixed","normal",false)
	ck(repeat_a==repeat_b,"fixed-efficiency policy deterministic, all action/outcome metrics repeat")
	var count:int=result.filter(func(r):return r.winter).size()
	metrics.efficiency={"cases":result,"winter_success_cases":count,"total_cases":result.size(),"repeat":repeat_a}
	print("PERSONA_EFFICIENCY_SUMMARY ",JSON.stringify({"winter_success_cases":count,"total_cases":result.size(),"repeatable":repeat_a==repeat_b}))

func reject_mutation(sim,data:Dictionary,label:String)->void:
	var keep:Dictionary=sim.snapshot()
	ck(not sim.restore(data),"corrupt "+label+" rejected")
	ck(sim.snapshot()==keep,"corrupt "+label+" leaves complete live state unchanged")

func chaos_persona()->void:
	persona="CHAOS"
	var sim=Sim.new()
	sim.initialize(101,"private","hard")
	var rng:=RandomNumberGenerator.new()
	rng.seed=91234
	var rejected:=0
	var accepted:=0
	for i:int in MAX_ACTIONS:
		var before:Dictionary=sim.snapshot()
		var success:=false
		var counted:=true
		match rng.randi_range(0,9):
			0: success=sim.trade("food",rng.randi_range(-8,8))
			1: success=sim.trade("wood",-rng.randi_range(1,9))
			2: success=sim.build_site(["farm","lumber","mill","house_0","road_west","road_east","invalid"][rng.randi_range(0,6)])
			3: success=sim.set_policy("tax",rng.randi_range(-6,36))
			4: success=sim.set_policy("ration",["normal","frugal","generous","invalid"][rng.randi_range(0,3)])
			5: success=sim.claim_goal(["reserve","improve","winter","wrong"][rng.randi_range(0,3)])
			6: success=sim.place_building("farm",rng.randi_range(-1,24),rng.randi_range(-1,20))
			7: success=sim.buy_upgrade(["market","workshop","granary","building_0","bad"][rng.randi_range(0,4)])
			8: success=sim.resolve_dilemma(["accept_a","accept_b","decline","bad"][rng.randi_range(0,3)])
			9:
				check_day(sim)
				counted=false
		if counted:
			if success:accepted+=1
			else:
				rejected+=1
				ck(sim.snapshot()==before,"rejected chaotic action "+str(i)+" atomic")
		valid_resources(sim,"chaos "+str(i))
		if i%20==0:
			var clone=Sim.new()
			var snap:Dictionary=sim.snapshot()
			ck(clone.restore(JSON.parse_string(JSON.stringify(snap))) and clone.snapshot()==snap,"accepted chaotic snapshot checkpoint "+str(i))
	# Corrupt data matrix independent of action stream. No mutation of user saves.
	var clean:Dictionary=sim.snapshot()
	var bad:=clean.duplicate(true);bad.resources.food=-1;reject_mutation(sim,bad,"negative food")
	bad=clean.duplicate(true);bad.policies.tax=31;reject_mutation(sim,bad,"invalid tax")
	bad=clean.duplicate(true);bad.villagers[0].household=9999;reject_mutation(sim,bad,"dangling household")
	bad=clean.duplicate(true);bad.buildings[0].x=2000;reject_mutation(sim,bad,"off-grid camp")
	bad=clean.duplicate(true);bad.progression.upgrade_levels.forged={"x":[]};reject_mutation(sim,bad,"nested upgrade")
	bad=clean.duplicate(true);bad.progression.claimed_goals=["winter"];bad.day=7;reject_mutation(sim,bad,"impossible early winter reward")
	bad=clean.duplicate(true);bad.last_report.food_produced=[];reject_mutation(sim,bad,"malformed report")
	bad=clean.duplicate(true);bad.events.append({"day":sim.day+1,"title":"bad","detail":"bad"});reject_mutation(sim,bad,"future event")
	bad=clean.duplicate(true);bad.villagers[0].partner_id=0;reject_mutation(sim,bad,"self-partner")
	var stable:=sim.snapshot()
	sim.tick(-1.0)
	ck(sim.snapshot()==stable,"negative hours rejected without mutation")
	sim.tick(169.0)
	ck(sim.snapshot()==stable,"overbound tick rejected without mutation")
	metrics.chaos={"accepted_actions":accepted,"rejected_actions":rejected,"action_bound":MAX_ACTIONS,"day":sim.day,"alive":living(sim),"population":sim.villagers.size()}
	print("PERSONA_CHAOS ",JSON.stringify(metrics.chaos))
	# Actual scene save slots with real backup and deliberately invalid fixture.
	game.new_settlement(121,"mixed","normal")
	game.select_villager(3)
	ck(game.save_slot(1),"native first checkpoint")
	var previous:Dictionary=game.sim.snapshot()
	game.sim.step_day()
	ck(game.save_slot(1),"native subsequent checkpoint")
	var latest:Dictionary=game.sim.snapshot()
	var file:=FileAccess.open("user://fablestead_slot_1.json",FileAccess.WRITE)
	ck(file!=null,"isolated corruption fixture writable")
	if file!=null:
		file.store_string("{ definitely invalid json")
		file.close()
		ck(game.load_slot(1) and game.sim.snapshot()==previous and game.selected_id==3,"primary corruption restores exact previous verified save and UI selection")
		ck(game.sim.snapshot()!=latest,"backup recovery not latest invented state")
		ck(game.save_slot(1),"verified save after corrupt-primary recovery")
		ck(game.load_slot(1) and game.sim.snapshot()==previous,"recovered state remains loadable")
		# Corrupt slot with no backup must not affect current world.
		var corrupt:=FileAccess.open("user://fablestead_slot_3.json",FileAccess.WRITE)
		if corrupt!=null:
			corrupt.store_string('{"version":1,"simulation":{"version":2,"buildings":[]}}')
			corrupt.close()
			ck(not game.load_slot(3) and game.sim.snapshot()==previous,"invalid isolated slot without backup leaves live state unchanged")
		# Exercise the actual file-length gate, not a synthetic parser claim.
		var oversized:=FileAccess.open("user://fablestead_slot_3.json",FileAccess.WRITE)
		ck(oversized!=null,"oversized isolated fixture writable")
		if oversized!=null:
			oversized.store_string(" ".repeat(2*1024*1024+1))
			oversized.close()
			ck(game._read_save("user://fablestead_slot_3.json").is_empty(),"2 MiB file length guard rejects oversized slot")
			ck(not game.load_slot(3) and game.sim.snapshot()==previous,"oversized isolated slot does not mutate live state")

func accessible_persona()->void:
	persona="ACCESSIBLE_LOW_SCOPE"
	game.new_settlement(47,"shared","easy")
	game.set_speed(1)
	game._show_settings()
	ck(game._settings_overlay.visible and game.speed==0,"settings pause actual simulation")
	game._motion_toggle.button_pressed=true
	game._motion_toggle.toggled.emit(true)
	ck(game.view.reduced_motion and game._reduced_motion,"reduce motion wired to native scene")
	var music:=game._settings_overlay.find_child("Volume_music",true,false) as HSlider
	var ambience:=game._settings_overlay.find_child("Volume_ambience",true,false) as HSlider
	var effects:=game._settings_overlay.find_child("Volume_sfx",true,false) as HSlider
	ck(music!=null and ambience!=null and effects!=null and is_instance_valid(game.audio),"real independent audio settings")
	if music!=null and ambience!=null and effects!=null and is_instance_valid(game.audio):
		music.value=0
		ambience.value=.4
		effects.value=.65
		ck(is_equal_approx(game.audio.category_level(&"music"),0.) and is_equal_approx(game.audio.category_level(&"ambience"),.4) and is_equal_approx(game.audio.category_level(&"sfx"),.65),"volume sliders change native categories independently")
	game._close_settings()
	ck(game.speed==1 and not game._settings_overlay.visible,"settings close restores prior speed")
	game.set_speed(0)
	game.set_language("es")
	ck(game._tab_buttons.Build.text=="Obras" and game._tab_buttons.People.text=="Población","Spanish native tab text")
	ck(game._event.text.begins_with("Evento (EN)"),"English event limitation transparent")
	ck(game._build_action.focus_mode==Control.FOCUS_ALL and game._motion_toggle.focus_mode==Control.FOCUS_ALL,"key controls keyboard-focusable")
	var before:Dictionary=game.sim.snapshot()
	for factor:float in [1e-6,1e6,1e-6,1e6]:
		game.view.zoom_by(factor)
		ck(game.view.zoom>=.45 and game.view.zoom<=2.0,"bounded zoom at extreme requests")
		ck(game.sim.snapshot()==before,"zoom does not mutate simulation")
	game._focus_camp()
	ck(game.view.zoom==1.0,"center action returns readable default zoom")
	# Simulate fresh application scene (isolated test settings), not an Android
	# restart. User-owned files never touched.
	game.queue_free()
	await process_frame
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	ck(game.view.reduced_motion and game._reduced_motion,"reduce motion survives native scene restart")
	ck(is_equal_approx(game.audio.category_level(&"music"),0.) and is_equal_approx(game.audio.category_level(&"ambience"),.4) and is_equal_approx(game.audio.category_level(&"sfx"),.65),"independent settings survive scene restart")
	# Large data benchmark is not a playable mobile save: explicit scope gate.
	var huge=Sim.new();huge.initialize(7,"mixed","normal",2000,false)
	var intact:Dictionary=game.sim.snapshot()
	ck(not game.sim.restore(huge.snapshot()) and game.sim.snapshot()==intact,"data-only 2000 population cannot silently become scene save")
	ck(game.sim.villagers.size()==16,"approved small scene restored")
	metrics.accessible={"reduced_motion":game.view.reduced_motion,"music":game.audio.category_level(&"music"),"ambience":game.audio.category_level(&"ambience"),"sfx":game.audio.category_level(&"sfx"),"scene_population":game.sim.villagers.size(),"unsupported":["physical touch/Android", "screen-reader", "human comprehension", "device memory/FPS"]}
	print("PERSONA_ACCESSIBLE ",JSON.stringify(metrics.accessible))

func run()->void:
	persona="GUARD"
	var data:=OS.get_environment("XDG_DATA_HOME")
	if data.is_empty() or not data.contains("fablestead-persona-review"):
		ck(false,"dedicated persona test data directory required")
		quit(1);return
	for slot:int in [1,2,3]:
		for suffix:String in ["",".bak",".tmp"]:
			if FileAccess.file_exists("user://fablestead_slot_%d.json%s"%[slot,suffix]):
				ck(false,"fresh persona data required");quit(1);return
	if FileAccess.file_exists("user://fablestead_settings.cfg"):
		ck(false,"fresh persona settings required");quit(1);return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await first_time_scene()
	efficiency_persona()
	chaos_persona()
	await accessible_persona()
	if is_instance_valid(game.audio):game.audio.stop()
	game.queue_free()
	await process_frame
	print("PERSONA_RESULT ",JSON.stringify({"checks":checks,"failures":failures,"metrics":metrics,"limits":"deterministic scripted native scene/simulation; not human fun, phone usability or physical performance"}))
	quit(1 if not failures.is_empty() else 0)
