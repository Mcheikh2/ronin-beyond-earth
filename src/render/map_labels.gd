class_name MapLabels
extends Control
## Screen-space lettering over the galaxy chart: star names (thinned so they never overlap), ring
## distances, the selected fleet's destination and travel time, and a scale bar. Drawn in screen space so
## text stays crisp and the same size at every zoom.

var view: GalaxyView
var session: Session
var _font: Font
var _font_b: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = Pal.mono()
	_font_b = Pal.mono_bold()


func bind(v: GalaxyView, s: Session) -> void:
	view = v
	session = s
	view.camera_moved.connect(queue_redraw)
	session.changed.connect(queue_redraw)
	session.selection_changed.connect(queue_redraw)
	queue_redraw()


func _draw() -> void:
	if view == null or session == null or not view.is_visible_in_tree():
		return
	var st := session.st
	var g := st.galaxy
	var rect := get_viewport_rect().grow(-4.0)
	var zoom := view.zoom_level()
	var rel := zoom / view.fit_zoom()
	# Ring distances along the top spoke.
	var r := GalaxyView.RING_STEP
	while r <= g.radius * 1.1 + 0.1:
		var p := view.world_to_screen(Vector2(0, -r))
		if rect.has_point(p):
			draw_string(_font, p + Vector2(4, -3), "%d LY" % int(r), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Pal.FAINT)
		r += GalaxyView.RING_STEP
	# Star names by priority; a coarse occupancy grid keeps them apart.
	var taken := {}
	var order: Array = []
	for s in g.star_count:
		var k := st.known[st.idx(0, s)]
		if k == GameState.K_UNKNOWN:
			continue
		var pri := 0
		var o := session.owner_shown(s)
		if s == session.selected_star:
			pri = 100
		elif g.home_star.has(s) and o >= 0:
			pri = 80
		elif o == 0:
			pri = 60
		elif o > 0:
			pri = 50
		elif k >= GameState.K_SURVEYED:
			pri = 30
		else:
			pri = 10
		var need := 0.0
		if pri < 50:
			need = 2.6 if pri <= 10 else 1.7
		if rel < need:
			continue
		var sp := view.world_to_screen(g.star_pos[s])
		if not rect.has_point(sp):
			continue
		order.append([pri, s, sp])
	order.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	for item in order:
		var s2: int = item[1]
		var sp2: Vector2 = item[2]
		var name := g.star_name[s2]
		var size := 12 if int(item[0]) >= 50 else 11
		var w := _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at := sp2 + Vector2(9, 4)
		var box := Rect2(at + Vector2(-2, -size), Vector2(w + 4, size + 4))
		var cells := _cells_of(box)
		var clash := false
		for c in cells:
			if taken.has(c):
				clash = true
				break
		if clash and int(item[0]) < 100:
			continue
		for c in cells:
			taken[c] = true
		var o2 := session.owner_shown(s2)
		var col := Pal.DIM
		if o2 >= 0:
			col = Pal.civ(st, o2).lerp(Pal.CREAM, 0.35)
		elif st.known[st.idx(0, s2)] >= GameState.K_SURVEYED:
			col = Pal.CREAM
		if s2 == session.selected_star:
			col = Pal.WHITE
		draw_string(_font_b if int(item[0]) >= 80 else _font, at, name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	# Fleet stacks at a star: a count when more than one is there.
	var stacks := {}
	for f in view.fleets_drawn():
		if st.fl_next[f] >= 0:
			continue
		var key := st.fl_star[f]
		stacks[key] = int(stacks.get(key, 0)) + 1
	for s3 in stacks.keys():
		if int(stacks[s3]) < 2:
			continue
		var p3 := view.world_to_screen(g.star_pos[int(s3)]) + Vector2(8, -13)
		if rect.has_point(p3):
			draw_string(_font, p3, "x%d" % int(stacks[s3]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Pal.CREAM)
	# The selected fleet's destination and travel time.
	var f0 := session.selected_fleet
	if session.fleet_alive(f0) and st.fl_owner[f0] == 0:
		var dest := st.fl_dest[f0]
		var e := view.eta(f0)
		if dest >= 0 and e > 0:
			var p4 := view.world_to_screen(g.star_pos[dest]) + Vector2(10, 18)
			draw_string(_font_b, p4, "ETA %d" % e, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Pal.ORANGE)
	# Scale bar, bottom centre.
	var ly := _nice_length(140.0 / zoom)
	var px := ly * zoom
	var base := Vector2(size.x * 0.5 - px * 0.5, size.y - 22.0)
	draw_line(base, base + Vector2(px, 0), Pal.DIM, 1.0)
	draw_line(base, base + Vector2(0, -5), Pal.DIM, 1.0)
	draw_line(base + Vector2(px, 0), base + Vector2(px, -5), Pal.DIM, 1.0)
	draw_string(_font, base + Vector2(0, -8), "%s LY" % _fmt(ly), HORIZONTAL_ALIGNMENT_CENTER, px, 10, Pal.DIM)


func _cells_of(r: Rect2) -> Array:
	var out: Array = []
	var x0 := floori(r.position.x / 24.0)
	var x1 := floori(r.end.x / 24.0)
	var y0 := floori(r.position.y / 12.0)
	var y1 := floori(r.end.y / 12.0)
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			out.append(Vector2i(x, y))
	return out


func _nice_length(v: float) -> float:
	var steps := [0.5, 1.0, 2.0, 5.0, 10.0, 20.0, 25.0, 50.0, 100.0]
	var best: float = steps[0]
	for s in steps:
		if s <= v:
			best = s
	return best


func _fmt(v: float) -> String:
	return str(int(v)) if v >= 1.0 else "%.1f" % v
