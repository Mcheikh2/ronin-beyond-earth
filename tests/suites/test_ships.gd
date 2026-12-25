extends "res://tests/test_case.gd"
## Ship designer: stats computed from hull and modules (values worked out by hand from Rules), and the
## errors that keep a design from being saved.


func _no_tech() -> PackedByteArray:
	var row := PackedByteArray()
	row.resize(Rules.TECHS.size())
	return row


func test_scout_stats() -> void:
	# SKIFF (mass 12, hp 18, power 2, 15 ore, 12 cr) + chemical thruster + long-base sensor + survey lab.
	var d := ShipDesign.compute(Rules.H_SKIFF, PackedInt32Array([Rules.M_CHEM, Rules.M_SENSOR, Rules.M_LAB]), _no_tech())
	check(d.is_valid(), "the starting scout is valid: %s" % str(d.errors))
	eq(d.mass, 25, "mass 12 + 6 + 3 + 4")
	eq(d.hp, 18, "hull points")
	eq(d.power, 0, "power 2 + 0 - 1 - 1")
	eq(d.thrust, 260, "thrust")
	near(d.speed, 10.4, 0.0001, "speed 260 / 25")
	eq(d.sensor, 2, "sensor 1 + 1")
	eq(d.supply, 4, "supply")
	eq(d.attack, 0, "unarmed")
	eq(d.cost, PackedInt32Array([30, 28, 0, 0]), "cost: credits 12+4+6+8, ore 15+6+3+4")
	eq(d.upkeep, 2, "upkeep round(30 / 20)")
	eq(d.build_cycles, 1, "build cycles 1 + floor(25 / 50)")
	check(d.can_survey and not d.can_colonise and not d.can_extract, "survey role only")
	eq(d.role(), "SURVEY", "role label")


func test_picket_stats() -> void:
	# FRIGATE (40, 55 hp, power 3, 45 ore, 25 cr) + 2 chemical thrusters + 2 mass drivers + armour + fission pile.
	var mods := PackedInt32Array([Rules.M_CHEM, Rules.M_CHEM, Rules.M_DRIVER, Rules.M_DRIVER, Rules.M_ARMOUR, Rules.M_PILE])
	var d := ShipDesign.compute(Rules.H_FRIGATE, mods, _no_tech())
	check(d.is_valid(), "the starting picket is valid: %s" % str(d.errors))
	eq(d.mass, 79, "mass 40 + 6 + 6 + 5 + 5 + 9 + 8")
	eq(d.hp, 80, "hull points 55 + 25 armour")
	eq(d.power, 5, "power 3 - 1 - 1 + 4")
	eq(d.attack, 12, "attack 6 + 6")
	near(d.speed, 6.6, 0.0001, "speed 520 / 79 rounded to 0.1")
	eq(d.cost, PackedInt32Array([51, 93, 0, 0]), "cost")
	eq(d.upkeep, 3, "upkeep round(51 / 20)")
	eq(d.build_cycles, 2, "build cycles 1 + floor(79 / 50)")
	near(d.strength(), 32.0, 0.0001, "strength 12 + 80 / 4")
	eq(d.role(), "WARSHIP", "role label")


func test_settler_stats_and_technology_bonuses() -> void:
	var mods := PackedInt32Array([Rules.M_CHEM, Rules.M_POD, Rules.M_PILE, Rules.M_BLADDER, Rules.M_SENSOR])
	var d := ShipDesign.compute(Rules.H_LUGGER, mods, _no_tech())
	check(d.is_valid(), "the starting settler is valid: %s" % str(d.errors))
	eq(d.mass, 66, "mass")
	eq(d.power, 5, "power")
	near(d.speed, 3.9, 0.0001, "speed 260 / 66")
	eq(d.supply, 7, "supply 4 + 3 bladder")
	eq(d.cost, PackedInt32Array([76, 81, 20, 0]), "cost includes 20 volatiles for the colonists")
	check(d.can_colonise, "colony role")
	var tech := _no_tech()
	tech[Rules.T_TANKAGE] = 1
	tech[Rules.T_OPTICS] = 1
	var d2 := ShipDesign.compute(Rules.H_LUGGER, mods, tech)
	eq(d2.supply, 10, "pressure tankage adds three cycles of supply")
	eq(d2.sensor, 3, "deep-field optics adds one sensor range")


func test_monitor_with_late_modules() -> void:
	var tech := _no_tech()
	for t in [Rules.T_MONITOR, Rules.T_LANCE, Rules.T_SCREEN, Rules.T_FUSION, Rules.T_TORPEDO]:
		tech[t] = 1
	var mods := PackedInt32Array([Rules.M_CHEM, Rules.M_CHEM, Rules.M_LANCE, Rules.M_LANCE, Rules.M_TORPEDO, Rules.M_ARMOUR, Rules.M_SCREEN, Rules.M_TORUS, Rules.M_PILE])
	var d := ShipDesign.compute(Rules.H_MONITOR, mods, tech)
	check(d.is_valid(), "a late monitor is valid: %s" % str(d.errors))
	eq(d.attack, 42, "attack 12 + 12 + 18")
	eq(d.shield, 4, "screen")
	eq(d.hp, 155, "hull points 130 + 25")
	eq(d.power, 4 - 3 - 3 - 1 - 2 + 8 + 4, "power")
	eq(d.cost[Rules.R_ISO], 1, "the torpedo costs an isotope")


func test_design_errors() -> void:
	var none := _no_tech()
	var wrong_slots := ShipDesign.compute(Rules.H_SKIFF, PackedInt32Array([Rules.M_CHEM, Rules.M_LAB, Rules.M_SENSOR]), none)
	check(not wrong_slots.is_valid(), "modules in the wrong slots are refused")
	has_text(" ".join(wrong_slots.errors), "does not fit", "slot error text")
	var no_drive := ShipDesign.compute(Rules.H_SKIFF, PackedInt32Array([-1, Rules.M_SENSOR, Rules.M_LAB]), none)
	has_text(" ".join(no_drive.errors), "at least one drive", "a design without a drive is refused")
	var locked := ShipDesign.compute(Rules.H_SKIFF, PackedInt32Array([Rules.M_ION, Rules.M_SENSOR, Rules.M_LAB]), none)
	has_text(" ".join(locked.errors), "needs ION SHEET DRIVE", "a module needs its technology")
	has_text(" ".join(locked.errors), "Power deficit", "ion drive overdraws a skiff")
	var hull := ShipDesign.compute(Rules.H_MONITOR, PackedInt32Array([Rules.M_CHEM, -1, -1, -1, -1, -1, -1, -1, -1]), none)
	has_text(" ".join(hull.errors), "MONITOR hull needs", "a hull needs its technology")
	var count := ShipDesign.compute(Rules.H_SKIFF, PackedInt32Array([Rules.M_CHEM, Rules.M_SENSOR]), none)
	has_text(" ".join(count.errors), "has 3 slots", "slot count must match")
	var unknown := ShipDesign.compute(9, PackedInt32Array([Rules.M_CHEM]), none)
	has_text(" ".join(unknown.errors), "Unknown hull", "unknown hull")


func test_saving_designs_through_orders() -> void:
	var st := new_game()
	var before := st.designs_of(0).size()
	var bad := Orders.save_design(st, 0, "BROKEN", Rules.H_SKIFF, PackedInt32Array([Rules.M_LAB, Rules.M_LAB, Rules.M_LAB]))
	check(not bool(bad["ok"]), "an invalid design is refused")
	var dup := Orders.save_design(st, 0, "pathfinder", Rules.H_SKIFF, PackedInt32Array([Rules.M_CHEM, Rules.M_SENSOR, Rules.M_LAB]))
	check(not bool(dup["ok"]), "names are unique per civilisation (case-folded)")
	var empty := Orders.save_design(st, 0, "\u0001\u0002 ##", Rules.H_SKIFF, PackedInt32Array([Rules.M_CHEM, Rules.M_SENSOR, Rules.M_LAB]))
	check(not bool(empty["ok"]), "a name of only control characters and symbols is refused")
	var good := Orders.save_design(st, 0, "  long  range\tscout ", Rules.H_SKIFF, PackedInt32Array([Rules.M_CHEM, Rules.M_SENSOR, Rules.M_LAB]))
	check(bool(good["ok"]), "a valid design is saved: %s" % str(good["msg"]))
	eq(st.designs_of(0).size(), before + 1, "the design list grows by one")
	eq(st.des_name[int(good["design"])], "LONG RANGE SCOUT", "names are cleaned: upper case, single spaces, no tabs")
	var r := Orders.retire_design(st, 0, int(good["design"]))
	check(bool(r["ok"]), "a design can be retired")
	eq(st.designs_of(0).size(), before, "retired designs leave the build list")
	check(Orders.build_blocker(st, 0, int(good["design"]), st.galaxy.home_star[0]) != "", "a retired design cannot be built")
