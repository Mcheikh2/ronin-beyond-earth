class_name UI
extends RefCounted
## Small constructors for the interface, so screens read as layouts rather than property lists.


static func label(text: String, size: int = 15, color: Color = Pal.CREAM, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font != null:
		l.add_theme_font_override("font", font)
	return l


## A small upper-case caption, as printed on a chart margin.
static func caption(text: String, color: Color = Pal.DIM) -> Label:
	return label(text.to_upper(), 12, color)


static func heading(text: String, size: int = 26, color: Color = Pal.WHITE) -> Label:
	return label(text, size, color, Pal.sans(500))


static func para(text: String, width: float = 0.0, size: int = 15, color: Color = Pal.CREAM) -> Label:
	var l := label(text, size, color, Pal.sans(400))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if width > 0.0:
		l.custom_minimum_size.x = width
	return l


static func button(text: String, cb: Callable, variation: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	if variation != "":
		b.theme_type_variation = variation
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


static func hbox(sep: int = 8) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	return b


static func vbox(sep: int = 6) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	return b


static func grid(columns: int, hsep: int = 14, vsep: int = 5) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", hsep)
	g.add_theme_constant_override("v_separation", vsep)
	return g


static func panel(variation: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	if variation != "":
		p.theme_type_variation = variation
	return p


static func spacer(horizontal: bool = true) -> Control:
	var c := Control.new()
	if horizontal:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func gap(px: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px, px)
	return c


static func hline() -> HSeparator:
	return HSeparator.new()


static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


## Fill a whole parent (anchors 0..1) with optional margins.
static func fill(c: Control, margin: float = 0.0) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.offset_left = margin
	c.offset_top = margin
	c.offset_right = -margin
	c.offset_bottom = -margin
	return c


## Key hint suffix shown on buttons: "RESEARCH  R".
static func key(text: String, k: String) -> String:
	return "%s  %s" % [text, k]
