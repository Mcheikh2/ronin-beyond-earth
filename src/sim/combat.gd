class_name Combat
extends RefCounted
## Space encounters. When hostile parties share a star, a battle runs for up to six rounds. Every armed
## ship and every colony battery fires once a round at the most threatening target that is not already
## doomed; hits are rolled from a stateless hash of (seed, cycle, star, round, shooter), damage is attack
## minus the target's screen, and all damage lands at the end of the round. The same inputs always give the
## same battle, and the report lists every shot with its roll, so the outcome can be checked by hand.

const MAX_ROUNDS := 6
const KIND_SHIP := 0
const KIND_COLONY := 1


## Stars where a battle must be fought this cycle.
static func battle_stars(st: GameState) -> PackedInt32Array:
	var by_star := {}
	for f in st.fl_owner.size():
		if st.fl_alive[f] == 1 and st.fleet_docked(f):
			var s := st.fl_star[f]
			if not by_star.has(s):
				by_star[s] = true
	var out := PackedInt32Array()
	var stars: Array = by_star.keys()
	stars.sort()
	for s in stars:
		if _hostile_present(st, int(s)):
			out.append(int(s))
	return out


static func _parties(st: GameState, s: int) -> Array:
	# [owner, armed]
	var owners := {}
	for f in st.fleets_at(s):
		var o := st.fl_owner[f]
		var armed := st.fleet_attack(f) > 0
		owners[o] = bool(owners.get(o, false)) or armed
	for c in st.col_owner.size():
		if st.colony_star(c) == s:
			owners[st.col_owner[c]] = true
	var out: Array = []
	var keys: Array = owners.keys()
	keys.sort()
	for k in keys:
		out.append([int(k), bool(owners[k])])
	return out


static func _hostile_present(st: GameState, s: int) -> bool:
	var parties := _parties(st, s)
	for i in parties.size():
		for j in parties.size():
			if i != j and bool(parties[i][1]) and st.is_hostile(int(parties[i][0]), int(parties[j][0])):
				# Colonies alone do not start fights with passing neutral fleets: Sentinels never travel.
				return true
	return false


static func colony_attack(st: GameState, c: int) -> int:
	return int(3.0 + 1.2 * st.col_pop[c]) + (10 if st.col_home[c] == st.col_owner[c] else 0)


static func colony_hp(st: GameState, c: int) -> int:
	return int(40.0 + 12.0 * st.col_pop[c]) + (60 if st.col_home[c] == st.col_owner[c] else 0)


## Fight the battle at [param s], apply its losses and return its report.
static func resolve(st: GameState, s: int) -> Dictionary:
	# Combatants, in a fixed order: by owner, ships before colonies, by index.
	var kind := PackedInt32Array()
	var ref := PackedInt32Array()
	var owner := PackedInt32Array()
	var atk := PackedInt32Array()
	var shield := PackedInt32Array()
	var hp := PackedFloat64Array()
	var evasion := PackedFloat64Array()
	var sensor := PackedInt32Array()
	var label := PackedStringArray()
	for f in st.fleets_at(s):
		for h in st.ships_of(f):
			var d := st.design(st.sh_design[h])
			kind.append(KIND_SHIP)
			ref.append(h)
			owner.append(st.fl_owner[f])
			atk.append(d.attack)
			shield.append(d.shield)
			hp.append(st.sh_hp[h])
			evasion.append(d.speed / 4.0)
			sensor.append(d.sensor)
			label.append(st.ship_label(h))
	for c in st.col_owner.size():
		if st.colony_star(c) == s:
			kind.append(KIND_COLONY)
			ref.append(c)
			owner.append(st.col_owner[c])
			atk.append(colony_attack(st, c))
			shield.append(2)
			hp.append(float(colony_hp(st, c)))
			evasion.append(0.0)
			sensor.append(2)
			label.append("%s batteries" % st.galaxy.planet_name[st.col_planet[c]])
	var n := kind.size()
	var order := range(n)
	order.sort_custom(func(x: int, y: int) -> bool:
		if owner[x] != owner[y]:
			return owner[x] < owner[y]
		if kind[x] != kind[y]:
			return kind[x] < kind[y]
		return ref[x] < ref[y])
	var sides: Array = []
	var side_of := {}
	for i in order:
		var o := owner[i]
		if not side_of.has(o):
			side_of[o] = sides.size()
			sides.append({"owner": o, "name": st.empire_short(o), "ships": 0, "lost": 0, "hp0": 0.0, "hp1": 0.0, "colony": false, "dealt": 0.0})
		var side: Dictionary = sides[side_of[o]]
		if kind[i] == KIND_SHIP:
			side["ships"] = int(side["ships"]) + 1
		else:
			side["colony"] = true
		side["hp0"] = float(side["hp0"]) + hp[i]
	var lines := PackedStringArray()
	var summary := PackedStringArray()
	var series: Array = []
	series.append(_side_hp(sides, side_of, owner, hp, n))
	var alive := PackedByteArray()
	alive.resize(n)
	alive.fill(1)
	var rounds := 0
	var base := st.seed_value + st.turn * 1000003
	for rnd in range(1, MAX_ROUNDS + 1):
		if not _can_fight(st, owner, atk, alive, n):
			break
		rounds = rnd
		var pending := PackedFloat64Array()
		pending.resize(n)
		var shots := {}
		var hits := {}
		var dealt := {}
		for i in order:
			if alive[i] == 0 or atk[i] <= 0:
				continue
			var t := _pick_target(st, i, order, owner, kind, atk, hp, pending, shield, alive)
			if t < 0:
				continue
			var p := clampf(0.72 + 0.04 * float(sensor[i] - 1) - 0.05 * evasion[t], 0.3, 0.95)
			var roll := RoninRng.hash_unit(base, s * 64 + rnd, i)
			var o := owner[i]
			shots[o] = int(shots.get(o, 0)) + 1
			if roll < p:
				var dmg := maxi(1, atk[i] - shield[t])
				pending[t] += float(dmg)
				hits[o] = int(hits.get(o, 0)) + 1
				dealt[o] = float(dealt.get(o, 0.0)) + float(dmg)
				lines.append("R%d  %s > %s  HIT %d  (roll %.2f < %.2f)" % [rnd, label[i], label[t], dmg, roll, p])
			else:
				lines.append("R%d  %s > %s  MISS  (roll %.2f >= %.2f)" % [rnd, label[i], label[t], roll, p])
		var destroyed := PackedStringArray()
		for j in n:
			if pending[j] <= 0.0 or alive[j] == 0:
				continue
			hp[j] -= pending[j]
			if hp[j] <= 0.0:
				hp[j] = 0.0
				alive[j] = 0
				destroyed.append(label[j] if kind[j] == KIND_SHIP else label[j] + " silenced")
				if kind[j] == KIND_SHIP:
					var sd: Dictionary = sides[side_of[owner[j]]]
					sd["lost"] = int(sd["lost"]) + 1
		var parts := PackedStringArray()
		for side in sides:
			var o2: int = side["owner"]
			if shots.has(o2):
				parts.append("%s %d/%d hits, %d dmg" % [side["name"], int(hits.get(o2, 0)), int(shots[o2]), int(dealt.get(o2, 0.0))])
			side["dealt"] = float(side["dealt"]) + float(dealt.get(o2, 0.0))
		var line := "ROUND %d: %s" % [rnd, "; ".join(parts)]
		if not destroyed.is_empty():
			line += ". Lost: " + ", ".join(destroyed)
		summary.append(line)
		series.append(_side_hp(sides, side_of, owner, hp, n))
	# Apply the result to the game.
	for i in n:
		if kind[i] != KIND_SHIP:
			continue
		var h := ref[i]
		if alive[i] == 0:
			st.kill_ship(h)
		else:
			st.sh_hp[h] = hp[i]
	for side in sides:
		side["hp1"] = 0.0
	for i in n:
		var sd2: Dictionary = sides[side_of[owner[i]]]
		sd2["hp1"] = float(sd2["hp1"]) + hp[i]
	# Opinion: civilisations remember ships they lost to each other.
	for side in sides:
		var victim: int = side["owner"]
		var lost: int = side["lost"]
		if victim < 0 or lost == 0 or st.personality(victim) < 0:
			continue
		for other in sides:
			var o3: int = other["owner"]
			if o3 >= 0 and o3 != victim and st.is_hostile(victim, o3):
				Diplomacy.remember(st, victim, o3, Diplomacy.MEM_SHIPS, -4.0 * float(lost))
	var outcome := _outcome_text(st, s, sides, alive, owner, kind, atk, n)
	var winner: int = outcome[1]
	_relic_reward(st, s, sides, winner)
	return {
		"type": "battle", "turn": st.turn, "star": s, "rounds": rounds, "sides": sides, "series": series,
		"lines": lines, "summary": summary, "outcome": str(outcome[0]), "winner": winner,
	}


static func _side_hp(sides: Array, side_of: Dictionary, owner: PackedInt32Array, hp: PackedFloat64Array, n: int) -> Array:
	var totals: Array = []
	for i in sides.size():
		totals.append(0.0)
	for i in n:
		var k: int = side_of[owner[i]]
		totals[k] = float(totals[k]) + hp[i]
	return totals


static func _can_fight(st: GameState, owner: PackedInt32Array, atk: PackedInt32Array, alive: PackedByteArray, n: int) -> bool:
	for i in n:
		if alive[i] == 0 or atk[i] <= 0:
			continue
		for j in n:
			if alive[j] == 1 and st.is_hostile(owner[i], owner[j]):
				return true
	return false


## Target choice: armed ships by attack, then unarmed ships, then colony batteries; skip targets that this
## round's earlier shots already doom, unless every target is doomed.
static func _pick_target(st: GameState, i: int, order: Array, owner: PackedInt32Array, kind: PackedInt32Array,
		atk: PackedInt32Array, hp: PackedFloat64Array, pending: PackedFloat64Array, shield: PackedInt32Array,
		alive: PackedByteArray) -> int:
	var best := -1
	var best_score := -INF
	var fallback := -1
	var fallback_score := -INF
	for j in order:
		if alive[j] == 0 or not st.is_hostile(owner[i], owner[j]):
			continue
		var score := 0.0
		if kind[j] == KIND_SHIP:
			score = 1000.0 + float(atk[j]) if atk[j] > 0 else 500.0
		else:
			score = 100.0
		score -= float(j) * 0.001
		if score > fallback_score:
			fallback_score = score
			fallback = j
		var doomed := pending[j] >= hp[j]
		if not doomed and score > best_score:
			best_score = score
			best = j
	return best if best >= 0 else fallback


static func _outcome_text(st: GameState, s: int, sides: Array, alive: PackedByteArray, owner: PackedInt32Array,
		kind: PackedInt32Array, atk: PackedInt32Array, n: int) -> Array:
	var standing := {}
	for i in n:
		if alive[i] == 1 and kind[i] == KIND_SHIP:
			standing[owner[i]] = true
	var star := st.galaxy.star_name[s]
	var armed_left := {}
	for i in n:
		if alive[i] == 1 and atk[i] > 0:
			armed_left[owner[i]] = true
	if armed_left.size() == 1:
		var w: int = armed_left.keys()[0]
		var losers := PackedStringArray()
		for side in sides:
			if int(side["owner"]) != w and int(side["lost"]) > 0:
				losers.append("%s lost %d" % [side["name"], side["lost"]])
		var tail := (": " + ", ".join(losers)) if not losers.is_empty() else ""
		return ["%s holds %s%s." % [st.empire_short(w), star, tail], w]
	if armed_left.is_empty():
		return ["No armed ship is left at %s." % star, -2]
	return ["Inconclusive at %s: both sides still have armed ships. The fight resumes next cycle." % star, -2]


## Destroying a Sentinel guard yields Quiet Builder relics to the winner.
static func _relic_reward(st: GameState, s: int, sides: Array, winner: int) -> void:
	if winner < 0:
		return
	var had_neutral := false
	for side in sides:
		if int(side["owner"]) == Rules.NEUTRAL:
			had_neutral = true
	if not had_neutral or st.guarded(s):
		return
	st.book(winner, Rules.R_ISO, 12, GameState.LEDGER_EVENTS)
	st.emp_research_bank[winner] += 30
	st.add_log(winner, GameState.LOG_COMBAT, "Sentinels at %s destroyed: 12 isotopes and 30 research recovered from the wreck." % st.galaxy.star_name[s], s)


## Sieges: an enemy that holds orbit over a colony with no armed defender for SIEGE_CYCLES cycles takes it.
static func sieges(st: GameState) -> void:
	for c in st.col_owner.size():
		var s := st.colony_star(c)
		var o := st.col_owner[c]
		var attacker := -1
		var defended := false
		for f in st.fleets_at(s):
			if st.fleet_attack(f) <= 0:
				continue
			var fo := st.fl_owner[f]
			if fo == o or (fo >= 0 and st.has_treaty(o, fo, Rules.TR_ALLIANCE)):
				defended = true
			elif fo >= 0 and st.dstate(o, fo) == Rules.D_WAR and (attacker < 0 or fo < attacker):
				attacker = fo
		if attacker < 0 or defended:
			st.col_siege[c] = 0
			st.col_siege_by[c] = -1
			continue
		if st.col_siege_by[c] != attacker:
			st.col_siege[c] = 0
		st.col_siege_by[c] = attacker
		st.col_siege[c] += 1
		var pname := st.galaxy.planet_name[st.col_planet[c]]
		if st.col_siege[c] < Rules.SIEGE_CYCLES:
			st.add_log(o, GameState.LOG_COMBAT, "%s is under siege by the %s (%d of %d cycles)." % [pname, st.empire_short(attacker), st.col_siege[c], Rules.SIEGE_CYCLES], s)
			continue
		capture(st, c, attacker)


static func capture(st: GameState, c: int, by: int) -> void:
	var old := st.col_owner[c]
	var s := st.colony_star(c)
	var pname := st.galaxy.planet_name[st.col_planet[c]]
	st.col_owner[c] = by
	st.col_pop[c] = maxf(0.5, st.col_pop[c] * 0.6)
	st.col_siege[c] = 0
	st.col_siege_by[c] = -1
	st.col_plague[c] = 0
	for o in st.out_owner.size():
		if st.out_star[o] == s:
			st.out_owner[o] = by
	for q in range(st.bq_owner.size() - 1, -1, -1):
		if st.bq_star[q] == s and st.bq_owner[q] == old:
			st.bq_owner.remove_at(q)
			st.bq_design.remove_at(q)
			st.bq_star.remove_at(q)
			st.bq_left.remove_at(q)
	Diplomacy.remember(st, old, by, Diplomacy.MEM_COLONY, -25.0)
	st.add_log(by, GameState.LOG_COMBAT, "%s taken from the %s." % [pname, st.empire_short(old)], s)
	st.add_log(old, GameState.LOG_COMBAT, "%s fell to the %s." % [pname, st.empire_short(by)], s)
	st.refresh()
	if st.colonies_of(old).is_empty():
		st.emp_alive[old] = 0
		for f in st.fleets_of(old):
			st.kill_fleet(f)
		for e in st.empire_count:
			if st.emp_alive[e] == 1:
				st.add_log(e, GameState.LOG_DIPLOMACY, "The %s have fallen: they hold no world." % st.empire_name(old))
