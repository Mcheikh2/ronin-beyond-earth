class_name BattleChart
extends Control
## Hull points of each side after every round of one engagement, as a plotted chart: rounds along the
## bottom, hull points up the side, one line per side in its civilisation's colour.

var series: Array = []
var colors: Array[Color] = []
var names: PackedStringArray = PackedStringArray()


func _ready() -> void:
	custom_minimum_size = Vector2(520, 210)


func show_report(st: GameState, rep: Dictionary) -> void:
	series = rep.get("series", [])
	colors.clear()
	names = PackedStringArray()
	for side in rep.get("sides", []):
		var sd: Dictionary = side
		colors.append(Pal.civ(st, int(sd["owner"])))
		names.append(str(sd["name"]))
	queue_redraw()


func _draw() -> void:
	var font := Pal.mono()
	var area := Rect2(Vector2(56, 12), size - Vector2(56 + 150, 12 + 30))
	draw_rect(area, Pal.LINE, false, 1.0)
	if series.is_empty():
		return
	var top := 1.0
	for row in series:
		for v in row:
			top = maxf(top, float(v))
	top = _nice(top)
	for k in 5:
		var y := area.end.y - area.size.y * float(k) / 4.0
		draw_line(Vector2(area.position.x - 4, y), Vector2(area.end.x, y), Pal.with_alpha(Pal.LINE, 0.5 if k > 0 else 1.0), 1.0)
		draw_string(font, Vector2(0, y + 4), "%d" % int(top * float(k) / 4.0), HORIZONTAL_ALIGNMENT_RIGHT, area.position.x - 8, 10, Pal.DIM)
	var rounds := series.size() - 1
	for r in series.size():
		var x := area.position.x + area.size.x * (float(r) / float(maxi(1, rounds)))
		draw_line(Vector2(x, area.end.y), Vector2(x, area.end.y + 4), Pal.DIM, 1.0)
		draw_string(font, Vector2(x - 20, area.end.y + 18), "R%d" % r if r > 0 else "START", HORIZONTAL_ALIGNMENT_CENTER, 40, 10, Pal.DIM)
	for s in colors.size():
		var pts := PackedVector2Array()
		for r in series.size():
			var row: Array = series[r]
			var v := float(row[s]) if s < row.size() else 0.0
			pts.append(Vector2(area.position.x + area.size.x * float(r) / float(maxi(1, rounds)), area.end.y - area.size.y * v / top))
		if pts.size() == 1:
			pts.append(pts[0] + Vector2(area.size.x, 0))
		draw_polyline(pts, colors[s], 1.5, true)
		for p in pts:
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), colors[s], true)
		var ly := area.position.y + 14.0 + 18.0 * float(s)
		draw_line(Vector2(area.end.x + 14, ly - 4), Vector2(area.end.x + 34, ly - 4), colors[s], 1.5)
		draw_string(font, Vector2(area.end.x + 40, ly), names[s], HORIZONTAL_ALIGNMENT_LEFT, 110, 11, colors[s])
	draw_string(font, Vector2(area.position.x, area.position.y - 2), "HULL POINTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Pal.FAINT)


static func _nice(v: float) -> float:
	var p := pow(10.0, floorf(log(v) / log(10.0)))
	for m in [1.0, 2.0, 2.5, 5.0, 10.0]:
		if v <= p * float(m):
			return p * float(m)
	return v
