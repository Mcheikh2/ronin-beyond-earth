class_name Orders
extends RefCounted
## Every action a player or an AI civilisation can take. The interface, the AI, the autopilot and the tests
## all go through these functions, which check the rules and change the state at once. Each returns
## {"ok": bool, "msg": String}; a refused order changes nothing.

const NAME_MAX := 20


static func _ok(msg: String) -> Dictionary:
	return {"ok": true, "msg": msg}


static func _no(msg: String) -> Dictionary:
	return {"ok": false, "msg": msg}


static func _live(st: GameState, e: int) -> String:
	if st.outcome != GameState.OUT_NONE:
		return "The game is over."
	if e < 0 or e >= st.empire_count or st.emp_alive[e] == 0:
		return "No such civilisation."
	return ""


static func _own_fleet(st: GameState, e: int, f: int) -> String:
	if f < 0 or f >= st.fl_owner.size() or st.fl_alive[f] == 0:
		return "No such fleet."
	if st.fl_owner[f] != e:
		return "That fleet is not yours."
	return ""


## Keep names printable: letters, digits, spaces and a little punctuation, upper case, at most 20
## characters. Control characters and anything else are dropped.
static func clean_name(text: String) -> String:
	var out := ""
	for ch in text.to_upper():
		var c := ch.unicode_at(0)
		if (c >= 65 and c <= 90) or (c >= 48 and c <= 57) or ch == " " or ch == "-" or ch == "'" or ch == ".":
			out += ch
		elif c == 9 or c == 10 or c == 13:
			# Tabs and line breaks separate words like spaces do.
			out += " "
	out = out.strip_edges()
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out.substr(0, NAME_MAX)


# --- research --------------------------------------------------------------------------------------

static func set_research(st: GameState, e: int, t: int) -> Dictionary:
	var why := _live(st, e)
	if why != "":
		return _no(why)
	if t < 0 or t >= Rules.TECHS.size():
		return _no("Unknown technology.")
	if st.has_tech(e, t):
		return _no("%s is already known." % Rules.tech_name(t))
	if not st.tech_available(e, t):
		var missing: PackedStringArray = []
		for r in Rules.TECHS[t]["req"]:
			if not st.has_tech(e, int(r)):
				missing.append(Rules.tech_name(int(r)))
		return _no("%s needs %s first." % [Rules.tech_name(t), ", ".join(missing)])
	st.emp_research[e] = t
	return _ok("Research set: %s." % Rules.tech_name(t))


# --- construction ----------------------------------------------------------------------------------

static func build_blocker(st: GameState, e: int, d: int, star: int) -> String:
	if d < 0 or d >= st.des_owner.size() or st.des_owner[d] != e:
		return "No such design."
	if st.des_obsolete[d] == 1:
		return "That design is retired."
	var sd := st.design(d)
	if not sd.is_valid():
		return sd.errors[0]
	if star < 0 or not st.is_yard(e, star):
		return "Ships are built at the homeworld or at colonies of 3.0 or more."
	if not st.can_afford(e, sd.cost):
		return "Not enough in stock: needs %s." % cost_text(sd.cost)
	return ""


static func queue_build(st: GameState, e: int, d: int, star: int) -> Dictionary:
	var why := _live(st, e)
	if why != "":
		return _no(why)
	why = build_blocker(st, e, d, star)
	if why != "":
		return _no(why)
	var sd := st.design(d)
	st.pay(e, sd.cost)
	st.bq_owner.append(e)
	st.bq_design.append(d)
	st.bq_star.append(star)
	st.bq_left.append(sd.build_cycles)
	return _ok("%s laid down at %s: ready in %d cycle%s." % [st.des_name[d], st.galaxy.star_name[star], sd.build_cycles, "" if sd.build_cycles == 1 else "s"])


## Cancel a queued ship. The full cost comes back if work has not started, half otherwise.
static func cancel_build(st: GameState, e: int, q: int) -> Dictionary:
	var why := _live(st, e)
	if why != "":
		return _no(why)
	if q < 0 or q >= st.bq_owner.size() or st.bq_owner[q] != e:
		return _no("No such order.")
	var sd := st.design(st.bq_design[q])
	var full := st.bq_left[q] >= sd.build_cycles
	for r in Rules.RES_COUNT:
		var back := sd.cost[r] if full else int(sd.cost[r] / 2.0)
		if back > 0:
			st.book(e, r, back, GameState.LEDGER_SPENT)
	st.bq_owner.remove_at(q)
	st.bq_design.remove_at(q)
	st.bq_star.remove_at(q)
	st.bq_left.remove_at(q)
	return _ok("Order cancelled; %s refunded." % ("cost" if full else "half the cost"))


static func cost_text(cost: PackedInt32Array) -> String:
	var parts: PackedStringArray = []
	for r in Rules.RES_COUNT:
		if cost[r] > 0:
			parts.append("%d %s" % [cost[r], Rules.RES_SHORT[r]])
	return ", ".join(parts) if not parts.is_empty() else "nothing"


# --- fleets ----------------------------------------------------------------------------------------

## Stars an empire's route planner avoids: uncharted stars and charted stars where Sentinels wait.
static func route_blocks(st: GameState, e: int) -> PackedByteArray:
	var S := st.galaxy.star_count
	var b := PackedByteArray()
	b.resize(S)
	for s in S:
		if st.known[st.idx(e, s)] == GameState.K_UNKNOWN:
			b[s] = 1
	for f in st.fl_owner.size():
		if st.fl_alive[f] == 1 and st.fl_owner[f] == Rules.NEUTRAL and st.known[st.idx(e, st.fl_star[f])] >= GameState.K_CHARTED:
			b[st.fl_star[f]] = 1
	return b


static func move_fleet(st: GameState, e: int, f: int, dest: int) -> Dictionary:
	var why := _live(st, e)
	if why == "":
		why = _own_fleet(st, e, f)
	if why != "":
		return _no(why)
	if dest < 0 or dest >= st.galaxy.star_count:
		return _no("No such star.")
	if st.known[st.idx(e, dest)] == GameState.K_UNKNOWN:
		return _no("That star is not on our charts.")
	var speed := st.fleet_speed(f)
	if speed <= 0.0:
		return _no("The fleet has no drive.")
	var start := st.fl_next[f] if st.fl_next[f] >= 0 else st.fl_star[f]
	if start == dest and st.fl_next[f] < 0:
		return _no("The fleet is already there.")
	var path := PackedInt32Array()
	if start != dest:
		path = st.galaxy.find_path(start, dest, route_blocks(st, e))
		if path.is_empty():
			return _no("No charted route to %s." % st.galaxy.star_name[dest])
	st.fl_path[f] = path
	st.fl_dest[f] = dest
	st.fl_task[f] = GameState.TASK_MOVE
	var dist := st.galaxy.path_length(start, path)
	if st.fl_next[f] >= 0:
		dist += st.galaxy.lane_length(st.fl_star[f], st.fl_next[f]) - st.fl_progress[f]
	var eta := int(ceil(dist / speed))
	var warn := " Sentinels guard it." if st.guarded(dest) else ""
	return _ok("Course set for %s: %d lane%s, %.1f ly, about %d cycle%s.%s" % [st.galaxy.star_name[dest], path.size(),
		"" if path.size() == 1 else "s", dist, eta, "" if eta == 1 else "s", warn])


static func survey(st: GameState, e: int, f: int) -> Dictionary:
	var why := _live(st, e)
	if why == "":
		why = _own_fleet(st, e, f)
	if why != "":
		return _no(why)
	if not st.fleet_docked(f):
		return _no("The fleet is between stars.")
	if st.fleet_ship_with(f, "survey") < 0:
		return _no("The fleet carries no survey lab.")
	var s := st.fl_star[f]
	if st.known[st.idx(e, s)] >= GameState.K_SURVEYED:
		return _no("%s is already surveyed." % st.galaxy.star_name[s])
	st.fl_task[f] = GameState.TASK_SURVEY
	st.fl_path[f] = PackedInt32Array()
	st.fl_dest[f] = -1
	return _ok("Survey of %s under way: results at the end of the cycle." % st.galaxy.star_name[s])


## Standing order: the fleet surveys the nearest unsurveyed star by itself, cycle after cycle.
static func set_explore(st: GameState, e: int, f: int, on: bool) -> Dictionary:
	var why := _live(st, e)
	if why == "":
		why = _own_fleet(st, e, f)
	if why != "":
		return _no(why)
	if st.fleet_ship_with(f, "survey") < 0:
		return _no("Only fleets with a survey lab can explore on their own.")
	st.fl_auto[f] = 1 if on else 0
	return _ok("Standing order: explore and survey until told otherwise." if on else "Standing order cleared.")


static func colonise(st: GameState, e: int, f: int, planet: int) -> Dictionary:
	var why := _live(st, e)
	if why == "":
		why = _own_fleet(st, e, f)
	if why != "":
		return _no(why)
	if planet < 0 or planet >= st.galaxy.planet_star.size():
		return _no("No such planet.")
	if not st.fleet_docked(f) or st.fl_star[f] != st.galaxy.planet_star[planet]:
		return _no("The fleet must be in orbit of the planet's star.")
	var h := st.fleet_ship_with(f, "colony")
	if h < 0:
		return _no("The fleet carries no colony pod.")
	why = st.colonise_blocker(e, planet)
	if why != "":
		return _no(why)
	st.kill_ship(h)
	st.add_colony(e, planet, 1.0)
	st.refresh()
	var name := st.galaxy.planet_name[planet]
	st.add_log(e, GameState.LOG_COLONY, "Colony founded on %s." % name, st.galaxy.planet_star[planet])
	return _ok("Colony founded on %s." % name)


static func build_outpost(st: GameState, e: int, f: int, kind: int, target: int) -> Dictionary:
	var why := _live(st, e)
	if why == "":
		why = _own_fleet(st, e, f)
	if why != "":
		return _no(why)
	var count := st.galaxy.planet_star.size() if kind == 0 else st.galaxy.belt_star.size()
	if kind < 0 or kind > 1 or target < 0 or target >= count:
		return _no("No such target.")
	var s := st.galaxy.planet_star[target] if kind == 0 else st.galaxy.belt_star[target]
	if not st.fleet_docked(f) or st.fl_star[f] != s:
		return _no("The fleet must be in orbit of the target's star.")
	var h := st.fleet_ship_with(f, "extract")
	if h < 0:
		return _no("The fleet carries no extractor rig.")
	why = st.outpost_blocker(e, kind, target)
	if why != "":
		return _no(why)
	st.kill_ship(h)
	st.add_outpost(e, kind, target)
	st.refresh()
	var label := st.galaxy.planet_name[target] if kind == 0 else "the %s belt" % st.galaxy.star_name[s]
	st.add_log(e, GameState.LOG_COLONY, "Extraction outpost set up on %s." % label, s)
	return _ok("Outpost set up on %s." % label)


static func merge_fleets(st: GameState, e: int, into: int, from: int) -> Dictionary:
	var why := _live(st, e)
	if why == "":
		why = _own_fleet(st, e, into)
	if why == "":
		why = _own_fleet(st, e, from)
	if why != "":
		return _no(why)
	if into == from:
		return _no("A fleet cannot join itself.")
	if not st.fleet_docked(into) or not st.fleet_docked(from) or st.fl_star[into] != st.fl_star[from]:
		return _no("Both fleets must be at the same star.")
	for h in st.ships_of(from):
		st.sh_fleet[h] = into
	st._ships_dirty = true
	st.fl_supply[into] = mini(st.fl_supply[into], st.fl_supply[from])
	st.kill_fleet(from)
	return _ok("%s joined %s." % [st.fl_name[from], st.fl_name[into]])


static func split_ship(st: GameState, e: int, f: int, h: int) -> Dictionary:
	var why := _live(st, e)
	if why == "":
		why = _own_fleet(st, e, f)
	if why != "":
		return _no(why)
	if h < 0 or h >= st.sh_fleet.size() or st.sh_alive[h] == 0 or st.sh_fleet[h] != f:
		return _no("That ship is not in the fleet.")
	if not st.fleet_docked(f):
		return _no("Fleets split only at a star.")
	if st.ships_of(f).size() < 2:
		return _no("A fleet of one ship cannot split.")
	var nf := st.add_fleet(e, st.fl_star[f], "FLEET %d" % (st.fleets_of(e).size() + 1))
	st.sh_fleet[h] = nf
	st._ships_dirty = true
	st.fl_supply[nf] = st.fl_supply[f]
	return _ok("%s detached as %s." % [st.ship_label(h), st.fl_name[nf]])


static func rename_fleet(st: GameState, e: int, f: int, text: String) -> Dictionary:
	var why := _live(st, e)
	if why == "":
		why = _own_fleet(st, e, f)
	if why != "":
		return _no(why)
	var n := clean_name(text)
	if n == "":
		return _no("A name needs letters or digits.")
	st.fl_name[f] = n
	return _ok("Fleet renamed %s." % n)


## Scrap a ship: a quarter of its ore comes back, and its upkeep stops.
static func scrap_ship(st: GameState, e: int, h: int) -> Dictionary:
	var why := _live(st, e)
	if why != "":
		return _no(why)
	if h < 0 or h >= st.sh_fleet.size() or st.sh_alive[h] == 0 or st.fl_owner[st.sh_fleet[h]] != e:
		return _no("No such ship.")
	var label := st.ship_label(h)
	var back := int(st.design(st.sh_design[h]).cost[Rules.R_ORE] / 4.0)
	st.kill_ship(h)
	if back > 0:
		st.book(e, Rules.R_ORE, back, GameState.LEDGER_SPENT)
	return _ok("%s scrapped; %d ore recovered." % [label, back])


# --- designs ---------------------------------------------------------------------------------------

static func save_design(st: GameState, e: int, text: String, hull: int, mods: PackedInt32Array) -> Dictionary:
	var why := _live(st, e)
	if why != "":
		return _no(why)
	var n := clean_name(text)
	if n == "":
		return _no("A design needs a name.")
	for d in st.designs_of(e, true):
		if st.des_name[d] == n:
			return _no("A design named %s already exists." % n)
	var sd := ShipDesign.compute(hull, mods, st.tech_row(e))
	if not sd.is_valid():
		return _no(sd.errors[0])
	var d := st.add_design(e, n, hull, mods)
	return {"ok": true, "msg": "Design %s saved: %s." % [n, sd.role()], "design": d}


static func retire_design(st: GameState, e: int, d: int) -> Dictionary:
	var why := _live(st, e)
	if why != "":
		return _no(why)
	if d < 0 or d >= st.des_owner.size() or st.des_owner[d] != e:
		return _no("No such design.")
	st.des_obsolete[d] = 1
	return _ok("%s retired from the build list." % st.des_name[d])


# --- diplomacy -------------------------------------------------------------------------------------

static func propose_treaty(st: GameState, e: int, other: int, bit: int) -> Dictionary:
	var why := _live(st, e)
	if why != "":
		return _no(why)
	if other < 0 or other >= st.empire_count or other == e:
		return _no("No such civilisation.")
	if not Rules.TREATY_BITS.has(bit):
		return _no("No such treaty.")
	why = Diplomacy.proposal_blocker(st, e, other, bit)
	if why != "":
		return _no(why)
	if st.personality(other) < 0:
		# A proposal to the player waits for an answer.
		Events.add_pending(st, Events.EV_PROPOSAL, other, -1, bit, e)
		return _ok("Proposal sent to the %s." % st.empire_short(other))
	var answer := Diplomacy.ai_accepts(st, other, e, bit)
	if bool(answer[0]):
		Diplomacy.sign(st, e, other, bit)
		return _ok(str(answer[1]))
	return _no(str(answer[1]))


static func cancel_treaty(st: GameState, e: int, other: int, bit: int) -> Dictionary:
	var why := _live(st, e)
	if why != "":
		return _no(why)
	if other < 0 or other >= st.empire_count or not st.has_treaty(e, other, bit):
		return _no("There is no such treaty to cancel.")
	Diplomacy.cancel(st, e, other, bit)
	return _ok("Treaty cancelled.")


static func declare_war(st: GameState, e: int, other: int) -> Dictionary:
	var why := _live(st, e)
	if why != "":
		return _no(why)
	if other < 0 or other >= st.empire_count or other == e:
		return _no("No such civilisation.")
	why = Diplomacy.war_blocker(st, e, other)
	if why != "":
		return _no(why)
	Diplomacy.declare_war(st, e, other)
	return _ok("War declared on the %s." % st.empire_short(other))


static func propose_peace(st: GameState, e: int, other: int) -> Dictionary:
	var why := _live(st, e)
	if why != "":
		return _no(why)
	if other < 0 or other >= st.empire_count or other == e:
		return _no("No such civilisation.")
	why = Diplomacy.peace_blocker(st, e, other)
	if why != "":
		return _no(why)
	if st.personality(other) < 0:
		Events.add_pending(st, Events.EV_PEACE, other, -1, 0, e)
		return _ok("Peace offer sent to the %s." % st.empire_short(other))
	var answer := Diplomacy.ai_accepts_peace(st, other, e)
	if bool(answer[0]):
		Diplomacy.make_peace(st, e, other)
		return _ok(str(answer[1]))
	return _no(str(answer[1]))


static func gift(st: GameState, e: int, other: int, amount: int) -> Dictionary:
	var why := _live(st, e)
	if why != "":
		return _no(why)
	if other < 0 or other >= st.empire_count or other == e or not st.met(e, other) or st.emp_alive[other] == 0:
		return _no("No contact with that civilisation.")
	if amount <= 0 or amount > st.stock(e, Rules.R_CREDITS):
		return _no("Not enough credits.")
	st.book(e, Rules.R_CREDITS, -amount, GameState.LEDGER_TRADED)
	st.book(other, Rules.R_CREDITS, amount, GameState.LEDGER_TRADED)
	Diplomacy.remember(st, other, e, Diplomacy.MEM_GIFT, float(amount) / 10.0)
	st.add_log(e, GameState.LOG_DIPLOMACY, "Gift of %d credits to the %s." % [amount, st.empire_short(other)])
	st.add_log(other, GameState.LOG_DIPLOMACY, "The %s sent a gift of %d credits." % [st.empire_short(e), amount])
	return _ok("%d credits sent to the %s." % [amount, st.empire_short(other)])


static func choose_event(st: GameState, e: int, event_id: int, option: int) -> Dictionary:
	var why := _live(st, e)
	if why != "":
		return _no(why)
	return Events.resolve(st, e, event_id, option)


# --- laboratory grants ----------------------------------------------------------------------------

static func set_funding(st: GameState, e: int, level: int) -> Dictionary:
	var why := _live(st, e)
	if why != "":
		return _no(why)
	if level < 0 or level > Rules.FUNDING_MAX:
		return _no("Grant levels run from 0 to %d." % Rules.FUNDING_MAX)
	st.emp_funding[e] = level
	return _ok("Laboratory grants: %d%% of colony taxes go to research." % int(level * Rules.FUNDING_SHARE * 100.0))


# --- the Long Baseline Array -----------------------------------------------------------------------

static func array_blocker(st: GameState, e: int) -> String:
	if (st.victory_mask & Rules.VIC_ARCHIVE) == 0:
		return "The archive race is switched off in this game."
	if not st.has_tech(e, Rules.T_BASELINE):
		return "Needs THE LONG BASELINE."
	if st.emp_array[e] >= 0:
		return "The Array is already under construction."
	var hc := st.home_colony(e)
	if hc < 0 or st.col_owner[hc] != e:
		return "The Array is built at the homeworld, which you no longer hold."
	var cost := PackedInt32Array(Rules.ARRAY_COST)
	if not st.can_afford(e, cost):
		return "Needs %s." % cost_text(cost)
	return ""


static func start_array(st: GameState, e: int) -> Dictionary:
	var why := _live(st, e)
	if why == "":
		why = array_blocker(st, e)
	if why != "":
		return _no(why)
	st.pay(e, PackedInt32Array(Rules.ARRAY_COST))
	st.emp_array[e] = 0
	st.add_log(e, GameState.LOG_RESEARCH, "Construction of the Long Baseline Array begins: %d cycles." % Rules.ARRAY_CYCLES)
	for c in st.empire_count:
		if c != e and st.met(c, e):
			st.add_log(c, GameState.LOG_WARNING, "The %s have begun a Long Baseline Array." % st.empire_short(e))
			# Everyone else now has a reason to stop them.
			Diplomacy.remember(st, c, e, Diplomacy.MEM_RACE, -25.0)
	return _ok("The Long Baseline Array is under construction: %d cycles." % Rules.ARRAY_CYCLES)
