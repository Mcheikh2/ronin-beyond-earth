class_name Pal
extends RefCounted
## Colours and fonts of the 1960s mission-planning chart: matte black ground, cream and white hairlines,
## mono numerals, one sodium-orange accent for the player and a restrained colour per civilisation.

const INK := Color("0d0d0c")
const PANEL := Color("121210")
const PANEL_2 := Color("191916")
const LINE := Color("3a3832")
const LINE_2 := Color("55524a")
const DIM := Color("8a857a")
const FAINT := Color("5c584f")
const CREAM := Color("e8dfc6")
const WHITE := Color("f5f2ea")
const ORANGE := Color("f39a27")
const ORANGE_DIM := Color("9a6220")
const ALERT := Color("d0614f")
const NEUTRAL := Color("bdb6a2")

## By species: the Directorate (the player) is always sodium orange.
const SPECIES := [Color("f39a27"), Color("79b2a6"), Color("93a4c9"), Color("c96f78")]

## Star glyph tints by class (O B A F G K M): close to cream, only a hint of temperature.
const STAR_TINT := [Color("d4dbe6"), Color("dbe0e6"), Color("ece9e2"), Color("f0e8d6"), Color("eee0c0"), Color("e7cfa4"), Color("d6ab86")]
## Glyph core radius in pixels by class.
const STAR_CORE := [3.6, 3.3, 3.0, 2.7, 2.6, 2.3, 1.8]

const MONO_PATH := "res://assets/fonts/SpaceMono-Regular.ttf"
const MONO_BOLD_PATH := "res://assets/fonts/SpaceMono-Bold.ttf"
const SANS_PATH := "res://assets/fonts/Jost-Variable.ttf"

static var _fonts := {}


static func mono() -> Font:
	return _font("mono")


static func mono_bold() -> Font:
	return _font("mono_bold")


## Jost at a given weight (100..900).
static func sans(weight: int = 400) -> Font:
	return _font("sans%d" % weight)


static func _font(key: String) -> Font:
	if _fonts.has(key):
		return _fonts[key]
	var f: Font
	if key == "mono":
		f = load(MONO_PATH)
	elif key == "mono_bold":
		f = load(MONO_BOLD_PATH)
	else:
		var v := FontVariation.new()
		v.base_font = load(SANS_PATH)
		var tag := TextServerManager.get_primary_interface().name_to_tag("wght")
		v.variation_opentype = {tag: int(key.substr(4))}
		f = v
	_fonts[key] = f
	return f


static func civ(st: GameState, e: int) -> Color:
	if e < 0 or st == null:
		return NEUTRAL
	return SPECIES[st.emp_species[e]]


static func with_alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


## Thousands separated by thin commas, sign kept: 12,450.
static func num(v: int) -> String:
	var neg := v < 0
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if neg else "") + s + out


static func signed(v: int) -> String:
	return ("+" if v > 0 else "") + num(v)
