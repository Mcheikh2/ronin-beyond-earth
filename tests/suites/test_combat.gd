extends "res://tests/test_case.gd"
## Encounters: the same state always gives the same battle; the report agrees with what happened;
## sieges, captures and Sentinel relics.


## A star nobody owns, guards or visits.
func _empty_star(st: GameState, near_star: int) -> int:
	var dist := st.galaxy.hops_from(PackedInt32Array([near_star]))
	var best := -1
	for s in st.galaxy.star_count:
		if st.star_owner[s] >= 0 or st.galaxy.star_sentinel[s] > 0 or not st.fleets_at(s).is_empty():
			continue
		if best < 0 or dist[s] < dist[best]:
			best = s
	return best


## Player and civilisation 1 at war, with [param mine] and [param theirs] pickets at one empty star.
func _battle(seed_value: int, mine: int, theirs: int) -> Array:
	var st := new_game(seed_value)
	meet(st, 0, 1)
	Diplomacy.declare_war(st, 0, 1)
	var s := _empty_star(st, st.galaxy.home_star[0])
	var f0 := st.add_fleet(0, s, "TEST A")
	for i in mine:
		st.add_ship(f0, st.designs_of(0)[3])
	var f1 := st.add_fleet(1, s, "TEST B")
	for i in theirs:
		st.add_ship(f1, st.designs_of(1)[3])
	st.refresh()
	return [st, s]


func test_same_state_gives_the_same_battle() -> void:
	var made := _battle(21, 3, 3)
	var st: GameState = made[0]
	var s: int = made[1]
	var copy := clone(st)
	if copy == null:
		return
	check(Combat.battle_stars(st).has(s), "the star is a battlefield")
	var r1 := Combat.resolve(st, s)
	var r2 := Combat.resolve(copy, s)
	eq(var_to_bytes(r1), var_to_bytes(r2), "two resolutions of the same state give the same report")
	eq(st.digest(), copy.digest(), "and leave the same state behind")


func test_report_agrees_with_the_result() -> void:
	var made := _battle(22, 3, 2)
	var st: GameState = made[0]
	var s: int = made[1]
	var alive_before := {}
	for f in st.fleets_at(s):
		alive_before[st.fl_owner[f]] = st.ships_of(f).size()
	var rep := Combat.resolve(st, s)
	var sides: Array = rep["sides"]
	eq(sides.size(), 2, "two sides")
	eq(str(sides[0]["name"]), "DIRECTORATE", "the player's side is named")
	var rounds: int = rep["rounds"]
	check(rounds >= 1 and rounds <= Combat.MAX_ROUNDS, "between one and six rounds (%d)" % rounds)
	eq((rep["summary"] as PackedStringArray).size(), rounds, "one summary line per round")
	eq((rep["series"] as Array).size(), rounds + 1, "hull points recorded before and after each round")
	var lines: PackedStringArray = rep["lines"]
	check(lines.size() > 0, "every shot is listed")
	var rx := RegEx.create_from_string("\\(roll ([0-9.]+) (<|>=) ([0-9.]+)\\)")
	var bad := 0
	for line in lines:
		var m := rx.search(line)
		if m == null:
			bad += 1
			continue
		var roll := float(m.get_string(1))
		var p := float(m.get_string(3))
		var hit := line.contains(" HIT ")
		if hit != (m.get_string(2) == "<") or (hit and roll >= p + 0.005) or (not hit and roll < p - 0.005):
			bad += 1
	eq(bad, 0, "shot lines whose roll and verdict disagree")
	for side in sides:
		var o: int = side["owner"]
		var left := 0
		for f in st.fleets_at(s):
			if st.fl_owner[f] == o:
				left += st.ships_of(f).size()
		eq(int(alive_before[o]) - left, int(side["lost"]), "ships lost by %s match the report" % side["name"])
		var series: Array = rep["series"]
		var k := sides.find(side)
		near(float(series[0][k]), float(side["hp0"]), 0.001, "first chart row is the starting hull points")
		near(float(series[series.size() - 1][k]), float(side["hp1"]), 0.001, "last chart row is the final hull points")
	check(str(rep["outcome"]) != "", "the report states the outcome")


func test_the_stronger_fleet_wins() -> void:
	var made := _battle(23, 6, 1)
	var st: GameState = made[0]
	var s: int = made[1]
	var rep := Combat.resolve(st, s)
	eq(int(rep["winner"]), 0, "six pickets beat one")
	var theirs := 0
	for f in st.fleets_at(s):
		if st.fl_owner[f] == 1:
			theirs += st.ships_of(f).size()
	eq(theirs, 0, "the lone picket is destroyed")
	has_text(str(rep["outcome"]), "DIRECTORATE holds", "the outcome names the victor")


func test_siege_takes_an_undefended_colony() -> void:
	var st := new_game(24)
	meet(st, 0, 1)
	Diplomacy.declare_war(st, 0, 1)
	var s := _empty_star(st, st.galaxy.home_star[1])
	var planets := st.galaxy.planets_of(s)
	if not check(planets.size() > 0, "the test star has a planet"):
		return
	var c := st.add_colony(1, planets[0], 2.0)
	var f := st.add_fleet(0, s, "BESIEGERS")
	st.add_ship(f, st.designs_of(0)[3])
	st.refresh()
	for i in Rules.SIEGE_CYCLES - 1:
		Combat.sieges(st)
		eq(st.col_owner[c], 1, "the colony holds during cycle %d of the siege" % (i + 1))
	Combat.sieges(st)
	eq(st.col_owner[c], 0, "after %d cycles the colony is taken" % Rules.SIEGE_CYCLES)
	eq(st.emp_alive[1], 1, "the civilisation lives on at its homeworld")


func test_losing_the_last_world_ends_a_civilisation() -> void:
	var st := new_game(25)
	meet(st, 0, 2)
	Diplomacy.declare_war(st, 0, 2)
	Combat.capture(st, st.home_colony(2), 0)
	eq(st.emp_alive[2], 0, "a civilisation with no world is gone")
	eq(st.fleets_of(2).size(), 0, "its fleets are gone with it")


func test_destroyed_sentinels_leave_relics() -> void:
	var st := new_game(26)
	learn_all(st, 0)
	var s := -1
	for x in st.galaxy.star_count:
		if st.galaxy.star_sentinel[x] == 1:
			s = x
			break
	if not check(s >= 0, "the galaxy has a Sentinel post"):
		return
	var mods := [Rules.M_CHEM, Rules.M_CHEM, Rules.M_LANCE, Rules.M_LANCE, Rules.M_TORPEDO, Rules.M_ARMOUR, Rules.M_SCREEN, Rules.M_TORUS, Rules.M_PILE]
	var d := design(st, 0, "TEST MONITOR", Rules.H_MONITOR, mods)
	var f := st.add_fleet(0, s, "STRIKE")
	for i in 6:
		st.add_ship(f, d)
	st.refresh()
	var iso0 := st.stock(0, Rules.R_ISO)
	var rep := Combat.resolve(st, s)
	eq(int(rep["winner"]), 0, "six monitors clear a small Sentinel post")
	check(not st.guarded(s), "no guard is left")
	eq(st.stock(0, Rules.R_ISO) - iso0, 12, "the wreck yields twelve isotopes")
