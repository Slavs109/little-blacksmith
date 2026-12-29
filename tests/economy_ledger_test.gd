extends SceneTree
## Actual stock accounting, two-day ledger, market commission, UI touch,
## legacy saves and three seeded villages. No progression is fabricated.
const Sim=preload("res://sim/world_sim.gd")
var checks:=0
var failures:=0
var game
func _initialize()->void:run.call_deferred()
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",label)

func stock_delta(s,old:Dictionary,label:String)->void:
	var actual:Dictionary=s.economy_today
	var rolled:bool=int(s.day)!=int(old.day)
	var ok:=true
	for key in Sim.GOODS:
		var gained:int=int(actual.income[key])
		var spent:int=int(actual.outflow[key])
		if rolled:
			gained+=int(s.economy_last.income[key])
			spent+=int(s.economy_last.outflow[key])
		gained-=int(old.economy_today.income[key])
		spent-=int(old.economy_today.outflow[key])
		if int(s.resources[key])-int(old.resources[key])!=gained-spent:
			ok=false;printerr("LEDGER MISMATCH ",label," ",key)
	ck(ok,label+" exact actual inventory delta")
	if rolled:
		ck(s.economy_last.day==old.day and s.economy_today.day==s.day,"day rollover")
		ck(s.economy_last.meals==s.last_report.fed,"daily meal accounting is actual fed count")

func advance(s,seconds:int)->void:
	for i in range(seconds):
		if s.defeated():break
		var old:Dictionary=s.snapshot()
		s.tick(1)
		stock_delta(s,old,"tick "+str(s.elapsed))

func build(s,kind:String)->int:
	var id:=-1
	for attempt in range(5):
		for radius in range(22):
			for y in range(s.grid_height):
				for x in range(s.grid_width):
					if absi(x-10)+absi(y-7)!=radius:continue
					var old:Dictionary=s.snapshot()
					if s.place(kind,x,y):
						id=s.buildings.size()-1
						stock_delta(s,old,"paid "+kind)
						break
				if id>0:break
			if id>0:break
		if id>0:break
		advance(s,60)
	if id<0:return -1
	for i in range(120):
		advance(s,1)
		if s.buildings[id].complete:return id
	return -1

func fixture(seed:int):
	var s=Sim.new();s.initialize(seed)
	ck(s.economy_today.income==s._zero_goods() and s.economy_last.is_empty(),"fresh inventory not counted as income")
	ck(s.supply_contract().reason=="locked","commission locked until hamlet and market")
	# Cancellation refunds are genuine paid inventory changes.
	var old:Dictionary=s.snapshot()
	ck(s.place("farm",8,4),"legal refundable field")
	stock_delta(s,old,"initial paid construction")
	old=s.snapshot()
	ck(s.cancel_construction(1),"legal refund")
	stock_delta(s,old,"cancellation refund")
	for kind in ["farm","bakery","house","lumber","guard_post"]:
		ck(build(s,kind)>0,"actual opening "+kind)
	while s.day<3 or s.clock<36:advance(s,1)
	ck(s.goal_celebrated and s.last_raid.protected,"actual hamlet and defended raid")
	for kind in ["quarry","market"]:ck(build(s,kind)>0,"actual market chain "+kind)
	for i in range(240):
		if s.supply_contract().available:break
		advance(s,1)
	ck(s.supply_contract().available,"earned safe contract supplies")
	ck(s.economy_last.production.food>0 or s.economy_today.production.food>0,"actual baking recorded")
	ck(s.economy_last.outflow.grain>0 or s.economy_today.outflow.grain>0,"actual baking consumes grain")
	return s

# Explicit non-gameplay boundary fixture: retain ledger conservation when
# setting controlled stock values for reserve and storage-cap assertions.
func boundary_stock(state:Dictionary,key:String,value:int)->void:
	var delta:=value-int(state.resources[key])
	state.resources[key]=value
	if delta>=0:state.economy_today.income[key]+=delta
	else:state.economy_today.outflow[key]+=-delta

func settle()->void:
	await process_frame
	await process_frame

func click(button:BaseButton)->void:
	await settle()
	ck(button.is_visible_in_tree() and not button.disabled,"available touch target")
	if game._scroll.is_ancestor_of(button):
		game._scroll.ensure_control_visible(button)
		await settle()
		if DisplayServer.get_name()!="headless":ck(game._scroll.get_global_rect().encloses(button.get_global_rect()),"touch target inside drawer")
	if DisplayServer.get_name()=="headless":button.pressed.emit()
	else:
		for down in [true,false]:
			var ev:=InputEventScreenTouch.new()
			ev.index=0;ev.position=button.get_viewport().get_screen_transform()*button.get_global_transform_with_canvas()*(button.size*.5);ev.pressed=down
			Input.parse_input_event(ev);Input.flush_buffered_events()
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
	if im!=null:ck(im.save_png(path.path_join(name+".png"))==OK,"native gameplay image")

func run()->void:
	for seed in [7,23,47]:
		var s=fixture(seed)
		var old:Dictionary=s.snapshot()
		ck(s.dispatch_supply_contract(),"actual supply commission")
		stock_delta(s,old,"actual market dispatch")
		ck(s.resources.food==old.resources.food-6 and s.resources.wood==old.resources.wood-4 and s.resources.coins==old.resources.coins+12,"exact paid contract")
		ck(s.economy_today.trade_coins==old.economy_today.trade_coins+12,"earned contract income measured")
		var sent:Dictionary=s.snapshot()
		ck(not s.dispatch_supply_contract() and s.snapshot()==sent and s.supply_contract().reason=="cooldown","no duplicate dispatch")
		var clone=Sim.new()
		ck(clone.restore(JSON.parse_string(JSON.stringify(sent))) and clone.snapshot()==sent,"ledger + contract exact JSON save")
		advance(s,30);advance(clone,30)
		ck(clone.snapshot()==s.snapshot(),"deterministic ledger resume")
		var actual:Dictionary=s.labour_actual()
		var sum:=0
		for count in actual.assigned.values():sum+=int(count)
		ck(sum==s.living_count() and int(actual.on_task)+int(actual.walking)+int(actual.resting)+int(actual.blocked)+int(actual.idle_state)==s.living_count(),"all living workers counted, no fake assignments")
		var before:Dictionary=clone.snapshot()
		for kind in ["negative","future","partial","missing_cooldown","missing_ledgers","today_meal","invented_income","previous_meal","production_coins","alter_opening","last_contract_reset","all_removed"]:
			var bad:Dictionary=sent.duplicate(true)
			match kind:
				"negative":bad.economy_today.income.food=-1
				"future":bad.last_contract_day=bad.day+1
				"partial":bad.erase("economy_last")
				"missing_cooldown":bad.erase("last_contract_day")
				"missing_ledgers":bad.erase("economy_today");bad.erase("economy_last")
				"today_meal":bad.economy_today.meals=1
				"invented_income":bad.economy_today.income.food+=999
				"previous_meal":bad.economy_last.meals=0
				"production_coins":bad.economy_today.production.coins=1
				"alter_opening":bad.economy_today.opening.food+=1
				"last_contract_reset":bad.last_contract_day=-1
				"all_removed":bad.erase("economy_today");bad.erase("economy_last");bad.erase("last_contract_day")
			ck(not clone.restore(bad) and clone.snapshot()==before,"invalid ledger atomically rejected "+kind)
		var legacy:Dictionary=old.duplicate(true)
		legacy.erase("economy_today");legacy.erase("economy_last");legacy.erase("last_contract_day")
		ck(clone.restore(legacy) and clone.economy_today.from_clock==int(clone.clock) and clone.economy_today.partial and clone.economy_last.is_empty(),"prior v1 creates truthful partial ledger")
		var old_day:int=clone.day
		var old_clock:int=clone.clock
		advance(clone,60-int(clone.clock))
		ck(clone.day==old_day+1 and clone.economy_last.from_clock==old_clock and clone.economy_last.partial,"partial previous day retained honestly")
		# Explicit boundary safety fixtures separate from real earned shipment.
		var boundary:Dictionary=old.duplicate(true)
		boundary_stock(boundary,"food",clone.living_count()*2+5)
		ck(clone.restore(boundary),"valid reserve boundary fixture")
		var blocked_state:Dictionary=clone.snapshot()
		ck(clone.supply_contract().reason=="reserve" and not clone.dispatch_supply_contract() and clone.snapshot()==blocked_state,"cannot export next two meals")
		boundary_stock(boundary,"food",6);boundary_stock(boundary,"grain",0)
		ck(clone.restore(boundary),"warning boundary fixture")
		ck("food_buffer" in clone.economy_status().warnings and "grain_empty" in clone.economy_status().warnings,"verified depletion warnings")
		boundary_stock(boundary,"food",30);boundary_stock(boundary,"coins",994)
		ck(clone.restore(boundary) and clone.supply_contract().reason=="coin_cap","reject capped reward")
		var job_probe=Sim.new()
		ck(job_probe.restore(sent),"restore earned village for forecast comparison")
		var pending:=-1
		for y in range(job_probe.grid_height):
			for x in range(job_probe.grid_width):
				if job_probe.place("house",x,y):pending=job_probe.buildings.size()-1;break
			if pending>0:break
		ck(pending>0 and job_probe.labour_actual().assigned.builders==0 and job_probe.labour_forecast().builders==1,"queued house changes forecast before assignments")
		advance(job_probe,1)
		ck(job_probe.labour_actual().assigned.builders==1,"actual assignment catches up on tick")
		var next_day:int=sent.last_contract_day+3
		while s.day<next_day:advance(s,60-int(s.clock))
		ck(s.supply_contract().available,"commission unlocks on exact third day without time skipping")
		old=s.snapshot()
		ck(s.dispatch_supply_contract(),"second earned commission after cooldown")
		stock_delta(s,old,"second actual dispatch")
		print("ECONOMY seed=",seed," last=",s.economy_last," live=",s.economy_today," supply=",s.supply_contract())

	# Independent relief path: actual purchase/relief inventory is measured too.
	var relief=Sim.new();relief.initialize(7)
	for i in range(6):
		var placed:=false
		for y in range(relief.grid_height):
			for x in range(relief.grid_width):
				if relief.place("farm",x,y):placed=true;break
			if placed:break
		ck(placed,"actual deficit opening field")
	var pre_relief:Dictionary=relief.snapshot()
	ck(relief.request_recovery(),"real emergency supply delivery")
	stock_delta(relief,pre_relief,"emergency relief")
	ck(relief.economy_today.income.wood==relief.resources.wood-pre_relief.resources.wood,"relief gains not confused with production")
	ck(relief.economy_today.production.wood==0,"unearned relief not counted as production")

	if not OS.get_environment("XDG_DATA_HOME").contains("fablestead-rebuild") or FileAccess.file_exists("user://settlement_autosave_v1.json"):
		ck(false,"fresh isolated data required");quit(1);return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.set_process(false)
	game.set_speed(0)
	game.sim=fixture(7)
	game.world.set_world(game.sim)
	game._record_finishes(false)
	game._refresh()
	await click(game._nav_buttons.people)
	ck(game._drawer_mode=="people" and game._policy_forecast.text.contains("Next jobs") and game._policy_actual.text.contains("Assigned now") and game._policy_actual.text.contains("On task"),"actual and next work clearly separate")
	await shot("01-workforce")
	await click(game._nav_buttons.overview)
	ck(game._drawer_mode=="overview" and game._economy_header.text.contains("Actual gains / uses") and game._economy_lines.text.contains("Food  +") and game._economy_lines.text.contains("meals served: "+str(game.sim.economy_last.meals)) and game._economy_lines.text.contains("Trade today"),"native measured ledger shown")
	await shot("02-ledger")
	var prior:Dictionary=game.sim.snapshot()
	await click(game._contract_action)
	ck(game.sim.resources.coins==prior.resources.coins+12 and game.sim.resources.food==prior.resources.food-6 and game._contract_action.disabled,"native dispatch spends and gains actual stocks")
	ck(game._contract_detail.text.contains("Next commission day"),"cooldown visible after click")
	var saved=game._read_world(game.AUTOSAVE_FILE)
	ck(saved!=null and saved.last_contract_day==game.sim.day and saved.economy_today==game.sim.economy_today,"UI dispatch autosaves ledger")
	await shot("03-commission-complete")
	game.set_language("es")
	ck(game._economy_header.text.contains("Entradas / salidas reales") and game._contract_detail.text.contains("Próximo encargo") and game._economy_lines.text.contains("Comidas servidas: "+str(game.sim.economy_last.meals)),"Spanish ledger and trade status")
	await shot("04-economy-spanish")
	game.feedback.stop();game.ambient.set_enabled(false)
	await settle()
	game.queue_free();await settle()
	print("ECONOMY_LEDGER_TEST ",checks," checks / ",failures," failures")
	quit(1 if failures else 0)
