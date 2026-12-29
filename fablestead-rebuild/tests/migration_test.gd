extends SceneTree
const Sim=preload("res://sim/world_sim.gd")
var checks:=0
var failures:=0
func ck(v:bool,label:String):
	checks+=1
	if not v:failures+=1;printerr("FAIL ",label)
func build(s,kind:String,anchor:Vector2i)->int:
	for attempt in range(6):
		var site:=Vector2i(-1,-1);var distance:=INF
		for y in s.grid_height:
			for x in s.grid_width:
				var p:=Vector2i(x,y);var d:=Vector2(p-anchor).length_squared()
				if d<distance and s.can_place(kind,x,y):site=p;distance=d
		if site.x>=0 and s.place(kind,site.x,site.y):
			var id:int=s.buildings.size()-1
			for i in range(120):
				s.tick(1)
				if s.buildings[id].complete:return id
		s.tick(60)
	return -1
func _initialize():
	for seed_value in [7,23,47]:
		var s=Sim.new();s.initialize(seed_value)
		for item in [["farm",Vector2i(8,4)],["bakery",Vector2i(7,7)],["house",Vector2i(12,5)],["lumber",Vector2i(6,6)],["guard_post",Vector2i(12,9)]]:
			ck(build(s,item[0],item[1])>0,"actual opening "+String(item[0]))
		while s.day<3 or s.clock<36:s.tick(1)
		ck(s.goal_celebrated and s.living_count()==6,"hamlet with six")
		ck(s.housing_capacity()==6 and not s.migration_status().can_migrate,"initial beds full")
		ck(build(s,"house",Vector2i(14,5))>0,"paid expansion house")
		ck(s.housing_capacity()==12,"actual capacity twelve")
		var initial_population=s.living_count()
		for i in range(360):
			s.tick(1)
			if s.living_count()>initial_population:break
		ck(s.living_count()>initial_population and s.living_count()<=s.housing_capacity(),"additional homes attract true resident")
		ck(s.villagers[6].id==6 and s.villagers[6].name=="Briar","stable new identity")
		var snapshot=s.snapshot();var clone=Sim.new()
		ck(clone.restore(JSON.parse_string(JSON.stringify(snapshot))) and clone.snapshot()==snapshot,"dynamic residents saved exactly")
		s.tick(30);clone.tick(30);ck(s.snapshot()==clone.snapshot(),"deterministic resumed migration")
		var bad=s.snapshot();bad.villagers[-1].name="Invented"
		var good=clone.snapshot();ck(not clone.restore(bad) and clone.snapshot()==good,"reject malformed resident identities")
		print("Migration seed ",seed_value," residents=",s.living_count()," housed capacity=",s.housing_capacity())
	print("MIGRATION_TEST ",checks," checks / ",failures," failures")
	quit(1 if failures else 0)
