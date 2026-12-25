extends "res://tests/test_case.gd"
## Victory paths (the Long Baseline Array, the Concord, Dominance) and defeats (outpaced, homeworld lost,
## bankruptcy), including the new-game switches that turn victory paths off.


func test_long_baseline_victory() -> void:
	var st := new_game(71)
	check(Orders.array_blocker(st, 0) != "", "the Array needs its technology")
	learn_all(st, 0)
	st.set_stock(0, Rules.R_CREDITS, 2000)
	st.set_stock(0, Rules.R_ISO, 200)
	var res := Orders.start_array(st, 0)
	check(bool(res["ok"]), "the Array can be started: %s" % str(res["msg"]))
	eq(st.emp_array[0], 0, "construction begins")
	st.emp_array[0] = Rules.ARRAY_CYCLES - 1
	TurnResolver.end_turn(st)
	eq(st.outcome, GameState.OUT_VICTORY, "finishing the Array wins")
	eq(st.outcome_kind, "LONG BASELINE", "the science victory")


func test_switched_off_archive_race() -> void:
	var st := new_game(72, Galaxy.SIZE_SMALL, 3, Rules.VIC_ALL & ~Rules.VIC_ARCHIVE)
	learn_all(st, 0)
	st.set_stock(0, Rules.R_CREDITS, 2000)
	st.set_stock(0, Rules.R_ISO, 200)
	has_text(Orders.array_blocker(st, 0), "switched off", "no Array when the archive race is off")


func test_a_rival_array_means_defeat() -> void:
	var st := new_game(73)
	st.emp_array[2] = Rules.ARRAY_CYCLES - 1
	TurnResolver.end_turn(st)
	eq(st.outcome, GameState.OUT_DEFEAT, "a rival's Array ends the game")
	eq(st.outcome_kind, "OUTPACED", "outpaced")


func test_losing_earth_is_defeat() -> void:
	var st := new_game(74)
	var p := -1
	for q in st.galaxy.planets_of(st.galaxy.home_star[0]):
		if st.planet_colony[q] < 0:
			p = q
			break
	st.add_colony(0, p, 2.0)
	st.refresh()
	Combat.capture(st, st.home_colony(0), 1)
	eq(st.emp_alive[0], 1, "the Directorate still holds a world")
	TurnResolver.end_turn(st)
	eq(st.outcome, GameState.OUT_DEFEAT, "losing Earth ends the game")
	eq(st.outcome_kind, "HOMEWORLD LOST", "homeworld lost")


func test_bankruptcy_is_defeat() -> void:
	var st := new_game(75)
	st.set_stock(0, Rules.R_CREDITS, -100000)
	for i in Rules.BANKRUPT_CYCLES - 1:
		TurnResolver.end_turn(st)
		eq(st.outcome, GameState.OUT_NONE, "still in office after %d cycle(s) of debt" % (i + 1))
	TurnResolver.end_turn(st)
	eq(st.outcome, GameState.OUT_DEFEAT, "four cycles of debt end the game")
	eq(st.outcome_kind, "BANKRUPTCY", "bankruptcy")


func test_concord_victory() -> void:
	var st := new_game(76)
	for e in range(1, st.empire_count):
		meet(st, 0, e)
		Diplomacy.sign(st, 0, e, Rules.TR_NAP)
		Diplomacy.sign(st, 0, e, Rules.TR_ALLIANCE)
	TurnResolver.end_turn(st)
	eq(st.outcome, GameState.OUT_VICTORY, "allied with everyone met")
	eq(st.outcome_kind, "CONCORD", "the Concord")


func test_dominance_victory_and_its_switch() -> void:
	var st := new_game(77)
	for e in range(1, st.empire_count):
		st.emp_alive[e] = 0
	TurnResolver.end_turn(st)
	eq(st.outcome_kind, "DOMINANCE", "the last civilisation standing dominates")
	var off := new_game(77, Galaxy.SIZE_SMALL, 3, Rules.VIC_ARCHIVE)
	for e in range(1, off.empire_count):
		off.emp_alive[e] = 0
	TurnResolver.end_turn(off)
	eq(off.outcome, GameState.OUT_NONE, "with Dominance switched off the game goes on")
