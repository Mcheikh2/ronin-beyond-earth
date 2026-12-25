class_name TurnResolver
extends RefCounted
## One cycle of play, in a fixed order: open choices, AI plans, movement, encounters, sieges, surveys,
## construction, economy, trade, research, supply, opinion, events, victory and defeat. The order never
## depends on anything but the state, which is what makes a game reproducible from its seed and orders.


## Resolve the current cycle and advance to the next. Returns the reports created this cycle.
static func end_turn(st: GameState) -> Array:
	if st.outcome != GameState.OUT_NONE:
		return []
	var first_report := st.reports.size()
	Events.default_pending(st)
	for e in range(1, st.empire_count):
		if st.emp_alive[e] == 1:
			CivAI.plan(st, e)
	_standing_orders(st)
	_move(st)
	st.refresh()
	for s in Combat.battle_stars(st):
		st.reports.append(Combat.resolve(st, s))
	Combat.sieges(st)
	_surveys(st)
	_construction(st)
	st.refresh()
	Economy.run(st)
	Economy.trade(st)
	_array(st)
	_supply(st)
	Diplomacy.decay(st)
	Events.roll(st)
	st.refresh()
	_outcome(st)
	if st.reports.size() > 120:
		var drop := st.reports.size() - 120
		st.reports = st.reports.slice(drop)
		first_report = maxi(0, first_report - drop)
	st.ledger_last = st.ledger.duplicate()
	st.ledger.fill(0)
	st.turn += 1
	return st.reports.slice(mini(first_report, st.reports.size()))


## Fleets with the "explore" standing order pick their next survey target (the player's included).
static func _standing_orders(st: GameState) -> void:
	for f in st.fl_owner.size():
		if st.fl_alive[f] == 1 and st.fl_auto[f] == 1 and st.fl_owner[f] >= 0:
			CivAI.explore_step(st, st.fl_owner[f], f)


static func _move(st: GameState) -> void:
	for f in st.fl_owner.size():
		if st.fl_alive[f] == 0 or st.fl_owner[f] == Rules.NEUTRAL:
			continue
		var path: PackedInt32Array = st.fl_path[f]
		if st.fl_next[f] < 0 and path.is_empty():
			continue
		var budget := st.fleet_speed(f)
		if st.fl_supply[f] <= 0:
			budget *= 0.5
		var e := st.fl_owner[f]
		while budget > 0.0:
			if st.fl_next[f] < 0:
				if path.is_empty():
					break
				st.fl_next[f] = path[0]
				path.remove_at(0)
				st.fl_progress[f] = 0.0
			var lane := st.galaxy.lane_length(st.fl_star[f], st.fl_next[f])
			var need := lane - st.fl_progress[f]
			if budget + 1e-9 >= need:
				budget -= need
				st.fl_prev[f] = st.fl_star[f]
				st.fl_star[f] = st.fl_next[f]
				st.fl_next[f] = -1
				st.fl_progress[f] = 0.0
				var k := st.idx(e, st.fl_star[f])
				if st.known[k] < GameState.K_VISITED:
					st.known[k] = GameState.K_VISITED
				if _hostile_armed_at(st, e, st.fl_star[f]):
					break
			else:
				st.fl_progress[f] += budget
				budget = 0.0
		st.fl_path[f] = path
		if st.fl_next[f] < 0 and path.is_empty() and st.fl_task[f] == GameState.TASK_MOVE:
			st.fl_task[f] = GameState.TASK_IDLE


static func _hostile_armed_at(st: GameState, e: int, s: int) -> bool:
	for g in st.fleets_at(s):
		if st.is_hostile(e, st.fl_owner[g]) and st.fleet_attack(g) > 0:
			return true
	for c in st.col_owner.size():
		if st.colony_star(c) == s and st.is_hostile(e, st.col_owner[c]):
			return true
	return false


static func _surveys(st: GameState) -> void:
	for f in st.fl_owner.size():
		if st.fl_alive[f] == 0 or st.fl_task[f] != GameState.TASK_SURVEY:
			continue
		var e := st.fl_owner[f]
		st.fl_task[f] = GameState.TASK_IDLE
		if not st.fleet_docked(f) or st.fleet_ship_with(f, "survey") < 0:
			continue
		complete_survey(st, e, f)


## Survey the star a fleet is at: planets, belts and resources become known, and any anomaly resolves.
static func complete_survey(st: GameState, e: int, f: int) -> void:
	var s := st.fl_star[f]
	var k := st.idx(e, s)
	if st.known[k] >= GameState.K_SURVEYED:
		return
	st.known[k] = GameState.K_SURVEYED
	var g := st.galaxy
	var best := ""
	var best_h := 0.0
	for p in g.planets_of(s):
		var h := st.habitability(e, p)
		if h > best_h:
			best_h = h
			best = g.planet_name[p]
	var note := "Survey of %s: %d planet%s, %d belt%s." % [g.star_name[s], g.star_planet_count[s],
		"" if g.star_planet_count[s] == 1 else "s", g.star_belt_count[s], "" if g.star_belt_count[s] == 1 else "s"]
	if best_h >= 0.25:
		note += " %s is habitable (%.2f)." % [best, best_h]
	if st.anomaly[s] > 0:
		note += " Anomaly: " + Events.survey_anomaly(st, e, s, f)
	st.add_log(e, GameState.LOG_EXPLORE, note, s)


static func _construction(st: GameState) -> void:
	var q := 0
	while q < st.bq_owner.size():
		st.bq_left[q] -= 1
		if st.bq_left[q] > 0:
			q += 1
			continue
		var e := st.bq_owner[q]
		var d := st.bq_design[q]
		var s := st.bq_star[q]
		st.bq_owner.remove_at(q)
		st.bq_design.remove_at(q)
		st.bq_star.remove_at(q)
		st.bq_left.remove_at(q)
		if st.emp_alive[e] == 0:
			continue
		var f := st.add_fleet(e, s, "%s %d" % [st.des_name[d], st.emp_serial[e] + 1])
		var h := st.add_ship(f, d)
		st.add_log(e, GameState.LOG_COLONY, "%s commissioned at %s." % [st.ship_label(h), st.galaxy.star_name[s]], s)


static func _array(st: GameState) -> void:
	for e in st.empire_count:
		if st.emp_alive[e] == 0 or st.emp_array[e] < 0:
			continue
		var hc := st.home_colony(e)
		if hc < 0 or st.col_owner[hc] != e:
			st.emp_array[e] = -1
			st.add_log(e, GameState.LOG_WARNING, "The Long Baseline Array was lost with the homeworld.")
			continue
		if st.col_siege[hc] > 0 or st.stock(e, Rules.R_CREDITS) < 0:
			st.add_log(e, GameState.LOG_WARNING, "Array works halted this cycle (siege or debt).")
			continue
		st.emp_array[e] += 1


static func _supply(st: GameState) -> void:
	for f in st.fl_owner.size():
		if st.fl_alive[f] == 0 or st.fl_owner[f] < 0:
			continue
		var e := st.fl_owner[f]
		var at := st.fl_star[f]
		if st.supplied[st.idx(e, at)] == 1:
			st.fl_supply[f] = st.fleet_max_supply(f)
			# Ships in supply are repaired by a fifth of their hull points per cycle.
			for h in st.ships_of(f):
				var mx := float(st.design(st.sh_design[h]).hp)
				st.sh_hp[h] = minf(mx, st.sh_hp[h] + mx * 0.2)
			continue
		st.fl_supply[f] -= 1
		if st.fl_supply[f] >= 0:
			continue
		st.fl_supply[f] = 0
		var lost := PackedStringArray()
		for h in st.ships_of(f):
			var mx2 := float(st.design(st.sh_design[h]).hp)
			st.sh_hp[h] -= mx2 * 0.1
			if st.sh_hp[h] <= 0.0:
				lost.append(st.ship_label(h))
				st.kill_ship(h)
		if not lost.is_empty():
			st.add_log(e, GameState.LOG_WARNING, "Out of supply: %s lost." % ", ".join(lost), at)


## Victory and defeat, from the player's side. AI civilisations can also win the science race.
static func _outcome(st: GameState) -> void:
	for e in st.empire_count:
		if st.emp_alive[e] == 1 and st.emp_array[e] >= Rules.ARRAY_CYCLES:
			if e == 0:
				_end(st, GameState.OUT_VICTORY, "LONG BASELINE", "The Long Baseline Array is complete. The Directorate hears the Quiet Builders' archive first.")
			else:
				_end(st, GameState.OUT_DEFEAT, "OUTPACED", "The %s completed a Long Baseline Array first." % st.empire_name(e))
			return
	var hc := st.home_colony(0)
	if hc < 0 or st.col_owner[hc] != 0:
		_end(st, GameState.OUT_DEFEAT, "HOMEWORLD LOST", "Earth has fallen. The Directorate is dissolved.")
		return
	if st.emp_debt_cycles[0] >= Rules.BANKRUPT_CYCLES:
		_end(st, GameState.OUT_DEFEAT, "BANKRUPTCY", "%d cycles of debt: the Directorate's budget is withdrawn." % Rules.BANKRUPT_CYCLES)
		return
	if (st.victory_mask & Rules.VIC_CONCORD) != 0 and Diplomacy.concord(st, 0):
		_end(st, GameState.OUT_VICTORY, "CONCORD", "Every civilisation we met is now our ally: the first contacts became a concord.")
		return
	var mine := st.colonies_of(0).size()
	var all := st.col_owner.size()
	var others_alive := false
	for e in range(1, st.empire_count):
		if st.emp_alive[e] == 1:
			others_alive = true
	if all > 0 and float(mine) / float(all) >= Rules.DOMINANCE_SHARE:
		st.emp_dominance[0] += 1
	else:
		st.emp_dominance[0] = 0
	if (st.victory_mask & Rules.VIC_DOMINANCE) != 0 and (not others_alive or st.emp_dominance[0] >= Rules.DOMINANCE_CYCLES):
		_end(st, GameState.OUT_VICTORY, "DOMINANCE", "The Directorate holds %d of the %d settled worlds." % [mine, all])


static func _end(st: GameState, result: int, kind: String, text: String) -> void:
	st.outcome = result
	st.outcome_kind = kind
	st.outcome_text = text
	st.add_log(0, GameState.LOG_INFO, "%s: %s" % [kind, text])
