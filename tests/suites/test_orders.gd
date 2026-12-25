extends "res://tests/test_case.gd"
## Player orders: names, construction, movement, colonies and outposts, fleets. A refused order changes
## nothing.


func test_names_are_cleaned() -> void:
	eq(Orders.clean_name("  hello\u0007  world!! "), "HELLO WORLD", "control characters and symbols dropped, spaces folded")
	eq(Orders.clean_name("abcdefghijklmnopqrstuvwxyz"), "ABCDEFGHIJKLMNOPQRST", "at most twenty characters")
	eq(Orders.clean_name("Ünïcode-7 O'Neil."), "NCODE-7 O'NEIL.", "only plain letters, digits and - ' . are kept")
	eq(Orders.clean_name("\t\n"), "", "nothing printable gives an empty name")


func test_building_pays_up_front_and_cancelling_refunds() -> void:
	var st := new_game(61)
	var home := st.galaxy.home_star[0]
	var picket := st.designs_of(0)[3]
	var before := st.stocks.duplicate()
	var res := Orders.queue_build(st, 0, picket, home)
	check(bool(res["ok"]), "a picket can be laid down at the homeworld: %s" % str(res["msg"]))
	var cost := st.design(picket).cost
	eq(st.stock(0, Rules.R_CREDITS), int(before[Rules.R_CREDITS]) - cost[Rules.R_CREDITS], "credits paid at once")
	eq(st.stock(0, Rules.R_ORE), int(before[Rules.R_ORE]) - cost[Rules.R_ORE], "ore paid at once")
	var c := Orders.cancel_build(st, 0, 0)
	check(bool(c["ok"]), "the order can be cancelled")
	eq(st.stocks, before, "an order not yet started is refunded in full")
	var nowhere := Orders.queue_build(st, 0, picket, st.galaxy.neighbours(home)[0])
	check(not bool(nowhere["ok"]), "ships are built only at yards")
	eq(st.bq_owner.size(), 0, "the refused order left nothing in the queue")


func test_construction_delivers_a_fleet() -> void:
	var st := new_game(62)
	var home := st.galaxy.home_star[0]
	var scout := st.designs_of(0)[0]
	var fleets0 := st.fleets_of(0).size()
	Orders.queue_build(st, 0, scout, home)
	TurnResolver.end_turn(st)
	eq(st.fleets_of(0).size(), fleets0 + 1, "a one-cycle scout is ready after one cycle")
	var f := st.fleets_of(0)[st.fleets_of(0).size() - 1]
	eq(st.fl_star[f], home, "it waits at the yard")


func test_movement_follows_charted_lanes() -> void:
	var st := new_game(63)
	var f := st.fleets_of(0)[0]
	var home := st.galaxy.home_star[0]
	var unknown := -1
	for s in st.galaxy.star_count:
		if st.known[st.idx(0, s)] == GameState.K_UNKNOWN:
			unknown = s
			break
	check(not bool(Orders.move_fleet(st, 0, f, unknown)["ok"]), "no course to an uncharted star")
	var dest := st.galaxy.neighbours(home)[0]
	var res := Orders.move_fleet(st, 0, f, dest)
	check(bool(res["ok"]), "a course to a charted neighbour: %s" % str(res["msg"]))
	has_text(str(res["msg"]), "cycle", "the order states the travel time")
	var eta := ceili(st.galaxy.lane_length(home, dest) / st.fleet_speed(f))
	for i in eta:
		TurnResolver.end_turn(st)
	eq(st.fl_star[f], dest, "the scout arrives after %d cycle(s)" % eta)
	check(st.known[st.idx(0, dest)] >= GameState.K_VISITED, "an arrival marks the star visited")
	check(not bool(Orders.move_fleet(st, 1, f, home)["ok"]), "nobody else can order the player's fleet")


func test_colonies_and_outposts() -> void:
	var st := new_game(64)
	var home := st.galaxy.home_star[0]
	var planets := st.galaxy.planets_of(home)
	var target := -1
	for p in planets:
		if st.planet_colony[p] < 0:
			target = p
			break
	# Make the target a temperate world so the test does not depend on the roll of the home system.
	st.galaxy.planet_type[target] = Rules.P_TEMPERATE
	var settler_fleet := st.fleets_of(0)[1]
	var res := Orders.colonise(st, 0, settler_fleet, target)
	check(bool(res["ok"]), "a colony is founded: %s" % str(res["msg"]))
	eq(st.colonies_of(0).size(), 2, "the player now has two colonies")
	eq(st.fl_alive[settler_fleet], 0, "the colony ship is used up")
	check(not bool(Orders.colonise(st, 0, st.fleets_of(0)[0], target)["ok"]), "a scout cannot found a colony")
	# An outpost on a belt or the next free planet, built by a prospector made for the purpose.
	var pros := st.add_fleet(0, home, "TEST PROSPECTOR")
	st.add_ship(pros, st.designs_of(0)[2])
	st.refresh()
	var kind := 1 if not st.galaxy.belts_of(home).is_empty() else 0
	var tgt := -1
	if kind == 1:
		tgt = st.galaxy.belts_of(home)[0]
	else:
		for p in planets:
			if st.planet_colony[p] < 0 and st.planet_outpost[p] < 0:
				tgt = p
				break
	var o := Orders.build_outpost(st, 0, pros, kind, tgt)
	check(bool(o["ok"]), "an outpost is set up: %s" % str(o["msg"]))
	eq(st.outposts_of(0).size(), 1, "one outpost")
	var again := st.add_fleet(0, home, "TEST PROSPECTOR 2")
	st.add_ship(again, st.designs_of(0)[2])
	st.refresh()
	check(not bool(Orders.build_outpost(st, 0, again, kind, tgt)["ok"]), "a target holds one outpost only")


func test_fleets_merge_split_rename_and_scrap() -> void:
	var st := new_game(65)
	var fl := st.fleets_of(0)
	var guard := fl[2]
	var survey := fl[0]
	var res := Orders.merge_fleets(st, 0, guard, survey)
	check(bool(res["ok"]), "fleets at one star merge: %s" % str(res["msg"]))
	eq(st.ships_of(guard).size(), 3, "the guard now holds three ships")
	eq(st.fl_alive[survey], 0, "the merged fleet is gone")
	var h := st.ships_of(guard)[0]
	var sp := Orders.split_ship(st, 0, guard, h)
	check(bool(sp["ok"]), "a ship splits off: %s" % str(sp["msg"]))
	eq(st.ships_of(guard).size(), 2, "two ships remain")
	var rn := Orders.rename_fleet(st, 0, guard, "home guard")
	check(bool(rn["ok"]), "fleets can be renamed")
	eq(st.fl_name[guard], "HOME GUARD", "names are cleaned")
	var ore0 := st.stock(0, Rules.R_ORE)
	var victim := st.ships_of(guard)[0]
	var back := int(st.design(st.sh_design[victim]).cost[Rules.R_ORE] / 4.0)
	var sc := Orders.scrap_ship(st, 0, victim)
	check(bool(sc["ok"]), "a ship can be scrapped")
	eq(st.stock(0, Rules.R_ORE) - ore0, back, "scrapping returns a quarter of the ore")


func test_orders_are_refused_after_the_game_ends() -> void:
	var st := new_game(66)
	st.outcome = GameState.OUT_DEFEAT
	check(not bool(Orders.set_research(st, 0, Rules.T_OPTICS)["ok"]), "no research after the end")
	check(not bool(Orders.queue_build(st, 0, st.designs_of(0)[0], st.galaxy.home_star[0])["ok"]), "no building after the end")
	eq(TurnResolver.end_turn(st).size(), 0, "no more cycles after the end")
