extends Control
var economy = preload("res://economy.gd").new()
var stage := 0
var hits := 0
var score := 0.0
var phase := 0.0
var marker := 0.5
var recipe := 0
var item: Dictionary = {}
var status: Label
var gauge: ProgressBar
var action: Button
var info: Label
var picker: OptionButton
var upgrade_button: Button
const SAVE = "user://forge.json"
func _ready():
	var file = FileAccess.open(SAVE, FileAccess.READ)
	if file:
		var data = JSON.parse_string(file.get_as_text())
		if data is Dictionary:
			economy.restore(data)
	var bg = ColorRect.new()
	bg.color = Color("#241c19")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center = CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = VBoxContainer.new()
	panel.custom_minimum_size = Vector2(480,0)
	panel.add_theme_constant_override("separation",14)
	center.add_child(panel)
	var title = Label.new()
	title.text = "LITTLE BLACKSMITH"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",36)
	panel.add_child(title)
	info = Label.new()
	panel.add_child(info)
	picker = OptionButton.new()
	for row in economy.recipes():
		picker.add_item("%s — %d G (Lv %d)" % [row.name,row.cost,row.level],row.id)
	picker.item_selected.connect(func(index): recipe = picker.get_item_id(index); refresh())
	panel.add_child(picker)
	status = Label.new()
	panel.add_child(status)
	gauge = ProgressBar.new()
	gauge.max_value = 100
	gauge.show_percentage = false
	gauge.custom_minimum_size.y = 30
	panel.add_child(gauge)
	action = Button.new()
	action.custom_minimum_size.y = 64
	action.pressed.connect(advance)
	panel.add_child(action)
	upgrade_button = Button.new()
	upgrade_button.pressed.connect(func(): if economy.upgrade(): save_game(); refresh())
	panel.add_child(upgrade_button)
	refresh()
func _process(delta):
	phase += delta * (3.0 + stage * 0.45)
	marker = (sin(phase)+1.0)*0.5
	if is_instance_valid(gauge):
		gauge.value = marker*100
func accuracy(target: float) -> float:
	return clampf(100.0-absf(marker-target)*180.0+economy.upgrades,10.0,100.0)
func advance():
	match stage:
		0:
			if not economy.buy_recipe(recipe):
				return
			hits = 0
			score = 0.0
			stage = 1
		1:
			score += accuracy(0.75)
			stage = 2
		2:
			score += accuracy(0.5)
			hits += 1
			if hits == 5:
				stage = 3
		3:
			score += accuracy(0.25)
			stage = 4
		4:
			score += accuracy(0.5)
			item = economy.finish(recipe,score/8.0)
			stage = 5
		5:
			economy.sell(item)
			item = {}
			stage = 0
			save_game()
	refresh()
func save_game():
	var file = FileAccess.open(SAVE,FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(economy.snapshot()))
func refresh():
	var row = economy.recipes()[recipe]
	info.text = "Gold: %d | Level: %d | XP: %d" % [economy.gold,economy.level(),economy.xp]
	picker.disabled = stage != 0
	var labels = ["Buy materials","Heat at 75%","Strike at 50%","Quench at 25%","Sharpen at 50%","Sell item"]
	action.text = labels[stage]
	action.disabled = stage == 0 and (economy.gold < row.cost or economy.level() < row.level)
	status.text = ["Choose a recipe","Heat the metal","Strike %d/5" % hits,"Cool the blade","Finish the edge","%s — %d G" % [item.get("rarity",""),item.get("value",0)]][stage]
	upgrade_button.text = "Upgrade forge (%d/15) — %d G" % [economy.upgrades,100+economy.upgrades*75]
	upgrade_button.disabled = stage != 0 or economy.upgrades >= 15 or economy.gold < 100+economy.upgrades*75
