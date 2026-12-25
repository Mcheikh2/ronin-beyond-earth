class_name Emblem
extends Control
## A civilisation's mark, drawn in hairlines like a chart symbol: the Directorate's sighting ring, the
## Vell's lattice, the Oruun's tide arcs and the Tavhar's talons. Unmet civilisations show a dotted ring.

var species := -1
var color := Pal.CREAM


func _init(sp: int = -1, col: Color = Pal.CREAM, px: float = 44.0) -> void:
	species = sp
	color = col
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 2.0
	match species:
		0:
			draw_arc(c, r, 0.0, TAU, 48, color, 1.5, true)
			draw_arc(c, r * 0.45, 0.0, TAU, 32, color, 1.0, true)
			for k in 4:
				var d := Vector2.from_angle(k * PI * 0.5)
				draw_line(c + d * r * 0.6, c + d * r * 1.15, color, 1.0)
		1:
			var hexa := PackedVector2Array()
			for k in 7:
				hexa.append(c + Vector2.from_angle(PI / 6.0 + k * PI / 3.0) * r)
			draw_polyline(hexa, color, 1.5, true)
			for k in 3:
				var d2 := Vector2.from_angle(PI / 6.0 + k * PI / 3.0) * r
				draw_line(c - d2, c + d2, Pal.with_alpha(color, 0.6), 1.0)
			draw_circle(c, r * 0.12, color)
		2:
			for k in 3:
				var rr := r * (0.4 + 0.3 * float(k))
				draw_arc(c + Vector2(0, r * 0.35), rr, PI * 1.15, PI * 1.85, 24, color, 1.5 if k == 2 else 1.0, true)
			draw_line(c + Vector2(-r, r * 0.55), c + Vector2(r, r * 0.55), color, 1.0)
		3:
			for k in 3:
				var x := (float(k) - 1.0) * r * 0.55
				draw_polyline(PackedVector2Array([c + Vector2(x - r * 0.22, -r * 0.6), c + Vector2(x + r * 0.18, 0.0), c + Vector2(x - r * 0.22, r * 0.6)]), color, 1.5, true)
			draw_arc(c, r, 0.0, TAU, 48, Pal.with_alpha(color, 0.5), 1.0, true)
		_:
			var n := 24
			for k in n:
				if k % 2 == 0:
					draw_arc(c, r, TAU * k / n, TAU * (k + 1) / n, 4, Pal.FAINT, 1.0, true)
			draw_string(Pal.mono(), c + Vector2(-4, 4), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Pal.FAINT)
