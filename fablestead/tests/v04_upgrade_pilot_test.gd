extends SceneTree
# Real 0.4 scene-generated QA fixture, never an owner save. Test native
# save wrapper and exact content with newer presentation, plus another save.
var checks:=0
var faults:=0
func _initialize()->void:run.call_deferred()
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:faults+=1;printerr("FAIL ",label)
func equivalent(a:Variant,b:Variant)->bool:
	if (a is int or a is float) and (b is int or b is float):return float(a)==float(b)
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
	var p:=OS.get_environment("FABLESTEAD_V4_SLOT")
	if p.is_empty():p="res://tests/fixtures/v04-slot.json"
	var raw:=FileAccess.get_file_as_string(p)
	var payload=JSON.parse_string(raw)
	if OS.get_environment("XDG_DATA_HOME").is_empty() or not payload is Dictionary or not payload.has("simulation") or FileAccess.file_exists("user://fablestead_slot_2.json"):
		ck(false,"fresh isolated data and genuine baseline fixture")
		quit(1);return
	var f=FileAccess.open("user://fablestead_slot_2.json",FileAccess.WRITE)
	f.store_string(raw);f.close()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_speed(0)
	ck(game.load_slot(2),"load actual 0.4 native slot")
	ck(equivalent(game.sim.snapshot(),payload.simulation),"all simulation data unchanged")
	ck(game.selected_id==int(payload.selected_id),"selected citizen preserved")
	ck(game.view._locations.size()==game.sim.villagers.filter(func(v):return v.alive).size(),"new presentation rebuilt")
	ck(game.save_slot(2),"resave with same schema")
	var saved=game.sim.snapshot()
	game.sim.step_day()
	ck(game.load_slot(2) and equivalent(game.sim.snapshot(),saved),"round trip preserved")
	print("FABLESTEAD_V04_UPGRADE ",checks," checks ",faults," failures")
	game.queue_free();await process_frame;quit(1 if faults else 0)
