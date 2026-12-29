extends SceneTree
var checks:=0
var faults:=0
func _initialize()->void:run.call_deferred()
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:faults+=1;printerr("FAIL ",label)
func equivalent(a:Variant,b:Variant)->bool:
	if (a is int or a is float) and (b is int or b is float):
		return float(a)==float(b)
	if a is Array and b is Array:
		if a.size()!=b.size():return false
		for i in a.size():
			if not equivalent(a[i],b[i]):return false
		return true
	if a is Dictionary and b is Dictionary:
		if a.size()!=b.size():return false
		for k in a:
			if not b.has(k) or not equivalent(a[k],b[k]):return false
		return true
	return a==b
func run()->void:
	var source=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("FABLESTEAD_V1_SLOT") if not OS.get_environment("FABLESTEAD_V1_SLOT").is_empty() else "res://tests/fixtures/v01-slot.json"))
	ck(source is Dictionary and source.has("simulation"),"actual v1 slot")
	var old:Dictionary=source.simulation
	var out=FileAccess.open("user://fablestead_slot_2.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(source));out.close()
	var game=load("res://main.tscn").instantiate();root.add_child(game);await process_frame
	game.set_speed(0)
	ck(game.load_slot(2),"actual 0.1 file opened in 0.2 UI")
	var after:Dictionary=game.sim.snapshot()
	ck(not game.sim.founding,"legacy village not reset to founding")
	for key in ["seed","day","hour","economy","difficulty"]:
		ck(after[key]==old[key],"legacy "+key)
	for key in ["food","wood","tools","coins"]:
		ck(int(after.resources[key])==int(old.resources[key]),"resource "+key)
	ck(int(after.resources.grain)==0,"new grain initialized")
	ck(after.households.size()==old.households.size() and after.villagers.size()==old.villagers.size(),"same household and resident count")
	for i in old.households.size():
		for k in ["id","home","members","coins","food"]:
			ck(equivalent(after.households[i][k],old.households[i][k]),"household %d %s"%[i,k])
	for i in old.villagers.size():
		for k in ["id","name","age","household","partner_id","parent_ids","home_x","home_y"]:
			ck(equivalent(after.villagers[i][k],old.villagers[i][k]),"resident %d %s"%[i,k])
	for i in old.buildings.size():
		for k in ["id","type","x","y","capacity"]:
			ck(equivalent(after.buildings[i][k],old.buildings[i][k]),"building %d %s"%[i,k])
	ck(equivalent(after.policies,old.policies),"policies retained")
	ck(game.save_slot(2),"0.2 UI save after migration")
	var saved=game.sim.snapshot()
	game.sim.step_day()
	ck(game.load_slot(2) and game.sim.snapshot()==saved,"0.2 UI reload exact migrated state")
	print("FABLESTEAD_V1_UI_MIGRATION ",checks," checks ",faults," failures")
	game.queue_free();await process_frame;quit(1 if faults else 0)
