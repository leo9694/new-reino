extends SceneTree

const SCENE = preload("res://scenes/world_demo.tscn")
const Demo = preload("res://scenes/world_demo.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var demo: Demo = SCENE.instantiate()
	root.add_child(demo)
	var lab := demo.laboratory
	lab.toggle_panel()
	await create_timer(6.0).timeout
	await _capture("after")
	var menu := lab.menu
	var tabs := lab._tabs
	var ok: bool = menu._links.size() == tabs.get_tab_count()
	for title: String in menu._links:
		menu._links[title].pressed.emit()
		for frame: int in 4:
			await process_frame
		ok = ok and tabs.get_tab_title(tabs.current_tab) == title and menu._links[title].is_visible_in_tree()
		var page := tabs.get_current_tab_control() as ScrollContainer
		if page.get_child(0).size.x > page.size.x + 1:
			print("Overflow ", title, page.get_child(0).size, page.size)
			ok = false
		if title in ["Flora", "Biomas", "Gráficos"]:
			await _capture(title)
	menu.search.text = "agua"
	menu.search.text_changed.emit("agua")
	menu.search.text_submitted.emit("agua")
	ok = ok and tabs.get_tab_title(tabs.current_tab) == "Água e ecótonos"
	menu._toggle_sidebar()
	for frame: int in 5:
		await process_frame
	ok = ok and lab._panel.size.x < 530
	await _capture("compact")
	menu._toggle_sidebar()
	for key: Key in [KEY_ESCAPE, KEY_F3, KEY_F1]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		Input.parse_input_event(event)
		await process_frame
		ok = ok and lab._panel.visible == (key == KEY_F3)
		if key == KEY_F3:
			ok = ok and tabs.current_tab == lab._materials_tab
	print("Menu OK = ", ok)
	quit(0 if ok else 1)


func _capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/menu-%s.png" % label)
