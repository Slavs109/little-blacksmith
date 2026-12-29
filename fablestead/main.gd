extends Control
## Fablestead first playable prototype. Policy-driven native UI binds the
## deterministic sim; there is no separate UI-side economy or fictional data.
const Simulation := preload("res://sim/village_sim.gd")
const VillageView := preload("res://ui/village_view.gd")
const INK := Color("#263e35")
const MUTED := Color("#555c4b")
const PAPER := Color("#fbf4e4")
const PALE := Color("#f1e7ce")
const LEAF := Color("#355b43")
const GOLD := Color("#947044")
const WARN := Color("#914c39")
const MAX_SAVE_BYTES := 2*1024*1024
const RESOURCES := ["food","grain","wood","tools","coins"]
const TRADE_PRICES := {"food":2,"grain":2,"wood":3,"tools":5}
# Ethnographic ledger stamps: warm ink on distinct, muted paper stocks.
# Shapes are original CanvasItem drawings, not font-dependent emoji or new controls.
const RESOURCE_PAPERS := {
	"food":["#e7ead3","#496744"],
	"grain":["#f3e7c9","#76571f"],
	"wood":["#e9dfca","#795c3a"],
	"tools":["#e3e9e3","#506760"],
	"coins":["#f0e2c3","#76551f"]
}
const SPANISH := {
	"Food":"Comida","Grain":"Grano","Wood":"Madera","Tools":"Herramientas","Coins":"Monedas",
	"Spring":"Primavera","Summer":"Verano","Autumn":"Otoño","Winter":"Invierno",
	"Farmer":"Agricultor","Forager":"Recolector","Gatherer":"Recolector","Miller":"Molinero","Woodcutter":"Leñador","Artisan":"Artesano","Merchant":"Comerciante","Homemaker":"Cuidador","Child":"Niño","Elder":"Mayor",
	"Farming":"Cultivando","Foraging":"Recolectando","Gathering sticks":"Recolectando ramas","Milling grain":"Moliendo grano","Tending stores":"Cuidando reservas","Gathering wood":"Leñando","Crafting":"Fabricando","Trading":"Comerciando","Playing":"Jugando","At home":"En casa","Eating":"Comiendo","Sleeping":"Durmiendo","Recovering":"Recuperándose","Deceased":"Fallecido","Resting":"Descansando",
	"Mixed":"Mixta","Private":"Privada","Shared":"Comunitaria","Easy":"Fácil","Normal":"Normal","Hard":"Difícil",
	"Frugal":"Austera","Generous":"Generosa","Balanced":"Equilibrada","Household first":"Hogares primero","Civic investment":"Inversión cívica","Trade":"Comercio","People":"Población","Policies":"Políticas","Market":"Mercado","Build":"Obras","Goals":"Metas"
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
var _goal_button: Button
var _goal_progress: ProgressBar
var _goal_focus_id := ""
var _goal_ready := false
var _guide_hint: Label
var _guide_target: Dictionary={}
var _guide_mode:=""
var _build_support: Button
var _upgrade_support: Button
var _needs: Label
var _report_action: Button
var _report_target: Dictionary={}
var _chronicle: Label
var _budget: OptionButton
var _budget_info: Label
var _trade_hint: Label
var _reserve: Label
var _zoom_label: Label
var _build_list: OptionButton
var _build_title: Label
var _build_detail: Label
var _build_cost: Label
var _build_action: Button
var _selected_site_id := ""
var _selected_building_id := -1
var _upgrade_list: OptionButton
var _upgrade_title: Label
var _upgrade_detail: Label
var _upgrade_cost: Label
var _upgrade_action: Button
var _selected_upgrade_id := ""
var _goal_rows: VBoxContainer
var _goal_widgets := {}
var _dilemma_overlay: Control
var _dilemma_title: Label
var _dilemma_detail: Label
var _dilemma_expiry: Label
var _dilemma_choices: Array[Dictionary] = []
var _active_dilemma_id := ""
var _dilemma_resume_speed := 0
var _view_home: Button
var audio
var _settings_overlay: Control
var _settings_resume_speed:=0
var _audio_levels: Dictionary={"music":.40,"ambience":.55,"sfx":.70}
var _reduced_motion:=false
var _level_labels: Dictionary={}
var _motion_toggle: CheckButton
var _report: Label
var _event: Label
var _status: Label
var _language_button: Button
var _speed_buttons := {}
var _tab_buttons := {}
var _panels := {}
var _active_tab := "Build"
var _header_overlay: PanelContainer
var _goal_overlay: PanelContainer
var _zoom_overlay: PanelContainer
var _status_overlay: PanelContainer
var _dock_overlay: PanelContainer
var _inspector: PanelContainer
var _inspector_title: Label
var _inspector_close: Button
var _inspector_scroll: ScrollContainer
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
	if ResourceLoader.exists("res://audio/village_audio.gd"):
		var script=load("res://audio/village_audio.gd")
		if script!=null:
			audio=script.new()
			add_child(audio)
	_load_settings()
	_build_ui()
	view.reduced_motion=_reduced_motion
	_apply_audio_levels()
	sim=Simulation.new()
	sim.initialize(7,"mixed","normal",16)
	view.set_simulation(sim)
	_refresh_roster()
	# Founding is an intentional player-led opening. The player chooses their
	# first actual construction before time begins, rather than consuming stock
	# while reading the controls or leaving the phone unattended.
	set_speed(0)
	_close_inspector()
	_refresh()
	_status.text=_tr("Inspect a plot; only Build spends. Start time when ready.","Revisa parcelas; solo Construir gasta. Activa el tiempo cuando quieras.")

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
		t.set_color("font_disabled_color",typ,Color("#5f5f55"))
	for typ in ["Button","OptionButton"]:
		t.set_stylebox("normal",typ,_paper_button(PALE,Color("#b8a787")))
		t.set_stylebox("hover",typ,_paper_button(Color("#f7edd6"),GOLD))
		t.set_stylebox("pressed",typ,_paper_button(LEAF,Color("#263e35")))
		t.set_stylebox("hover_pressed",typ,_paper_button(Color("#42694d"),INK))
		t.set_stylebox("disabled",typ,_paper_button(Color("#e6e0d0"),Color("#cec6b4")))
		var focus:=_style(Color(0,0,0,0),Color("#795222"),7,1)
		focus.set_border_width_all(2)
		t.set_stylebox("focus",typ,focus)
		t.set_color("font_hover_pressed_color",typ,Color.WHITE)
		t.set_constant("h_separation",typ,6)
	# Important verbs are green ink, whereas navigation and secondary controls
	# remain light paper. Text contrasts are explicit for every native state.
	t.set_type_variation("LedgerAction",&"Button")
	for state: String in ["normal","hover","pressed","hover_pressed"]:
		var tint:=LEAF if state=="normal" else (Color("#42694d") if state=="hover" else INK)
		t.set_stylebox(state,"LedgerAction",_paper_button(tint,Color("#263e35")))
	for state: String in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		t.set_color(state,"LedgerAction",Color("#fff9ea"))
	t.set_color("font_disabled_color","LedgerAction",Color("#5f5f55"))
	var action_focus:=_style(Color(0,0,0,0),Color("#fff4d5"),7,1)
	action_focus.set_border_width_all(2)
	t.set_stylebox("focus","LedgerAction",action_focus)
	t.set_stylebox("panel","PanelContainer",_style(PAPER,Color("#cbbd9b"),11,10))
	var dividing_rule:=StyleBoxLine.new()
	dividing_rule.color=Color("#bbaa86")
	dividing_rule.thickness=1
	t.set_stylebox("separator","HSeparator",dividing_rule)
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

func _paper_button(fill:Color,border:Color)->StyleBoxFlat:
	var box:=_style(fill,border,7,8)
	# A lower paper edge gives depth without changing content margins, hitboxes
	# or native button geometry.
	box.border_width_bottom=2
	return box

func _resource_stamp(label:Label,key:String)->void:
	# Keep the existing amount text and both translations unobscured; if a
	# large amount consumes the available width, the ornament simply disappears.
	var measured:=label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
	if measured+28.0>label.size.x:return
	var ink:=Color(String(RESOURCE_PAPERS[key][1]))
	var at:=Vector2(label.size.x-11.0,label.size.y*.56)
	var points:=PackedVector2Array()
	match key:
		"food": # Apple with two lobes and leaf.
			label.draw_circle(at+Vector2(-3,1),5.5,ink)
			label.draw_circle(at+Vector2(3,1),5.5,ink)
			label.draw_line(at+Vector2(0,-4),at+Vector2(2,-10),ink,1.6,true)
			label.draw_colored_polygon(PackedVector2Array([at+Vector2(1,-6),at+Vector2(4,-10),at+Vector2(8,-9),at+Vector2(5,-5)]),ink)
		"grain": # Wheat ear.
			label.draw_line(at+Vector2(-4,9),at+Vector2(3,-10),ink,1.6,true)
			for i in range(3):
				var y:float=-7.0+i*5.0
				var x:float=2.0-i*1.7
				label.draw_colored_polygon(PackedVector2Array([at+Vector2(x,y+3),at+Vector2(x-6,y-2),at+Vector2(x-5,y+3)]),ink)
				label.draw_colored_polygon(PackedVector2Array([at+Vector2(x,y+2),at+Vector2(x+7,y-2),at+Vector2(x+5,y+3)]),ink)
		"wood": # Cross-cut timber with growth rings.
			label.draw_colored_polygon(PackedVector2Array([at+Vector2(-7,-6),at+Vector2(5,-9),at+Vector2(9,1),at+Vector2(-4,5)]),ink)
			label.draw_circle(at+Vector2(-4,1),6,ink)
			label.draw_arc(at+Vector2(-4,1),3.5,0.0,TAU,14,Color("#f3e7cd"),1,true)
			label.draw_arc(at+Vector2(-4,1),1.6,0.0,TAU,10,Color("#f3e7cd"),1,true)
		"tools": # Hammer with a flat peen.
			label.draw_line(at+Vector2(-6,8),at+Vector2(2,-4),ink,3.0,true)
			points=PackedVector2Array([Vector2(-5,-9),Vector2(8,-4),Vector2(5,2),Vector2(-8,-3)])
			for i in points.size():points[i]+=at
			label.draw_colored_polygon(points,ink)
		"coins": # Embossed coin, not a currency glyph.
			label.draw_circle(at+Vector2(3,3),7.5,ink)
			label.draw_circle(at+Vector2(-2,-2),8.5,Color("#f4e6c7"))
			label.draw_arc(at+Vector2(-2,-2),8.0,0.0,TAU,22,ink,1.8,true)
			label.draw_arc(at+Vector2(-2,-2),5.5,0.0,TAU,18,ink,1.0,true)
			label.draw_colored_polygon(PackedVector2Array([at+Vector2(-2,-5),at+Vector2(1,-2),at+Vector2(-2,1),at+Vector2(-5,-2)]),ink)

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
	var sheet:=_style(fill,border,10,pad)
	sheet.border_width_bottom=2
	sheet.shadow_color=Color(.22,.17,.10,.13)
	sheet.shadow_size=2
	sheet.shadow_offset=Vector2(0,2)
	p.add_theme_stylebox_override("panel",sheet)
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
	# Full-screen world surface, with bounded, opaque sibling controls. No
	# transparent full-screen input layer stands between map and gestures.
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	_build_map()
	_build_header()
	_build_hud()
	_build_footer()
	_build_sidebar()
	_build_new_overlay()
	_build_dilemma_overlay()
	_build_settings()
	resized.connect(_sync_overlay_layout)
	_sync_overlay_layout()
	_sync_overlay_layout.call_deferred()

func _safe_insets()->Vector4:
	# Desktop/test windows have normal inset margins; mobile cutouts may
	# occupy only one edge. Convert native Android safe area into logical canvas.
	var inset:=Vector4(10,10,10,10)
	if OS.get_name()!="Android":return inset
	var display_safe:=Rect2(DisplayServer.get_display_safe_area())
	var window_size:=Vector2(DisplayServer.window_get_size())
	if window_size.x<1.0 or window_size.y<1.0:return inset
	var local:=Rect2(display_safe.position-Vector2(DisplayServer.window_get_position()),display_safe.size).intersection(Rect2(Vector2.ZERO,window_size))
	if local.size.x<1.0 or local.size.y<1.0:return inset
	var scale:=size/window_size
	inset.x+=maxf(0.0,local.position.x*scale.x)
	inset.y+=maxf(0.0,local.position.y*scale.y)
	inset.z+=maxf(0.0,(window_size.x-local.end.x)*scale.x)
	inset.w+=maxf(0.0,(window_size.y-local.end.y)*scale.y)
	return inset

func _place_overlay(panel:Control,rect:Rect2)->void:
	panel.position=rect.position
	panel.size=rect.size

func _sync_overlay_layout()->void:
	if not is_instance_valid(_inspector):return
	var inset:=_safe_insets()
	var width:=maxf(600.0,size.x-inset.x-inset.z)
	var dock_h:=56.0
	var header_h:=64.0
	var right:=size.x-inset.z
	var bottom:=size.y-inset.w
	_place_overlay(_header_overlay,Rect2(inset.x,inset.y,width,header_h))
	var top:=_header_overlay.position.y+_header_overlay.size.y+8.0
	_place_overlay(_dock_overlay,Rect2(inset.x,bottom-dock_h,width,dock_h))
	var dock_y:=_dock_overlay.position.y
	_place_overlay(_goal_overlay,Rect2(inset.x,top,minf(370.0,width*.37),105.0))
	var zoom_y:=dock_y-54.0
	_place_overlay(_zoom_overlay,Rect2(right-266.0,zoom_y,266,46))
	_place_overlay(_status_overlay,Rect2(inset.x,dock_y-43.0,minf(580.0,width*.48),35))
	var inspector_width:=minf(374.0,width*.36)
	_place_overlay(_inspector,Rect2(right-inspector_width,top,inspector_width,maxf(160.0,zoom_y-top-8.0)))
	# Tell the map its unobscured camera target area without modifying scene,
	# projection, world positions or the user's current pan/zoom.
	var safe_right:=_inspector.position.x-8.0 if _inspector.visible else right
	var safe:=Rect2(inset.x,top,maxf(100.0,safe_right-inset.x),maxf(100.0,zoom_y-top))
	var occlusions:Array[Rect2]=[_goal_overlay.get_global_rect(),_status_overlay.get_global_rect(),_zoom_overlay.get_global_rect()]
	if view.has_method("set_safe_area"):view.set_safe_area(safe,occlusions)

func _build_header() -> void:
	var header:=_panel(Color("#fbf4e4"),Color("#ad9c79"),4)
	_header_overlay=header
	header.name="WorldHeader"
	header.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(header)
	var row:=_hbox(9)
	header.add_child(row)
	var brand:=_vbox(1)
	brand.custom_minimum_size.x=144
	row.add_child(brand)
	brand.add_child(_label("Fablestead",24,INK,true))
	var subtitle:=_label("",12,MUTED)
	_register(subtitle,"A VILLAGE CHRONICLE","CRÓNICA DE ALDEA")
	brand.add_child(subtitle)
	for resource: String in RESOURCES:
		var stock:Array=RESOURCE_PAPERS[resource]
		var card:=_panel(Color(String(stock[0])),Color("#c8b99a"),3)
		var edge:=card.get_theme_stylebox("panel") as StyleBoxFlat
		edge.border_color=Color(String(stock[1]))
		edge.border_width_bottom=2
		edge.shadow_size=0
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.custom_minimum_size.x=92
		row.add_child(card)
		var stack:=_vbox(0)
		card.add_child(stack)
		var tag:=_label("",15,Color(String(stock[1])))
		_register(tag,resource.capitalize())
		stack.add_child(tag)
		var n:=_label("0",22,INK,true)
		stack.add_child(n)
		n.draw.connect(_resource_stamp.bind(n,resource))
		_resource_values[resource]=n
	var date:=_panel(Color("#dce5cb"),Color("#9aab86"),4)
	date.custom_minimum_size.x=164
	row.add_child(date)
	var stack:=_vbox(1)
	date.add_child(stack)
	_date_label=_label("",20,INK,true)
	_date_sub=_label("",14,MUTED)
	stack.add_child(_date_label)
	stack.add_child(_date_sub)
	var speedrow:=_hbox(4)
	speedrow.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(speedrow)
	for rate: int in [0,1,4]:
		var b:=_button("II" if rate==0 else "%d×"%rate,"",47,44)
		b.toggle_mode=true
		b.tooltip_text=_tr("Pause","Pausa") if rate==0 else _tr("Time speed","Velocidad")+" "+str(rate)+"×"
		b.pressed.connect(set_speed.bind(rate))
		speedrow.add_child(b)
		_speed_buttons[rate]=b

func _build_map() -> void:
	view=VillageView.new()
	view.name="VillageView"
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter=Control.MOUSE_FILTER_STOP
	view.villager_selected.connect(select_villager)
	view.building_selected.connect(_select_building)
	view.site_selected.connect(_select_site)
	view.zoom_changed.connect(_zoom_indicator)
	add_child(view)

func _build_hud()->void:
	var goal_card:=_panel(Color("#f7efd8"),Color("#c7b99a"),7)
	_goal_overlay=goal_card
	goal_card.name="WorldObjective"
	goal_card.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(goal_card)
	var stack:=_vbox(2)
	goal_card.add_child(stack)
	var goalrow:=_hbox(5)
	stack.add_child(goalrow)
	_goal=_label("",16,LEAF,true)
	_goal.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_goal.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	goalrow.add_child(_goal)
	_goal_button=_button("Goals","Metas",74,44)
	_goal_button.name="QuickGoal"
	_goal_button.pressed.connect(_quick_goal)
	goalrow.add_child(_goal_button)
	_goal_progress=ProgressBar.new()
	_goal_progress.show_percentage=false
	_goal_progress.custom_minimum_size.y=6
	stack.add_child(_goal_progress)
	_guide_hint=_label("",14,MUTED)
	_guide_hint.name="NextStepHint"
	_guide_hint.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(_guide_hint)
	_map_status=_label("",14,LEAF)
	_map_status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(_map_status)

	var controls_card:=_panel(Color("#f7efd8"),Color("#c7b99a"),2)
	_zoom_overlay=controls_card
	controls_card.name="WorldCamera"
	controls_card.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(controls_card)
	var controls:=_hbox(4)
	controls_card.add_child(controls)
	var zoom_out:=_button("−","",44,44)
	zoom_out.name="ZoomOut"
	zoom_out.pressed.connect(func():view.zoom_by(1.0/1.22))
	controls.add_child(zoom_out)
	_zoom_label=_label("100%",15,INK)
	_zoom_label.custom_minimum_size.x=48
	_zoom_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_zoom_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	controls.add_child(_zoom_label)
	var zoom_in:=_button("+","",44,44)
	zoom_in.name="ZoomIn"
	zoom_in.pressed.connect(func():view.zoom_by(1.22))
	controls.add_child(zoom_in)
	_view_home=_button("Center","Centro",75,44)
	_view_home.pressed.connect(_focus_camp)
	controls.add_child(_view_home)

	_status_overlay=_panel(Color("#f7efd8"),Color("#c7b99a"),6)
	_status_overlay.name="WorldStatus"
	_status_overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(_status_overlay)
	_status=_label("",15,MUTED)
	_status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_status_overlay.add_child(_status)

func _build_sidebar() -> void:
	var side:=_panel()
	_inspector=side
	side.name="WorldInspector"
	side.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(side)
	var layout:=_vbox(8)
	side.add_child(layout)
	var title_row:=_hbox(5)
	layout.add_child(title_row)
	_inspector_title=_label("",21,INK,true)
	_inspector_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title_row.add_child(_inspector_title)
	_inspector_close=_button("×","",46,44)
	_inspector_close.name="CloseInspector"
	_inspector_close.tooltip_text=_tr("Close inspector","Cerrar panel")
	_inspector_close.pressed.connect(_close_inspector)
	title_row.add_child(_inspector_close)
	layout.add_child(HSeparator.new())
	var scroll:=ScrollContainer.new()
	scroll.name="GovernorScroll"
	_inspector_scroll=scroll
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	layout.add_child(scroll)
	var pages:=_vbox()
	pages.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(pages)
	var build:=_vbox(6)
	build.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pages.add_child(build)
	_panels.Build=build
	_build_construction(build)
	var goals:=_vbox(6)
	goals.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pages.add_child(goals)
	_panels.Goals=goals
	_section(goals,"Village report","Informe de aldea")
	_needs=_label("",16,INK,true)
	_needs.name="VillageNeeds"
	_needs.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	goals.add_child(_needs)
	_reserve=_label("",15,MUTED)
	_reserve.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	goals.add_child(_reserve)
	_report=_label("",15)
	_report.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	goals.add_child(_report)
	_event=_label("",14,MUTED)
	_event.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	goals.add_child(_event)
	_report_action=_button("Review supplies","Revisar suministros",0,44)
	_report_action.name="ReviewVillageNeed"
	_report_action.pressed.connect(_open_report_action)
	goals.add_child(_report_action)
	goals.add_child(HSeparator.new())
	_section(goals,"Village milestones","Metas de aldea")
	_goal_rows=_vbox(6)
	goals.add_child(_goal_rows)
	goals.add_child(HSeparator.new())
	_section(goals,"Recent chronicle","Crónica reciente")
	_chronicle=_label("",14,MUTED)
	_chronicle.name="VillageChronicle"
	_chronicle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	goals.add_child(_chronicle)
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
	for tab in _panels:_panels[tab].visible=(tab=="Build")
	_inspector.hide()

func _resource_phrase(cost: Dictionary,mark_missing:=false) -> String:
	var items:=PackedStringArray()
	for key in cost:
		var amount:=int(cost[key])
		var text:="%d %s"%[amount,_tr(String(key).capitalize()).to_lower()]
		if mark_missing and sim!=null and int(sim.resources.get(key,0))<amount:
			text+=" ("+_tr("short","faltan")+" "+str(amount-int(sim.resources.get(key,0)))+")"
		items.append(text)
	return " · ".join(items) if not items.is_empty() else _tr("No cost","Sin coste")

func _site_name(row: Dictionary) -> String:
	if language=="en":return String(row.get("title",row.get("id","Plot")))
	var kind:=String(row.get("type",""))
	var spanish:Dictionary={"house":"Casa","farm":"Campo","lumber":"Bosque","workshop":"Taller","market":"Mercado","granary":"Granero","mill":"Molino","road":"Camino","well":"Pozo","service":"Servicio","scout":"Explorar bosque"}
	var name:=String(spanish.get(kind,row.get("title","Parcela")))
	if kind=="house":name+=" "+str(int(String(row.get("id","house_0")).get_slice("_",1))+1)
	return name

func _site_detail(row: Dictionary) -> String:
	var original:=String(row.get("detail",""))
	if language=="en":return original
	var kind:=String(row.get("type",""))
	return String({"house":"Aloja una familia; protege a sus habitantes.","farm":"Produce comida y grano con trabajo real.","lumber":"Recoge madera para construcción y calefacción.","workshop":"Transforma madera en herramientas.","market":"Permite comercio y trabajo mercantil.","granary":"Protege reservas y reduce pérdidas.","mill":"Convierte grano en comida con molineros.","well":"Mejora la recuperación diaria de salud con agua limpia.","road":"Ambos tramos protegen las entregas de grano.","scout":"Envia suministros para descubrir un alijo del bosque una sola vez."}.get(kind,original+" (EN)"))

func _build_construction(v:VBoxContainer) -> void:
	_section(v,"Found & build","Fundación y obras")
	var note:=_label("",14,MUTED)
	_register(note,"Choose a planned plot. Build only after reviewing costs.","Elige una parcela. Revisa costes antes de construir.")
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	_build_list=OptionButton.new()
	_build_list.name="BuildPlots"
	_build_list.custom_minimum_size.y=42
	_build_list.item_selected.connect(func(index:int):
		var id:=String(_build_list.get_item_metadata(index))
		_select_site(id)
		_locate_site()
	)
	v.add_child(_build_list)
	_build_title=_label("",19,INK,true)
	_build_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_build_title)
	_build_detail=_label("",15,MUTED)
	_build_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_build_detail)
	_build_cost=_label("",15,INK)
	_build_cost.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_build_cost)
	var row:=_hbox(5)
	v.add_child(row)
	var locate:=_button("Locate","Localizar",90,42)
	locate.name="LocatePlot"
	locate.pressed.connect(_locate_site)
	row.add_child(locate)
	_build_action=_button("Build","Construir",0,42)
	_build_action.name="BuildSelectedPlot"
	_build_action.theme_type_variation=&"LedgerAction"
	_build_action.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_build_action.pressed.connect(_construct)
	row.add_child(_build_action)
	_build_support=_button("Review supplies","Revisar suministros",0,44)
	_build_support.name="ReviewBuildFunding"
	_build_support.pressed.connect(_open_build_support)
	v.add_child(_build_support)
	_build_support.hide()
	v.add_child(HSeparator.new())
	_section(v,"Settlement improvements","Mejoras de aldea")
	_upgrade_list=OptionButton.new()
	_upgrade_list.name="AvailableUpgrades"
	_upgrade_list.custom_minimum_size.y=42
	_upgrade_list.item_selected.connect(func(index:int):
		_selected_upgrade_id=String(_upgrade_list.get_item_metadata(index))
		_refresh_construction()
	)
	v.add_child(_upgrade_list)
	_upgrade_title=_label("",18,INK,true)
	_upgrade_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_upgrade_title)
	_upgrade_detail=_label("",15,MUTED)
	_upgrade_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_upgrade_detail)
	_upgrade_cost=_label("",15,INK)
	_upgrade_cost.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_upgrade_cost)
	_upgrade_action=_button("Upgrade","Mejorar",0,43)
	_upgrade_action.name="UpgradeSelectedBuilding"
	_upgrade_action.theme_type_variation=&"LedgerAction"
	_upgrade_action.pressed.connect(_buy_upgrade)
	v.add_child(_upgrade_action)
	_upgrade_support=_button("Review supplies","Revisar suministros",0,44)
	_upgrade_support.name="ReviewUpgradeRequirement"
	_upgrade_support.pressed.connect(_open_upgrade_support)
	v.add_child(_upgrade_support)
	_upgrade_support.hide()
	var chain:=_label("",14,MUTED)
	_register(chain,"Production: crop → grain → mill → food. Wood → workshop → tools.","Producción: cultivo → grano → molino → comida. Madera → taller → herramientas.")
	chain.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(chain)

func _current_site() -> Dictionary:
	if sim==null or not sim.has_method("build_options"):return {}
	for row:Dictionary in sim.build_options():
		if String(row.id)==_selected_site_id and not bool(row.get("built",false)):return row
	return {}

func _select_site(id:String) -> void:
	_selected_site_id=id
	_selected_building_id=-1
	view.selected_site=id
	view.selected_building=-1
	view.show_plots(true)
	_show_tab("Build")
	_refresh_construction()
	view.queue_redraw()

func _locate_site() -> void:
	var row:=_current_site()
	if not row.is_empty():
		view.focus_world(Vector2(float(row.x),float(row.y)),maxf(zoom_value(),.82))
		_status.text=_tr("Plot selected. Confirm Build to spend resources.","Parcela seleccionada. Confirma Construir para gastar recursos.")

func zoom_value()->float:
	return view.zoom if is_instance_valid(view) else 1.0

func _focus_camp()->void:
	if sim==null:return
	for b:Dictionary in sim.buildings:
		if b.type=="camp":
			view.focus_world(Vector2(float(b.x),float(b.y)),1.0)
			return
	view.focus_world(Vector2(6,4),1.0)

func _zoom_indicator(value:float)->void:
	if is_instance_valid(_zoom_label):_zoom_label.text="%d%%"%roundi(value*100.0)

func _construct() -> void:
	var row:=_current_site()
	if row.is_empty() or not bool(row.get("available",false)):
		_status.text=_tr("Plot or supplies unavailable.","Parcela o suministros no disponibles.")
		_sound("blocked")
		return
	var before:Dictionary=sim.resources.duplicate()
	if sim.build_site(String(row.id)):
		_status.text=_tr("Built: ","Construido: ")+_site_name(row)+" · "+_tr("Spent: ","Coste: ")+_resource_phrase(row.cost)
		if row.type=="scout":
			_status.text=_tr("Woodland surveyed: ","Bosque explorado: ")+_resource_phrase({"wood":maxi(0,int(sim.resources.wood)-int(before.wood)),"tools":maxi(0,int(sim.resources.tools)-int(before.tools))})
		_sound("build_stone" if row.type in ["road","well"] else ("reward" if row.type=="scout" else "build_wood"))
		for b:Dictionary in sim.buildings:
			if String(b.get("site_id",""))==String(row.id):
				_selected_building_id=int(b.id)
				_selected_upgrade_id=String(b.type) if b.type in ["workshop","market","granary"] else "building_%d"%int(b.id)
				view.selected_building=int(b.id)
				break
		_selected_site_id=""
		view.selected_site=""
		view.sync_sites()
		view.sync_people()
		_refresh()
	else:
		_status.text=_tr("Construction rejected. Resources unchanged.","Construcción rechazada. Recursos sin cambios.")
		_sound("blocked")
		_refresh_construction()

func _upgrade_name(row:Dictionary)->String:
	if language=="en":return String(row.get("title","Upgrade"))
	var key:=String(row.get("id",""))
	if String(row.get("type",""))=="house":return "Mejorar vivienda"
	if String(row.get("type",""))=="farm":return "Mejorar campo"
	return String({"granary":"Granero reforzado","workshop":"Banco de herrero","market":"Puesto comercial"}.get(key,row.get("title","Mejora")))

func _upgrade_detail_text(row:Dictionary)->String:
	var original:=String(row.get("detail",""))
	if language=="en":return original
	return String({"house":"Espacio para dos personas más, comodidad y protección del frío.","farm":"Los agricultores cosechan más comida y grano.","granary":"Protege cuatro días adicionales de comida contra pérdidas.","workshop":"Cada artesano fabrica una herramienta extra usando dos unidades de madera por herramienta.","market":"Exporta herramientas por una moneda extra cada una."}.get(String(row.get("type","")),original+" (EN)"))

func _current_upgrade()->Dictionary:
	if sim==null or not sim.has_method("upgrades"):return {}
	for row:Dictionary in sim.upgrades():
		if String(row.id)==_selected_upgrade_id:return row
	return {}

func _select_building(id:int)->void:
	if sim==null or id<0 or id>=sim.buildings.size():return
	_selected_building_id=id
	_selected_site_id=""
	view.selected_site=""
	view.selected_building=id
	_show_tab("Build")
	var upgrade:Dictionary=sim.building_upgrade(id) if sim.has_method("building_upgrade") else {}
	_selected_upgrade_id=String(upgrade.get("id",""))
	if _selected_upgrade_id=="" and sim.buildings[id].type in ["workshop","market","granary"]:
		_selected_upgrade_id=String(sim.buildings[id].type)
	_refresh_construction()
	view.queue_redraw()

func _buy_upgrade()->void:
	var row:=_current_upgrade()
	if row.is_empty() or not bool(row.get("available",false)):return
	if sim.buy_upgrade(String(row.id)):
		_status.text=_tr("Improved: ","Mejora: ")+_upgrade_name(row)+" · "+_tr("Spent: ","Coste: ")+_resource_phrase(row.cost)
		_sound("upgrade")
		view.queue_redraw()
		_refresh()
	else:
		_status.text=_tr("Improvement rejected. Resources unchanged.","Mejora rechazada. Recursos sin cambios.")
		_sound("blocked")
		_refresh_construction()

func _set_dynamic_options(control:OptionButton,rows:Array,selected:String,title_kind:String)->String:
	# Avoid recreating an open dropdown every simulation tick. Update labels and
	# choices only when list identity or desired display actually changes.
	var labels:=PackedStringArray()
	var ids:=PackedStringArray()
	for row:Dictionary in rows:
		ids.append(String(row.id))
		var title:=_site_name(row) if title_kind=="site" else _upgrade_name(row)
		if title_kind=="upgrade":title+=" · "+str(int(row.get("level",0)))+"/"+str(int(row.get("max_level",0)))
		labels.append(title)
	var same:=control.item_count==rows.size()
	if same:
		for i in rows.size():
			if String(control.get_item_metadata(i))!=ids[i] or control.get_item_text(i)!=labels[i]:same=false;break
	if not same:
		control.clear()
		for i in rows.size():
			control.add_item(labels[i])
			control.set_item_metadata(i,ids[i])
	if rows.is_empty():
		control.disabled=true
		return ""
	control.disabled=false
	var index:=ids.find(selected)
	if index<0:index=0
	if control.selected!=index:control.select(index)
	return ids[index]

func _shortfall(cost:Dictionary)->Dictionary:
	var result:Dictionary={}
	for key in cost:
		var missing:=maxi(0,int(cost[key])-int(sim.resources.get(key,0)))
		if missing>0:result[key]=missing
	return result

func _remaining_after(cost:Dictionary)->String:
	var remaining:Dictionary={}
	for key in cost:remaining[key]=maxi(0,int(sim.resources.get(key,0))-int(cost[key]))
	return _resource_phrase(remaining)

func _site_by_id(id:String)->Dictionary:
	for row:Dictionary in sim.build_options():
		if String(row.id)==id and not bool(row.get("built",false)):return row
	return {}

func _site_by_type(kind:String)->Dictionary:
	for row:Dictionary in sim.build_options():
		if String(row.type)==kind and not bool(row.get("built",false)):return row
	return {}

func _has_structure(kind:String)->bool:
	return sim.buildings.any(func(b):return String(b.type)==kind)

func _missing_upgrade_site(row:Dictionary)->Dictionary:
	var id:=String(row.get("id",""))
	if id not in ["granary","workshop","market"] or int(row.get("level",0))>=int(row.get("max_level",1)):return {}
	if id=="granary" and not bool(sim.founding):return {}
	if _has_structure(id):return {}
	return _site_by_type(id)

func _open_site(id:String)->void:
	if _site_by_id(id).is_empty():return
	_select_site(id)
	# Explicit guide/prerequisite navigation should show the selected project's
	# costs and Build control, even from a scrolled same-tab inspector.
	_inspector_scroll.scroll_vertical=0
	_locate_site()

func _open_market_review(resource:String,amount:int,buying:bool)->void:
	# Preselect an actual item/quantity from existing trade controls. This
	# merely opens the ledger; only Buy or Sell may change stocks.
	_show_tab("Market")
	_choose_metadata(_trade_resource,resource)
	var cap:=int(sim.resources.coins)/int(TRADE_PRICES[resource]) if buying else int(sim.resources[resource])
	var quantity:=1
	for q:int in [1,5,10]:
		if q<=amount and q<=cap:quantity=q
	_choose_metadata(_trade_quantity,quantity)
	_refresh_trade()
	_status.text=_tr("Review the trade. Confirm Buy or Sell to spend.","Revisa el intercambio. Confirma Comprar o Vender.")

func _open_shortfall(cost:Dictionary)->void:
	var missing:=_shortfall(cost)
	if missing.is_empty():return
	# If coin is the bottleneck, find existing tradeable stock not required
	# by this project, preferring tools/grain before essential food/timber.
	if missing.has("coins"):
		var living:=0
		for v:Dictionary in sim.villagers:living+=int(v.alive)
		for good:String in ["tools","grain","wood","food"]:
			var reserve:=0
			match good:
				"tools":reserve=ceili(float(living)/2.0)
				"wood":reserve=living
				"food":reserve=living*4
			var surplus:=int(sim.resources[good])-maxi(reserve,int(cost.get(good,0)))
			if surplus>0:
				var needed:=ceili(float(missing.coins)/float(int(TRADE_PRICES[good])-1))
				_open_market_review(good,mini(surplus,needed),false)
				_status.text=_tr("Review surplus for funding; no sale yet.","Revisa excedentes para financiar; aún no hay venta.")
				return
		_show_tab("Market")
		_status.text=_tr("No clear surplus. Review trade or gather first.","Sin excedente claro. Revisa comercio o recolecta.")
		return
	for good:String in ["wood","tools","food","grain"]:
		if missing.has(good):
			_open_market_review(good,int(missing[good]),true)
			return

func _open_build_support()->void:
	var row:=_current_site()
	if not row.is_empty():_open_shortfall(row.cost)

func _open_upgrade_support()->void:
	var row:=_current_upgrade()
	if row.is_empty():return
	var prerequisite:=_missing_upgrade_site(row)
	if not prerequisite.is_empty():_open_site(String(prerequisite.id))
	else:_open_shortfall(row.cost)

func _refresh_construction()->void:
	if sim==null or not is_instance_valid(_build_list):return
	var sites:Array=[]
	if sim.has_method("build_options"):
		for site:Dictionary in sim.build_options():
			if not bool(site.get("built",false)):sites.append(site)
	_selected_site_id=_set_dynamic_options(_build_list,sites,_selected_site_id,"site")
	var row:=_current_site()
	if row.is_empty():
		_build_title.text=_tr("No vacant planned plots","Sin parcelas disponibles")
		_build_detail.text=""
		_build_cost.text=""
		_build_action.disabled=true
		_build_support.hide()
	else:
		_build_title.text=_site_name(row)
		_build_detail.text=_site_detail(row)
		_build_cost.text=_tr("Cost: ","Coste: ")+_resource_phrase(row.get("cost",{}),true)
		_build_action.disabled=not bool(row.get("available",false))
		var short:=_shortfall(row.cost)
		if bool(row.available):
			_build_cost.text+="
"+_tr("After: ","Quedan: ")+_remaining_after(row.cost)
		_build_cost.add_theme_color_override("font_color",WARN if not short.is_empty() else INK)
		_build_support.visible=not short.is_empty()
		if _selected_building_id<0:view.selected_site=String(row.id)
	var upgrades:Array=[]
	if sim.has_method("upgrades"):
		upgrades=sim.upgrades()
	_selected_upgrade_id=_set_dynamic_options(_upgrade_list,upgrades,_selected_upgrade_id,"upgrade")
	var u:=_current_upgrade()
	if u.is_empty():
		_upgrade_title.text=_tr("Inspect a built structure","Inspecciona una estructura")
		_upgrade_detail.text=_tr("Construction unlocks meaningful improvements.","Construir desbloquea mejoras reales.")
		_upgrade_cost.text=""
		_upgrade_action.disabled=true
		_upgrade_support.hide()
	else:
		_upgrade_title.text=_upgrade_name(u)+" · "+_tr("Lv.","Nv.")+str(int(u.get("level",0)))+"/"+str(int(u.get("max_level",0)))
		_upgrade_detail.text=_upgrade_detail_text(u)
		var complete:=int(u.get("level",0))>=int(u.get("max_level",1))
		var prerequisite:=_missing_upgrade_site(u)
		var shortage:=_shortfall(u.cost)
		_upgrade_cost.text=_tr("Complete","Completa") if complete else _tr("Cost: ","Coste: ")+_resource_phrase(u.get("cost",{}),true)
		if not complete:
			if not prerequisite.is_empty():_upgrade_cost.text+="
"+_tr("First build: ","Construye primero: ")+_site_name(prerequisite)
			elif bool(u.available):_upgrade_cost.text+="
"+_tr("After: ","Quedan: ")+_remaining_after(u.cost)
		_upgrade_cost.add_theme_color_override("font_color",WARN if not complete and (not shortage.is_empty() or not prerequisite.is_empty()) else INK)
		_upgrade_support.visible=not complete and (not prerequisite.is_empty() or not shortage.is_empty())
		_upgrade_support.text=_tr("Locate prerequisite","Localizar requisito") if not prerequisite.is_empty() else _tr("Review supplies","Revisar suministros")
		_upgrade_action.disabled=not bool(u.get("available",false))

func _goal_name(row:Dictionary)->String:
	if language=="en":return String(row.get("title","Milestone"))
	return String({"reserve":"Llenar la despensa","improve":"Fortalecer la aldea","winter":"Sobrevivir al primer invierno"}.get(String(row.id),row.get("title","Meta")))

func _goal_detail(row:Dictionary)->String:
	if language=="en":return String(row.get("detail",""))
	return String({"reserve":"Almacena 8 días de comida pública.","improve":"Completa una mejora de la aldea.","winter":"Conserva al 80% de los habitantes originales durante el invierno."}.get(String(row.id),String(row.get("detail",""))+" (EN)"))

func _claim_goal(id:String)->void:
	var before:Dictionary=sim.resources.duplicate()
	if sim.has_method("claim_goal") and sim.claim_goal(id):
		var gain:Dictionary={}
		for key:String in RESOURCES:
			var amount:=int(sim.resources[key])-int(before[key])
			if amount>0:gain[key]=amount
		_status.text=_tr("Reward collected: ","Premio recogido: ")+_resource_phrase(gain)
		_sound("reward")
		_refresh()

func _quick_goal()->void:
	match _guide_mode:
		"site":_open_site(String(_guide_target.get("id","")))
		"fund":_open_shortfall(_guide_target.get("cost",{}))
		"start":
			_close_inspector()
			set_speed(1)
			_status.text=_tr("Village time started at 1×. Watch supplies.","Tiempo activo a 1×. Vigila las reservas.")
		_:
			if _goal_ready and _goal_focus_id!="":_claim_goal(_goal_focus_id)
			else:_show_tab("Goals")

func _founding_guide()->bool:
	if not bool(sim.founding):return false
	var stages:Array[String]=["house","farm","lumber","mill"]
	var completed:=0
	for kind:String in stages:
		completed+=int(_has_structure(kind))
	for i:int in stages.size():
		var kind:=stages[i]
		if _has_structure(kind):continue
		var row:=_site_by_type(kind)
		if row.is_empty():continue
		_goal_focus_id="founding_home" if kind=="house" else "founding_"+kind
		_goal_ready=false
		_guide_target=row
		_guide_mode="site" if bool(row.available) else "fund"
		var title:String=String({"house":_tr("First shelter","Primer refugio"),"farm":_tr("Grow food & grain","Cultiva comida y grano"),"lumber":_tr("Gather timber","Recoge madera"),"mill":_tr("Mill the grain","Muele el grano")}[kind])
		_goal.text="%d/4 · %s"%[i+1,title]
		_goal_progress.max_value=4
		_goal_progress.value=completed
		_goal_button.text=_tr("Build","Obras") if row.available else _tr("Fund","Fondos")
		_guide_hint.text=(_tr("Cost: ","Coste: ")+_resource_phrase(row.cost)) if row.available else (_tr("Need: ","Falta: ")+_resource_phrase(_shortfall(row.cost)))
		_guide_hint.add_theme_color_override("font_color",INK if row.available else WARN)
		return true
	# Start is explicit and offered only at first-day founding (not after any
	# subsequent user pause or a modal while time is progressing).
	if completed==4 and int(sim.day)==1 and float(sim.hour)<=8.01 and sim.last_report.is_empty() and speed==0:
		_guide_mode="start"
		_goal_focus_id="founding_time"
		_goal_ready=false
		_goal.text=_tr("4/4 · Starter village ready","4/4 · Aldea inicial lista")
		_goal_progress.max_value=4
		_goal_progress.value=4
		_goal_button.text=_tr("Start 1×","Inicio 1×")
		_guide_hint.text=_tr("Let workers produce supplies.","Deja trabajar a los habitantes.")
		return true
	return false

func _goal_widget(id:String)->Dictionary:
	if _goal_widgets.has(id):return _goal_widgets[id]
	var card:=_panel(Color("#ece5ce"),Color("#cabc97"),7)
	_goal_rows.add_child(card)
	var stack:=_vbox(3)
	card.add_child(stack)
	var title:=_label("",18,INK,true)
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(title)
	var detail:=_label("",14,MUTED)
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(detail)
	var progress:=ProgressBar.new()
	progress.show_percentage=false
	progress.custom_minimum_size.y=9
	stack.add_child(progress)
	var reward:=_label("",14,INK)
	reward.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(reward)
	var action:=Button.new()
	action.custom_minimum_size.y=38
	action.name="Claim_"+id
	action.theme_type_variation=&"LedgerAction"
	action.pressed.connect(_claim_goal.bind(id))
	stack.add_child(action)
	var row:={"card":card,"title":title,"detail":detail,"progress":progress,"reward":reward,"action":action}
	_goal_widgets[id]=row
	return row

func _refresh_goals()->void:
	if sim==null or not is_instance_valid(_goal_rows):return
	var goals:Array=sim.goals() if sim.has_method("goals") else []
	var active:Dictionary={}
	for g:Dictionary in goals:
		var w:=_goal_widget(String(g.id))
		w.title.text=_goal_name(g)+" · %d/%d"%[mini(int(g.current),int(g.target)),int(g.target)]
		w.detail.text=_goal_detail(g)
		w.progress.max_value=maxf(1.0,float(g.target))
		w.progress.value=float(g.current)
		w.reward.text=_tr("Reward: ","Premio: ")+_resource_phrase(g.get("reward",{}))
		w.action.text=_tr("Collected","Recogida") if bool(g.claimed) else (_tr("Claim reward","Recoger premio") if bool(g.complete) else _tr("In progress","En curso"))
		w.action.disabled=bool(g.claimed) or not bool(g.complete)
		if not bool(g.claimed) and (active.is_empty() or (bool(g.complete) and not bool(active.complete))):active=g
	_goal_ready=not active.is_empty() and bool(active.complete)
	_goal_focus_id=String(active.get("id",""))
	if active.is_empty():
		_goal.text=_tr("Milestones complete","Metas completadas") if not goals.is_empty() else _tr("Founding objective • Build a home","Objetivo inicial • Construir casa")
		_goal_progress.max_value=1
		_goal_progress.value=1 if not goals.is_empty() else 0
	else:
		_goal.text=_goal_name(active)+" · %d/%d"%[mini(int(active.current),int(active.target)),int(active.target)]
		_goal_progress.max_value=maxf(1.0,float(active.target))
		_goal_progress.value=float(active.current)
	_goal_button.text=_tr("Claim","Premio") if _goal_ready else _tr("Goals","Metas")
	_guide_mode=""
	_guide_target={}
	_guide_hint.add_theme_color_override("font_color",MUTED)
	_guide_hint.text=_tr("Claim the earned reward.","Recoge el premio ganado.") if _goal_ready else _tr("Review your village & milestones.","Revisa tu aldea y metas.")
	_goal_button.theme_type_variation=&"LedgerAction" if _goal_ready else &""
	if _founding_guide():
		_goal_button.theme_type_variation=&"LedgerAction" if _guide_mode in ["site","start"] else &""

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
	_section(v,"Civic budget","Presupuesto cívico")
	_budget=_option(["balanced","household","invest"],["Balanced","Household first","Civic investment"])
	_budget.name="BudgetPolicy"
	_budget.item_selected.connect(func(index:int):_policy("budget",String(_budget.get_item_metadata(index))))
	v.add_child(_budget)
	_budget_info=_label("",15,MUTED)
	_budget_info.name="BudgetExplanation"
	_budget_info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_budget_info)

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
	_trade_resource=_option(["food","grain","wood","tools"],["Food","Grain","Wood","Tools"])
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
	_trade_hint=_label("",15,MUTED)
	_trade_hint.name="TradeAffordability"
	_trade_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_trade_hint)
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

func _build_footer() -> void:
	var panel:=_panel(Color("#f7f0db"),Color("#c7b99a"),5)
	_dock_overlay=panel
	panel.name="WorldDock"
	panel.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(panel)
	var row:=_hbox(5)
	panel.add_child(row)
	for tab: String in ["Build","People","Policies","Market","Goals"]:
		var action:=_button(tab,"",78,44)
		action.name="Dock"+tab
		action.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		action.toggle_mode=true
		action.pressed.connect(_toggle_tab.bind(tab))
		row.add_child(action)
		_tab_buttons[tab]=action
	row.add_child(VSeparator.new())
	_slot=_option([1,2,3],["Slot 1","Slot 2","Slot 3"],90)
	row.add_child(_slot)
	var b:=_button("Save","Guardar",84,44)
	b.name="SaveButton"
	b.pressed.connect(func():save_slot(int(_slot.get_item_metadata(_slot.selected))))
	row.add_child(b)
	b=_button("Load","Cargar",84,44)
	b.name="LoadButton"
	b.pressed.connect(func():load_slot(int(_slot.get_item_metadata(_slot.selected))))
	row.add_child(b)
	b=_button("New seed","Nueva semilla",120,44)
	b.name="NewSeedButton"
	b.pressed.connect(_show_new)
	row.add_child(b)
	var settings:=_button("Settings","Ajustes",84,44)
	settings.name="SettingsButton"
	settings.pressed.connect(_show_settings)
	row.add_child(settings)
	_language_button=_button("ES","",46,44)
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
	confirm.theme_type_variation=&"LedgerAction"
	confirm.pressed.connect(_confirm_new)
	row.add_child(confirm)
	_new_overlay.hide()

func _notification(what:int)->void:
	# Simulation pause does not mute feedback or the paper-craft ambience;
	# native application lifecycle pause does.
	if what==NOTIFICATION_APPLICATION_PAUSED and is_instance_valid(audio) and audio.has_method("set_paused"):audio.set_paused(true)
	elif what==NOTIFICATION_APPLICATION_RESUMED and is_instance_valid(audio) and audio.has_method("set_paused"):audio.set_paused(false)

func _sound(cue:String)->void:
	if is_instance_valid(audio) and audio.has_method("play"):audio.play(StringName(cue))

func _load_settings()->void:
	var config:=ConfigFile.new()
	if config.load("user://fablestead_settings.cfg")==OK:
		for key in _audio_levels:
			var v:Variant=config.get_value("audio",key,_audio_levels[key])
			if typeof(v) in [TYPE_FLOAT,TYPE_INT] and is_finite(float(v)):_audio_levels[key]=clampf(float(v),0,1)
		_reduced_motion=bool(config.get_value("access","reduced_motion",false))

func _save_settings()->void:
	var config:=ConfigFile.new()
	for key in _audio_levels:config.set_value("audio",key,_audio_levels[key])
	config.set_value("access","reduced_motion",_reduced_motion)
	config.save("user://fablestead_settings.cfg")

func _apply_audio_levels()->void:
	if is_instance_valid(audio) and audio.has_method("set_levels"):
		audio.set_levels(float(_audio_levels.music),float(_audio_levels.ambience),float(_audio_levels.sfx))

func _build_settings()->void:
	_settings_overlay=Control.new()
	_settings_overlay.name="VillageSettings"
	_settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(_settings_overlay)
	var shade:=ColorRect.new()
	shade.color=Color(.12,.23,.18,.65)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.add_child(shade)
	var center:=CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.add_child(center)
	var panel:=_panel(PAPER,GOLD,18)
	panel.custom_minimum_size.x=460
	center.add_child(panel)
	var stack:=_vbox(10)
	panel.add_child(stack)
	_section(stack,"Sound & accessibility","Sonido y accesibilidad")
	var names:={"music":["Music","Música"],"ambience":["Ambience","Ambiente"],"sfx":["Effects","Efectos"]}
	for category:String in ["music","ambience","sfx"]:
		var row:=_hbox()
		stack.add_child(row)
		var l:=_label("",18)
		_register(l,names[category][0],names[category][1])
		l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var value:=_label("%d%%"%roundi(float(_audio_levels[category])*100),18,INK,true)
		row.add_child(value)
		_level_labels[category]=value
		var slider:=HSlider.new()
		slider.name="Volume_"+category
		slider.min_value=0
		slider.max_value=1
		slider.step=.05
		slider.value=_audio_levels[category]
		slider.custom_minimum_size.y=36
		slider.editable=is_instance_valid(audio)
		slider.value_changed.connect(func(v:float):
			_audio_levels[category]=v
			_level_labels[category].text="%d%%"%roundi(v*100)
			_apply_audio_levels()
		)
		stack.add_child(slider)
	if not is_instance_valid(audio):
		var note:=_label("",14,WARN)
		_register(note,"Audio module unavailable in this source build.","Módulo de sonido no disponible en esta versión.")
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		stack.add_child(note)
	_motion_toggle=CheckButton.new()
	_register(_motion_toggle,"Reduced decorative motion","Reducir animación decorativa")
	_motion_toggle.button_pressed=_reduced_motion
	_motion_toggle.custom_minimum_size.y=40
	_motion_toggle.toggled.connect(func(enabled:bool):
		_reduced_motion=enabled
		view.reduced_motion=enabled
		view.queue_redraw()
	)
	stack.add_child(_motion_toggle)
	var close:=_button("Done","Listo",0,44)
	close.theme_type_variation=&"LedgerAction"
	close.pressed.connect(_close_settings)
	stack.add_child(close)
	_settings_overlay.hide()

func _show_settings()->void:
	_settings_resume_speed=speed
	set_speed(0)
	_settings_overlay.show()

func _close_settings()->void:
	_save_settings()
	_settings_overlay.hide()
	set_speed(_settings_resume_speed)

func _build_dilemma_overlay()->void:
	_dilemma_overlay=Control.new()
	_dilemma_overlay.name="VillageDilemma"
	_dilemma_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dilemma_overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(_dilemma_overlay)
	var shade:=ColorRect.new()
	shade.color=Color(.12,.23,.18,.65)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dilemma_overlay.add_child(shade)
	var center:=CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dilemma_overlay.add_child(center)
	var panel:=_panel(PAPER,GOLD,18)
	panel.custom_minimum_size.x=760
	center.add_child(panel)
	var stack:=_vbox(8)
	panel.add_child(stack)
	var kicker:=_label("",14,MUTED)
	_register(kicker,"VILLAGE DECISION · TIME PAUSED","DECISIÓN DE ALDEA · TIEMPO EN PAUSA")
	stack.add_child(kicker)
	_dilemma_title=_label("",28,INK,true)
	_dilemma_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_dilemma_title)
	_dilemma_detail=_label("",17,MUTED)
	_dilemma_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_dilemma_detail)
	_dilemma_expiry=_label("",15,LEAF)
	stack.add_child(_dilemma_expiry)
	var cards:=_hbox(7)
	stack.add_child(cards)
	for i in 3:
		var card:=_panel(PALE,Color("#c7b99a"),9)
		card.custom_minimum_size.x=225
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cards.add_child(card)
		var column:=_vbox(7)
		card.add_child(column)
		var label:=_label("",18,INK,true)
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		column.add_child(label)
		var detail:=_label("",16,MUTED)
		detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		detail.size_flags_vertical=Control.SIZE_EXPAND_FILL
		column.add_child(detail)
		var cost:=_label("",15,INK)
		cost.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		column.add_child(cost)
		var button:=Button.new()
		button.custom_minimum_size.y=44
		button.pressed.connect(_resolve_dilemma.bind(i))
		column.add_child(button)
		_dilemma_choices.append({"card":card,"label":label,"detail":detail,"cost":cost,"button":button,"id":""})
	_dilemma_overlay.hide()

func _refresh_dilemma()->void:
	if sim==null or not is_instance_valid(_dilemma_overlay) or not sim.has_method("dilemma"):return
	var event:Dictionary=sim.dilemma()
	if event.is_empty():
		_active_dilemma_id=""
		_dilemma_overlay.hide()
		return
	if _new_overlay.visible:return
	var id:=String(event.get("id",""))+":"+str(event.get("day",sim.day))
	if id!=_active_dilemma_id or not _dilemma_overlay.visible:
		_active_dilemma_id=id
		_dilemma_resume_speed=speed
		set_speed(0)
		_dilemma_overlay.show()
		_sound("event")
	_dilemma_title.text=String(event.get("title","Village event"))+(" (EN)" if language=="es" else "")
	_dilemma_detail.text=String(event.get("detail",""))
	_dilemma_expiry.text=_tr("Decide by day ","Decide antes del día ")+str(int(event.get("expires_day",sim.day)))+_tr(" · No automatic choice"," · Sin elección automática")
	var choices:Array=event.get("choices",[])
	for i in _dilemma_choices.size():
		var w:Dictionary=_dilemma_choices[i]
		w.card.visible=i<choices.size()
		if i>=choices.size():continue
		var c:Dictionary=choices[i]
		w.id=String(c.id)
		w.label.text=String(c.get("label",""))
		w.detail.text=String(c.get("detail",""))
		w.cost.text=_tr("Cost: ","Coste: ")+_resource_phrase(c.get("cost",{}),true)
		w.button.text=_tr("Decline","Rechazar") if w.id=="decline" else _tr("Choose","Elegir")
		w.button.disabled=not bool(c.get("available",false))

func _resolve_dilemma(index:int)->void:
	if index<0 or index>=_dilemma_choices.size():return
	var w:Dictionary=_dilemma_choices[index]
	if not w.button.disabled and sim.has_method("resolve_dilemma") and sim.resolve_dilemma(String(w.id)):
		_dilemma_overlay.hide()
		_active_dilemma_id=""
		set_speed(_dilemma_resume_speed)
		_status.text=_tr("Village decision enacted.","Decisión de aldea aplicada.")
		_sound("tap")
		_refresh()
	else:
		_refresh_dilemma()

func set_speed(rate: int) -> void:
	if rate not in [0,1,4]: return
	speed=rate
	if is_instance_valid(view): view.time_speed=rate
	for r in _speed_buttons:
		_speed_buttons[r].set_pressed_no_signal(r==rate)
	_tick_clock=0.0
	_refresh_clock()
	if sim!=null and is_instance_valid(_goal_rows):_refresh_goals()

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
		# Actual new residents and construction outcomes update native views.
		_refresh_roster()
		view.sync_sites()
	view.sync_people()
	_refresh()

func _toggle_tab(name:String)->void:
	if _inspector.visible and _active_tab==name:_close_inspector()
	else:_show_tab(name)

func _close_inspector()->void:
	if not is_instance_valid(_inspector):return
	_inspector.hide()
	for tab in _tab_buttons:_tab_buttons[tab].set_pressed_no_signal(false)
	# The existing real planned sites remain available to inspect directly.
	if is_instance_valid(view):view.show_plots(true)
	_sync_overlay_layout()

func _show_tab(name: String) -> void:
	if not _panels.has(name): return
	var changed:=name!=_active_tab or not _inspector.visible
	_active_tab=name
	_inspector.show()
	_inspector_title.text=_tr(name)
	for tab in _panels:
		_panels[tab].visible=(tab==name)
		_tab_buttons[tab].set_pressed_no_signal(tab==name)
	if changed:_inspector_scroll.scroll_vertical=0
	if is_instance_valid(view):view.show_plots(name=="Build")
	_sync_overlay_layout()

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
		_resource_values[resource].text=str(int(sim.resources.get(resource,0)))
	_refresh_clock()
	if is_instance_valid(audio) and audio.has_method("set_environment"):
		audio.set_environment(clampf(sin((float(sim.hour)-6.0)*PI/12.0),0,1))
	var population:=0
	for v: Dictionary in sim.villagers:
		population+=int(bool(v.alive))
	var housed:=0
	for hh:Dictionary in sim.households:
		if int(hh.get("home",-1))>=0:housed+=1
	_map_status.text="%d %s · %d/%d %s"%[population,_tr("residents","habitantes"),housed,sim.households.size(),_tr("housed families","familias alojadas")]
	_refresh_village_report(population,housed)
	_refresh_selected()
	_refresh_policy()
	_refresh_trade()
	_refresh_construction()
	_refresh_goals()
	_refresh_dilemma()

func _refresh_village_report(population:int,housed:int)->void:
	var severe:=0
	var health_sum:=0
	for person:Dictionary in sim.villagers:
		if bool(person.alive):
			severe+=int(int(person.hunger)>=65)
			health_sum+=int(person.health)
	_needs.text=_tr("Wellbeing · %d%% avg health · %d high hunger","Bienestar · %d%% salud media · %d hambre alta")%[roundi(float(health_sum)/maxi(1,population)),severe]
	_needs.add_theme_color_override("font_color",WARN if severe>0 else INK)
	var target:=population*Simulation.SEASON_LENGTH
	_reserve.text=_tr("Public food %d/%d winter target · Wood %d","Comida pública %d/%d meta invernal · Madera %d")%[int(sim.resources.food),target,int(sim.resources.wood)]
	_reserve.text+="
"+_tr("≈%d normal-ration days; public stock only.","≈%d días de ración normal; solo reserva pública.")%floori(float(sim.resources.food)/maxi(1,population))
	var report:Dictionary=sim.last_report
	if report.is_empty():
		_report.text=_tr("Daily ledger appears after the first day. Workers gather and produce while time runs.","El informe diario aparece tras el primer día. Los trabajadores recolectan y producen con el tiempo activo.")
	else:
		var changes:Dictionary=report.get("change",{})
		_report.text=_tr("Day %d · Food made %d · Meals %d · Spoiled %d
Net food %+d · Grain %+d · Wood %+d
Tools %+d · Coins %+d
Milled %d · Grain loss %d · No meal %d","Día %d · Comida producida %d · Raciones %d · Perdida %d
Comida neta %+d · Grano %+d · Madera %+d
Herramientas %+d · Monedas %+d
Molido %d · Grano perdido %d · Sin ración %d")%[int(report.day),int(report.get("food_produced",0)),int(report.get("meals",0)),int(report.get("food_spoiled",0)),int(changes.get("food",0)),int(changes.get("grain",0)),int(changes.get("wood",0)),int(changes.get("tools",0)),int(changes.get("coins",0)),int(report.get("grain_milled",0)),int(report.get("grain_transport_loss",0)),int(report.get("hungry",0))]
		if report.has("treasury_reserve"):
			_report.text+="
"+_tr("Budget reserve %d · pay withheld %d (%d workers)
Due to reserve: %d coins","Reserva presup. %d · salario retenido %d (%d trabajadores)
Por reserva: %d monedas")%[int(report.get("treasury_reserve",0)),int(report.get("wages_withheld",0)),int(report.get("unpaid_workers",0)),int(report.get("reserve_withheld",0))]
	if sim.events.is_empty():
		_event.text=""
		_chronicle.text=_tr("No events recorded.","Sin eventos registrados.")
	else:
		var event:Dictionary=sim.events[-1]
		_event.text=(_tr("Event","Evento (EN)")+ " · "+String(event.title)+": "+String(event.detail))
		var entries:=PackedStringArray()
		var first:=maxi(0,sim.events.size()-6)
		for idx:int in range(sim.events.size()-1,first-1,-1):
			var e:Dictionary=sim.events[idx]
			entries.append(_tr("Day %d","Día %d")%int(e.day)+" · "+String(e.title)+"
"+String(e.detail))
		_chronicle.text=(_tr("Recent events","Eventos recientes (EN)"))+"
"+("

".join(entries))
	# One nonspending next action based on actual public stocks and needs.
	_report_target={}
	_report_action.visible=true
	var action_site:Dictionary={}
	if (severe>0 or int(sim.resources.food)<population) and population>0:
		action_site=_site_by_type("farm")
		if action_site.is_empty():
			_report_action.text=_tr("Review food trade","Revisar compra de comida")
			_report_target={"kind":"market","resource":"food","amount":maxi(1,population-int(sim.resources.food))}
	elif bool(report.get("cold",false)) or int(sim.resources.wood)<maxi(1,population/3):
		action_site=_site_by_type("lumber")
		if action_site.is_empty():
			_report_action.text=_tr("Review timber trade","Revisar compra de madera")
			_report_target={"kind":"market","resource":"wood","amount":maxi(1,population-int(sim.resources.wood))}
	elif int(report.get("grain_transport_loss",0))>0:
		action_site=_site_by_type("road")
	elif housed<sim.households.size():
		action_site=_site_by_type("house")
	if not action_site.is_empty():
		_report_action.text=_tr("Inspect: ","Revisar: ")+_site_name(action_site)
		_report_target={"kind":"site","id":String(action_site.id)}
	_report_action.visible=not _report_target.is_empty()

func _open_report_action()->void:
	match String(_report_target.get("kind","")):
		"site":_open_site(String(_report_target.id))
		"market":_open_market_review(String(_report_target.resource),int(_report_target.amount),true)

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
	var housing:=_tr("Camp • Unhoused","Campamento • Sin vivienda") if int(hh.get("home",-1))<0 else _tr("Home","Hogar")+" "+str(int(hh.id)+1)
	_resident_household.text="%s · %s\n%d %s · %d %s · %s %d%%"%[housing,", ".join(residents),int(hh.coins),_tr("coins","monedas"),int(hh.food),_tr("food","comida"),_tr("bond","vínculo"),int(hh.bond)]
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
	var policy:String=sim.budget_policy() if sim.has_method("budget_policy") else String(sim.policies.get("budget","household"))
	_choose_metadata(_budget,policy)
	var supported:bool=sim.has_method("treasury_reserve") and bool(sim.founding) and String(sim.economy)!="shared"
	_budget.disabled=not supported
	if not supported:
		_budget_info.text=_tr("No reserve rule in this economy or legacy settlement.","Sin regla de reserva en esta economía o aldea antigua.")
	else:
		var reserve:int=sim.treasury_reserve()
		_budget_info.text=_tr("Protects %d coins from automatic wages and buybacks, not your building or trade costs.","Protege %d monedas de salarios y recompras automáticas, no de tus obras o comercio.")%reserve
		if policy=="household":_budget_info.text+=" "+_tr("No protected reserve; families paid first.","Sin reserva protegida; primero los hogares.")
		else:_budget_info.text+=" "+_tr("Withheld pay can reduce workers’ happiness.","Retener salarios puede reducir la felicidad.")
		_budget_info.text+="
"+_tr("Reserve per resident: household 0, balanced 1, invest 2.","Reserva por habitante: hogares 0, equilibrada 1, inversión 2.")

func _policy(key: String,value: Variant) -> void:
	if _suppress_options or sim==null: return
	if sim.set_policy(key,value):
		_status.text=_tr("Policy updated. Applies to the daily economy.","Política actualizada. Se aplica a la economía diaria.")
	_refresh_policy()

func _refresh_trade() -> void:
	if sim==null: return
	var resource:=String(_trade_resource.get_item_metadata(_trade_resource.selected))
	var count:=int(_trade_quantity.get_item_metadata(_trade_quantity.selected))
	var price:=int(TRADE_PRICES[resource])
	_trade_info.text="%s: %d\n%s %d → %d %s\n%s %d → %d %s"%[_tr("Stock","Existencias"),int(sim.resources[resource]),_tr("Buy","Comprar"),count,price*count,_tr("coins","monedas"),_tr("Sell","Vender"),count,(price-1)*count,_tr("coins","monedas")]
	var coins:=int(sim.resources.coins)
	var stock:=int(sim.resources[resource])
	var stock_full:=stock+count>Simulation.MAX_RESOURCE
	var coin_full:=coins+(price-1)*count>Simulation.MAX_RESOURCE
	_buy.disabled=coins<price*count or stock_full
	_sell.disabled=stock<count or coin_full
	if stock_full:_trade_hint.text=_tr("Stock limit reached.","Límite de existencias.")
	else:_trade_hint.text=_tr("After buy: %d coins","Tras compra: %d monedas")%(coins-price*count) if not _buy.disabled else _tr("Buy short: %d coins","Faltan para comprar: %d monedas")%(price*count-coins)
	_trade_hint.text+=" · "
	if coin_full:_trade_hint.text+=_tr("Coin limit reached.","Límite de monedas.")
	else:_trade_hint.text+=_tr("After sell: %d coins","Tras venta: %d monedas")%(coins+(price-1)*count) if not _sell.disabled else _tr("Sell short: %d units","Faltan para vender: %d unidades")%(count-stock)
	_trade_hint.add_theme_color_override("font_color",WARN if _buy.disabled and _sell.disabled else MUTED)

func _trade(buy: bool) -> void:
	var resource:=String(_trade_resource.get_item_metadata(_trade_resource.selected))
	var count:=int(_trade_quantity.get_item_metadata(_trade_quantity.selected))
	if sim.trade(resource,count if buy else -count):
		_status.text="%s %d %s."%[_tr("Bought","Compraste") if buy else _tr("Sold","Vendiste"),count,_tr(resource.capitalize()).to_lower()]
		_sound("trade")
	else:
		_status.text=_tr("Trade could not be completed.","No se pudo completar el comercio.")
		_sound("blocked")
	_refresh()

func _show_new() -> void:
	if _dilemma_overlay.visible:return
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
	set_speed(0)

func new_settlement(world_seed: int,economy: String,difficulty: String) -> void:
	var candidate=Simulation.new()
	candidate.initialize(world_seed,economy,difficulty,16)
	sim=candidate
	selected_id=0
	_selected_site_id=""
	_selected_building_id=-1
	_selected_upgrade_id=""
	_active_dilemma_id=""
	_dilemma_overlay.hide()
	_active_tab="Build"
	_close_inspector()
	view.set_simulation(sim)
	_refresh_roster()
	set_speed(0)
	_refresh()
	_status.text=_tr("New founding camp · Seed ","Campamento inicial · Semilla ")+str(world_seed)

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
	_selected_site_id=""
	_selected_building_id=-1
	_selected_upgrade_id=""
	_active_dilemma_id=""
	_dilemma_overlay.hide()
	var selected: Variant=data.get("selected_id",0)
	selected_id=clampi(int(selected) if typeof(selected) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(selected)) else 0,0,sim.villagers.size()-1)
	_close_inspector()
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
	_inspector_title.text=_tr(_active_tab)
	_inspector_close.tooltip_text=_tr("Close inspector","Cerrar panel")
	for rate in _speed_buttons:
		_speed_buttons[rate].tooltip_text=_tr("Pause","Pausa") if rate==0 else _tr("Time speed","Velocidad")+" "+str(rate)+"×"
	_sync_overlay_layout()
	view.language=language
	view.queue_redraw()
	_status.text=_tr("English interface","Interfaz en español · eventos en inglés")
	_refresh()
	_suppress_options=false
