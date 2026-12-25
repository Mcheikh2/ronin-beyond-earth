class_name Blueprint
extends Control
## A ship class drawn as a side-elevation blueprint: the hull outline in cream hairlines, every slot as a
## labelled box (drives at the stern in orange, external mounts above and below the hull, internal bays on
## the keel line), a legend of the fitted modules and the main figures in the margin.

const CODES := ["CHEM", "ION", "FOLD", "PILE", "TORS", "TANK", "LAB", "POD", "RIG", "MDRV", "LNCE", "TORP", "ARMR", "SCRN", "SENS"]
## Hull outlines in units of the drawing (x along the keel, y down), stern on the left.
const SHAPES := [
	[Vector2(0.20, 0.40), Vector2(0.58, 0.36), Vector2(0.74, 0.50), Vector2(0.58, 0.64), Vector2(0.20, 0.60)],
	[Vector2(0.16, 0.34), Vector2(0.66, 0.32), Vector2(0.78, 0.42), Vector2(0.78, 0.58), Vector2(0.66, 0.68), Vector2(0.16, 0.66)],
	[Vector2(0.14, 0.38), Vector2(0.24, 0.31), Vector2(0.70, 0.34), Vector2(0.84, 0.50), Vector2(0.70, 0.66), Vector2(0.24, 0.69), Vector2(0.14, 0.62)],
	[Vector2(0.13, 0.28), Vector2(0.22, 0.21), Vector2(0.66, 0.24), Vector2(0.84, 0.42), Vector2(0.84, 0.58), Vector2(0.66, 0.76), Vector2(0.22, 0.79), Vector2(0.13, 0.72)],
]
const BOX := Vector2(52, 24)

var hull := Rules.H_FRIGATE
var mods := PackedInt32Array()
var design: ShipDesign


func _ready() -> void:
	clip_contents = true
	custom_minimum_size = Vector2(520, 280)


func show_design(h: int, m: PackedInt32Array, d: ShipDesign) -> void:
	hull = h
	mods = m
	design = d
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	# Drafting film: frame and a 24 px grid.
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2(1, 1)), Pal.LINE, false, 1.0)
	var grid := Pal.with_alpha(Pal.LINE, 0.35)
	var gx := 24.0
	while gx < w:
		draw_line(Vector2(gx, 1), Vector2(gx, h - 1), grid, 1.0)
		gx += 24.0
	var gy := 24.0
	while gy < h:
		draw_line(Vector2(1, gy), Vector2(w - 1, gy), grid, 1.0)
		gy += 24.0
	if hull < 0 or hull >= SHAPES.size():
		return
	var shape: Array = SHAPES[hull]
	var pts := PackedVector2Array()
	for p in shape:
		var v: Vector2 = p
		pts.append(Vector2(v.x * w, v.y * h))
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_colored_polygon(pts, Pal.with_alpha(Pal.CREAM, 0.05))
	draw_polyline(outline, Pal.CREAM, 1.5)
	draw_dashed_line(Vector2(0.04 * w, 0.5 * h), Vector2(0.9 * w, 0.5 * h), Pal.with_alpha(Pal.CREAM, 0.3), 1.0, 6.0)
	var slots: Array = Rules.HULLS[hull]["slots"]
	var drives: Array[int] = []
	var ext: Array[int] = []
	var inner: Array[int] = []
	for i in slots.size():
		match int(slots[i]):
			Rules.SLOT_DRIVE:
				drives.append(i)
			Rules.SLOT_EXT:
				ext.append(i)
			_:
				inner.append(i)
	var x0 := pts[0].x
	var x1 := pts[shape.size() >> 1].x
	# Drives at the stern, stacked, with exhaust ticks.
	for k in drives.size():
		var y := h * 0.5 + (float(k) - float(drives.size() - 1) * 0.5) * (BOX.y + 8.0)
		var r := Rect2(Vector2(x0 - BOX.x * 0.75, y - BOX.y * 0.5), BOX)
		_slot(r, drives[k], Pal.ORANGE)
		for t in 3:
			var ty := y + (float(t) - 1.0) * 6.0
			draw_line(Vector2(r.position.x - 16.0, ty), Vector2(r.position.x - 5.0, ty), Pal.ORANGE_DIM, 1.0)
	# External mounts alternate above and below the hull, each with a leader to the hull edge.
	var span := x1 - x0 - BOX.x * 1.6
	var top_count := (ext.size() + 1) >> 1
	var bottom_count := ext.size() >> 1
	for k in ext.size():
		var top := k % 2 == 0
		var n_side := top_count if top else bottom_count
		var x := x0 + BOX.x * 0.9 + span * (float(k >> 1) + 0.5) / maxf(1.0, float(n_side))
		var edge := _edge_y(pts, x, top)
		var y2 := edge - 34.0 if top else edge + 34.0
		var r2 := Rect2(Vector2(x - BOX.x * 0.5, y2 - BOX.y * 0.5), BOX)
		_slot(r2, ext[k], Pal.CREAM)
		var from := Vector2(x, r2.end.y) if top else Vector2(x, r2.position.y)
		draw_line(from, Vector2(x, edge), Pal.with_alpha(Pal.CREAM, 0.5), 1.0)
		draw_circle(Vector2(x, edge), 2.0, Pal.CREAM)
	# Internal bays along the keel.
	for k in inner.size():
		var x3 := x0 + BOX.x * 0.9 + span * (float(k) + 0.5) / maxf(1.0, float(inner.size()))
		_slot(Rect2(Vector2(x3 - BOX.x * 0.5, h * 0.5 - BOX.y * 0.5), BOX), inner[k], Pal.CREAM)
	# Title block and legend in the right margin.
	var bold := Pal.mono_bold()
	var font := Pal.mono()
	var hull_name: String = Rules.HULLS[hull]["name"]
	draw_string(bold, Vector2(14, 22), "%s CLASS HULL  /  %d SLOTS" % [hull_name, slots.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Pal.CREAM)
	draw_string(font, Vector2(14, 38), "SIDE ELEVATION, NOT TO SCALE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Pal.FAINT)
	var lx := w - 210.0
	var ly := 22.0
	var seen := {}
	for i in mods.size():
		var m := mods[i]
		if m < 0 or seen.has(m):
			continue
		seen[m] = true
		draw_string(bold, Vector2(lx, ly), CODES[m], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Pal.CREAM)
		draw_string(font, Vector2(lx + 44.0, ly), str(Rules.MODULES[m]["name"]), HORIZONTAL_ALIGNMENT_LEFT, 160, 10, Pal.DIM)
		ly += 15.0
	if design != null:
		var line := "MASS %d   SPEED %.1f LY/CYCLE   HULL %d   ATTACK %d   POWER %+d" % [design.mass, design.speed, design.hp, design.attack, design.power]
		draw_string(font, Vector2(14, h - 14), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Pal.DIM)
		if not design.is_valid():
			draw_string(bold, Vector2(w - 230, h - 14), "NOT BUILDABLE", HORIZONTAL_ALIGNMENT_RIGHT, 216, 12, Pal.ALERT)


## The top (or bottom) edge of the hull outline at x.
func _edge_y(pts: PackedVector2Array, x: float, top: bool) -> float:
	var best := INF if top else -INF
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		if absf(b.x - a.x) < 0.001:
			continue
		var lo := minf(a.x, b.x)
		var hi := maxf(a.x, b.x)
		if x < lo or x > hi:
			continue
		var y := lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
		best = minf(best, y) if top else maxf(best, y)
	if is_inf(best):
		return size.y * 0.5
	return best


func _slot(r: Rect2, i: int, col: Color) -> void:
	var m := mods[i] if i < mods.size() else -1
	var font := Pal.mono_bold()
	if m < 0:
		var corners: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for k in 4:
			draw_dashed_line(corners[k], corners[(k + 1) % 4], Pal.FAINT, 1.0, 3.0)
		draw_string(Pal.mono(), r.position + Vector2(0, r.size.y * 0.5 + 4), "%02d" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 10, Pal.FAINT)
		return
	draw_rect(r, Pal.INK, true)
	draw_rect(r, col, false, 1.0)
	draw_string(font, r.position + Vector2(0, r.size.y * 0.5 + 4), CODES[m], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, col)
