extends SceneTree
const Sim=preload("res://sim/world_sim.gd")
var checks:=0
var failures:=0
func ck(v:bool,s:String):
	checks+=1
	if not v:failures+=1;printerr("FAIL ",s)
func until_raid(s,clock_value:int):
	while s.day<3 or s.clock<clock_value:s.tick(1)
func _initialize():
	for difficulty in ["easy","normal","hard"]:
		var s=Sim.new();s.initialize(7,difficulty)
		ck(s.place("guard_post",8,7),"actual local guard")
		s.tick(30)
		ck(s.buildings[1].complete,"actual staffed post complete")
		until_raid(s,18)
		ck(s.raid_wave.units.size()==(2 if difficulty=="hard" else 1),"units spawn from actual threat")
		var u:Dictionary=s.raid_wave.units[0].duplicate()
		ck(not s.place("guard_post",int(u.x),int(u.y)),"cannot build on active enemy")
		var state=s.snapshot();var bad=state.duplicate(true);bad.raid_wave.units[0].x=0;bad.raid_wave.units[0].y=15
		ck(not s.restore(bad) and s.snapshot()==state,"reject water raid unit atomically")
		var moved:=false
		while s.clock<36:
			s.tick(1)
			var clone=Sim.new()
			ck(clone.restore(JSON.parse_string(JSON.stringify(s.snapshot()))) and clone.snapshot()==s.snapshot(),"exact active raid roundtrip "+difficulty+" "+str(s.clock))
			for enemy in s.raid_wave.units:
				if int(enemy.id)==0 and (enemy.x!=u.x or enemy.y!=u.y):moved=true
				if enemy.hp>0:ck(s.terrain_at(enemy.x,enemy.y)!="water" and s.building_at(enemy.x,enemy.y).is_empty(),"live raider navigates valid terrain")
		ck(moved,"enemy actually moved")
		ck(s.last_raid.get("rules")==3 and s.raid_wave.hits.size()==1,"real finite attack recorded")
		ck(s.last_raid.protected==(difficulty!="hard"),"actual strength wins or partial loss")
		if difficulty=="hard":ck(s.last_raid.loss.wood==3 and s.last_raid.strength==1,"actual partial defeat losses")
		state=s.snapshot();bad=state.duplicate(true);bad.raid_wave.hits[0].to=[21,15]
		ck(not s.restore(bad) and s.snapshot()==state,"reject invented distant hit")
	# Distant post is staffed but never covers the camp; explicit UI warning.
	var distant=Sim.new();distant.initialize(7)
	ck(distant.place("guard_post",21,15),"far legal defense")
	until_raid(distant,35)
	var status=distant.threat_status()
	ck(status.strength==1 and status.coverage==0 and not status.ready and status.defeated==0,"distant guard staff cannot falsely promise success")
	distant.tick(1)
	ck(not distant.last_raid.protected and distant.last_raid.loss.food==4 and distant.last_raid.strength==0,"far post leaves settlement exposed")
	# Covered posts must take precedence even over an earlier or upgraded distant post.
	for upgrade_far in [false,true]:
		var priority=Sim.new();priority.initialize(7)
		ck(priority.place("guard_post",21,15),"first distant post")
		ck(priority.place("guard_post",12,8),"second covered post")
		priority.tick(30)
		if upgrade_far:
			priority.resources.wood=100;priority.resources.stone=100;priority.resources.coins=100
			ck(priority.upgrade(1),"upgrade distant post")
			priority.tick(30)
		until_raid(priority,35)
		ck(priority.buildings[2].workers==1 and priority.buildings[1].workers==0,"covered post gets limited guard shift")
		priority.tick(1)
		ck(priority.last_raid.protected and priority.raid_wave.hits.size()==1,"positive forecast matches real interception")
	# Legacy mid-raid save without wave preserves old deterministic rule.
	var legacy=Sim.new();legacy.initialize(7);legacy.place("guard_post",8,7)
	until_raid(legacy,35)
	var snapshot=legacy.snapshot();snapshot.erase("raid_wave")
	var migrated=Sim.new();ck(migrated.restore(snapshot),"old save migrates without active wave");migrated.tick(1)
	ck(migrated.last_raid.protected and migrated.last_raid.rules==2,"legacy near-deadline defense remains valid")
	print("RAID_SIM_TEST ",checks," checks / ",failures," failures")
	quit(1 if failures else 0)
