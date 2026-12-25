class_name GalaxyView
extends Node2D
## The strategic galaxy chart. Stars are one MultiMesh with a glyph shader that keeps them the same size
## at every zoom; lanes, the polar grid, territory and fleets are hairlines drawn with the 2D canvas.
## Territory is the Voronoi cell of every owned star (from a Delaunay triangulation computed once per
## galaxy), hatched by a shader. Only what the player has charted is drawn: the fog of war.

signal star_picked(s: int)
signal star_opened(s: int)
signal fleet_picked(f: int)
signal move_requested(s: int)
signal camera_moved

const STAR_SHADER := preload("res://src/render/star_glyph.gdshader")
const TERRITORY_SHADER := preload("res://src/render/territory.gdshader")
const ZOOM_MAX := 40.0
const PAN_SPEED := 900.0
const RING_STEP := 20.0
## Docked fleets are drawn this far (in screen pixels) above their star, and picked there.
const DOCKED_OFFSET := Vector2(0, -11)
const FLEET_PICK_RADIUS := 8.0


class DrawLayer extends Node2D:
	var painter: Callable

	func _draw() -> void:
		if painter.is_valid():
			painter.call(self)


var session: Session
var camera: Camera2D
var _grid: DrawLayer
var _territory: DrawLayer
var _lanes: DrawLayer
var _stars: MultiMeshInstance2D
var _marks: DrawLayer
var _star_mat: ShaderMaterial
var _fit_zoom := 1.0
var _press_pos := Vector2.ZERO
var _dragging := false
var _pressed := false
var _last_click_ms := 0
var _last_click_star := -1
var _fleet_pos := {}
var _fleet_order: Array = []
var _pick_cycle := 0
# Voronoi geometry, computed once per galaxy.
var _cells: Array = []
var _edge_a := PackedInt32Array()
var _edge_b := PackedInt32Array()
var _edge_p := PackedVector2Array()
var _edge_q := PackedVector2Array()
var _cell_r := 6.0
var _median_lane := 6.0


func setup(s: Session) -> void:
	session = s
	for c in get_children():
		c.queue_free()
	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()
	_grid = _layer(_draw_grid)
	_territory = _layer(_draw_territory)
	var tm := ShaderMaterial.new()
	tm.shader = TERRITORY_SHADER
	_territory.material = tm
	_lanes = _layer(_draw_lanes)
	_stars = MultiMeshInstance2D.new()
	_star_mat = ShaderMaterial.new()
	_star_mat.shader = STAR_SHADER
	_star_mat.set_shader_parameter("ring_colors", [Pal.with_alpha(Pal.LINE_2, 0.9), Pal.SPECIES[0], Pal.SPECIES[1], Pal.SPECIES[2], Pal.SPECIES[3], Pal.NEUTRAL])
	_stars.material = _star_mat
	add_child(_stars)
	_marks = _layer(_draw_marks)
	_build_geometry()
	_build_stars()
	refresh()
	fit()


func _layer(painter: Callable) -> DrawLayer:
	var l := DrawLayer.new()
	l.painter = painter
	add_child(l)
	return l


# --- camera ---------------------------------------------------------------------------------------

func fit() -> void:
	var g := session.st.galaxy
	var vp := get_viewport_rect().size
	_fit_zoom = minf(vp.x, vp.y) / (g.radius * 2.25)
	camera.position = Vector2.ZERO
	_set_zoom(_fit_zoom)


func center_on(p: Vector2, zoom_to: float = -1.0) -> void:
	camera.position = p
	if zoom_to > 0.0:
		_set_zoom(zoom_to)
	else:
		_moved()


## Centre and zoom so that a world rectangle fills most of the screen.
func frame_rect(r: Rect2) -> void:
	var vp := get_viewport_rect().size
	var z := minf(vp.x / maxf(1.0, r.size.x * 1.25), vp.y / maxf(1.0, r.size.y * 1.4))
	camera.position = r.get_center()
	_set_zoom(z)


## The world rectangle around every star the player has charted.
func known_rect() -> Rect2:
	var st := session.st
	var r := Rect2(st.galaxy.star_pos[st.galaxy.home_star[0]], Vector2.ZERO)
	for s in st.galaxy.star_count:
		if st.known[st.idx(0, s)] >= GameState.K_CHARTED:
			r = r.expand(st.galaxy.star_pos[s])
	return r


func zoom_level() -> float:
	return camera.zoom.x


func fit_zoom() -> float:
	return _fit_zoom


func _set_zoom(z: float) -> void:
	z = clampf(z, _fit_zoom * 0.7, ZOOM_MAX)
	camera.zoom = Vector2(z, z)
	_star_mat.set_shader_parameter("zoom", z)
	_moved()


func _moved() -> void:
	var r := session.st.galaxy.radius * 1.25
	camera.position = camera.position.limit_length(r)
	_territory.queue_redraw()
	_marks.queue_redraw()
	camera_moved.emit()


func zoom_at(screen_pos: Vector2, factor: float) -> void:
	var before := screen_to_world(screen_pos)
	_set_zoom(camera.zoom.x * factor)
	var after := screen_to_world(screen_pos)
	camera.position += before - after
	_moved()


func screen_to_world(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * p


func world_to_screen(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * p


func _process(delta: float) -> void:
	if session == null or not is_visible_in_tree():
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var v := Vector2.ZERO
	if Input.is_action_pressed("pan_left"):
		v.x -= 1.0
	if Input.is_action_pressed("pan_right"):
		v.x += 1.0
	if Input.is_action_pressed("pan_up"):
		v.y -= 1.0
	if Input.is_action_pressed("pan_down"):
		v.y += 1.0
	if v != Vector2.ZERO:
		camera.position += v.normalized() * PAN_SPEED * delta / camera.zoom.x
		_moved()


func _unhandled_input(event: InputEvent) -> void:
	if session == null or not is_visible_in_tree():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_at(mb.position, 1.15)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_at(mb.position, 1.0 / 1.15)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_pressed = true
				_dragging = false
				_press_pos = mb.position
			else:
				if _pressed and not _dragging:
					_click(mb.position)
				_pressed = false
				_dragging = false
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var s := pick_star(mb.position)
			if s >= 0:
				move_requested.emit(s)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_pressed = mb.pressed
			_dragging = mb.pressed
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _pressed:
		var mm := event as InputEventMouseMotion
		if not _dragging and mm.position.distance_to(_press_pos) > 5.0:
			_dragging = true
		if _dragging:
			camera.position -= mm.relative / camera.zoom.x
			_moved()
			get_viewport().set_input_as_handled()


func _click(screen_pos: Vector2) -> void:
	var f := pick_fleet(screen_pos)
	if f >= 0:
		fleet_picked.emit(f)
		return
	var s := pick_star(screen_pos)
	var now := Time.get_ticks_msec()
	if s >= 0 and s == _last_click_star and now - _last_click_ms < 400:
		star_opened.emit(s)
	elif s >= 0:
		star_picked.emit(s)
	_last_click_star = s
	_last_click_ms = now


func pick_star(screen_pos: Vector2) -> int:
	var w := screen_to_world(screen_pos)
	return session.st.galaxy.star_at(w, 14.0 / camera.zoom.x)


## Where a fleet's marker is drawn: on its lane when under way, above its star when docked (so that the
## star glyph itself stays clickable).
func marker_position(f: int) -> Vector2:
	var p: Vector2 = _fleet_pos[f]
	if session.st.fl_next[f] < 0:
		p += DOCKED_OFFSET / camera.zoom.x
	return p


## The fleet whose marker is under the cursor; repeated clicks on a stack step through it. A click on
## the star glyph below a docked fleet picks the star, not the fleet.
func pick_fleet(screen_pos: Vector2) -> int:
	var w := screen_to_world(screen_pos)
	var r := FLEET_PICK_RADIUS / camera.zoom.x
	var hits: Array = []
	for f in _fleet_order:
		if marker_position(f).distance_to(w) <= r:
			hits.append(f)
	if hits.is_empty():
		return -1
	var mine: Array = hits.filter(func(f: int) -> bool: return session.st.fl_owner[f] == 0)
	var pool: Array = mine if not mine.is_empty() else hits
	_pick_cycle = (_pick_cycle + 1) % pool.size()
	return int(pool[_pick_cycle])


# --- state -> drawing ------------------------------------------------------------------------------

func refresh() -> void:
	if session == null:
		return
	_update_stars()
	_update_fleets()
	_lanes.queue_redraw()
	_territory.queue_redraw()
	_marks.queue_redraw()
	camera_moved.emit()


func fleet_position(f: int) -> Vector2:
	var st := session.st
	var g := st.galaxy
	if st.fl_next[f] < 0:
		return g.star_pos[st.fl_star[f]]
	var a := g.star_pos[st.fl_star[f]]
	var b := g.star_pos[st.fl_next[f]]
	var t := clampf(st.fl_progress[f] / maxf(0.001, g.lane_length(st.fl_star[f], st.fl_next[f])), 0.0, 1.0)
	return a.lerp(b, t)


## A fleet the player can see: their own, or another's at a star (or on a lane) in sensor range.
func fleet_shown(f: int) -> bool:
	var st := session.st
	if st.fl_alive[f] == 0:
		return false
	if st.fl_owner[f] == 0:
		return true
	var s := st.fl_star[f]
	if st.fl_owner[f] == Rules.NEUTRAL:
		return st.known[st.idx(0, s)] >= GameState.K_CHARTED
	if st.visible[st.idx(0, s)] == 1:
		return true
	return st.fl_next[f] >= 0 and st.visible[st.idx(0, st.fl_next[f])] == 1


func _update_fleets() -> void:
	_fleet_pos.clear()
	_fleet_order.clear()
	var st := session.st
	for f in st.fl_owner.size():
		if st.fl_owner[f] == Rules.NEUTRAL or not fleet_shown(f):
			continue
		_fleet_pos[f] = fleet_position(f)
		_fleet_order.append(f)


func fleets_drawn() -> Array:
	return _fleet_order


func _build_stars() -> void:
	var g := session.st.galaxy
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	mm.mesh = quad
	mm.instance_count = g.star_count
	_stars.multimesh = mm


func _update_stars() -> void:
	var st := session.st
	var g := st.galaxy
	var mm := _stars.multimesh
	for s in g.star_count:
		var k := st.known[st.idx(0, s)]
		var vis := st.visible[st.idx(0, s)] == 1
		var cls := g.star_class[s]
		var core: float = Pal.STAR_CORE[cls]
		var col: Color = Pal.STAR_TINT[cls]
		var ring := 0
		var ring_col := 0
		var quad := 26.0
		if k == GameState.K_UNKNOWN:
			core = 1.0
			col = Pal.with_alpha(Pal.DIM, 0.55)
			quad = 6.0
		else:
			col.a = 1.0 if vis else (0.78 if k >= GameState.K_VISITED else 0.6)
			if k == GameState.K_CHARTED:
				core *= 0.8
			if k >= GameState.K_SURVEYED:
				ring = 1
			var o := session.owner_shown(s)
			if o >= 0:
				ring = 1
				ring_col = 1 + st.emp_species[o]
				for e in st.empire_count:
					if g.home_star[e] == s and st.star_owner[s] == e:
						ring = 2
		mm.set_instance_transform_2d(s, Transform2D(0.0, Vector2(quad, quad), 0.0, g.star_pos[s]))
		mm.set_instance_color(s, col)
		mm.set_instance_custom_data(s, Color(quad, core, float(ring), float(ring_col)))


# --- Voronoi territory ------------------------------------------------------------------------------

@warning_ignore("integer_division")
func _build_geometry() -> void:
	var g := session.st.galaxy
	var pts := g.star_pos
	var lens := Array(g.lane_len)
	lens.sort()
	_median_lane = float(lens[lens.size() >> 1]) if not lens.is_empty() else 6.0
	_cell_r = _median_lane * 0.85
	var tris := Geometry2D.triangulate_delaunay(pts)
	var ntri := int(tris.size() / 3.0)
	var cc := PackedVector2Array()
	cc.resize(ntri)
	for t in ntri:
		cc[t] = _circumcenter(pts[tris[t * 3]], pts[tris[t * 3 + 1]], pts[tris[t * 3 + 2]])
	var per_star: Array = []
	per_star.resize(g.star_count)
	for s in g.star_count:
		per_star[s] = PackedVector2Array()
	var edges := {}
	for t in ntri:
		for k in 3:
			var a := tris[t * 3 + k]
			var b := tris[t * 3 + (k + 1) % 3]
			var c := tris[t * 3 + (k + 2) % 3]
			var key := mini(a, b) * g.star_count + maxi(a, b)
			if edges.has(key):
				(edges[key] as Array).append(t)
			else:
				edges[key] = [t, c]
			var arr: PackedVector2Array = per_star[a]
			arr.append(cc[t])
			per_star[a] = arr
	_edge_a.clear()
	_edge_b.clear()
	_edge_p.clear()
	_edge_q.clear()
	for key in edges.keys():
		var a2: int = int(key) / g.star_count
		var b2: int = int(key) % g.star_count
		var info: Array = edges[key]
		var p := cc[int(info[0])]
		var q: Vector2
		if info.size() >= 3:
			q = cc[int(info[2])]
		else:
			# A hull edge: its Voronoi edge is a ray pointing away from the triangle's third star.
			var third := pts[int(info[1])]
			var mid := (pts[a2] + pts[b2]) * 0.5
			var n := (pts[b2] - pts[a2]).orthogonal().normalized()
			if n.dot(mid - third) < 0.0:
				n = -n
			q = p + n * _cell_r * 6.0
			var arr_a: PackedVector2Array = per_star[a2]
			arr_a.append(q)
			per_star[a2] = arr_a
			var arr_b: PackedVector2Array = per_star[b2]
			arr_b.append(q)
			per_star[b2] = arr_b
		_edge_a.append(a2)
		_edge_b.append(b2)
		_edge_p.append(p)
		_edge_q.append(q)
	_cells.clear()
	_cells.resize(g.star_count)
	for s in g.star_count:
		var c0 := pts[s]
		var raw: PackedVector2Array = per_star[s]
		var ang: Array = []
		for v in raw:
			ang.append([(v - c0).angle(), v])
		ang.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
		var poly := PackedVector2Array()
		for item in ang:
			poly.append(_clamp_to(c0, item[1]))
		_cells[s] = poly


func _circumcenter(a: Vector2, b: Vector2, c: Vector2) -> Vector2:
	var d := 2.0 * (a.x * (b.y - c.y) + b.x * (c.y - a.y) + c.x * (a.y - b.y))
	if absf(d) < 1e-9:
		return (a + b + c) / 3.0
	var a2 := a.length_squared()
	var b2 := b.length_squared()
	var c2 := c.length_squared()
	return Vector2((a2 * (b.y - c.y) + b2 * (c.y - a.y) + c2 * (a.y - b.y)) / d,
		(a2 * (c.x - b.x) + b2 * (a.x - c.x) + c2 * (b.x - a.x)) / d)


func _clamp_to(center: Vector2, v: Vector2) -> Vector2:
	var d := v - center
	if d.length() > _cell_r:
		return center + d.normalized() * _cell_r
	return v


func _draw_territory(layer: Node2D) -> void:
	if session == null:
		return
	var st := session.st
	var g := st.galaxy
	var owner := PackedInt32Array()
	owner.resize(g.star_count)
	for s in g.star_count:
		owner[s] = session.owner_shown(s)
		if owner[s] >= 0:
			var poly: PackedVector2Array = _cells[s]
			if poly.size() >= 3:
				layer.draw_colored_polygon(poly, Pal.with_alpha(Pal.civ(st, owner[s]), 0.2))
	var width := 1.6 / camera.zoom.x
	var inset := _median_lane * 0.06
	for i in _edge_a.size():
		var a := _edge_a[i]
		var b := _edge_b[i]
		if owner[a] == owner[b]:
			continue
		for side in [a, b]:
			var o: int = owner[side]
			if o < 0:
				continue
			var c := g.star_pos[side]
			var p := _clamp_to(c, _edge_p[i])
			var q := _clamp_to(c, _edge_q[i])
			p += (c - p).normalized() * inset
			q += (c - q).normalized() * inset
			layer.draw_line(p, q, Pal.with_alpha(Pal.civ(st, o), 0.9), width)


# --- lanes, grid, marks ------------------------------------------------------------------------------

func _draw_grid(layer: Node2D) -> void:
	if session == null:
		return
	var g := session.st.galaxy
	var col := Pal.with_alpha(Pal.LINE, 0.55)
	var r_max := ceilf(g.radius * 1.1 / RING_STEP) * RING_STEP
	var r := RING_STEP
	while r <= r_max + 0.1:
		layer.draw_arc(Vector2.ZERO, r, 0.0, TAU, 160, col, -1.0)
		r += RING_STEP
	for i in 12:
		var dir := Vector2.from_angle(TAU * i / 12.0)
		layer.draw_line(dir * RING_STEP * 0.5, dir * r_max, col, -1.0)
	for i in 72:
		var dir2 := Vector2.from_angle(TAU * i / 72.0)
		var len := 2.5 if i % 6 == 0 else 1.2
		layer.draw_line(dir2 * r_max, dir2 * (r_max + len), col, -1.0)
	layer.draw_line(Vector2(-3, 0), Vector2(3, 0), col, -1.0)
	layer.draw_line(Vector2(0, -3), Vector2(0, 3), col, -1.0)


func _draw_lanes(layer: Node2D) -> void:
	if session == null:
		return
	var st := session.st
	var g := st.galaxy
	var dim := PackedVector2Array()
	var lit := PackedVector2Array()
	for i in g.lane_a.size():
		var a := g.lane_a[i]
		var b := g.lane_b[i]
		if st.known[st.idx(0, a)] == GameState.K_UNKNOWN or st.known[st.idx(0, b)] == GameState.K_UNKNOWN:
			continue
		if st.supplied[st.idx(0, a)] == 1 and st.supplied[st.idx(0, b)] == 1:
			lit.append(g.star_pos[a])
			lit.append(g.star_pos[b])
		else:
			dim.append(g.star_pos[a])
			dim.append(g.star_pos[b])
	if not dim.is_empty():
		layer.draw_multiline(dim, Pal.with_alpha(Pal.LINE_2, 0.75), -1.0)
	if not lit.is_empty():
		layer.draw_multiline(lit, Pal.with_alpha(Pal.CREAM, 0.42), -1.0)


func _draw_marks(layer: Node2D) -> void:
	if session == null:
		return
	var st := session.st
	var g := st.galaxy
	var z := camera.zoom.x
	var px := 1.0 / z
	# Sentinel posts on charted stars and anomaly signals not yet surveyed.
	for f in st.fl_owner.size():
		if st.fl_alive[f] == 1 and st.fl_owner[f] == Rules.NEUTRAL and st.known[st.idx(0, st.fl_star[f])] >= GameState.K_CHARTED:
			var c := g.star_pos[st.fl_star[f]]
			var r := 9.0 * px
			var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0), c + Vector2(0, -r)])
			layer.draw_polyline(pts, Pal.with_alpha(Pal.NEUTRAL, 0.85), 1.0 * px)
	for s in g.star_count:
		if st.anomaly[s] > 0 and st.known[st.idx(0, s)] >= GameState.K_CHARTED and st.known[st.idx(0, s)] < GameState.K_SURVEYED:
			var c2 := g.star_pos[s] + Vector2(7, -7) * px
			layer.draw_line(c2 + Vector2(-3, 0) * px, c2 + Vector2(3, 0) * px, Pal.CREAM, 1.0 * px)
			layer.draw_line(c2 + Vector2(0, -3) * px, c2 + Vector2(0, 3) * px, Pal.CREAM, 1.0 * px)
	# The selected fleet's course, with a tick at every cycle of travel.
	var sf := session.selected_fleet
	if session.fleet_alive(sf) and st.fl_owner[sf] == 0:
		_draw_route(layer, sf, px)
	# Fleets.
	for f in _fleet_order:
		var p: Vector2 = _fleet_pos[f]
		var o := st.fl_owner[f]
		var dir := Vector2.UP
		if st.fl_next[f] >= 0:
			dir = (g.star_pos[st.fl_next[f]] - g.star_pos[st.fl_star[f]]).normalized()
		var off := DOCKED_OFFSET * px if st.fl_next[f] < 0 else Vector2.ZERO
		var tip := p + off + dir * 6.0 * px
		var side := dir.orthogonal() * 4.5 * px
		var back := p + off - dir * 3.5 * px
		var tri := PackedVector2Array([tip, back + side, back - side])
		var col := Pal.civ(st, o)
		if o == 0:
			layer.draw_colored_polygon(tri, col)
		else:
			layer.draw_colored_polygon(tri, Pal.with_alpha(col, 0.35))
			tri.append(tip)
			layer.draw_polyline(tri, col, 1.0 * px)
		if f == sf:
			layer.draw_arc(p + off, 9.0 * px, 0.0, TAU, 24, Pal.WHITE, 1.0 * px)
	# The selected star: chart corner brackets.
	var s0 := session.selected_star
	if s0 >= 0:
		var c3 := g.star_pos[s0]
		var r3 := 12.0 * px
		var l3 := 5.0 * px
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var corner := c3 + Vector2(sx * r3, sy * r3)
				layer.draw_line(corner, corner - Vector2(sx * l3, 0), Pal.ORANGE, 1.4 * px)
				layer.draw_line(corner, corner - Vector2(0, sy * l3), Pal.ORANGE, 1.4 * px)


func _draw_route(layer: Node2D, f: int, px: float) -> void:
	var st := session.st
	var g := st.galaxy
	var path: PackedInt32Array = st.fl_path[f]
	var pts := PackedVector2Array([fleet_position(f)])
	if st.fl_next[f] >= 0:
		pts.append(g.star_pos[st.fl_next[f]])
	for s in path:
		pts.append(g.star_pos[s])
	if pts.size() < 2:
		return
	var speed := st.fleet_speed(f)
	var travelled := 0.0
	var next_tick := speed
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		layer.draw_dashed_line(a, b, Pal.ORANGE, 1.2 * px, 5.0 * px)
		var seg := a.distance_to(b)
		while speed > 0.0 and next_tick <= travelled + seg:
			var t := (next_tick - travelled) / seg
			var p := a.lerp(b, t)
			var n := (b - a).normalized().orthogonal() * 4.0 * px
			layer.draw_line(p - n, p + n, Pal.ORANGE, 1.4 * px)
			next_tick += speed
		travelled += seg
	var end := pts[pts.size() - 1]
	layer.draw_arc(end, 6.0 * px, 0.0, TAU, 20, Pal.ORANGE, 1.2 * px)


## Cycles a fleet needs to finish its current course (0 when idle).
func eta(f: int) -> int:
	return session.eta(f)
