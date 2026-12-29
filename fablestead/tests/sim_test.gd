extends SceneTree
const Sim = preload("res://sim/village_sim.gd")
var checks = 0
var failures = 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)
func totals(sim) -> Dictionary:
	var t = sim.resources.duplicate()
	for household in sim.households:
		t.food += household.food
		t.coins += household.coins
	return t

func _initialize() -> void:
	var a = Sim.new()
	var b = Sim.new()
	a.initialize(7,"mixed","normal",16,false)
	b.initialize(7,"mixed","normal",16,false)
	check(JSON.stringify(a.snapshot()) == JSON.stringify(b.snapshot()), "same seed deterministic")
	b.initialize(8,"mixed","normal",16,false)
	check(JSON.stringify(a.snapshot()) != JSON.stringify(b.snapshot()), "different seed")
	check(a.villagers.size()==16 and a.households.size()>0 and a.day==1 and a.season=="Spring","initial village")
	for v in a.villagers:
		check(v.id in a.households[v.household].members,"household linkage")
		if v.partner_id>=0: check(a.villagers[v.partner_id].partner_id==v.id,"reciprocal partner")
		for p in v.parent_ids: check(a.villagers[p].age>=v.age+5,"parent relation")
	check(not a.set_policy("tax",31) and not a.set_policy("ration","invalid"),"bad policy rejection")
	var c = a.resources.coins
	var f = a.resources.food
	check(a.trade("food",3) and a.resources.food==f+3 and a.resources.coins==c-6,"buy resources")
	check(a.trade("food",-3) and a.resources.food==f and a.resources.coins==c-3,"sell spread")
	check(not a.trade("wood",-100000) and not a.trade("food",100000),"reject impossible trades")
	check(a.tick(4).is_empty() and a.hour==12.0 and a.villagers[0].state=="Eating","hourly state changes")
	check(a.tick(12).size()==1 and a.day==2 and a.hour==0,"day boundary")
	var json = JSON.parse_string(JSON.stringify(a.snapshot()))
	var save = Sim.new()
	check(save.restore(json),"JSON restore")
	check(JSON.stringify(save.snapshot()) == JSON.stringify(a.snapshot()),"exact snapshot roundtrip")
	a.step_day(); save.step_day()
	check(JSON.stringify(save.snapshot()) == JSON.stringify(a.snapshot()),"restored next step determinism")
	var bad = a.snapshot(); bad.villagers[0].health=[]
	var unchanged = JSON.stringify(a.snapshot())
	check(not a.restore(bad) and JSON.stringify(a.snapshot())==unchanged,"reject malformed without mutation")
	bad = a.snapshot(); bad.households[0].members.append(bad.households[0].members[0])
	check(not a.restore(bad),"reject duplicated membership")
	var balanced=Sim.new();balanced.initialize(7,"mixed","normal",16,false)
	var focused=Sim.new();focused.initialize(7,"mixed","normal",16,false);focused.set_policy("priority","food")
	check(focused.step_day().food_produced>balanced.step_day().food_produced,"food priority meaningful")
	var wealthy=Sim.new();wealthy.initialize(7,"mixed","normal",16,false)
	var taxed=Sim.new();taxed.initialize(7,"mixed","normal",16,false);taxed.set_policy("tax",30)
	for i in range(5): wealthy.step_day();taxed.step_day()
	check(taxed.resources.coins>wealthy.resources.coins,"tax retained in treasury")
	for mode in Sim.ECONOMIES:
		for difficulty in Sim.DIFFICULTIES:
			a.initialize(7,mode,difficulty,16,false)
			var age = a.villagers[0].age
			var years = 1
			for i in range(48*years):
				var pre = totals(a)
				var report=a.step_day()
				var post = totals(a)
				check(post.food==pre.food+report.food_produced-report.meals-report.food_spoiled,"food conserved across households")
				check(post.wood==pre.wood+report.wood_produced-2*report.tools_produced-report.heat_used,"wood conserved")
				check(post.tools==pre.tools+report.tools_produced-report.exported_tools,"tools conserved")
				check(post.coins==pre.coins+report.trade_income,"money conserved except explicit merchant exports")
				for k in Sim.GOODS: check(a.resources[k]>=0,"nonnegative public balance")
				for hh in a.households: check(hh.food>=0 and hh.coins>=0,"nonnegative household balance")
				check(report.fed+report.hungry==report.population,"meal accounting")
			var alive=0
			for v in a.villagers:
				if v.alive: alive+=1
			print("YEAR ",mode," ",difficulty," alive=",alive," stores=",a.resources," report=",a.last_report)
			check(a.day==49 and a.season=="Spring","calendar year")
			if a.villagers[0].alive: check(a.villagers[0].age==age+1,"aging")
			# Normal/Easy initial balanced stock must cover first winter.
			if difficulty!="hard": check(alive==16,"normal/easy survives first year")
	# Deliberately empty winter stores and disable adult production via age:
	a.initialize(7,"shared","hard",16,false)
	for i in range(36): a.step_day()
	for v in a.villagers:
		v.age=70; v.hunger=80; v.health=24
	a.resources.food=0; a.resources.wood=0
	var shortage=a.step_day()
	check(shortage.hungry==16 and shortage.cold and a.villagers[0].health==16,"winter famine/cold actually changes health")
	a.step_day(); a.step_day()
	check(not a.villagers[0].alive and a.villagers[0].state=="Deceased","fatal needs consequence")
	var frugal = Sim.new();frugal.initialize(7,"mixed","normal",16,false);frugal.set_policy("ration","frugal")
	var generous = Sim.new();generous.initialize(7,"mixed","normal",16,false);generous.set_policy("ration","generous")
	check(frugal.step_day().meals < generous.step_day().meals,"ration changes consumption")
	for test_seed in range(1,11):
		a.initialize(test_seed,"mixed","normal",16,false)
		for i in range(48): a.step_day()
		for v in a.villagers: check(v.alive,"balanced safety seed %d" % test_seed)
	a.initialize(7,"mixed","normal",2000,false)
	var started=Time.get_ticks_usec()
	for i in range(48): a.step_day()
	print("BENCHMARK: 2000 villagers 48 days ", (Time.get_ticks_usec()-started)/1000.0," ms (headless simulation only)")
	print("SIM_TEST: ",checks," checks / ",failures," failures")
	quit(1 if failures else 0)
