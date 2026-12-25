extends "res://tests/test_case.gd"
## Dynamic events and anomalies: choices apply what their cards promise, and events keep coming.


func test_derelict_salvage_and_study() -> void:
	var st := new_game(51)
	var s := st.galaxy.neighbours(st.galaxy.home_star[0])[0]
	var ore0 := st.stock(0, Rules.R_ORE)
	var id := Events.add_pending(st, Events.EV_DERELICT, 0, s, 0, -1)
	var card := Events.describe(st, Events.pending_for(st, 0)[0])
	eq((card["options"] as Array).size(), 2, "the derelict card offers two choices")
	has_text(str(card["text"]), st.galaxy.star_name[s], "the card names the star")
	var res := Orders.choose_event(st, 0, id, 0)
	check(bool(res["ok"]), "salvage is chosen")
	var gained := st.stock(0, Rules.R_ORE) - ore0
	check(gained >= 40 and gained <= 80, "salvage yields 40 to 80 ore (%d)" % gained)
	eq(int(st.ledger[(0 * Rules.RES_COUNT + Rules.R_ORE) * GameState.LEDGER_KINDS + GameState.LEDGER_EVENTS]), gained, "the ore is booked as an event")
	eq(Events.pending_for(st, 0).size(), 0, "the card is gone once answered")
	var bank0 := st.emp_research_bank[0]
	var id2 := Events.add_pending(st, Events.EV_DERELICT, 0, s, 0, -1)
	Orders.choose_event(st, 0, id2, 1)
	var pts := st.emp_research_bank[0] - bank0
	check(pts >= 25 and pts <= 50, "studying the logs gives 25 to 50 research (%d)" % pts)
	check(not bool(Orders.choose_event(st, 0, id2, 0)["ok"]), "an answered card cannot be answered twice")


func test_migrants_settle_on_the_largest_colony() -> void:
	var st := new_game(52)
	var home := st.home_colony(0)
	var pop0 := st.col_pop[home]
	var cr0 := st.stock(0, Rules.R_CREDITS)
	var id := Events.add_pending(st, Events.EV_MIGRANTS, 0, -1, 0, -1)
	Orders.choose_event(st, 0, id, 0)
	near(st.col_pop[home], pop0 + 1.5, 0.0001, "the homeworld grows by 1.5")
	eq(cr0 - st.stock(0, Rules.R_CREDITS), 30, "settling costs 30 credits")


func test_anomaly_surveys_pay_out_once() -> void:
	var st := new_game(53)
	var f := st.fleets_of(0)[0]
	var s := st.galaxy.neighbours(st.galaxy.home_star[0])[0]
	st.fl_star[f] = s
	st.anomaly[s] = Galaxy.ANOMALY_LENS
	st.refresh()
	var bank0 := st.emp_research_bank[0]
	var res := Orders.survey(st, 0, f)
	check(bool(res["ok"]), "the scout can survey: %s" % str(res["msg"]))
	TurnResolver.complete_survey(st, 0, f)
	eq(st.known[st.idx(0, s)], GameState.K_SURVEYED, "the star is surveyed")
	eq(st.anomaly[s], 0, "the anomaly is spent")
	var pts := st.emp_research_bank[0] - bank0
	check(pts >= 40 and pts <= 80, "a gravitational lens gives 40 to 80 research (%d)" % pts)
	check(not bool(Orders.survey(st, 0, f)["ok"]), "a surveyed star cannot be surveyed again")


func test_events_keep_coming() -> void:
	var st := new_game(54, Galaxy.SIZE_SMALL, 3, 0)
	var event_lines := 0
	var shocks := 0
	var kinds := {}
	for cycle in 150:
		Autopilot.play(st)
		TurnResolver.end_turn(st)
		for entry in st.log_entries:
			if int(entry["t"]) != st.turn - 1:
				continue
			var k := int(entry["k"])
			var x := str(entry["x"])
			if k == GameState.LOG_EVENT:
				event_lines += 1
				kinds[x.get_slice(" ", 0)] = true
			elif k == GameState.LOG_ECONOMY and x.begins_with("Market shock"):
				shocks += 1
	check(event_lines >= 10, "at least ten event lines in 150 cycles (%d)" % event_lines)
	check(kinds.size() >= 3, "at least three kinds of event (%s)" % ", ".join(PackedStringArray(kinds.keys())))
	note("150 cycles, seed 54: %d event lines, %d market-shock notices, first words %s" % [event_lines, shocks, str(kinds.keys())])
