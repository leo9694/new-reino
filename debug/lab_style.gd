extends RefCounted

const GOLD := Color("#ffdc96")
const MINT := Color("#85efcc")
const INK := Color("#102029")
const PAPER := Color("#eef6f4")

static func box(fill: Color, radius: int = 6, x: int = 10, y: int = 6, edge: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(y)
	style.content_margin_left = x
	style.content_margin_right = x
	if edge.a > 0:
		style.border_color = edge
		style.set_border_width_all(1)
	return style


static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15
	theme.set_color("font_color", "Label", Color("#dce8ed"))
	theme.set_constant("separation", "VBoxContainer", 7)
	theme.set_constant("separation", "HBoxContainer", 6)
	var focus := box(Color.TRANSPARENT, 6, 0, 0, GOLD)
	focus.set_border_width_all(2)
	for kind: String in ["Button", "OptionButton", "LineEdit", "CheckBox", "CheckButton"]:
		theme.set_stylebox("focus", kind, focus)
		theme.set_color("font_color", kind, PAPER)
		theme.set_color("font_hover_color", kind, Color.WHITE)
		theme.set_color("font_pressed_color", kind, MINT)
		theme.set_color("font_focus_color", kind, PAPER)
	for kind: String in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", kind, box(Color("#263f4c"), 6, 9, 7, Color("#395462")))
		theme.set_stylebox("hover", kind, box(Color("#335765"), 6, 9, 7, MINT))
		theme.set_stylebox("pressed", kind, box(INK, 6, 9, 7, MINT))
		theme.set_stylebox("disabled", kind, box(Color("#1c303a"), 6, 9, 7))
	theme.set_type_variation("Primary", "Button")
	for state: String in ["normal", "hover", "pressed", "focus"]:
		theme.set_color("font_" + ("" if state == "normal" else state + "_") + "color", "Primary", INK)
		theme.set_stylebox(state, "Primary", box(MINT if state == "normal" else Color("#b6ffe1"), 7, 10, 9))
	theme.set_stylebox("normal", "LineEdit", box(Color("#0c1b25"), 6, 10, 6, Color("#314956")))
	theme.set_stylebox("panel", "PopupMenu", box(INK, 7, 6, 6, Color("#486373")))
	theme.set_stylebox("hover", "PopupMenu", box(Color("#296058")))
	theme.set_stylebox("panel", "TabContainer", StyleBoxEmpty.new())
	theme.set_stylebox("scroll", "VScrollBar", box(Color("#142733"), 4, 5, 0))
	theme.set_stylebox("grabber", "VScrollBar", box(Color("#547783"), 4, 5, 8))
	theme.set_stylebox("grabber_highlight", "VScrollBar", box(MINT, 4, 5, 8))
	return theme
