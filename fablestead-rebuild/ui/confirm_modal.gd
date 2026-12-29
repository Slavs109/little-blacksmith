extends Control
## An in-game confirmation card, not a platform Window. Full-screen input
## blocker, deliberate action and keep choice, accessible focus on keep.

signal confirmed
signal canceled
signal close_requested
var exclusive:=true
var _panel:PanelContainer
var _title_label:Label
var _body_label:Label
var _ok:Button
var _cancel:Button
var title: String:
	set(value): _title_label.text=value
	get: return _title_label.text
var dialog_text: String:
	set(value): _body_label.text=value
	get: return _body_label.text
var ok_button_text: String:
	set(value): _ok.text=value
	get: return _ok.text
var cancel_button_text: String:
	set(value): _cancel.text=value
	get: return _cancel.text

func _init()->void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	focus_mode=Control.FOCUS_ALL
	z_index=101
	var center:=CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel=PanelContainer.new()
	center.add_child(_panel)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",15)
	_panel.add_child(col)
	_title_label=Label.new()
	_title_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title_label)
	_body_label=Label.new()
	_body_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_body_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_body_label.custom_minimum_size=Vector2(410,64)
	col.add_child(_body_label)
	var row:=HBoxContainer.new()
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",12)
	col.add_child(row)
	_cancel=Button.new()
	_cancel.custom_minimum_size=Vector2(178,48)
	_cancel.pressed.connect(func():canceled.emit())
	row.add_child(_cancel)
	_ok=Button.new()
	_ok.custom_minimum_size=Vector2(178,48)
	_ok.pressed.connect(func():confirmed.emit())
	row.add_child(_ok)
	_cancel.focus_next=_cancel.get_path_to(_ok)
	_cancel.focus_previous=_cancel.get_path_to(_ok)
	_cancel.focus_neighbor_left=_cancel.get_path_to(_ok)
	_cancel.focus_neighbor_right=_cancel.get_path_to(_ok)
	_ok.focus_next=_ok.get_path_to(_cancel)
	_ok.focus_previous=_ok.get_path_to(_cancel)
	_ok.focus_neighbor_left=_ok.get_path_to(_cancel)
	_ok.focus_neighbor_right=_ok.get_path_to(_cancel)
	hide()

func configure(panel_style:StyleBox,title_font:Font,confirm_style:StyleBox,hover_style:StyleBox)->void:
	_panel.add_theme_stylebox_override("panel",panel_style)
	_title_label.add_theme_font_override("font",title_font)
	_title_label.add_theme_font_size_override("font_size",24)
	_body_label.add_theme_font_size_override("font_size",18)
	_ok.add_theme_stylebox_override("normal",confirm_style)
	_ok.add_theme_stylebox_override("hover",hover_style)
	_ok.add_theme_stylebox_override("pressed",hover_style)

func popup_centered(wanted:Vector2i)->void:
	_panel.custom_minimum_size=Vector2(wanted)
	show()
	_cancel.grab_focus()

func get_label()->Label:return _body_label
func get_ok_button()->Button:return _ok
func get_cancel_button()->Button:return _cancel

func _gui_input(event:InputEvent)->void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse:
		accept_event()

func _unhandled_key_input(event:InputEvent)->void:
	if visible and event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		canceled.emit()
