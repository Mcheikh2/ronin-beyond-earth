class_name TechChart
extends Control
## The research programme as a PERT chart: one band per field, one column per tier, a box per technology
## and elbow lines from each prerequisite. Click a box to select it; hover for its effect.

signal picked(t: int)

const LEFT := 118.0
const TOP := 34.0

var session: Session
var selected := -1
var _rects: Array[Rect2] = []
var _band_top: PackedFloat32Array = PackedFloat32Array()
var _band_rows: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(860, 480)
	tooltip_text = " "


func bind(s: Session) -> void:
	session = s
	queue_redraw()


func select(t: int) -> void:
	selected = t
	queue_redraw()


## Box of every technology for the current size.
func _layout() -> void:
	var nf := Rules.FIELDS.size()
	var slot := {}
	_band_rows = PackedInt32Array()
	_band_rows.resize(nf)
	_band_rows.fill(1)
	var index := PackedInt32Array()
	index.resize(Rules.TECHS.size())
	for t in Rules.TECHS.size():
		var f := int(Rules.TECHS[t]["field"])
		var key := f * 10 + int(Rules.TECHS[t]["tier"])
		var j := int(slot.get(key, 0))
		index[t] = j
		slot[key] = j + 1
		_band_rows[f] = maxi(_band_rows[f], j + 1)
	var total := 0
	for f in nf:
		total += _band_rows[f]
	var row_h := clampf((size.y - TOP - 8.0) / float(total), 44.0, 86.0)
	var col_w := (size.x - LEFT - 8.0) / 4.0
	var box := Vector2(minf(col_w - 46.0, 230.0), minf(row_h - 14.0, 54.0))
	_band_top = PackedFloat32Array()
	var y := TOP
	for f in nf:
		_band_top.append(y)
		y += row_h * float(_band_rows[f])
	_band_top.append(y)
	_rects.clear()
	for t in Rules.TECHS.size():
		var f2 := int(Rules.TECHS[t]["field"])
		var tier := int(Rules.TECHS[t]["tier"])
		var x := LEFT + col_w * float(tier - 1) + 10.0
		var top := _band_top[f2] + row_h * float(index[t]) + (row_h - box.y) * 0.5
		_rects.append(Rect2(Vector2(x, top), box))


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		for t in _rects.size():
			if _rects[t].grow(4.0).has_point(mb.position):
				picked.emit(t)
				accept_event()
				return


func _get_tooltip(at_position: Vector2) -> String:
	for t in _rects.size():
		if _rects[t].has_point(at_position):
			return "%s\n%s" % [Rules.tech_name(t), Rules.TECHS[t]["effect"]]
	return ""


func _draw() -> void:
	if session == null:
		return
	_layout()
	var st := session.st
	var font := Pal.mono()
	var bold := Pal.mono_bold()
	var col_w := (size.x - LEFT - 8.0) / 4.0
	# Tier columns and field bands.
	for k in 4:
		var x := LEFT + col_w * float(k)
		draw_string(font, Vector2(x + 10.0, 18.0), "TIER %d" % (k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Pal.DIM)
		draw_line(Vector2(x, TOP - 8.0), Vector2(x, _band_top[_band_top.size() - 1]), Pal.with_alpha(Pal.LINE, 0.6), 1.0)
	for f in Rules.FIELDS.size():
		var y := _band_top[f]
		draw_line(Vector2(0, y), Vector2(size.x, y), Pal.LINE, 1.0)
		draw_string(bold, Vector2(4, y + 20.0), Rules.FIELDS[f], HORIZONTAL_ALIGNMENT_LEFT, LEFT - 10.0, 11, Pal.CREAM)
	draw_line(Vector2(0, _band_top[_band_top.size() - 1]), Vector2(size.x, _band_top[_band_top.size() - 1]), Pal.LINE, 1.0)
	# Prerequisite lines first, so boxes sit on top of them.
	for t in Rules.TECHS.size():
		for r in Rules.TECHS[t]["req"]:
			var a := _rects[int(r)]
			var b := _rects[t]
			var p0 := Vector2(a.end.x, a.get_center().y)
			var p3 := Vector2(b.position.x, b.get_center().y)
			var mx := p3.x - 18.0
			var col := Pal.FAINT
			if st.has_tech(0, int(r)):
				col = Pal.with_alpha(Pal.CREAM, 0.55)
			if st.emp_research[0] == t:
				col = Pal.ORANGE_DIM
			draw_polyline(PackedVector2Array([p0, Vector2(mx, p0.y), Vector2(mx, p3.y), p3]), col, 1.0)
			draw_line(p3, p3 + Vector2(-5, -3), col, 1.0)
			draw_line(p3, p3 + Vector2(-5, 3), col, 1.0)
	for t in Rules.TECHS.size():
		_box(st, t, _rects[t], font, bold)


func _box(st: GameState, t: int, r: Rect2, font: Font, bold: Font) -> void:
	var done := st.has_tech(0, t)
	var current := st.emp_research[0] == t
	var open := st.tech_available(0, t)
	var cost := int(Rules.TECHS[t]["cost"])
	var name_col := Pal.CREAM
	var line := "%d RP" % cost
	if done:
		draw_rect(r, Pal.PANEL_2, true)
		draw_rect(r, Pal.LINE_2, false, 1.0)
		name_col = Pal.DIM
		line = "KNOWN"
	elif current:
		draw_rect(r, Pal.INK, true)
		draw_rect(r, Pal.ORANGE, false, 1.5)
		name_col = Pal.WHITE
		# The player is empire 0, so its row of progress starts at index 0.
		var prog := mini(st.tech_progress[t] + st.emp_research_bank[0], cost)
		line = "%d / %d RP" % [prog, cost]
		var bar := Rect2(r.position + Vector2(1, r.size.y - 4), Vector2((r.size.x - 2) * float(prog) / float(cost), 3))
		draw_rect(bar, Pal.ORANGE, true)
	elif open:
		draw_rect(r, Pal.INK, true)
		draw_rect(r, Pal.CREAM, false, 1.0)
	else:
		draw_rect(r, Pal.INK, true)
		var c: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for k in 4:
			draw_dashed_line(c[k], c[(k + 1) % 4], Pal.LINE_2, 1.0, 4.0)
		name_col = Pal.DIM
	draw_string(bold, r.position + Vector2(8, 18), Rules.tech_name(t), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 14.0, 11, name_col)
	draw_string(font, r.position + Vector2(8, 34), line, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 14.0, 10, Pal.ORANGE if current else Pal.DIM)
	if t == Rules.T_BASELINE:
		draw_string(bold, r.position + Vector2(0, 34), "VICTORY", HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 8.0, 10, Pal.ORANGE)
	if t == selected:
		var g := r.grow(5.0)
		var k2 := 9.0
		for corner in [g.position, Vector2(g.end.x, g.position.y), g.end, Vector2(g.position.x, g.end.y)]:
			var cv: Vector2 = corner
			var sx := 1.0 if cv.x <= g.position.x + 0.5 else -1.0
			var sy := 1.0 if cv.y <= g.position.y + 0.5 else -1.0
			draw_line(cv, cv + Vector2(k2 * sx, 0), Pal.WHITE, 1.5)
			draw_line(cv, cv + Vector2(0, k2 * sy), Pal.WHITE, 1.5)
