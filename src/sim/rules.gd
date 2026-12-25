class_name Rules
extends RefCounted
## The rule tables of Ronin: Beyond Earth. Everything the simulation reads as data lives here: star classes,
## planet types, resources, hulls, modules, technologies, species and personalities. Indices into these
## tables are what the game state stores, so rows are only ever appended, never reordered.

# --- resources ----------------------------------------------------------------------------------------

const R_CREDITS := 0
const R_ORE := 1
const R_VOL := 2
const R_ISO := 3
const RES_COUNT := 4
const RES_NAMES := ["CREDITS", "ORE", "VOLATILES", "ISOTOPES"]
const RES_SHORT := ["CR", "ORE", "VOL", "ISO"]
## Base market price of one unit of each good, in credits (credits themselves have price 1).
const BASE_PRICE := [1.0, 2.0, 3.0, 12.0]

# --- stars ----------------------------------------------------------------------------------------------

const STAR_CLASSES := ["O", "B", "A", "F", "G", "K", "M"]
## Share of main-sequence stars per Harvard class, in percent: the table in Wikipedia's "Stellar
## classification" (read 2026-12-25), which cites LeDrew (2001), "The Real Starry Sky", JRASC.
const STAR_WEIGHTS := [0.00003, 0.12, 0.61, 3.0, 7.6, 12.0, 76.0]
## Effective temperature range per class in kelvin, from the same table (O has no upper bound there;
## 45,000 K is the game's cap).
const STAR_TEMP_MIN := [33000, 10000, 7300, 6000, 5300, 3900, 2300]
const STAR_TEMP_MAX := [45000, 33000, 10000, 7300, 6000, 5300, 3900]
## Planets per system by class: [min, max]. Game values.
const STAR_PLANETS := [[0, 3], [0, 4], [1, 6], [2, 8], [2, 8], [1, 7], [0, 5]]

## Luminosity in solar units from temperature: L = (T / 5772 K)^7, a rough main-sequence fit used for
## habitable zones in play. It is a game approximation, not a stellar model.
static func luminosity(temp_k: int) -> float:
	return pow(float(temp_k) / 5772.0, 7.0)

# --- planets ----------------------------------------------------------------------------------------------

const P_BARREN := 0
const P_MOLTEN := 1
const P_TOXIC := 2
const P_ARID := 3
const P_TEMPERATE := 4
const P_OCEAN := 5
const P_TUNDRA := 6
const P_ICE := 7
const P_GAS := 8
const PLANET_TYPES := ["BARREN", "MOLTEN", "TOXIC", "ARID", "TEMPERATE", "OCEAN", "TUNDRA", "ICE", "GAS GIANT"]
const PLANET_CODES := ["BR", "ML", "TX", "AR", "TM", "OC", "TU", "IC", "GG"]
## Planet sizes 1..5 are names on the chart.
const SIZE_NAMES := ["", "TINY", "SMALL", "MEDIUM", "LARGE", "HUGE"]

# --- species and personalities ------------------------------------------------------------------------

const PERS_NONE := -1
const PERS_ARCHIVIST := 0
const PERS_BROKER := 1
const PERS_HEGEMON := 2
## AI personalities. Weights are 0..1. "baseline" is the starting opinion of every other empire;
## "fear" scales the wariness of a dominant empire; thresholds are the opinion needed to accept a treaty.
const PERSONALITIES := [
	{"name": "ARCHIVIST", "science": 1.0, "expansion": 0.55, "aggression": 0.15, "trade": 0.5, "baseline": 8,
		"fear": 1.0, "accept": [0, 10, 10, 45], "war_opinion": -70, "war_ratio": 2.2},
	{"name": "BROKER", "science": 0.5, "expansion": 0.75, "aggression": 0.3, "trade": 1.0, "baseline": 4,
		"fear": 0.6, "accept": [0, 0, 20, 50], "war_opinion": -60, "war_ratio": 1.8},
	{"name": "HEGEMON", "science": 0.45, "expansion": 0.95, "aggression": 1.0, "trade": 0.25, "baseline": -12,
		"fear": 0.8, "accept": [5, 25, 35, 65], "war_opinion": -15, "war_ratio": 1.25},
]

## Species. Index 0 is the player's. "hab" is habitability per planet type (0..1).
const SPECIES := [
	{"key": "directorate", "name": "MERIDIAN DIRECTORATE", "short": "DIRECTORATE", "people": "humans",
		"personality": PERS_NONE, "home_type": P_TEMPERATE,
		"hab": [0.0, 0.0, 0.05, 0.45, 1.0, 0.8, 0.45, 0.1, 0.0],
		"blurb": "The civil planning office that opened the lanes from Sol. It runs expansion like a launch programme: cycles, budgets and plates of charts."},
	{"key": "vell", "name": "VELL CHOIR", "short": "VELL", "people": "Vell",
		"personality": PERS_ARCHIVIST, "home_type": P_TUNDRA,
		"hab": [0.1, 0.0, 0.0, 0.2, 0.5, 0.35, 1.0, 0.8, 0.0],
		"blurb": "Slow lattice minds of cold worlds who speak in radio chords. They keep the Long Record and judge every species by what it adds to it."},
	{"key": "oruun", "name": "ORUUN EXCHANGE", "short": "ORUUN", "people": "Oruun",
		"personality": PERS_BROKER, "home_type": P_OCEAN,
		"hab": [0.0, 0.0, 0.1, 0.15, 0.7, 1.0, 0.35, 0.2, 0.0],
		"blurb": "Amphibious guild traders from deep-ocean worlds. Every treaty is a ledger entry and every ledger must balance."},
	{"key": "tavhar", "name": "TAVHAR HEGEMONY", "short": "TAVHAR", "people": "Tavhar",
		"personality": PERS_HEGEMON, "home_type": P_ARID,
		"hab": [0.05, 0.1, 0.2, 1.0, 0.6, 0.15, 0.25, 0.0, 0.0],
		"blurb": "Pack hunters of dry worlds, ruled by whichever talon holds the most systems. They respect strength and test everyone for it."},
]

## Opinion one species holds of another regardless of events (row: holder, column: target). Game values.
const AFFINITY := [
	[0, 0, 0, 0],
	[6, 0, 4, -6],
	[4, 2, 0, -4],
	[-4, -8, 2, 0],
]

# --- ships --------------------------------------------------------------------------------------------

const SLOT_DRIVE := 0
const SLOT_EXT := 1
const SLOT_INT := 2
const SLOT_NAMES := ["DRIVE", "EXTERNAL", "INTERNAL"]
const SLOT_CODES := ["D", "E", "I"]
const MAX_SLOTS := 9

const H_SKIFF := 0
const H_LUGGER := 1
const H_FRIGATE := 2
const H_MONITOR := 3
## Hulls: slot layout, mass, base hull points, built-in power and cost. "tech" is the technology that
## unlocks the hull (-1: known from the start).
const HULLS := [
	{"name": "SKIFF", "slots": [0, 1, 2], "mass": 12, "hp": 18, "power": 2, "ore": 15, "credits": 12, "tech": -1},
	{"name": "LUGGER", "slots": [0, 2, 2, 2, 1], "mass": 30, "hp": 30, "power": 3, "ore": 30, "credits": 18, "tech": -1},
	{"name": "FRIGATE", "slots": [0, 0, 1, 1, 1, 2], "mass": 40, "hp": 55, "power": 3, "ore": 45, "credits": 25, "tech": -1},
	{"name": "MONITOR", "slots": [0, 0, 1, 1, 1, 1, 1, 2, 2], "mass": 90, "hp": 130, "power": 4, "ore": 110, "credits": 50, "tech": 12},
]

const M_CHEM := 0
const M_ION := 1
const M_FOLD := 2
const M_PILE := 3
const M_TORUS := 4
const M_BLADDER := 5
const M_LAB := 6
const M_POD := 7
const M_RIG := 8
const M_DRIVER := 9
const M_LANCE := 10
const M_TORPEDO := 11
const M_ARMOUR := 12
const M_SCREEN := 13
const M_SENSOR := 14
## Modules. Keys that a module lacks count as zero. thrust: ly x mass per cycle; power: + supplies,
## - draws; supply: extra cycles away from supply; survey/colony/extract: role flags.
const MODULES := [
	{"name": "CHEMICAL THRUSTER", "slot": 0, "mass": 6, "power": 0, "thrust": 260, "ore": 6, "credits": 4, "tech": -1},
	{"name": "ION SHEET DRIVE", "slot": 0, "mass": 5, "power": -2, "thrust": 430, "ore": 8, "credits": 8, "tech": 0},
	{"name": "FOLD DRIVE", "slot": 0, "mass": 8, "power": -4, "thrust": 720, "ore": 12, "credits": 14, "iso": 2, "tech": 3},
	{"name": "FISSION PILE", "slot": 2, "mass": 8, "power": 4, "ore": 8, "credits": 5, "tech": -1},
	{"name": "FUSION TORUS", "slot": 2, "mass": 6, "power": 8, "ore": 10, "credits": 10, "tech": 1},
	{"name": "FUEL BLADDER", "slot": 2, "mass": 5, "power": 0, "supply": 3, "ore": 4, "credits": 3, "tech": -1},
	{"name": "SURVEY LAB", "slot": 2, "mass": 4, "power": -1, "survey": 1, "ore": 4, "credits": 8, "tech": -1},
	{"name": "COLONY POD", "slot": 2, "mass": 14, "power": -1, "colony": 1, "ore": 30, "credits": 40, "vol": 20, "tech": -1},
	{"name": "EXTRACTOR RIG", "slot": 2, "mass": 12, "power": -1, "extract": 1, "ore": 25, "credits": 20, "tech": -1},
	{"name": "MASS DRIVER", "slot": 1, "mass": 5, "power": -1, "attack": 6, "ore": 8, "credits": 5, "tech": -1},
	{"name": "ARC LANCE", "slot": 1, "mass": 5, "power": -3, "attack": 12, "ore": 10, "credits": 10, "tech": 10},
	{"name": "SEEKER TORPEDO", "slot": 1, "mass": 7, "power": -1, "attack": 18, "ore": 12, "credits": 12, "iso": 1, "tech": 13},
	{"name": "COMPOSITE ARMOUR", "slot": 1, "mass": 9, "power": 0, "hp": 25, "ore": 12, "credits": 3, "tech": -1},
	{"name": "DEFLECTOR SCREEN", "slot": 1, "mass": 4, "power": -2, "shield": 4, "ore": 6, "credits": 10, "tech": 11},
	{"name": "LONG-BASE SENSOR", "slot": 1, "mass": 3, "power": -1, "sensor": 1, "ore": 3, "credits": 6, "tech": -1},
]

# --- technologies -------------------------------------------------------------------------------------

const FIELDS := ["DRIVES", "INDUSTRY", "LIFE", "DEFENCE", "CONTACT"]
const T_ION := 0
const T_FUSION := 1
const T_TANKAGE := 2
const T_FOLD := 3
const T_DEEPCORE := 4
const T_CRACKING := 5
const T_ISOTOPES := 6
const T_ECOLOGY := 7
const T_QUARANTINE := 8
const T_GENES := 9
const T_LANCE := 10
const T_SCREEN := 11
const T_MONITOR := 12
const T_TORPEDO := 13
const T_OPTICS := 14
const T_XENOLING := 15
const T_EXCHANGE := 16
const T_BASELINE := 17
const TECHS := [
	{"name": "ION SHEET DRIVE", "field": 0, "tier": 1, "cost": 120, "req": [], "effect": "Unlocks the ion sheet drive: 430 thrust for 5 mass."},
	{"name": "FUSION TORUS", "field": 0, "tier": 2, "cost": 240, "req": [0], "effect": "Unlocks the fusion torus: 8 power for 6 mass."},
	{"name": "LONG-RANGE TANKAGE", "field": 0, "tier": 2, "cost": 200, "req": [0], "effect": "Every ship carries 3 more cycles of supply."},
	{"name": "FOLD DRIVE", "field": 0, "tier": 3, "cost": 560, "req": [1], "effect": "Unlocks the fold drive: 720 thrust, needs isotopes."},
	{"name": "DEEP-CORE EXTRACTION", "field": 1, "tier": 1, "cost": 100, "req": [], "effect": "Ore output x1.5."},
	{"name": "VOLATILE CRACKING", "field": 1, "tier": 2, "cost": 220, "req": [4], "effect": "Volatiles output x1.5."},
	{"name": "ISOTOPE SEPARATION", "field": 1, "tier": 3, "cost": 400, "req": [5], "effect": "Outposts on gas giants and molten worlds refine isotopes."},
	{"name": "CLOSED ECOLOGY", "field": 2, "tier": 1, "cost": 110, "req": [], "effect": "+0.15 habitability on marginal worlds; growth +25%."},
	{"name": "QUARANTINE PROTOCOLS", "field": 2, "tier": 2, "cost": 180, "req": [7], "effect": "Plague losses halved; spread along trade routes cut to a third."},
	{"name": "GENE ADAPTATION", "field": 2, "tier": 3, "cost": 480, "req": [8], "effect": "+0.2 habitability everywhere; colony size +20%."},
	{"name": "ARC LANCE", "field": 3, "tier": 1, "cost": 140, "req": [], "effect": "Unlocks the arc lance: 12 attack."},
	{"name": "DEFLECTOR SCREEN", "field": 3, "tier": 2, "cost": 240, "req": [10], "effect": "Unlocks the deflector screen: -4 damage per hit taken."},
	{"name": "MONITOR HULL", "field": 3, "tier": 2, "cost": 300, "req": [10], "effect": "Unlocks the monitor: 9 slots, 130 hull points."},
	{"name": "SEEKER TORPEDO", "field": 3, "tier": 3, "cost": 520, "req": [11], "effect": "Unlocks the seeker torpedo: 18 attack, needs isotopes."},
	{"name": "LONG-BASE OPTICS", "field": 4, "tier": 1, "cost": 90, "req": [], "effect": "Every fleet sees one lane further; surveys find more in anomalies."},
	{"name": "XENOLINGUISTICS", "field": 4, "tier": 1, "cost": 120, "req": [], "effect": "+10 opinion with every species; research pacts possible."},
	{"name": "CULTURAL EXCHANGE", "field": 4, "tier": 2, "cost": 280, "req": [15], "effect": "Alliances possible; trade route revenue +50%."},
	{"name": "THE LONG BASELINE", "field": 4, "tier": 4, "cost": 1200, "req": [3, 6, 9, 16], "effect": "Allows building the Long Baseline Array: a victory by science."},
]

# --- treaties, states and other constants ---------------------------------------------------------------

const D_UNMET := 0
const D_PEACE := 1
const D_WAR := 2
const STATE_NAMES := ["NO CONTACT", "PEACE", "WAR"]
const TR_NAP := 1
const TR_TRADE := 2
const TR_RESEARCH := 4
const TR_ALLIANCE := 8
const TREATY_BITS := [1, 2, 4, 8]
const TREATY_NAMES := ["NON-AGGRESSION", "TRADE", "RESEARCH", "ALLIANCE"]
const TREATY_LABELS := ["Non-aggression", "Trade", "Research", "Alliance"]

## Long Baseline Array (the science victory): cost and cycles to build.
const ARRAY_COST := [400, 0, 0, 80]
const ARRAY_CYCLES := 12
const ARRAY_UPKEEP := 8

## Bankruptcy: credits below zero at the end of this many cycles in a row.
const BANKRUPT_CYCLES := 4
## Dominance: this share of all colonies held for DOMINANCE_CYCLES cycles in a row.
const DOMINANCE_SHARE := 0.6
const DOMINANCE_CYCLES := 5
## Cycles an enemy must hold orbit over an undefended colony to take it.
const SIEGE_CYCLES := 3

const NEUTRAL := -1

## Victory paths a game can have switched on (the new-game screen sets them; defeats always apply).
const VIC_ARCHIVE := 1
const VIC_CONCORD := 2
const VIC_DOMINANCE := 4
const VIC_ALL := 7
const VICTORY_NAMES := ["LONG BASELINE (science)", "CONCORD (alliance of first contacts)", "DOMINANCE"]

## Laboratory grants: each level turns this share of colony taxes into research at FUNDING_RATE credits
## per point.
const FUNDING_SHARE := 0.1
const FUNDING_RATE := 2.0
const FUNDING_MAX := 3


## Name of a technology, hull, module or planet type, with bounds checking.
static func tech_name(t: int) -> String:
	return str(TECHS[t]["name"]) if t >= 0 and t < TECHS.size() else "NONE"


static func module_value(m: int, key: String) -> int:
	var row: Dictionary = MODULES[m]
	return int(row.get(key, 0))


static func hull_value(h: int, key: String) -> int:
	var row: Dictionary = HULLS[h]
	return int(row.get(key, 0))
