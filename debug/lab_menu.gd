extends VBoxContainer

const Style = preload("res://debug/lab_style.gd")
const Banner = preload("res://debug/lab_banner.gd")
const SECTIONS := {
	"Exploração": ["Mundo", "Geografia", "Mapa", "Biomas", "Tempo"],
	"Natureza": ["Flora", "Vegetação", "Ecologia", "Solo", "Recursos"],
	"Ambiente": ["Clima", "Hidrologia", "Água e ecótonos"],
	"Visual": ["Gráficos", "Arte", "Pintura", "Materiais", "Sombras"],
	"Sistema": ["Desempenho", "Dados"]
}
var status := Label.new()
var search := LineEdit.new()
var sidebar := PanelContainer.new()
var _heading := Label.new()
var _list := VBoxContainer.new()
var _tabs: TabContainer
var _panel: PanelContainer
var _groups: Dictionary[String, Button] = {}
var _links: Dictionary[String, Button] = {}
var _empty := Label.new()
var _section: String
var _show_menu := Button.new()


func build(panel: PanelContainer, tabs: TabContainer, close: Callable) -> void:
	_panel = panel
	_tabs = tabs
	panel.theme = Style.make_theme()
	var frame := Style.box(Color("#152733f9"), 12, 1, 1, Color("#597684"))
	frame.shadow_color = Color("#030c1577")
	frame.shadow_size = 9
	panel.add_theme_stylebox_override("panel", frame)
	panel.add_child(self)
	add_theme_constant_override("separation", 0)
	_build_header(close)
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(row)
	row.add_child(sidebar)
	_build_sidebar()
	var content := VBoxContainer.new()
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(content)
	_heading.add_theme_font_size_override("font_size", 23)
	_heading.add_theme_color_override("font_color", Style.GOLD)
	_heading.add_theme_stylebox_override("normal", Style.box(Color.TRANSPARENT, 0, 15, 7))
	content.add_child(_heading)
	tabs.tabs_visible = false
	tabs.size_flags_vertical = SIZE_EXPAND_FILL
	content.add_child(tabs)
	tabs.tab_changed.connect(_sync)
	_sync(tabs.current_tab)
	_resize()


func _build_header(close: Callable) -> void:
	var banner := Banner.new()
	banner.custom_minimum_size.y = 78
	banner.clip_contents = true
	add_child(banner)
	var title := Label.new()
	title.text = "Laboratório"
	title.position = Vector2(75, 8)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Style.PAPER)
	banner.add_child(title)
	status.position = Vector2(76, 44)
	status.add_theme_font_size_override("font_size", 14)
	status.add_theme_constant_override("outline_size", 4)
	status.add_theme_color_override("font_outline_color", Style.INK)
	banner.add_child(status)
	var exit := Button.new()
	exit.text = "×"
	exit.add_theme_font_size_override("font_size", 22)
	exit.tooltip_text = "Fechar e voltar ao mundo (F1 ou Esc)"
	exit.pressed.connect(close)
	banner.add_child(exit)
	exit.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
	exit.position.x -= 14


func _build_sidebar() -> void:
	sidebar.custom_minimum_size.x = 204
	sidebar.add_theme_stylebox_override("panel", Style.box(Color("#0e1d28"), 8, 10, 12))
	var column := VBoxContainer.new()
	sidebar.add_child(column)
	search.placeholder_text = "Buscar seção…"
	search.clear_button_enabled = true
	search.text_changed.connect(_filter)
	search.text_submitted.connect(_first_match)
	column.add_child(search)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.follow_focus = true
	column.add_child(scroll)
	scroll.add_child(_list)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 3)
	for group: String in SECTIONS:
		var head := Button.new()
		head.alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.pressed.connect(_toggle_group.bind(group))
		_groups[group] = head
		_list.add_child(head)
		for page: String in SECTIONS[group]:
			var link := Button.new()
			link.text = "Materiais (F3)" if page == "Materiais" else page
			link.alignment = HORIZONTAL_ALIGNMENT_LEFT
			link.toggle_mode = true
			link.pressed.connect(_go.bind(page))
			link.add_theme_stylebox_override("normal", Style.box(Color.TRANSPARENT, 6, 18, 6))
			for state: String in ["pressed", "hover_pressed", "hover"]:
				link.add_theme_stylebox_override(state, Style.box(Color("#22534f") if state != "hover" else Color("#233e4b"), 6, 18, 6))
			link.add_theme_color_override("font_pressed_color", Style.MINT)
			_links[page] = link
			_list.add_child(link)
	_empty.text = "Nenhuma seção"
	_list.add_child(_empty)
	var collapse := Button.new()
	collapse.text = "‹   Recolher menu"
	collapse.pressed.connect(_toggle_sidebar)
	column.add_child(collapse)
	_show_menu.text = "☰"
	_show_menu.tooltip_text = "Mostrar seções"
	_show_menu.pressed.connect(_toggle_sidebar)
	_heading.add_child(_show_menu)
	_show_menu.position = Vector2(9, 5)
	_show_menu.hide()


func _toggle_sidebar() -> void:
	sidebar.visible = not sidebar.visible
	_show_menu.visible = not sidebar.visible
	_heading.add_theme_stylebox_override("normal", Style.box(Color.TRANSPARENT, 0, 15 if sidebar.visible else 60, 7))
	_resize()


func _resize() -> void:
	var area: Vector2 = get_viewport_rect().size
	_panel.position = Vector2(18, 16)
	_panel.size = Vector2(minf(area.x - 36, 716 if sidebar.visible else 506), minf(area.y - 32, 830))


func _sync(index: int) -> void:
	var title: String = _tabs.get_tab_title(index)
	_heading.text = title
	for page: String in _links:
		_links[page].set_pressed_no_signal(page == title)
	for group: String in SECTIONS:
		if title in SECTIONS[group]:
			_expand(group)
			break


func _toggle_group(group: String) -> void:
	_expand("" if group == _section else group)


func _expand(group: String) -> void:
	_section = group
	search.clear()
	_filter("")


func _go(page: String) -> void:
	for index: int in _tabs.get_tab_count():
		if _tabs.get_tab_title(index) == page:
			if _tabs.current_tab == index:
				_sync(index)
			else:
				_tabs.current_tab = index
			_links[page].grab_focus()
			return


func _first_match(_query: String) -> void:
	for page: String in _links:
		if _links[page].visible:
			_go(page)
			return


func _plain(value: String) -> String:
	return value.to_lower().replace("á", "a").replace("ã", "a").replace("ç", "c").replace("é", "e").replace("ó", "o")


func _filter(query: String) -> void:
	var term := _plain(query.strip_edges())
	var found := false
	for group: String in SECTIONS:
		var active := group == _section
		var head := _groups[group]
		head.visible = term.is_empty()
		head.text = ("−   " if active else "+   ") + group
		head.add_theme_color_override("font_color", Style.GOLD if active else Style.PAPER)
		for page: String in SECTIONS[group]:
			var match_page: bool = active if term.is_empty() else term in _plain(page + " " + group)
			_links[page].visible = match_page
			found = found or match_page
	_empty.visible = not found
