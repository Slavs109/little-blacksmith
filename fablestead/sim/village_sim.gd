extends RefCounted
## Deterministic daily simulation. All simulation data is JSON-safe, no scene dependency.
const SEASONS = ["Spring", "Summer", "Autumn", "Winter"]
const SEASON_LENGTH = 12
const ECONOMIES = ["mixed", "private", "shared"]
const DIFFICULTIES = ["easy", "normal", "hard"]
const RATIONS = ["frugal", "normal", "generous"]
const PRIORITIES = ["balanced", "food", "wood", "trade"]
const BUDGETS = ["balanced", "household", "invest"]
const JOBS = ["farmer", "woodcutter", "artisan", "merchant", "homemaker", "child", "elder", "forager", "gatherer", "miller"]
const GOODS = ["food", "wood", "tools", "coins", "grain"]
const NAMES = ["Alden", "Mira", "Rowan", "Elin", "Garrick", "Tessa", "Bram", "Nell", "Ivo", "Sable", "Hugh", "Cora", "Oren", "Faye", "Edric", "Lina", "Finn", "Mae", "Jory", "Wren"]
const MAX_POPULATION = 2000
const MAX_RESOURCE = 100000000
const SAVE_VERSION = 2
var seed: int = 7
var economy: String = "mixed"
var difficulty: String = "normal"
var day: int = 1
var hour: float = 8.0
var season: String = "Spring"
var season_day: int = 1
var villagers: Array[Dictionary] = []
var households: Array[Dictionary] = []
var buildings: Array[Dictionary] = []
var resources: Dictionary = {}
var policies: Dictionary = {}
var last_report: Dictionary = {}
var events: Array[Dictionary] = []
var founding: bool = true
var claimed_goals: Array[String] = []
var upgrade_levels: Dictionary = {"granary": 0, "workshop": 0, "market": 0}
var pending_dilemma: Dictionary = {}
var warmth_days: int = 0
var completed_winter: bool = false

func initialize(world_seed: int = 7, economy_mode: String = "mixed", difficulty_mode: String = "normal", population: int = 16, founding_mode: bool = true) -> void:
	founding = founding_mode
	claimed_goals.clear()
	upgrade_levels = {"granary":0,"workshop":0,"market":0}
	pending_dilemma.clear()
	warmth_days = 0
	completed_winter = false
	seed = clampi(world_seed, -2147483648, 2147483647)
	economy = economy_mode if economy_mode in ECONOMIES else "mixed"
	difficulty = difficulty_mode if difficulty_mode in DIFFICULTIES else "normal"
	day = 1
	hour = 8.0
	_update_calendar()
	villagers.clear()
	households.clear()
	buildings.clear()
	events.clear()
	last_report.clear()
	population = clampi(population, 12, 20 if founding else MAX_POPULATION)
	resources = {"food": population * 6, "wood": population * (5 if founding else 3), "tools": population, "coins": population * 8, "grain":0}
	policies = {"ration": "normal", "tax": 10, "priority": "balanced"}
	if founding: policies["budget"]="balanced"
	var rng = RandomNumberGenerator.new()
	rng.seed = seed
	var remaining = population
	var n = 0
	while remaining > 0:
		var size = mini(remaining, 3 + rng.randi_range(0, 1))
		var id = households.size()
		var hh = {"id": id, "members": [], "coins": 6 if economy != "shared" else 0, "food": 0, "bond": 72, "home": -1 if founding else id}
		for slot in range(size):
			var age = rng.randi_range(34, 53) if slot < 2 else (rng.randi_range(5, 15) if slot == 2 else rng.randi_range(20, 55))
			# Adult majority, one child per household; determinism independent of UI.
			if slot == 3 and id % 5 == 4:
				age = rng.randi_range(65, 76)
			var job = "child" if age < 18 else ("elder" if age >= 65 else "farmer")
			var v = {"id": n, "name": NAMES[rng.randi_range(0, NAMES.size()-1)] + (" " + str(n+1) if population > 20 else ""), "age": age, "household": id, "job": job, "hunger": 15, "energy": 85, "health": 100, "happiness": 72, "state": "Resting", "parent_ids": [], "partner_id": -1, "alive": true, "home_x": 10 if founding else 1 + (id % 4) * 2, "home_y": 10 if founding else 1 + (id / 4) * 2}
			if slot == 1:
				v.partner_id = n-1
				villagers[n-1].partner_id = n
			elif slot == 2:
				v.parent_ids = [n-2, n-1]
			villagers.append(v)
			hh.members.append(n)
			n += 1
		households.append(hh)
		remaining -= size
		if not founding: buildings.append({"id": buildings.size(), "type": "house", "name": "Household %d" % (id+1), "x": 1 + (id % 4) * 2, "y": 1 + (id / 4) * 2, "capacity": size})
	if founding:
		buildings.append({"id":0,"type":"camp","name":"Founding camp","x":10,"y":10,"capacity":population,"level":1,"site_id":"camp"})
	else:
		buildings.append({"id": buildings.size(), "type": "farm", "name": "Fields", "x": 11, "y": 3, "capacity": population})
		buildings.append({"id": buildings.size(), "type": "lumber", "name": "Woodlot", "x": 11, "y": 7, "capacity": population})
		buildings.append({"id": buildings.size(), "type": "workshop", "name": "Workshop", "x": 9, "y": 5, "capacity": population})
		buildings.append({"id": buildings.size(), "type": "market", "name": "Market", "x": 7, "y": 5, "capacity": population})
	for building in buildings:
		building["level"] = 1
		if not building.has("site_id"): building.site_id = "house_%d" % building.id if building.type=="house" else building.type
	_assign_jobs()
	_update_states()
	_add_event("Village founded", "A new settlement of %d villagers begins." % population)

func _update_calendar() -> void:
	season_day = (day - 1) % SEASON_LENGTH + 1
	season = SEASONS[((day - 1) / SEASON_LENGTH) as int % SEASONS.size()]

func _assign_jobs() -> void:
	var adults: Array[int] = []
	for v in villagers:
		if not v.alive:
			v.job = "elder"
		elif v.age < 18: v.job = "child"
		elif v.age >= 65: v.job = "elder"
		else: adults.append(v.id)
	var count = adults.size()
	var farmers = 0.65
	var loggers = 0.20
	match policies.priority:
		"food": farmers = 0.83; loggers = 0.10
		"wood": farmers = 0.48; loggers = 0.38
		"trade": farmers = 0.50; loggers = 0.15
	var farming = maxi(1, roundi(count * farmers))
	var logging = maxi(1, roundi(count * loggers)) if count > 3 else 0
	for i in range(count):
		var job = "farmer" if i < farming else ("woodcutter" if i < farming + logging else ("artisan" if (i - farming - logging) % 2 == 0 else "merchant"))
		if founding:
			if _has_building("mill") and i==farming-1 and farming>=3: job="miller"
			match job:
				"farmer":
					if not _has_building("farm"): job="forager"
				"woodcutter":
					if not _has_building("lumber"): job="gatherer"
				"artisan":
					if not _has_building("workshop"): job="forager"
				"merchant":
					if not _has_building("market"): job="gatherer"
		villagers[adults[i]].job = job

func _update_states() -> void:
	for v in villagers:
		if not v.alive: v.state = "Deceased"
		elif v.health < 25: v.state = "Recovering"
		elif hour < 7.0 or hour >= 20.0: v.state = "Sleeping"
		elif hour >= 12.0 and hour < 13.0: v.state = "Eating"
		elif hour < 8.0 or hour >= 17.0: v.state = "At home"
		else:
			match v.job:
				"farmer": v.state = "Farming" if season != "Winter" else "Tending stores"
				"woodcutter": v.state = "Gathering wood"
				"artisan": v.state = "Crafting"
				"merchant": v.state = "Trading"
				"miller": v.state = "Milling grain"
				"forager": v.state = "Foraging"
				"gatherer": v.state = "Gathering sticks"
				"child": v.state = "Playing"
				_: v.state = "At home"

func set_policy(key: String, value: Variant) -> bool:
	match key:
		"ration":
			if typeof(value) != TYPE_STRING or not value in RATIONS: return false
		"tax":
			if typeof(value) != TYPE_INT or value < 0 or value > 30: return false
		"priority":
			if typeof(value) != TYPE_STRING or not value in PRIORITIES: return false
		"budget":
			if typeof(value)!=TYPE_STRING or not value in BUDGETS: return false
		_: return false
	policies[key] = value
	return true

# Older saves retain their original policy dictionary and unrestricted wages.
# A reserve only limits automatic municipal payouts, never a confirmed player purchase.
func budget_policy() -> String:
	return String(policies.get("budget","household"))

func treasury_reserve() -> int:
	if not founding or economy=="shared" or budget_policy()=="household":return 0
	var living_count=0
	for v in villagers:
		if v.alive:living_count+=1
	return living_count*(2 if budget_policy()=="invest" else 1)

func tick(hours: float = 1.0) -> Array[Dictionary]:
	var reports: Array[Dictionary] = []
	if not is_finite(hours) or hours < 0 or hours > 168: return reports
	hour += hours
	while hour >= 24.0:
		hour -= 24.0
		reports.append(step_day())
	_update_states()
	return reports

func step_day() -> Dictionary:
	var before = resources.duplicate()
	var weather_scale: float = [1.0, 1.1, 1.25, 0.28][SEASONS.find(season)]
	var difficulty_scale: float = [1.18, 1.0, 0.86][DIFFICULTIES.find(difficulty)]
	var farm_level = _building_level("farm")
	var food_pooled = 0
	var forage_produced = 0
	var grain_produced=0
	var millers=0
	var private_food = 0
	var wood_produced = 0
	var craft_count = 0
	var trade_income = 0
	var merchant_count = 0
	var meal_income = 0
	var wage_total = 0
	var wage_withheld = 0
	var reserve_withheld = 0
	var reserve = treasury_reserve()
	var unpaid: Dictionary = {}
	var taxes = 0
	var fed = 0
	var meal_units = 0
	var hungry = 0
	var alive_count = 0
	var ration = String(policies.ration)
	var living: Array[Dictionary] = []
	_assign_jobs()
	for v in villagers:
		if not v.alive: continue
		living.append(v)
		alive_count += 1
		var productivity = clampf((float(v.health) / 100.0) * (0.70 + float(v.energy) / 300.0), 0.2, 1.0)
		var hh = households[v.household]
		match v.job:
			"farmer":
				var harvest = maxi(0, roundi((4.2 + 1.6 * maxf(0,farm_level-1)) * weather_scale * difficulty_scale * productivity))
				if founding:
					# Half the harvest is grain, directly edible food remains separate.
					var raw = harvest/2
					grain_produced+=raw
					harvest-=raw
				var keep = 0 if economy == "shared" else (harvest if economy == "private" else harvest / 4)
				hh.food = mini(MAX_RESOURCE, int(hh.food) + keep)
				private_food += keep
				food_pooled += harvest - keep
			"forager":
				var gathered = 1 if season != "Winter" else 0
				food_pooled += gathered
				forage_produced += gathered
			"gatherer": wood_produced += 1
			"woodcutter": wood_produced += maxi(1, roundi(4.0 * difficulty_scale * productivity))
			"artisan": craft_count += 1
			"miller": millers+=1
			"merchant": merchant_count += 1
	# Rotate payout order under a reserve so one family is not always last.
	# Existing household-first and nonfounding worlds retain original order and behavior.
	if economy!="shared":
		for index in range(living.size()):
			var v=living[(index+day)%living.size()] if reserve>0 else living[index]
			if v.job not in ["farmer","woodcutter","artisan","merchant","miller"]:continue
			var hh=households[v.household]
			var wage=2
			if int(resources.coins)<wage+reserve:
				# Withholding is foregone payroll, not accumulating a fake debt.
				unpaid[v.id]=true
				wage_withheld+=wage
				if reserve>0 and int(resources.coins)>=wage:reserve_withheld+=wage
				continue
			# Taxes are computed only for the wages actually authorized.
			hh["tax_carry"]=int(hh.get("tax_carry",0))+wage*int(policies.tax)
			var tax=int(hh.tax_carry)/100
			hh.tax_carry=int(hh.tax_carry)%100
			resources.coins-=wage-tax
			hh.coins+=wage-tax
			taxes+=tax
			wage_total+=wage-tax
	# Public/private harvest enters real storages; excess household food is sold back to the common store.
	var road_connected=_farm_road_connected()
	# A linked local road protects grain deliveries; unfinished segments confer no bonus.
	var grain_transport_loss=grain_produced/6 if founding and not road_connected else 0
	resources.grain=mini(MAX_RESOURCE,int(resources.grain)+grain_produced-grain_transport_loss)
	# Camp hand-processes a small amount; a mill improves throughput.
	var milled=mini(int(resources.grain), 4*millers+ (maxi(1,alive_count/4) if founding else 0))
	resources.grain-=milled
	food_pooled+=milled
	resources.food = mini(MAX_RESOURCE, int(resources.food) + food_pooled)
	resources.wood = mini(MAX_RESOURCE, int(resources.wood) + wood_produced)
	var crafted = mini(craft_count * (1+int(upgrade_levels.workshop)), int(resources.wood) / 2)
	resources.wood -= crafted * 2
	resources.tools = mini(MAX_RESOURCE, int(resources.tools) + crafted)
	# Market merchants export actual surplus tools, retaining a local reserve.
	var export_price = 4+int(upgrade_levels.market)
	var exported = mini(merchant_count, maxi(0, int(resources.tools) - ceili(float(alive_count) / 2.0)))
	exported = mini(exported, (MAX_RESOURCE - int(resources.coins)) / export_price)
	resources.tools -= exported
	trade_income = exported * export_price
	resources.coins += trade_income
	for hh in households:
		var excess = maxi(0, int(hh.food) - hh.members.size() * 3)
		var sold = mini(excess, maxi(0,int(resources.coins)-reserve))
		hh.food -= sold
		hh.coins += sold
		resources.food = mini(MAX_RESOURCE, int(resources.food) + sold)
		resources.coins -= sold
	var heat_need = ceili(float(alive_count) / 3.0) if season == "Winter" else ceili(float(alive_count) / 10.0)
	if warmth_days>0:
		heat_need = maxi(0,heat_need - ceili(float(alive_count)/6.0))
		warmth_days -= 1
	var heat_used = mini(heat_need, int(resources.wood))
	resources.wood -= heat_used
	var cold = heat_used < heat_need
	var clean_water = _has_building("well")
	# Equal rotating order avoids always starving the same last household.
	for idx in range(living.size()):
		var v = living[(idx + day) % living.size()]
		var hh = households[v.household]
		var need = 2 if ration == "generous" else 1
		# Frugal uses no new resource on alternating days, but hunger/health incur genuine cost.
		if ration == "frugal" and (day + int(v.id)) % 2 == 0: need = 0
		var meal = mini(need, int(hh.food))
		hh.food -= meal
		var available = mini(need - meal, int(resources.food))
		resources.food -= available
		meal += available
		meal_units += meal
		# In a household economy the communal market sells meals at a subsidized
		# unit price; nobody is denied emergency food when they lack coin.
		if economy != "shared":
			var payment = mini(available, int(hh.coins))
			payment = mini(payment, MAX_RESOURCE - int(resources.coins))
			hh.coins -= payment
			resources.coins += payment
			meal_income += payment
		if meal > 0:
			v.hunger = maxi(0, int(v.hunger) - 30 * meal)
			fed += 1
		else:
			v.hunger = mini(100, int(v.hunger) + 28)
			hungry += 1
		var housed = int(hh.home)>=0
		var comfort = int(buildings[hh.home].get("level",1)) if housed else 0
		var strain = (cold and comfort<2) or int(v.hunger) >= 65
		if founding and not housed and season=="Winter": strain=true
		v.energy = clampi(int(v.energy) - (12 if strain else -4), 0, 100)
		v.health = clampi(int(v.health) + (-8 if strain else (3 if clean_water else 2)), 0, 100)
		var civic_cost = (2 if budget_policy()=="balanced" else 3) if reserve>0 and unpaid.has(v.id) else 0
		v.happiness = clampi(int(v.happiness) + (-5 if strain else ((2+maxi(0,comfort-1)) if meal > 0 else -1)) - (1 if int(policies.tax) >= 25 else 0)-civic_cost, 0, 100)
		if v.health == 0:
			v.alive = false
			_add_event("Villager lost", "%s died from unmet needs." % v.name)
	for hh in households:
		var total = 0
		var count = 0
		for id in hh.members:
			if villagers[id].alive:
				total += int(villagers[id].happiness)
				count += 1
		hh.bond = clampi(roundi(float(total) / maxi(1,count)), 0, 100)
	# Excess granary stock spoils; construction/upgrade raises protected capacity.
	var food_spoiled = 0
	var reserve_days = 8 + (4 if _has_building("granary") else 0) + 4*int(upgrade_levels.granary)
	# Keep baseline first winter viable but make holding excessive food less automatic.
	var overflow = maxi(0,int(resources.food)-alive_count*reserve_days)
	var public_spoil = ceili(float(overflow)/5.0)
	resources.food -= public_spoil
	food_spoiled += public_spoil
	for hh in households:
		var private_overflow = maxi(0,int(hh.food)-hh.members.size()*5)
		var spoil = ceili(float(private_overflow)/5.0)
		hh.food -= spoil
		food_spoiled += spoil
	var births=0
	var processed_day = day
	var processed_season = season
	day += 1
	if (day-1) % (SEASON_LENGTH*4) == 0:
		for v in villagers:
			if v.alive: v.age += 1
		if day==49:
			var survivors=0
			for v in villagers:
				if v.alive: survivors+=1
			completed_winter=survivors>=ceili(villagers.size()*0.8)
		_add_event("New year", "Villagers are one year older; children may join the workforce.")
	_update_calendar()
	if season != processed_season:
		if founding and _maybe_birth(): births=1
		_add_event(season + " begins", "Food: %d · Wood: %d" % [resources.food, resources.wood])
		if season == "Winter" and resources.food < alive_count * SEASON_LENGTH:
			_add_event("Winter warning", "Food reserve is low. Consider buying supplies or adjusting rations.")
	_refresh_dilemma()
	_assign_jobs()
	_update_states()
	last_report = {"day": processed_day, "season": processed_season, "population": alive_count, "fed": fed, "hungry": hungry, "meals": meal_units, "food_produced": food_pooled + private_food, "forage_produced":forage_produced, "grain_produced":grain_produced,"grain_milled":milled,"grain_transport_loss":grain_transport_loss,"farm_road_connected":road_connected, "food_spoiled":food_spoiled,"births":births,"birth_food":births*6, "wood_produced": wood_produced, "tools_produced": crafted, "tax": taxes, "wages": wage_total,"treasury_reserve":reserve,"wages_withheld":wage_withheld,"reserve_withheld":reserve_withheld,"unpaid_workers":unpaid.size(), "trade_income": trade_income, "exported_tools": exported, "meal_income": meal_income, "heat_used": heat_used, "cold": cold, "change": {}}
	for key in GOODS: last_report.change[key] = int(resources[key]) - int(before[key])
	return last_report.duplicate(true)

func trade(resource: String, quantity: int) -> bool:
	if resource not in ["food", "wood", "tools", "grain"] or quantity == 0 or absi(quantity) > 100000: return false
	var prices = {"food": 2, "wood": 3, "tools": 5, "grain":2}
	var price = int(prices[resource]) if quantity > 0 else int(prices[resource]) - 1
	if quantity > 0:
		if int(resources.coins) < quantity * price or int(resources[resource]) + quantity > MAX_RESOURCE: return false
	else:
		if int(resources[resource]) < -quantity or int(resources.coins)-quantity*price > MAX_RESOURCE: return false
	resources[resource] += quantity
	resources.coins -= quantity * price
	_add_event("Market trade", "%s %d %s." % ["Bought" if quantity > 0 else "Sold", absi(quantity), resource])
	return true

func _add_event(title: String, detail: String) -> void:
	events.append({"day": day, "title": title, "detail": detail})
	if events.size() > 40: events.pop_front()

func snapshot() -> Dictionary:
	return {"version": SAVE_VERSION, "founding":founding, "progression":{"claimed_goals":claimed_goals.duplicate(),"upgrade_levels":upgrade_levels.duplicate(),"dilemma_id":pending_dilemma.get("id",""),"dilemma_day":pending_dilemma.get("day",0),"warmth_days":warmth_days,"completed_winter":completed_winter}, "seed": seed, "economy": economy, "difficulty": difficulty, "day": day, "hour": hour, "villagers": villagers.duplicate(true), "households": households.duplicate(true), "buildings": buildings.duplicate(true), "resources": resources.duplicate(true), "policies": policies.duplicate(true), "events": events.duplicate(true), "last_report": last_report.duplicate(true)}

func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) and is_finite(float(value)) and float(value) == floor(float(value)) and value >= minimum and value <= maximum

func restore(data: Dictionary) -> bool:
	# Strictly validate shape and bounds before mutating live state; JSON numeric roundtrip permitted.
	if not _integer(data.get("version"), 1, SAVE_VERSION) or not _integer(data.get("seed"), -2147483648, 2147483647) or not _integer(data.get("day"), 1, 1000000): return false
	if typeof(data.get("hour")) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(data.hour)) or data.hour < 0 or data.hour >= 24: return false
	if data.get("economy") not in ECONOMIES or data.get("difficulty") not in DIFFICULTIES: return false
	for key in ["villagers","households","buildings","events"]:
		if typeof(data.get(key)) != TYPE_ARRAY: return false
	for key in ["resources","policies","last_report"]:
		if typeof(data.get(key)) != TYPE_DICTIONARY: return false
	if data.villagers.size() < 12 or data.villagers.size() > MAX_POPULATION or data.households.is_empty() or data.households.size() > MAX_POPULATION or data.buildings.is_empty() or data.buildings.size() > data.households.size()+11 or data.events.size() > 40: return false
	for key in GOODS:
		if not _integer(data.resources.get(key,0 if key=="grain" and int(data.version)==1 else null),0,MAX_RESOURCE): return false
	if data.policies.get("ration") not in RATIONS or data.policies.get("priority") not in PRIORITIES or not _integer(data.policies.get("tax"),0,30): return false
	if data.policies.has("budget") and (typeof(data.policies.budget)!=TYPE_STRING or data.policies.budget not in BUDGETS):return false
	var seen = {}
	for i in range(data.households.size()):
		var hh = data.households[i]
		if typeof(hh) != TYPE_DICTIONARY or not _integer(hh.get("id"),i,i) or typeof(hh.get("members")) != TYPE_ARRAY or hh.members.is_empty(): return false
		if not _integer(hh.get("home"),-1,data.buildings.size()-1): return false
		if not _integer(hh.get("food"),0,MAX_RESOURCE) or not _integer(hh.get("coins"),0,MAX_RESOURCE) or not _integer(hh.get("bond"),0,100) or not _integer(hh.get("tax_carry",0),0,99): return false
		for id in hh.members:
			if not _integer(id,0,data.villagers.size()-1) or seen.has(int(id)): return false
			seen[int(id)] = i
	if seen.size() != data.villagers.size(): return false
	for i in range(data.villagers.size()):
		var v = data.villagers[i]
		if typeof(v) != TYPE_DICTIONARY or not _integer(v.get("id"),i,i) or not _integer(v.get("household"),seen[i],seen[i]) or not _integer(v.get("age"),0,30000): return false
		if typeof(v.get("name")) != TYPE_STRING or v.name.length() > 100 or v.get("job") not in JOBS or typeof(v.get("alive")) != TYPE_BOOL: return false
		if not _integer(v.get("partner_id"),-1,data.villagers.size()-1) or typeof(v.get("parent_ids")) != TYPE_ARRAY or v.parent_ids.size() not in [0,2]: return false
		if v.partner_id == i or v.partner_id >= 0 and seen[int(v.partner_id)] != seen[i]: return false
		for parent in v.parent_ids:
			if not _integer(parent,0,data.villagers.size()-1) or parent == i or seen[int(parent)] != seen[i]: return false
		for key in ["home_x","home_y"]:
			if not _integer(v.get(key),0,MAX_POPULATION): return false
		for key in ["hunger","energy","health","happiness"]:
			if not _integer(v.get(key),0,100): return false
	for i in range(data.villagers.size()):
		var v = data.villagers[i]
		if v.partner_id >= 0 and data.villagers[int(v.partner_id)].partner_id != i: return false
		for parent in v.parent_ids:
			if data.villagers[int(parent)].alive and int(data.villagers[int(parent)].age) < int(v.age)+18: return false
		if v.parent_ids.size()==2 and v.parent_ids[0]==v.parent_ids[1]: return false
	for i in range(data.buildings.size()):
		var building = data.buildings[i]
		if typeof(building) != TYPE_DICTIONARY or not _integer(building.get("id"),i,i) or typeof(building.get("type")) != TYPE_STRING or typeof(building.get("name")) != TYPE_STRING or not _integer(building.get("capacity"),1,MAX_POPULATION): return false
		for key in ["x","y"]:
			if not _integer(building.get(key),0,MAX_POPULATION): return false
	for e in data.events:
		if typeof(e) != TYPE_DICTIONARY or not _integer(e.get("day"),1,int(data.day)) or typeof(e.get("title")) != TYPE_STRING or typeof(e.get("detail")) != TYPE_STRING: return false
	# Last report must contain bounded daily counters, never an arbitrary nested payload.
	if not data.last_report.is_empty():
		for key in ["day","population","fed","hungry","meals","food_produced","wood_produced","tools_produced","tax","wages","trade_income","exported_tools","meal_income","heat_used"]:
			if not _integer(data.last_report.get(key),0,MAX_RESOURCE): return false
		if data.last_report.has("farm_road_connected") and typeof(data.last_report.farm_road_connected)!=TYPE_BOOL:return false
		if typeof(data.last_report.get("cold"))!=TYPE_BOOL or data.last_report.get("season") not in SEASONS or typeof(data.last_report.get("change"))!=TYPE_DICTIONARY: return false
		for key in GOODS:
			if not _integer(data.last_report.change.get(key,0 if key=="grain" else null),-MAX_RESOURCE,MAX_RESOURCE): return false
		for key in ["food_spoiled","forage_produced","grain_produced","grain_milled","grain_transport_loss","births","birth_food","treasury_reserve","wages_withheld","reserve_withheld","unpaid_workers"]:
			if not _integer(data.last_report.get(key,0),0,MAX_RESOURCE): return false
	if int(data.version)==2 and typeof(data.get("founding"))!=TYPE_BOOL: return false
	var new_founding = data.get("founding",false) == true
	# The playable prototype supports at most 24 residents (including newborns).
	# Larger data-only benchmark worlds are deliberately not valid renderer save inputs.
	if data.villagers.size()>24 or data.households.size()>10: return false
	if not new_founding and not _valid_legacy_layout(data): return false
	var progress = data.get("progression",{}) if int(data.version)==2 else {}
	if typeof(progress)!=TYPE_DICTIONARY: return false
	var new_claims = progress.get("claimed_goals",[])
	var new_levels = progress.get("upgrade_levels",{"granary":0,"workshop":0,"market":0})
	if typeof(new_claims)!=TYPE_ARRAY or new_claims.size()>3 or typeof(new_levels)!=TYPE_DICTIONARY or new_levels.size()!=3: return false
	var claim_seen={}
	for id in new_claims:
		if id not in ["reserve","improve","winter"] or claim_seen.has(id): return false
		claim_seen[id]=true
	for id in ["granary","workshop","market"]:
		if not _integer(new_levels.get(id),0,1): return false
	var dilemm_id=progress.get("dilemma_id","")
	var dilemm_day=progress.get("dilemma_day",0)
	if dilemm_id not in ["","caravan","festival","harvest","winter_aid"] or not _integer(dilemm_day,0,int(data.day)): return false
	if dilemm_id!="":
		if dilemm_day<1 or int(data.day)-int(dilemm_day)>=3 or (int(dilemm_day)-1)%SEASON_LENGTH!=4: return false
		if dilemm_id!=["caravan","festival","harvest","winter_aid"][((int(dilemm_day)-1)/SEASON_LENGTH)%4]: return false
	elif dilemm_day!=0:return false
	if not _integer(progress.get("warmth_days",0),0,6) or typeof(progress.get("completed_winter",false))!=TYPE_BOOL: return false
	if int(data.day)<49 and (progress.get("completed_winter",false) or "winter" in new_claims):return false
	if "winter" in new_claims and not progress.get("completed_winter",false):return false
	var seen_homes={}
	for hh in data.households:
		if hh.home<0:
			if not new_founding: return false
		else:
			var house=data.buildings[int(hh.home)]
			if house.type!="house" or seen_homes.has(int(hh.home)) or hh.members.size()>int(house.capacity): return false
			seen_homes[int(hh.home)]=true
			if new_founding and house.get("site_id","")!="house_%d"%int(hh.id):return false
			for member in hh.members:
				var v=data.villagers[int(member)]
				if v.home_x!=house.x or v.home_y!=house.y:return false
	var occupied={}
	var occupied_sites={}
	for building in data.buildings:
		if not _integer(building.get("level",1),1,2): return false
		if int(building.get("level",1))>1 and building.type not in ["house","farm"]:return false
		if building.type=="house" and not seen_homes.has(int(building.id)):return false
		if new_founding:
			if building.type not in ["camp","house","farm","lumber","workshop","market","mill","well","granary","road","discovery"]: return false
			if not _integer(building.get("x"),0,23) or not _integer(building.get("y"),0,19) or typeof(building.get("site_id"))!=TYPE_STRING: return false
			var cell=Vector2i(int(building.x),int(building.y))
			if occupied.has(cell) or occupied_sites.has(building.site_id): return false
			occupied[cell]=true
			occupied_sites[building.site_id]=true
			if not _valid_site_record(building,data.households.size()):return false
	if new_founding and not occupied_sites.has("camp"):return false
	founding=new_founding
	claimed_goals.assign(new_claims)
	upgrade_levels={"granary":int(new_levels.granary),"workshop":int(new_levels.workshop),"market":int(new_levels.market)}
	warmth_days=int(progress.get("warmth_days",0))
	completed_winter=bool(progress.get("completed_winter",false))
	pending_dilemma=_make_dilemma(dilemm_id,int(dilemm_day)) if dilemm_id!="" else {}
	seed = int(data.seed)
	economy = data.economy
	difficulty = data.difficulty
	day = int(data.day)
	hour = float(data.hour)
	villagers.assign(data.villagers.duplicate(true))
	households.assign(data.households.duplicate(true))
	buildings.assign(data.buildings.duplicate(true))
	events.assign(data.events.duplicate(true))
	resources = data.resources.duplicate(true)
	policies = data.policies.duplicate(true)
	last_report = data.last_report.duplicate(true)
	# Normalize JSON floats for array indexing and integer arithmetic.
	for key in GOODS: resources[key] = int(resources.get(key,0))
	policies.tax = int(policies.tax)
	for v in villagers:
		for key in ["id","age","household","hunger","energy","health","happiness","home_x","home_y","partner_id"]: v[key] = int(v[key])
		for i in range(v.parent_ids.size()): v.parent_ids[i] = int(v.parent_ids[i])
	for hh in households:
		for key in ["id","food","coins","bond","home"]: hh[key] = int(hh[key])
		if hh.has("tax_carry"): hh.tax_carry = int(hh.tax_carry)
		for i in range(hh.members.size()): hh.members[i] = int(hh.members[i])
	for building in buildings:
		for key in ["id","x","y","capacity"]: building[key] = int(building[key])
		building["level"]=int(building.get("level",1))
		if not building.has("site_id"): building.site_id="house_%d" % building.id if building.type=="house" else building.type
	for e in events: e.day = int(e.day)
	# Report contains only integral counters; normalize recursively after JSON.
	last_report = _integral_report(last_report)
	_update_calendar()
	_update_states()
	return true

func _integral_report(value: Variant) -> Variant:
	if typeof(value) == TYPE_DICTIONARY:
		for key in value: value[key] = _integral_report(value[key])
	elif typeof(value) == TYPE_FLOAT and is_finite(float(value)) and floor(value)==value:
		return int(value)
	return value

const grid_width = 24
const grid_height = 20

func _has_building(kind: String) -> bool:
	return _building_level(kind)>0

func _building_level(kind: String) -> int:
	for building in buildings:
		if building.type==kind: return int(building.get("level",1))
	return 0

func _can_pay(cost: Dictionary) -> bool:
	for good in cost:
		if int(resources.get(good,0))<int(cost[good]): return false
	return true

func _pay(cost: Dictionary) -> void:
	for good in cost: resources[good]-=int(cost[good])

func _grant(reward: Dictionary) -> void:
	for good in reward: resources[good]=mini(MAX_RESOURCE,int(resources.get(good,0))+int(reward[good]))

func _sites() -> Array[Dictionary]:
	var rows: Array[Dictionary]=[]
	if founding:
		# Preplanned plots, not unrestricted city placement; all distinct within the 24x20 map.
		for i in range(mini(households.size(),10)):
			rows.append({"id":"house_%d"%i,"type":"house","title":"Home %d"%(i+1),"detail":"Shelter one household.","x":4+(i%5)*4,"y":4+(i/5)*3,"cost":{"wood":10,"coins":5},"household":i})
		rows.append({"id":"farm","type":"farm","title":"Fields","detail":"Farmers grow food and grain.","x":17,"y":9,"cost":{"wood":18,"coins":6,"tools":2}})
		rows.append({"id":"lumber","type":"lumber","title":"Woodlot","detail":"Woodcutters produce more timber.","x":21,"y":14,"cost":{"wood":8,"coins":4}})
		rows.append({"id":"workshop","type":"workshop","title":"Workshop","detail":"Artisans turn 2 wood into 1 tool.","x":7,"y":15,"cost":{"wood":12,"coins":6,"tools":1}})
		rows.append({"id":"market","type":"market","title":"Market","detail":"Merchants export surplus tools.","x":12,"y":15,"cost":{"wood":8,"coins":5}})
		rows.append({"id":"mill","type":"mill","title":"Mill","detail":"Millers turn grain into usable food.","x":19,"y":15,"cost":{"wood":12,"coins":5,"tools":1}})
	if founding:
		rows.append({"id":"road_west","type":"road","title":"Camp road","detail":"Western link of the farm route; both road plots protect grain deliveries.","x":12,"y":10,"cost":{"wood":5,"tools":1}})
		rows.append({"id":"road_east","type":"road","title":"Farm road","detail":"Eastern link of the farm route; both road plots protect grain deliveries.","x":15,"y":10,"cost":{"wood":5,"tools":1}})
		rows.append({"id":"scout_cache","type":"scout","title":"Survey woodland","detail":"Send out a supplied scouting party to reveal a one-time woodland cache.","x":21,"y":5,"cost":{"food":4,"coins":2}})
	if founding: rows.append({"id":"well","type":"well","title":"Village well","detail":"Clean water improves daily health recovery when food and warmth are sufficient.","x":8,"y":10,"cost":{"wood":10,"coins":6,"tools":1}})
	rows.append({"id":"granary","type":"granary","title":"Granary","detail":"Protect four extra days of food from spoilage.","x":16,"y":15,"cost":{"wood":16,"coins":8}})
	return rows

func build_options() -> Array[Dictionary]:
	var rows=_sites()
	for row in rows:
		row["built"]=false
		row["building_id"]=-1
		for building in buildings:
			if building.get("site_id","")==row.id:
				row.built=true
				row.building_id=building.id
				break
		row["available"]=not row.built and _can_pay(row.cost)
	return rows

func build_site(site_id: String) -> bool:
	for row in build_options():
		if row.id!=site_id: continue
		if not row.available: return false
		for building in buildings:
			if building.x==row.x and building.y==row.y: return false
		_pay(row.cost)
		var id=buildings.size()
		var capacity=villagers.size()
		if row.type=="scout":
			# One named map site, deterministic cache contents; cannot repeatedly farm it.
			buildings.append({"id":id,"type":"discovery","name":"Surveyed woodland cache","x":row.x,"y":row.y,"capacity":1,"level":1,"site_id":site_id})
			var found=6+posmod(seed,4)
			_grant({"wood":found,"tools":2})
			_add_event("Woodland explored","Scouts found %d wood and 2 tools."%found)
			return true
		if row.type=="house": capacity=households[row.household].members.size()
		buildings.append({"id":id,"type":row.type,"name":row.title,"x":row.x,"y":row.y,"capacity":capacity,"level":1,"site_id":site_id})
		if row.type=="house":
			var hh=households[row.household]
			hh.home=id
			for member in hh.members:
				villagers[member].home_x=row.x
				villagers[member].home_y=row.y
		_assign_jobs()
		_update_states()
		_add_event("Construction completed",row.title+" is ready for use.")
		return true
	return false

func place_building(kind: String,x: int,y: int) -> bool:
	for row in build_options():
		if (row.type==kind or row.id==kind) and row.x==x and row.y==y:
			return build_site(row.id)
	return false

func building_upgrade(id: int) -> Dictionary:
	if id<0 or id>=buildings.size(): return {}
	var building=buildings[id]
	var cost: Dictionary
	var detail: String
	match building.type:
		"house": cost={"wood":8,"coins":5,"tools":1}; detail="Extra room for two people, more comfort and better protection from cold."
		"farm": cost={"wood":12,"tools":2,"coins":8}; detail="Farmers harvest more food and grain."
		_: return {}
	var level=int(building.get("level",1))
	return {"id":"building_%d"%id,"title":"Improve "+String(building.name),"detail":detail,"type":building.type,"building_id":id,"level":level,"max_level":2,"cost":cost,"available":level<2 and _can_pay(cost)}

func upgrade_building(id: int) -> bool:
	var row=building_upgrade(id)
	if row.is_empty() or not row.available: return false
	_pay(row.cost)
	buildings[id].level=2
	if buildings[id].type=="house": buildings[id].capacity+=2
	_add_event("Improvement completed",row.title)
	return true

func upgrades() -> Array[Dictionary]:
	var rows: Array[Dictionary]=[]
	var descriptions={
		"granary":["Reinforced granary","Protect four extra days of food from spoilage.",{"wood":12,"coins":8,"tools":1}],
		"workshop":["Toolsmith's bench","Craft an extra tool per artisan, using 2 wood for each tool.",{"wood":10,"coins":8,"tools":2}],
		"market":["Market stall","Export tools for one extra coin each.",{"wood":8,"coins":10,"tools":1}]
	}
	for id in ["granary","workshop","market"]:
		var desc=descriptions[id]
		var level=int(upgrade_levels[id])
		rows.append({"id":id,"title":desc[0],"detail":desc[1],"type":id,"level":level,"max_level":1,"cost":desc[2],"available":level==0 and _can_pay(desc[2]) and (_has_building(id) or not founding and id=="granary")})
	for building in buildings:
		var row=building_upgrade(building.id)
		if not row.is_empty(): rows.append(row)
	return rows

func buy_upgrade(id: String) -> bool:
	if id.begins_with("building_"):
		var suffix=id.trim_prefix("building_")
		if not suffix.is_valid_int(): return false
		return upgrade_building(int(suffix))
	for row in upgrades():
		if row.id==id and row.available:
			_pay(row.cost)
			upgrade_levels[id]=1
			_add_event("Improvement completed",row.title)
			return true
	return false

func goals() -> Array[Dictionary]:
	var upgrades_done=0
	for level in upgrade_levels.values(): upgrades_done+=int(level)
	for building in buildings: upgrades_done+=maxi(0,int(building.get("level",1))-1)
	var rows: Array[Dictionary]=[
		{"id":"reserve","title":"Stock the larder","detail":"Store 8 days of public food.","current":int(resources.food),"target":villagers.size()*8,"reward":{"wood":8,"coins":10}},
		{"id":"improve","title":"Build a stronger village","detail":"Complete one settlement improvement.","current":upgrades_done,"target":1,"reward":{"tools":2,"coins":8}},
		{"id":"winter","title":"Survive the first winter","detail":"Keep at least 80% of villagers alive through the first Winter.","current":48 if completed_winter else mini(47,day-1),"target":48,"reward":{"food":16,"wood":12,"coins":12}}
	]
	for row in rows:
		row["claimed"]=row.id in claimed_goals
		row["complete"]=row.claimed or row.current>=row.target
	return rows

func claim_goal(id: String) -> bool:
	for row in goals():
		if row.id==id and row.complete and not row.claimed:
			claimed_goals.append(id)
			_grant(row.reward)
			_add_event("Milestone achieved",row.title)
			return true
	return false

func _make_dilemma(id: String, start: int) -> Dictionary:
	var title=""
	var detail=""
	var choices: Array[Dictionary]=[]
	match id:
		"caravan":
			title="A travelling caravan"
			detail="Traders offer one of two short-term bargains."
			choices=[{"id":"accept_a","label":"Sell 4 tools","detail":"Gain 20 coins.","cost":{"tools":4},"reward":{"coins":20}},{"id":"accept_b","label":"Buy provisions","detail":"Receive 12 food for 8 coins.","cost":{"coins":8},"reward":{"food":12}}]
		"festival":
			title="Summer gathering"
			detail="The families ask how to mark the warm season."
			choices=[{"id":"accept_a","label":"Shared feast","detail":"Spend 10 food; every living resident gains 8 happiness.","cost":{"food":10},"reward":{},"happiness":8},{"id":"accept_b","label":"Trade fair","detail":"Spend 5 wood on stalls; earn 12 coins.","cost":{"wood":5},"reward":{"coins":12}}]
		"harvest":
			title="Autumn preparations"
			detail="Choose between preserving food and bringing more supplies."
			choices=[{"id":"accept_a","label":"Preserve the harvest","detail":"Spend 6 wood to preserve 14 food.","cost":{"wood":6},"reward":{"food":14}},{"id":"accept_b","label":"Buy winter timber","detail":"Spend 8 coins for 10 wood.","cost":{"coins":8},"reward":{"wood":10}}]
		"winter_aid":
			title="Winter aid"
			detail="Villagers need help keeping warm and hopeful."
			choices=[{"id":"accept_a","label":"Insulate shelters","detail":"Spend 8 wood; reduce fuel need for 6 days.","cost":{"wood":8},"reward":{},"warmth":6},{"id":"accept_b","label":"Share a meal","detail":"Spend 6 food; every living resident gains 6 happiness.","cost":{"food":6},"reward":{},"happiness":6}]
		_: return {}
	choices.append({"id":"decline","label":"Decline","detail":"Keep current resources; no extra benefit.","cost":{},"reward":{}})
	return {"id":id,"title":title,"detail":detail,"day":start,"expires_day":start+3,"choices":choices}

func dilemma() -> Dictionary:
	var result=pending_dilemma.duplicate(true)
	if not result.is_empty():
		for choice in result.choices: choice["available"]=_can_pay(choice.cost)
	return result

func resolve_dilemma(choice_id: String) -> bool:
	if pending_dilemma.is_empty() or day>=int(pending_dilemma.expires_day): return false
	for choice in dilemma().choices:
		if choice.id!=choice_id or not choice.available: continue
		_pay(choice.cost)
		_grant(choice.reward)
		var bonus=int(choice.get("happiness",0))
		if bonus>0:
			for v in villagers:
				if v.alive: v.happiness=mini(100,int(v.happiness)+bonus)
		warmth_days=maxi(warmth_days,int(choice.get("warmth",0)))
		_add_event(pending_dilemma.title,choice.label+": "+choice.detail)
		pending_dilemma.clear()
		return true
	return false

func _refresh_dilemma() -> void:
	if not pending_dilemma.is_empty() and day>=int(pending_dilemma.expires_day):
		_add_event(pending_dilemma.title,"Opportunity passed; no resources were spent.")
		pending_dilemma.clear()
	if season_day==5 and pending_dilemma.is_empty():
		pending_dilemma=_make_dilemma(["caravan","festival","harvest","winter_aid"][SEASONS.find(season)],day)
		_add_event(pending_dilemma.title,pending_dilemma.detail)

func _maybe_birth() -> bool:
	# One reasonably resourced family per seasonal transition. No population explosion.
	if villagers.size()>=24 or int(resources.food)<villagers.size()*6: return false
	for offset in range(households.size()):
		var hh=households[(offset+day+seed%households.size()+households.size())%households.size()]
		if int(hh.home)<0 or hh.members.size()>=int(buildings[hh.home].capacity): continue
		var parents: Array[int]=[]
		for member in hh.members:
			var v=villagers[member]
			if v.alive and int(v.partner_id)>=0 and v.age>=18 and v.age<=45 and v.health>=80 and v.happiness>=75:
				var partner=villagers[v.partner_id]
				if partner.alive and partner.age>=18 and partner.age<=45 and partner.health>=80 and partner.happiness>=75:
					parents=[v.id,partner.id];break
		if parents.size()!=2: continue
		# Six-food newborn care cost, child receives genuine household linkage and future needs.
		resources.food-=6
		var id=villagers.size()
		var name=NAMES[posmod(seed+day+id,NAMES.size())]+" "+str(id+1)
		var first=villagers[parents[0]]
		villagers.append({"id":id,"name":name,"age":0,"household":hh.id,"job":"child","hunger":0,"energy":100,"health":100,"happiness":80,"state":"At home","parent_ids":parents,"partner_id":-1,"alive":true,"home_x":first.home_x,"home_y":first.home_y})
		hh.members.append(id)
		_add_event("A child is born",name+" joins household "+str(hh.id+1)+".")
		return true
	return false

func _farm_road_connected() -> bool:
	if not founding or not _has_building("farm"): return false
	var west=false
	var east=false
	for b in buildings:
		if b.get("site_id","")=="road_west" and b.type=="road" and b.x==12 and b.y==10: west=true
		if b.get("site_id","")=="road_east" and b.type=="road" and b.x==15 and b.y==10: east=true
	return west and east

func _valid_site_record(b: Dictionary, household_count:int) -> bool:
	var id=String(b.site_id)
	if id.begins_with("house_"):
		var suffix=id.trim_prefix("house_")
		if not suffix.is_valid_int():return false
		var i=int(suffix)
		return i>=0 and i<household_count and id=="house_%d"%i and b.type=="house" and b.x==4+(i%5)*4 and b.y==4+(i/5)*3
	var locations={"camp":["camp",10,10],"farm":["farm",17,9],"lumber":["lumber",21,14],"workshop":["workshop",7,15],"market":["market",12,15],"mill":["mill",19,15],"granary":["granary",16,15],"well":["well",8,10],"road_west":["road",12,10],"road_east":["road",15,10],"scout_cache":["discovery",21,5]}
	if not locations.has(id):return false
	var pos=locations[id]
	return b.type==pos[0] and b.x==pos[1] and b.y==pos[2]

func _valid_legacy_layout(data: Dictionary) -> bool:
	# Original 0.1 construction was fixed: household-index homes, four facilities,
	# and (in migrated 0.2) at most one optional granary. Reject arbitrary coordinates
	# or missing/duplicate buildings before a loaded world reaches the renderer.
	var household_count:int=data.households.size()
	if data.buildings.size() not in [household_count+4,household_count+5]:return false
	for i in range(household_count):
		var hh=data.households[i]
		var house=data.buildings[i]
		if hh.home!=i or house.type!="house" or house.x!=1+(i%4)*2 or house.y!=1+(i/4)*2:return false
		if house.get("site_id","house_%d"%i)!="house_%d"%i:return false
	var fixtures=[["farm",11,3],["lumber",11,7],["workshop",9,5],["market",7,5]]
	if data.buildings.size()==household_count+5: fixtures.append(["granary",16,15])
	for i in range(fixtures.size()):
		var expected=fixtures[i]
		var building=data.buildings[household_count+i]
		if building.type!=expected[0] or building.get("site_id",expected[0])!=expected[0] or building.x!=expected[1] or building.y!=expected[2]:return false
	return true
