extends SceneTree
## Isolated economic decision test and matched 48-day build heuristic.
const Sim=preload("res://sim/village_sim.gd")
const GOODS=["food","wood","tools","coins","grain"]
var checks=0
var failures=0

func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func living(sim)->int:
	return sim.villagers.filter(func(v):return v.alive).size()

func balance(sim)->Dictionary:
	var out:Dictionary=sim.resources.duplicate()
	for hh in sim.households:
		out.food+=hh.food
		out.coins+=hh.coins
	return out

func candidate_day(sim)->Dictionary:
	var before=balance(sim)
	var prior_reserve:int=sim.treasury_reserve()
	var report:Dictionary=sim.step_day()
	var after=balance(sim)
	ck(after.food==before.food+report.food_produced-report.meals-report.birth_food-report.food_spoiled,"food conservation")
	ck(after.wood==before.wood+report.wood_produced-2*report.tools_produced-report.heat_used,"wood conservation")
	ck(after.tools==before.tools+report.tools_produced-report.exported_tools,"tool conservation")
	ck(after.grain==before.grain+report.grain_produced-report.grain_milled-report.grain_transport_loss,"grain conservation")
	ck(after.coins==before.coins+report.trade_income,"coin conservation")
	ck(report.wages_withheld==report.unpaid_workers*2 and report.reserve_withheld<=report.wages_withheld,"accurate foregone payroll")
	ck(report.treasury_reserve==prior_reserve,"reserve reflects start-of-day residents")
	if sim.economy=="shared":
		ck(report.unpaid_workers==0 and report.wages==0 and report.treasury_reserve==0,"shared economy no household payroll")
	return report

func row_for(sim,id:String)->Dictionary:
	for row in sim.build_options():
		if row.id==id:return row
	return {}

func funded_build(sim,id:String,stats:Dictionary)->bool:
	var row=row_for(sim,id)
	if row.is_empty() or row.built:return false
	if not row.available:
		var coin_need=maxi(0,int(row.cost.get("coins",0))-int(sim.resources.coins))
		if coin_need>0:
			var sale=mini(ceili(float(coin_need)/2.0),maxi(0,int(sim.resources.wood)-maxi(12,int(row.cost.get("wood",0)))))
			if sale>0 and sim.trade("wood",-sale):stats.trades+=1
			else:
				var food_sale=mini(coin_need,maxi(0,int(sim.resources.food)-living(sim)*6))
				if food_sale>0 and sim.trade("food",-food_sale):stats.trades+=1
		for key in ["wood","tools"]:
			var need=maxi(0,int(row.cost.get(key,0))-int(sim.resources[key]))
			if need>0 and sim.trade(key,need):stats.trades+=1
	if sim.build_site(id):stats.built+=1;return true
	stats.blocked+=1
	return false

func run_persona(seed:int,economy:String,difficulty:String,policy:String)->Dictionary:
	var sim=Sim.new()
	sim.initialize(seed,economy,difficulty)
	ck(sim.set_policy("budget",policy),"accept valid policy")
	var stats={"built":0,"trades":0,"blocked":0,"upgrades":0,"claims":0,"dilemmas":0}
	var week={}
	for i in range(48):
		var order:Array[String]=["farm","lumber","mill"]
		for hh in sim.households:order.append("house_%d"%int(hh.id))
		order.append_array(["road_west","road_east","workshop","market","granary","well","scout_cache"])
		var n=0
		for id in order:
			var row=row_for(sim,id)
			if row.is_empty() or row.built:continue
			if funded_build(sim,id,stats):n+=1
			if n>=3:break
		if sim.day>=5:
			for b in sim.buildings:
				if b.type=="farm" and int(b.level)==1:
					if sim.upgrade_building(b.id):stats.upgrades+=1
			for goal in sim.goals():
				if goal.complete and not goal.claimed:
					if sim.claim_goal(goal.id):stats.claims+=1
		if not sim.dilemma().is_empty():
			if sim.resolve_dilemma("decline"):stats.dilemmas+=1
		candidate_day(sim)
		if i==6:week={"actions":stats.duplicate(),"coin":sim.resources.coins}
	var happiness=0
	for v in sim.villagers:
		if v.alive:happiness+=int(v.happiness)
	var result={"policy":policy,"year":stats,"week":week,"treasury":sim.resources.coins,"happiness":float(happiness)/maxi(1,living(sim)),"winter":sim.completed_winter,"alive":living(sim),"population":sim.villagers.size(),"snapshot_sha256":JSON.stringify(sim.snapshot()).sha256_text()}
	print("BUDGET_PERSONA ",JSON.stringify(result))
	return result

func _initialize():
	var sim=Sim.new()
	sim.initialize(47,"private","hard")
	ck(sim.budget_policy()=="balanced" and sim.treasury_reserve()==16,"new founding balanced")
	ck(not sim.set_policy("budget","invalid") and not sim.set_policy("budget",[]),"invalid budget rejected")
	for id in ["farm","lumber","mill"]:ck(sim.build_site(id),"real initial infrastructure")
	# Lower public treasury via a real purchase. Keep household assets intact.
	var spendable=int(sim.resources.coins)-16
	ck(sim.trade("wood",spendable/3),"buy timber before budget pressure")
	if int(sim.resources.coins)>=18:ck(sim.trade("grain",1),"reduce remaining coin before payroll probe")
	var prior_coins=int(sim.resources.coins)
	var carries=[]
	for hh in sim.households:carries.append(int(hh.get("tax_carry",0)))
	var report=candidate_day(sim)
	ck(report.wages_withheld>0 and report.reserve_withheld>0 and sim.resources.coins>=mini(16,prior_coins),"automatic payments respect reserve")
	ck(report.wages==0 and report.tax==0,"no actual wage or tax reported when protected")
	for i in range(sim.households.size()):
		ck(int(sim.households[i].get("tax_carry",0))==carries[i],"no tax carry on unpaid work")
	# Explicit spend remains authorized even below the reserve; no money is locked.
	ck(sim.build_site("house_0"),"reserve does not block explicit construction")
	var snapshot=sim.snapshot()
	var restored=Sim.new()
	ck(restored.restore(JSON.parse_string(JSON.stringify(snapshot))) and restored.snapshot()==snapshot,"new budget/report exact JSON restore")
	var bad=snapshot.duplicate(true);bad.policies.budget={"bad":[]}
	ck(not restored.restore(bad) and restored.snapshot()==snapshot,"corrupt budget rejected atomically")
	ck(sim.set_policy("budget","invest") and sim.treasury_reserve()==32,"investment reserve")
	ck(sim.set_policy("budget","household") and sim.treasury_reserve()==0,"household reserve disabled")
	# Actual repository fixtures generated by historical releases. Existing balance and
	# policy dictionaries must remain unchanged (missing budget is household-first).
	var fixture_dir=OS.get_environment("FABLESTEAD_FIXTURES_DIR")
	if fixture_dir.is_empty():fixture_dir="res://tests/fixtures"
	for fixture in ["v01-sim.json","v02-slot.json","v04-slot.json","v05-slot.json"]:
		var path=fixture_dir.path_join(fixture)
		var raw=JSON.parse_string(FileAccess.get_file_as_string(path))
		var payload=raw.get("payload",raw)
		if typeof(payload)==TYPE_STRING:payload=JSON.parse_string(payload)
		if typeof(payload)==TYPE_DICTIONARY and payload.has("simulation"):payload=payload.simulation
		ck(typeof(payload)==TYPE_DICTIONARY and restored.restore(payload),"historical fixture "+fixture)
		ck(restored.budget_policy()=="household" and restored.treasury_reserve()==0,"legacy budget semantics "+fixture)
		var keys=restored.policies.keys()
		var expected_keys=payload.policies.keys()
		keys.sort();expected_keys.sort()
		ck(keys==expected_keys and restored.policies.ration==payload.policies.ration and restored.policies.priority==payload.policies.priority and int(restored.policies.tax)==int(payload.policies.tax),"legacy policy exact keys/values, normalized JSON integer "+fixture)
		for k in payload.resources:ck(restored.resources[k]==payload.resources[k],"legacy balance exact "+fixture+" "+k)
	var old=run_persona(47,"private","hard","household")
	var balanced=run_persona(47,"private","hard","balanced")
	var invest=run_persona(47,"private","hard","invest")
	ck(old.year.blocked==22 and old.year.trades==21 and old.year.upgrades==0,"matched pristine 0.5 baseline reproduced")
	ck(balanced.year.blocked<old.year.blocked and balanced.year.trades<old.year.trades and balanced.year.upgrades>old.year.upgrades,"default reduces friction and achieves upgrade")
	ck(invest.treasury>balanced.treasury and invest.happiness<balanced.happiness and balanced.happiness<old.happiness,"genuine household happiness tradeoff")
	ck(old.winter and balanced.winter and invest.winter and old.alive==16 and balanced.alive==16 and invest.alive==16,"all budget choices playable")
	var repeat=run_persona(47,"private","hard","balanced")
	ck(repeat==balanced,"deterministic budget policy replay")
	print("BUDGET_TEST: ",checks," checks / ",failures," failures")
	quit(1 if failures else 0)
