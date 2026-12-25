extends "res://tests/test_case.gd"
## Whole games played by the scripted player (Autopilot) against three AI civilisations.


func test_two_hundred_cycles_make_progress() -> void:
	# Victory paths switched off so the game runs the full 200 cycles.
	var st := new_game(2026, Galaxy.SIZE_STANDARD, 3, 0)
	var worst := 0.0
	var total := 0.0
	var negative := 0
	var battles := 0
	var events := 0
	var techs_at_50 := 0
	var cols_at_50 := 0
	for cycle in 200:
		Autopilot.play(st)
		var t0 := Time.get_ticks_usec()
		var reports := TurnResolver.end_turn(st)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		total += ms
		worst = maxf(worst, ms)
		for rep in reports:
			if str(rep["type"]) == "battle":
				battles += 1
		for entry in st.log_entries:
			if int(entry["t"]) == st.turn - 1 and int(entry["k"]) == GameState.LOG_EVENT:
				events += 1
		for e in st.empire_count:
			for r in range(1, Rules.RES_COUNT):
				if st.stock(e, r) < 0:
					negative += 1
		if st.turn == 51:
			techs_at_50 = st.tech_count(0)
			cols_at_50 = st.colonies_of(0).size()
	eq(st.turn, 201, "two hundred cycles were played")
	eq(st.outcome, GameState.OUT_NONE, "the scripted player is neither beaten nor bankrupt")
	eq(negative, 0, "no stock of goods ever went negative")
	var cols := st.colonies_of(0).size()
	var techs := st.tech_count(0)
	check(cols >= 6, "the player founded at least five colonies (holds %d)" % cols)
	check(st.outposts_of(0).size() >= 3, "and at least three outposts (%d)" % st.outposts_of(0).size())
	check(techs >= 10, "and researched at least ten technologies (%d)" % techs)
	check(techs > techs_at_50 and cols > cols_at_50, "research and expansion continued after cycle 50 (%d -> %d techs, %d -> %d colonies)" % [techs_at_50, techs, cols_at_50, cols])
	var met := 0
	var treaties := 0
	for e in range(1, st.empire_count):
		if st.met(0, e):
			met += 1
		if st.dip_treaty[e] != 0:
			treaties += 1
	check(met >= 2, "the player met at least two civilisations (%d)" % met)
	check(treaties >= 1, "and signed at least one treaty (%d civilisations)" % treaties)
	check(events >= 10, "events happened along the way (%d)" % events)
	check(battles >= 1, "and at least one battle was fought (%d)" % battles)
	for e in range(1, st.empire_count):
		if st.emp_alive[e] == 1:
			check(st.colonies_of(e).size() >= 3, "civilisation %s expanded (%d colonies)" % [st.empire_short(e), st.colonies_of(e).size()])
			check(st.tech_count(e) >= 6, "civilisation %s researched (%d technologies)" % [st.empire_short(e), st.tech_count(e)])
	note("200 cycles, standard galaxy, seed 2026: player %d colonies, %d outposts, %d technologies; %d battles, %d event lines" % [cols, st.outposts_of(0).size(), techs, battles, events])
	note("cycle resolution (AI included, scripted player excluded): mean %.2f ms, worst %.2f ms" % [total / 200.0, worst])


func test_the_same_seed_plays_the_same_game() -> void:
	var a := new_game(99, Galaxy.SIZE_SMALL, 3, 0)
	var b := new_game(99, Galaxy.SIZE_SMALL, 3, 0)
	play(a, 100)
	play(b, 100)
	eq(a.digest(), b.digest(), "two games from seed 99 are identical after 100 cycles")
	var c := new_game(100, Galaxy.SIZE_SMALL, 3, 0)
	play(c, 100)
	check(a.digest() != c.digest(), "seed 100 plays a different game")


func test_a_full_rules_game_reaches_an_ending() -> void:
	var st := new_game(7, Galaxy.SIZE_STANDARD, 3, Rules.VIC_ALL)
	play(st, 300)
	check(st.outcome != GameState.OUT_NONE, "with every victory path on, a game ends within 300 cycles")
	note("seed 7, standard galaxy, all victory paths: %s at cycle %d (%s)" % [st.outcome_kind, st.turn, st.outcome_text])
