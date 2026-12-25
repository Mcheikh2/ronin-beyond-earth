class_name Events
extends RefCounted
## Dynamic events: derelicts, migrants, Hollow Fever, flares, windfalls, signals, market shocks and Sentinel
## awakenings, plus survey anomalies and the proposals that AI civilisations send the player. Events roll
## at a steady rate all game long. The player answers choice events on a card; AI civilisations choose by
## temperament. Every roll comes from GameState.rng, so a reloaded game sees the same events.

const EV_DERELICT := 0
const EV_MIGRANTS := 1
const EV_PLAGUE := 2
const EV_FLARE := 3
const EV_WINDFALL := 4
const EV_SIGNAL := 5
const EV_PROPOSAL := 6
const EV_PEACE := 7
const EV_SHOCK := 8
const EV_AWAKEN := 9
const EVENT_TITLES := ["DERELICT HULL", "MIGRANT FLOTILLA", "HOLLOW FEVER", "STELLAR FLARE", "RICH SEAM",
	"UNEXPLAINED SIGNAL", "TREATY PROPOSAL", "PEACE OFFER", "MARKET SHOCK", "SENTINEL AWAKENING"]

const CHANCE_PER_CYCLE := 0.09
const GALAXY_CHANCE := 0.05


static func add_pending(st: GameState, kind: int, e: int, star: int, arg: int, other: int) -> int:
	var id := st.next_event_id
	st.next_event_id += 1
	st.pending.append({"id": id, "kind": kind, "e": e, "star": star, "arg": arg, "other": other, "turn": st.turn})
	return id


static func pending_for(st: GameState, e: int) -> Array:
	var out: Array = []
	for ev in st.pending:
		if int(ev["e"]) == e:
			out.append(ev)
	return out


## Title, text and option labels of a pending event, for the event card.
static func describe(st: GameState, ev: Dictionary) -> Dictionary:
	var kind: int = ev["kind"]
	var s: int = ev["star"]
	var star_name := st.galaxy.star_name[s] if s >= 0 and s < st.galaxy.star_count else ""
	var other: int = ev["other"]
	match kind:
		EV_DERELICT:
			return {"title": EVENT_TITLES[kind], "text": "Our ships at %s found a Quiet Builder hull drifting dark. Its reactor is cold; its hold is not empty." % star_name,
				"options": ["Salvage the hull (ore; it may wake its guard)", "Study its logs (research)"]}
		EV_MIGRANTS:
			return {"title": EVENT_TITLES[kind], "text": "A flotilla of long-haul migrants asks for a berth. They are skilled, and many.",
				"options": ["Settle them (+1.5 population, 30 credits)", "Escort them onward (others hear of it)"]}
		EV_PROPOSAL:
			var k := Rules.TREATY_BITS.find(int(ev["arg"]))
			return {"title": EVENT_TITLES[kind], "text": "The %s propose a %s treaty." % [st.empire_name(other), str(Rules.TREATY_LABELS[k]).to_lower()],
				"options": ["Accept", "Decline"]}
		EV_PEACE:
			return {"title": EVENT_TITLES[kind], "text": "The %s offer peace and a truce of %d cycles." % [st.empire_name(other), Diplomacy.TRUCE_CYCLES],
				"options": ["Accept peace", "Fight on"]}
	return {"title": EVENT_TITLES[kind] if kind >= 0 and kind < EVENT_TITLES.size() else "EVENT", "text": "", "options": ["Acknowledge"]}


## Answer a pending event.
static func resolve(st: GameState, e: int, event_id: int, option: int) -> Dictionary:
	var at := -1
	for i in st.pending.size():
		if int(st.pending[i]["id"]) == event_id:
			at = i
			break
	if at < 0:
		return {"ok": false, "msg": "No such event."}
	var ev: Dictionary = st.pending[at]
	if int(ev["e"]) != e:
		return {"ok": false, "msg": "That event is not yours."}
	var opts: Array = describe(st, ev)["options"]
	if option < 0 or option >= opts.size():
		return {"ok": false, "msg": "No such option."}
	st.pending.remove_at(at)
	var msg := _apply_choice(st, ev, option)
	return {"ok": true, "msg": msg}


## Pending events the player left open get their first option... except proposals and peace offers,
## which a silent player declines.
static func default_pending(st: GameState) -> void:
	var open := st.pending.duplicate()
	for ev in open:
		var kind: int = ev["kind"]
		var option := 1 if kind == EV_PROPOSAL or kind == EV_PEACE else 0
		resolve(st, int(ev["e"]), int(ev["id"]), option)


static func _apply_choice(st: GameState, ev: Dictionary, option: int) -> String:
	var e: int = ev["e"]
	var kind: int = ev["kind"]
	var s: int = ev["star"]
	var r := st.rng("event-outcome", int(ev["id"]))
	match kind:
		EV_DERELICT:
			if option == 0:
				var ore := r.range_int(40, 80)
				st.book(e, Rules.R_ORE, ore, GameState.LEDGER_EVENTS)
				if r.chance(0.25) and st.star_owner[s] < 0:
					var warden := _neutral_design(st, "WARDEN")
					var f := st.add_fleet(Rules.NEUTRAL, s, "SENTINELS")
					st.add_ship(f, warden)
					st.add_log(e, GameState.LOG_WARNING, "Salvage at %s woke a Sentinel: %d ore recovered." % [st.galaxy.star_name[s], ore], s)
					return "Salvage: %d ore. A Sentinel woke and now guards %s." % [ore, st.galaxy.star_name[s]]
				st.add_log(e, GameState.LOG_EVENT, "Salvage at %s: %d ore recovered." % [st.galaxy.star_name[s], ore], s)
				return "Salvage: %d ore recovered." % ore
			var pts := r.range_int(25, 50)
			st.emp_research_bank[e] += pts
			st.add_log(e, GameState.LOG_EVENT, "The derelict's logs gave %d research." % pts, s)
			return "Study: %d research points." % pts
		EV_MIGRANTS:
			if option == 0:
				var best := _largest_colony(st, e)
				if best >= 0:
					var paid := mini(30, maxi(0, st.stock(e, Rules.R_CREDITS)))
					if paid > 0:
						st.book(e, Rules.R_CREDITS, -paid, GameState.LEDGER_EVENTS)
					var add := 1.5 if paid >= 30 else 1.0
					st.col_pop[best] += add
					st.add_log(e, GameState.LOG_EVENT, "Migrants settled on %s (+%.1f)." % [st.galaxy.planet_name[st.col_planet[best]], add], st.colony_star(best))
					return "Migrants settled: +%.1f population." % add
				return "No colony could take them."
			for c in st.empire_count:
				if c != e and st.met(c, e) and st.personality(c) >= 0:
					Diplomacy.remember(st, c, e, Diplomacy.MEM_EVENT, 8.0)
			st.add_log(e, GameState.LOG_EVENT, "We escorted the migrants onward; our neighbours took note.")
			return "Escorted: every civilisation we know thinks a little better of us."
		EV_PROPOSAL:
			var other: int = ev["other"]
			var bit: int = ev["arg"]
			if option == 0:
				if Diplomacy.proposal_blocker(st, other, e, bit) == "" and st.emp_alive[other] == 1:
					Diplomacy.sign(st, other, e, bit)
					return "Treaty signed."
				return "The proposal no longer stands."
			Diplomacy.remember(st, other, e, Diplomacy.MEM_CANCELLED, -3.0)
			st.add_log(e, GameState.LOG_DIPLOMACY, "We declined the %s proposal." % st.empire_short(other))
			return "Declined."
		EV_PEACE:
			var other2: int = ev["other"]
			if option == 0 and st.dstate(e, other2) == Rules.D_WAR:
				Diplomacy.make_peace(st, e, other2)
				return "Peace signed."
			return "The war goes on."
	return "Noted."


static func _neutral_design(st: GameState, design_name: String) -> int:
	for d in st.des_owner.size():
		if st.des_owner[d] == Rules.NEUTRAL and st.des_name[d] == design_name:
			return d
	return 0


static func _largest_colony(st: GameState, e: int) -> int:
	var best := -1
	for c in st.colonies_of(e):
		if best < 0 or st.col_pop[c] > st.col_pop[best]:
			best = c
	return best


## Roll this cycle's events for every civilisation and for the galaxy.
static func roll(st: GameState) -> void:
	for e in st.empire_count:
		if st.emp_alive[e] == 0:
			continue
		var r := st.rng("events", e)
		if not r.chance(CHANCE_PER_CYCLE):
			continue
		var options: Array = []   # [kind, weight, star or colony]
		var cols := st.colonies_of(e)
		for f in st.fleets_of(e):
			var s := st.fl_star[f]
			if st.fleet_docked(f) and st.star_owner[s] < 0 and not st.guarded(s):
				options.append([EV_DERELICT, 3.0, s])
				break
		if not cols.is_empty():
			options.append([EV_MIGRANTS, 2.0, -1])
			var big := PackedInt32Array()
			for c in cols:
				if st.col_pop[c] >= 2.0 and st.col_plague[c] == 0:
					big.append(c)
			if not big.is_empty():
				options.append([EV_PLAGUE, 1.5, big[r.next_int(big.size())]])
			options.append([EV_FLARE, 1.5, cols[r.next_int(cols.size())]])
		if not st.outposts_of(e).is_empty():
			options.append([EV_WINDFALL, 2.0, -1])
		options.append([EV_SIGNAL, 1.5, -1])
		var total := 0.0
		for o in options:
			total += float(o[1])
		var u := r.next_float() * total
		var pick: Array = options[options.size() - 1]
		for o in options:
			u -= float(o[1])
			if u < 0.0:
				pick = o
				break
		_fire(st, e, int(pick[0]), int(pick[2]), r)
	_galaxy_events(st)
	_spread_plague(st)


static func _fire(st: GameState, e: int, kind: int, arg: int, r: RoninRng) -> void:
	var is_ai := st.personality(e) >= 0
	match kind:
		EV_DERELICT, EV_MIGRANTS:
			var star := arg
			var id := add_pending(st, kind, e, star, 0, -1)
			if is_ai:
				var p := st.personality(e)
				var option := 0
				if kind == EV_DERELICT:
					option = 1 if p == Rules.PERS_ARCHIVIST else 0
				else:
					option = 1 if p == Rules.PERS_HEGEMON else 0
				resolve(st, e, id, option)
			else:
				st.add_log(e, GameState.LOG_EVENT, "%s: a decision is waiting." % EVENT_TITLES[kind], star)
		EV_PLAGUE:
			var c := arg
			st.col_plague[c] = 4
			st.add_log(e, GameState.LOG_WARNING, "Hollow Fever on %s: the colony will shrink for 4 cycles." % st.galaxy.planet_name[st.col_planet[c]], st.colony_star(c))
		EV_FLARE:
			var c2 := arg
			st.col_flare[c2] = 3
			st.add_log(e, GameState.LOG_EVENT, "A flare at %s halves the colony's output for 3 cycles." % st.galaxy.star_name[st.colony_star(c2)], st.colony_star(c2))
		EV_WINDFALL:
			var ore := r.range_int(25, 45)
			st.book(e, Rules.R_ORE, ore, GameState.LEDGER_EVENTS)
			st.add_log(e, GameState.LOG_EVENT, "Prospectors struck a rich seam: +%d ore." % ore)
		EV_SIGNAL:
			var cols := st.colonies_of(e)
			if cols.is_empty():
				return
			var src := PackedInt32Array([st.colony_star(cols[0])])
			var dist := st.galaxy.hops_from(src, 6)
			var cands := PackedInt32Array()
			for s in st.galaxy.star_count:
				if dist[s] >= 2 and st.known[st.idx(e, s)] < GameState.K_SURVEYED and st.anomaly[s] == 0 and not st.guarded(s):
					cands.append(s)
			if cands.is_empty():
				return
			var s2 := cands[r.next_int(cands.size())]
			st.anomaly[s2] = 1 + r.next_int(3)
			if st.known[st.idx(e, s2)] == GameState.K_UNKNOWN:
				st.known[st.idx(e, s2)] = GameState.K_CHARTED
			st.add_log(e, GameState.LOG_EXPLORE, "An unexplained signal from %s: worth a survey." % st.galaxy.star_name[s2], s2)


static func _galaxy_events(st: GameState) -> void:
	var r := st.rng("galaxy-events")
	if st.shock_good >= 0 and st.turn >= st.shock_until:
		st.shock_good = -1
		st.shock_mult = 1.0
	if not r.chance(GALAXY_CHANCE):
		return
	if st.turn >= 40 and r.chance(0.4):
		# A Sentinel wakes next to a random colony that has no guard of its own.
		var cols := PackedInt32Array()
		for c in st.col_owner.size():
			cols.append(c)
		if cols.is_empty():
			return
		var c := cols[r.next_int(cols.size())]
		var home := st.colony_star(c)
		var spots := PackedInt32Array()
		for n in st.galaxy.neighbours(home):
			if st.star_owner[n] < 0 and not st.guarded(n):
				spots.append(n)
		if spots.is_empty():
			return
		var s := spots[r.next_int(spots.size())]
		var f := st.add_fleet(Rules.NEUTRAL, s, "SENTINELS")
		for i in 2:
			st.add_ship(f, _neutral_design(st, "WARDEN"))
		for e in st.empire_count:
			if st.emp_alive[e] == 1 and st.visible[st.idx(e, s)] == 1:
				st.add_log(e, GameState.LOG_WARNING, "Sentinels woke at %s." % st.galaxy.star_name[s], s)
		return
	var good := 1 + r.next_int(3)
	var mult := 1.8 if r.chance(0.5) else 0.55
	st.shock_good = good
	st.shock_mult = mult
	st.shock_until = st.turn + 6
	for e in st.empire_count:
		if st.emp_alive[e] == 1:
			st.add_log(e, GameState.LOG_ECONOMY, "Market shock: %s prices %s for 6 cycles." % [str(Rules.RES_NAMES[good]).to_lower(), "soar" if mult > 1.0 else "collapse"])


## Hollow Fever travels along trade routes.
static func _spread_plague(st: GameState) -> void:
	for c in st.col_owner.size():
		if st.col_plague[c] <= 0:
			continue
		var e := st.col_owner[c]
		for f in st.empire_count:
			if f == e or st.emp_alive[f] == 0 or not st.has_treaty(e, f, Rules.TR_TRADE):
				continue
			var chance := 0.12 / (3.0 if st.has_tech(f, Rules.T_QUARANTINE) else 1.0)
			if not st.rng("plague-spread", c * 16 + f).chance(chance):
				continue
			var target := -1
			for k in st.colonies_of(f):
				if st.col_plague[k] == 0 and st.col_pop[k] >= 1.5 and (target < 0 or st.col_pop[k] > st.col_pop[target]):
					target = k
			if target >= 0:
				st.col_plague[target] = 4
				st.add_log(f, GameState.LOG_WARNING, "Hollow Fever reached %s along the trade route from the %s." % [st.galaxy.planet_name[st.col_planet[target]], st.empire_short(e)], st.colony_star(target))


## What a survey finds in an anomaly. Returns a line for the log.
static func survey_anomaly(st: GameState, e: int, s: int, f: int) -> String:
	var kind := st.anomaly[s]
	st.anomaly[s] = 0
	var r := st.rng("anomaly", s)
	var optics := st.has_tech(e, Rules.T_OPTICS)
	var bonus := 1.25 if optics else 1.0
	match kind:
		Galaxy.ANOMALY_CACHE:
			var iso := int(r.range_int(8, 16) * bonus)
			st.book(e, Rules.R_ISO, iso, GameState.LEDGER_EVENTS)
			return "Quiet Builder cache: %d isotopes recovered." % iso
		Galaxy.ANOMALY_LENS:
			var pts := int(r.range_int(40, 80) * bonus)
			st.emp_research_bank[e] += pts
			return "Gravitational lens: %d research points." % pts
		Galaxy.ANOMALY_PROBE:
			var ore := int(r.range_int(30, 60) * bonus)
			st.book(e, Rules.R_ORE, ore, GameState.LEDGER_EVENTS)
			var dist := st.galaxy.hops_from(PackedInt32Array([s]), 3)
			for t in st.galaxy.star_count:
				if dist[t] >= 0 and st.known[st.idx(e, t)] == GameState.K_UNKNOWN:
					st.known[st.idx(e, t)] = GameState.K_CHARTED
			return "Dead probe: %d ore salvaged and its star charts copied." % ore
		Galaxy.ANOMALY_HAZARD:
			var hurt := 0
			for h in st.ships_of(f):
				var dmg := st.sh_hp[h] * (0.2 if optics else 0.4)
				st.sh_hp[h] = maxf(1.0, st.sh_hp[h] - dmg)
				hurt += 1
			return "Hazard field: %d ship%s damaged during the survey." % [hurt, "" if hurt == 1 else "s"]
	return ""
