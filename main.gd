extends Control
## Fresh standalone village-builder HUD. World simulation is authoritative.
## Map input selects only. A separate explicit button performs paid placement.

const WorldSim = preload("res://sim/world_sim.gd")
const WorldView = preload("res://ui/world_view.gd")
const Feedback = preload("res://audio/village_feedback.gd")
const Ambient = preload("res://audio/ambience.gd")
const ConfirmModal=preload("res://ui/confirm_modal.gd")
const NIGHT := Color("#17251e")
const SURFACE := Color("#28392e")
const RAISED := Color("#35483b")
const CREAM := Color("#f8ecd5")
const SILVER := Color("#c4d3c3")
const BRASS := Color("#e4c98e")
const VERDANT := Color("#385d43")
const EMBER := Color("#68523a")
const WARNING := Color("#ffbe9e")
const LINE := Color("#0f1b14")
const SAVE_FILE := "user://settlement_rebuild_v1.json"
const AUTOSAVE_FILE := "user://settlement_autosave_v1.json"
const AUTO_INTERVAL := 12
const MAX_SAVE_BYTES := 2*1024*1024
const GOODS := ["food","wood","stone","grain","coins"]
const GOOD_NAMES := {"food":["Food","Comida"],"wood":["Wood","Madera"],"stone":["Stone","Piedra"],"grain":["Grain","Grano"],"coins":["Coins","Monedas"]}
const STOCK_TINT := {"food":"#2e302a","wood":"#2d352b","stone":"#2e3832","grain":"#303429","coins":"#33362b"}
const STOCK_LIGHT := {"food":"#ffc7b1","wood":"#eec69c","stone":"#c4e2ef","grain":"#ffe1a4","coins":"#ffdf8a"}
const NO_CELL := Vector2i(-1,-1)
const ES_DATA := {
	"camp":"Campamento","house":"Casa","farm":"Granja","lumber":"Aserradero","woodlot":"Bosque","quarry":"Cantera",
	"mill":"Molino","bakery":"Panadería","storehouse":"Almacén","guard_post":"Puesto de guardia","granary":"Granero","market":"Mercado","warehouse":"Almacén","storage":"Almacén","road":"Camino",
	"idle":"Descansa","walking":"En camino","working":"Trabaja","building":"Construye","sleeping":"Duerme","eating":"Come","gathering":"Recolecta",
	"guarding":"Guardia","Guarding":"Guardia","Intercepting":"Intercepta","Farming":"Cultiva","Baking":"Hornea","Resting":"Descansa","Mining":"Extrae","Trading":"Comercia","Deceased":"Fallecido","Idle":"Descansa","Walking":"En camino","Working":"Trabaja","Building":"Construye","Sleeping":"Duerme","Eating":"Come","Gathering":"Recolecta","builder":"Constructor","forager":"Recolector","farmer":"Agricultor","miner":"Minero","woodcutter":"Leñador"
}

var sim
var world
var feedback
var ambient
var _ambient_enabled:=true
var _ambient_toggle:Button
var _muted:=false
var _reduced_motion:=false
var _motion_toggle:Button
var _finished_before:Dictionary={}
var _alerted_day:=-1
var _sound_toggle:Button
var _cancel_action:Button
var _relief_action:Button
var _confirm_dialog:Control
var _confirm_action:Callable
var _confirm_scrim:ColorRect
var _confirm_speed:=0
var _message_en:="";var _message_es:=""
var _last_auto_snapshot:Dictionary={}
var _last_auto_elapsed:int=0
var _auto_blocked:=false
var _initialized:=false
var _last_raid_day:=-1
var lang := "en"
var speed := 0
var _before_settings := 0
var _paint_clock := 0.0
var _selected_cell := NO_CELL
var _selected_type := ""
var _selected_building := -1
var _drawer_mode := ""
var _font:Font
var _bold:Font
var _serif:Font
var _clock_status:Label
var _building_icons:Dictionary={}
var _icons:Dictionary={}
var _translation_records:Array=[]
var _stocks:Dictionary={}
var _speed_buttons:Dictionary={}
var _catalog_buttons:Dictionary={}
var _nav_buttons:Dictionary={}
var _header:PanelContainer
var _goal_card:PanelContainer
var _dock:PanelContainer
var _camera_card:PanelContainer
var _notification_card:PanelContainer
var _drawer:PanelContainer
var _drawer_title:Label
var _scroll:ScrollContainer
var _pages:Dictionary={}
var _date:Label
var _day_bar:ProgressBar
var _goal_title:Label
var _goal_detail:Label
var _goal_progress:ProgressBar
var _goal_action:Button
var _threat_line:Label
var _watch_action:Button
var _message:Label
var _zoom:Label
var _build_name:Label
var _build_description:Label
var _build_quote:Label
var _build_site:Label
var _place_action:Button
var _build_footer:VBoxContainer
var _footer_quote:Label
var _inspect_name:Label
var _inspect_info:Label
var _inspect_progress:ProgressBar
var _upgrade_info:Label
var _upgrade_action:Button
var _people_text:Label
var _policy_buttons:Dictionary={}
var _policy_description:Label
var _policy_forecast:Label
var _policy_actual:Label
var _economy_header:Label
var _economy_lines:Label
var _economy_warning:Label
var _contract_detail:Label
var _contract_action:Button
var _overview_text:Label
var _event_text:Label
var _settings:Control
var _settings_message:Label
var _settings_language:Button
var _seed_input:LineEdit
var _difficulty:OptionButton

func _ready()->void:
	_font=load("res://assets/fonts/Lato-Regular.ttf") as Font if ResourceLoader.exists("res://assets/fonts/Lato-Regular.ttf") else ThemeDB.fallback_font
	var bold:=FontVariation.new()
	bold.base_font=_font
	bold.variation_embolden=.65
	_bold=bold
	_serif=load("res://assets/fonts/Lora-Bold.ttf") as Font if ResourceLoader.exists("res://assets/fonts/Lora-Bold.ttf") else _bold
	_make_icons()
	_make_building_icons()
	theme=_create_theme()
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	sim=WorldSim.new()
	sim.initialize(7)
	var startup_message:=""
	var previous=_read_world(AUTOSAVE_FILE)
	var primary_valid:bool=previous!=null
	if previous==null:previous=_read_world(AUTOSAVE_FILE+".bak")
	if previous==null:previous=_read_world(SAVE_FILE)
	if previous==null:previous=_read_world(SAVE_FILE+".bak")
	if previous!=null:
		sim=previous
		startup_message="resume"
	elif FileAccess.file_exists(AUTOSAVE_FILE) or FileAccess.file_exists(AUTOSAVE_FILE+".bak") or FileAccess.file_exists(SAVE_FILE) or FileAccess.file_exists(SAVE_FILE+".bak"):
		_auto_blocked=true
		startup_message="invalid"
	feedback=Feedback.new()
	add_child(feedback)
	var preferences:=ConfigFile.new()
	if preferences.load("user://rebuild_audio.cfg")==OK:
		_muted=bool(preferences.get_value("feedback","muted",false))
		_reduced_motion=bool(preferences.get_value("feedback","reduced_motion",false))
		_ambient_enabled=bool(preferences.get_value("feedback","ambient_enabled",true))
		var saved_language:=String(preferences.get_value("feedback","language","en"))
		if saved_language in ["en","es"]:lang=saved_language
	feedback.set_muted(_muted)
	ambient=Ambient.new()
	ambient.enabled=_ambient_enabled
	add_child(ambient)
	_record_finishes(false)
	_build_scene()
	world.set_world(sim)
	world.reduced_motion=_reduced_motion
	set_speed(0)
	_refresh_catalog()
	_layout()
	_refresh()
	_initialized=true
	_last_raid_day=int(sim.last_raid.get("day",-1))
	_last_auto_elapsed=int(sim.elapsed)
	if startup_message=="resume":
		_say_localized("Settlement resumed. Press 1× to continue.","Aldea recuperada. Pulsa 1× para continuar.")
		if primary_valid:_last_auto_snapshot=sim.snapshot()
		else:_autosave(true)
	elif startup_message=="invalid":
		_say_localized("Saved world unreadable; new world needs explicit confirmation.","Guardado ilegible; confirma un mundo nuevo.")
	else:
		_say_localized("Paused: choose Build, then press 1× to start work.","Pausa: elige Obras y pulsa 1× para trabajar.")
	resized.connect(_layout)
	_layout.call_deferred()

func tr_text(en:String,es:String)->String:
	return es if lang=="es" else en

func _translated_in(key:String,locale:String)->String:
	var pair:Array=GOOD_NAMES.get(key,[key.capitalize(),String(ES_DATA.get(key,key.capitalize()))])
	return String(pair[1] if locale=="es" else pair[0])

func translated(key:String)->String:
	return _translated_in(key,lang)

func text_for(node:Control,en:String,es:String)->void:
	_translation_records.append([node,en,es])
	node.set("text",tr_text(en,es))

func _font_label(text:String="",size_px:int=16,color:Color=CREAM,strong:bool=false)->Label:
	var label:=Label.new()
	label.text=text
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",size_px)
	label.add_theme_color_override("font_color",color)
	if strong:label.add_theme_font_override("font",_serif if size_px>=19 else _bold)
	return label

func _wrapped(parent:Node,text:String="",size_px:int=16,color:Color=SILVER,strong:bool=false)->Label:
	var label:=_font_label(text,size_px,color,strong)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _button(en:String,es:String,minimum:Vector2=Vector2(90,46),primary:bool=false)->Button:
	var button:=Button.new()
	text_for(button,en,es)
	button.custom_minimum_size=minimum
	button.focus_mode=Control.FOCUS_ALL
	if primary:button.theme_type_variation=&"Action"
	return button

func _column(gap:int=6)->VBoxContainer:
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",gap)
	return box

func _row(gap:int=6)->HBoxContainer:
	var box:=HBoxContainer.new()
	box.add_theme_constant_override("separation",gap)
	return box

func _box(fill:Color,border:Color,pad:int=8,radius:int=5,lower:int=1)->StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=border
	style.set_border_width_all(1)
	style.border_width_bottom=lower
	style.set_corner_radius_all(radius)
	for edge:int in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:style.set_content_margin(edge,pad)
	return style

func _raised(fill:Color,border:Color)->StyleBoxFlat:
	var style:=_box(fill,border,7,4,1)
	style.shadow_size=1
	style.shadow_offset=Vector2(0,1)
	style.shadow_color=Color(.025,.045,.03,.28)
	return style

func _create_theme()->Theme:
	var t:=Theme.new()
	t.default_font=_font
	t.default_font_size=18
	t.set_font("font","Button",_bold)
	for typ:String in ["Button","OptionButton","LineEdit","Label","ProgressBar"]:
		for key:String in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:t.set_color(key,typ,CREAM)
		t.set_color("font_disabled_color",typ,Color("#a8b1a5"))
	for typ:String in ["Button","OptionButton"]:
		t.set_stylebox("normal",typ,_raised(RAISED,LINE))
		t.set_stylebox("hover",typ,_raised(Color("#455c45"),BRASS))
		t.set_stylebox("pressed",typ,_raised(EMBER,Color("#352b1b")))
		t.set_stylebox("hover_pressed",typ,_raised(Color("#796044"),Color("#352b1b")))
		t.set_stylebox("disabled",typ,_raised(Color("#29352d"),LINE))
		var focus:=_box(Color.TRANSPARENT,BRASS,1,5,2)
		focus.set_border_width_all(2)
		t.set_stylebox("focus",typ,focus)
		t.set_constant("h_separation",typ,7)
	t.set_type_variation("Action",&"Button")
	t.set_stylebox("normal","Action",_raised(VERDANT,Color("#263d2b")))
	t.set_stylebox("hover","Action",_raised(Color("#537451"),BRASS))
	t.set_stylebox("pressed","Action",_raised(Color("#314b32"),Color("#263d2b")))
	t.set_stylebox("hover_pressed","Action",_raised(Color("#3e6040"),Color("#263d2b")))
	t.set_type_variation("CatalogCard",&"Button")
	t.set_stylebox("normal","CatalogCard",_box(Color("#304135"),Color("#52624d"),6,5,1))
	t.set_stylebox("hover","CatalogCard",_box(Color("#3e523f"),BRASS,6,5,1))
	t.set_stylebox("pressed","CatalogCard",_box(Color("#584b35"),BRASS,6,5,2))
	t.set_stylebox("hover_pressed","CatalogCard",_box(Color("#65533c"),BRASS,6,5,2))
	t.set_stylebox("panel","PanelContainer",_box(SURFACE,LINE,10))
	t.set_stylebox("separator","HSeparator",_box(Color("#756644"),Color("#756644"),0,0,0))
	t.set_stylebox("background","ProgressBar",_box(NIGHT,Color("#52644e"),0,4,1))
	t.set_stylebox("fill","ProgressBar",_box(Color("#acc28b"),Color("#6c8b57"),0,4,1))
	t.set_stylebox("panel","PopupMenu",_box(SURFACE,BRASS,7,9,2))
	t.set_stylebox("hover","PopupMenu",_box(RAISED,Color("#a5b3a1"),4,5,1))
	t.set_color("font_color","PopupMenu",CREAM)
	t.set_color("font_hover_color","PopupMenu",CREAM)
	t.set_font_size("font_size","PopupMenu",20)
	t.set_constant("v_separation","PopupMenu",12)
	t.set_stylebox("normal","LineEdit",_box(NIGHT,Color("#899f80"),8,8,1))
	t.set_stylebox("focus","LineEdit",_box(Color.TRANSPARENT,BRASS,1,8,2))
	t.set_color("caret_color","LineEdit",BRASS)
	t.set_color("font_placeholder_color","LineEdit",SILVER)
	for typ:String in ["VScrollBar","HScrollBar"]:
		t.set_stylebox("scroll",typ,_box(NIGHT,LINE,4,4,1))
		t.set_stylebox("grabber",typ,_box(Color("#879a78"),LINE,4,4,1))
		t.set_stylebox("grabber_highlight",typ,_box(BRASS,LINE,4,4,1))
		t.set_stylebox("grabber_pressed",typ,_box(BRASS,LINE,4,4,1))
	return t

func _panel(fill:Color=NIGHT,border:Color=Color("#a98955"),margin:int=9)->PanelContainer:
	var panel:=PanelContainer.new()
	var frame:=_box(fill,border,margin,6,1)
	frame.set_border_width_all(1)
	frame.border_width_bottom=2
	frame.shadow_color=Color(.025,.045,.03,.4)
	frame.shadow_size=4
	frame.shadow_offset=Vector2(0,2)
	panel.add_theme_stylebox_override("panel",frame)
	panel.mouse_filter=Control.MOUSE_FILTER_STOP
	return panel

func _icon(svg_body:String,size_px:int=24)->ImageTexture:
	var image:=Image.new()
	var svg:="<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 24 24'>%s</svg>"%[size_px,size_px,svg_body]
	if image.load_svg_from_string(svg,2.0)!=OK:return null
	image.resize(size_px,size_px,Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)

func _make_icons()->void:
	# Original authored geometric badges, not imported or traced commercial art.
	var data:Dictionary={
		"food":"<path d='M12 7C8 3 3 8 5 14s4 7 7 4c3 3 6 2 7-4s-3-11-7-7Z' fill='#e6825d' stroke='#713a32' stroke-width='1.4'/><path d='M12 7V4m0 2c2-4 6-4 8-3-2 4-5 5-8 3Z' fill='#93d176' stroke='#42633d' stroke-width='1.1'/><path d='M7 9l-1 4' stroke='#ffdbac' stroke-width='2' stroke-linecap='round'/>",
		"wood":"<path d='m7 6 12-3 4 11-12 6Z' fill='#ae6f45' stroke='#654530' stroke-width='1'/><path d='m10 7 10-3m-7 8 7-2' stroke='#e3b571' stroke-width='1.5'/><ellipse cx='8' cy='13.5' rx='5.5' ry='6.5' transform='rotate(-24 8 13.5)' fill='#ebbc78' stroke='#684a34' stroke-width='1.5'/><ellipse cx='8' cy='13.5' rx='3.4' ry='3.8' transform='rotate(-24 8 13.5)' fill='none' stroke='#a87346' stroke-width='1.2'/>",
		"stone":"<path d='m2 15 4-9 9-3 6 6 1 9-10 4-9-4Z' fill='#8eaab9' stroke='#4e6979' stroke-width='1.5'/><path d='m6 6 9-3 6 6-8 3Z' fill='#c4d9dc'/><path d='m13 12 9-3 0 9-10 4Z' fill='#6b8c9d'/>",
		"grain":"<path d='M6 22 15 3' stroke='#cfa049' stroke-width='2.1'/><g fill='#f6d17e' stroke='#9a7034' stroke-width='.7'><path d='M13 9Q4 4 8 12l4 1Z'/><path d='M11 14Q3 10 6 17l4 0Z'/><path d='M14 9Q21 3 19 10l-6 3Z'/><path d='M11 15Q20 10 18 17l-8 2Z'/></g>",
		"coins":"<ellipse cx='14.5' cy='15.5' rx='7.5' ry='5.6' fill='#ae783b' stroke='#67431f' stroke-width='1.3'/><circle cx='10' cy='10' r='7.6' fill='#edb652' stroke='#946028' stroke-width='1.4'/><circle cx='10' cy='10' r='5.2' fill='#ffdf8f' stroke='#b37b32' stroke-width='1'/><path d='m10 6 3 4-3 4-3-4Z' fill='#ad7432'/>",
		"build":"<path d='m2 10 10-8 10 8-2 0v12h-5v-7H9v7H4V10Z' fill='#e8bd7a' stroke='#15293a' stroke-width='1.4'/><path d='m3 10 9-8 9 8' fill='none' stroke='#fff0c0' stroke-width='1.4'/>",
		"people":"<circle cx='8' cy='7' r='4' fill='#ffda9b'/><circle cx='17' cy='8' r='3.7' fill='#a6d6d5'/><path d='M2 22v-5q0-6 6-6t6 6v5Zm13-9q6 0 6 6v3h-6Z' fill='#d5a56a' stroke='#18354a' stroke-width='1'/>",
		"overview":"<path d='M3 3h18v19H3Z' fill='#e8c484' stroke='#1b3245' stroke-width='1.4'/><path d='M7 8h10m-10 5h10m-10 5h6' stroke='#685232' stroke-width='1.7' stroke-linecap='round'/>",
		"gear":"<path d='m9 2 5 0 1 3 4 1 3 4-2 3 1 4-3 4-4-1-3 2-4-3-4 0-2-5 2-3-1-4 4-3 3 1Z' fill='#9bb8c5' stroke='#233a4f' stroke-width='1.2'/><circle cx='12' cy='12' r='4' fill='#253d52'/>"
	}
	for key:String in data:_icons[key]=_icon(String(data[key]),24)

func _make_building_icons()->void:
	# Use real native model thumbnails where an authored building exists. Other
	# resource activities receive distinct original symbolic illustrations.
	for kind:String in ["house","farm","bakery","guard_post","lumber","quarry","market","storehouse"]:
		var path:="res://assets/lookdev/"+kind+".png"
		if ResourceLoader.exists(path):_building_icons[kind]=load(path)
	var fallback:={"lumber":_icons.wood,"quarry":_icons.stone,
		"storehouse":_icon("<path d='M3 7 12 3l9 4v14H3Z' fill='#a58a58' stroke='#342c1c'/><path d='M6 10h12v11H6z' fill='#5b4830'/><path d='M6 15h12M12 10v11' stroke='#dbc08b' stroke-width='1.4'/>",48),
		"market":_icon("<path d='M2 10 5 3h14l3 7Z' fill='#d0ac73' stroke='#4f4030'/><path d='M4 10v13m16-13v13M4 18h16' stroke='#a89269' stroke-width='2'/><path d='M7 3v7m5-7v7m5-7v7' stroke='#8a6750' stroke-width='1.6'/>",48)}
	for kind in fallback:
		if not _building_icons.has(kind):_building_icons[kind]=fallback[kind]

func _rule(parent:Node)->void:
	var line:=HSeparator.new()
	line.add_theme_constant_override("separation",3)
	parent.add_child(line)

func _catalog_caption(item:Dictionary)->String:
	var kind:=String(item.type)
	var short_names:={"guard_post":"Guardia","lumber":"Madera","storehouse":"Almacén"}
	var title:=String(short_names.get(kind,translated(kind))) if lang=="es" else String(item.title)
	var costs:=PackedStringArray()
	for k:String in GOODS:
		if int(item.cost.get(k,0))>0:
			var unit:=String({"wood":tr_text("W","M"),"stone":tr_text("S","P"),"food":tr_text("F","C"),"grain":"G","coins":"¢"}[k])
			costs.append("%d%s"%[int(item.cost[k]),unit])
	return title+"\n"+" · ".join(costs)

func _build_scene()->void:
	world=WorldView.new()
	world.name="World"
	world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(world)
	world.cell_selected.connect(_cell_selected)
	world.building_selected.connect(_building_selected)
	world.zoom_changed.connect(func(value:float):_zoom.text="%d%%"%roundi(value*100))
	_build_header()
	_build_goal()
	_build_dock()
	_build_camera()
	_notification_card=_panel(NIGHT,Color("#78866f"),6)
	_notification_card.name="ActionMessage"
	add_child(_notification_card)
	_message=_font_label("",15,SILVER)
	_message.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_message.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_notification_card.add_child(_message)
	_build_drawer()
	_build_settings()

func _build_header()->void:
	_header=_panel(NIGHT,Color("#8a7651"),4)
	_header.name="Treasury"
	add_child(_header)
	var row:=_row(7)
	_header.add_child(row)
	var brand:=_column(0)
	brand.custom_minimum_size.x=130
	row.add_child(brand)
	brand.add_child(_font_label("Fablestead",23,BRASS,true))
	var sub:=_font_label("",13,SILVER)
	text_for(sub,"FOUND A KINGDOM","NACE UN REINO")
	brand.add_child(sub)
	for key:String in GOODS:
		var badge:=_panel(Color(STOCK_TINT[key]),Color(STOCK_LIGHT[key]),4)
		badge.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		badge.custom_minimum_size.x=105
		row.add_child(badge)
		var pair:=_row(5)
		badge.add_child(pair)
		var icon:=TextureRect.new()
		icon.custom_minimum_size=Vector2(30,30)
		icon.texture=_icons[key]
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
		pair.add_child(icon)
		var stack:=_column(0)
		stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		pair.add_child(stack)
		var tag:=_font_label("",14,Color(STOCK_LIGHT[key]))
		var names:Array=GOOD_NAMES[key]
		text_for(tag,String(names[0]),String(names[1]))
		stack.add_child(tag)
		var value:=_font_label("0",20,CREAM,true)
		stack.add_child(value)
		_stocks[key]=value
	var time:=_panel(Color("#354737"),Color("#889b72"),4)
	time.custom_minimum_size.x=108
	row.add_child(time)
	var timing:=_column(1)
	time.add_child(timing)
	_date=_font_label("",17,CREAM,true)
	timing.add_child(_date)
	_clock_status=_font_label("",12,SILVER)
	timing.add_child(_clock_status)
	_day_bar=ProgressBar.new()
	_day_bar.show_percentage=false
	_day_bar.custom_minimum_size.y=6
	_day_bar.max_value=60.0
	timing.add_child(_day_bar)
	var rate_row:=_row(4)
	rate_row.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(rate_row)
	for rate:int in [0,1,3]:
		var b:=_button("Ⅱ" if rate==0 else "%d×"%rate,"Ⅱ" if rate==0 else "%d×"%rate,Vector2(44,44))
		b.name="Speed%d"%rate
		b.toggle_mode=true
		b.pressed.connect(set_speed.bind(rate))
		rate_row.add_child(b)
		_speed_buttons[rate]=b

func _build_goal()->void:
	_goal_card=_panel(NIGHT,Color("#9b8558"),8)
	_goal_card.name="CurrentGoal"
	add_child(_goal_card)
	var col:=_column(3)
	_goal_card.add_child(col)
	var upper:=_row(4)
	col.add_child(upper)
	_goal_title=_font_label("",19,BRASS,true)
	_goal_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_goal_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	upper.add_child(_goal_title)
	_goal_action=_button("Plan","Planear",Vector2(79,44),true)
	_goal_action.name="GoalPlan"
	_goal_action.pressed.connect(_open_objective)
	upper.add_child(_goal_action)
	_goal_progress=ProgressBar.new()
	_goal_progress.show_percentage=false
	_goal_progress.custom_minimum_size.y=7
	col.add_child(_goal_progress)
	_goal_detail=_font_label("",15,SILVER)
	_goal_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_goal_detail)
	var threat_row:=_row(5)
	col.add_child(threat_row)
	_threat_line=_font_label("",14,WARNING,true)
	_threat_line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_threat_line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	threat_row.add_child(_threat_line)
	_watch_action=_button("Watch","Guardia",Vector2(76,44))
	_watch_action.name="ReviewDefense"
	_watch_action.pressed.connect(_review_defense)
	threat_row.add_child(_watch_action)

func _build_dock()->void:
	_dock=_panel(NIGHT,Color("#9b8558"),5)
	_dock.name="VillageDock"
	add_child(_dock)
	var row:=_row(6)
	_dock.add_child(row)
	for config:Array in [["build","Build","Obras"],["people","People","Población"],["overview","Village","Aldea"],["gear","Settings","Ajustes"]]:
		var key:=String(config[0])
		var b:=_button(String(config[1]),String(config[2]),Vector2(124,49),key=="build")
		b.icon=_icons[key]
		b.add_theme_constant_override("icon_max_width",24)
		b.name="Dock"+key.capitalize()
		b.toggle_mode=key!="gear"
		b.pressed.connect(_dock_press.bind(key))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(b)
		_nav_buttons[key]=b

func _build_camera()->void:
	_camera_card=_panel(NIGHT,Color("#78866f"),4)
	_camera_card.name="WorldCamera"
	add_child(_camera_card)
	var row:=_row(4)
	_camera_card.add_child(row)
	for direction:int in [-1,1]:
		var b:=_button("−" if direction<0 else "+","−" if direction<0 else "+",Vector2(44,44))
		b.name="ZoomOut" if direction<0 else "ZoomIn"
		b.pressed.connect(func():world.zoom_by(.82 if direction<0 else 1.22))
		row.add_child(b)
		if direction==-1:
			_zoom=_font_label("100%",15,CREAM,true)
			_zoom.custom_minimum_size.x=45
			_zoom.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(_zoom)
	var center:=_button("Center","Centro",Vector2(76,44))
	center.name="CenterWorld"
	center.pressed.connect(func():world.reset_camera())
	row.add_child(center)

func _build_drawer()->void:
	_drawer=_panel(SURFACE,Color("#9b8558"),10)
	_drawer.name="ContextDrawer"
	add_child(_drawer)
	var outer:=_column(8)
	_drawer.add_child(outer)
	var heading:=_row(4)
	outer.add_child(heading)
	_drawer_title=_font_label("",24,BRASS,true)
	_drawer_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(_drawer_title)
	var close:=_button("×","×",Vector2(46,44))
	close.name="CloseDrawer"
	close.pressed.connect(_close_drawer)
	heading.add_child(close)
	_rule(outer)
	_scroll=ScrollContainer.new()
	_scroll.name="ContextScroll"
	_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus=true
	outer.add_child(_scroll)
	var pages:=_column(8)
	pages.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_scroll.add_child(pages)
	var build:=_column(8)
	pages.add_child(build)
	_pages.build=build
	var hint:=_wrapped(build)
	text_for(hint,"Select a plan, tap an open tile, then confirm the cost.","Elige un plano, toca una casilla libre y confirma el coste.")
	var grid:=GridContainer.new()
	grid.name="BuildingCatalog"
	grid.columns=2
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	build.add_child(grid)
	for item:Dictionary in sim.catalog():
		var type:=String(item.type)
		var b:=_button(String(item.title),translated(type),Vector2(136,66))
		b.name="Catalog_"+type
		b.theme_type_variation=&"CatalogCard"
		b.icon=_building_icons.get(type)
		b.expand_icon=true
		b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_constant_override("icon_max_width",45)
		b.add_theme_font_size_override("font_size",15)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.toggle_mode=true
		b.pressed.connect(_select_type.bind(type))
		grid.add_child(b)
		_catalog_buttons[type]=b
	_rule(build)
	_build_name=_wrapped(build,"",22,BRASS,true)
	_build_description=_wrapped(build,"",16,SILVER)
	_build_quote=_wrapped(build,"",17,CREAM,true)
	_build_site=_wrapped(build,"",15,SILVER)
	_build_footer=_column(4)
	outer.add_child(_build_footer)
	_rule(_build_footer)
	_footer_quote=_wrapped(_build_footer,"",15,BRASS,true)
	_place_action=_button("Place building","Construir",Vector2(0,48),true)
	_place_action.name="ConfirmPlacement"
	_place_action.pressed.connect(_place_selected)
	_build_footer.add_child(_place_action)
	_build_footer.hide()
	var inspect:=_column(8)
	pages.add_child(inspect)
	_pages.inspect=inspect
	_inspect_name=_wrapped(inspect,"",22,BRASS,true)
	_inspect_info=_wrapped(inspect,"",17,CREAM)
	_inspect_progress=ProgressBar.new()
	_inspect_progress.show_percentage=false
	_inspect_progress.custom_minimum_size.y=10
	inspect.add_child(_inspect_progress)
	_upgrade_info=_wrapped(inspect,"",16,SILVER)
	_upgrade_action=_button("Upgrade","Mejorar",Vector2(0,48),true)
	_upgrade_action.name="ConfirmUpgrade"
	_upgrade_action.pressed.connect(_upgrade_selected)
	inspect.add_child(_upgrade_action)
	_cancel_action=_button("Cancel construction","Cancelar obra",Vector2(0,48))
	_cancel_action.name="CancelConstruction"
	_cancel_action.pressed.connect(_confirm_cancel)
	inspect.add_child(_cancel_action)
	var people:=_column(7)
	pages.add_child(people)
	_pages.people=people
	var population_banner:=_row(7)
	people.add_child(population_banner)
	var population_icon:=TextureRect.new()
	population_icon.texture=_icons.people
	population_icon.custom_minimum_size=Vector2(32,32)
	population_icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	population_icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	population_banner.add_child(population_icon)
	var population_title:=_font_label("",20,BRASS,true)
	text_for(population_title,"Village households","Hogares de aldea")
	population_banner.add_child(population_title)
	_rule(people)
	var council_title:=_wrapped(people,"",20,BRASS,true)
	text_for(council_title,"Council work orders","Prioridades del consejo")
	var options:=_row(4)
	people.add_child(options)
	var labels={"balanced":["Balanced","Equilibrio"],"provisions":["Food first","Comida"],"materials":["Materials","Materiales"]}
	for value:String in WorldSim.LABOUR_POLICIES:
		var pair:Array=labels[value]
		var button:=_button(pair[0],pair[1],Vector2(88,48))
		button.name="Policy_"+value
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.toggle_mode=true
		button.pressed.connect(_choose_labour_policy.bind(value))
		options.add_child(button)
		_policy_buttons[value]=button
	_policy_description=_wrapped(people,"",15,SILVER)
	_policy_forecast=_wrapped(people,"",16,CREAM)
	_policy_actual=_wrapped(people,"",15,SILVER)
	_rule(people)
	_people_text=_wrapped(people,"",17,CREAM)
	var overview:=_column(7)
	pages.add_child(overview)
	_pages.overview=overview
	_relief_action=_button("Request emergency supplies","Solicitar suministros",Vector2(0,48),true)
	_relief_action.name="EmergencySupplies"
	_relief_action.pressed.connect(_request_relief)
	overview.add_child(_relief_action)
	var economy_title:=_wrapped(overview,"",20,BRASS,true)
	text_for(economy_title,"Supply ledger","Registro de recursos")
	_economy_header=_wrapped(overview,"",15,SILVER)
	_economy_lines=_wrapped(overview,"",16,CREAM)
	_economy_warning=_wrapped(overview,"",15,CREAM)
	_rule(overview)
	var contract_title:=_wrapped(overview,"",20,BRASS,true)
	text_for(contract_title,"Market commission","Encargo de mercado")
	_contract_detail=_wrapped(overview,"",15,SILVER)
	_contract_action=_button("Dispatch supplies","Enviar suministros",Vector2(0,48),true)
	_contract_action.name="SupplyContract"
	_contract_action.pressed.connect(_dispatch_contract)
	overview.add_child(_contract_action)
	_rule(overview)
	var village_summary:=_wrapped(overview,"",20,BRASS,true)
	text_for(village_summary,"Settlement status","Estado de la aldea")
	_overview_text=_wrapped(overview,"",17,CREAM)
	_rule(overview)
	var section:=_font_label("",20,BRASS,true)
	text_for(section,"Recent events","Eventos recientes")
	overview.add_child(section)
	_event_text=_wrapped(overview,"",15,SILVER)
	for page in _pages:_pages[page].visible=false
	_drawer.hide()

func _build_settings()->void:
	_settings=Control.new()
	_settings.name="SettingsModal"
	_settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(_settings)
	var veil:=ColorRect.new()
	veil.color=Color(.025,.045,.025,.80)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings.add_child(veil)
	var center:=CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings.add_child(center)
	var card:=_panel(SURFACE,BRASS,16)
	card.custom_minimum_size.x=440
	center.add_child(card)
	var col:=_column(9)
	card.add_child(col)
	var title:=_font_label("",24,BRASS,true)
	text_for(title,"Settlement options","Opciones de aldea")
	col.add_child(title)
	_rule(col)
	var label:=_wrapped(col)
	text_for(label,"This new game has its own local save. It does not replace your previous Fablestead saves.","Este juego tiene un guardado propio. No sustituye partidas anteriores de Fablestead.")
	var saves:=_row(6)
	col.add_child(saves)
	var save_button:=_button("Save","Guardar",Vector2(100,46),true)
	save_button.name="SaveWorld"
	save_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	save_button.pressed.connect(func():save_world())
	saves.add_child(save_button)
	var load_button:=_button("Load","Cargar",Vector2(100,46))
	load_button.name="LoadWorld"
	load_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	load_button.pressed.connect(func():_confirm_change(tr_text("Load manual save? Current progress will be replaced.","¿Cargar guardado manual? Se sustituirá el progreso actual."),func():load_world()))
	saves.add_child(load_button)
	_settings_language=_button("Language: English","Idioma: Español",Vector2(0,46))
	_settings_language.name="Language"
	_settings_language.pressed.connect(func():set_language("es" if lang=="en" else "en"))
	col.add_child(_settings_language)
	_sound_toggle=_button("Sound: On","Sonido: Sí",Vector2(0,46))
	_sound_toggle.name="SoundToggle"
	_sound_toggle.pressed.connect(_toggle_sound)
	var audio_row:=_row(6)
	col.add_child(audio_row)
	_sound_toggle.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	audio_row.add_child(_sound_toggle)
	_ambient_toggle=_button("Ambience: On","Ambiente: Sí",Vector2(0,46))
	_ambient_toggle.name="AmbienceToggle"
	_ambient_toggle.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_ambient_toggle.pressed.connect(_toggle_ambient)
	audio_row.add_child(_ambient_toggle)
	_motion_toggle=_button("Motion: Full","Movimiento: Completo",Vector2(0,42))
	_motion_toggle.name="MotionToggle"
	_motion_toggle.pressed.connect(_toggle_motion)
	col.add_child(_motion_toggle)
	_refresh_sound_label()
	_rule(col)
	var new_label:=_wrapped(col)
	text_for(new_label,"New seed replaces the active autosave, not the manual save.","La nueva semilla sustituye el autoguardado, no el guardado manual.")
	var mode_label:=_wrapped(col)
	text_for(mode_label,"New world difficulty","Dificultad del nuevo mundo")
	_difficulty=OptionButton.new()
	_difficulty.name="NewDifficulty"
	_difficulty.custom_minimum_size.y=44
	for difficulty:String in ["easy","normal","hard"]:
		_difficulty.add_item(difficulty.capitalize())
		_difficulty.set_item_metadata(_difficulty.item_count-1,difficulty)
	_difficulty.select(1)
	col.add_child(_difficulty)
	var seed_row:=_row(6)
	col.add_child(seed_row)
	_seed_input=LineEdit.new()
	_seed_input.name="NewSeed"
	_seed_input.custom_minimum_size=Vector2(100,44)
	_seed_input.max_length=10
	_seed_input.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_seed_input.text="8"
	seed_row.add_child(_seed_input)
	var fresh:=_button("New world","Nuevo mundo",Vector2(120,46))
	fresh.name="ConfirmNewWorld"
	fresh.pressed.connect(func():_confirm_change(tr_text("Start a new settlement? The active autosave will be replaced. Manual save stays.","¿Nueva aldea? Se reemplaza el autoguardado; se conserva el guardado manual."),_new_world))
	seed_row.add_child(fresh)
	_settings_message=_wrapped(col,"",15,SILVER)
	var done:=_button("Return to village","Volver a la aldea",Vector2(0,48),true)
	done.name="CloseSettings"
	done.pressed.connect(_close_settings)
	col.add_child(done)
	_settings.hide()
	_confirm_scrim=ColorRect.new()
	_confirm_scrim.name="ConfirmScrim"
	_confirm_scrim.color=Color(0.045,0.075,0.05,0.72)
	_confirm_scrim.mouse_filter=Control.MOUSE_FILTER_STOP
	_confirm_scrim.z_index=100
	add_child(_confirm_scrim)
	_confirm_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_scrim.hide()
	_confirm_dialog=ConfirmModal.new()
	_confirm_dialog.name="ConfirmWorldChange"
	_confirm_dialog.theme=theme
	_confirm_dialog.configure(_box(NIGHT,BRASS,18,9,2),_serif,_raised(EMBER,BRASS),_raised(Color("#765641"),WARNING))
	_confirm_dialog.confirmed.connect(func():_finish_confirmation(true))
	_confirm_dialog.canceled.connect(func():_finish_confirmation(false))
	_confirm_dialog.close_requested.connect(func():_finish_confirmation(false))
	add_child(_confirm_dialog)
	_confirm_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _finish_confirmation(commit:bool)->void:
	var action:=_confirm_action
	var resume:=_confirm_speed
	_confirm_action=Callable()
	_confirm_speed=0
	_confirm_dialog.hide()
	_confirm_scrim.hide()
	if commit and action.is_valid():action.call()
	if resume>0 and not _settings.visible:set_speed(resume)

func _confirm_change(message:String,action:Callable,destructive:bool=false)->void:
	if _confirm_dialog.visible:return
	_confirm_speed=speed
	set_speed(0)
	_confirm_action=action
	_confirm_dialog.title=tr_text("Cancel construction?","¿Cancelar obra?") if destructive else tr_text("Please confirm","Confirmar")
	_confirm_dialog.dialog_text=message
	_confirm_dialog.ok_button_text=tr_text("Cancel and reclaim","Cancelar y recuperar") if destructive else tr_text("Confirm","Confirmar")
	_confirm_dialog.cancel_button_text=tr_text("Keep construction","Conservar obra") if destructive else tr_text("Keep playing","Seguir jugando")
	_confirm_scrim.show()
	_confirm_dialog.popup_centered(Vector2i(500,210))

func _safe_edges()->Vector4:
	var safe:=Vector4(10,9,10,9)
	if OS.get_name()!="Android":return safe
	var px:=Vector2(DisplayServer.window_get_size())
	if px.x<=0 or px.y<=0:return safe
	var bounds:=Rect2(DisplayServer.get_display_safe_area())
	var area:=Rect2(bounds.position-Vector2(DisplayServer.window_get_position()),bounds.size).intersection(Rect2(Vector2.ZERO,px))
	if area.size.x<=0 or area.size.y<=0:return safe
	var scale:=size/px
	return safe+Vector4(area.position.x*scale.x,area.position.y*scale.y,(px.x-area.end.x)*scale.x,(px.y-area.end.y)*scale.y)

func _at(panel:Control,rect:Rect2)->void:
	panel.position=rect.position
	panel.size=rect.size

func _layout()->void:
	if not is_instance_valid(_drawer):return
	var safe:=_safe_edges()
	var right:=size.x-safe.z
	var bottom:=size.y-safe.w
	var available:=right-safe.x
	_at(_header,Rect2(safe.x,safe.y,available,65))
	var top:=_header.position.y+_header.size.y+8
	_at(_goal_card,Rect2(safe.x,top,minf(370,available*.34),147))
	var dock_width:=minf(575,available*.50)
	_at(_dock,Rect2((safe.x+right-dock_width)*.5,bottom-61,dock_width,61))
	_at(_camera_card,Rect2(safe.x,bottom-61,242,54))
	var msg_width:=minf(556,available*.46)
	_at(_notification_card,Rect2(safe.x,bottom-105,msg_width,35))
	var drawer_width:=minf(380,available*.34)
	_at(_drawer,Rect2(right-drawer_width,top,drawer_width,maxf(230,bottom-top-75)))
	var visible_right:=_drawer.position.x-8 if _drawer.visible else right
	var clear:=Rect2(safe.x,top,maxf(100,visible_right-safe.x),maxf(100,bottom-top-116))
	var occluded:Array[Rect2]=[_goal_card.get_global_rect(),_notification_card.get_global_rect(),_camera_card.get_global_rect(),_dock.get_global_rect()]
	world.set_safe_area(clear,occluded)

func _find_type(type:String)->Dictionary:
	for row:Dictionary in sim.catalog():
		if String(row.type)==type:return row
	return {}

func _find_building(id:int)->Dictionary:
	for row:Dictionary in sim.buildings:
		if int(row.id)==id:return row
	return {}

func _refresh_catalog()->void:
	var catalog:Array=sim.catalog()
	if _selected_type=="" and not catalog.is_empty():_selected_type=String(catalog[0].type)
	for item:Dictionary in catalog:
		var key:=String(item.type)
		if _catalog_buttons.has(key):
			_catalog_buttons[key].text=_catalog_caption(item)
			_catalog_buttons[key].tooltip_text=_price(item.cost)
			_catalog_buttons[key].set_pressed_no_signal(key==_selected_type)

func _price_in(cost:Dictionary,locale:String)->String:
	var parts:=PackedStringArray()
	for key:String in GOODS:
		if int(cost.get(key,0))>0:parts.append("%d %s"%[int(cost[key]),_translated_in(key,locale).to_lower()])
	return " · ".join(parts) if not parts.is_empty() else ("Sin coste" if locale=="es" else "No cost")

func _price(cost:Dictionary)->String:
	return _price_in(cost,lang)

func _site_valid()->bool:
	return _selected_cell!=NO_CELL and _selected_type!="" and sim.can_place(_selected_type,_selected_cell.x,_selected_cell.y)

func _select_type(type:String)->void:
	if _find_type(type).is_empty():return
	_selected_type=type
	_refresh_catalog()
	_refresh_placement()

func _cell_selected(cell:Vector2i)->void:
	_selected_cell=cell
	_selected_building=-1
	if _drawer_mode!="build":_open_drawer("build")
	_refresh_placement()

func _building_selected(id:int)->void:
	if _find_building(id).is_empty():return
	_selected_building=id
	_selected_cell=NO_CELL
	_open_drawer("inspect")
	_refresh_inspection()

func _dock_press(key:String)->void:
	if key=="gear":
		_open_settings()
	elif _drawer_mode==key and _drawer.visible:
		_close_drawer()
	else:_open_drawer(key)

func _open_drawer(mode:String)->void:
	if not _pages.has(mode):return
	var changed:=not _drawer.visible or _drawer_mode!=mode
	_drawer_mode=mode
	_drawer.show()
	for page in _pages:_pages[page].visible=(page==mode)
	_build_footer.visible=mode=="build"
	for key in _nav_buttons:
		if key!="gear":_nav_buttons[key].set_pressed_no_signal((key==mode) or (key=="build" and mode=="inspect"))
	_drawer_title.text=String({"build":tr_text("Build village","Construir aldea"),"inspect":tr_text("Building","Estructura"),"people":tr_text("Citizens","Habitantes"),"overview":tr_text("Village ledger","Registro de aldea")}[mode])
	if changed:_scroll.scroll_vertical=0
	world.set_build_mode(mode=="build")
	if mode!="build":world.set_preview("",NO_CELL,false)
	_layout()
	_refresh()

func _close_drawer()->void:
	_drawer.hide()
	_build_footer.hide()
	_drawer_mode=""
	for key in _nav_buttons:
		if key!="gear":_nav_buttons[key].set_pressed_no_signal(false)
	world.set_build_mode(false)
	world.set_preview("",NO_CELL,false)
	_layout()

func _refresh_placement()->void:
	var item:=_find_type(_selected_type)
	if item.is_empty():
		_footer_quote.text=tr_text("Choose a plan","Elige un plano")
		_place_action.disabled=true
		return
	_build_name.text=translated(_selected_type) if lang=="es" else String(item.title)
	_build_description.text=String(item.detail)+(" (EN)" if lang=="es" else "")
	_build_quote.text=tr_text("Cost: ","Coste: ")+_price(item.cost)+"\n"+tr_text("Footprint %d×%d · %ds construction","Espacio %d×%d · %ds de obra")%[int(item.get("width",1)),int(item.get("height",1)),roundi(float(item.get("build_seconds",0)))]
	var valid:=_site_valid()
	if _selected_cell==NO_CELL:
		_build_site.text=tr_text("Tap a map cell to preview placement.","Toca una casilla para previsualizar.")
	else:
		var reason:=String(sim.placement_reason(_selected_type,_selected_cell.x,_selected_cell.y))
		_build_site.text=tr_text("Site %d,%d • ","Lugar %d,%d • ")%[_selected_cell.x,_selected_cell.y]
		_build_site.text+=tr_text("Ready to place","Listo para construir") if valid else reason+(" (EN)" if lang=="es" else "")
	_build_site.add_theme_color_override("font_color",WARNING if _selected_cell!=NO_CELL and not valid else SILVER)
	_place_action.disabled=not valid
	_footer_quote.text=tr_text("Cost: ","Coste: ")+_price(item.cost)+" · "+(tr_text("Ready","Listo") if valid else tr_text("Choose valid site","Elige lugar válido"))
	if _drawer_mode=="build":
		world.set_selected_cell(_selected_cell)
		world.set_preview(_selected_type,_selected_cell,valid)

func _cue(name:StringName)->void:
	if is_instance_valid(feedback):feedback.play(name)

func _refresh_sound_label()->void:
	if is_instance_valid(_sound_toggle):_sound_toggle.text=tr_text("Sound: Off","Sonido: No") if _muted else tr_text("Sound: On","Sonido: Sí")
	if is_instance_valid(_ambient_toggle):_ambient_toggle.text=tr_text("Ambience: On","Ambiente: Sí") if _ambient_enabled else tr_text("Ambience: Off","Ambiente: No")
	if is_instance_valid(_motion_toggle):_motion_toggle.text=tr_text("Motion: Reduced","Movimiento: Reducido") if _reduced_motion else tr_text("Motion: Full","Movimiento: Completo")

func _toggle_ambient()->void:
	_ambient_enabled=not _ambient_enabled
	ambient.set_enabled(_ambient_enabled)
	_refresh_sound_label()
	_save_preferences()

func _toggle_motion()->void:
	_reduced_motion=not _reduced_motion
	world.reduced_motion=_reduced_motion
	_refresh_sound_label()
	_save_preferences()
	world.queue_redraw()

func _save_preferences()->void:
	var prefs:=ConfigFile.new()
	prefs.set_value("feedback","muted",_muted)
	prefs.set_value("feedback","language",lang)
	prefs.set_value("feedback","reduced_motion",_reduced_motion)
	prefs.set_value("feedback","ambient_enabled",_ambient_enabled)
	prefs.save("user://rebuild_audio.cfg")

func _toggle_sound()->void:
	_muted=not _muted
	feedback.set_muted(_muted)
	_refresh_sound_label()
	_save_preferences()
	if not _muted:_cue(&"click")

func _record_finishes(play_cue:bool)->void:
	var current:Dictionary={}
	var changed:=false
	for b:Dictionary in sim.buildings:
		var id:=int(b.id)
		var done:=bool(b.complete) and not bool(b.get("upgrading",false))
		current[id]=done
		if done and _finished_before.has(id) and not bool(_finished_before[id]):
			changed=true
			if play_cue and is_instance_valid(world):world.announce_completion(b)
	_finished_before=current
	if play_cue and changed:
		_cue(&"complete")
		_say_localized("Construction complete. Workers are ready.","Obra terminada. Trabajadores listos.")
		_autosave(true)

func _place_selected()->void:
	if not _site_valid():
		_say_localized("Choose a valid affordable location first.","Elige primero un lugar válido y asequible.")
		_cue(&"blocked")
		return
	var item:=_find_type(_selected_type)
	if sim.place(_selected_type,_selected_cell.x,_selected_cell.y):
		var message_en:="Construction started: "+String(item.title)
		var message_es:="Obra iniciada: "+_translated_in(_selected_type,"es")
		if speed==0:message_en+=" · Press 1× to let builders work.";message_es+=" · Pulsa 1× para trabajar."
		_say_localized(message_en,message_es)
		_record_finishes(false)
		_cue(&"construct")
		world.sync_world()
		_selected_cell=NO_CELL
		world.set_selected_cell(NO_CELL)
		_refresh()
		_autosave(true)
	else:
		_say_localized("Location or supplies unavailable; no construction.","Lugar o suministros no disponibles; sin construcción.")
		_cue(&"blocked")

func _refresh_inspection()->void:
	var b:=_find_building(_selected_building)
	if b.is_empty():
		_inspect_name.text=tr_text("Select a building","Selecciona una estructura")
		_inspect_info.text=""
		_upgrade_info.text=""
		_upgrade_action.disabled=true
		_cancel_action.hide()
		return
	var item:=_find_type(String(b.type))
	_inspect_name.text=translated(String(b.type)) if lang=="es" else String(item.get("title",String(b.type).capitalize()))
	_inspect_info.text=tr_text("Level %d · Workers %d · Capacity %d","Nivel %d · Trabajadores %d · Capacidad %d")%[int(b.level),int(b.workers),int(b.capacity)]
	_inspect_info.text+="\n"+(tr_text("Ready","Lista") if bool(b.complete) else tr_text("Construction %d%%","Obra %d%%")%roundi(float(b.progress)*100))
	_inspect_progress.max_value=1.0
	_inspect_progress.value=float(b.progress)
	var quote:Dictionary=sim.quote_upgrade(int(b.id)) if sim.has_method("quote_upgrade") else sim.building_upgrade(int(b.id))
	_upgrade_action.disabled=not sim.can_upgrade(int(b.id))
	_upgrade_info.text=tr_text("Upgrade unavailable.","Mejora no disponible.") if quote.is_empty() else tr_text("Upgrade: ","Mejora: ")+_price(quote.get("cost",{}))+"
"+_upgrade_detail(String(b.type),String(quote.get("detail","")))
	if not quote.is_empty() and not String(quote.get("reason","")).is_empty():_upgrade_info.text+="
"+String(quote.reason)+(" (EN)" if lang=="es" else "")
	if not bool(b.complete):_upgrade_info.text=tr_text("Finish construction before upgrading.","Termina la obra antes de mejorar.")
	var refund:Dictionary=sim.cancellation_quote(int(b.id))
	_cancel_action.visible=not refund.is_empty()
	_cancel_action.text=tr_text("Cancel · return ","Cancelar · devolver ")+_price(refund)

func _upgrade_detail(kind:String,english:String)->String:
	if lang!="es":return english
	return String({
		"house":"Camas: 6 → 8. Descanso: 5 → 6 energía/s.",
		"storehouse":"Capacidad adicional por recurso: +32 → +64.",
		"guard_post":"Interceptaciones máximas por ataque: 1 → 2.",
		"farm":"Grano por ciclo: 2 → 3.",
		"bakery":"Grano convertido en comida por ciclo: 2 → 3.",
		"lumber":"Madera por ciclo: 2 → 3.",
		"quarry":"Piedra por ciclo: 2 → 3.",
		"market":"Monedas por 2 maderas vendidas: 3 → 4."
	}.get(kind,english))

func _confirm_cancel()->void:
	var id:=_selected_building
	var refund:Dictionary=sim.cancellation_quote(id)
	if refund.is_empty():return
	_confirm_change(tr_text("Cancel this unfinished project? Materials returned up to storage capacity.","¿Cancelar esta obra? Materiales devueltos hasta el límite de almacén."),func():_cancel_selected(id),true)

func _cancel_selected(id:int)->void:
	if not sim.cancel_construction(id):return
	_selected_building=-1
	_record_finishes(false)
	world.sync_world()
	_close_drawer()
	_say_localized("Construction cancelled; supplies reclaimed.","Obra cancelada; materiales recuperados.")
	_autosave(true)
	_refresh()

func _request_relief()->void:
	if not sim.request_recovery():return
	_say_localized("Emergency supplies delivered. Build a working supply chain.","Suministros entregados. Construye una cadena de producción.")
	_cue(&"complete")
	_autosave(true)
	_refresh()

func _upgrade_selected()->void:
	if sim.can_upgrade(_selected_building) and sim.upgrade(_selected_building):
		_say_localized("Improvement started.","Mejora iniciada.")
		_record_finishes(false)
		_cue(&"construct")
		world.sync_world()
		_refresh()
		_autosave(true)
	else:
		_say_localized("Improvement unavailable.","Mejora no disponible.")
		_cue(&"blocked")

func _open_objective()->void:
	if sim.defeated():
		_open_settings()
		return
	if not sim.recovery_quote().is_empty():
		_open_drawer("overview")
		return
	var goal:Dictionary=sim.objective()
	var kind:=String(goal.get("building_type",goal.get("type","")))
	if not kind.is_empty() and not _find_type(kind).is_empty():
		# If such a building is still being constructed, show its real progress
		# instead of encouraging a duplicate purchase.
		for b:Dictionary in sim.buildings:
			if String(b.type)==kind and not bool(b.complete):
				_building_selected(int(b.id))
				world.focus_cell(Vector2i(int(b.x),int(b.y)))
				return
		_selected_type=kind
		_selected_cell=NO_CELL
		_open_drawer("build")
		_scroll.scroll_vertical=0
		_refresh_catalog()
		_refresh_placement()
	else:_open_drawer("overview")

func _review_defense()->void:
	for b:Dictionary in sim.buildings:
		if String(b.type)=="guard_post":
			_building_selected(int(b.id))
			world.focus_cell(Vector2i(int(b.x),int(b.y)))
			return
	if not _find_type("guard_post").is_empty():
		_selected_type="guard_post"
		_selected_cell=NO_CELL
		_open_drawer("build")
		_scroll.scroll_vertical=0
		_refresh_catalog()
		_refresh_placement()

func _choose_labour_policy(value:String)->void:
	if not sim.set_labour_policy(value):
		_refresh_people()
		return
	_say_localized("Council orders changed. Jobs update when time runs.","Prioridad cambiada. Los trabajos se actualizan al avanzar el tiempo.")
	_cue(&"complete")
	_autosave(true)
	_refresh()

func _refresh_people()->void:
	var descriptions={
		"balanced":tr_text("Construction leads, then essential production.","Primero las obras, luego la producción."),
		"provisions":tr_text("Reserve a farmer and baker before other projects.","Prioriza granjeros y panaderos antes de obras."),
		"materials":tr_text("Reserve food, wood and stone jobs before other projects.","Prioriza comida, madera y piedra antes de obras.")
	}
	for value:String in _policy_buttons:
		var button:Button=_policy_buttons[value]
		button.disabled=sim.defeated()
		button.set_pressed_no_signal(value==sim.labour_policy)
	_policy_description.text=String(descriptions[sim.labour_policy])+"\n"+tr_text("Guards and one available builder stay protected.","Defensa y una plaza de obra siguen protegidas.")
	var forecast:Dictionary=sim.labour_forecast()
	_policy_forecast.text=tr_text("Next jobs: Food %d · Materials %d · Builders %d\nDefense %d · Trade %d · Free %d","Próximos: Comida %d · Recursos %d · Obras %d\nDefensa %d · Comercio %d · Libres %d")%[forecast.food,forecast.materials,forecast.builders,forecast.guards,forecast.trade,forecast.idle]
	var actual:Dictionary=sim.labour_actual()
	var assigned:Dictionary=actual.assigned
	_policy_actual.text=tr_text("Assigned now: Food %d · Materials %d · Builders %d\nDefense %d · Trade %d · Free %d\nOn task %d · Walking %d · Resting %d · Other %d",
		"Asignados: Comida %d · Recursos %d · Obras %d\nDefensa %d · Comercio %d · Libres %d\nEn tarea %d · Caminan %d · Descansan %d · Otros %d")%[assigned.food,assigned.materials,assigned.builders,assigned.guards,assigned.trade,assigned.idle,actual.on_task,actual.walking,actual.resting,int(actual.blocked)+int(actual.idle_state)]
	var lines:=PackedStringArray()
	for v:Dictionary in sim.villagers:
		var state:=String(v.state)
		var title:=String(v.name)
		lines.append(title+" — "+(translated(state) if lang=="es" else state.capitalize())+"\n"+tr_text("Energy %d · Hunger %d · %s","Energía %d · Hambre %d · %s")%[roundi(float(v.energy)),roundi(float(v.hunger)),tr_text("Cottage","Casa") if int(v.home_id)>0 else tr_text("Camp shelter","Campamento")])
	_people_text.text=tr_text("%d residents","%d habitantes")%sim.villagers.size()+"\n\n"+"\n\n".join(lines)

# Translate persisted, original English event data at presentation time. Old
# save data is preserved exactly; unknown legacy events retain their source.
func _event_numbers(detail:String)->Array[int]:
	var out:Array[int]=[]
	for word:String in detail.split(" "):
		var clean:=word.trim_suffix(".").trim_suffix(",")
		if clean.is_valid_int():out.append(clean.to_int())
	return out

func _event_text_localized(e:Dictionary)->String:
	var title:=String(e.get("title",e.get("message","")))
	var detail:=String(e.get("detail",""))
	if lang!="es":return title+" "+detail
	var titles:Dictionary={"Welcome":"Bienvenida","New resident":"Nuevo habitante","Emergency supplies":"Suministros de emergencia","Construction cancelled":"Obra cancelada","Construction started":"Obra iniciada","Upgrade started":"Mejora iniciada","Raid approaching":"Ataque cercano","Threat repelled":"Amenaza repelida","Raid damage":"Daños del ataque","Council policy":"Orden del consejo","Upgrade complete":"Mejora terminada","Construction complete":"Obra terminada","Threat warning":"Aviso de ataque","Food shortage":"Escasez de comida","Settlement lost":"Aldea perdida","Hamlet founded":"Aldea fundada","Village charter":"Carta de aldea","Supply delivery":"Entrega de suministros"}
	var static_details:Dictionary={
		"Welcome":"Coloca un campo, una panadería y una casa para fundar la aldea.",
		"Emergency supplies":"Llegó un carro con comida o materiales. Establece producción antes de la próxima escasez.",
		"Raid approaching":"Los exploradores hostiles se acercan. Los guardias pueden interceptarlos.",
		"Threat warning":"Se espera un ataque mañana al anochecer. Asigna un guardia.",
		"Settlement lost":"Todos los habitantes han muerto. Crea otro mundo para intentarlo de nuevo.",
		"Hamlet founded":"¡La aldea tiene comida, casas y una panadería en marcha!",
		"Village charter":"La aldea prosperó tras su segunda defensa. Carta obtenida y 20 monedas entregadas.",
		"Supply delivery":"Un encargo entregó 6 comida y 4 madera por 12 monedas."
	}
	if static_details.has(title):return String(titles[title])+" · "+String(static_details[title])
	var text:=""
	var nums:=_event_numbers(detail)
	match title:
		"New resident":
			var suffix:=" arrived with a free cottage bed and village provisions."
			if detail.ends_with(suffix):text=detail.trim_suffix(suffix)+" llegó con cama y provisiones disponibles."
		"Threat repelled":
			if nums.size()==1:text="Los puestos con guardias protegieron los suministros y ganaron %d monedas."%nums[0]
		"Raid damage":
			if nums.size()==3:text="La aldea perdió %d comida, %d madera y %d monedas."%nums
		"Food shortage":
			if nums.size()==1:text="%d habitantes perdieron una comida."%nums[0]
		"Council policy":
			var policy_suffix:=" adopted. Settlers will reprioritize their next work shift."
			if detail.ends_with(policy_suffix):
				var choice:=detail.trim_suffix(policy_suffix)
				text=String({"Balanced":"Equilibrada","Food first":"Comida","Materials first":"Recursos"}.get(choice,choice))+" adoptada. Los habitantes cambiarán sus prioridades en el próximo turno."
		"Construction cancelled","Construction started","Upgrade started","Upgrade complete","Construction complete":
			var suffixes:Dictionary={"Construction cancelled":" materials returned up to storage capacity.","Construction started":" is being built.","Upgrade started":" improvement started.","Upgrade complete":" is now level 2.","Construction complete":" is ready."}
			var suffix:=String(suffixes[title])
			if detail.ends_with(suffix):
				var name:=detail.trim_suffix(suffix)
				for kind:String in WorldSim.TYPES:
					if String(WorldSim.TYPES[kind].title)==name:name=_translated_in(kind,"es");break
				var endings:Dictionary={"Construction cancelled":" · materiales devueltos hasta la capacidad del almacén.","Construction started":" · en construcción.","Upgrade started":" · mejora iniciada.","Upgrade complete":" · nivel 2.","Construction complete":" · listo."}
				text=name+String(endings[title])
	return String(titles.get(title,title))+" · "+(text if not text.is_empty() else detail+" (EN)")

func _dispatch_contract()->void:
	if not sim.dispatch_supply_contract():
		_refresh_economy()
		return
	_say_localized("Supplies delivered. 12 coins received.","Suministros entregados. 12 monedas recibidas.")
	_cue(&"complete")
	_autosave(true)
	_refresh()

func _refresh_economy()->void:
	var status:Dictionary=sim.economy_status()
	var today:Dictionary=status.today
	var previous:Dictionary=status.previous
	var previous_label:=tr_text("No prior record","Sin registro previo") if previous.is_empty() else tr_text("Day %d","Día %d")%int(previous.day)
	if not previous.is_empty() and bool(previous.partial):previous_label+=tr_text(" (partial)"," (parcial)")
	_economy_header.text=tr_text("Actual gains / uses · Day %d | %s","Entradas / salidas reales · Día %d | %s")%[int(today.day),previous_label]
	if bool(today.partial):
		_economy_header.text+="\n"+tr_text("Today recorded since %ds (older save)","Hoy desde %ds (guardado anterior)")%int(today.from_clock)
	var figures:=PackedStringArray()
	for key:String in GOODS:
		var prior:="—" if previous.is_empty() else "+%d / −%d"%[int(previous.income[key]),int(previous.outflow[key])]
		figures.append(translated(key)+"  +%d / −%d   |   "%[int(today.income[key]),int(today.outflow[key])]+prior)
	if previous.is_empty():
		figures.append(tr_text("Meals: no completed day yet","Comidas: aún no hay día completo"))
		figures.append(tr_text("Trade earned today %d","Ingreso comercial hoy %d")%int(today.trade_coins))
	else:
		figures.append(tr_text("Day %d meals served: %d","Día %d · Comidas servidas: %d")%[int(previous.day),int(previous.meals)])
		figures.append(tr_text("Trade today %d · Previous %d","Comercio hoy %d · Anterior %d")%[int(today.trade_coins),int(previous.trade_coins)])
	_economy_lines.text="\n".join(figures)
	var warning_messages={
		"food_meal":tr_text("Food below the next daily meal.","Comida insuficiente para la próxima comida."),
		"food_buffer":tr_text("Less than two daily meals in reserve.","Menos de dos comidas diarias en reserva."),
		"grain_empty":tr_text("Bakery has no grain.","La panadería no tiene grano."),
		"wood_low":tr_text("Wood is below a basic building cost.","Madera insuficiente para una obra básica."),
		"stone_low":tr_text("Stone is below a basic building cost.","Piedra insuficiente para una obra básica."),
		"food_declining":tr_text("Food stock fell yesterday.","La reserva de comida bajó ayer.")
	}
	var warnings:=PackedStringArray()
	for warning:String in status.warnings:warnings.append("! "+String(warning_messages[warning]))
	_economy_warning.text=tr_text("Next meal needs %d food · %d full meals stocked","Próxima comida: %d · Reservas: %d comidas completas")%[int(status.meal_need),int(status.meal_days)]
	if not warnings.is_empty():_economy_warning.text+="\n"+"\n".join(warnings)
	_economy_warning.add_theme_color_override("font_color",WARNING if not warnings.is_empty() else CREAM)
	var contract:Dictionary=sim.supply_contract()
	var reasons={
		"lost":tr_text("Settlement lost.","Aldea perdida."),
		"locked":tr_text("Found the hamlet and finish a market.","Funda la aldea y termina un mercado."),
		"cooldown":tr_text("Next commission day %d.","Próximo encargo día %d.")%int(contract.next_day),
		"supplies":tr_text("Need supplies before dispatching.","Reúne suministros antes de enviar."),
		"reserve":tr_text("Keep at least two daily meals after dispatch.","Conserva dos comidas diarias tras enviar."),
		"coin_cap":tr_text("Not enough coin storage.","No hay espacio para monedas.")
	}
	_contract_detail.text=tr_text("Deliver %s for %d coins. One order every three days.","Entrega %s por %d monedas. Un encargo cada tres días.")%[_price(contract.cost),int(contract.reward)]
	_contract_detail.text+="\n"+(tr_text("Ready to dispatch.","Listo para enviar.") if contract.available else String(reasons.get(contract.reason,"")))
	_contract_action.disabled=not contract.available

func _refresh_overview()->void:
	_refresh_economy()
	var finished:=0
	var working:=0
	for b:Dictionary in sim.buildings:
		finished+=int(bool(b.complete))
		working+=int(b.workers)
	var housed:=0
	for v:Dictionary in sim.villagers:housed+=int(bool(v.alive) and int(v.home_id)>0)
	var lines:=PackedStringArray([tr_text("%d finished structures · %d in progress","%d edificios terminados · %d en obra")%[finished,sim.buildings.size()-finished],tr_text("%d/%d residents in cottages · %d assigned workers","%d/%d habitantes con casa · %d trabajadores")%[housed,sim.villagers.size(),working]])
	var migration:Dictionary=sim.migration_status()
	var beds:int=sim.housing_capacity()
	lines.append(tr_text("Living %d · Roster %d/%d","Vivos %d · Registro %d/%d")%[int(migration.living),sim.villagers.size(),int(WorldSim.MAX_RESIDENTS)])
	lines.append(tr_text("Beds occupied %d/%d · Free beds %d","Camas ocupadas %d/%d · Libres %d")%[housed,beds,maxi(0,beds-housed)])
	if migration.can_migrate:lines.append(tr_text("New resident expected on day %d.","Se espera un nuevo habitante el día %d.")%int(migration.next_day))
	else:
		var reason:=String(migration.reason)
		lines.append(String({"Establish the hamlet":"Establece la aldea","More cottage beds needed":"Se necesitan más casas","Resident roster limit reached":"Límite de habitantes alcanzado","Stock food and coins":"Almacena comida y monedas"}.get(reason,reason)) if lang=="es" else ("Build a cottage to attract arrivals" if reason=="More cottage beds needed" else reason))
	var limits:Dictionary=sim.storage_limits()
	for key:String in GOODS:
		lines.append(translated(key)+": %d/%d"%[int(sim.resources.get(key,0)),int(limits.get(key,0))])
	if sim.has_method("threat_status"):
		var threat:Dictionary=sim.threat_status()
		lines.append(tr_text("Staffed %d · Coverage %d/%d · Day %d","Guardia %d · Cobertura %d/%d · Día %d")%[int(threat.strength),int(threat.coverage),int(threat.required),int(threat.day)])
		if threat.wave_active:lines.append(tr_text("Raid: %d/%d intercepted","Ataque: %d/%d interceptados")%[int(threat.defeated),int(threat.required)])
		if int(threat.planned)>int(threat.coverage):lines.append(tr_text("Some watch posts are too far from camp coverage.","Algunos puestos están lejos del campamento."))
		var last:Dictionary=threat.get("last_raid",{})
		if not last.is_empty():
			lines.append(tr_text("Last threat repelled (day %d)","Amenaza repelida (día %d)")%int(last.day) if bool(last.protected) else tr_text("Last threat: lost %s","Última amenaza: pérdida de %s")%_price(last.loss))
	if sim.goal_celebrated:
		var milestone:Dictionary=sim.prosperity()
		lines.append(tr_text("Village charter %d/%d","Carta de aldea %d/%d")%[int(milestone.current),int(milestone.target)])
		for key in milestone.requirements:
			var names={"quarry":tr_text("Build quarry","Construir cantera"),"market":tr_text("Build market","Construir mercado"),"storehouse":tr_text("Build storehouse","Construir almacén"),"food":tr_text("Stock 30 food","Guardar 30 comida"),"defense":tr_text("Plan defense strength 2","Guardia prevista 2"),"survived":tr_text("Repel threat day 6 or later","Repeler ataque día 6 o posterior")}
			lines.append(("✓ " if milestone.requirements[key] else "○ ")+String(names[key]))
	var relief:Dictionary=sim.recovery_quote()
	_relief_action.visible=not relief.is_empty()
	_relief_action.text=tr_text("Emergency supplies · ","Suministros · ")+_price(relief)
	if not relief.is_empty():lines.append(tr_text("Reserve relief is available. Establish production to avoid another shortage.","Hay ayuda de emergencia. Establece producción para evitar escasez."))
	_overview_text.text="\n".join(lines)
	var history:=PackedStringArray()
	for i:int in range(sim.events.size()-1,maxi(-1,sim.events.size()-7),-1):
		var e:Dictionary=sim.events[i]
		history.append(tr_text("Day ","Día ")+str(e.get("day",sim.day))+" · "+_event_text_localized(e))
	_event_text.text=tr_text("No events yet.","Sin eventos.") if history.is_empty() else "\n".join(history)

func _refresh()->void:
	var limits:Dictionary=sim.storage_limits()
	for key:String in GOODS:
		_stocks[key].text="%d / %d"%[int(sim.resources.get(key,0)),int(limits.get(key,0))]
	_date.text=tr_text("Day %d","Día %d")%int(sim.day)
	_day_bar.value=float(sim.clock)
	_clock_status.text=tr_text("PAUSED","EN PAUSA") if speed==0 else tr_text("RUNNING","EN MARCHA")
	for rate in _speed_buttons:_speed_buttons[rate].set_pressed_no_signal(rate==speed)
	var goal:Dictionary=sim.objective()
	_goal_title.text=(tr_text("A thriving hamlet","Una aldea próspera") if goal.get("title")=="A thriving hamlet" else String(goal.get("title","")))+ " · %d/%d"%[mini(int(goal.get("current",0)),int(goal.get("target",1))),int(goal.get("target",1))]
	var hint:String=String(goal.get("hint",goal.get("detail","")))
	if lang=="es":
		hint=String({"farm":"Construye un campo y espera a los trabajadores.","bakery":"Construye la panadería para producir comida.","house":"Construye una casa para los habitantes.","guard_post":"Construye un puesto de guardia."}.get(String(goal.get("type","")),hint+" (EN)"))
	_goal_detail.text=hint
	if sim.has_method("threat_status"):
		var threat:Dictionary=sim.threat_status()
		_threat_line.text=tr_text("Raid · %d/%d stopped","Ataque · %d/%d detenidos")%[int(threat.defeated),int(threat.required)] if threat.wave_active else tr_text("Threat in %ds · Cover %d/%d","Amenaza %ds · Cobertura %d/%d")%[maxi(0,int(threat.seconds)),int(threat.coverage),int(threat.required)]
		_threat_line.add_theme_color_override("font_color",Color("#c4e2a2") if bool(threat.ready) else WARNING)
	_goal_progress.max_value=maxf(1,float(goal.get("target",1)))
	_goal_progress.value=clampf(float(goal.get("current",0)),0,_goal_progress.max_value)
	_goal_action.text=tr_text("Village","Aldea") if bool(goal.get("complete",false)) else tr_text("Plan","Planear")
	if sim.goal_celebrated:
		var charter:Dictionary=sim.prosperity()
		_goal_title.text=tr_text("Village charter","Carta de aldea")+" · %d/%d"%[int(charter.current),int(charter.target)]
		_goal_progress.max_value=float(charter.target);_goal_progress.value=float(charter.current)
		_goal_detail.text=tr_text("Charter earned. Grow and defend.","Carta obtenida. Crece y defiende.") if charter.claimed else tr_text("Develop trade, storage and defense.","Mejora comercio, almacén y defensa.")
		_goal_action.text=tr_text("Village","Aldea")
	if not sim.recovery_quote().is_empty():
		_goal_detail.text=tr_text("Emergency supplies available.","Suministros de emergencia disponibles.")
		_goal_action.text=tr_text("Relief","Ayuda")
	if sim.defeated():
		_goal_title.text=tr_text("Settlement lost","Aldea perdida")
		_goal_detail.text=tr_text("Start a new world to try again.","Crea una aldea nueva para reintentar.")
		_goal_action.text=tr_text("Restart","Reiniciar")
		_watch_action.disabled=true
	else:_watch_action.disabled=false
	if _drawer_mode=="build":_refresh_placement()
	elif _drawer_mode=="inspect":_refresh_inspection()
	elif _drawer_mode=="people":_refresh_people()
	elif _drawer_mode=="overview":_refresh_overview()

func _say_localized(english:String,spanish:String)->void:
	_message_en=english;_message_es=spanish
	_refresh_message()

func _refresh_message()->void:
	var message:=tr_text(_message_en,_message_es)
	_message.text=message
	if is_instance_valid(_settings_message):_settings_message.text=message

func set_speed(rate:int)->void:
	if rate not in [0,1,3]:return
	if sim!=null and sim.defeated() and rate>0:return
	var was_running:=speed>0
	speed=rate
	if _initialized and is_instance_valid(_message):
		var active_text:=tr_text("Village active. Manage buildings and supplies.","Aldea activa. Gestiona edificios y suministros.")
		var paused_text:=tr_text("Village paused. Review buildings or press 1× to continue.","Aldea en pausa. Revisa las obras o pulsa 1× para continuar.")
		if not was_running and rate>0 and _message.text in [tr_text("Paused: choose Build, then press 1× to start work.","Pausa: elige Obras y pulsa 1× para trabajar."),tr_text("Settlement resumed. Press 1× to continue.","Aldea recuperada. Pulsa 1× para continuar."),paused_text]:
			_say_localized("Village active. Manage buildings and supplies.","Aldea activa. Gestiona edificios y suministros.")
		elif was_running and rate==0 and _message.text==active_text:
			_say_localized("Village paused. Review buildings or press 1× to continue.","Aldea en pausa. Revisa las obras o pulsa 1× para continuar.")
	if was_running and rate==0 and _initialized:_autosave(true)
	if is_instance_valid(world):
		world.simulation_running=rate>0
		world.simulation_rate=float(maxi(1,rate))
	if is_instance_valid(_clock_status):_clock_status.text=tr_text("PAUSED","EN PAUSA") if rate==0 else tr_text("RUNNING","EN MARCHA")
	for button_rate in _speed_buttons:_speed_buttons[button_rate].set_pressed_no_signal(rate==button_rate)

func _process(delta:float)->void:
	if sim==null or speed==0:return
	var reports:Array=sim.tick(minf(delta,.25)*float(speed))
	_record_finishes(true)
	var resolved_day:=int(sim.last_raid.get("day",-1))
	if resolved_day!=_last_raid_day:
		_last_raid_day=resolved_day
		if sim.last_raid.protected:_say_localized("Threat repelled!","¡Amenaza repelida!")
		else:_say_localized("Raid losses: "+_price_in(sim.last_raid.loss,"en"),"Pérdidas: "+_price_in(sim.last_raid.loss,"es"))
		_cue(&"raid_success" if sim.last_raid.protected else &"raid_loss")
		_autosave(true)
	if not reports.is_empty() or int(sim.elapsed)-_last_auto_elapsed>=AUTO_INTERVAL:_autosave()
	if sim.defeated():
		set_speed(0)
		_say_localized("All settlers lost. Start a new world.","Todos los habitantes han muerto. Crea otra aldea.")
		_refresh()
		return
	var threat:Dictionary=sim.threat_status()
	if int(threat.seconds)<=12 and int(threat.day)!=_alerted_day:
		_alerted_day=int(threat.day)
		_cue(&"alert")
	_paint_clock+=delta
	if _paint_clock>=.10 or not reports.is_empty():
		_paint_clock=0
		world.sync_world()
		_refresh()

func _open_settings()->void:
	if _settings.visible:return
	_before_settings=speed
	set_speed(0)
	_seed_input.text=str(int(sim.seed)+1)
	for index:int in _difficulty.item_count:
		if _difficulty.get_item_metadata(index)==sim.difficulty:_difficulty.select(index)
	_settings_message.text=""
	_settings.show()

func _close_settings()->void:
	_settings.hide()
	set_speed(_before_settings)

func set_language(value:String)->void:
	if value not in ["en","es"]:return
	lang=value
	_refresh_message()
	_save_preferences()
	for record:Array in _translation_records:
		if is_instance_valid(record[0]):record[0].set("text",tr_text(String(record[1]),String(record[2])))
	for i:int in _difficulty.item_count:
		var mode:=String(_difficulty.get_item_metadata(i))
		_difficulty.set_item_text(i,mode.capitalize() if lang=="en" else String({"easy":"Fácil","normal":"Normal","hard":"Difícil"}[mode]))
	_refresh_sound_label()
	_refresh_catalog()
	if _drawer.visible:_open_drawer(_drawer_mode)
	_refresh()
	_layout()

func _new_world()->void:
	var entry:=_seed_input.text.strip_edges()
	if not entry.is_valid_int():
		_settings_message.text=tr_text("Enter an integer seed.","Introduce una semilla entera.")
		return
	var fresh=WorldSim.new()
	fresh.initialize(clampi(int(entry),-2147483648,2147483647),String(_difficulty.get_item_metadata(_difficulty.selected)))
	_auto_blocked=false
	_replace_world(fresh)
	_autosave(true)
	_settings_message.text=tr_text("New live settlement created. Manual save retained.","Nueva aldea creada. Se conserva el guardado manual.")

func _replace_world(value)->void:
	sim=value
	_last_raid_day=int(sim.last_raid.get("day",-1))
	_last_auto_snapshot={}
	_last_auto_elapsed=int(sim.elapsed)
	_alerted_day=-1
	_record_finishes(false)
	_selected_cell=NO_CELL
	_selected_building=-1
	_close_drawer()
	_before_settings=0
	set_speed(0)
	world.set_world(sim)
	_refresh_catalog()
	_refresh()

func _read_world(path:String):
	if not FileAccess.file_exists(path):return null
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()>MAX_SAVE_BYTES:return null
	var json:=JSON.new()
	if json.parse(f.get_as_text())!=OK or typeof(json.data)!=TYPE_DICTIONARY:return null
	var data:Dictionary=json.data
	if data.get("version")!=1 or typeof(data.get("world"))!=TYPE_DICTIONARY:return null
	var candidate=WorldSim.new()
	return candidate if candidate.restore(data.world) else null

func _write_world(path:String)->bool:
	var tmp:=path+".tmp"
	var f:=FileAccess.open(tmp,FileAccess.WRITE)
	if f==null:return false
	f.store_string(JSON.stringify({"version":1,"world":sim.snapshot()}))
	f.flush()
	f.close()
	if _read_world(tmp)==null:return false
	var absolute:=ProjectSettings.globalize_path(path)
	if _read_world(path)!=null:
		var backup_temp:=absolute+".bak.tmp"
		if DirAccess.copy_absolute(absolute,backup_temp)!=OK:return false
		if DirAccess.rename_absolute(backup_temp,absolute+".bak")!=OK:return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),absolute)==OK

func _autosave(force:bool=false)->bool:
	if _auto_blocked or not _initialized or sim==null:return false
	var snapshot:Dictionary=sim.snapshot()
	if snapshot==_last_auto_snapshot:return true
	if not force and int(sim.elapsed)-_last_auto_elapsed<AUTO_INTERVAL:return true
	if not _write_world(AUTOSAVE_FILE):
		_say_localized("Autosave failed. Last verified save retained.","Falló el autoguardado. Se conserva el último guardado válido.")
		return false
	_last_auto_snapshot=snapshot
	_last_auto_elapsed=int(sim.elapsed)
	return true

func save_world()->bool:
	if not _write_world(SAVE_FILE):
		_say_localized("Save failed; previous verified world retained.","Falló el guardado; se conserva la partida válida anterior.")
		return false
	_say_localized("Village saved.","Aldea guardada.")
	return true

func load_world()->bool:
	var loaded=_read_world(SAVE_FILE)
	var recovered:=false
	if loaded==null:
		loaded=_read_world(SAVE_FILE+".bak")
		recovered=loaded!=null
	if loaded==null:
		_say_localized("No verified save available.","No hay partida guardada válida.")
		return false
	_auto_blocked=false
	_replace_world(loaded)
	_autosave(true)
	if recovered:_say_localized("Backup recovered.","Copia recuperada.")
	else:_say_localized("Village loaded.","Aldea cargada.")
	return true

func _notification(what:int)->void:
	if what==NOTIFICATION_APPLICATION_PAUSED and is_instance_valid(world):
		_confirm_speed=0
		set_speed(0)
		_autosave(true)
		if is_instance_valid(feedback):feedback.set_paused(true)
		if is_instance_valid(ambient):ambient.set_paused(true)
	elif what==NOTIFICATION_APPLICATION_RESUMED:
		if is_instance_valid(feedback):feedback.set_paused(false)
		if is_instance_valid(ambient):ambient.set_paused(false)

	elif what==NOTIFICATION_WM_CLOSE_REQUEST and _initialized:_autosave(true)
	elif what==NOTIFICATION_WM_GO_BACK_REQUEST and _initialized:
		if _confirm_dialog.visible:_finish_confirmation(false)
		elif _settings.visible:_close_settings()
		elif _drawer.visible:_close_drawer()
		else:_open_settings()
