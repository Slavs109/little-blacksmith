extends Control

var gold := 150
var stage := 0
var hits := 0
var score := 0.0
var phase := 0.0
var marker := 0.5
var status: Label
var gauge: ProgressBar
var action: Button
var info: Label
const SAVE := "user://forge.json"

func _ready():
	var file = FileAccess.open(SAVE, FileAccess.READ)
	if file:
		var data = JSON.parse_string(file.get_as_text())
		if data is Dictionary:
			gold = maxi(0, int(data.get("gold", 150)))
	var bg = ColorRect.new()
	bg.color = Color("#241c19")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center = CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = VBoxContainer.new()
	panel.custom_minimum_size = Vector2(480, 0)
	panel.add_theme_constant_override("separation", 20)
	center.add_child(panel)
	var title = Label.new()
	title.text = "LITTLE BLACKSMITH"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	panel.add_child(title)
	info = Label.new()
	panel.add_child(info)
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
	refresh()

func _process(delta):
	phase += delta * 4.0
	marker = (sin(phase) + 1.0) * 0.5
	if is_instance_valid(gauge):
		gauge.value = marker * 100.0

func advance():
	match stage:
		0:
			if gold < 20:
				return
			gold -= 20
			stage = 1
			hits = 0
			score = 0.0
		1:
			stage = 2
		2:
			score += clampf(100.0 - absf(marker - 0.5) * 180.0, 10.0, 100.0)
			hits += 1
			if hits >= 5:
				stage = 3
		3:
			stage = 4
		4:
			stage = 5
		5:
			gold += 30 + roundi(score / 5.0 * 2.5)
			stage = 0
			var file = FileAccess.open(SAVE, FileAccess.WRITE)
			if file:
				file.store_string(JSON.stringify({"gold": gold}))
	refresh()

func refresh():
	info.text = "Gold: %d   |   Iron longsword" % gold
	var labels = ["Buy iron (20 G)", "Heat iron", "Strike metal", "Quench", "Sharpen", "Sell sword"]
	action.text = labels[stage]
	action.disabled = stage == 0 and gold < 20
	status.text = "Strike %d/5 — aim for the middle" % hits if stage == 2 else ("Quality: %d%%" % roundi(score / 5.0) if stage >= 3 else "Workshop • Level 1")
