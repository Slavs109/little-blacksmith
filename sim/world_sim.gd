class_name WorldSim
extends RefCounted
## Fablestead Rebuild: independent deterministic tile-based settlement simulation.
## Buildings are paid immediately, but settlers must physically reach and complete construction.
const WIDTH=22
const HEIGHT=16
const DAY_SECONDS=60
const SAVE_VERSION=1
const MAX_BUILDINGS=64
const MAX_RESIDENTS=24
const DIFFICULTIES=["easy","normal","hard"]
const GOODS=["food","wood","stone","grain","coins"]
const LABOUR_POLICIES=["balanced","provisions","materials"]
const NAMES=["Fern","Robin","Otis","Juniper","Clover","Ash"]
const EXTRA_NAMES=["Briar","Rowan","Sage","Hazel","Willow","Orin","Ivy","Alder","Mira","Finn","Laurel","Tomas","Piper","Elin","Moss","Galen","Wren","Cedar"]
const DIRS=[Vector2i(0,-1),Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0)]
const TYPES={
	"camp":{"title":"Camp","detail":"The first shelter and modest shared storage.","cost":{},"width":2,"height":2,"build_seconds":0,"capacity":6},
	"house":{"title":"Cottage","detail":"A comfortable home for six settlers.","cost":{"wood":8,"stone":3},"width":2,"height":2,"build_seconds":6,"capacity":6},
	"farm":{"title":"Field","detail":"Grow grain; a baker turns it into meals.","cost":{"wood":5,"stone":2},"width":2,"height":2,"build_seconds":5,"capacity":2},
	"lumber":{"title":"Wood camp","detail":"Harvest wood near trees.","cost":{"wood":6,"stone":2},"width":1,"height":1,"build_seconds":5,"capacity":1},
	"quarry":{"title":"Quarry","detail":"Cut stone near a rock outcrop.","cost":{"wood":5},"width":1,"height":1,"build_seconds":5,"capacity":1},
	"bakery":{"title":"Bakery","detail":"Bake two grain into two food.","cost":{"wood":8,"stone":4},"width":1,"height":1,"build_seconds":7,"capacity":1},
	"storehouse":{"title":"Storehouse","detail":"Expand storage for every material.","cost":{"wood":8,"stone":4},"width":2,"height":1,"build_seconds":7,"capacity":0},
	"market":{"title":"Market","detail":"Sell two surplus wood to travelling traders for three coins.","cost":{"wood":6,"stone":3},"width":1,"height":1,"build_seconds":6,"capacity":1},
	"guard_post":{"title":"Watch post","detail":"Staff a guard during the scheduled threat. Level 2 doubles its protection.","cost":{"wood":7,"stone":3},"width":1,"height":1,"build_seconds":6,"capacity":1}
}
var grid_width:int=WIDTH
var grid_height:int=HEIGHT
var seed:int=7
var difficulty:String="normal"
var day:int=1
var clock:float=0.0
var resources:Dictionary={}
var tiles:Array[Dictionary]=[]
var buildings:Array[Dictionary]=[]
var villagers:Array[Dictionary]=[]
var events:Array[Dictionary]=[]
var elapsed:int=0
var accumulator:float=0.0
var goal_celebrated:bool=false
var protected_once:bool=false
var last_raid:Dictionary={}
var raid_wave:Dictionary={}
const RAID_START:int=14
const RAID_RESOLVE:int=36
const RAID_RANGE:float=7.0
const MELEE_RANGE:float=1.5
var last_report:Dictionary={}
var _dirty_jobs:bool=true
var last_relief_day:int=-2
var prosperity_claimed:bool=false
var labour_policy:String="balanced"
var economy_today:Dictionary={}
var economy_last:Dictionary={}
var last_contract_day:int=-1
const SUPPLY_COST={"food":6,"wood":4}
const SUPPLY_REWARD:int=12
const SUPPLY_COOLDOWN:int=3

func initialize(world_seed:int=7,difficulty_mode:String="normal")->void:
	seed=clampi(world_seed,-2147483648,2147483647)
	difficulty=difficulty_mode if difficulty_mode in DIFFICULTIES else "normal"
	protected_once=false;last_raid.clear();raid_wave.clear();last_relief_day=-2
	day=1;clock=0.0;elapsed=0;accumulator=0.0;goal_celebrated=false;prosperity_claimed=false;labour_policy="balanced"
	resources={"food":18,"wood":34,"stone":18,"grain":0,"coins":12}
	economy_today=_new_ledger(day,0);economy_last={};last_contract_day=-1
	tiles=_terrain(seed)
	buildings.clear();villagers.clear();events.clear();last_report.clear()
	buildings.append(_building("camp",10,7,0,true))
	for i in range(6):
		villagers.append({"id":i,"name":NAMES[i],"home_id":0,"work_id":-1,"x":9,"y":7+(i%2),"target_x":9,"target_y":7+(i%2),"state":"Idle","energy":100,"hunger":0,"health":100,"work_ticks":0,"alive":true})
	_dirty_jobs=true
	_event("Welcome","Place a field, bakery and cottage to establish your new village.")

func _terrain(world_seed:int)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var rng=RandomNumberGenerator.new();rng.seed=world_seed
	for y in range(HEIGHT):
		for x in range(WIDTH):
			var terrain="grass"
			# Leave the central valley open. Distinct clustered natural resource edges.
			if x<5 and y<7 and rng.randf()<0.72:terrain="forest"
			elif x>15 and y>7 and rng.randf()<0.68:terrain="rock"
			elif (x<3 and y>9) or (x>19 and y<5):terrain="water"
			elif (x<8 or x>13) and rng.randf()<0.09:terrain="forest"
			# Guaranteed reachable woodland and stone sources for every seed.
			if Vector2i(x,y)==Vector2i(5,6):terrain="forest"
			if Vector2i(x,y)==Vector2i(16,10):terrain="rock"
			out.append({"x":x,"y":y,"terrain":terrain})
	return out

func _building(kind:String,x:int,y:int,id:int,finished:bool=false)->Dictionary:
	var spec:Dictionary=TYPES[kind]
	return {"id":id,"type":kind,"x":x,"y":y,"width":spec.width,"height":spec.height,"level":1,"progress":1.0 if finished else 0.0,"complete":finished,"workers":0,"capacity":spec.capacity,"build_left":0 if finished else int(spec.build_seconds),"upgrading":false}

func living_count()->int:
	var count:=0
	for v in villagers:
		if v.alive:count+=1
	return count

func defeated()->bool:return living_count()==0

func resident_name(id:int)->String:
	return NAMES[id] if id<NAMES.size() else EXTRA_NAMES[id-NAMES.size()]

func housing_capacity()->int:
	var total:=0
	for b in buildings:
		if b.type=="house" and b.complete:total+=int(b.capacity)
	return total

func migration_status()->Dictionary:
	var cap:=mini(MAX_RESIDENTS,housing_capacity())
	var living:=living_count()
	var reason:=""
	if not goal_celebrated:reason="Establish the hamlet"
	elif villagers.size()>=MAX_RESIDENTS:reason="Resident roster limit reached"
	elif living>=cap:reason="More cottage beds needed"
	elif resources.food<maxi(12,living+6) or resources.coins<3:reason="Stock food and coins"
	return {"capacity":cap,"living":living,"can_migrate":reason.is_empty() and living>0,"reason":reason,"next_day":day+2-day%2}

func _try_migrate()->void:
	if day%2!=0 or not migration_status().can_migrate:return
	var access:=_approach(buildings[0])
	if access.is_empty():return
	var p:=access[0]
	var id:=villagers.size()
	var name:=resident_name(id)
	_pay({"food":2,"coins":3})
	villagers.append({"id":id,"name":name,"home_id":0,"work_id":-1,"x":p.x,"y":p.y,"target_x":p.x,"target_y":p.y,"state":"Idle","energy":100,"hunger":0,"health":100,"work_ticks":0,"alive":true})
	_dirty_jobs=true
	_event("New resident",name+" arrived with a free cottage bed and village provisions.")


# A last-resort supply wagon is deliberately limited to genuinely stranded
# economies. It restores enough working stock to establish basic production,
# not an endlessly farmable reward for already self-sufficient villages.
func recovery_quote()->Dictionary:
	if defeated() or day-last_relief_day<2:return {}
	var pending_lumber:=false
	var pending_quarry:=false
	var pending_food:=false
	for b in buildings:
		pending_lumber=pending_lumber or b.type=="lumber"
		pending_quarry=pending_quarry or b.type=="quarry"
		pending_food=pending_food or b.type=="bakery"
	var aid:Dictionary={}
	if not pending_lumber and resources.wood<6:aid.wood=6-int(resources.wood)
	if not pending_quarry and resources.stone<2:aid.stone=2-int(resources.stone)
	# Food aid stabilizes a stranded village only while there is no bakery.
	if not pending_food and resources.food<3:aid.food=6-int(resources.food)
	return aid

func request_recovery()->bool:
	var offer:=recovery_quote()
	if offer.is_empty():return false
	for key in offer:_add_stock(key,int(offer[key]))
	last_relief_day=day
	_event("Emergency supplies","A relief wagon delivered essential food or materials. Establish production before the next shortage.")
	return true

# Only unfinished construction can be cancelled. Stable contiguous identifiers
# are retained for the existing save format and remapped atomically.
func cancellation_quote(id:int)->Dictionary:
	if defeated() or id<=0 or id>=buildings.size() or buildings[id].complete:return {}
	return TYPES[buildings[id].type].cost.duplicate(true)

func cancel_construction(id:int)->bool:
	var refund:=cancellation_quote(id)
	if refund.is_empty():return false
	var title:String=TYPES[buildings[id].type].title
	buildings.remove_at(id)
	for i in range(id,buildings.size()):buildings[i].id=i
	for v in villagers:
		if v.work_id==id:
			v.work_id=-1;v.work_ticks=0
			if v.alive:v.state="Idle"
		elif v.work_id>id:v.work_id-=1
		if v.home_id>id:v.home_id-=1
	_assign_jobs()
	for good in refund:_add_stock(good,int(refund[good]))
	_event("Construction cancelled",title+" materials returned up to storage capacity.")
	return true

func catalog()->Array[Dictionary]:
	var rows:Array[Dictionary]=[]
	for kind in TYPES:
		if kind=="camp":continue
		var row:Dictionary=TYPES[kind].duplicate(true)
		row["type"]=kind
		row["available"]=_can_pay(row.cost)
		rows.append(row)
	return rows

func _inside(pos:Vector2i)->bool:return pos.x>=0 and pos.y>=0 and pos.x<WIDTH and pos.y<HEIGHT

func terrain_at(x:int,y:int)->String:
	if not _inside(Vector2i(x,y)):return ""
	return String(tiles[y*WIDTH+x].terrain)

func building_at(x:int,y:int)->Dictionary:
	for b in buildings:
		if x>=b.x and y>=b.y and x<b.x+b.width and y<b.y+b.height:return b
	return {}

func _has_terrain_near(x:int,y:int,width:int,height:int,kind:String)->bool:
	for ty in range(maxi(0,y-2),mini(HEIGHT,y+height+2)):
		for tx in range(maxi(0,x-2),mini(WIDTH,x+width+2)):
			if terrain_at(tx,ty)==kind:return true
	return false

func _can_pay(cost:Dictionary)->bool:
	for key in cost:
		if int(resources.get(key,0))<int(cost[key]):return false
	return true

func _pay(cost:Dictionary)->void:
	for key in cost:_take_stock(key,int(cost[key]))

func _zero_goods()->Dictionary:
	var result:Dictionary={}
	for key in GOODS:result[key]=0
	return result

func _new_ledger(value_day:int,from_clock:int,partial:bool=false)->Dictionary:
	return {"day":value_day,"from_clock":from_clock,"partial":partial,"opening":resources.duplicate(true),"income":_zero_goods(),"outflow":_zero_goods(),"production":_zero_goods(),"meals":0,"trade_coins":0}

# All actual stock mutations, including construction, losses and relief, pass
# through these counters. Storage-clipped and blocked production earns zero.
func _take_stock(good:String,amount:int)->int:
	var removed:=mini(maxi(0,amount),int(resources[good]))
	resources[good]-=removed
	economy_today.outflow[good]+=removed
	return removed

func economy_status()->Dictionary:
	var warnings:Array[String]=[]
	var population:=living_count()
	if population>0:
		if resources.food<population:warnings.append("food_meal")
		elif resources.food<population*2:warnings.append("food_buffer")
		if _count_complete("bakery")>0 and resources.grain==0:warnings.append("grain_empty")
		if resources.wood<5:warnings.append("wood_low")
		if resources.stone<2:warnings.append("stone_low")
		if not economy_last.is_empty() and not bool(economy_last.partial) and economy_last.outflow.food>economy_last.income.food:warnings.append("food_declining")
	return {"today":economy_today.duplicate(true),"previous":economy_last.duplicate(true),"warnings":warnings,"meal_need":population,"meal_days":int(resources.food)/population if population>0 else 0}

func supply_contract()->Dictionary:
	# A bounded optional market commission, independent of automatic wood sales.
	# Preserve enough food for at least two resident meals after dispatch.
	var reason:=""
	if defeated():reason="lost"
	elif not goal_celebrated or _count_complete("market")==0:reason="locked"
	elif last_contract_day>=1 and day-last_contract_day<SUPPLY_COOLDOWN:reason="cooldown"
	elif not _can_pay(SUPPLY_COST):reason="supplies"
	elif resources.food-SUPPLY_COST.food<living_count()*2:reason="reserve"
	elif resources.coins+SUPPLY_REWARD>storage_limits().coins:reason="coin_cap"
	return {"available":reason.is_empty(),"reason":reason,"cost":SUPPLY_COST.duplicate(true),"reward":SUPPLY_REWARD,"next_day":maxi(day,last_contract_day+SUPPLY_COOLDOWN)}

func dispatch_supply_contract()->bool:
	if not supply_contract().available:return false
	_pay(SUPPLY_COST)
	_add_stock("coins",SUPPLY_REWARD,"trade")
	last_contract_day=day
	_event("Supply delivery","A supply commission delivered 6 food and 4 wood for 12 coins.")
	return true

func _blocked(pos:Vector2i,extra:Rect2i=Rect2i())->bool:
	if not _inside(pos) or terrain_at(pos.x,pos.y)=="water" or extra.has_point(pos):return true
	return not building_at(pos.x,pos.y).is_empty()

func _approach(b:Dictionary,extra:Rect2i=Rect2i())->Array[Vector2i]:
	var out:Array[Vector2i]=[]
	for yy in range(int(b.y),int(b.y+b.height)):
		for xx in [int(b.x)-1,int(b.x+b.width)]:
			var p=Vector2i(xx,yy)
			if not _blocked(p,extra):out.append(p)
	for xx in range(int(b.x),int(b.x+b.width)):
		for yy in [int(b.y)-1,int(b.y+b.height)]:
			var p=Vector2i(xx,yy)
			if not _blocked(p,extra):out.append(p)
	return out

func _path(start:Vector2i,targets:Array[Vector2i],extra:Rect2i=Rect2i())->Array[Vector2i]:
	var empty:Array[Vector2i]=[]
	if targets.is_empty():return empty
	if start in targets:return [start]
	var seen:Dictionary={start:start}
	var queue:Array[Vector2i]=[start]
	var read=0
	var found=Vector2i(-1,-1)
	while read<queue.size():
		var p=queue[read];read+=1
		for dir in DIRS:
			var n=p+dir
			if seen.has(n) or _blocked(n,extra):continue
			seen[n]=p
			if n in targets:found=n;break
			queue.append(n)
		if found.x>=0:break
	if found.x<0:return empty
	var reversed:Array[Vector2i]=[found]
	while reversed[-1]!=start:reversed.append(seen[reversed[-1]])
	reversed.reverse()
	return reversed

func placement_reason(kind:String,x:int,y:int)->String:
	if defeated():return "Settlement lost; start a new world"
	if kind=="camp" or not TYPES.has(kind):return "Unknown building"
	if buildings.size()>=MAX_BUILDINGS:return "Village is full"
	var spec:Dictionary=TYPES[kind]
	var rect=Rect2i(x,y,int(spec.width),int(spec.height))
	for yy in range(y,y+int(spec.height)):
		for xx in range(x,x+int(spec.width)):
			if terrain_at(xx,yy)!="grass":return "Needs open grass"
			if not building_at(xx,yy).is_empty():return "Plot occupied"
			for villager in villagers:
				if villager.alive and int(villager.x)==xx and int(villager.y)==yy:return "Wait for settler to move"
			for unit:Dictionary in raid_wave.get("units",[]):
				if unit.hp>0 and int(unit.x)==xx and int(unit.y)==yy:return "Raiders occupy this plot"
	if kind=="lumber" and not _has_terrain_near(x,y,spec.width,spec.height,"forest"):return "Place near trees"
	if kind=="quarry" and not _has_terrain_near(x,y,spec.width,spec.height,"rock"):return "Place near stone"
	if not _can_pay(spec.cost):return "Not enough supplies"
	var camp_access=_approach(buildings[0],rect)
	if camp_access.is_empty():return "Keep a path to camp"
	var future=_building(kind,x,y,buildings.size())
	if _path(camp_access[0],_approach(future,rect),rect).is_empty():return "Needs a reachable path"
	# Do not cut off any existing structure or currently living worker.
	for b in buildings:
		if _path(camp_access[0],_approach(b,rect),rect).is_empty():return "Keep paths open"
	for v in villagers:
		if v.alive and _path(Vector2i(v.x,v.y),camp_access,rect).is_empty():return "Keep settler paths open"
	if not raid_wave.get("resolved",true):
		for unit:Dictionary in raid_wave.units:
			if unit.hp>0 and _path(Vector2i(unit.x,unit.y),camp_access,rect).is_empty():return "Keep raid route open"
	return ""

func can_place(kind:String,x:int,y:int)->bool:return placement_reason(kind,x,y).is_empty()

func place(kind:String,x:int,y:int)->bool:
	if not can_place(kind,x,y):return false
	_pay(TYPES[kind].cost)
	buildings.append(_building(kind,x,y,buildings.size()))
	_dirty_jobs=true
	_event("Construction started",TYPES[kind].title+" is being built.")
	return true

func building_upgrade(id:int)->Dictionary:
	if defeated() or id<=0 or id>=buildings.size():return {}
	var b=buildings[id]
	var cost={"wood":5,"stone":3,"coins":4}
	var detail=String({
		"house":"Beds: 6 → 8. Rest recovery: 5 → 6 energy per second.",
		"storehouse":"Bonus capacity per material: +32 → +64.",
		"guard_post":"Maximum interceptions each raid: 1 → 2.",
		"farm":"Grain per work cycle: 2 → 3.",
		"bakery":"Grain baked into food per work cycle: 2 → 3.",
		"lumber":"Wood per work cycle: 2 → 3.",
		"quarry":"Stone per work cycle: 2 → 3.",
		"market":"Coins per 2 wood sold: 3 → 4."
	}.get(b.type,"Improve the building."))
	var reason=""
	if not b.complete or b.upgrading:reason="Construction in progress"
	elif b.level>=2:reason="Already level 2"
	elif not _can_pay(cost):reason="Not enough supplies"
	return {"id":id,"title":"Improve "+String(TYPES[b.type].title),"detail":detail,"cost":cost,"level":b.level,"max_level":2,"available":reason.is_empty(),"reason":reason}

func quote_upgrade(id:int)->Dictionary:return building_upgrade(id)

func can_upgrade(id:int)->bool:
	var offer=building_upgrade(id)
	return not offer.is_empty() and offer.available

func upgrade(id:int)->bool:
	if not can_upgrade(id):return false
	_pay(building_upgrade(id).cost)
	var b=buildings[id]
	b.upgrading=true;b.build_left=6;b.progress=0.0
	_dirty_jobs=true
	_event("Upgrade started",TYPES[b.type].title+" improvement started.")
	return true

func storage_limits()->Dictionary:
	var result={"food":48,"wood":64,"stone":48,"grain":48,"coins":999}
	for b in buildings:
		if b.type=="storehouse" and b.complete:
			for key in ["food","wood","stone","grain"]:result[key]+=32*int(b.level)
	return result

func _count_complete(kind:String)->int:
	var count=0
	for b in buildings:
		if b.type==kind and b.complete:count+=1
	return count

func objective()->Dictionary:
	var built_field=_count_complete("farm")>0
	var built_bakery=_count_complete("bakery")>0
	var built_home=_count_complete("house")>0
	var fed=resources.food>=20
	var completed=goal_celebrated or (built_field and built_bakery and built_home and fed and protected_once)
	var recommendation=""
	var hint="Prepare and staff your watch post before the raid."
	if not built_field:recommendation="farm";hint="Place a field on grass and wait for builders."
	elif not built_bakery:recommendation="bakery";hint="Build a bakery to turn grain into food."
	elif not built_home:recommendation="house";hint="Build a cottage for a comfortable home."
	elif not protected_once and _count_complete("guard_post")==0:recommendation="guard_post";hint="Build a watch post to defend the village."
	elif not fed:hint="Let the field and bakery produce 20 food."
	if goal_celebrated:recommendation="";hint="Hamlet established. Keep growing and defend future raids."
	return {"title":"A thriving hamlet","detail":"Finish a field, bakery and cottage. Stock 20 food and repel a threat.","current":5 if goal_celebrated else int(built_field)+int(built_bakery)+int(built_home)+int(fed)+int(protected_once),"target":5,"complete":completed,"claimed":goal_celebrated,"type":recommendation,"hint":hint}

func planned_guard_strength()->int:
	var levels:Array[int]=[]
	for b in buildings:
		if b.type=="guard_post" and b.complete and not b.upgrading:levels.append(int(b.level))
	levels.sort();levels.reverse()
	var total:=0
	for i in mini(living_count(),levels.size()):total+=levels[i]
	return total

func prosperity()->Dictionary:
	var requirements:Dictionary={
		"quarry":_count_complete("quarry")>0,
		"market":_count_complete("market")>0,
		"storehouse":_count_complete("storehouse")>0,
		"food":resources.food>=30,
		"defense":planned_guard_strength()>=2,
		"survived":not last_raid.is_empty() and last_raid.day>=6 and last_raid.protected
	}
	var progress:=0
	for value in requirements.values():progress+=int(value)
	return {"current":requirements.size() if prosperity_claimed else progress,"target":requirements.size(),"requirements":requirements,"claimed":prosperity_claimed}

func raid_requirement(raid_day:int)->int:
	var start:=2 if difficulty=="hard" else 1
	var escalation:=maxi(0,(raid_day-3)/6)
	if difficulty=="normal" and raid_day>=6:escalation=maxi(1,escalation)
	return mini(4,start+escalation)

func _guard_strength()->int:
	var strength=0
	for v in villagers:
		if not v.alive or v.work_id<0 or v.state!="Guarding":continue
		var b=buildings[int(v.work_id)]
		if b.type=="guard_post" and b.complete and not b.upgrading and Vector2i(v.x,v.y) in _approach(b):
			strength+=int(b.level)
	return strength

func _post_covers_camp(b:Dictionary)->bool:
	var camp_targets:=_approach(buildings[0])
	for a in _approach(b):
		for target in camp_targets:
			if Vector2(a-target).length()<=RAID_RANGE*.72:return true
	return false

func _ordered_guard_posts()->Array[Dictionary]:
	var ordered:Array[Dictionary]=[]
	for b in buildings:
		if b.type=="guard_post" and b.complete and not b.upgrading:ordered.append(b)
	ordered.sort_custom(func(a,b):
		var ac:=_post_covers_camp(a)
		var bc:=_post_covers_camp(b)
		if ac!=bc:return ac
		return a.level>b.level if a.level!=b.level else a.id<b.id)
	return ordered

func projected_coverage()->int:
	var ordered:=_ordered_guard_posts()
	var total:=0
	for i in range(mini(ordered.size(),living_count())):
		if _post_covers_camp(ordered[i]):total+=int(ordered[i].level)
	return total

func threat_status()->Dictionary:
	var next_day=day+(3-day%3)%3
	if day%3==0 and clock>=36.0:next_day+=3
	var required=raid_requirement(next_day)
	var strength=_guard_strength()
	var active:bool=not raid_wave.is_empty() and not raid_wave.resolved
	var covered:=projected_coverage()
	var defeated_count:=_raid_defeated() if active else 0
	return {"day":next_day,"clock":36.0,"seconds":(next_day-day)*DAY_SECONDS+36-int(clock),"required":required,"strength":strength,"planned":planned_guard_strength(),"coverage":covered,"ready":defeated_count>=required if active else covered>=required,"wave_active":active,"defeated":defeated_count,"last_raid":last_raid.duplicate(true),"protected_once":protected_once}

func _raid_spawn(index:int)->Vector2i:
	# Four distinct approaches on reachable real terrain, not an animated
	# cutscene. Search a small neighborhood around a deterministic entry.
	var center:=Vector2i(10,7)
	var dir:Vector2i=DIRS[posmod(index+day/3,DIRS.size())]
	var desired:=center+dir*7
	var camp_access:=_approach(buildings[0])
	for radius in range(5):
		for y in range(-radius,radius+1):
			for x in range(-radius,radius+1):
				var p:=desired+Vector2i(x,y)
				if _blocked(p) or absi(x)+absi(y)>radius:continue
				if not _path(p,camp_access).is_empty():return p
	return camp_access[0] if not camp_access.is_empty() else Vector2i(9,7)

func _start_raid()->void:
	var required:=raid_requirement(day)
	var units:Array[Dictionary]=[]
	for i in range(required):
		var p:=_raid_spawn(i)
		units.append({"id":i,"x":p.x,"y":p.y,"hp":1,"state":"Approaching","facing":0})
	raid_wave={"day":day,"required":required,"units":units,"spent":{},"hits":[],"resolved":false}
	_event("Raid approaching","Hostile scouts approach the settlement. Staffed guards can intercept them.")

func _raid_defeated()->int:
	var count:=0
	for unit:Dictionary in raid_wave.get("units",[]):
		if int(unit.hp)==0:count+=1
	return count

func _advance_raid()->void:
	if raid_wave.is_empty() or raid_wave.resolved:return
	var targets:=_approach(buildings[0])
	for unit:Dictionary in raid_wave.units:
		if unit.hp<=0:continue
		var p:=Vector2i(unit.x,unit.y)
		var path:=_path(p,targets)
		if path.size()>1:
			var next:=path[1]
			var d:=next-p
			unit.x=next.x;unit.y=next.y
			unit.facing=0 if d.y>0 else (1 if d.x>0 else (2 if d.y<0 else 3))
			unit.state="Approaching"
		else:unit.state="Attacking" if p in targets else "Blocked"
	# A guard has a finite number of genuine interceptions determined by
	# post level. The guard must be alive, on duty, in range, and assigned to
	# a completed post. Position and staffing can change a raid outcome.
	if clock<24.0:return
	for v:Dictionary in villagers:
		if not v.alive or v.state not in ["Guarding","Intercepting"] or v.work_id<0:continue
		var post:=buildings[int(v.work_id)]
		if post.type!="guard_post" or not post.complete or post.upgrading:continue
		var key:=str(v.id)
		if int(raid_wave.spent.get(key,0))>=int(post.level):continue
		var nearest:Dictionary={}
		var distance:=MELEE_RANGE
		for unit:Dictionary in raid_wave.units:
			if unit.hp<=0:continue
			var d:=Vector2(unit.x-v.x,unit.y-v.y).length()
			if d<=distance:
				distance=d;nearest=unit
		if nearest.is_empty():continue
		nearest.hp=0;nearest.state="Defeated"
		raid_wave.spent[key]=int(raid_wave.spent.get(key,0))+1
		raid_wave.hits.append({"guard":int(v.id),"enemy":int(nearest.id),"clock":int(clock),"from":[int(v.x),int(v.y)],"to":[int(nearest.x),int(nearest.y)]})

func _resolve_raid()->void:
	var required:=raid_requirement(day)
	# Legacy v1 mid-raid saves may not have wave state. They retain the old
	# deterministic guard check rather than losing a working defense.
	var live_wave:bool=not raid_wave.is_empty() and raid_wave.day==day
	var strength:int=_raid_defeated() if live_wave else mini(_guard_strength(),required)
	var protected:bool=strength>=required
	var loss={"food":0,"wood":0,"coins":0}
	if protected:
		protected_once=true
		var reward:=_add_stock("coins",required*2)
		_event("Threat repelled","The staffed watch posts protected supplies and earned %d coins."%reward)
	else:
		var base:=2 if difficulty=="easy" else (6 if difficulty=="hard" else 4)
		var impact:=maxi(1,ceili(float(base)*(required-strength)/maxi(1,required)))
		for key in loss:
			var amount=impact/2 if key=="coins" else impact
			loss[key]=_take_stock(key,amount)
		_event("Raid damage","The village lost %d food, %d wood and %d coins."%[loss.food,loss.wood,loss.coins])
	if live_wave:raid_wave.resolved=true
	last_raid={"day":day,"strength":strength,"required":required,"protected":protected,"loss":loss,"rules":3 if live_wave else 2}

func tick(seconds:float=1.0)->Array[Dictionary]:
	var reports:Array[Dictionary]=[]
	if defeated() or not is_finite(seconds) or seconds<0 or seconds>DAY_SECONDS*5:return reports
	accumulator+=seconds
	while accumulator>=1.0:
		accumulator-=1.0
		var report=_second()
		if not report.is_empty():reports.append(report)
		if defeated():
			accumulator=0.0
			break
	return reports

func step_day()->void:
	tick(float(DAY_SECONDS-int(clock)))

func set_labour_policy(value:String)->bool:
	if defeated() or value not in LABOUR_POLICIES or value==labour_policy:return false
	labour_policy=value
	_dirty_jobs=true
	var names={"balanced":"Balanced","provisions":"Food first","materials":"Materials first"}
	_event("Council policy",String(names[value])+" adopted. Settlers will reprioritize their next work shift.")
	return true

# Planning is side-effect-free: the People screen forecasts the same assignment
# order that the simulation applies at the next tick. Guards always remain first.
func _job_plan()->Array[int]:
	var jobs:Array[int]=[]
	# Guards take a real defensive shift on raid days, trading away production labour.
	if day%3==0:
		var guard_posts:=_ordered_guard_posts()
		var coverage:=0
		for b in guard_posts:
			if coverage>=raid_requirement(day):break
			jobs.append(b.id);coverage+=int(b.level)
	var construction:Array[int]=[]
	for b in buildings:
		if not b.complete or b.upgrading:construction.append(int(b.id))
	var first_sites:Dictionary={}
	var first_order:Array[int]=[]
	var extra_sites:Array[int]=[]
	var extra_fields:Array[int]=[]
	for kind in ["farm","bakery","lumber","quarry","market"]:
		for b in buildings:
			if b.type==kind and b.complete and not b.upgrading:
				first_order.append(int(b.id));first_sites[kind]=int(b.id);break
	# Balanced retains the original order. Policies reserve basic supply jobs
	# ahead of other projects, without taking the final available builder slot.
	var reserved:Dictionary={}
	if labour_policy!="balanced":
		var preferred=["farm","bakery"] if labour_policy=="provisions" else ["farm","bakery","lumber","quarry"]
		var limit:=maxi(0,living_count()-jobs.size()-(1 if not construction.is_empty() else 0))
		for kind in preferred:
			if limit>0 and first_sites.has(kind):
				var id:int=first_sites[kind]
				jobs.append(id);reserved[id]=true;limit-=1
	jobs.append_array(construction)
	for id in first_order:
		if not reserved.has(id):jobs.append(id)
	var order=["farm","bakery","lumber","quarry","market"]
	if labour_policy=="materials":order=["lumber","quarry","farm","bakery","market"]
	for kind in order:
		for b in buildings:
			if b.type==kind and b.complete and not b.upgrading and int(b.id)!=int(first_sites.get(kind,-1)):extra_sites.append(int(b.id))
	for b in buildings:
		if b.type=="farm" and b.complete and not b.upgrading:extra_fields.append(int(b.id))
	jobs.append_array(extra_sites)
	jobs.append_array(extra_fields)
	return jobs

func labour_forecast()->Dictionary:
	var counts={"guards":0,"builders":0,"food":0,"materials":0,"trade":0,"idle":0}
	var jobs:=_job_plan()
	for i in range(living_count()):
		if i>=jobs.size():counts.idle+=1;continue
		var b:Dictionary=buildings[jobs[i]]
		if not b.complete or b.upgrading:counts.builders+=1
		elif b.type=="guard_post":counts.guards+=1
		elif b.type in ["farm","bakery"]:counts.food+=1
		elif b.type in ["lumber","quarry"]:counts.materials+=1
		elif b.type=="market":counts.trade+=1
	return counts

func labour_actual()->Dictionary:
	var counts={"guards":0,"builders":0,"food":0,"materials":0,"trade":0,"idle":0}
	var active:=0
	var walking:=0
	var resting:=0
	var blocked:=0
	for v in villagers:
		if not v.alive:continue
		if v.work_id<0:counts.idle+=1
		else:
			var b:Dictionary=buildings[int(v.work_id)]
			if not b.complete or b.upgrading:counts.builders+=1
			elif b.type=="guard_post":counts.guards+=1
			elif b.type in ["farm","bakery"]:counts.food+=1
			elif b.type in ["lumber","quarry"]:counts.materials+=1
			elif b.type=="market":counts.trade+=1
		match String(v.state):
			"Building","Farming","Baking","Gathering","Mining","Trading","Guarding","Intercepting":active+=1
			"Walking":walking+=1
			"Resting":resting+=1
			"Blocked":blocked+=1
	return {"assigned":counts,"on_task":active,"walking":walking,"resting":resting,"blocked":blocked,"idle_state":living_count()-active-walking-resting-blocked}

func _assign_jobs()->void:
	var jobs:=_job_plan()
	for b in buildings:b.workers=0
	var index=0
	for v in villagers:
		if not v.alive:v.work_id=-1;v.work_ticks=0;continue
		var new_id=jobs[index] if index<jobs.size() else -1
		if new_id!=v.work_id:v.work_ticks=0
		v.work_id=new_id
		if new_id>=0:buildings[new_id].workers+=1
		index+=1
	# Existing cottages house actual residents, up to their capacity, in ID order.
	var home_slots:Array[int]=[]
	for b in buildings:
		if b.type=="house" and b.complete:
			for i in range(int(b.capacity)):home_slots.append(b.id)
	var person=0
	for v in villagers:
		if not v.alive:continue
		v.home_id=home_slots[person] if person<home_slots.size() else 0
		person+=1
	_dirty_jobs=false

func _move_to(v:Dictionary,b:Dictionary)->bool:
	var targets=_approach(b)
	var path=_path(Vector2i(v.x,v.y),targets)
	if path.is_empty():
		v.state="Blocked"
		return false
	var target=path[-1]
	v.target_x=target.x;v.target_y=target.y
	if path.size()<=1:return true
	v.x=path[1].x;v.y=path[1].y
	v.state="Walking"
	return false

func _add_stock(good:String,amount:int,source:String="")->int:
	var added=mini(maxi(0,amount),maxi(0,int(storage_limits()[good])-int(resources[good])))
	resources[good]+=added
	economy_today.income[good]+=added
	if source=="production":economy_today.production[good]+=added
	if source=="trade" and good=="coins":economy_today.trade_coins+=added
	return added

func _produce(b:Dictionary)->void:
	var extra=int(b.level)-1
	match b.type:
		"farm":_add_stock("grain",2+extra,"production")
		"lumber":_add_stock("wood",2+extra,"production")
		"quarry":_add_stock("stone",2+extra,"production")
		"bakery":
			var amount=mini(2+extra,mini(int(resources.grain),maxi(0,int(storage_limits().food)-int(resources.food))))
			_take_stock("grain",amount);_add_stock("food",amount,"production")
		"market":
			# Keep a minimum working stock; only export when entire coin payment fits.
			if resources.wood>=8 and resources.coins<=int(storage_limits().coins)-(3+extra):
				_take_stock("wood",2);_add_stock("coins",3+extra,"trade")

func _intercept_worker(v:Dictionary,post:Dictionary)->bool:
	if raid_wave.is_empty() or raid_wave.resolved or int(raid_wave.spent.get(str(v.id),0))>=int(post.level):return false
	var post_center:=Vector2(post.x,post.y)
	var p:=Vector2i(v.x,v.y)
	var nearest:Dictionary={}
	var best_distance:=INF
	for unit:Dictionary in raid_wave.units:
		if unit.hp<=0 or post_center.distance_to(Vector2(unit.x,unit.y))>RAID_RANGE:continue
		var d:=Vector2(p).distance_to(Vector2(unit.x,unit.y))
		if d<best_distance:
			best_distance=d;nearest=unit
	if nearest.is_empty():return false
	var enemy:=Vector2i(nearest.x,nearest.y)
	if Vector2(p-enemy).length()<=MELEE_RANGE:
		v.state="Guarding"
		return true
	var targets:Array[Vector2i]=[]
	for d in DIRS:
		var q:=enemy+Vector2i(d)
		if not _blocked(q):targets.append(q)
	var path:=_path(p,targets)
	if path.size()>1:
		v.x=path[1].x;v.y=path[1].y
		v.target_x=path[-1].x;v.target_y=path[-1].y
		v.state="Intercepting";v.energy=maxi(0,int(v.energy)-1)
		return true
	return false

func _advance_worker(v:Dictionary)->void:
	if not v.alive:return
	var resting=clock>=48.0 or int(v.energy)<15
	if resting or v.work_id<0:
		var home=buildings[int(v.home_id)]
		if _move_to(v,home):
			v.state="Resting"
			v.energy=mini(100,int(v.energy)+(5+int(home.level)-1 if home.type=="house" else 3))
		return
	var b=buildings[int(v.work_id)]
	if b.type=="guard_post" and b.complete and not b.upgrading and _intercept_worker(v,b):return
	if not _move_to(v,b):return
	v.energy=maxi(0,int(v.energy)-1)
	if not b.complete or b.upgrading:
		v.state="Building"
		b.build_left=maxi(0,int(b.build_left)-1)
		var total=6 if b.upgrading else int(TYPES[b.type].build_seconds)
		b.progress=1.0-float(b.build_left)/float(maxi(1,total))
		if b.build_left==0:
			if b.upgrading:
				b.level=2;b.upgrading=false
				if b.type=="house":b.capacity+=2
				_event("Upgrade complete",TYPES[b.type].title+" is now level 2.")
			else:
				b.complete=true
				_event("Construction complete",TYPES[b.type].title+" is ready.")
			b.progress=1.0;_dirty_jobs=true
		return
	v.state=String({"guard_post":"Guarding","farm":"Farming","bakery":"Baking","lumber":"Gathering","quarry":"Mining","market":"Trading"}.get(b.type,"Working"))
	if b.type=="guard_post":return
	v.work_ticks+=1
	if int(v.work_ticks)>=4:
		v.work_ticks=0
		_produce(b)

func _second()->Dictionary:
	if _dirty_jobs:_assign_jobs()
	for v in villagers:_advance_worker(v)
	if _dirty_jobs:_assign_jobs()
	elapsed+=1
	clock+=1.0
	if day%3==0 and clock==RAID_START:_start_raid()
	if day%3==0 and clock>RAID_START and clock<=RAID_RESOLVE:_advance_raid()
	if day%3==0 and clock==RAID_RESOLVE:_resolve_raid()
	if not raid_wave.is_empty() and raid_wave.resolved and clock>=RAID_RESOLVE+3:raid_wave.clear()
	var report:Dictionary={}
	if clock>=DAY_SECONDS:
		clock=0.0;day+=1;_dirty_jobs=true;raid_wave.clear()
		if day%3==2:_event("Threat warning","A village raid is expected tomorrow at dusk. Staff a watch post.")
		var fed=0
		var hungry=0
		for v in villagers:
			if not v.alive:continue
			if resources.food>0:
				economy_today.meals+=_take_stock("food",1);v.hunger=maxi(0,int(v.hunger)-25);fed+=1
				v.health=mini(100,int(v.health)+3)
			else:
				v.hunger=mini(100,int(v.hunger)+35);hungry+=1
				if v.hunger>=65:v.health=maxi(0,int(v.health)-15)
			if v.health==0:
				v.alive=false;v.state="Deceased";v.work_id=-1;v.work_ticks=0;_dirty_jobs=true
		if hungry>0:_event("Food shortage","%d settlers missed a meal."%hungry)
		if defeated():_event("Settlement lost","All settlers have died. Start a new world to try again.")
		# Daily meals close the outgoing day; arrivals eat the new day's budget.
		economy_last=economy_today.duplicate(true)
		economy_today=_new_ledger(day,0)
		if not defeated():_try_migrate()
		report={"day":day-1,"fed":fed,"hungry":hungry,"resources":resources.duplicate()}
		last_report=report.duplicate(true)
	if objective().complete and not goal_celebrated:
		goal_celebrated=true
		_event("Hamlet founded","Your village has food, homes and a working bakery!")
	if goal_celebrated and not prosperity_claimed:
		var milestone:=prosperity()
		if milestone.current==milestone.target:
			prosperity_claimed=true
			_add_stock("coins",20)
			_event("Village charter","The settlement prospered through its second defense. Charter earned and 20 coins awarded.")
	return report

func _event(title:String,detail:String)->void:
	events.append({"day":day,"title":title,"detail":detail})
	if events.size()>24:events.pop_front()

func snapshot()->Dictionary:
	return {"version":SAVE_VERSION,"seed":seed,"difficulty":difficulty,"protected_once":protected_once,"last_raid":last_raid.duplicate(true),"day":day,"clock":clock,"elapsed":elapsed,"accumulator":accumulator,"resources":resources.duplicate(true),"buildings":buildings.duplicate(true),"villagers":villagers.duplicate(true),"events":events.duplicate(true),"goal_celebrated":goal_celebrated,"last_report":last_report.duplicate(true),"dirty_jobs":_dirty_jobs,"last_relief_day":last_relief_day,"prosperity_claimed":prosperity_claimed,"raid_wave":raid_wave.duplicate(true),"labour_policy":labour_policy,"economy_today":economy_today.duplicate(true),"economy_last":economy_last.duplicate(true),"last_contract_day":last_contract_day}

func _int_ok(v:Variant,lo:int,hi:int)->bool:
	return typeof(v) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(v)) and floor(float(v))==float(v) and v>=lo and v<=hi

func _finite_ok(v:Variant,lo:float,hi:float)->bool:
	return typeof(v) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(v)) and v>=lo and v<=hi

func _valid_ledger(value:Variant,expected_day:int,max_clock:int)->bool:
	if typeof(value)!=TYPE_DICTIONARY or value.size()!=9:return false
	if not _int_ok(value.get("day"),expected_day,expected_day) or not _int_ok(value.get("from_clock"),0,max_clock):return false
	if typeof(value.get("partial"))!=TYPE_BOOL or int(value.from_clock)>0 and not value.partial:return false
	for name in ["opening","income","outflow","production"]:
		var goods=value.get(name)
		if typeof(goods)!=TYPE_DICTIONARY or goods.size()!=GOODS.size():return false
		for key in GOODS:
			if not _int_ok(goods.get(key),0,1000000):return false
	for key in GOODS:
		if value.production[key]>value.income[key] or value.opening[key]+value.income[key]-value.outflow[key]<0:return false
	if value.production.coins!=0:return false
	if int(value.day)==1 and not value.partial:
		var initial={"food":18,"wood":34,"stone":18,"grain":0,"coins":12}
		for key in GOODS:
			if int(value.opening[key])!=int(initial[key]):return false
	return _int_ok(value.get("meals"),0,MAX_RESIDENTS) and value.meals<=value.outflow.food and _int_ok(value.get("trade_coins"),0,1000000) and value.trade_coins<=value.income.coins

func _normalize_ledger(value:Dictionary)->Dictionary:
	var result:=value.duplicate(true)
	for name in ["day","from_clock","meals","trade_coins"]:result[name]=int(result[name])
	for name in ["opening","income","outflow","production"]:
		for key in GOODS:result[name][key]=int(result[name][key])
	return result

func restore(data:Dictionary)->bool:
	# Use a temporary state and validate all data before replacing a live village.
	if not _int_ok(data.get("version"),SAVE_VERSION,SAVE_VERSION) or not _int_ok(data.get("seed"),-2147483648,2147483647):return false
	if data.get("difficulty") not in DIFFICULTIES or typeof(data.get("protected_once"))!=TYPE_BOOL or typeof(data.get("last_raid"))!=TYPE_DICTIONARY:return false
	if not _int_ok(data.get("day"),1,1000000) or not _int_ok(data.get("clock"),0,DAY_SECONDS-1) or not _int_ok(data.get("elapsed"),0,60000000):return false
	if int(data.elapsed)!=(int(data.day)-1)*DAY_SECONDS+int(data.clock) or not _finite_ok(data.get("accumulator"),0,0.999999999999):return false
	if typeof(data.get("resources"))!=TYPE_DICTIONARY or data.resources.size()!=GOODS.size():return false
	if typeof(data.get("buildings"))!=TYPE_ARRAY or data.buildings.is_empty() or data.buildings.size()>MAX_BUILDINGS:return false
	if typeof(data.get("villagers"))!=TYPE_ARRAY or data.villagers.size()<NAMES.size() or data.villagers.size()>MAX_RESIDENTS:return false
	if typeof(data.get("events"))!=TYPE_ARRAY or data.events.size()>24 or typeof(data.get("goal_celebrated"))!=TYPE_BOOL or typeof(data.get("dirty_jobs"))!=TYPE_BOOL:return false
	if typeof(data.get("last_report"))!=TYPE_DICTIONARY:return false
	if not _int_ok(data.get("last_relief_day",-2),-2,int(data.day)):return false
	if typeof(data.get("prosperity_claimed",false))!=TYPE_BOOL or data.get("prosperity_claimed",false) and not data.goal_celebrated:return false
	if typeof(data.get("labour_policy","balanced"))!=TYPE_STRING or data.get("labour_policy","balanced") not in LABOUR_POLICIES:return false
	var extension_count:=int(data.has("economy_today"))+int(data.has("economy_last"))+int(data.has("last_contract_day"))
	if extension_count!=0 and extension_count!=3:return false
	if extension_count==3:
		if not _valid_ledger(data.economy_today,int(data.day),int(data.clock)) or typeof(data.economy_last)!=TYPE_DICTIONARY:return false
		var current:Dictionary=data.economy_today
		var prior:Dictionary=data.economy_last
		if current.meals!=0:return false
		if prior.is_empty() and int(data.day)>1 and not current.partial:return false
		if not prior.is_empty():
			if int(data.day)<=1 or not _valid_ledger(prior,int(data.day)-1,DAY_SECONDS-1):return false
			if data.last_report.is_empty() or prior.meals!=data.last_report.get("fed",-1) or prior.day!=data.last_report.get("day",-1):return false
			for key in GOODS:
				if int(prior.opening[key])+int(prior.income[key])-int(prior.outflow[key])!=int(current.opening[key]):return false
		for key in GOODS:
			if not _int_ok(data.resources.get(key),0,1000000):return false
			if int(current.opening[key])+int(current.income[key])-int(current.outflow[key])!=int(data.resources[key]):return false
		if not _int_ok(data.last_contract_day,-1,int(data.day)) or data.last_contract_day==0:return false
		if int(data.last_contract_day)>=1 and not data.goal_celebrated:return false
		if int(data.last_contract_day)==int(data.day) and (current.trade_coins<SUPPLY_REWARD or current.outflow.food<SUPPLY_COST.food or current.outflow.wood<SUPPLY_COST.wood):return false
		if not prior.is_empty() and int(data.last_contract_day)==int(prior.day) and (prior.trade_coins<SUPPLY_REWARD or prior.outflow.food<SUPPLY_COST.food or prior.outflow.wood<SUPPLY_COST.wood):return false
	if not data.last_report.is_empty():
		if not _int_ok(data.last_report.get("day"),1,int(data.day)) or not _int_ok(data.last_report.get("fed"),0,MAX_RESIDENTS) or not _int_ok(data.last_report.get("hungry"),0,MAX_RESIDENTS) or typeof(data.last_report.get("resources"))!=TYPE_DICTIONARY:return false
		for key in GOODS:
			if not _int_ok(data.last_report.resources.get(key),0,100000):return false
	if not data.last_raid.is_empty():
		var raid=data.last_raid
		if not _int_ok(raid.get("day"),3,int(data.day)) or int(raid.day)%3!=0 or not _int_ok(raid.get("strength"),0,MAX_RESIDENTS*2) or not _int_ok(raid.get("required"),1,4) or typeof(raid.get("protected"))!=TYPE_BOOL or typeof(raid.get("loss"))!=TYPE_DICTIONARY:return false
		if raid.day==data.day and data.clock<36:return false
		var expected:int=2 if data.difficulty=="hard" else 1
		if not _int_ok(raid.get("rules",1),1,3):return false
		if int(raid.get("rules",1)) in [2,3]:
			var escalation:=maxi(0,(int(raid.day)-3)/6)
			if data.difficulty=="normal" and raid.day>=6:escalation=maxi(1,escalation)
			expected=mini(4,expected+escalation)
		elif raid.get("rules",1)!=1:return false
		if int(raid.get("rules",1))==3 and raid.strength>raid.required:return false
		if raid.required!=expected or raid.protected!=(raid.strength>=raid.required):return false
		for key in ["food","wood","coins"]:
			if not _int_ok(raid.loss.get(key),0,6) or raid.protected and raid.loss[key]!=0:return false
		if raid.protected and not data.protected_once:return false
	var wave=data.get("raid_wave",{})
	if typeof(wave)!=TYPE_DICTIONARY:return false
	if not wave.is_empty():
		if not _int_ok(wave.get("day"),int(data.day),int(data.day)) or int(wave.day)%3!=0:return false
		if not _int_ok(wave.get("required"),1,4) or typeof(wave.get("units"))!=TYPE_ARRAY or wave.units.size()!=int(wave.required):return false
		var expected_wave:int=2 if data.difficulty=="hard" else 1
		var escalation:=maxi(0,(int(wave.day)-3)/6)
		if data.difficulty=="normal" and wave.day>=6:escalation=maxi(1,escalation)
		if wave.required!=mini(4,expected_wave+escalation):return false
		if typeof(wave.get("resolved"))!=TYPE_BOOL or typeof(wave.get("spent"))!=TYPE_DICTIONARY or typeof(wave.get("hits"))!=TYPE_ARRAY:return false
		if int(data.clock)<RAID_START or int(data.clock)>RAID_RESOLVE+2 or bool(wave.resolved)!=(int(data.clock)>=RAID_RESOLVE):return false
		var dead:=0
		for i in range(wave.units.size()):
			var unit=wave.units[i]
			if typeof(unit)!=TYPE_DICTIONARY or not _int_ok(unit.get("id"),i,i) or not _int_ok(unit.get("x"),0,WIDTH-1) or not _int_ok(unit.get("y"),0,HEIGHT-1) or not _int_ok(unit.get("hp"),0,1) or not _int_ok(unit.get("facing"),0,3):return false
			if unit.get("state") not in ["Approaching","Attacking","Blocked","Defeated"] or (unit.hp==0)!=(unit.state=="Defeated"):return false
			if unit.hp==0:dead+=1
		if wave.hits.size()!=dead or wave.spent.size()>MAX_RESIDENTS:return false
		var seen_hits:Dictionary={};var counts:Dictionary={};var last_hit_clock:=23
		for hit in wave.hits:
			if typeof(hit)!=TYPE_DICTIONARY or not _int_ok(hit.get("enemy"),0,wave.units.size()-1) or not _int_ok(hit.get("guard"),0,data.villagers.size()-1) or not _int_ok(hit.get("clock"),24,RAID_RESOLVE):return false
			if hit.clock>data.clock or int(hit.clock)<last_hit_clock or seen_hits.has(int(hit.enemy)) or wave.units[int(hit.enemy)].hp!=0:return false
			last_hit_clock=int(hit.clock)
			seen_hits[int(hit.enemy)]=true
			counts[str(int(hit.guard))]=int(counts.get(str(int(hit.guard)),0))+1
			for key in ["from","to"]:
				if typeof(hit.get(key))!=TYPE_ARRAY or hit[key].size()!=2 or not _int_ok(hit[key][0],0,WIDTH-1) or not _int_ok(hit[key][1],0,HEIGHT-1):return false
			if Vector2(hit.from[0],hit.from[1]).distance_to(Vector2(hit.to[0],hit.to[1]))>MELEE_RANGE+.0001:return false
			var defeated_unit=wave.units[int(hit.enemy)]
			if int(defeated_unit.x)!=int(hit.to[0]) or int(defeated_unit.y)!=int(hit.to[1]):return false
		if wave.spent.size()!=counts.size():return false
		for key in wave.spent:
			if not counts.has(key) or not _int_ok(wave.spent[key],1,2) or wave.spent[key]!=counts[key]:return false
		if wave.resolved and (data.last_raid.is_empty() or data.last_raid.day!=wave.day or data.last_raid.strength!=dead):return false
	if data.protected_once and (data.day<3 or data.last_raid.is_empty()):return false
	if data.goal_celebrated and not data.protected_once:return false
	var temp=_terrain(int(data.seed))
	var occupied={}
	var max_store=48
	for i in range(data.buildings.size()):
		var b=data.buildings[i]
		if typeof(b)!=TYPE_DICTIONARY or not _int_ok(b.get("id"),i,i) or not TYPES.has(b.get("type")):return false
		var spec=TYPES[b.type]
		if not _int_ok(b.get("x"),0,WIDTH-1) or not _int_ok(b.get("y"),0,HEIGHT-1) or not _int_ok(b.get("width"),spec.width,spec.width) or not _int_ok(b.get("height"),spec.height,spec.height):return false
		if b.x+b.width>WIDTH or b.y+b.height>HEIGHT:return false
		if not _int_ok(b.get("level"),1,2) or typeof(b.get("complete"))!=TYPE_BOOL or typeof(b.get("upgrading"))!=TYPE_BOOL or not _finite_ok(b.get("progress"),0,1):return false
		if not _int_ok(b.get("workers"),0,MAX_RESIDENTS) or not _int_ok(b.get("capacity"),spec.capacity+(2 if b.type=="house" and b.level==2 else 0),spec.capacity+(2 if b.type=="house" and b.level==2 else 0)) or not _int_ok(b.get("build_left"),0,20):return false
		if i==0:
			if b.type!="camp" or b.x!=10 or b.y!=7 or not b.complete or b.upgrading or b.level!=1:return false
		elif b.type=="camp":return false
		if b.upgrading:
			if not b.complete or b.level!=1 or b.build_left<1 or b.build_left>6 or not is_equal_approx(float(b.progress),1.0-float(b.build_left)/6.0):return false
		elif b.complete:
			if b.build_left!=0 or not is_equal_approx(float(b.progress),1.0):return false
		elif b.level!=1 or b.build_left<1 or b.build_left>spec.build_seconds or not is_equal_approx(float(b.progress),1.0-float(b.build_left)/float(spec.build_seconds)):return false
		for yy in range(int(b.y),int(b.y+b.height)):
			for xx in range(int(b.x),int(b.x+b.width)):
				var point=Vector2i(xx,yy)
				if occupied.has(point) or temp[yy*WIDTH+xx].terrain!="grass":return false
				occupied[point]=true
		if b.type=="storehouse" and b.complete:max_store+=32*int(b.level)
	for key in GOODS:
		var cap=999 if key=="coins" else max_store+(16 if key=="wood" else 0)
		if not _int_ok(data.resources.get(key),0,cap):return false
	for i in range(data.villagers.size()):
		var v=data.villagers[i]
		if typeof(v)!=TYPE_DICTIONARY or not _int_ok(v.get("id"),i,i) or v.get("name")!=resident_name(i):return false
		if not _int_ok(v.get("x"),0,WIDTH-1) or not _int_ok(v.get("y"),0,HEIGHT-1) or not _int_ok(v.get("target_x"),0,WIDTH-1) or not _int_ok(v.get("target_y"),0,HEIGHT-1):return false
		if typeof(v.get("alive"))!=TYPE_BOOL:return false
		if v.alive and (occupied.has(Vector2i(v.x,v.y)) or temp[int(v.y)*WIDTH+int(v.x)].terrain=="water"):return false
		if not _int_ok(v.get("home_id"),0,data.buildings.size()-1) or not _int_ok(v.get("work_id"),-1,data.buildings.size()-1) or not _int_ok(v.get("work_ticks"),0,3):return false
		var home=data.buildings[int(v.home_id)]
		if not home.complete or home.type not in ["camp","house"]:return false
		if typeof(v.get("alive"))!=TYPE_BOOL or v.get("state") not in ["Idle","Resting","Walking","Blocked","Building","Farming","Baking","Gathering","Mining","Trading","Guarding","Intercepting","Working","Deceased"]:return false
		for key in ["energy","hunger","health"]:
			if not _int_ok(v.get(key),0,100):return false
		if (v.health==0)==v.alive:return false
		if (v.state=="Deceased")==bool(v.alive):return false
		if not v.alive and v.work_id!=-1:return false
		if v.work_id>=0:
			var workplace=data.buildings[int(v.work_id)]
			if workplace.complete and not workplace.upgrading and workplace.type not in ["farm","bakery","lumber","quarry","market","guard_post"]:return false
		if v.alive and v.state=="Working":return false
	var last_recorded_contract:=-1
	for e in data.events:
		if typeof(e)!=TYPE_DICTIONARY or not _int_ok(e.get("day"),1,int(data.day)) or typeof(e.get("title"))!=TYPE_STRING or typeof(e.get("detail"))!=TYPE_STRING or e.title.length()>100 or e.detail.length()>300:return false
		if e.title=="Supply delivery":
			if extension_count==0 or e.detail!="A supply commission delivered 6 food and 4 wood for 12 coins.":return false
			last_recorded_contract=maxi(last_recorded_contract,int(e.day))
	if last_recorded_contract>=1 and last_recorded_contract!=int(data.get("last_contract_day",-1)):return false
	# Validate geometry and actual access paths using temporary model, not live state.
	var probe=get_script().new()
	probe.tiles=temp
	probe.buildings.assign(data.buildings)
	var camp_access=probe._approach(probe.buildings[0])
	if camp_access.is_empty():return false
	var anchor=camp_access[0]
	if not wave.is_empty():
		for unit in wave.units:
			var pos:=Vector2i(int(unit.x),int(unit.y))
			if temp[pos.y*WIDTH+pos.x].terrain=="water":return false
			if unit.hp>0 and (occupied.has(pos) or not wave.resolved and probe._path(pos,camp_access).is_empty()):return false
	var expected_workers={}
	var expected_home={}
	for v in data.villagers:
		if v.alive:
			if probe._path(Vector2i(v.x,v.y),camp_access).is_empty():return false
			expected_home[int(v.home_id)]=int(expected_home.get(int(v.home_id),0))+1
			if v.work_id>=0:expected_workers[int(v.work_id)]=int(expected_workers.get(int(v.work_id),0))+1
	for b in probe.buildings:
		if probe._path(anchor,probe._approach(b)).is_empty():return false
		if b.type=="lumber" and not probe._has_terrain_near(int(b.x),int(b.y),int(b.width),int(b.height),"forest"):return false
		if b.type=="quarry" and not probe._has_terrain_near(int(b.x),int(b.y),int(b.width),int(b.height),"rock"):return false
		if not data.dirty_jobs and int(b.workers)!=int(expected_workers.get(int(b.id),0)):return false
		var job_cap:int=1 if not b.complete or b.upgrading else (int(b.capacity) if b.type in ["farm","bakery","lumber","quarry","market","guard_post"] else 0)
		if not data.dirty_jobs and int(expected_workers.get(int(b.id),0))>job_cap:return false
		if int(expected_home.get(int(b.id),0))>int(b.capacity):return false
	if data.goal_celebrated:
		for kind in ["house","farm","bakery"]:
			if probe._count_complete(kind)<1:return false
	# Commit only now; normalize JSON's integral float representation.
	seed=int(data.seed);difficulty=data.difficulty;protected_once=data.protected_once;last_raid=data.last_raid.duplicate(true)
	if not last_raid.is_empty():
		for key in ["day","strength","required"]:last_raid[key]=int(last_raid[key])
		if last_raid.has("rules"):last_raid.rules=int(last_raid.rules)
		for key in ["food","wood","coins"]:last_raid.loss[key]=int(last_raid.loss[key])
	day=int(data.day);clock=float(data.clock);elapsed=int(data.elapsed);accumulator=float(data.accumulator)
	tiles=temp
	resources={}
	for key in GOODS:resources[key]=int(data.resources[key])
	buildings.assign(data.buildings.duplicate(true))
	for b in buildings:
		for key in ["id","x","y","width","height","level","workers","capacity","build_left"]:b[key]=int(b[key])
		if b.upgrading:b.progress=1.0-float(b.build_left)/6.0
		elif b.complete:b.progress=1.0
		else:b.progress=1.0-float(b.build_left)/float(maxi(1,int(TYPES[b.type].build_seconds)))
	villagers.assign(data.villagers.duplicate(true))
	for v in villagers:
		for key in ["id","home_id","work_id","x","y","target_x","target_y","energy","hunger","health","work_ticks"]:v[key]=int(v[key])
	events.assign(data.events.duplicate(true))
	for e in events:e.day=int(e.day)
	goal_celebrated=data.goal_celebrated
	last_report=data.last_report.duplicate(true)
	if not last_report.is_empty():
		for key in ["day","fed","hungry"]:last_report[key]=int(last_report.get(key,0))
		if typeof(last_report.get("resources"))==TYPE_DICTIONARY:
			for key in GOODS:last_report.resources[key]=int(last_report.resources.get(key,0))
	_dirty_jobs=data.dirty_jobs
	last_relief_day=int(data.get("last_relief_day",-2))
	prosperity_claimed=bool(data.get("prosperity_claimed",false))
	labour_policy=String(data.get("labour_policy","balanced"))
	economy_today=_normalize_ledger(data.economy_today) if data.has("economy_today") else _new_ledger(day,int(clock),true)
	economy_last=_normalize_ledger(data.economy_last) if not data.get("economy_last",{}).is_empty() else {}
	last_contract_day=int(data.get("last_contract_day",-1))
	raid_wave=data.get("raid_wave",{}).duplicate(true)
	if not raid_wave.is_empty():
		raid_wave.day=int(raid_wave.day);raid_wave.required=int(raid_wave.required)
		for unit in raid_wave.units:
			for key in ["id","x","y","hp","facing"]:unit[key]=int(unit[key])
		for key in raid_wave.spent:raid_wave.spent[key]=int(raid_wave.spent[key])
		for hit in raid_wave.hits:
			for key in ["guard","enemy","clock"]:hit[key]=int(hit[key])
			for key in ["from","to"]:hit[key]=[int(hit[key][0]),int(hit[key][1])]
	return true
