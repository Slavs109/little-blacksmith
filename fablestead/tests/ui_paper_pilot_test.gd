extends SceneTree
## Reversible paper UI pilot. Uses native theme resolution, no owner saves.
## Modes baseline/candidate capture exact same visual-control rectangles and
## labels for independent comparison. Render only when actual display available.
var checks:=0
var failures:=0
var game
var candidate:=false

func _initialize()->void:
	_run.call_deferred()

func ok(condition:bool,label:String)->void:
	checks+=1
	if not condition:
		failures+=1
		print("FAIL: ",label)

func _ratio(fg:Color,bg:Color)->float:
	var a:=fg.srgb_to_linear().get_luminance()
	var b:=bg.srgb_to_linear().get_luminance()
	return (maxf(a,b)+.05)/(minf(a,b)+.05)

func _layout(node:Node,entries:Array,path:="0")->void:
	if node is Control and node.is_visible_in_tree():
		var box:Rect2=node.get_global_rect()
		var row:Dictionary={"p":path,"type":node.get_class(),"rect":[snappedf(box.position.x,.001),snappedf(box.position.y,.001),snappedf(box.size.x,.001),snappedf(box.size.y,.001)]}
		if node is Button or node is Label:row.text=node.text
		if node is BaseButton:
			row.disabled=node.disabled
			row.pressed=node.button_pressed
			row.minimum=[node.custom_minimum_size.x,node.custom_minimum_size.y]
		entries.append(row)
	for i in node.get_child_count():_layout(node.get_child(i),entries,path+"."+str(i))

func _case(name:String)->void:
	await process_frame
	await process_frame
	var entries:Array=[]
	_layout(game,entries)
	print("PAPER_LAYOUT ",JSON.stringify({"case":name,"controls":entries,"viewport":[root.size.x,root.size.y]}))
	if DisplayServer.get_name()!="headless" and not OS.get_environment("PAPER_SHOTS").is_empty():
		await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image()
		ok(im!=null,"native viewport image")
		if im!=null:ok(im.save_png(OS.get_environment("PAPER_SHOTS").path_join(name+".png"))==OK,"native viewport write")

func _run()->void:
	if not OS.get_environment("XDG_DATA_HOME").contains("fablestead-ui-review"):
		ok(false,"isolated data only")
		quit(1)
		return
	candidate=OS.get_environment("PAPER_CANDIDATE")=="1"
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_speed(0)
	var snapshot:Dictionary=game.sim.snapshot()
	for resource:String in game.RESOURCES:
		var label:Label=game._resource_values[resource]
		var stack:VBoxContainer=label.get_parent()
		var card:PanelContainer=stack.get_parent()
		ok(label.text==str(int(game.sim.resources[resource])),resource+" authoritative stock")
		if candidate:
			var tag:Label=stack.get_child(0)
			var sheet:StyleBoxFlat=card.get_theme_stylebox("panel")
			ok(_ratio(tag.get_theme_color("font_color"),sheet.bg_color)>=4.5,resource+" stock heading contrast")
			ok(_ratio(label.get_theme_color("font_color"),sheet.bg_color)>=4.5,resource+" amount contrast")
			ok(label.draw.is_connected(game._resource_stamp.bind(label,resource)),resource+" original inert stamp draw")
	if candidate:
		for action:Button in [game._build_action,game._upgrade_action]:
			for state:String in ["normal","hover","pressed","hover_pressed","disabled"]:
				var font_key:String="font_color" if state=="normal" else "font_"+state+"_color"
				var paper:StyleBoxFlat=action.get_theme_stylebox(state)
				ok(_ratio(action.get_theme_color(font_key),paper.bg_color)>=4.5,action.name+" "+state+" text contrast")
			var focus:StyleBoxFlat=action.get_theme_stylebox("focus")
			ok(focus.border_width_top==2 and _ratio(focus.border_color,(action.get_theme_stylebox("normal") as StyleBoxFlat).bg_color)>=3.0,action.name+" visible native focus")
	for locale:String in ["en","es"]:
		game.set_language(locale)
		for tab:String in ["Build","People","Policies","Market","Goals"]:
			game._show_tab(tab)
			await _case(locale+"-"+tab)
		game._show_settings()
		await _case(locale+"-Settings")
		game._close_settings()
		game._show_new()
		await _case(locale+"-New")
		game._cancel_new()
	ok(game.sim.snapshot()==snapshot,"nonspending UI navigation and modal reading never mutate live simulation")
	ok(game.speed==0,"pause restored after dialogs")
	game.queue_free()
	await process_frame
	print("FABLESTEAD_PAPER_UI %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
