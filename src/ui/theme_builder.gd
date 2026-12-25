class_name ThemeBuilder
extends RefCounted
## The game's Theme, built in code: square hairline boxes on matte black, Space Mono for figures and
## labels, Jost for headings. No rounded corners, gradients or glows.

const BASE_SIZE := 15


static func box(bg: Color, border: Color, width: int = 1, margin: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(0)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = maxi(2, margin - 4)
	s.content_margin_bottom = maxi(2, margin - 4)
	s.anti_aliasing = false
	return s


static func line_box(color: Color, thickness: int = 1, vertical: bool = false) -> StyleBoxLine:
	var s := StyleBoxLine.new()
	s.color = color
	s.thickness = thickness
	s.vertical = vertical
	return s


## Small square icons drawn in code (check boxes, arrows), so nothing comes from the default theme.
static func icon(kind: String, color: Color, size: int = 14) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match kind:
		"box":
			_rect(img, 0, 0, size, size, color, false)
		"box_on":
			_rect(img, 0, 0, size, size, color, false)
			_rect(img, 3, 3, size - 6, size - 6, color, true)
		"radio":
			_rect(img, 1, 1, size - 2, size - 2, color, false)
		"radio_on":
			_rect(img, 1, 1, size - 2, size - 2, color, false)
			_rect(img, 4, 4, size - 8, size - 8, color, true)
		"down":
			for y in range(4, 9):
				for x in range(y - 1, size - y + 1):
					img.set_pixel(x, y, color)
		"grabber":
			_rect(img, 3, 0, size - 6, size, color, true)
		"tick":
			_rect(img, 0, 0, 2, size, color, true)
	return ImageTexture.create_from_image(img)


static func _rect(img: Image, x0: int, y0: int, w: int, h: int, c: Color, fill: bool) -> void:
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			if fill or y == y0 or y == y0 + h - 1 or x == x0 or x == x0 + w - 1:
				img.set_pixel(x, y, c)


static func build() -> Theme:
	var t := Theme.new()
	t.default_font = Pal.mono()
	t.default_font_size = BASE_SIZE

	t.set_color("font_color", "Label", Pal.CREAM)
	t.set_constant("line_spacing", "Label", 2)

	# Buttons: outlined rectangles; pressed and toggled ones are filled cream.
	var normal := box(Color(Pal.INK, 0.6), Pal.LINE_2, 1, 10)
	var hover := box(Pal.PANEL_2, Pal.CREAM, 1, 10)
	var pressed := box(Pal.CREAM, Pal.CREAM, 1, 10)
	var disabled := box(Color(0, 0, 0, 0), Pal.LINE, 1, 10)
	var focus := box(Color(0, 0, 0, 0), Pal.ORANGE, 1, 10)
	for type in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("hover_pressed", type, pressed)
		t.set_stylebox("disabled", type, disabled)
		t.set_stylebox("focus", type, focus)
		t.set_color("font_color", type, Pal.CREAM)
		t.set_color("font_hover_color", type, Pal.WHITE)
		t.set_color("font_pressed_color", type, Pal.INK)
		t.set_color("font_hover_pressed_color", type, Pal.INK)
		t.set_color("font_focus_color", type, Pal.WHITE)
		t.set_color("font_disabled_color", type, Pal.FAINT)
	t.set_icon("arrow", "OptionButton", icon("down", Pal.CREAM, 12))

	# The accent button: the one sodium-orange action on a screen (END CYCLE, START).
	t.add_type("AccentButton")
	t.set_type_variation("AccentButton", "Button")
	t.set_stylebox("normal", "AccentButton", box(Color(Pal.ORANGE, 0.08), Pal.ORANGE, 1, 12))
	t.set_stylebox("hover", "AccentButton", box(Pal.ORANGE, Pal.ORANGE, 1, 12))
	t.set_stylebox("pressed", "AccentButton", box(Pal.ORANGE_DIM, Pal.ORANGE, 1, 12))
	t.set_stylebox("focus", "AccentButton", box(Color(0, 0, 0, 0), Pal.WHITE, 1, 12))
	t.set_color("font_color", "AccentButton", Pal.ORANGE)
	t.set_color("font_hover_color", "AccentButton", Pal.INK)
	t.set_color("font_pressed_color", "AccentButton", Pal.INK)
	t.set_color("font_focus_color", "AccentButton", Pal.ORANGE)

	# Flat text buttons for lists and tabs.
	t.add_type("FlatButton")
	t.set_type_variation("FlatButton", "Button")
	t.set_stylebox("normal", "FlatButton", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 6))
	t.set_stylebox("hover", "FlatButton", box(Pal.PANEL_2, Color(0, 0, 0, 0), 0, 6))
	t.set_stylebox("pressed", "FlatButton", box(Pal.PANEL_2, Pal.ORANGE, 0, 6))
	t.set_stylebox("hover_pressed", "FlatButton", box(Pal.PANEL_2, Pal.ORANGE, 0, 6))
	t.set_stylebox("focus", "FlatButton", box(Color(0, 0, 0, 0), Pal.ORANGE_DIM, 1, 6))
	t.set_color("font_color", "FlatButton", Pal.CREAM)
	t.set_color("font_pressed_color", "FlatButton", Pal.ORANGE)
	t.set_color("font_hover_pressed_color", "FlatButton", Pal.ORANGE)
	t.set_color("font_hover_color", "FlatButton", Pal.WHITE)

	for type in ["Panel", "PanelContainer"]:
		t.set_stylebox("panel", type, box(Color(Pal.PANEL, 0.97), Pal.LINE, 1, 12))
	t.add_type("SheetPanel")
	t.set_type_variation("SheetPanel", "PanelContainer")
	t.set_stylebox("panel", "SheetPanel", box(Color(Pal.INK, 0.985), Pal.LINE_2, 1, 22))
	t.add_type("GhostPanel")
	t.set_type_variation("GhostPanel", "PanelContainer")
	t.set_stylebox("panel", "GhostPanel", box(Color(Pal.INK, 0.82), Pal.LINE, 1, 10))
	t.add_type("CardPanel")
	t.set_type_variation("CardPanel", "PanelContainer")
	t.set_stylebox("panel", "CardPanel", box(Pal.PANEL, Pal.CREAM, 1, 18))

	for type in ["LineEdit", "SpinBox", "TextEdit"]:
		t.set_stylebox("normal", type, box(Pal.INK, Pal.LINE_2, 1, 8))
		t.set_stylebox("focus", type, box(Pal.INK, Pal.ORANGE, 1, 8))
		t.set_stylebox("read_only", type, box(Pal.INK, Pal.LINE, 1, 8))
		t.set_color("font_color", type, Pal.WHITE)
		t.set_color("caret_color", type, Pal.ORANGE)
		t.set_color("selection_color", type, Color(Pal.ORANGE, 0.35))
		t.set_color("font_placeholder_color", type, Pal.FAINT)

	for type in ["CheckBox", "CheckButton"]:
		t.set_stylebox("normal", type, box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 4))
		t.set_stylebox("hover", type, box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 4))
		t.set_stylebox("pressed", type, box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 4))
		t.set_stylebox("hover_pressed", type, box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 4))
		t.set_stylebox("focus", type, box(Color(0, 0, 0, 0), Pal.ORANGE_DIM, 1, 4))
		t.set_color("font_color", type, Pal.CREAM)
		t.set_color("font_hover_color", type, Pal.WHITE)
		t.set_color("font_pressed_color", type, Pal.CREAM)
		t.set_color("font_hover_pressed_color", type, Pal.WHITE)
		t.set_color("font_focus_color", type, Pal.WHITE)
		t.set_constant("h_separation", type, 10)
	t.set_icon("unchecked", "CheckBox", icon("box", Pal.CREAM))
	t.set_icon("checked", "CheckBox", icon("box_on", Pal.ORANGE))
	t.set_icon("radio_unchecked", "CheckBox", icon("radio", Pal.CREAM))
	t.set_icon("radio_checked", "CheckBox", icon("radio_on", Pal.ORANGE))
	t.set_icon("unchecked_disabled", "CheckBox", icon("box", Pal.FAINT))
	t.set_icon("checked_disabled", "CheckBox", icon("box_on", Pal.FAINT))

	t.set_stylebox("slider", "HSlider", line_box(Pal.LINE_2, 1))
	t.set_stylebox("grabber_area", "HSlider", line_box(Pal.ORANGE, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", line_box(Pal.ORANGE, 2))
	t.set_icon("grabber", "HSlider", icon("grabber", Pal.CREAM, 12))
	t.set_icon("grabber_highlight", "HSlider", icon("grabber", Pal.WHITE, 12))
	t.set_icon("tick", "HSlider", icon("tick", Pal.LINE_2, 6))

	for type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 2))
		t.set_stylebox("grabber", type, box(Pal.LINE_2, Pal.LINE_2, 0, 2))
		t.set_stylebox("grabber_highlight", type, box(Pal.CREAM, Pal.CREAM, 0, 2))
		t.set_stylebox("grabber_pressed", type, box(Pal.ORANGE, Pal.ORANGE, 0, 2))

	t.set_stylebox("separator", "HSeparator", line_box(Pal.LINE, 1))
	t.set_constant("separation", "HSeparator", 9)
	t.set_stylebox("separator", "VSeparator", line_box(Pal.LINE, 1, true))
	t.set_constant("separation", "VSeparator", 9)

	t.set_stylebox("background", "ProgressBar", box(Pal.INK, Pal.LINE_2, 1, 0))
	t.set_stylebox("fill", "ProgressBar", box(Pal.ORANGE, Pal.ORANGE, 0, 0))
	t.set_color("font_color", "ProgressBar", Pal.CREAM)

	t.set_stylebox("panel", "TooltipPanel", box(Pal.INK, Pal.CREAM, 1, 8))
	t.set_color("font_color", "TooltipLabel", Pal.CREAM)
	t.set_font("font", "TooltipLabel", Pal.mono())
	t.set_font_size("font_size", "TooltipLabel", 13)

	t.set_color("default_color", "RichTextLabel", Pal.CREAM)
	t.set_font("normal_font", "RichTextLabel", Pal.mono())
	t.set_font("bold_font", "RichTextLabel", Pal.mono_bold())
	t.set_font_size("normal_font_size", "RichTextLabel", BASE_SIZE - 1)
	t.set_font_size("bold_font_size", "RichTextLabel", BASE_SIZE - 1)

	t.set_stylebox("panel", "PopupMenu", box(Pal.INK, Pal.CREAM, 1, 6))
	t.set_stylebox("hover", "PopupMenu", box(Pal.CREAM, Pal.CREAM, 0, 6))
	t.set_color("font_color", "PopupMenu", Pal.CREAM)
	t.set_color("font_hover_color", "PopupMenu", Pal.INK)
	t.set_icon("radio_checked", "PopupMenu", icon("radio_on", Pal.ORANGE, 12))
	t.set_icon("radio_unchecked", "PopupMenu", icon("radio", Pal.FAINT, 12))
	t.set_icon("checked", "PopupMenu", icon("box_on", Pal.ORANGE, 12))
	t.set_icon("unchecked", "PopupMenu", icon("box", Pal.FAINT, 12))

	t.set_constant("separation", "HBoxContainer", 8)
	t.set_constant("separation", "VBoxContainer", 6)
	t.set_constant("h_separation", "GridContainer", 14)
	t.set_constant("v_separation", "GridContainer", 5)
	return t
