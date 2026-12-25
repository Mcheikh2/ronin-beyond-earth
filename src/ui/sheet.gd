class_name Sheet
extends PanelContainer
## A full-screen sheet over the chart (system chart, designer, research, diplomacy and the rest). Each has
## a title line and a close button; Esc closes it too. The title line also shows the answer to the last
## order given while the sheet is open, since the chart's own short messages are hidden under the sheet.

signal closed

var session: Session
var body: VBoxContainer
var _title: Label
var _sub: Label
var _note: Label


func _init() -> void:
	theme_type_variation = "SheetPanel"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = 20
	offset_top = 66
	offset_right = -20
	offset_bottom = -14


func setup(s: Session, title: String, subtitle: String = "") -> void:
	session = s
	var v := UI.vbox(8)
	add_child(v)
	var head := UI.hbox(16)
	_title = UI.heading(title, 28)
	head.add_child(_title)
	_sub = UI.label(subtitle, 13, Pal.DIM)
	_sub.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(_sub)
	_note = UI.label("", 13, Pal.CREAM)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note.clip_text = true
	_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(_note)
	var close := UI.button("CLOSE  ESC", func() -> void: closed.emit(), "FlatButton")
	close.focus_mode = Control.FOCUS_NONE
	head.add_child(close)
	v.add_child(head)
	v.add_child(UI.hline())
	body = UI.vbox(10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	s.said.connect(_on_said)


## The answer to an order given on this sheet: a refusal in the alert colour, so it is read and not only
## heard (the error sound).
func _on_said(text: String, ok: bool) -> void:
	_note.text = text
	_note.add_theme_color_override("font_color", Pal.CREAM if ok else Pal.ALERT)


func set_heading(title: String, subtitle: String = "") -> void:
	_title.text = title
	_sub.text = subtitle


## Rebuild from the current state. Sheets override this.
func refresh() -> void:
	pass


## A row of label/value pairs in a two-column grid.
static func facts(rows: Array, label_width: int = 150) -> GridContainer:
	var g := UI.grid(2, 12, 3)
	for r in rows:
		var l := UI.caption(str(r[0]))
		l.custom_minimum_size.x = label_width
		g.add_child(l)
		var v := UI.label(str(r[1]), 14, r[2] if r.size() > 2 else Pal.CREAM)
		g.add_child(v)
	return g
