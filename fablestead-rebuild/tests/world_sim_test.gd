extends SceneTree
const Sim=preload("res://sim/world_sim.gd")
var checks=0
var failures=0
func ck(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",msg)

func auto_place(sim,kind:String)->int:
	var best=Vector2i(-1,-1)
	var distance=9999
	for y in range(sim.grid_height):
		for x in range(sim.grid_width):
			var dist=absi(x-10)+absi(y-7)
			if dist<distance and sim.can_place(kind,x,y):best=Vector2i(x,y);distance=dist
	if best.x<0:
		printerr("NO PLOT ",kind," stocks ",sim.resources)
		return -1
	var before=sim.resources.duplicate()
	var spec=Sim.TYPES[kind]
	ck(sim.place(kind,best.x,best.y),"place "+kind)
	var id=sim.buildings.size()-1
	for key in spec.cost:ck(sim.resources[key]==before[key]-spec.cost[key],"paid "+kind+" "+key)
	ck(sim.buildings[id].progress==0 and not sim.buildings[id].complete,"actual incomplete "+kind)
	ck(not sim.place(kind,best.x,best.y),"reject duplicate footprint")
	return id

func until_completed(sim,id:int,limit:int=60)->void:
	if id<0:return
	for i in range(limit):
		sim.tick(1)
		if sim.buildings[id].complete:return
	ck(false,"construction time limit "+str(id))

func _initialize():
	var sim=Sim.new();sim.initialize(7)
	ck(sim.buildings.size()==1 and sim.buildings[0].type=="camp" and sim.villagers.size()==6,"initial camp")
	ck(sim.grid_width==22 and sim.grid_height==16 and sim.tiles.size()==352,"grid shape")
	ck(sim.terrain_at(5,6)=="forest" and sim.terrain_at(16,10)=="rock","guaranteed resources")
	ck(not sim.place("farm",-1,0) and not sim.place("farm",10,7) and not sim.place("lumber",10,7),"invalid placement")
	var start=sim.snapshot()
	var same=Sim.new();same.initialize(7)
	ck(same.snapshot()==start and same.tiles==sim.tiles,"deterministic world generation")
	var different=Sim.new();different.initialize(8)
	ck(different.tiles!=sim.tiles,"different seed terrain")
	# Real simultaneous build orders, simulation time and worker arrival.
	var farm=auto_place(sim,"farm")
	var bakery=auto_place(sim,"bakery")
	var house=auto_place(sim,"house")
	var lumber=auto_place(sim,"lumber")
	var guard=auto_place(sim,"guard_post")
	ck(farm>=0 and bakery>=0 and house>=0 and lumber>=0 and guard>=0,"affordable opening path")
	var old_position=Vector2i(sim.villagers[0].x,sim.villagers[0].y)
	sim.tick(.5)
	ck(sim.elapsed==0 and sim.accumulator==.5,"fractional fixed tick")
	sim.tick(.5)
	ck(sim.elapsed==1 and sim.accumulator==0,"fixed second")
	ck(Vector2i(sim.villagers[0].x,sim.villagers[0].y)!=old_position or sim.villagers[0].state=="Building","worker reaches/approaches site")
	for i in range(90):
		sim.tick(1)
		for v in sim.villagers:
			ck(sim.terrain_at(v.x,v.y)!="water" and sim.building_at(v.x,v.y).is_empty(),"worker valid approach positions")
	for id in [farm,bakery,house,lumber,guard]:
		if id>=0:ck(sim.buildings[id].complete,"construction completed "+str(id))
	ck(sim.resources.food>0 and sim.resources.wood>0,"real production sustains resources")
	print("OPENING ",JSON.stringify({"day":sim.day,"clock":sim.clock,"resources":sim.resources,"buildings":sim.buildings,"villagers":sim.villagers}))
	var before=sim.snapshot()
	var restored=Sim.new()
	ck(restored.restore(JSON.parse_string(JSON.stringify(before))),"JSON save restore")
	ck(JSON.stringify(restored.snapshot())==JSON.stringify(before),"exact save normalized")
	sim.tick(30);restored.tick(30)
	ck(JSON.stringify(sim.snapshot())==JSON.stringify(restored.snapshot()),"deterministic resumed simulation")
	# Wait real time to first raid; watch post staffing should prevent stock losses.
	while sim.day<3 or sim.clock<36:
		sim.tick(1)
	ck(sim.last_raid.get("protected",false) and sim.last_raid.strength>=1 and sim.last_raid.loss.food==0,"staffed normal raid defended")
	ck(sim.objective().complete,"actual village objective")
	print("DEFENSE ",JSON.stringify(sim.last_raid)," OBJECTIVE ",JSON.stringify(sim.objective()))
	var undefended=Sim.new();undefended.initialize(7)
	undefended.tick(156)
	ck(not undefended.last_raid.get("protected",true) and undefended.last_raid.loss.wood>0,"undefended raid loses supplies")
	# Invalid saves never mutate live state.
	var good=sim.snapshot();var bad=good.duplicate(true)
	bad.resources.food=-1
	ck(not sim.restore(bad) and sim.snapshot()==good,"bad inventory atomic")
	bad=good.duplicate(true);bad.buildings[1].x=10;bad.buildings[1].y=7
	ck(not sim.restore(bad) and sim.snapshot()==good,"collision atomic")
	bad=good.duplicate(true);bad.villagers[0].work_id=999
	ck(not sim.restore(bad) and sim.snapshot()==good,"bad worker assignment atomic")
	if lumber>=0:
		var before_upgrade=sim.resources.duplicate()
		if sim.can_upgrade(lumber):
			ck(sim.upgrade(lumber) and sim.resources.wood==before_upgrade.wood-5,"paid upgrade")
			ck(sim.buildings[lumber].level==1 and sim.buildings[lumber].upgrading,"upgrade requires work")
			for i in range(60):
				sim.tick(1)
				if sim.buildings[lumber].level==2:break
			ck(sim.buildings[lumber].level==2 and not sim.upgrade(lumber),"upgrade completes once")
		else:ck(false,"upgrade cost affordable")
	# Verify guarded and undefended report behavior across difficulty modes.
	var hard=Sim.new();hard.initialize(11,"hard")
	var post=auto_place(hard,"guard_post")
	until_completed(hard,post)
	hard.tick(156-hard.elapsed)
	ck(hard.last_raid.get("strength",0)==1 and not hard.last_raid.get("protected",true),"hard requires more defense than one post")
	ck(hard.last_raid.loss.wood==3,"partial defense reduces hard losses")
	# Distinct seeded villages and real work paths reach same first playable objective.
	for seed_value in [11,23,47,101]:
		var world=Sim.new();world.initialize(seed_value,"normal")
		for kind in ["farm","bakery","house","lumber","guard_post"]:
			ck(auto_place(world,kind)>=0,"opening feasible "+str(seed_value)+" "+kind)
		world.tick(156)
		ck(world.last_raid.get("protected",false) and world.objective().complete,"complete first scenario seed "+str(seed_value))
		ck(restored.restore(JSON.parse_string(JSON.stringify(world.snapshot()))) and JSON.stringify(restored.snapshot())==JSON.stringify(world.snapshot()),"seed save roundtrip after raid")
	# Distinct actual stone, coin and storage chains.
	var commerce=Sim.new();commerce.initialize(23)
	var quarry=auto_place(commerce,"quarry")
	var mill=auto_place(commerce,"lumber")
	var market=auto_place(commerce,"market")
	var store=auto_place(commerce,"storehouse")
	var before_capacity=commerce.storage_limits()
	var starting_stone=int(commerce.resources.stone)
	var starting_coins=int(commerce.resources.coins)
	commerce.tick(45)
	ck(quarry>=0 and mill>=0 and market>=0 and store>=0,"all resource buildings can be placed")
	ck(commerce.resources.stone>starting_stone,"actual quarry produces stone")
	ck(commerce.resources.coins>starting_coins,"actual market converts surplus wood to coin")
	ck(commerce.storage_limits().food==int(before_capacity.food)+32,"storehouse increases capacity only once completed")
	ck(commerce.upgrade(store),"paid storehouse upgrade")
	commerce.tick(80)
	ck(commerce.buildings[store].level==2 and commerce.storage_limits().food==int(before_capacity.food)+64,"level2 storage actual")
	var upgraded_guard=Sim.new();upgraded_guard.initialize(11,"hard")
	var guard_id=auto_place(upgraded_guard,"guard_post")
	until_completed(upgraded_guard,guard_id)
	ck(upgraded_guard.upgrade(guard_id),"paid hard guard upgrade")
	upgraded_guard.tick(156-upgraded_guard.elapsed)
	ck(upgraded_guard.last_raid.protected and upgraded_guard.last_raid.strength==2 and upgraded_guard.last_raid.loss.wood==0,"actual level2 hard defense")
	# No hidden progress during save load; malformed report and site shape rejected.
	good=upgraded_guard.snapshot();bad=good.duplicate(true)
	bad.last_raid.loss.wood=999
	ck(not upgraded_guard.restore(bad) and upgraded_guard.snapshot()==good,"bad raid report atomic")
	bad=good.duplicate(true);bad.buildings[0].width=1
	ck(not upgraded_guard.restore(bad) and upgraded_guard.snapshot()==good,"bad camp dimensions atomic")
	print("WORLD_SIM_TEST: ",checks," checks / ",failures," failures")
	quit(1 if failures else 0)
