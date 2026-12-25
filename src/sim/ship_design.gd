class_name ShipDesign
extends RefCounted
## A hull with one module per slot, and the stats computed from the rule tables. Used by the designer
## screen (live stats), by orders (validation, cost) and by movement and combat (speed, attack, hit points).

var hull: int = 0
var modules: PackedInt32Array = PackedInt32Array()

var mass: int = 0
var thrust: int = 0
var power: int = 0
var hp: int = 0
var attack: int = 0
var shield: int = 0
var sensor: int = 1
var supply: int = 4
var speed: float = 0.0
## Cost in credits, ore, volatiles, isotopes (Rules.R_*).
var cost: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var upkeep: int = 1
var build_cycles: int = 1
var can_survey: bool = false
var can_colonise: bool = false
var can_extract: bool = false
var errors: PackedStringArray = PackedStringArray()


## Compute stats. [param tech] is the owning empire's row of finished technologies (one byte per
## technology); pass an empty array to ignore technology locks and bonuses (Sentinels).
static func compute(hull_in: int, modules_in: PackedInt32Array, tech: PackedByteArray) -> ShipDesign:
	var d := ShipDesign.new()
	d.hull = hull_in
	d.modules = modules_in.duplicate()
	d._compute(tech)
	return d


func is_valid() -> bool:
	return errors.is_empty()


func _knows(tech: PackedByteArray, t: int) -> bool:
	return t < 0 or tech.is_empty() or (t < tech.size() and tech[t] == 1)


func _compute(tech: PackedByteArray) -> void:
	errors.clear()
	if hull < 0 or hull >= Rules.HULLS.size():
		errors.append("Unknown hull.")
		return
	var row: Dictionary = Rules.HULLS[hull]
	var slots: Array = row["slots"]
	if not _knows(tech, int(row["tech"])):
		errors.append("%s hull needs %s." % [row["name"], Rules.tech_name(int(row["tech"]))])
	if modules.size() != slots.size():
		errors.append("This hull has %d slots, the design fills %d." % [slots.size(), modules.size()])
		return
	mass = int(row["mass"])
	hp = int(row["hp"])
	power = int(row["power"])
	cost = PackedInt32Array([int(row["credits"]), int(row["ore"]), 0, 0])
	thrust = 0
	attack = 0
	shield = 0
	sensor = 1
	supply = 4
	var drives := 0
	for i in modules.size():
		var m := modules[i]
		if m < 0:
			continue
		if m >= Rules.MODULES.size():
			errors.append("Slot %d holds an unknown module." % (i + 1))
			continue
		var mrow: Dictionary = Rules.MODULES[m]
		if int(mrow["slot"]) != int(slots[i]):
			errors.append("%s does not fit a %s slot." % [mrow["name"], Rules.SLOT_NAMES[int(slots[i])]])
		if not _knows(tech, int(mrow["tech"])):
			errors.append("%s needs %s." % [mrow["name"], Rules.tech_name(int(mrow["tech"]))])
		mass += int(mrow["mass"])
		power += int(mrow["power"])
		thrust += int(mrow.get("thrust", 0))
		attack += int(mrow.get("attack", 0))
		hp += int(mrow.get("hp", 0))
		shield += int(mrow.get("shield", 0))
		sensor += int(mrow.get("sensor", 0))
		supply += int(mrow.get("supply", 0))
		cost[Rules.R_CREDITS] += int(mrow.get("credits", 0))
		cost[Rules.R_ORE] += int(mrow.get("ore", 0))
		cost[Rules.R_VOL] += int(mrow.get("vol", 0))
		cost[Rules.R_ISO] += int(mrow.get("iso", 0))
		if int(mrow["slot"]) == Rules.SLOT_DRIVE:
			drives += 1
		if int(mrow.get("survey", 0)) > 0:
			can_survey = true
		if int(mrow.get("colony", 0)) > 0:
			can_colonise = true
		if int(mrow.get("extract", 0)) > 0:
			can_extract = true
	if not tech.is_empty():
		if tech.size() > Rules.T_TANKAGE and tech[Rules.T_TANKAGE] == 1:
			supply += 3
		if tech.size() > Rules.T_OPTICS and tech[Rules.T_OPTICS] == 1:
			sensor += 1
	if drives == 0:
		errors.append("A design needs at least one drive.")
	if power < 0:
		errors.append("Power deficit: modules draw %d more than the hull and reactors supply." % -power)
	speed = snappedf(float(thrust) / float(maxi(mass, 1)), 0.1)
	upkeep = maxi(1, int(round(float(cost[Rules.R_CREDITS]) / 20.0)))
	build_cycles = 1 + floori(float(mass) / 50.0)


## A short role label for lists: the first role that applies.
func role() -> String:
	if can_colonise:
		return "COLONY"
	if can_extract:
		return "EXTRACTOR"
	if can_survey:
		return "SURVEY"
	if attack > 0:
		return "WARSHIP"
	return "UTILITY"


## Combat strength used by the AI and by diplomacy: what a ship adds to a battle line.
func strength() -> float:
	return float(attack) * 1.0 + float(hp) * 0.25 + float(shield) * 3.0
