extends "res://tests/test_case.gd"
## Galaxy generation: determinism, lane connectivity and planarity, star classes, homes, route finding.


func test_same_seed_gives_the_same_galaxy() -> void:
	var a := Galaxy.generate(1234, Galaxy.SIZE_STANDARD, 4)
	var b := Galaxy.generate(1234, Galaxy.SIZE_STANDARD, 4)
	eq(a.fingerprint(), b.fingerprint(), "fingerprint of two generations from seed 1234")
	eq(a.star_count, 520, "stars in a standard galaxy")
	eq(a.star_name, b.star_name, "star names")
	eq(a.lane_a, b.lane_a, "lane starts")
	eq(a.lane_b, b.lane_b, "lane ends")
	eq(a.planet_type, b.planet_type, "planet types")
	eq(a.home_star, b.home_star, "home systems")


func test_different_seeds_differ() -> void:
	var a := Galaxy.generate(1, Galaxy.SIZE_SMALL, 4)
	var b := Galaxy.generate(2, Galaxy.SIZE_SMALL, 4)
	check(a.fingerprint() != b.fingerprint(), "seeds 1 and 2 give different galaxies")
	var c := Galaxy.generate(1, Galaxy.SIZE_SMALL, 3)
	check(a.fingerprint() != c.fingerprint(), "the empire count is part of the galaxy")


func test_every_star_is_reachable() -> void:
	for size in [Galaxy.SIZE_SMALL, Galaxy.SIZE_STANDARD, Galaxy.SIZE_LARGE]:
		for seed_value in [1, 77, 2026, 31337]:
			var g := Galaxy.generate(seed_value, size, 4)
			eq(g.connected_count(), g.star_count, "stars reachable from star 0 (size %d, seed %d)" % [size, seed_value])
	var huge := Galaxy.generate(5, Galaxy.SIZE_HUGE, 4)
	eq(huge.star_count, 2400, "stars in a huge galaxy")
	eq(huge.connected_count(), huge.star_count, "huge galaxy is connected")


func test_lanes_are_symmetric_unique_and_without_loops() -> void:
	var g := Galaxy.generate(99, Galaxy.SIZE_STANDARD, 4)
	var seen := {}
	var problems := 0
	for i in g.lane_a.size():
		var a := g.lane_a[i]
		var b := g.lane_b[i]
		if a == b:
			problems += 1
		var key := Vector2i(mini(a, b), maxi(a, b))
		if seen.has(key):
			problems += 1
		seen[key] = true
		if not g.neighbours(a).has(b) or not g.neighbours(b).has(a):
			problems += 1
		if absf(g.lane_length(a, b) - g.star_pos[a].distance_to(g.star_pos[b])) > 0.01:
			problems += 1
	eq(problems, 0, "self-lanes, duplicate lanes, one-way lanes or wrong lengths")
	var degree_sum := 0
	for s in g.star_count:
		degree_sum += g.neighbours(s).size()
	eq(degree_sum, 2 * g.lane_a.size(), "adjacency lists hold each lane twice")


func test_lanes_never_cross() -> void:
	var g := Galaxy.generate(4242, Galaxy.SIZE_SMALL, 4)
	var crossings := 0
	var n := g.lane_a.size()
	for i in n:
		var a1 := g.star_pos[g.lane_a[i]]
		var a2 := g.star_pos[g.lane_b[i]]
		for j in range(i + 1, n):
			if g.lane_a[j] == g.lane_a[i] or g.lane_a[j] == g.lane_b[i] or g.lane_b[j] == g.lane_a[i] or g.lane_b[j] == g.lane_b[i]:
				continue
			var hit: Variant = Geometry2D.segment_intersects_segment(a1, a2, g.star_pos[g.lane_a[j]], g.star_pos[g.lane_b[j]])
			if hit != null:
				crossings += 1
	eq(crossings, 0, "pairs of lanes that cross on the map")


func test_star_classes_follow_real_frequencies() -> void:
	var g := Galaxy.generate(8, Galaxy.SIZE_HUGE, 4)
	var counts := PackedInt32Array()
	counts.resize(Rules.STAR_CLASSES.size())
	for s in g.star_count:
		counts[g.star_class[s]] += 1
	var n := float(g.star_count)
	var m_share := counts[6] / n
	var k_share := counts[5] / n
	var g_share := counts[4] / n
	check(m_share > 0.68 and m_share < 0.84, "M dwarfs are about three in four stars (got %.3f)" % m_share)
	check(k_share > 0.07 and k_share < 0.17, "K stars about 12 %% (got %.3f)" % k_share)
	check(g_share > 0.04 and g_share < 0.12, "G stars about 7.6 %% (got %.3f)" % g_share)
	check(counts[0] + counts[1] <= 6, "O and B stars are rare (got %d)" % (counts[0] + counts[1]))
	for s in g.star_count:
		var cls := g.star_class[s]
		if g.star_temp[s] < int(Rules.STAR_TEMP_MIN[cls]) or g.star_temp[s] > int(Rules.STAR_TEMP_MAX[cls]):
			if g.home_star.has(s) and g.star_temp[s] == 5772:
				continue
			check(false, "star %d temperature %d K outside its class range" % [s, g.star_temp[s]])
			break
	note("huge galaxy, seed 8: O %d, B %d, A %d, F %d, G %d, K %d, M %d" % Array(counts))


func test_homes_are_apart_and_habitable() -> void:
	for seed_value in [3, 17, 2026]:
		var g := Galaxy.generate(seed_value, Galaxy.SIZE_STANDARD, 4)
		var target: int = Galaxy.HOME_SEPARATION[Galaxy.SIZE_STANDARD]
		for e in 4:
			var others := PackedInt32Array()
			for x in 4:
				if x != e:
					others.append(g.home_star[x])
			var dist := g.hops_from(others)
			check(dist[g.home_star[e]] >= target - 2, "seed %d: home %d is %d lanes from its nearest neighbour (want >= %d)" % [seed_value, e, dist[g.home_star[e]], target - 2])
			check(g.star_planet_count[g.home_star[e]] >= 5, "seed %d: home %d has at least five planets" % [seed_value, e])
			var hp := g.home_planet[e]
			eq(g.planet_star[hp], g.home_star[e], "seed %d: homeworld %d circles its home star" % [seed_value, e])
		eq(g.star_name[g.home_star[0]], "SOL", "the player's home star is Sol")
		eq(g.planet_name[g.home_planet[0]], "EARTH", "the player's homeworld is Earth")


func test_routes_follow_lanes_and_avoid_blocks() -> void:
	var g := Galaxy.generate(55, Galaxy.SIZE_STANDARD, 4)
	var a := g.home_star[0]
	var b := g.home_star[1]
	var path := g.find_path(a, b)
	check(not path.is_empty(), "a route joins two homes")
	eq(path[path.size() - 1], b, "the route ends at the destination")
	var prev := a
	var length := 0.0
	for s in path:
		check(g.neighbours(prev).has(s), "each step follows a lane")
		length += g.lane_length(prev, s)
		prev = s
	near(g.path_length(a, path), length, 0.001, "path_length adds the lanes")
	# Block the middle of the route: the planner finds another way or none, never through the block.
	if path.size() >= 3:
		var blocked := PackedByteArray()
		blocked.resize(g.star_count)
		var mid := path[int(path.size() / 2.0)]
		blocked[mid] = 1
		var detour := g.find_path(a, b, blocked)
		check(not detour.has(mid), "a blocked star is avoided")
		if not detour.is_empty():
			check(g.path_length(a, detour) >= length - 0.001, "a detour is never shorter than the best route")
	var hops := g.hops_from(PackedInt32Array([a]))
	eq(hops[a], 0, "a star is zero hops from itself")
	check(hops[b] >= 1 and hops[b] <= path.size(), "the hop count to the other home (%d) is at most the route's %d lanes" % [hops[b], path.size()])


func test_generation_time() -> void:
	for size in [Galaxy.SIZE_STANDARD, Galaxy.SIZE_HUGE]:
		var t0 := Time.get_ticks_usec()
		var g := Galaxy.generate(2026, size, 4)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		note("generate %s galaxy (%d stars, %d lanes, %d planets): %.0f ms" % [Galaxy.SIZE_NAMES[size], g.star_count, g.lane_a.size(), g.planet_star.size(), ms])
		check(ms < 10000.0, "generation finishes in reasonable time")
