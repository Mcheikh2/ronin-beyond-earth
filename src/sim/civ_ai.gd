class_name CivAI
extends RefCounted
## The alien civilisations. Each cycle an AI picks research, keeps its warship design current, builds,
## moves its fleets, talks to its neighbours and guards its treasury, all through the same Orders the
## player uses, so it never cheats on rules or information beyond its own charts. Its temperament (Rules.
## PERSONALITIES) weights every choice. The fleet "steps" below are also used by the player's standing
## orders and by the autopilot that tests and the capture tour use.

## Research field preference per personality: DRIVES, INDUSTRY, LIFE, DEFENCE, CONTACT.
const FIELD_PREF := [
	[0.6, 0.6, 0.8, 0.3, 1.0],
	[0.7, 1.0, 0.6, 0.4, 0.8],
	[0.8, 0.7, 0.4, 1.0, 0.3],
]

const ROLE_NONE := 0
const ROLE_SCOUT := 1
const ROLE_COLONY := 2
const ROLE_EXTRACT := 3
const ROLE_WAR := 4


static func plan(st: GameState, e: int) -> void:
	var p := st.personality(e)
	if p < 0:
		return
	_research(st, e, p)
	_designs(st, e, p)
	merge_war_fleets(st, e)
	for f in st.fleets_of(e):
		match fleet_role(st, f):
			ROLE_SCOUT:
				explore_step(st, e, f)
			ROLE_COLONY:
				colony_step(st, e, f)
			ROLE_EXTRACT:
				outpost_step(st, e, f)
			ROLE_WAR:
				war_step(st, e, f, Rules.PERSONALITIES[p])
	_builds(st, e, p)
	_diplomacy(st, e, p)
	_funding(st, e, p)
	_treasury(st, e)
	if st.has_tech(e, Rules.T_BASELINE) and Orders.array_blocker(st, e) == "":
		Orders.start_array(st, e)


static func fleet_role(st: GameState, f: int) -> int:
	if st.fleet_ship_with(f, "colony") >= 0:
		return ROLE_COLONY
	if st.fleet_ship_with(f, "extract") >= 0:
		return ROLE_EXTRACT
	if st.fleet_attack(f) > 0:
		return ROLE_WAR
	if st.fleet_ship_with(f, "survey") >= 0:
		return ROLE_SCOUT
	return ROLE_NONE


# --- research and designs --------------------------------------------------------------------------

static func _research(st: GameState, e: int, p: int) -> void:
	if st.emp_research[e] >= 0:
		return
	var best := -1
	var best_score := -1.0
	for t in Rules.TECHS.size():
		if not st.tech_available(e, t):
			continue
		var row: Dictionary = Rules.TECHS[t]
		var w: float = FIELD_PREF[p][int(row["field"])]
		var score := w * 100.0 / float(int(row["cost"]))
		if t == Rules.T_BASELINE:
			score *= 3.0 if p == Rules.PERS_ARCHIVIST else 1.5
		score += RoninRng.hash_unit(st.seed_value, e, t) * 0.01
		if score > best_score:
			best_score = score
			best = t
	if best >= 0:
		Orders.set_research(st, e, best)


## The best warship the empire can field now, as [hull, modules].
static func best_warship(st: GameState, e: int, aggression: float) -> Array:
	var hull := Rules.H_MONITOR if st.has_tech(e, Rules.T_MONITOR) else Rules.H_FRIGATE
	var slots: Array = Rules.HULLS[hull]["slots"]
	var iso_ok := st.stock(e, Rules.R_ISO) >= 12
	var drive := Rules.M_CHEM
	if st.has_tech(e, Rules.T_FOLD) and iso_ok:
		drive = Rules.M_FOLD
	elif st.has_tech(e, Rules.T_ION):
		drive = Rules.M_ION
	var weapon := Rules.M_DRIVER
	if st.has_tech(e, Rules.T_TORPEDO) and iso_ok:
		weapon = Rules.M_TORPEDO
	elif st.has_tech(e, Rules.T_LANCE):
		weapon = Rules.M_LANCE
	var reactor := Rules.M_TORUS if st.has_tech(e, Rules.T_FUSION) else Rules.M_PILE
	var ext := 0
	for k in slots:
		if int(k) == Rules.SLOT_EXT:
			ext += 1
	var armour := 1 if aggression >= 0.6 or ext <= 3 else 2
	var mods := PackedInt32Array()
	var placed_screen := false
	var placed_armour := 0
	var placed_reactor := false
	for k in slots:
		match int(k):
			Rules.SLOT_DRIVE:
				mods.append(drive)
			Rules.SLOT_EXT:
				if placed_armour < armour:
					mods.append(Rules.M_ARMOUR)
					placed_armour += 1
				elif st.has_tech(e, Rules.T_SCREEN) and not placed_screen:
					mods.append(Rules.M_SCREEN)
					placed_screen = true
				else:
					mods.append(weapon)
			Rules.SLOT_INT:
				mods.append(Rules.M_PILE if placed_reactor else reactor)
				placed_reactor = true
	# Trade weapons for armour until the reactors carry the load.
	var sd := ShipDesign.compute(hull, mods, st.tech_row(e))
	var guard := 0
	while sd.power < 0 and guard < 8:
		guard += 1
		var swapped := false
		for i in mods.size():
			if mods[i] == weapon or mods[i] == Rules.M_SCREEN:
				mods[i] = Rules.M_ARMOUR
				swapped = true
				break
		if not swapped:
			break
		sd = ShipDesign.compute(hull, mods, st.tech_row(e))
	return [hull, mods]


static func _designs(st: GameState, e: int, p: int) -> void:
	var aggression: float = Rules.PERSONALITIES[p]["aggression"]
	var plan_row := best_warship(st, e, aggression)
	var hull: int = plan_row[0]
	var mods: PackedInt32Array = plan_row[1]
	var sd := ShipDesign.compute(hull, mods, st.tech_row(e))
	if not sd.is_valid():
		return
	var current := latest_design(st, e, ROLE_WAR)
	if current >= 0 and st.des_hull[current] == hull and st.design_mods(current) == mods:
		return
	if current >= 0 and st.design(current).strength() >= sd.strength():
		return
	var base: String = GameState.DESIGN_NAMES[st.emp_species[e]][3]
	var mark := 2
	while true:
		var candidate := "%s MK %d" % [base, mark]
		var taken := false
		for d in st.designs_of(e, true):
			if st.des_name[d] == candidate:
				taken = true
		if not taken:
			var res := Orders.save_design(st, e, candidate, hull, mods)
			if bool(res["ok"]) and current >= 0:
				Orders.retire_design(st, e, current)
			return
		mark += 1


## The newest buildable design of a role, or -1.
static func latest_design(st: GameState, e: int, role: int) -> int:
	var best := -1
	for d in st.designs_of(e):
		var sd := st.design(d)
		if not sd.is_valid():
			continue
		var r := ROLE_NONE
		if sd.can_colonise:
			r = ROLE_COLONY
		elif sd.can_extract:
			r = ROLE_EXTRACT
		elif sd.attack > 0:
			r = ROLE_WAR
		elif sd.can_survey:
			r = ROLE_SCOUT
		if r == role:
			best = d
	return best


# --- fleet steps ----------------------------------------------------------------------------------

## A scout's cycle: survey where it stands, or head for the nearest unsurveyed star no other scout of the
## same empire is already heading for.
static func explore_step(st: GameState, e: int, f: int) -> void:
	if not st.fleet_docked(f) or st.fl_task[f] == GameState.TASK_SURVEY:
		return
	var s := st.fl_star[f]
	if st.known[st.idx(e, s)] < GameState.K_SURVEYED and not st.guarded(s):
		Orders.survey(st, e, f)
		return
	var path: PackedInt32Array = st.fl_path[f]
	if not path.is_empty():
		return
	var blocks := Orders.route_blocks(st, e)
	# Low on supply outside supplied space: go back to the nearest supplied star first.
	if st.supplied[st.idx(e, s)] == 0 and st.fl_supply[f] <= 2:
		var back := _nearest_where(st, s, blocks, func(c: int) -> bool: return st.supplied[st.idx(e, c)] == 1)
		if back >= 0:
			Orders.move_fleet(st, e, f, back)
			return
	var reserved := {}
	for g in st.fleets_of(e):
		if g != f and st.fl_dest[g] >= 0 and st.fleet_ship_with(g, "survey") >= 0:
			reserved[st.fl_dest[g]] = true
	# Breadth-first over charted stars, nearest first.
	var dist := PackedInt32Array()
	dist.resize(st.galaxy.star_count)
	dist.fill(-1)
	dist[s] = 0
	var queue := PackedInt32Array([s])
	var head := 0
	var target := -1
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c != s and st.known[st.idx(e, c)] < GameState.K_SURVEYED and not reserved.has(c):
			target = c
			break
		if dist[c] >= 14:
			continue
		for n in st.galaxy.neighbours(c):
			if dist[n] < 0 and blocks[n] == 0:
				dist[n] = dist[c] + 1
				queue.append(n)
	if target >= 0:
		Orders.move_fleet(st, e, f, target)


## Nearest star from [param s] (by lanes, through unblocked stars) for which [param pred] holds; -1 if none.
static func _nearest_where(st: GameState, s: int, blocks: PackedByteArray, pred: Callable) -> int:
	var seen := PackedByteArray()
	seen.resize(st.galaxy.star_count)
	seen[s] = 1
	var queue := PackedInt32Array([s])
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c != s and bool(pred.call(c)):
			return c
		for n in st.galaxy.neighbours(c):
			if seen[n] == 0 and blocks[n] == 0:
				seen[n] = 1
				queue.append(n)
	return -1


static func _reserved_by(st: GameState, e: int, f: int, role: int) -> Dictionary:
	var out := {}
	for g in st.fleets_of(e):
		if g != f and st.fl_dest[g] >= 0 and fleet_role(st, g) == role:
			out[st.fl_dest[g]] = true
	return out


## Best planet to settle for [param e], scored by size of the future colony and its resources, less
## distance. Returns [planet, score] or [-1, 0].
static func best_colony_target(st: GameState, e: int, from: int, reserved: Dictionary) -> Array:
	var dist := st.galaxy.hops_from(PackedInt32Array([from]), 14)
	var best := -1
	var best_score := -INF
	for s in st.galaxy.star_count:
		if dist[s] < 0 or reserved.has(s) or st.known[st.idx(e, s)] < GameState.K_SURVEYED:
			continue
		for p in st.galaxy.planets_of(s):
			if st.colonise_blocker(e, p) != "":
				continue
			var score := st.max_pop(e, p) * 3.0 + float(st.galaxy.planet_ore[p] + st.galaxy.planet_vol[p]) + 2.0 * float(st.galaxy.planet_iso[p]) - 0.6 * float(dist[s])
			if score > best_score:
				best_score = score
				best = p
	return [best, best_score]


static func colony_step(st: GameState, e: int, f: int) -> void:
	if not st.fleet_docked(f):
		return
	var s := st.fl_star[f]
	# Settle here if this is the best planet in reach and the fleet stands at it.
	var here := -1
	var here_score := -INF
	for p in st.galaxy.planets_of(s):
		if st.colonise_blocker(e, p) == "":
			var sc := st.max_pop(e, p)
			if sc > here_score:
				here_score = sc
				here = p
	var path: PackedInt32Array = st.fl_path[f]
	if here >= 0 and (st.fl_dest[f] == s or st.fl_dest[f] < 0 or path.is_empty()):
		Orders.colonise(st, e, f, here)
		return
	if not path.is_empty() and st.fl_dest[f] >= 0:
		var dp := -1
		for p in st.galaxy.planets_of(st.fl_dest[f]):
			if st.colonise_blocker(e, p) == "":
				dp = p
		if dp >= 0:
			return
	var pick := best_colony_target(st, e, s, _reserved_by(st, e, f, ROLE_COLONY))
	var planet: int = pick[0]
	if planet >= 0:
		Orders.move_fleet(st, e, f, st.galaxy.planet_star[planet])


## Best extraction target: [kind (0 planet, 1 belt), index, score] or [-1, -1, 0].
static func best_outpost_target(st: GameState, e: int, from: int, reserved: Dictionary) -> Array:
	var dist := st.galaxy.hops_from(PackedInt32Array([from]), 10)
	var best := [-1, -1, -INF]
	# An empire short of volatiles looks for wells first.
	var vol_w := 6.0 if volatiles_low(st, e) else 2.0
	for s in st.galaxy.star_count:
		if dist[s] < 0 or reserved.has(s) or st.known[st.idx(e, s)] < GameState.K_SURVEYED:
			continue
		var bonus := 3.0 if st.supplied[st.idx(e, s)] == 1 else 0.0
		for p in st.galaxy.planets_of(s):
			if st.outpost_blocker(e, 0, p) != "" or st.habitability(e, p) >= 0.35:
				continue
			var iso_w := 3.0 if st.has_tech(e, Rules.T_ISOTOPES) else 0.5
			var v := 2.0 * float(st.galaxy.planet_ore[p]) + vol_w * float(st.galaxy.planet_vol[p]) + iso_w * float(st.galaxy.planet_iso[p]) + bonus - 0.5 * float(dist[s])
			if v > float(best[2]):
				best = [0, p, v]
		for b in st.galaxy.belts_of(s):
			if st.outpost_blocker(e, 1, b) != "":
				continue
			var v2 := 2.5 * float(st.galaxy.belt_ore[b]) + bonus - 0.5 * float(dist[s])
			if v2 > float(best[2]):
				best = [1, b, v2]
	return best


## Volatiles ran short last cycle or the stock covers fewer than ten cycles of life support.
static func volatiles_low(st: GameState, e: int) -> bool:
	if st.emp_shortage[e] == 1:
		return true
	return float(st.stock(e, Rules.R_VOL)) < 10.0 * Economy.LIFE_SUPPORT * st.total_pop(e)


static func outpost_step(st: GameState, e: int, f: int) -> void:
	if not st.fleet_docked(f):
		return
	var s := st.fl_star[f]
	var pick := best_outpost_target(st, e, s, _reserved_by(st, e, f, ROLE_EXTRACT))
	var kind: int = pick[0]
	var target: int = pick[1]
	if kind < 0:
		return
	var ts := st.galaxy.planet_star[target] if kind == 0 else st.galaxy.belt_star[target]
	if ts == s:
		Orders.build_outpost(st, e, f, kind, target)
		return
	var path: PackedInt32Array = st.fl_path[f]
	if path.is_empty() or st.fl_dest[f] != ts:
		Orders.move_fleet(st, e, f, ts)


## Defence an attacker must beat at a star: hostile armed fleets plus colony batteries.
static func defence_at(st: GameState, e: int, s: int) -> float:
	var d := 0.0
	for g in st.fleets_at(s):
		if st.is_hostile(e, st.fl_owner[g]) and st.fleet_attack(g) > 0:
			d += st.fleet_strength(g)
	for c in st.col_owner.size():
		if st.colony_star(c) == s and st.is_hostile(e, st.col_owner[c]):
			d += float(Combat.colony_attack(st, c)) + float(Combat.colony_hp(st, c)) * 0.25
	return d


static func nearest_yard(st: GameState, e: int, from: int) -> int:
	var yards := st.yards_of(e)
	if yards.is_empty():
		return -1
	var dist := st.galaxy.hops_from(PackedInt32Array([from]))
	var best := yards[0]
	for y in yards:
		if dist[y] >= 0 and (dist[best] < 0 or dist[y] < dist[best]):
			best = y
	return best


static func war_step(st: GameState, e: int, f: int, pers: Dictionary) -> void:
	if not st.fleet_docked(f):
		return
	var path: PackedInt32Array = st.fl_path[f]
	if not path.is_empty():
		return
	var s := st.fl_star[f]
	var strength := st.fleet_strength(f)
	var dist := st.galaxy.hops_from(PackedInt32Array([s]), 16)
	# At war: strike the nearest enemy colony the fleet can beat.
	var target := -1
	var target_d := 1 << 30
	for c in st.col_owner.size():
		var o := st.col_owner[c]
		if o == e or st.dstate(e, o) != Rules.D_WAR:
			continue
		var cs := st.colony_star(c)
		if dist[cs] < 0 or st.known[st.idx(e, cs)] == GameState.K_UNKNOWN:
			continue
		if dist[cs] < target_d and strength >= 1.3 * defence_at(st, e, cs):
			target_d = dist[cs]
			target = cs
	if target >= 0 and target != s:
		Orders.move_fleet(st, e, f, target)
		return
	if target == s:
		return
	# Otherwise clear Sentinels that sit on good land, when strong enough and so inclined.
	var expansion: float = pers.get("expansion", 0.6)
	if expansion >= 0.5:
		var best := -1
		var best_d := 1 << 30
		for g in st.fl_owner.size():
			if st.fl_alive[g] == 0 or st.fl_owner[g] != Rules.NEUTRAL:
				continue
			var gs := st.fl_star[g]
			if dist[gs] < 0 or dist[gs] > 8 or st.known[st.idx(e, gs)] == GameState.K_UNKNOWN:
				continue
			if strength >= 1.5 * defence_at(st, e, gs) and dist[gs] < best_d:
				best_d = dist[gs]
				best = gs
		if best >= 0 and bool(Orders.move_fleet(st, e, f, best)["ok"]):
			return
	# Nothing to do: hold at the nearest shipyard.
	var yard := nearest_yard(st, e, s)
	if yard >= 0 and yard != s:
		Orders.move_fleet(st, e, f, yard)


static func merge_war_fleets(st: GameState, e: int) -> void:
	var first_at := {}
	for f in st.fleets_of(e):
		if not st.fleet_docked(f) or fleet_role(st, f) != ROLE_WAR:
			continue
		var path: PackedInt32Array = st.fl_path[f]
		if not path.is_empty():
			continue
		var s := st.fl_star[f]
		if first_at.has(s):
			Orders.merge_fleets(st, e, int(first_at[s]), f)
		else:
			first_at[s] = f


# --- building ------------------------------------------------------------------------------------

static func _count_roles(st: GameState, e: int) -> PackedInt32Array:
	var counts := PackedInt32Array([0, 0, 0, 0, 0])
	for f in st.fleets_of(e):
		for h in st.ships_of(f):
			var sd := st.design(st.sh_design[h])
			if sd.can_colonise:
				counts[ROLE_COLONY] += 1
			elif sd.can_extract:
				counts[ROLE_EXTRACT] += 1
			elif sd.attack > 0:
				counts[ROLE_WAR] += 1
			elif sd.can_survey:
				counts[ROLE_SCOUT] += 1
	for q in st.bq_owner.size():
		if st.bq_owner[q] != e:
			continue
		var sd2 := st.design(st.bq_design[q])
		if sd2.can_colonise:
			counts[ROLE_COLONY] += 1
		elif sd2.can_extract:
			counts[ROLE_EXTRACT] += 1
		elif sd2.attack > 0:
			counts[ROLE_WAR] += 1
		elif sd2.can_survey:
			counts[ROLE_SCOUT] += 1
	return counts


static func wars(st: GameState, e: int) -> int:
	var n := 0
	for c in st.empire_count:
		if c != e and st.emp_alive[c] == 1 and st.dstate(e, c) == Rules.D_WAR:
			n += 1
	return n


static func frontier_left(st: GameState, e: int) -> bool:
	for s in st.galaxy.star_count:
		if st.known[st.idx(e, s)] == GameState.K_CHARTED or st.known[st.idx(e, s)] == GameState.K_VISITED:
			return true
	return false


## Choose what to build next by a simple ladder: scouts, settlers, extractors, then warships. Returns the
## design or -1. [param want_war] is the number of warships wanted.
static func next_build(st: GameState, e: int, want_war: int, max_colony_ships: int) -> int:
	var counts := _count_roles(st, e)
	var yards := st.yards_of(e)
	if yards.is_empty():
		return -1
	var home := yards[0]
	if counts[ROLE_SCOUT] < (2 if st.turn < 60 else 1) and frontier_left(st, e):
		return latest_design(st, e, ROLE_SCOUT)
	if counts[ROLE_COLONY] < max_colony_ships:
		var pick := best_colony_target(st, e, home, {})
		if int(pick[0]) >= 0:
			return latest_design(st, e, ROLE_COLONY)
	var max_extract := 2 if volatiles_low(st, e) else 1
	if counts[ROLE_EXTRACT] < max_extract and st.outposts_of(e).size() < st.colonies_of(e).size() * 2 + 1:
		var pick2 := best_outpost_target(st, e, home, {})
		if int(pick2[0]) >= 0:
			return latest_design(st, e, ROLE_EXTRACT)
	if counts[ROLE_WAR] < want_war:
		return latest_design(st, e, ROLE_WAR)
	return -1


static func _builds(st: GameState, e: int, p: int) -> void:
	var queued := 0
	for q in st.bq_owner.size():
		if st.bq_owner[q] == e:
			queued += 1
	var credits := st.stock(e, Rules.R_CREDITS)
	if queued >= mini(4, 2 + int(credits / 400.0)) or credits < 0:
		return
	var pers: Dictionary = Rules.PERSONALITIES[p]
	var aggression: float = pers["aggression"]
	var expansion: float = pers["expansion"]
	# Rich treasuries turn into fleets: idle credits are the AI's most common way to fall behind.
	var want := 2 + int(float(st.turn) * aggression / 18.0) + 3 * wars(st, e) + mini(8, int(credits / 250.0))
	var d := next_build(st, e, want, 2 if expansion >= 0.9 else 1)
	if d < 0:
		return
	var yards := st.yards_of(e)
	var sd := st.design(d)
	if st.stock(e, Rules.R_CREDITS) - sd.cost[Rules.R_CREDITS] < 25:
		return
	Orders.queue_build(st, e, d, yards[0])


# --- diplomacy -----------------------------------------------------------------------------------

static func _diplomacy(st: GameState, e: int, p: int) -> void:
	var pers: Dictionary = Rules.PERSONALITIES[p]
	var acted := false
	for x in st.empire_count:
		if acted:
			break
		if x == e or st.emp_alive[x] == 0 or not st.met(e, x):
			continue
		var op := Diplomacy.opinion(st, e, x)
		var r := st.rng("ai-diplomacy", e * 16 + x)
		if st.dstate(e, x) == Rules.D_WAR:
			var cycles := st.turn - st.dip_since[e * st.empire_count + x]
			var losing := st.military(e) < st.military(x) * 0.9
			if Diplomacy.peace_blocker(st, e, x) == "" and cycles % 5 == 0 and ((cycles >= 8 and losing) or cycles >= 25 or op > -30):
				Orders.propose_peace(st, e, x)
				acted = true
			continue
		var war_op: int = pers["war_opinion"]
		var war_ratio: float = pers["war_ratio"]
		if st.turn >= 25 and op <= war_op and wars(st, e) == 0 and not st.has_treaty(e, x, Rules.TR_ALLIANCE) \
				and Diplomacy.war_blocker(st, e, x) == "" and st.military(e) >= war_ratio * maxf(1.0, st.military(x)) and r.chance(0.25):
			Orders.declare_war(st, e, x)
			acted = true
			continue
		if x == 0 and _has_open_proposal(st, e):
			continue
		for k in 4:
			var bit: int = Rules.TREATY_BITS[k]
			if st.has_treaty(e, x, bit) or Diplomacy.proposal_blocker(st, e, x, bit) != "":
				continue
			var need: int = pers["accept"][k]
			if op >= need - 5 and r.chance(0.2):
				Orders.propose_treaty(st, e, x, bit)
				acted = true
			break


static func _has_open_proposal(st: GameState, e: int) -> bool:
	for ev in st.pending:
		if int(ev["other"]) == e and (int(ev["kind"]) == Events.EV_PROPOSAL or int(ev["kind"]) == Events.EV_PEACE):
			return true
	return false


## Laboratory grants by temperament, raised when the treasury overflows and cut when it runs dry.
static func _funding(st: GameState, e: int, p: int) -> void:
	var credits := st.stock(e, Rules.R_CREDITS)
	var level := [2, 1, 0][p] as int
	if credits > 600:
		level += 1
	if credits > 1500:
		level += 1
	if credits < 60:
		level = 0
	level = clampi(level, 0, Rules.FUNDING_MAX)
	if st.emp_funding[e] != level:
		Orders.set_funding(st, e, level)


## Keep out of debt: scrap the weakest warships while the treasury is falling below zero.
static func _treasury(st: GameState, e: int) -> void:
	var inc := Economy.income(st, e)
	var prod: PackedFloat64Array = inc["prod"]
	var cons: PackedFloat64Array = inc["cons"]
	var net := prod[Rules.R_CREDITS] - cons[Rules.R_CREDITS]
	var guard := 0
	while st.stock(e, Rules.R_CREDITS) + int(net) < 0 and guard < 3:
		guard += 1
		var weakest := -1
		var weakest_s := INF
		for f in st.fleets_of(e):
			for h in st.ships_of(f):
				var sd := st.design(st.sh_design[h])
				if sd.attack > 0 and sd.strength() < weakest_s:
					weakest_s = sd.strength()
					weakest = h
		if weakest < 0:
			return
		net += float(st.design(st.sh_design[weakest]).upkeep)
		Orders.scrap_ship(st, e, weakest)
