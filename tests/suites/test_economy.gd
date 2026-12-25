extends "res://tests/test_case.gd"
## Economy invariants: every change of a stock is booked in the ledger, goods never go negative, trade
## conserves goods and credits, prices follow supply and demand.

const R := Rules.RES_COUNT
const K := GameState.LEDGER_KINDS


## The change of a stock that last cycle's ledger accounts for.
func _ledger_delta(st: GameState, e: int, r: int) -> int:
	var b := (e * R + r) * K
	var l := st.ledger_last
	return int(l[b + GameState.LEDGER_PRODUCED] - l[b + GameState.LEDGER_CONSUMED] - l[b + GameState.LEDGER_SPENT]
		+ l[b + GameState.LEDGER_TRADED] + l[b + GameState.LEDGER_EVENTS])


func test_ledger_accounts_for_every_change() -> void:
	var st := new_game(11, Galaxy.SIZE_SMALL, 3, 0)
	var mismatches := 0
	var negative := 0
	var first_bad := ""
	for cycle in 120:
		var before := st.stocks.duplicate()
		Autopilot.play(st)
		TurnResolver.end_turn(st)
		for e in st.empire_count:
			for r in R:
				var change := int(st.stocks[e * R + r] - before[e * R + r])
				if change != _ledger_delta(st, e, r):
					mismatches += 1
					if first_bad == "":
						first_bad = "cycle %d empire %d resource %d: stock moved %d, ledger says %d" % [st.turn - 1, e, r, change, _ledger_delta(st, e, r)]
				if r != Rules.R_CREDITS and st.stocks[e * R + r] < 0:
					negative += 1
	eq(mismatches, 0, "stock changes the ledger does not explain (first: %s)" % first_bad)
	eq(negative, 0, "negative stocks of goods over 120 cycles")


func test_trade_conserves_goods_and_credits() -> void:
	var st := new_game(12)
	meet(st, 0, 1)
	Diplomacy.sign(st, 0, 1, Rules.TR_TRADE)
	st.set_stock(0, Rules.R_ORE, 2000)
	st.set_stock(1, Rules.R_ORE, 0)
	st.ledger.fill(0)
	var before := st.stocks.duplicate()
	var p_low := Economy.price(st, 0, Rules.R_ORE)
	var p_high := Economy.price(st, 1, Rules.R_ORE)
	check(p_low < p_high, "ore is cheap where it is plentiful (%.2f) and dear where it is not (%.2f)" % [p_low, p_high])
	Economy.trade(st)
	var moved := false
	for tr in st.trade_last:
		if int(tr["from"]) == 0 and int(tr["to"]) == 1 and int(tr["r"]) == Rules.R_ORE:
			moved = true
			check(int(tr["v"]) > 0 and int(tr["cr"]) > 0, "a route moves goods for credits")
	check(moved, "ore flows from the player to the civilisation that lacks it")
	for r in R:
		var traded := 0
		for e in st.empire_count:
			traded += int(st.ledger[(e * R + r) * K + GameState.LEDGER_TRADED])
		eq(traded, 0, "trade bookings of resource %d sum to zero" % r)
	var ore_total := 0
	var ore_before := 0
	for e in st.empire_count:
		ore_total += int(st.stocks[e * R + Rules.R_ORE])
		ore_before += int(before[e * R + Rules.R_ORE])
	eq(ore_total, ore_before, "the galaxy's ore is the same after trade")
	check(st.stock(0, Rules.R_ORE) < 2000 and st.stock(1, Rules.R_ORE) > 0, "stocks moved")


func test_no_trade_without_treaty_or_at_war() -> void:
	var st := new_game(13)
	meet(st, 0, 1)
	st.set_stock(0, Rules.R_ORE, 2000)
	st.set_stock(1, Rules.R_ORE, 0)
	Economy.trade(st)
	eq(st.trade_last.size(), 0, "no route without a trade treaty")
	Diplomacy.sign(st, 0, 1, Rules.TR_TRADE)
	Diplomacy.declare_war(st, 1, 0)
	Economy.trade(st)
	eq(st.trade_last.size(), 0, "war ends trade")


func test_prices_follow_supply_demand_and_shocks() -> void:
	var st := new_game(14)
	st.set_stock(0, Rules.R_VOL, 5000)
	var cheap := Economy.price(st, 0, Rules.R_VOL)
	st.set_stock(0, Rules.R_VOL, 0)
	var dear := Economy.price(st, 0, Rules.R_VOL)
	check(dear > cheap, "volatiles cost more when the stock is empty (%.2f > %.2f)" % [dear, cheap])
	near(dear, 3.0 * float(Rules.BASE_PRICE[Rules.R_VOL]), 0.001, "price is capped at three times the base")
	st.shock_good = Rules.R_VOL
	st.shock_mult = 1.8
	near(Economy.price(st, 0, Rules.R_VOL), snappedf(dear * 1.8, 0.01), 0.011, "a market shock multiplies the price")
	eq(Economy.price(st, 0, Rules.R_CREDITS), 1.0, "a credit costs one credit")


func test_goods_never_go_negative_and_shortage_shrinks_colonies() -> void:
	var st := new_game(15)
	st.set_stock(0, Rules.R_VOL, 0)
	# Starve the player: no output of volatiles at all.
	for p in st.galaxy.planet_vol.size():
		st.galaxy.planet_vol[p] = 0
	var home := st.home_colony(0)
	var pop0 := st.col_pop[home]
	Economy.run(st)
	check(st.stock(0, Rules.R_VOL) >= 0, "volatiles stay at or above zero")
	eq(st.emp_shortage[0], 1, "the shortage is flagged")
	check(st.col_pop[home] < pop0, "a short colony shrinks (%.3f < %.3f)" % [st.col_pop[home], pop0])


func test_debt_counts_toward_bankruptcy() -> void:
	var st := new_game(16)
	st.set_stock(0, Rules.R_CREDITS, -5000)
	Economy.run(st)
	eq(st.emp_debt_cycles[0], 1, "one cycle in debt")
	Economy.run(st)
	eq(st.emp_debt_cycles[0], 2, "two cycles in debt")
	st.set_stock(0, Rules.R_CREDITS, 100000)
	Economy.run(st)
	eq(st.emp_debt_cycles[0], 0, "paying the debt resets the count")


func test_administration_costs_grow_with_colonies() -> void:
	eq(Economy.admin_efficiency(1), 1.0, "a single colony keeps everything")
	eq(Economy.admin_efficiency(Economy.ADMIN_FREE), 1.0, "no cost up to the free limit")
	near(Economy.admin_efficiency(Economy.ADMIN_FREE + 10), 1.0 / 1.3, 0.0001, "ten colonies over the limit keep 1 / 1.3")
	var st := new_game(17)
	var added := 0
	for p in st.galaxy.planet_star.size():
		if added >= 12:
			break
		if st.planet_colony[p] < 0 and st.galaxy.star_sentinel[st.galaxy.planet_star[p]] == 0:
			st.add_colony(0, p, 2.0)
			added += 1
	st.refresh()
	var inc := Economy.income(st, 0)
	var found := false
	for line in inc["lines"]:
		if str(line[0]).begins_with("Administration"):
			found = true
			check(float(line[2]) < 0.0, "administration is a cost")
	check(found, "the ledger lists the administration cost of 13 colonies")


func test_research_completes_and_carries_over() -> void:
	var st := new_game(18)
	var res := Orders.set_research(st, 0, Rules.T_OPTICS)
	check(bool(res["ok"]), "research can be set: %s" % str(res["msg"]))
	var cost: int = Rules.TECHS[Rules.T_OPTICS]["cost"]
	st.tech_progress[0 * Rules.TECHS.size() + Rules.T_OPTICS] = cost - 1
	Economy.run(st)
	check(st.has_tech(0, Rules.T_OPTICS), "the technology completes")
	eq(st.emp_research[0], -1, "research is free for a new choice")
	check(st.emp_research_bank[0] > 0, "points beyond the cost are banked (%d)" % st.emp_research_bank[0])
	var locked := Orders.set_research(st, 0, Rules.T_BASELINE)
	check(not bool(locked["ok"]), "a technology with unmet requirements cannot be chosen")
	has_text(str(locked["msg"]), "needs", "the refusal names what is missing")
