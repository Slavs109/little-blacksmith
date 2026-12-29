extends SceneTree
const Sim=preload("res://sim/world_sim.gd")
const Main=preload("res://main.tscn")
var checks:=0
var failures:=0
func _initialize():run.call_deferred()
func ck(v:bool,label:String):
	checks+=1
	if not v:failures+=1;printerr("FAIL ",label)
func place(s,kind:String)->int:
	for radius in range(22):
		for y in range(s.grid_height):
			for x in range(s.grid_width):
				if absi(x-10)+absi(y-7)==radius and s.place(kind,x,y):return s.buildings.size()-1
	return -1
func wait_build(s,id:int)->bool:
	if id<0:return false
	for i in range(90):
		s.tick(1)
		if s.buildings[id].complete:return true
	return false
func run():
	for seed_value in [7,11,23]:
		for diff in ["easy","normal","hard"]:
			for kind in ["farm","house"]:
				var s=Sim.new();s.initialize(seed_value,diff)
				var n:int=6 if kind=="farm" else 4
				for i in range(n):ck(place(s,kind)>0,"legal opener "+kind)
				ck(s.resources.wood<6 and not s.recovery_quote().is_empty(),"stranded opener relief available")
				ck(s.request_recovery() and s.resources.wood>=6,"recovery restores working wood")
				ck(s.recovery_quote().is_empty() and not s.request_recovery(),"no immediately repeatable relief")
				var lumber=place(s,"lumber")
				ck(wait_build(s,lumber),"wood camp recovery "+kind)
				s.tick(90)
				ck(s.resources.wood>=8 and s.living_count()>0,"working wood production after recovery")
				# All valid snapshots still pass strict validation.
				var clone=Sim.new();ck(clone.restore(JSON.parse_string(JSON.stringify(s.snapshot()))),"recovery state roundtrip")
	var cancel=Sim.new();cancel.initialize(7)
	var initial=cancel.resources.duplicate()
	var a=place(cancel,"farm")
	var b=place(cancel,"house")
	var pre=cancel.resources.duplicate()
	ck(cancel.cancel_construction(a),"cancel unfinished project")
	ck(cancel.buildings.size()==2 and cancel.buildings[1].id==1 and cancel.buildings[1].type=="house","renumber remaining building")
	ck(cancel.resources.wood==pre.wood+5 and cancel.resources.stone==pre.stone+2,"refund exact")
	ck(not cancel.cancel_construction(0),"camp cannot cancel")
	ck(wait_build(cancel,1) and not cancel.cancel_construction(1),"completed house cannot cancel")
	var old=cancel.snapshot()
	var bad=old.duplicate(true);bad.villagers[0].state="Deceased";bad.villagers[0].work_id=0;bad.buildings[0].workers=1;bad.dirty_jobs=false
	ck(not cancel.restore(bad) and cancel.snapshot()==old,"alive deceased camp assignment rejected atomically")
	bad=old.duplicate(true);bad.villagers[0].work_id=0;bad.buildings[0].workers=1;bad.dirty_jobs=false
	ck(not cancel.restore(bad) and cancel.snapshot()==old,"camp assignment rejected independent of state")
	var doomed=Sim.new();doomed.initialize(7,"hard")
	for i in range(40):doomed.step_day()
	ck(doomed.defeated() and doomed.living_count()==0,"unassisted starvation reaches explicit defeat")
	var frozen=doomed.snapshot()
	var pending=Sim.new();pending.initialize(7);place(pending,"house")
	var dead=pending.snapshot()
	for v in dead.villagers:v.alive=false;v.health=0;v.state="Deceased";v.work_id=-1;v.work_ticks=0
	ck(pending.restore(dead) and pending.defeated(),"terminal unfinished project fixture")
	var terminal=pending.snapshot()
	ck(pending.cancellation_quote(1).is_empty() and not pending.cancel_construction(1) and pending.snapshot()==terminal,"terminal cancellation cannot mutate")
	var legacy=cancel.snapshot();legacy.erase("last_relief_day");legacy.erase("prosperity_claimed")
	ck(cancel.restore(legacy) and cancel.last_relief_day==-2 and not cancel.prosperity_claimed,"legacy 0.1 save migrates")
	doomed.tick(120)
	ck(doomed.snapshot()==frozen and doomed.recovery_quote().is_empty() and not doomed.place("farm",6,6),"defeat frozen, no invalid continuation")
	# Real scene autosave, manual save isolation and corruption recovery.
	if not OS.get_environment("XDG_DATA_HOME").contains("fablestead-rebuild") or FileAccess.file_exists("user://settlement_autosave_v1.json"):
		ck(false,"fresh isolated autosave test directory");quit(1);return
	var game=Main.instantiate();root.add_child(game);await process_frame;game.set_process(false)
	var manual=game.sim.snapshot()
	ck(game.save_world(),"manual existing save")
	ck(place(game.sim,"farm")>0,"new progress")
	ck(game._autosave(true),"atomic autosave")
	var first=game.sim.snapshot()
	game.sim.tick(20)
	ck(game._autosave(true),"second verified autosave")
	var latest=game.sim.snapshot()
	game.feedback.stop();game.ambient.set_enabled(false);game.queue_free();await process_frame
	game=Main.instantiate();root.add_child(game);await process_frame;game.set_process(false)
	ck(game.sim.snapshot()==latest,"launch automatically resumes latest exact state")
	ck(game._read_world(game.SAVE_FILE).snapshot()==manual,"manual save not overwritten")
	var f=FileAccess.open(game.AUTOSAVE_FILE,FileAccess.WRITE);f.store_string("{bad");f.close()
	game.feedback.stop();game.ambient.set_enabled(false);game.queue_free();await process_frame
	game=Main.instantiate();root.add_child(game);await process_frame;game.set_process(false)
	ck(game.sim.snapshot()==first,"corrupt auto primary recovers exact backup")
	ck(game._read_world(game.SAVE_FILE).snapshot()==manual,"manual save remains intact after recovery")
	ck(game.load_world() and game.sim.snapshot()==manual,"manual explicit load remains exact")
	game.set_language("es")
	game.feedback.stop();game.ambient.set_enabled(false);game.queue_free();await process_frame
	game=Main.instantiate();root.add_child(game);await process_frame;game.set_process(false)
	ck(game.lang=="es","persist locale on relaunch")
	ck(game.sim.snapshot()==manual,"manual load advances autosave")
	game.feedback.stop();game.ambient.set_enabled(false);game.queue_free();await process_frame
	print("RECOVERY_SAVE_TEST ",checks," checks / ",failures," failures")
	quit(1 if failures else 0)
