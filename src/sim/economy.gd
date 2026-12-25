class_name Economy
extends RefCounted
## Production, upkeep, life support, colony growth, research, market prices and trade routes.
##
## Stocks are integers. Fractions carry over per empire and resource, so nothing is rounded away. Goods
## (ore, volatiles, isotopes) can never go below zero: consumption takes what is there and records a
## shortage. Credits can go below zero only through upkeep; that is debt, and BANKRUPT_CYCLES cycles of debt
## in a row lose the game. Trade moves goods one way and credits the other at the mid price, so it conserves
## both; the commerce revenue that routes earn is booked as production.

const POP_CREDITS := 2.0
const POP_RESEARCH := 0.7
const HOME_CREDITS := 10.0
const HOME_RESEARCH := 4.0
const LIFE_SUPPORT := 0.12
const GROWTH := 0.07
const TRADE_CAP := [0, 30, 20, 4]
const OUTPOST_UPKEEP := 1
## Volatiles burned per ship per cycle as fuel.
const SHIP_FUEL := 0.25
## Administration: beyond ADMIN_FREE colonies, every colony lowers tax and research efficiency.
const ADMIN_FREE := 8
const ADMIN_STEP := 0.03


## Share of taxes and research an empire keeps after administration costs (1.0 up to ADMIN_FREE colonies).
static func admin_efficiency(colonies: int) -> float:
	return 1.0 / (1.0 + ADMIN_STEP * float(maxi(0, colonies - ADMIN_FREE)))


## A hostile armed fleet sits at the star and none of the owner's armed ships does.
static func blockaded(st: GameState, s: int, e: int) -> bool:
	var hostile := false
	var own := false
	for f in st.fleets_at(s):
		if st.fleet_attack(f) <= 0:
			continue
		var o := st.fl_owner[f]
		if o == e or (o >= 0 and st.has_treaty(e, o, Rules.TR_ALLIANCE)):
			own = true
		elif st.is_hostile(o, e):
			hostile = true
	return hostile and not own


## What an empire earns and spends per cycle at the current state. Used by the cycle itself and by the
## ledger screen. Returns {"prod", "cons": PackedFloat64Array (per resource), "research": float,
## "lines": Array of [label, resource, amount]}.
static func income(st: GameState, e: int) -> Dictionary:
	var prod := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	var cons := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	var lines: Array = []
	var ore_mult := 1.5 if st.has_tech(e, Rules.T_DEEPCORE) else 1.0
	var vol_mult := 1.5 if st.has_tech(e, Rules.T_CRACKING) else 1.0
	var tax := 0.0
	var research := 0.0
	var col_ore := 0.0
	var col_vol := 0.0
	for c in st.colonies_of(e):
		var k := 0.5 if st.col_flare[c] > 0 else 1.0
		if blockaded(st, st.colony_star(c), e):
			k *= 0.5
		var pop := st.col_pop[c]
		var home := st.col_home[c] == e
		tax += (POP_CREDITS * pop + (HOME_CREDITS if home else 0.0)) * k
		research += (POP_RESEARCH * pop + (HOME_RESEARCH if home else 0.0)) * k
		var p := st.col_planet[c]
		col_ore += float(st.galaxy.planet_ore[p]) * 1.5 * ore_mult * k
		col_vol += float(st.galaxy.planet_vol[p]) * 1.5 * vol_mult * k
	var out_ore := 0.0
	var out_vol := 0.0
	var out_iso := 0.0
	var outposts := st.outposts_of(e)
	for o in outposts:
		if blockaded(st, st.out_star[o], e):
			continue
		var t := st.out_target[o]
		if st.out_kind[o] == 0:
			out_ore += float(st.galaxy.planet_ore[t]) * 2.0 * ore_mult
			out_vol += float(st.galaxy.planet_vol[t]) * 2.0 * vol_mult
			var pt := st.galaxy.planet_type[t]
			if st.has_tech(e, Rules.T_ISOTOPES) and (pt == Rules.P_GAS or pt == Rules.P_MOLTEN):
				out_iso += float(st.galaxy.planet_iso[t]) * 1.5
		else:
			out_ore += float(st.galaxy.belt_ore[t]) * 2.5 * ore_mult
	var pacts := 0
	for c in st.empire_count:
		if c != e and st.emp_alive[c] == 1 and st.has_treaty(e, c, Rules.TR_RESEARCH):
			pacts += 1
	research *= 1.0 + 0.15 * float(mini(pacts, 2))
	var ncol := st.colonies_of(e).size()
	var eff := admin_efficiency(ncol)
	var admin := tax * (1.0 - eff)
	tax -= admin
	research *= eff
	var upkeep := 0.0
	var ships := 0
	for f in st.fleets_of(e):
		for h in st.ships_of(f):
			upkeep += float(st.design(st.sh_design[h]).upkeep)
			ships += 1
	var fuel := SHIP_FUEL * float(ships)
	var out_upkeep := float(outposts.size() * OUTPOST_UPKEEP)
	var array_upkeep := float(Rules.ARRAY_UPKEEP) if st.emp_array[e] >= 0 else 0.0
	var life := LIFE_SUPPORT * st.total_pop(e)
	var grants := tax * Rules.FUNDING_SHARE * float(st.emp_funding[e])
	research += grants / Rules.FUNDING_RATE
	prod[Rules.R_CREDITS] = tax
	prod[Rules.R_ORE] = col_ore + out_ore
	prod[Rules.R_VOL] = col_vol + out_vol
	prod[Rules.R_ISO] = out_iso
	cons[Rules.R_CREDITS] = upkeep + out_upkeep + array_upkeep + grants
	cons[Rules.R_VOL] = life + fuel
	lines.append(["Colony taxes", Rules.R_CREDITS, tax + admin])
	if admin > 0.0:
		lines.append(["Administration (%d colonies, %d%% kept)" % [ncol, int(round(eff * 100.0))], Rules.R_CREDITS, -admin])
	lines.append(["Ship upkeep", Rules.R_CREDITS, -upkeep])
	if out_upkeep > 0.0:
		lines.append(["Outpost upkeep", Rules.R_CREDITS, -out_upkeep])
	if array_upkeep > 0.0:
		lines.append(["Long Baseline Array works", Rules.R_CREDITS, -array_upkeep])
	if grants > 0.0:
		lines.append(["Laboratory grants", Rules.R_CREDITS, -grants])
	lines.append(["Colony mining", Rules.R_ORE, col_ore])
	if out_ore > 0.0:
		lines.append(["Outpost extraction", Rules.R_ORE, out_ore])
	lines.append(["Colony wells", Rules.R_VOL, col_vol])
	if out_vol > 0.0:
		lines.append(["Outpost extraction", Rules.R_VOL, out_vol])
	lines.append(["Life support", Rules.R_VOL, -life])
	if fuel > 0.0:
		lines.append(["Fleet fuel", Rules.R_VOL, -fuel])
	if out_iso > 0.0:
		lines.append(["Isotope refining", Rules.R_ISO, out_iso])
	return {"prod": prod, "cons": cons, "research": research, "lines": lines, "pacts": pacts, "grants": grants}


## Run production, consumption, research and growth for every living empire.
static func run(st: GameState) -> void:
	for e in st.empire_count:
		if st.emp_alive[e] == 0:
			continue
		var inc := income(st, e)
		var prod: PackedFloat64Array = inc["prod"]
		var cons: PackedFloat64Array = inc["cons"]
		var shortage := false
		for r in Rules.RES_COUNT:
			var ci := (e * Rules.RES_COUNT + r) * 2
			var amount := prod[r] + st.emp_carry[ci]
			var whole := floori(amount)
			st.emp_carry[ci] = amount - float(whole)
			if whole > 0:
				st.book(e, r, whole, GameState.LEDGER_PRODUCED)
			var need_f := cons[r] + st.emp_carry[ci + 1]
			var need := floori(need_f)
			st.emp_carry[ci + 1] = need_f - float(need)
			if need <= 0:
				continue
			var take := need
			if r != Rules.R_CREDITS:
				take = mini(need, st.stock(e, r))
				if take < need and r == Rules.R_VOL:
					shortage = true
			if take > 0:
				st.book(e, r, -take, GameState.LEDGER_CONSUMED)
		st.emp_shortage[e] = 1 if shortage else 0
		if shortage:
			st.add_log(e, GameState.LOG_WARNING, "Volatiles ran short: life support is rationed and colonies shrink.")
		var rp_f: float = float(inc["research"]) + st.emp_rcarry[e]
		var rp := floori(rp_f)
		st.emp_rcarry[e] = rp_f - float(rp)
		st.research_last[e] = rp
		_research(st, e, rp)
		if st.stock(e, Rules.R_CREDITS) < 0:
			st.emp_debt_cycles[e] += 1
			st.add_log(e, GameState.LOG_WARNING, "The treasury is in debt (%d of %d cycles before bankruptcy)." % [st.emp_debt_cycles[e], Rules.BANKRUPT_CYCLES])
		else:
			st.emp_debt_cycles[e] = 0
	_grow(st)


static func _research(st: GameState, e: int, rp: int) -> void:
	var t := st.emp_research[e]
	if t < 0:
		st.emp_research_bank[e] += rp
		return
	var i := e * Rules.TECHS.size() + t
	st.tech_progress[i] += rp + st.emp_research_bank[e]
	st.emp_research_bank[e] = 0
	var cost: int = Rules.TECHS[t]["cost"]
	if st.tech_progress[i] >= cost:
		st.emp_research_bank[e] = st.tech_progress[i] - cost
		st.tech_progress[i] = cost
		st.tech_done[i] = 1
		st.emp_research[e] = -1
		st.invalidate_designs(e)
		st.add_log(e, GameState.LOG_RESEARCH, "Research complete: %s. %s" % [Rules.tech_name(t), Rules.TECHS[t]["effect"]])


static func _grow(st: GameState) -> void:
	for c in st.col_owner.size():
		var e := st.col_owner[c]
		var pop := st.col_pop[c]
		var mx := maxf(0.5, st.max_pop(e, st.col_planet[c]))
		if st.col_plague[c] > 0:
			pop -= pop * 0.08 * (0.5 if st.has_tech(e, Rules.T_QUARANTINE) else 1.0)
			st.col_plague[c] -= 1
		elif st.emp_shortage[e] == 1:
			pop -= pop * 0.02
		elif pop < mx:
			var rate := GROWTH * (1.25 if st.has_tech(e, Rules.T_ECOLOGY) else 1.0)
			pop += rate * pop * (1.0 - pop / mx)
		elif pop > mx:
			pop -= (pop - mx) * 0.1
		st.col_pop[c] = maxf(0.5, pop)
		if st.col_flare[c] > 0:
			st.col_flare[c] -= 1


# --- markets and trade -------------------------------------------------------------------------------

static func net_last(st: GameState, e: int, r: int) -> int:
	var base := (e * Rules.RES_COUNT + r) * GameState.LEDGER_KINDS
	return int(st.ledger_last[base + GameState.LEDGER_PRODUCED] - st.ledger_last[base + GameState.LEDGER_CONSUMED])


static func demand(st: GameState, e: int, r: int) -> float:
	var cols := float(st.colonies_of(e).size())
	match r:
		Rules.R_ORE:
			var queued := 0
			for q in st.bq_owner.size():
				if st.bq_owner[q] == e:
					queued += 1
			return 40.0 + 14.0 * cols + 10.0 * float(queued)
		Rules.R_VOL:
			return 15.0 + 1.2 * st.total_pop(e) + 8.0 * cols
		Rules.R_ISO:
			return 5.0 + 3.0 * float(st.tech_count(e))
	return 1.0


## Local price of a good in credits: base price scaled by the square root of demand over supply, where
## supply is the stock plus four cycles of last cycle's net output.
static func price(st: GameState, e: int, r: int) -> float:
	if r == Rules.R_CREDITS:
		return 1.0
	var supply := maxf(1.0, float(st.stock(e, r)) + 4.0 * float(net_last(st, e, r)))
	var p: float = float(Rules.BASE_PRICE[r]) * clampf(sqrt(demand(st, e, r) / supply), 0.35, 3.0)
	if st.shock_good == r:
		p *= st.shock_mult
	return snappedf(p, 0.01)


## Trade along every route (a trade treaty between two civilisations at peace).
static func trade(st: GameState) -> void:
	st.trade_last = []
	for a in st.empire_count:
		for b in range(a + 1, st.empire_count):
			if st.emp_alive[a] == 0 or st.emp_alive[b] == 0:
				continue
			if not st.has_treaty(a, b, Rules.TR_TRADE) or st.dstate(a, b) != Rules.D_PEACE:
				continue
			var value := 0
			for r in range(1, Rules.RES_COUNT):
				var pa := price(st, a, r)
				var pb := price(st, b, r)
				var hi := maxf(pa, pb)
				if hi <= 0.0 or absf(pa - pb) / hi < 0.1:
					continue
				var x := a if pa < pb else b
				var y := b if x == a else a
				var gap := absf(pa - pb) / hi
				var mid := (pa + pb) * 0.5
				var volume := int(floor(minf(float(st.stock(x, r)) * 0.06, float(TRADE_CAP[r])) * minf(1.0, gap * 2.0)))
				var credits := st.stock(y, Rules.R_CREDITS)
				if credits <= 0:
					continue
				volume = mini(volume, int(floor(float(credits) / mid)))
				if volume <= 0:
					continue
				var paid := int(ceil(float(volume) * mid))
				paid = mini(paid, credits)
				st.book(x, r, -volume, GameState.LEDGER_TRADED)
				st.book(y, r, volume, GameState.LEDGER_TRADED)
				st.book(y, Rules.R_CREDITS, -paid, GameState.LEDGER_TRADED)
				st.book(x, Rules.R_CREDITS, paid, GameState.LEDGER_TRADED)
				value += paid
				st.trade_last.append({"from": x, "to": y, "r": r, "v": volume, "p": mid, "cr": paid})
			for e in [a, b]:
				var rate := 1.5 if st.has_tech(e, Rules.T_EXCHANGE) else 1.0
				var revenue := int(floor((2.0 + 0.04 * float(value)) * rate))
				st.book(e, Rules.R_CREDITS, revenue, GameState.LEDGER_PRODUCED)
				st.trade_last.append({"from": -1, "to": e, "r": 0, "v": revenue, "p": 1.0, "cr": revenue, "partner": b if e == a else a})
