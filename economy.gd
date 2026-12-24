extends RefCounted
class_name ForgeEconomy

const MATERIALS = ["Copper","Iron","Bronze","Steel","Silver","Mithril","Obsidian","Dragonsteel"]
const WEAPONS = ["Dagger","Longsword","Axe","Hammer","Spear"]
var gold: int = 150
var xp: int = 0
var upgrades: int = 0
var inventory: Dictionary = {}

func recipes() -> Array:
	var result: Array = []
	for i in range(8):
		for j in range(5 if i == 0 else (2 if i == 7 else 3)):
			result.append({"id": result.size(), "name": MATERIALS[i] + " " + WEAPONS[j], "cost": 15 + i * 15 + j * 5, "level": i + 1})
	return result

func level() -> int:
	return 1 + int(xp / 100.0)

func buy_recipe(id: int) -> bool:
	var all = recipes()
	if id < 0 or id >= all.size():
		return false
	var recipe = all[id]
	if level() < recipe.level or gold < recipe.cost:
		return false
	gold -= recipe.cost
	return true

func finish(id: int, quality: float) -> Dictionary:
	var all = recipes()
	if id < 0 or id >= all.size():
		return {}
	var q = clampf(quality, 0, 100)
	var rarity = ["Common","Uncommon","Rare","Epic","Legendary"][mini(4,int(q / 20))]
	var item = {"name": all[id].name, "quality": q, "rarity": rarity, "value": roundi(all[id].cost * (1.2 + q / 60.0))}
	xp += 20
	return item

func sell(item: Dictionary) -> void:
	gold += maxi(0,int(item.get("value",0)))

func upgrade() -> bool:
	var cost = 100 + upgrades * 75
	if upgrades >= 15 or gold < cost:
		return false
	gold -= cost
	upgrades += 1
	return true

func snapshot() -> Dictionary:
	return {"gold": gold, "xp": xp, "upgrades": upgrades, "inventory": inventory.duplicate(true)}

func restore(data: Dictionary) -> void:
	gold = maxi(0,int(data.get("gold",150)))
	xp = maxi(0,int(data.get("xp",0)))
	upgrades = clampi(int(data.get("upgrades",0)),0,15)
	var stored = data.get("inventory",{})
	inventory = stored.duplicate(true) if stored is Dictionary else {}
