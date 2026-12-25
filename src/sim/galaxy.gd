class_name Galaxy
extends RefCounted
## A generated galaxy: stars placed on seeded spiral arms by rejection sampling of a density field, star
## classes drawn with real main-sequence frequencies, lanes from the relative neighbourhood graph of the
## stars (plus a few short Delaunay edges for loops), planets with orbits, types and resources, asteroid
## belts, home systems, Sentinel posts and anomalies. Immutable once generated: everything that changes in
## play lives in GameState. The same (seed, size, empire count) always gives the same galaxy.

const SIZE_SMALL := 0
const SIZE_STANDARD := 1
const SIZE_LARGE := 2
const SIZE_HUGE := 3
const SIZE_NAMES := ["SMALL", "STANDARD", "LARGE", "HUGE"]
const SIZE_STARS := [260, 520, 1000, 2400]
## Lanes between neighbouring home systems: close enough to meet within the first fifty cycles.
const HOME_SEPARATION := [8, 11, 14, 20]

const ANOMALY_NONE := 0
const ANOMALY_CACHE := 1
const ANOMALY_LENS := 2
const ANOMALY_PROBE := 3
const ANOMALY_HAZARD := 4
const ANOMALY_NAMES := ["", "QUIET BUILDER CACHE", "GRAVITATIONAL LENS", "DEAD PROBE", "HAZARD FIELD"]

var seed_value: int = 0
var size_class: int = SIZE_STANDARD
var empire_count: int = 0
var radius: float = 100.0
var arms: int = 2
var pitch: float = 0.25
var phase: float = 0.0
var min_spacing: float = 3.0

var star_count: int = 0
var star_pos: PackedVector2Array = PackedVector2Array()
var star_class: PackedByteArray = PackedByteArray()
var star_temp: PackedInt32Array = PackedInt32Array()
var star_name: PackedStringArray = PackedStringArray()
var star_first_planet: PackedInt32Array = PackedInt32Array()
var star_planet_count: PackedByteArray = PackedByteArray()
var star_first_belt: PackedInt32Array = PackedInt32Array()
var star_belt_count: PackedByteArray = PackedByteArray()
var star_anomaly: PackedByteArray = PackedByteArray()
var star_sentinel: PackedByteArray = PackedByteArray()   # Sentinel strength tier 0..3 at start

var lane_a: PackedInt32Array = PackedInt32Array()
var lane_b: PackedInt32Array = PackedInt32Array()
var lane_len: PackedFloat32Array = PackedFloat32Array()
var adj_start: PackedInt32Array = PackedInt32Array()
var adj_star: PackedInt32Array = PackedInt32Array()

var planet_star: PackedInt32Array = PackedInt32Array()
var planet_orbit: PackedFloat32Array = PackedFloat32Array()
var planet_type: PackedByteArray = PackedByteArray()
var planet_size: PackedByteArray = PackedByteArray()
var planet_ore: PackedByteArray = PackedByteArray()
var planet_vol: PackedByteArray = PackedByteArray()
var planet_iso: PackedByteArray = PackedByteArray()
var planet_name: PackedStringArray = PackedStringArray()

var belt_star: PackedInt32Array = PackedInt32Array()
var belt_orbit: PackedFloat32Array = PackedFloat32Array()
var belt_ore: PackedByteArray = PackedByteArray()

var home_star: PackedInt32Array = PackedInt32Array()
var home_planet: PackedInt32Array = PackedInt32Array()


## Generate a galaxy. [param empires] home systems are placed (index 0 is the player's, Sol).
static func generate(seed_in: int, size_in: int, empires: int) -> Galaxy:
	var g := Galaxy.new()
	g._build(seed_in, size_in, empires)
	return g


func _build(seed_in: int, size_in: int, empires: int) -> void:
	seed_value = seed_in
	size_class = clampi(size_in, 0, SIZE_STARS.size() - 1)
	empire_count = empires
	var root := RoninRng.new(seed_value)
	_place_stars(root.derive_named("galaxy.positions"))
	_assign_classes(root.derive_named("galaxy.classes"))
	_build_lanes(root.derive_named("galaxy.lanes"))
	_name_stars(root.derive_named("galaxy.names"))
	_place_homes(root.derive_named("galaxy.homes"))
	_make_planets(root.derive_named("galaxy.planets"))
	_place_features(root.derive_named("galaxy.features"))


# --- positions ------------------------------------------------------------------------------------

func density(p: Vector2) -> float:
	var r := p.length()
	if r >= radius:
		return 0.0
	var disc := exp(-r / (0.45 * radius))
	var arm := 0.0
	var r0 := 0.07 * radius
	if r > r0:
		var theta := atan2(p.y, p.x)
		var ang_w := (0.05 * radius + 0.06 * r) / r
		for k in arms:
			var target := phase + float(k) * TAU / float(arms) + log(r / r0) / tan(pitch)
			var d := wrapf(theta - target, -PI, PI)
			arm = maxf(arm, exp(-d * d / (2.0 * ang_w * ang_w)))
	var bulge := exp(-pow(r / (0.12 * radius), 2.0))
	var rim := clampf((radius - r) / (0.1 * radius), 0.0, 1.0)
	return (disc * (0.1 + 0.9 * arm) + 0.55 * bulge) * rim


func _place_stars(rng: RoninRng) -> void:
	var n: int = SIZE_STARS[size_class]
	radius = sqrt(float(n)) * 4.6
	arms = 2 + rng.next_int(3)
	pitch = deg_to_rad(rng.range_float(11.0, 17.0))
	phase = rng.range_float(0.0, TAU)
	min_spacing = 0.42 * radius * sqrt(PI / float(n))
	# Cells of spacing / sqrt(2) hold at most one star, so one index per cell is exact; neighbours up to two
	# cells away can be closer than the spacing.
	var cell := min_spacing / sqrt(2.0)
	var dim := int(ceil(2.0 * radius / cell)) + 6
	var grid := PackedInt32Array()
	grid.resize(dim * dim)
	grid.fill(-1)
	var max_density := 1.6
	var attempts := 0
	var limit := n * 600
	var min2 := min_spacing * min_spacing
	while star_pos.size() < n and attempts < limit:
		attempts += 1
		var r := radius * sqrt(rng.next_float())
		var a := rng.next_float() * TAU
		var p := Vector2(cos(a) * r, sin(a) * r)
		if rng.next_float() * max_density >= density(p):
			continue
		var cx := int((p.x + radius) / cell) + 3
		var cy := int((p.y + radius) / cell) + 3
		var ok := true
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var idx := grid[(cy + dy) * dim + (cx + dx)]
				if idx >= 0 and star_pos[idx].distance_squared_to(p) < min2:
					ok = false
		if not ok:
			continue
		grid[cy * dim + cx] = star_pos.size()
		star_pos.append(p)
	star_count = star_pos.size()


func _assign_classes(rng: RoninRng) -> void:
	var total := 0.0
	for w in Rules.STAR_WEIGHTS:
		total += float(w)
	star_class.resize(star_count)
	star_temp.resize(star_count)
	for i in star_count:
		var u := rng.next_float() * total
		var c := Rules.STAR_CLASSES.size() - 1
		var acc := 0.0
		for k in Rules.STAR_WEIGHTS.size():
			acc += float(Rules.STAR_WEIGHTS[k])
			if u < acc:
				c = k
				break
		star_class[i] = c
		star_temp[i] = rng.range_int(int(Rules.STAR_TEMP_MIN[c]), int(Rules.STAR_TEMP_MAX[c]))


# --- lanes ----------------------------------------------------------------------------------------

@warning_ignore("integer_division")
func _build_lanes(rng: RoninRng) -> void:
	var tri := Geometry2D.triangulate_delaunay(star_pos)
	var seen := {}
	var edges: Array[int] = []
	for t in range(0, tri.size(), 3):
		for k in 3:
			var a := tri[t + k]
			var b := tri[t + (k + 1) % 3]
			var key := mini(a, b) * star_count + maxi(a, b)
			if not seen.has(key):
				seen[key] = true
				edges.append(key)
	edges.sort()
	# Relative neighbourhood graph: drop p-q when a third star is closer to both p and q than they are
	# to each other. Witnesses can only lie within |pq| of p, so a grid limits the search.
	var cell := min_spacing * 2.0
	var dim := int(ceil(2.0 * radius / cell)) + 2
	var buckets: Array[PackedInt32Array] = []
	buckets.resize(dim * dim)
	for i in star_count:
		var c := _cell_of(star_pos[i], cell, dim)
		buckets[c].append(i)
	var rng_edges: Array[int] = []
	var lengths := {}
	for key in edges:
		var a := key / star_count
		var b := key % star_count
		var pa := star_pos[a]
		var pb := star_pos[b]
		var d2 := pa.distance_squared_to(pb)
		var d := sqrt(d2)
		lengths[key] = d
		var reach := int(ceil(d / cell))
		var cx := int((pa.x + radius) / cell) + 1
		var cy := int((pa.y + radius) / cell) + 1
		var witness := false
		for dy in range(-reach, reach + 1):
			if witness:
				break
			var yy := cy + dy
			if yy < 0 or yy >= dim:
				continue
			for dx in range(-reach, reach + 1):
				var xx := cx + dx
				if xx < 0 or xx >= dim:
					continue
				for r in buckets[yy * dim + xx]:
					if r == a or r == b:
						continue
					var pr := star_pos[r]
					if pa.distance_squared_to(pr) < d2 and pb.distance_squared_to(pr) < d2:
						witness = true
						break
				if witness:
					break
		if not witness:
			rng_edges.append(key)
	# Minimum spanning tree of the RNG (Kruskal) keeps the graph connected when long lanes are trimmed.
	var by_len := rng_edges.duplicate()
	by_len.sort_custom(func(x: int, y: int) -> bool:
		var lx: float = lengths[x]
		var ly: float = lengths[y]
		return lx < ly or (lx == ly and x < y))
	var parent := PackedInt32Array()
	parent.resize(star_count)
	for i in star_count:
		parent[i] = i
	var in_mst := {}
	for key in by_len:
		var ra := _find(parent, key / star_count)
		var rb := _find(parent, key % star_count)
		if ra != rb:
			parent[ra] = rb
			in_mst[key] = true
	var sorted_lengths: Array[float] = []
	for key in rng_edges:
		sorted_lengths.append(lengths[key])
	sorted_lengths.sort()
	var median: float = sorted_lengths[sorted_lengths.size() / 2] if not sorted_lengths.is_empty() else 1.0
	var max_len := median * 2.4
	var chosen := {}
	for key in rng_edges:
		var l: float = lengths[key]
		if l <= max_len or in_mst.has(key):
			chosen[key] = true
	# A few short Delaunay edges add loops. Any subset of a Delaunay triangulation is planar, so lanes never
	# cross.
	for key in edges:
		if chosen.has(key):
			continue
		var l: float = lengths[key]
		if l <= median * 1.2 and rng.next_float() < 0.3:
			chosen[key] = true
	var final_keys: Array[int] = []
	for key in chosen.keys():
		final_keys.append(int(key))
	final_keys.sort()
	for key in final_keys:
		lane_a.append(key / star_count)
		lane_b.append(key % star_count)
		lane_len.append(lengths[key])
	_build_adjacency()


func _build_adjacency() -> void:
	var degree := PackedInt32Array()
	degree.resize(star_count)
	for i in lane_a.size():
		degree[lane_a[i]] += 1
		degree[lane_b[i]] += 1
	adj_start.resize(star_count + 1)
	adj_start[0] = 0
	for i in star_count:
		adj_start[i + 1] = adj_start[i] + degree[i]
	adj_star.resize(adj_start[star_count])
	var fill := adj_start.duplicate()
	for i in lane_a.size():
		var a := lane_a[i]
		var b := lane_b[i]
		adj_star[fill[a]] = b
		fill[a] += 1
		adj_star[fill[b]] = a
		fill[b] += 1
	for i in star_count:
		var seg := adj_star.slice(adj_start[i], adj_start[i + 1])
		seg.sort()
		for k in seg.size():
			adj_star[adj_start[i] + k] = seg[k]


func _cell_of(p: Vector2, cell: float, dim: int) -> int:
	var cx := clampi(int((p.x + radius) / cell) + 1, 0, dim - 1)
	var cy := clampi(int((p.y + radius) / cell) + 1, 0, dim - 1)
	return cy * dim + cx


static func _find(parent: PackedInt32Array, x: int) -> int:
	var r := x
	while parent[r] != r:
		r = parent[r]
	# Path compression.
	var y := x
	while parent[y] != r:
		var nxt := parent[y]
		parent[y] = r
		y = nxt
	return r


func neighbours(s: int) -> PackedInt32Array:
	return adj_star.slice(adj_start[s], adj_start[s + 1])


func lane_length(a: int, b: int) -> float:
	return star_pos[a].distance_to(star_pos[b])


## Hop distance from any of [param sources] to every star (-1 when unreachable or beyond max_hops).
func hops_from(sources: PackedInt32Array, max_hops: int = 1 << 30) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(star_count)
	dist.fill(-1)
	var queue := PackedInt32Array()
	for s in sources:
		if s >= 0 and s < star_count and dist[s] < 0:
			dist[s] = 0
			queue.append(s)
	var head := 0
	while head < queue.size():
		var s := queue[head]
		head += 1
		if dist[s] >= max_hops:
			continue
		for k in range(adj_start[s], adj_start[s + 1]):
			var t := adj_star[k]
			if dist[t] < 0:
				dist[t] = dist[s] + 1
				queue.append(t)
	return dist


## Number of stars reachable from star 0 (equals star_count when the lane graph is connected).
func connected_count() -> int:
	if star_count == 0:
		return 0
	var d := hops_from(PackedInt32Array([0]))
	var n := 0
	for v in d:
		if v >= 0:
			n += 1
	return n


## Shortest route by lane length from [param from] to [param to] (A*). Returns the stars after [param from]
## up to and including [param to]; empty when unreachable or when from == to. Stars flagged in
## [param blocked] (if non-empty) are never entered, except the destination.
func find_path(from: int, to: int, blocked: PackedByteArray = PackedByteArray()) -> PackedInt32Array:
	if from == to or from < 0 or to < 0 or from >= star_count or to >= star_count:
		return PackedInt32Array()
	var g_cost := PackedFloat64Array()
	g_cost.resize(star_count)
	g_cost.fill(INF)
	var came := PackedInt32Array()
	came.resize(star_count)
	came.fill(-1)
	var closed := PackedByteArray()
	closed.resize(star_count)
	var heap_f := PackedFloat64Array()
	var heap_s := PackedInt32Array()
	var goal := star_pos[to]
	g_cost[from] = 0.0
	_heap_push(heap_f, heap_s, star_pos[from].distance_to(goal), from)
	var use_block := blocked.size() == star_count
	while heap_s.size() > 0:
		var s := heap_s[0]
		_heap_pop(heap_f, heap_s)
		if closed[s] == 1:
			continue
		if s == to:
			break
		closed[s] = 1
		for k in range(adj_start[s], adj_start[s + 1]):
			var t := adj_star[k]
			if closed[t] == 1:
				continue
			if use_block and blocked[t] == 1 and t != to:
				continue
			var ng := g_cost[s] + star_pos[s].distance_to(star_pos[t])
			if ng < g_cost[t] - 1e-9:
				g_cost[t] = ng
				came[t] = s
				_heap_push(heap_f, heap_s, ng + star_pos[t].distance_to(goal), t)
	if came[to] < 0:
		return PackedInt32Array()
	var rev := PackedInt32Array()
	var cur := to
	while cur != from:
		rev.append(cur)
		cur = came[cur]
	rev.reverse()
	return rev


## Length of a route in light years, starting at [param from].
func path_length(from: int, path: PackedInt32Array) -> float:
	var total := 0.0
	var prev := from
	for s in path:
		total += star_pos[prev].distance_to(star_pos[s])
		prev = s
	return total


static func _heap_less(f: PackedFloat64Array, s: PackedInt32Array, i: int, j: int) -> bool:
	return f[i] < f[j] or (f[i] == f[j] and s[i] < s[j])


static func _heap_push(f: PackedFloat64Array, s: PackedInt32Array, key: float, value: int) -> void:
	f.append(key)
	s.append(value)
	var i := f.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if _heap_less(f, s, i, p):
			var tf := f[i]
			f[i] = f[p]
			f[p] = tf
			var ts := s[i]
			s[i] = s[p]
			s[p] = ts
			i = p
		else:
			break


static func _heap_pop(f: PackedFloat64Array, s: PackedInt32Array) -> void:
	var last := f.size() - 1
	f[0] = f[last]
	s[0] = s[last]
	f.resize(last)
	s.resize(last)
	var i := 0
	var n := last
	while true:
		var l := 2 * i + 1
		var r := l + 1
		var m := i
		if l < n and _heap_less(f, s, l, m):
			m = l
		if r < n and _heap_less(f, s, r, m):
			m = r
		if m == i:
			break
		var tf := f[i]
		f[i] = f[m]
		f[m] = tf
		var ts := s[i]
		s[i] = s[m]
		s[m] = ts
		i = m


# --- names, homes, planets ------------------------------------------------------------------------

func _name_stars(rng: RoninRng) -> void:
	var used := {"SOL": true}
	star_name.resize(star_count)
	for i in star_count:
		star_name[i] = NameGen.star_name(rng, used)


func _place_homes(rng: RoninRng) -> void:
	home_star.resize(empire_count)
	home_star.fill(-1)
	if empire_count == 0 or star_count == 0:
		return
	var candidates := PackedInt32Array()
	for i in star_count:
		var r := star_pos[i].length()
		var deg := adj_start[i + 1] - adj_start[i]
		if r > 0.3 * radius and r < 0.86 * radius and deg >= 2:
			candidates.append(i)
	if candidates.is_empty():
		for i in star_count:
			candidates.append(i)
	rng.shuffle_i32(candidates)
	home_star[0] = candidates[0]
	var target: int = HOME_SEPARATION[size_class]
	for e in range(1, empire_count):
		var placed := home_star.slice(0, e)
		var dist := hops_from(placed)
		# Each new home lies about [target] lanes from its nearest neighbour, never closer than target - 2.
		var best := -1
		var best_err := 1 << 30
		for c in candidates:
			if dist[c] < target - 2:
				continue
			var err := absi(dist[c] - target)
			if err < best_err:
				best_err = err
				best = c
		if best < 0:
			var far := -1
			for c in candidates:
				if far < 0 or dist[c] > dist[far]:
					far = c
			best = far
		home_star[e] = best
	star_name[home_star[0]] = "SOL"
	for e in empire_count:
		var s := home_star[e]
		# Homes are sun-like enough for their species: the player's is a G star like the Sun.
		var cls := 4 if e == 0 else (5 if rng.next_float() < 0.5 else 4)
		star_class[s] = cls
		star_temp[s] = 5772 if e == 0 else rng.range_int(int(Rules.STAR_TEMP_MIN[cls]), int(Rules.STAR_TEMP_MAX[cls]))


func _home_index(s: int) -> int:
	for e in home_star.size():
		if home_star[e] == s:
			return e
	return -1


func _make_planets(base: RoninRng) -> void:
	home_planet.resize(empire_count)
	home_planet.fill(-1)
	star_first_planet.resize(star_count)
	star_planet_count.resize(star_count)
	star_first_belt.resize(star_count)
	star_belt_count.resize(star_count)
	for s in star_count:
		var rng := base.derive(s)
		var cls := star_class[s]
		var lum := Rules.luminosity(star_temp[s])
		var hz := sqrt(lum)
		var range_pair: Array = Rules.STAR_PLANETS[cls]
		var count := rng.range_int(int(range_pair[0]), int(range_pair[1]))
		var home_e := _home_index(s)
		if home_e >= 0:
			count = maxi(count, 5)
		var orbit := maxf(0.02, hz * rng.range_float(0.22, 0.45))
		var spacing := rng.range_float(1.45, 1.9)
		star_first_planet[s] = planet_star.size()
		star_first_belt[s] = belt_star.size()
		var home_slot := -1
		if home_e >= 0:
			# Put the homeworld on the orbit closest to the middle of the habitable zone.
			var best := 1e9
			var o := orbit
			for k in count:
				var dx := absf(log(o / hz))
				if dx < best:
					best = dx
					home_slot = k
				o *= spacing
		var belts := 0
		var belt_done := false
		var snow := 2.7 * hz
		for k in count:
			var x := orbit / hz
			var size := 1 + rng.next_int(4)
			var ptype := Rules.P_BARREN
			if x < 0.45:
				ptype = Rules.P_MOLTEN if rng.next_float() < 0.7 else Rules.P_BARREN
			elif x < 0.8:
				ptype = Rules.P_TOXIC if size >= 3 and rng.next_float() < 0.6 else (Rules.P_ARID if rng.next_float() < 0.5 else Rules.P_BARREN)
			elif x < 1.35:
				var u := rng.next_float()
				if size >= 2 and u < 0.36:
					ptype = Rules.P_TEMPERATE
				elif size >= 2 and u < 0.64:
					ptype = Rules.P_OCEAN
				elif u < 0.88:
					ptype = Rules.P_ARID
				else:
					ptype = Rules.P_BARREN
			elif x < 2.7:
				var u2 := rng.next_float()
				ptype = Rules.P_TUNDRA if u2 < 0.45 else (Rules.P_ARID if u2 < 0.7 else Rules.P_BARREN)
			else:
				var u3 := rng.next_float()
				ptype = Rules.P_GAS if u3 < 0.55 else (Rules.P_ICE if u3 < 0.85 else Rules.P_BARREN)
			if ptype == Rules.P_GAS:
				size = 5
			if k == home_slot:
				ptype = int(Rules.SPECIES[home_e]["home_type"])
				size = 3
			# An asteroid belt sits inside the snow line gap or beyond the last planet.
			if not belt_done and orbit > snow and k > 0 and rng.next_float() < 0.45:
				belt_star.append(s)
				belt_orbit.append(orbit / spacing * 1.22)
				belt_ore.append(1 + rng.next_int(4))
				belts += 1
				belt_done = true
			planet_star.append(s)
			planet_orbit.append(orbit)
			planet_type.append(ptype)
			planet_size.append(size)
			var ore := _roll_ore(rng, ptype)
			var vol := _roll_vol(rng, ptype)
			var iso := _roll_iso(rng, ptype, cls)
			if k == home_slot:
				ore = 2
				vol = 2
				iso = 0
				home_planet[home_e] = planet_star.size() - 1
			planet_ore.append(ore)
			planet_vol.append(vol)
			planet_iso.append(iso)
			planet_name.append("%s %s" % [star_name[s], NameGen.roman(k)])
			orbit *= spacing
		if home_e == 0 and home_planet[0] >= 0:
			planet_name[home_planet[0]] = "EARTH"
		if (home_e >= 0 and belts == 0) or (belts == 0 and count > 0 and rng.next_float() < 0.22):
			belt_star.append(s)
			belt_orbit.append(orbit * 1.1)
			belt_ore.append(1 + rng.next_int(4) if home_e < 0 else 2)
			belts += 1
		star_planet_count[s] = count
		star_belt_count[s] = belts


static func _roll_ore(rng: RoninRng, t: int) -> int:
	match t:
		Rules.P_BARREN, Rules.P_MOLTEN:
			return 2 + rng.next_int(2)
		Rules.P_ARID, Rules.P_TOXIC:
			return 1 + rng.next_int(2)
		Rules.P_TEMPERATE, Rules.P_TUNDRA:
			return 1
		Rules.P_OCEAN, Rules.P_ICE:
			return rng.next_int(2)
	return 0


static func _roll_vol(rng: RoninRng, t: int) -> int:
	match t:
		Rules.P_OCEAN, Rules.P_ICE, Rules.P_GAS:
			return 2 + rng.next_int(2)
		Rules.P_TUNDRA:
			return 1 + rng.next_int(2)
		Rules.P_TEMPERATE, Rules.P_TOXIC:
			return 1
	return 0


static func _roll_iso(rng: RoninRng, t: int, cls: int) -> int:
	if t == Rules.P_MOLTEN:
		if cls <= 3:
			return 1 + rng.next_int(2)
		return 1 if rng.next_float() < 0.25 else 0
	if t == Rules.P_GAS:
		return 1 if rng.next_float() < 0.35 else 0
	return 1 if rng.next_float() < 0.04 else 0


func _place_features(rng: RoninRng) -> void:
	star_anomaly.resize(star_count)
	star_sentinel.resize(star_count)
	var dist := hops_from(home_star)
	# Sentinels guard the richest systems away from the homes.
	var scored: Array = []
	for s in star_count:
		if dist[s] >= 0 and dist[s] <= 3:
			continue
		var richness := 0.0
		for p in range(star_first_planet[s], star_first_planet[s] + star_planet_count[s]):
			richness += planet_ore[p] + planet_vol[p] + 3.0 * planet_iso[p]
			var t := planet_type[p]
			if t == Rules.P_TEMPERATE or t == Rules.P_OCEAN:
				richness += 4.0
		for b in range(star_first_belt[s], star_first_belt[s] + star_belt_count[s]):
			richness += belt_ore[b]
		scored.append([richness + rng.next_float(), s])
	scored.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0] or (x[0] == y[0] and x[1] < y[1]))
	var posts := int(round(star_count * 0.035))
	for i in mini(posts, scored.size()):
		var s: int = scored[i][1]
		var d := dist[s]
		star_sentinel[s] = 1 if d < 6 else (2 if d < 10 else 3)
	for s in star_count:
		if dist[s] == 0 or star_sentinel[s] > 0:
			continue
		if rng.next_float() < 0.07:
			star_anomaly[s] = 1 + rng.next_int(4)


# --- queries --------------------------------------------------------------------------------------

func planets_of(s: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for p in range(star_first_planet[s], star_first_planet[s] + star_planet_count[s]):
		out.append(p)
	return out


func belts_of(s: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for b in range(star_first_belt[s], star_first_belt[s] + star_belt_count[s]):
		out.append(b)
	return out


## Index of the star nearest to a galaxy position, or -1 when none lies within [param max_dist].
func star_at(p: Vector2, max_dist: float) -> int:
	var best := -1
	var best_d := max_dist * max_dist
	for i in star_count:
		var d := star_pos[i].distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = i
	return best


## A fingerprint of everything generated, for determinism tests.
func fingerprint() -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(star_pos.to_byte_array())
	h.update(star_class)
	h.update(star_temp.to_byte_array())
	h.update("|".join(star_name).to_utf8_buffer())
	h.update(lane_a.to_byte_array())
	h.update(lane_b.to_byte_array())
	h.update(planet_orbit.to_byte_array())
	h.update(planet_type)
	h.update(planet_size)
	h.update(planet_ore)
	h.update(planet_vol)
	h.update(planet_iso)
	h.update(belt_orbit.to_byte_array())
	h.update(belt_ore)
	h.update(home_star.to_byte_array())
	h.update(star_anomaly)
	h.update(star_sentinel)
	return h.finish().hex_encode()
