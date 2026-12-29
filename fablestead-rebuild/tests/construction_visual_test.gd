extends SceneTree
## Actual authorized WorldSim spend/build/upgrade; map rendering remains
## read-only. Optional native screenshot proof, not simulated Android.
var game
var map
var checks:=0
var failures:=0
var shots:=""
var seen:Dictionary={}
func _initialize()->void:run.call_deferred()
func ck(value:bool,label:String)->void:
	checks+=1
	if not value:
		failures+=1
		print("FAIL: ",label)
func frame(name:String="")->void:
	map.queue_redraw()
	await process_frame
	await process_frame
	if not name.is_empty() and not shots.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		DirAccess.make_dir_recursive_absolute(shots)
		ck(img!=null and img.save_png(shots.path_join(name+".png"))==OK,"actual native viewport "+name)
		print("CONSTRUCTION_FRAME ",name," draw_calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
func record_site(id:int,upgrading:bool)->Dictionary:
	var data:Dictionary=map._construction_draw_state.get(id,{})
	if data.is_empty():ck(false,"site actually drawn");return {}
	var row:Dictionary=game.sim.buildings[id]
	ck(float(data.progress)==float(row.progress),"visual progress uses authoritative state")
	ck(bool(data.upgrading)==upgrading,"visual upgrade matches actual state")
	ck(int(data.stage)==map._construction_stage(float(row.progress)),"actual semantic stage")
	ck(0<=int(data.dust) and int(data.dust)<=3,"bounded dust count")
	var expected:=false
	for resident:Dictionary in game.sim.villagers:
		if bool(resident.alive) and int(resident.work_id)==id and resident.state=="Building":expected=true
	ck(bool(data.working)==(expected and map.simulation_running),"motion only during actual builder work")
	ck(int(data.dust)==(3 if bool(data.working) and not map.reduced_motion else 0),"dust gated by actual work and accessibility")
	return data
func progress_site(id:int,upgrading:bool)->void:
	seen.clear()
	game.set_speed(1)
	var observed_phase:=false
	var prefix:="upgrade" if upgrading else "build"
	for n in 50:
		var row:Dictionary=game.sim.buildings[id]
		if bool(row.complete) and not bool(row.upgrading):break
		map.simulation_running=true
		game.sim.tick(1.0)
		map.sync_world()
		game._refresh()
		map.simulation_running=true
		for k in 12:map._process(1.0/12.0)
		row=game.sim.buildings[id]
		if bool(row.complete) and not bool(row.upgrading):break
		var before:Dictionary=game.sim.snapshot()
		await frame()
		ck(before==game.sim.snapshot(),"map drawing never changes world")
		var data:=record_site(id,upgrading)
		if data.is_empty():continue
		var stage:int=int(data.stage)
		if not seen.has(stage):
			# A progress stage after actual work, not a manually forged row.
			seen[stage]=true
			await frame(prefix+"-stage-"+str(stage))
		if not observed_phase and bool(data.working):
			observed_phase=true
			var before_motion:Dictionary=game.sim.snapshot()
			var first_phase:float=float(data.phase)
			map._process(.2)
			await frame(prefix+"-work-motion")
			var next:Dictionary=record_site(id,upgrading)
			ck(not is_equal_approx(first_phase,float(next.phase)) and before_motion==game.sim.snapshot(),"visual dust evolves without simulation edits")
			game.set_speed(0)
			await frame(prefix+"-work-paused")
			var paused:Dictionary=record_site(id,upgrading)
			ck(int(paused.dust)==0,"pause prevents misleading dust")
			game.set_speed(1)
			map.reduced_motion=true
			await frame(prefix+"-reduce-motion")
			var reduce:Dictionary=record_site(id,upgrading)
			ck(int(reduce.dust)==0 and int(reduce.stage)==stage,"reduced motion preserves semantic progress")
			map.reduced_motion=false
	ck(seen.has(0) or (not upgrading and game.sim.buildings[id].complete),"early stage on actual lifecycle")
	ck(seen.has(1) and seen.has(2),"observed timber and final scaffold on actual lifecycle")
	ck(observed_phase,"observed genuine working construction phase")
func run()->void:
	shots=OS.get_environment("FABLESTEAD_CONSTRUCTION_SHOTS")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_process(false);game.set_speed(0)
	map=game.world;map.set_process(false)
	var improved:Texture2D=map._improvement_models.get("house_tier2")
	ck(improved!=null and improved.get_size()==Vector2(902,780),"actual tier2 engine texture")
	if improved!=null:
		var im:=improved.get_image()
		ck(im!=null and not im.is_empty() and im.detect_alpha()!=Image.ALPHA_NONE,"tier2 actual alpha")
		ck(map._models.house.get_image().get_data().hex_encode().sha256_text()!=im.get_data().hex_encode().sha256_text(),"tier2 not replaced or tinted old asset")
	if FileAccess.file_exists("res://assets/lookdev/house_tier2.png"):
		var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://assets/lookdev/cottage_tier2_manifest.json"))
		ck(manifest is Dictionary and manifest.asset.level==2,"exact bounded golden asset provenance")
		ck(FileAccess.get_sha256("res://assets/lookdev/house.png")==manifest.asset.base_house_sha256,"original house bytes preserved")
		ck(FileAccess.get_sha256("res://assets/lookdev/house_tier2.png")==manifest.asset.sha256,"exact tier2 asset hash")
		var source:=Image.new()
		ck(source.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/lookdev/house_tier2.png"))==OK,"actual tier2 raw PNG")
		ck(source.get_used_rect().position==Vector2i(2,2) and source.get_used_rect().end==source.get_size()-Vector2i(2,2),"exact transparent border")
	var site:=Vector2i(-1,-1)
	for p:Vector2i in [Vector2i(8,5),Vector2i(10,5),Vector2i(8,7),Vector2i(12,7)]:
		if game.sim.can_place("house",p.x,p.y):
			site=p
			break
	ck(site.x>=0,"actual open cottage footprint")
	if site.x<0:quit(1);return
	var before:Dictionary=game.sim.snapshot()
	ck(game.sim.place("house",site.x,site.y),"real paid cottage placement")
	var id:int=game.sim.buildings[-1].id
	var row:Dictionary=game.sim.buildings[id]
	ck(game.sim.resources.wood==before.resources.wood-8 and game.sim.resources.stone==before.resources.stone-3,"real costs charged")
	map.focus_cell(site,1.25)
	map.sync_world()
	await frame("01-house-foundation")
	var data:=record_site(id,false)
	ck(int(data.stage)==0 and not bool(data.working) and int(data.dust)==0,"waiting site foundation with no false construction motion")
	await progress_site(id,false)
	row=game.sim.buildings[id]
	ck(row.complete and row.level==1 and row.capacity==6,"actual first cottage completion")
	game.set_speed(0)
	map.sync_world()
	var tier1:Dictionary=game.sim.snapshot()
	await frame("02-house-level1")
	ck(not map._construction_draw_state.has(id) and int(map._model_counts.get("house",0))>0 and not map._model_counts.has("house_tier2"),"actual level1 geometry, no stale scaffold")
	var footprint:Vector4i=Vector4i(row.x,row.y,row.width,row.height)
	ck(game.sim.upgrade(id),"real paid upgrade from level1")
	ck(game.sim.resources.wood==tier1.resources.wood-5 and game.sim.resources.stone==tier1.resources.stone-3 and game.sim.resources.coins==tier1.resources.coins-4,"actual upgrade costs")
	map.sync_world()
	await frame("03-house-upgrade-start")
	data=record_site(id,true)
	ck(not map._model_counts.has("house_tier2") and int(map._model_counts.get("house",0))>0,"tier1 art retained until completed improvement")
	await progress_site(id,true)
	row=game.sim.buildings[id]
	ck(row.complete and not row.upgrading and row.level==2 and row.capacity==8,"real upgraded accommodation capacity")
	ck(footprint==Vector4i(row.x,row.y,row.width,row.height),"same exact 2x2 legal footprint")
	game.set_speed(0)
	map.sync_world()
	var final:Dictionary=game.sim.snapshot()
	await frame("04-house-level2")
	ck(map._model_counts.get("house_tier2",0)==1 and not map._construction_draw_state.has(id),"real level2 distinct texture and no stale scaffold")
	ck(game.sim.snapshot()==final,"visual level2 never spends or mutates world")
	var restored=WorldSim.new()
	ck(restored.restore(final),"actual level2 save restore")
	map.set_world(restored)
	map.focus_cell(site,1.25)
	await frame("05-house-level2-restored")
	ck(map._model_counts.get("house_tier2",0)==1 and restored.snapshot()==final,"restored cottage uses exact historical tier without mutation")
	game.feedback.stop();game.ambient.set_enabled(false)
	for i in 4:await process_frame
	print("CONSTRUCTION_VISUAL_TEST ",checks," checks / ",failures," failures")
	game.queue_free();await process_frame;quit(1 if failures else 0)
