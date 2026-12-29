extends SceneTree
const Sim=preload("res://sim/world_sim.gd")
var checks:=0
var failures:=0
func ck(v:bool,label:String):
	checks+=1
	if not v:failures+=1;printerr("FAIL ",label)
func build(s,kind:String)->int:
	var id:=-1
	for attempt in range(5):
		for radius in range(22):
			for y in range(s.grid_height):
				for x in range(s.grid_width):
					if absi(x-10)+absi(y-7)==radius and s.place(kind,x,y):
						id=s.buildings.size()-1;break
				if id>0:break
			if id>0:break
		if id>0:break
		s.tick(60)
	if id<0:return -1
	for i in range(120):
		s.tick(1)
		if s.buildings[id].complete:return id
	return -1
func _initialize():
	for world_seed in [7,23,47]:
		var s=Sim.new();s.initialize(world_seed,"normal")
		var post:=-1
		for kind in ["farm","bakery","house","lumber","guard_post"]:
			var id:=build(s,kind);ck(id>0,"actual opening "+kind)
			if kind=="guard_post":post=id
		while s.day<3 or s.clock<36:s.tick(1)
		ck(s.goal_celebrated and s.last_raid.required==1 and s.last_raid.protected,"first threat and hamlet")
		ck(s.threat_status().required==2 and s.threat_status().planned==1,"second threat escalates with forecast")
		for kind in ["quarry","market","storehouse"]:ck(build(s,kind)>0,"charter construction "+kind)
		# Actual upgrade uses earned and harvested resources. Allow jobs to finish.
		var upgraded:=false
		for i in range(4):
			if s.upgrade(post):upgraded=true;break
			s.tick(60)
		ck(upgraded,"paid guard upgrade")
		for i in range(180):
			s.tick(1)
			if s.buildings[post].level==2:break
		ck(s.buildings[post].level==2 and s.planned_guard_strength()>=2,"actual level2 defense")
		for i in range(480):
			s.tick(1)
			if s.prosperity_claimed:break
		ck(s.prosperity_claimed and s.prosperity().current==6 and s.living_count()==6,"second milestone achieved")
		ck(s.last_raid.day>=6 and s.last_raid.required>=2 and s.last_raid.protected,"stronger raid actually repelled")
		var clone=Sim.new()
		ck(clone.restore(JSON.parse_string(JSON.stringify(s.snapshot()))) and clone.snapshot()==s.snapshot(),"new milestone and raid roundtrip")
		var legacy=s.snapshot()
		legacy.erase("prosperity_claimed");legacy.erase("last_relief_day")
		legacy.last_raid.erase("rules");legacy.last_raid.required=1;legacy.last_raid.protected=true
		ck(clone.restore(legacy),"prior v1 save without new fields accepted")
		print("CHARTER seed=",world_seed," day=",s.day," milestone=",s.prosperity()," raid=",s.last_raid)
	print("CHARTER_PROGRESSION_TEST ",checks," checks / ",failures," failures")
	quit(1 if failures else 0)
