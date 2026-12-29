extends Control
## Fablestead first playable prototype. Policy-driven native UI binds the
## deterministic sim; there is no separate UI-side economy or fictional data.
const Simulation := preload("res://sim/village_sim.gd")
const VillageView := preload("res://ui/village_view.gd")
const INK := Color("#263e35")
const MUTED := Color("#6e7560")
const PAPER := Color("#f8f1de")
const PALE := Color("#efe5c9")
const LEAF := Color("#4d7356")
const GOLD := Color("#b58d53")
const WARN := Color("#ae6650")
const MAX_SAVE_BYTES := 2*1024*1024
const RESOURCES := ["food","wood","tools","coins"]
const SPANISH := {
	"Food":"Comida","Wood":"Madera","Tools":"Herramientas","Coins":"Monedas",
	"Spring":"Primavera","Summer":"Verano","Autumn":"Otoño","Winter":"Invierno",
	"Farmer":"Agricultor","Woodcutter":"Leñador","Artisan":"Artesano","Merchant":"Comerciante","Homemaker":"Cuidador","Child":"Niño","Elder":"Mayor",
	"Farming":"Cultivando","Tending stores":"Cuidando reservas","Gathering wood":"Leñando","Crafting":"Fabricando","Trading":"Comerciando","Playing":"Jugando","At home":"En casa","Eating":"Comiendo","Sleeping":"Durmiendo","Recovering":"Recuperándose","Deceased":"Fallecido","Resting":"Descansando",
	"Mixed":"Mixta","Private":"Privada","Shared":"Comunitaria","Easy":"Fácil","Normal":"Normal","Hard":"Difícil",
	"Frugal":"Austera","Generous":"Generosa","Balanced":"Equilibrada","Trade":"Comercio","People":"Población","Policies":"Políticas","Market":"Mercado"
}
var sim
var view
var language := "en"
var speed := 1
var selected_id := 0
var _elapsed := 0.0
var _tick_clock := 0.0
var _resource_values := {}
var _date_label: Label
var _date_sub: Label
var _map_status: Label
var _goal: Label
var _report: Label
var _event: Label
var _status: Label
var _language_button: Button
var _speed_buttons := {}
var _tab_buttons := {}
var _panels := {}
var _active_tab := "People"
var _resident_list: OptionButton
var _resident_name: Label
var _resident_meta: Label
var _resident_state: Label
var _resident_household: Label
var _resident_relationships: Label
var _stat_bars := {}
var _stat_labels := {}
var _ration: OptionButton
var _priority: OptionButton
var _tax: Label
var _tax_down: Button
var _tax_up: Button
var _economy_label: Label
var _trade_resource: OptionButton
var _trade_quantity: OptionButton
var _trade_info: Label
var _buy: Button
var _sell: Button
var _slot: OptionButton
var _new_overlay: Control
var _new_seed: LineEdit
var _new_economy: OptionButton
var _new_difficulty: OptionButton
var _new_error: Label
var _speed_before_dialog := 1
var _translations: Array = []
var _translated_options: Array = []
var _font_ui: Font
var _font_title: Font
var _suppress_options := false

func _ready() -> void:
	_font_ui=load("res://assets/fonts/Lato-Regular.ttf") as Font
	_font_title=load("res://assets/fonts/Lora-Bold.ttf") as Font
	theme=_make_theme()
	_build_ui()
	sim=Simulation.new()
	sim.initialize(7,"mixed","normal",16)
	view.set_simulation(sim)
	_refresh_roster()
	set_speed(1)
	_refresh()
	_status.text="Founding day • Tap a villager to inspect"

func _tr(en: String, es: String="") -> String:
	return en if language=="en" else (es if es!="" else String(SPANISH.get(en,en)))

func _register(node: Control,en: String,es: String="") -> void:
	_translations.append([node,en,es])
	node.set("text",_tr(en,es))

func _style(fill: Color,border: Color,corner:=8,margin:=8) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=border
	s.set_border_width_all(1)
	s.set_corner_radius_all(corner)
	s.content_margin_left=margin
	s.content_margin_right=margin
	s.content_margin_top=margin
	s.content_margin_bottom=margin
	return s

func _make_theme() -> Theme:
	var t:=Theme.new()
	t.default_font=_font_ui
	t.default_font_size=18
	for typ in ["Label","Button","OptionButton","LineEdit","CheckButton","ProgressBar"]:
		t.set_color("font_color",typ,INK)
		t.set_color("font_hover_color",typ,INK)
		t.set_color("font_pressed_color",typ,Color.WHITE)
		t.set_color("font_focus_color",typ,INK)
		t.set_color("font_disabled_color",typ,Color("#9c9d88"))
	for typ in ["Button","OptionButton"]:
		t.set_stylebox("normal",typ,_style(PALE,Color("#cdbf9f"),7,8))
		t.set_stylebox("hover",typ,_style(Color("#e6dbba"),GOLD,7,8))
		t.set_stylebox("pressed",typ,_style(LEAF,LEAF,7,8))
		t.set_stylebox("disabled",typ,_style(Color("#e6e0d0"),Color("#d5d0bf"),7,8))
		t.set_stylebox("focus",typ,_style(Color(0,0,0,0),GOLD,7,1))
		t.set_constant("h_separation",typ,6)
	t.set_stylebox("panel","PanelContainer",_style(PAPER,Color("#cbbd9b"),11,10))
	t.set_stylebox("normal","LineEdit",_style(Color("#fffaf0"),GOLD,6,8))
	t.set_stylebox("focus","LineEdit",_style(Color(0,0,0,0),LEAF,6,1))
	t.set_stylebox("background","ProgressBar",_style(Color("#e2d9c0"),Color("#cbbd9b"),4,0))
	t.set_stylebox("fill","ProgressBar",_style(LEAF,LEAF,4,0))
	t.set_stylebox("panel","PopupMenu",_style(PAPER,GOLD,6,5))
	t.set_stylebox("hover","PopupMenu",_style(Color("#d7dfbd"),LEAF,4,3))
	t.set_color("font_color","PopupMenu",INK)
	t.set_color("font_hover_color","PopupMenu",INK)
	t.set_font_size("font_size","PopupMenu",20)
	t.set_constant("v_separation","PopupMenu",12)
	return t

func _vbox(sep:=6) -> VBoxContainer:
	var v:=VBoxContainer.new()
	v.add_theme_constant_override("separation",sep)
	return v

func _hbox(sep:=8) -> HBoxContainer:
	var h:=HBoxContainer.new()
	h.add_theme_constant_override("separation",sep)
	return h

func _label(text: String="",font_size:=18,color:=INK,title:=false) -> Label:
	var l:=Label.new()
	l.text=text
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	if title and _font_title: l.add_theme_font_override("font",_font_title)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

func _button(en: String,es: String="",width:=0,height:=43) -> Button:
	var b:=Button.new()
	_register(b,en,es)
	b.custom_minimum_size=Vector2(width,height)
	b.focus_mode=Control.FOCUS_ALL
	return b

func _panel(fill:=PAPER,border:=Color("#cbbd9b"),pad:=10) -> PanelContainer:
	var p:=PanelContainer.new()
	p.add_theme_stylebox_override("panel",_style(fill,border,10,pad))
	return p

func _section(parent: VBoxContainer,en: String,es: String) -> void:
	var l:=_label("",20,INK,true)
	_register(l,en,es)
	parent.add_child(l)

func _option(keys: Array,display: Array,width:=0) -> OptionButton:
	var b:=OptionButton.new()
	b.custom_minimum_size=Vector2(width,43)
	for i in keys.size():
		b.add_item(_tr(String(display[i])),i)
		b.set_item_metadata(i,keys[i])
	_translated_options.append([b,display])
	return b

func _build_ui() -> void:
	var background:=ColorRect.new()
	background.color=Color("#e9e1cc")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var outer:=MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for key in ["margin_left","margin_right","margin_top","margin_bottom"]:
		outer.add_theme_constant_override(key,14)
	add_child(outer)
	var column:=_vbox(9)
	outer.add_child(column)
	_build_header(column)
	var body:=_hbox(11)
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	column.add_child(body)
	_build_map(body)
	_build_sidebar(body)
	_build_footer(column)
	_build_new_overlay()

func _build_header(column: VBoxContainer) -> void:
	var header:=_panel(Color("#f9f3e4"),Color("#b9ac8d"),10)
	column.add_child(header)
	var row:=_hbox(9)
	header.add_child(row)
	var brand:=_vbox(1)
	brand.custom_minimum_size.x=180
	row.add_child(brand)
	brand.add_child(_label("Fablestead",29,INK,true))
	var subtitle:=_label("",14,MUTED)
	_register(subtitle,"A VILLAGE CHRONICLE","CRÓNICA DE ALDEA")
	brand.add_child(subtitle)
	for resource: String in RESOURCES:
		var card:=_panel(Color("#e6e3c9") if resource=="food" else Color("#eee5cc"),Color("#d7c9a5"),7)
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.custom_minimum_size.x=111
		row.add_child(card)
		var stack:=_vbox(0)
		card.add_child(stack)
		var tag:=_label("",15,MUTED)
		_register(tag,resource.capitalize())
		stack.add_child(tag)
		var n:=_label("0",24,INK,true)
		stack.add_child(n)
		_resource_values[resource]=n
	var date:=_panel(Color("#dce5cb"),Color("#9aab86"),8)
	date.custom_minimum_size.x=180
	row.add_child(date)
	var stack:=_vbox(1)
	date.add_child(stack)
	_date_label=_label("",21,INK,true)
	_date_sub=_label("",15,MUTED)
	stack.add_child(_date_label)
	stack.add_child(_date_sub)
	var speedbox:=_vbox(3)
	row.add_child(speedbox)
	var st:=_label("",14,MUTED)
	_register(st,"Village time","Tiempo")
	speedbox.add_child(st)
	var speedrow:=_hbox(4)
	speedbox.add_child(speedrow)
	for rate: int in [0,1,4]:
		var b:=_button("II" if rate==0 else "%d×"%rate,"",47,38)
		b.toggle_mode=true
		b.pressed.connect(set_speed.bind(rate))
		speedrow.add_child(b)
		_speed_buttons[rate]=b

func _build_map(body: HBoxContainer) -> void:
	var left:=_vbox(7)
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var mapcard:=_panel(Color("#e2e6cf"),Color("#a7b191"),7)
	mapcard.size_flags_vertical=Control.SIZE_EXPAND_FILL
	left.add_child(mapcard)
	var mapcol:=_vbox(4)
	mapcard.add_child(mapcol)
	var maprow:=_hbox()
	mapcol.add_child(maprow)
	var title:=_label("",21,INK,true)
	_register(title,"The settlement","El poblado")
	maprow.add_child(title)
	_map_status=_label("",16,LEAF)
	_map_status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_map_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	maprow.add_child(_map_status)
	view=VillageView.new()
	view.name="VillageView"
	view.size_flags_vertical=Control.SIZE_EXPAND_FILL
	view.custom_minimum_size.y=300
	view.villager_selected.connect(select_villager)
	mapcol.add_child(view)
	var hint:=_label("",14,MUTED)
	_register(hint,"Tap a resident • Citizens choose their own work","Toca un habitante • Trabajo autónomo")
	mapcol.add_child(hint)
	var recap:=_panel(Color("#f7efd8"),Color("#c7b99a"),9)
	left.add_child(recap)
	var stack:=_vbox(3)
	recap.add_child(stack)
	_goal=_label("",17,LEAF,true)
	_goal.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(_goal)
	_report=_label("",15)
	_report.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(_report)
	_event=_label("",14,MUTED)
	_event.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(_event)

func _build_sidebar(body: HBoxContainer) -> void:
	var side:=_panel()
	side.custom_minimum_size.x=345
	body.add_child(side)
	var layout:=_vbox(8)
	side.add_child(layout)
	var tabs:=_hbox(4)
	layout.add_child(tabs)
	for name: String in ["People","Policies","Market"]:
		var b:=_button(name,"",0,42)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.toggle_mode=true
		b.pressed.connect(_show_tab.bind(name))
		tabs.add_child(b)
		_tab_buttons[name]=b
	var scroll:=ScrollContainer.new()
	scroll.name="GovernorScroll"
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	layout.add_child(scroll)
	var pages:=_vbox()
	pages.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(pages)
	var people:=_vbox(6)
	people.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pages.add_child(people)
	_panels.People=people
	_build_people(people)
	var policy:=_vbox(7)
	policy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pages.add_child(policy)
	_panels.Policies=policy
	_build_policies(policy)
	var market:=_vbox(7)
	market.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pages.add_child(market)
	_panels.Market=market
	_build_market(market)
	_show_tab("People")

func _build_people(v: VBoxContainer) -> void:
	_section(v,"Village register","Registro de aldea")
	var nav:=_hbox(4)
	v.add_child(nav)
	var previous:=_button("‹","",43,42)
	previous.pressed.connect(_select_relative.bind(-1))
	nav.add_child(previous)
	_resident_list=OptionButton.new()
	_resident_list.name="Residents"
	_resident_list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_resident_list.custom_minimum_size.y=42
	_resident_list.item_selected.connect(func(index:int):select_villager(int(_resident_list.get_item_metadata(index))))
	nav.add_child(_resident_list)
	var next:=_button("›","",43,42)
	next.pressed.connect(_select_relative.bind(1))
	nav.add_child(next)
	_resident_name=_label("",24,INK,true)
	v.add_child(_resident_name)
	_resident_meta=_label("",17,MUTED)
	v.add_child(_resident_meta)
	_resident_state=_label("",19,LEAF,true)
	v.add_child(_resident_state)
	for key in ["health","energy","hunger","happiness"]:
		var statrow:=_hbox(6)
		v.add_child(statrow)
		var label:=_label("",15,MUTED)
		label.custom_minimum_size.x=94
		statrow.add_child(label)
		_stat_labels[key]=label
		var bar:=ProgressBar.new()
		bar.max_value=100
		bar.show_percentage=false
		bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size=Vector2(74,13)
		var color:=Color("#71916d")
		if key=="hunger":color=Color("#bd865f")
		elif key=="energy":color=Color("#c3a76d")
		elif key=="health":color=Color("#80a46f")
		bar.add_theme_stylebox_override("fill",_style(color,color,3,0))
		statrow.add_child(bar)
		var number:=_label("",15,INK)
		number.custom_minimum_size.x=34
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		statrow.add_child(number)
		_stat_bars[key]=[bar,number]
	var sep:=HSeparator.new()
	v.add_child(sep)
	_section(v,"Household","Familia")
	_resident_household=_label("",16)
	_resident_household.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_resident_household)
	_resident_relationships=_label("",15,MUTED)
	_resident_relationships.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_resident_relationships)

func _build_policies(v: VBoxContainer) -> void:
	_section(v,"Set village policy","Gobierno de la aldea")
	_economy_label=_label("",15,MUTED)
	_economy_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_economy_label)
	var label:=_label("",16)
	_register(label,"Daily rations","Raciones diarias")
	v.add_child(label)
	_ration=_option(["frugal","normal","generous"],["Frugal","Normal","Generous"])
	_ration.name="RationPolicy"
	_ration.item_selected.connect(func(index:int):_policy("ration",String(_ration.get_item_metadata(index))))
	v.add_child(_ration)
	var note:=_label("",14,MUTED)
	_register(note,"Frugal saves food but may increase hunger.","Austera ahorra comida, pero aumenta el hambre.")
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	var taxlabel:=_label("",16)
	_register(taxlabel,"Tax on wages","Impuesto salarial")
	v.add_child(taxlabel)
	var row:=_hbox(5)
	v.add_child(row)
	_tax_down=_button("−5","",59,43)
	_tax_down.pressed.connect(func():_policy("tax",maxi(0,int(sim.policies.tax)-5)))
	row.add_child(_tax_down)
	_tax=_label("10%",21,INK,true)
	_tax.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_tax.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_tax)
	_tax_up=_button("+5","",59,43)
	_tax_up.pressed.connect(func():_policy("tax",mini(30,int(sim.policies.tax)+5)))
	row.add_child(_tax_up)
	label=_label("",16)
	_register(label,"Work priorities","Prioridad laboral")
	v.add_child(label)
	_priority=_option(["balanced","food","wood","trade"],["Balanced","Food","Wood","Trade"])
	_priority.name="PriorityPolicy"
	_priority.item_selected.connect(func(index:int):_policy("priority",String(_priority.get_item_metadata(index))))
	v.add_child(_priority)
	note=_label("",14,MUTED)
	_register(note,"Policies change the daily economy. Citizens remain autonomous.","Las políticas cambian la economía diaria sin controlar a los habitantes.")
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)

func _build_market(v: VBoxContainer) -> void:
	_section(v,"Village trading post","Puesto comercial")
	var note:=_label("",15,MUTED)
	_register(note,"Buy supplies or sell surplus from communal stock.","Compra suministros o vende excedentes comunales.")
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	_trade_resource=_option(["food","wood","tools"],["Food","Wood","Tools"])
	_trade_resource.name="TradeResource"
	_trade_resource.item_selected.connect(func(_index:int):_refresh_trade())
	v.add_child(_trade_resource)
	_trade_quantity=_option([1,5,10],["1","5","10"])
	_trade_quantity.name="TradeQuantity"
	_trade_quantity.select(1)
	_trade_quantity.item_selected.connect(func(_index:int):_refresh_trade())
	v.add_child(_trade_quantity)
	_trade_info=_label("",19,INK,true)
	_trade_info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_trade_info)
	var row:=_hbox(6)
	v.add_child(row)
	_buy=_button("Buy","Comprar",0,48)
	_buy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_buy.pressed.connect(_trade.bind(true))
	row.add_child(_buy)
	_sell=_button("Sell","Vender",0,48)
	_sell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_sell.pressed.connect(_trade.bind(false))
	row.add_child(_sell)
	note=_label("",15,MUTED)
	_register(note,"Prices and stock are real simulation values. Winter supplies are vital.","Precios y existencias son simulados. Prepara reservas para el invierno.")
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)

func _build_footer(column: VBoxContainer) -> void:
	var panel:=_panel(Color("#f7f0db"),Color("#c7b99a"),8)
	column.add_child(panel)
	var row:=_hbox(7)
	panel.add_child(row)
	_status=_label("",15,MUTED)
	_status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_status)
	_slot=_option([1,2,3],["Slot 1","Slot 2","Slot 3"],96)
	row.add_child(_slot)
	var b:=_button("Save","Guardar",94)
	b.name="SaveButton"
	b.pressed.connect(func():save_slot(int(_slot.get_item_metadata(_slot.selected))))
	row.add_child(b)
	b=_button("Load","Cargar",94)
	b.name="LoadButton"
	b.pressed.connect(func():load_slot(int(_slot.get_item_metadata(_slot.selected))))
	row.add_child(b)
	b=_button("New seed","Nueva semilla",127)
	b.name="NewSeedButton"
	b.pressed.connect(_show_new)
	row.add_child(b)
	_language_button=_button("ES","",51)
	_language_button.name="LanguageButton"
	_language_button.pressed.connect(func():set_language("es" if language=="en" else "en"))
	row.add_child(_language_button)

func _build_new_overlay() -> void:
	_new_overlay=Control.new()
	_new_overlay.name="NewSettlementDialog"
	_new_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_new_overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(_new_overlay)
	var shade:=ColorRect.new()
	shade.color=Color(.12,.23,.18,.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_new_overlay.add_child(shade)
	var center:=CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_new_overlay.add_child(center)
	var panel:=_panel(PAPER,GOLD,20)
	panel.custom_minimum_size=Vector2(456,0)
	center.add_child(panel)
	var v:=_vbox(10)
	panel.add_child(v)
	_section(v,"Found a settlement","Fundar un poblado")
	var l:=_label("",15,MUTED)
	_register(l,"Use a new seed to generate another village. Save first to keep this one.","Usa otra semilla para generar una aldea. Guarda esta antes de continuar.")
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	l=_label("",18)
	_register(l,"World seed","Semilla")
	v.add_child(l)
	_new_seed=LineEdit.new()
	_new_seed.name="SeedInput"
	_new_seed.max_length=12
	_new_seed.custom_minimum_size.y=44
	v.add_child(_new_seed)
	l=_label("",18)
	_register(l,"Starting economy","Economía inicial")
	v.add_child(l)
	_new_economy=_option(["mixed","private","shared"],["Mixed","Private","Shared"])
	v.add_child(_new_economy)
	l=_label("",18)
	_register(l,"Difficulty","Dificultad")
	v.add_child(l)
	_new_difficulty=_option(["easy","normal","hard"],["Easy","Normal","Hard"])
	v.add_child(_new_difficulty)
	_new_error=_label("",15,WARN)
	_new_error.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_new_error)
	var row:=_hbox()
	v.add_child(row)
	var cancel:=_button("Cancel","Cancelar",0,48)
	cancel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(_cancel_new)
	row.add_child(cancel)
	var confirm:=_button("Found village","Fundar aldea",0,48)
	confirm.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	confirm.name="ConfirmNewSeed"
	confirm.pressed.connect(_confirm_new)
	row.add_child(confirm)
	_new_overlay.hide()

func set_speed(rate: int) -> void:
	if rate not in [0,1,4]: return
	speed=rate
	if is_instance_valid(view): view.time_speed=rate
	for r in _speed_buttons:
		_speed_buttons[r].set_pressed_no_signal(r==rate)
	_tick_clock=0.0
	_refresh_clock()

func _process(delta: float) -> void:
	if sim==null or speed==0:
		return
	_elapsed+=delta
	_tick_clock+=minf(delta,.16)*float(speed)
	if _elapsed<.20:
		return
	_elapsed=0.0
	var reports: Array=sim.tick(_tick_clock)
	_tick_clock=0.0
	if not reports.is_empty():
		# On every actual daily report, re-read the simulation's workforce.
		_refresh_roster()
	view.sync_people()
	_refresh()

func _show_tab(name: String) -> void:
	if not _panels.has(name): return
	_active_tab=name
	for tab in _panels:
		_panels[tab].visible=(tab==name)
		_tab_buttons[tab].set_pressed_no_signal(tab==name)

func select_villager(id: int) -> void:
	if sim==null or id<0 or id>=sim.villagers.size():
		return
	selected_id=id
	view.selected_id=id
	view.queue_redraw()
	for i in _resident_list.item_count:
		if int(_resident_list.get_item_metadata(i))==id:
			_resident_list.select(i)
			break
	_show_tab("People")
	_refresh_selected()

func _select_relative(step: int) -> void:
	if sim==null or sim.villagers.is_empty(): return
	select_villager(posmod(selected_id+step,sim.villagers.size()))

func _refresh_roster() -> void:
	_resident_list.clear()
	for v: Dictionary in sim.villagers:
		_resident_list.add_item("%s · %d%s"%[v.name,int(v.age),"" if v.alive else " †"])
		_resident_list.set_item_metadata(_resident_list.item_count-1,int(v.id))
	selected_id=clampi(selected_id,0,maxi(0,sim.villagers.size()-1))
	_resident_list.select(selected_id)
	view.selected_id=selected_id

func _refresh_clock() -> void:
	if sim==null or _date_label==null:
		return
	var total_minutes:=int(float(sim.hour)*60.0)
	var year:=int((int(sim.day)-1)/(Simulation.SEASON_LENGTH*4))+1
	_date_label.text="%s • %s %d"%[_tr(String(sim.season)),_tr("Day","Día"),int(sim.season_day)]
	_date_sub.text="%s %d · %02d:%02d%s"%[_tr("Year","Año"),year,total_minutes/60,total_minutes%60," · "+_tr("Paused","Pausa") if speed==0 else ""]

func _refresh() -> void:
	if sim==null: return
	for resource in RESOURCES:
		_resource_values[resource].text=str(int(sim.resources[resource]))
	_refresh_clock()
	var population:=0
	for v: Dictionary in sim.villagers:
		population+=int(bool(v.alive))
	_map_status.text="%d %s · %d %s"%[population,_tr("residents","habitantes"),sim.households.size(),_tr("homes","hogares")]
	var target:=population*Simulation.SEASON_LENGTH
	_goal.text="%s  %d / %d"%[_tr("Winter reserve · public food","Reserva invernal · comida pública"),int(sim.resources.food),target]
	_goal.add_theme_color_override("font_color",LEAF if int(sim.resources.food)>=target else WARN)
	var report: Dictionary=sim.last_report
	if report.is_empty():
		_report.text=_tr("Founding day · Prepare a healthy food and wood reserve.","Fundación · Prepara una reserva de comida y madera.")
	else:
		_report.text=_tr("Yesterday","Ayer")+" · +%d %s  +%d %s  %d %s  %d %s"%[int(report.get("food_produced",0)),_tr("food","comida"),int(report.get("wood_produced",0)),_tr("wood","madera"),int(report.get("fed",0)),_tr("fed","alimentados"),int(report.get("hungry",0)),_tr("hungry","hambrientos")]
	if sim.events.is_empty():
		_event.text=""
	else:
		var event:Dictionary=sim.events[-1]
		_event.text=(_tr("Event","Evento (EN)")+" · "+String(event.title)+": "+String(event.detail))
	_refresh_selected()
	_refresh_policy()
	_refresh_trade()

func _refresh_selected() -> void:
	if sim==null or sim.villagers.is_empty(): return
	var v: Dictionary=sim.villagers[selected_id]
	_resident_name.text=String(v.name)
	_resident_meta.text="%d %s · %s"%[int(v.age),_tr("years","años"),_tr(String(v.job).capitalize())]
	_resident_state.text=_tr(String(v.state))
	_resident_state.add_theme_color_override("font_color",LEAF if bool(v.alive) else WARN)
	var names:={"health":["Health","Salud"],"energy":["Energy","Energía"],"hunger":["Hunger","Hambre"],"happiness":["Happiness","Felicidad"]}
	for key in _stat_bars:
		var value:=int(v[key])
		_stat_bars[key][0].value=value
		_stat_bars[key][1].text=str(value)
		_stat_labels[key].text=_tr(names[key][0],names[key][1])
	var hh: Dictionary=sim.households[int(v.household)]
	var residents:=PackedStringArray()
	for id in hh.members:
		var member: Dictionary=sim.villagers[int(id)]
		residents.append(String(member.name)+(" †" if not member.alive else ""))
	_resident_household.text="%s %d · %s\n%d %s · %d %s · %s %d%%"%[_tr("Home","Hogar"),int(hh.id)+1,", ".join(residents),int(hh.coins),_tr("coins","monedas"),int(hh.food),_tr("food","comida"),_tr("bond","vínculo"),int(hh.bond)]
	var relationships:=PackedStringArray()
	var partner:=int(v.get("partner_id",-1))
	if partner>=0 and partner<sim.villagers.size():
		relationships.append(_tr("Partner","Pareja")+": "+String(sim.villagers[partner].name))
	var parents:=PackedStringArray()
	for id in v.get("parent_ids",[]):
		if int(id)>=0 and int(id)<sim.villagers.size(): parents.append(String(sim.villagers[int(id)].name))
	if not parents.is_empty():
		relationships.append(_tr("Parents","Padres")+": "+", ".join(parents))
	_resident_relationships.text=" · ".join(relationships) if not relationships.is_empty() else _tr("No listed partner or parents.","Sin pareja o padres registrados.")

func _choose_metadata(button: OptionButton,value: Variant) -> void:
	for i in button.item_count:
		if button.get_item_metadata(i)==value:
			button.select(i)
			return

func _refresh_policy() -> void:
	if sim==null: return
	_economy_label.text="%s: %s · %s: %s"%[_tr("Economy","Economía"),_tr(String(sim.economy).capitalize()),_tr("Difficulty","Dificultad"),_tr(String(sim.difficulty).capitalize())]
	_choose_metadata(_ration,sim.policies.ration)
	_choose_metadata(_priority,sim.policies.priority)
	_tax.text="%d%%"%int(sim.policies.tax)
	_tax_down.disabled=int(sim.policies.tax)<=0
	_tax_up.disabled=int(sim.policies.tax)>=30

func _policy(key: String,value: Variant) -> void:
	if _suppress_options or sim==null: return
	if sim.set_policy(key,value):
		_status.text=_tr("Policy updated. Applies to the daily economy.","Política actualizada. Se aplica a la economía diaria.")
	_refresh_policy()

func _refresh_trade() -> void:
	if sim==null: return
	var resource:=String(_trade_resource.get_item_metadata(_trade_resource.selected))
	var count:=int(_trade_quantity.get_item_metadata(_trade_quantity.selected))
	var price:=int({"food":2,"wood":3,"tools":5}[resource])
	_trade_info.text="%s: %d\n%s %d → %d %s\n%s %d → %d %s"%[_tr("Stock","Existencias"),int(sim.resources[resource]),_tr("Buy","Comprar"),count,price*count,_tr("coins","monedas"),_tr("Sell","Vender"),count,(price-1)*count,_tr("coins","monedas")]
	_buy.disabled=int(sim.resources.coins)<price*count
	_sell.disabled=int(sim.resources[resource])<count

func _trade(buy: bool) -> void:
	var resource:=String(_trade_resource.get_item_metadata(_trade_resource.selected))
	var count:=int(_trade_quantity.get_item_metadata(_trade_quantity.selected))
	if sim.trade(resource,count if buy else -count):
		_status.text="%s %d %s."%[_tr("Bought","Compraste") if buy else _tr("Sold","Vendiste"),count,_tr(resource.capitalize()).to_lower()]
	else:
		_status.text=_tr("Trade could not be completed.","No se pudo completar el comercio.")
	_refresh()

func _show_new() -> void:
	_speed_before_dialog=speed
	set_speed(0)
	_new_seed.text=str(int(sim.seed)+1 if int(sim.seed)<2147483647 else 7)
	_choose_metadata(_new_economy,sim.economy)
	_choose_metadata(_new_difficulty,sim.difficulty)
	_new_error.text=""
	_new_overlay.show()

func _cancel_new() -> void:
	_new_overlay.hide()
	set_speed(_speed_before_dialog)

func _confirm_new() -> void:
	var text:=_new_seed.text.strip_edges()
	if not text.is_valid_int() or int(text)<-2147483648 or int(text)>2147483647:
		_new_error.text=_tr("Enter a whole seed from −2147483648 to 2147483647.","Introduce una semilla entera de −2147483648 a 2147483647.")
		return
	new_settlement(int(text),String(_new_economy.get_item_metadata(_new_economy.selected)),String(_new_difficulty.get_item_metadata(_new_difficulty.selected)))
	_new_overlay.hide()
	set_speed(1)

func new_settlement(world_seed: int,economy: String,difficulty: String) -> void:
	var candidate=Simulation.new()
	candidate.initialize(world_seed,economy,difficulty,16)
	sim=candidate
	selected_id=0
	view.set_simulation(sim)
	_refresh_roster()
	_refresh()
	_status.text=_tr("New village founded · Seed ","Aldea fundada · Semilla ")+str(world_seed)

func _save_path(slot: int) -> String:
	return "user://fablestead_slot_%d.json"%slot

func _read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()>MAX_SAVE_BYTES: return {}
	var parser:=JSON.new()
	if parser.parse(f.get_as_text())!=OK or typeof(parser.data)!=TYPE_DICTIONARY:
		return {}
	var data:Dictionary=parser.data
	var version: Variant=data.get("version")
	return data if typeof(version) in [TYPE_INT,TYPE_FLOAT] and version==1 and typeof(data.get("simulation"))==TYPE_DICTIONARY else {}

func save_slot(slot: int) -> bool:
	if slot<1 or slot>3 or sim==null: return false
	var path:=_save_path(slot)
	var tmp:=path+".tmp"
	var backup:=path+".bak"
	var payload:={"version":1,"simulation":sim.snapshot(),"selected_id":selected_id}
	var f:=FileAccess.open(tmp,FileAccess.WRITE)
	if f==null:
		_status.text=_tr("Save unavailable.","No se puede guardar.")
		return false
	f.store_string(JSON.stringify(payload))
	f.close()
	var readback:=_read_save(tmp)
	var verified=Simulation.new()
	if readback.is_empty() or not verified.restore(readback.simulation):
		_status.text=_tr("Save verification failed. Previous save retained.","Error al verificar. Se conserva el guardado anterior.")
		return false
	var final_absolute:=ProjectSettings.globalize_path(path)
	var tmp_absolute:=ProjectSettings.globalize_path(tmp)
	var backup_absolute:=ProjectSettings.globalize_path(backup)
	if FileAccess.file_exists(path):
		# Copy only a validated previous save. A corrupt current slot must not
		# overwrite a still-good recovery backup before the verified rename.
		var previous:=_read_save(path)
		var previous_sim=Simulation.new()
		if not previous.is_empty() and previous_sim.restore(previous.simulation):
			if DirAccess.copy_absolute(final_absolute,backup_absolute)!=OK:
				_status.text=_tr("Backup failed. Previous save retained.","Falló la copia. Se conserva el guardado.")
				return false
	if DirAccess.rename_absolute(tmp_absolute,final_absolute)!=OK:
		_status.text=_tr("Save rename failed. Previous save retained.","Error al guardar. Se conserva el guardado.")
		return false
	_status.text="%s %d · %s %d"%[_tr("Saved slot","Guardado"),slot,_tr("day","día"),int(sim.day)]
	return true

func load_slot(slot: int) -> bool:
	if slot<1 or slot>3: return false
	var path:=_save_path(slot)
	var data:=_read_save(path)
	var candidate=Simulation.new()
	var recovered:=false
	if data.is_empty() or not candidate.restore(data.simulation):
		data=_read_save(path+".bak")
		candidate=Simulation.new()
		if data.is_empty() or not candidate.restore(data.simulation):
			_status.text=_tr("No valid save in slot ","No hay guardado válido en ranura ")+str(slot)
			return false
		recovered=true
	sim=candidate
	var selected: Variant=data.get("selected_id",0)
	selected_id=clampi(int(selected) if typeof(selected) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(selected)) else 0,0,sim.villagers.size()-1)
	view.set_simulation(sim)
	_refresh_roster()
	set_speed(0)
	_refresh()
	_status.text=(_tr("Recovered backup slot ","Copia recuperada " ) if recovered else _tr("Loaded slot ","Ranura cargada "))+str(slot)
	return true

func set_language(lang: String) -> void:
	if lang not in ["en","es"]: return
	language=lang
	_suppress_options=true
	for record in _translations:
		if is_instance_valid(record[0]):record[0].set("text",_tr(record[1],record[2]))
	for record in _translated_options:
		var button: OptionButton=record[0]
		for i in button.item_count:
			var item:=String(record[1][i])
			if item.begins_with("Slot "):
				button.set_item_text(i,item if language=="en" else "Ranura "+item.get_slice(" ",1))
			else:
				button.set_item_text(i,_tr(item))
	_language_button.text="ES" if language=="en" else "EN"
	view.language=language
	view.queue_redraw()
	_status.text=_tr("English interface","Interfaz en español · eventos en inglés")
	_refresh()
	_suppress_options=false
