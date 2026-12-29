extends SceneTree
## User-facing controls and derived guide/report, real simulation and isolated
## stock-constrained fixture. No owner saves, no artificial funding rewards.
var game
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func ok(value:bool,label:String)->void:
	checks+=1
	if not value:
		failures+=1
		print("FAIL ",label)
func settle()->void:
	await process_frame
	await process_frame
func click(button:BaseButton)->void:
	ok(button.is_visible_in_tree() and not button.disabled,"available control "+String(button.name))
	if DisplayServer.get_name()=="headless":
		button.pressed.emit()
		await settle()
		return
	var pos:Vector2=button.get_global_rect().get_center()
	for down:bool in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=0
		e.position=pos
		e.pressed=down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame
	await settle()
func shot(name:String)->void:
	var dir:=OS.get_environment("FABLESTEAD_ONBOARDING_SHOTS")
	if DisplayServer.get_name()=="headless" or dir.is_empty():return
	await settle()
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	ok(image!=null and image.get_size()==root.size,"native screenshot "+name)
	if image!=null:
		DirAccess.make_dir_recursive_absolute(dir)
		ok(image.save_png(dir.path_join(name+".png"))==OK,"wrote "+name)
func selected(option:OptionButton)->Variant:return option.get_item_metadata(option.selected)
func guide(id:String,kind:String)->void:
	ok(game._goal_focus_id==id and game._guide_mode==kind, "guide "+id+" "+kind)
func choose_budget(index:int)->void:
	game._budget.select(index)
	game._budget.item_selected.emit(index)
	await settle()
func run()->void:
	if not OS.get_environment("XDG_DATA_HOME").contains("fablestead-onboarding") or FileAccess.file_exists("user://fablestead_slot_1.json"):
		ok(false,"isolated test data required");quit(1);return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.set_speed(0)
	ok(game.view.get_global_rect().size==game.size and not game._inspector.visible,"world first untouched")
	ok(game.sim.budget_policy()=="balanced" and game.sim.treasury_reserve()==16,"new founding balanced actual reserve")
	await shot("01-starter-guide")
	for stage:Array in [["house_0","founding_home"],["farm","founding_farm"],["lumber","founding_lumber"],["mill","founding_mill"]]:
		guide(String(stage[1]),"site")
		ok(game._guide_hint.text.begins_with("Cost:"),"guide displays actual cost")
		var before:Dictionary=game.sim.snapshot()
		await click(game._goal_button)
		ok(game._selected_site_id==stage[0] and game._inspector.visible,"quick guide selects actual "+String(stage[0]))
		ok(game.sim.snapshot()==before,"guide is nonspending")
		var row:Dictionary=game._current_site()
		ok(not row.is_empty() and game._build_cost.text.contains("After:"),"post-build balance visible")
		if stage[0]=="farm":await shot("02-farm-cost")
		await click(game._build_action)
		ok(game.sim.buildings.size()==before.buildings.size()+1,"one explicit real construction")
		for key in row.cost:ok(int(game.sim.resources[key])==int(before.resources[key])-int(row.cost[key]),"exact cost "+String(stage[0])+" "+String(key))
	guide("founding_time","start")
	ok(game.speed==0,"time starts only by explicit player action")
	await shot("03-start-ready")
	await click(game._goal_button)
	ok(game.speed==1 and not game._inspector.visible,"explicit start at 1x")
	game.set_speed(0)
	await click(game._tab_buttons.Policies)
	ok(not game._budget.disabled and selected(game._budget)=="balanced","real budget enabled/selected")
	# OptionButton selection invokes existing native selection callback; actual
	# screen-touch routes tested for dock, action and market controls.
	await choose_budget(2)
	ok(game.sim.budget_policy()=="invest" and game.sim.treasury_reserve()==32,"investment choice changes real sim reserve")
	ok(game._budget_info.text.contains("32") and game._budget_info.text.contains("happiness"),"actual budget rule and cost explained")
	game._inspector_scroll.ensure_control_visible(game._budget_info)
	await shot("04-budget-policy")
	ok(game.save_slot(1),"save actual explicit policy")
	var saved:Dictionary=game.sim.snapshot()
	game.new_settlement(11,"shared","normal")
	ok(game._budget.disabled and game.sim.treasury_reserve()==0,"shared rule disabled with no reserve")
	ok(game.load_slot(1) and game.sim.snapshot()==saved and selected(game._budget)=="invest","save preserves explicit policy and same world")
	# Legacy founding save with missing optional key retains old behavior; UI
	# only reads policy and never materializes a choice.
	var legacy:Dictionary=game.sim.snapshot()
	legacy.policies.erase("budget")
	ok(game.sim.restore(legacy),"valid older snapshot")
	game._refresh()
	ok(game.sim.budget_policy()=="household" and selected(game._budget)=="household" and not game.sim.policies.has("budget"),"legacy selection read-only fallback")
	# Actual prior day, current needs and last-six recorded history.
	game.sim.step_day()
	game.view.sync_people()
	game._refresh()
	var report:Dictionary=game.sim.last_report
	ok(game._report.text.contains("Coins %+d"%int(report.change.coins)) and game._report.text.contains("Tools %+d"%int(report.change.tools)),"actual five-resource net ledger")
	ok(game._report.text.contains("Due to reserve: %d coins"%int(report.reserve_withheld)),"policy withholding distinction")
	ok(game._chronicle.text.contains(String(game.sim.events[-1].title)) and game._chronicle.text.contains("Day "),"actual chronological events")
	var unchanged:Dictionary=game.sim.snapshot()
	await click(game._tab_buttons.Goals)
	ok(game.sim.snapshot()==unchanged,"management overview read-only")
	await shot("05-daily-ledger")
	game._inspector_scroll.ensure_control_visible(game._chronicle)
	await shot("06-recent-chronicle")
	game.set_language("es")
	await settle()
	ok(game._report.text.contains("Monedas") and game._chronicle.text.begins_with("Eventos recientes (EN)"),"Spanish new report with honest English events")
	game._show_tab("Policies")
	game._inspector_scroll.ensure_control_visible(game._budget_info)
	await shot("07-budget-spanish")
	game.set_language("en")
	# Constrained fixture: direct stock mutation only establishes shortage;
	# every later guide and transaction is real game API.
	game.new_settlement(7,"mixed","normal")
	game.sim.resources.wood=3
	game.sim.resources.coins=20
	game._refresh()
	guide("founding_home","fund")
	ok(game._guide_hint.text.contains("7 wood"),"exact missing wood")
	var blocked_before:Dictionary=game.sim.snapshot()
	await click(game._goal_button)
	ok(game._active_tab=="Market" and selected(game._trade_resource)=="wood" and int(selected(game._trade_quantity))==5,"fund link opens real affordable quantity")
	ok(game.sim.snapshot()==blocked_before,"fund review never buys")
	await shot("08-fund-review")
	await click(game._buy)
	ok(int(game.sim.resources.wood)==8 and int(game.sim.resources.coins)==5,"explicit purchase applies exact trade")
	guide("founding_home","fund")
	game._select_site("house_0")
	ok(game._build_action.disabled and game._build_support.visible,"blocked actual build has funding action")
	var no_sale:Dictionary=game.sim.snapshot()
	await click(game._build_support)
	ok(game.sim.snapshot()==no_sale and int(selected(game._trade_quantity))==1,"remaining funding review nonspending")
	# Missing granary predicate distinguishes unavailable prerequisite vs cost.
	game._show_tab("Build")
	game._selected_upgrade_id="granary"
	game._refresh_construction()
	ok(game._upgrade_action.disabled and game._upgrade_support.visible and game._upgrade_cost.text.contains("First build: Granary"),"real upgrade prerequisite explained")
	var no_build:Dictionary=game.sim.snapshot()
	# Native Container minimum-size updates defer one frame. Let the selected
	# prerequisite button enter the scroll content before scrolling to it.
	await settle()
	game._inspector_scroll.ensure_control_visible(game._upgrade_support)
	await settle()
	if DisplayServer.get_name()!="headless":
		ok(game._inspector_scroll.get_global_rect().encloses(game._upgrade_support.get_global_rect()),"actual prerequisite button inside scroll clip before touch")
	await click(game._upgrade_support)
	ok(game._selected_site_id=="granary" and game.sim.snapshot()==no_build,"prerequisite locator is nonspending")
	ok(game._inspector_scroll.scroll_vertical==0 and game._build_title.text=="Granary","prerequisite brings actual construction details to top")
	if DisplayServer.get_name()!="headless":ok(game._inspector_scroll.get_global_rect().encloses(game._build_action.get_global_rect()),"selected project's paid control visible after nonspending navigation")
	await shot("09-prerequisite-selected")
	# Actual cap prevents offering a transaction simulator would reject.
	game._show_tab("Market")
	game._choose_metadata(game._trade_resource,"wood")
	game._choose_metadata(game._trade_quantity,1)
	game.sim.resources.wood=game.Simulation.MAX_RESOURCE
	game.sim.resources.coins=game.Simulation.MAX_RESOURCE
	game._refresh_trade()
	ok(game._buy.disabled and game._sell.disabled and game._trade_hint.text.contains("limit"),"market numeric cap reflected")
	if is_instance_valid(game.audio):
		game.audio.stop()
		for frame:int in range(8):
			await process_frame
			if DisplayServer.get_name()!="headless":OS.delay_msec(15)
	game.queue_free()
	await process_frame
	print("FABLESTEAD_ONBOARDING_UI %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
