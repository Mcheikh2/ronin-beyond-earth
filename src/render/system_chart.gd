class_name SystemChart
extends Control
## A star system drawn as a planning chart: the star on the left edge, orbits as concentric arcs on a
## square-root distance scale, the habitable zone hatched, the asteroid belt dotted, planets marked by
## type and size with leader-line labels, and ownership rings in the holder's colour.

signal picked(kind: int, index: int)

const ANGLES := [-0.34, 0.3, -0.1, 0.42, -0.46, 0.14, -0.24, 0.36, -0.4, 0.05]

var session: Session
var star := -1
var sel_kind := -1
var sel_index := -1
var _hits: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func show_star(s: Session, star_index: int) -> void:
	session = s
	star = star_index
	sel_kind = -1
	sel_index = -1
	queue_redraw()


func select(kind: int, index: int) -> void:
	sel_kind = kind
	sel_index = index
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var p := (event as InputEventMouseButton).position
		var best: Array = []
		var best_d := 18.0
		for h in _hits:
			var d := p.distance_to(h[2])
			if d < best_d:
				best_d = d
				best = h
		if not best.is_empty():
			picked.emit(int(best[0]), int(best[1]))
			accept_event()


func _radius(a: float, a_max: float) -> float:
	return 70.0 + (size.x - 190.0) * sqrt(clampf(a / a_max, 0.0, 1.0))


func _draw() -> void:
	_hits.clear()
	if session == null or star < 0:
		return
	var st := session.st
	var g := st.galaxy
	var font := Pal.mono()
	var h := size.y
	var c := Vector2(36.0, h * 0.5)
	var cls := g.star_class[star]
	var tint: Color = Pal.STAR_TINT[cls]
	# Frame ticks along the top and bottom edges, as on a printed chart.
	for x in range(0, int(size.x), 20):
		var tl := 6.0 if x % 100 == 0 else 3.0
		draw_line(Vector2(x, 0), Vector2(x, tl), Pal.LINE, 1.0)
		draw_line(Vector2(x, h), Vector2(x, h - tl), Pal.LINE, 1.0)
	draw_circle(c, 15.0, Pal.with_alpha(tint, 0.95))
	draw_arc(c, 21.0, 0.0, TAU, 48, Pal.with_alpha(tint, 0.5), 1.0)
	var known := st.known[st.idx(0, star)]
	if known < GameState.K_SURVEYED:
		draw_string(font, c + Vector2(60, -8), "NOT SURVEYED", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Pal.DIM)
		draw_string(font, c + Vector2(60, 16), "Orbits, planets and resources appear once a ship with a survey lab surveys %s." % g.star_name[star],
			HORIZONTAL_ALIGNMENT_LEFT, size.x - 120, 13, Pal.FAINT)
		return
	var planets := g.planets_of(star)
	var belts := g.belts_of(star)
	var a_max := 0.5
	for p in planets:
		a_max = maxf(a_max, g.planet_orbit[p])
	for b in belts:
		a_max = maxf(a_max, g.belt_orbit[b])
	a_max *= 1.06
	# Habitable zone of the star (inner and outer edges from its luminosity).
	var lum := Rules.luminosity(g.star_temp[star])
	var hz_in := _radius(sqrt(lum) * 0.95, a_max)
	var hz_out := _radius(sqrt(lum) * 1.37, a_max)
	var span := 1.15
	if hz_in < size.x:
		var rr := hz_in
		while rr < minf(hz_out, size.x * 1.5):
			draw_arc(c, rr, -span, span, 64, Pal.with_alpha(Pal.CREAM, 0.07), 1.0)
			rr += 3.0
		draw_arc(c, hz_in, -span, span, 96, Pal.with_alpha(Pal.CREAM, 0.25), 1.0)
		draw_arc(c, hz_out, -span, span, 96, Pal.with_alpha(Pal.CREAM, 0.25), 1.0)
		var lab := c + Vector2.from_angle(-span) * ((hz_in + hz_out) * 0.5)
		draw_string(font, lab + Vector2(-30, -6), "HABITABLE ZONE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Pal.DIM)
	# Distance scale along the axis.
	draw_line(c + Vector2(24, 0), Vector2(size.x - 30, c.y), Pal.with_alpha(Pal.LINE, 0.8), 1.0)
	for au in [0.25, 0.5, 1.0, 2.0, 5.0, 10.0, 20.0, 40.0]:
		if au > a_max:
			break
		var x := c.x + _radius(au, a_max)
		draw_line(Vector2(x, c.y - 4), Vector2(x, c.y + 4), Pal.LINE_2, 1.0)
		draw_string(font, Vector2(x + 3, c.y + 14), ("%s AU" % str(au)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Pal.FAINT)
	# Belts: dotted arcs.
	for b in belts:
		var r := _radius(g.belt_orbit[b], a_max)
		var ang := -span
		while ang <= span:
			draw_circle(c + Vector2.from_angle(ang) * r, 1.1, Pal.with_alpha(Pal.CREAM, 0.55))
			ang += 0.018
		var bp := c + Vector2.from_angle(span * 0.82) * r
		var bo := st.belt_outpost[b]
		draw_string(font, bp + Vector2(8, 4), "BELT  ORE %d" % g.belt_ore[b], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Pal.CREAM)
		if bo >= 0:
			var oc := Pal.civ(st, st.out_owner[bo])
			draw_rect(Rect2(bp + Vector2(-4, -4), Vector2(8, 8)), oc, false, 1.5)
		if sel_kind == 1 and sel_index == b:
			_brackets(bp, 10.0)
		_hits.append([1, b, bp])
	# Planets.
	for i in planets.size():
		var p := planets[i]
		var r2 := _radius(g.planet_orbit[p], a_max)
		draw_arc(c, r2, -span, span, 128, Pal.with_alpha(Pal.LINE_2, 0.9), 1.0)
		var pos := c + Vector2.from_angle(float(ANGLES[i % ANGLES.size()])) * r2
		var rad := 3.0 + float(g.planet_size[p]) * 2.0
		_planet_glyph(pos, rad, g.planet_type[p])
		var col_i := st.planet_colony[p]
		var out_i := st.planet_outpost[p]
		if col_i >= 0:
			var oc2 := Pal.civ(st, st.col_owner[col_i])
			draw_arc(pos, rad + 4.0, 0.0, TAU, 32, oc2, 2.0)
			if st.col_home[col_i] == st.col_owner[col_i]:
				draw_arc(pos, rad + 7.5, 0.0, TAU, 32, oc2, 1.0)
		elif out_i >= 0:
			draw_rect(Rect2(pos + Vector2(rad + 2, -rad - 8), Vector2(7, 7)), Pal.civ(st, st.out_owner[out_i]), true)
		if sel_kind == 0 and sel_index == p:
			_brackets(pos, rad + 10.0)
		var label_pos := pos + Vector2(rad + 12, -4)
		draw_line(pos + Vector2(rad + 2, 0), label_pos + Vector2(-3, 0), Pal.with_alpha(Pal.LINE_2, 0.9), 1.0)
		var roman := g.planet_name[p].get_slice(" ", g.planet_name[p].get_slice_count(" ") - 1)
		var line1 := "%s  %s  %s" % [roman, Rules.PLANET_CODES[g.planet_type[p]], Rules.SIZE_NAMES[g.planet_size[p]]]
		draw_string(font, label_pos + Vector2(0, 0), line1, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Pal.WHITE if col_i >= 0 else Pal.CREAM)
		var hab := st.habitability(0, p)
		var line2 := "HAB %.2f" % hab if hab > 0.0 else "UNINHABITABLE"
		line2 += "   %d/%d/%d" % [g.planet_ore[p], g.planet_vol[p], g.planet_iso[p]]
		draw_string(font, label_pos + Vector2(0, 14), line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Pal.ORANGE if hab >= 0.5 else Pal.DIM)
		_hits.append([0, p, pos])


func _planet_glyph(pos: Vector2, r: float, type: int) -> void:
	match type:
		Rules.P_TEMPERATE, Rules.P_OCEAN:
			draw_circle(pos, r, Pal.CREAM)
			if type == Rules.P_OCEAN:
				draw_arc(pos, r * 0.55, 0.0, TAU, 24, Pal.INK, 1.0)
		Rules.P_ARID, Rules.P_TUNDRA:
			draw_circle(pos, r, Pal.with_alpha(Pal.CREAM, 0.55))
			draw_arc(pos, r, 0.0, TAU, 32, Pal.CREAM, 1.0)
		Rules.P_ICE:
			draw_arc(pos, r, 0.0, TAU, 32, Pal.WHITE, 1.0)
			draw_line(pos + Vector2(-r * 0.6, 0), pos + Vector2(r * 0.6, 0), Pal.WHITE, 1.0)
		Rules.P_GAS:
			draw_arc(pos, r, 0.0, TAU, 40, Pal.CREAM, 1.0)
			for k in [-0.45, 0.0, 0.45]:
				var y := r * float(k)
				var half := sqrt(maxf(0.0, r * r - y * y)) * 0.92
				draw_line(pos + Vector2(-half, y), pos + Vector2(half, y), Pal.with_alpha(Pal.CREAM, 0.7), 1.0)
		Rules.P_MOLTEN:
			draw_circle(pos, r, Pal.with_alpha(Pal.ORANGE_DIM, 0.8))
			draw_arc(pos, r, 0.0, TAU, 32, Pal.CREAM, 1.0)
		_:
			draw_circle(pos, r, Pal.with_alpha(Pal.DIM, 0.6))
			draw_arc(pos, r, 0.0, TAU, 32, Pal.DIM, 1.0)


func _brackets(c: Vector2, r: float) -> void:
	var l := 5.0
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := c + Vector2(sx * r, sy * r)
			draw_line(corner, corner - Vector2(sx * l, 0), Pal.ORANGE, 1.5)
			draw_line(corner, corner - Vector2(0, sy * l), Pal.ORANGE, 1.5)
