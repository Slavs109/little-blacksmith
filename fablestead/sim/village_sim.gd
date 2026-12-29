extends RefCounted
## Deterministic daily simulation. All simulation data is JSON-safe, no scene dependency.
const SEASONS = ["Spring", "Summer", "Autumn", "Winter"]
const SEASON_LENGTH = 12
const ECONOMIES = ["mixed", "private", "shared"]
const DIFFICULTIES = ["easy", "normal", "hard"]
const RATIONS = ["frugal", "normal", "generous"]
const PRIORITIES = ["balanced", "food", "wood", "trade"]
const JOBS = ["farmer", "woodcutter", "artisan", "merchant", "homemaker", "child", "elder"]
const GOODS = ["food", "wood", "tools", "coins"]
const NAMES = ["Alden", "Mira", "Rowan", "Elin", "Garrick", "Tessa", "Bram", "Nell", "Ivo", "Sable", "Hugh", "Cora", "Oren", "Faye", "Edric", "Lina", "Finn", "Mae", "Jory", "Wren"]
const MAX_POPULATION = 2000
const MAX_RESOURCE = 100000000
const SAVE_VERSION = 1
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

func initialize(world_seed: int = 7, economy_mode: String = "mixed", difficulty_mode: String = "normal", population: int = 16) -> void:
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
	population = clampi(population, 12, MAX_POPULATION)
	resources = {"food": population * 6, "wood": population * 3, "tools": population, "coins": population * 8}
	policies = {"ration": "normal", "tax": 10, "priority": "balanced"}
	var rng = RandomNumberGenerator.new()
	rng.seed = seed
	var remaining = population
	var n = 0
	while remaining > 0:
		var size = mini(remaining, 3 + rng.randi_range(0, 1))
		var id = households.size()
		var hh = {"id": id, "members": [], "coins": 6 if economy != "shared" else 0, "food": 0, "bond": 72, "home": id}
		for slot in range(size):
			var age = rng.randi_range(34, 53) if slot < 2 else (rng.randi_range(5, 15) if slot == 2 else rng.randi_range(20, 55))
			# Adult majority, one child per household; determinism independent of UI.
			if slot == 3 and id % 5 == 4:
				age = rng.randi_range(65, 76)
			var job = "child" if age < 18 else ("elder" if age >= 65 else "farmer")
			var v = {"id": n, "name": NAMES[rng.randi_range(0, NAMES.size()-1)] + (" " + str(n+1) if population > 20 else ""), "age": age, "household": id, "job": job, "hunger": 15, "energy": 85, "health": 100, "happiness": 72, "state": "Resting", "parent_ids": [], "partner_id": -1, "alive": true, "home_x": 1 + (id % 4) * 2, "home_y": 1 + (id / 4) * 2}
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
		buildings.append({"id": buildings.size(), "type": "house", "name": "Household %d" % (id+1), "x": 1 + (id % 4) * 2, "y": 1 + (id / 4) * 2, "capacity": size})
	buildings.append({"id": buildings.size(), "type": "farm", "name": "Fields", "x": 11, "y": 3, "capacity": population})
	buildings.append({"id": buildings.size(), "type": "lumber", "name": "Woodlot", "x": 11, "y": 7, "capacity": population})
	buildings.append({"id": buildings.size(), "type": "workshop", "name": "Workshop", "x": 9, "y": 5, "capacity": population})
	buildings.append({"id": buildings.size(), "type": "market", "name": "Market", "x": 7, "y": 5, "capacity": population})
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
		villagers[adults[i]].job = "farmer" if i < farming else ("woodcutter" if i < farming + logging else ("artisan" if (i - farming - logging) % 2 == 0 else "merchant"))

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
		_: return false
	policies[key] = value
	return true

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
	var food_pooled = 0
	var private_food = 0
	var wood_produced = 0
	var craft_count = 0
	var trade_income = 0
	var merchant_count = 0
	var meal_income = 0
	var wage_total = 0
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
				var harvest = maxi(0, roundi(5.0 * weather_scale * difficulty_scale * productivity))
				var keep = 0 if economy == "shared" else (harvest if economy == "private" else harvest / 4)
				hh.food = mini(MAX_RESOURCE, int(hh.food) + keep)
				private_food += keep
				food_pooled += harvest - keep
			"woodcutter": wood_produced += maxi(1, roundi(4.0 * difficulty_scale * productivity))
			"artisan": craft_count += 1
			"merchant": merchant_count += 1
		if v.job in ["farmer", "woodcutter", "artisan", "merchant"] and economy != "shared" and resources.coins >= 2:
			var wage = 2
			# Integer tax uses 10-unit increments on every household wage stream, no coin duplication.
			hh["tax_carry"] = int(hh.get("tax_carry", 0)) + wage * int(policies.tax)
			var tax = int(hh.tax_carry) / 100
			hh.tax_carry = int(hh.tax_carry) % 100
			resources.coins -= wage - tax
			hh.coins += wage - tax
			taxes += tax
			wage_total += wage - tax
	# Public/private harvest enters real storages; excess household food is sold back to the common store.
	resources.food = mini(MAX_RESOURCE, int(resources.food) + food_pooled)
	resources.wood = mini(MAX_RESOURCE, int(resources.wood) + wood_produced)
	var crafted = mini(craft_count, int(resources.wood) / 2)
	resources.wood -= crafted * 2
	resources.tools = mini(MAX_RESOURCE, int(resources.tools) + crafted)
	# Market merchants export actual surplus tools, retaining a local reserve.
	var exported = mini(merchant_count, maxi(0, int(resources.tools) - ceili(float(alive_count) / 2.0)))
	exported = mini(exported, (MAX_RESOURCE - int(resources.coins)) / 4)
	resources.tools -= exported
	trade_income = exported * 4
	resources.coins += trade_income
	for hh in households:
		var excess = maxi(0, int(hh.food) - hh.members.size() * 3)
		var sold = mini(excess, int(resources.coins))
		hh.food -= sold
		hh.coins += sold
		resources.food = mini(MAX_RESOURCE, int(resources.food) + sold)
		resources.coins -= sold
	var heat_need = ceili(float(alive_count) / 3.0) if season == "Winter" else ceili(float(alive_count) / 10.0)
	var heat_used = mini(heat_need, int(resources.wood))
	resources.wood -= heat_used
	var cold = heat_used < heat_need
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
		var strain = cold or int(v.hunger) >= 65
		v.energy = clampi(int(v.energy) - (12 if strain else -4), 0, 100)
		v.health = clampi(int(v.health) + (-8 if strain else 2), 0, 100)
		v.happiness = clampi(int(v.happiness) + (-5 if strain else (2 if meal > 0 else -1)) - (1 if int(policies.tax) >= 25 else 0), 0, 100)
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
	var processed_day = day
	var processed_season = season
	day += 1
	if (day-1) % (SEASON_LENGTH*4) == 0:
		for v in villagers:
			if v.alive: v.age += 1
		_add_event("New year", "Villagers are one year older; children may join the workforce.")
	_update_calendar()
	if season != processed_season:
		_add_event(season + " begins", "Food: %d · Wood: %d" % [resources.food, resources.wood])
		if season == "Winter" and resources.food < alive_count * SEASON_LENGTH:
			_add_event("Winter warning", "Food reserve is low. Consider buying supplies or adjusting rations.")
	_assign_jobs()
	_update_states()
	last_report = {"day": processed_day, "season": processed_season, "population": alive_count, "fed": fed, "hungry": hungry, "meals": meal_units, "food_produced": food_pooled + private_food, "wood_produced": wood_produced, "tools_produced": crafted, "tax": taxes, "wages": wage_total, "trade_income": trade_income, "exported_tools": exported, "meal_income": meal_income, "heat_used": heat_used, "cold": cold, "change": {}}
	for key in GOODS: last_report.change[key] = int(resources[key]) - int(before[key])
	return last_report.duplicate(true)

func trade(resource: String, quantity: int) -> bool:
	if resource not in ["food", "wood", "tools"] or quantity == 0 or absi(quantity) > 100000: return false
	var prices = {"food": 2, "wood": 3, "tools": 5}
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
	return {"version": SAVE_VERSION, "seed": seed, "economy": economy, "difficulty": difficulty, "day": day, "hour": hour, "villagers": villagers.duplicate(true), "households": households.duplicate(true), "buildings": buildings.duplicate(true), "resources": resources.duplicate(true), "policies": policies.duplicate(true), "events": events.duplicate(true), "last_report": last_report.duplicate(true)}

func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) and is_finite(float(value)) and float(value) == floor(float(value)) and value >= minimum and value <= maximum

func restore(data: Dictionary) -> bool:
	# Strictly validate shape and bounds before mutating live state; JSON numeric roundtrip permitted.
	if not _integer(data.get("version"), SAVE_VERSION, SAVE_VERSION) or not _integer(data.get("seed"), -2147483648, 2147483647) or not _integer(data.get("day"), 1, 1000000): return false
	if typeof(data.get("hour")) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(data.hour)) or data.hour < 0 or data.hour >= 24: return false
	if data.get("economy") not in ECONOMIES or data.get("difficulty") not in DIFFICULTIES: return false
	for key in ["villagers","households","buildings","events"]:
		if typeof(data.get(key)) != TYPE_ARRAY: return false
	for key in ["resources","policies","last_report"]:
		if typeof(data.get(key)) != TYPE_DICTIONARY: return false
	if data.villagers.size() < 12 or data.villagers.size() > MAX_POPULATION or data.households.is_empty() or data.households.size() > MAX_POPULATION or data.buildings.size() != data.households.size()+4 or data.events.size() > 40: return false
	for key in GOODS:
		if not _integer(data.resources.get(key),0,MAX_RESOURCE): return false
	if data.policies.get("ration") not in RATIONS or data.policies.get("priority") not in PRIORITIES or not _integer(data.policies.get("tax"),0,30): return false
	var seen = {}
	for i in range(data.households.size()):
		var hh = data.households[i]
		if typeof(hh) != TYPE_DICTIONARY or not _integer(hh.get("id"),i,i) or typeof(hh.get("members")) != TYPE_ARRAY or hh.members.is_empty(): return false
		if not _integer(hh.get("home"),i,i): return false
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
			if int(data.villagers[int(parent)].age) < int(v.age)+18: return false
		if v.parent_ids.size()==2 and v.parent_ids[0]==v.parent_ids[1]: return false
	for i in range(data.buildings.size()):
		var building = data.buildings[i]
		if typeof(building) != TYPE_DICTIONARY or not _integer(building.get("id"),i,i) or typeof(building.get("type")) != TYPE_STRING or typeof(building.get("name")) != TYPE_STRING or not _integer(building.get("capacity"),1,MAX_POPULATION): return false
		for key in ["x","y"]:
			if not _integer(building.get(key),0,MAX_POPULATION): return false
	for e in data.events:
		if typeof(e) != TYPE_DICTIONARY or not _integer(e.get("day"),1,int(data.day)) or typeof(e.get("title")) != TYPE_STRING or typeof(e.get("detail")) != TYPE_STRING: return false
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
	for key in GOODS: resources[key] = int(resources[key])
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
