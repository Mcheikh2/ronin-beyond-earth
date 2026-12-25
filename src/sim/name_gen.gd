class_name NameGen
extends RefCounted
## Pronounceable star names from syllable tables, drawn from a seeded stream. Names are unique within a
## galaxy. The tables are original to this game.

const ONSETS := ["b", "br", "c", "d", "dr", "f", "g", "gh", "h", "k", "kh", "l", "m", "n", "p", "r", "s",
	"sh", "st", "t", "th", "tr", "v", "vr", "z", "", "", ""]
const VOWELS := ["a", "e", "i", "o", "u", "a", "e", "o", "ae", "ia", "au", "ei", "y"]
const CODAS := ["", "", "", "n", "r", "s", "th", "l", "x", "m", "nd", "rk", "ss", "v"]
const ROMAN := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]


## A unique name. [param used] collects every name handed out so far.
static func star_name(rng: RoninRng, used: Dictionary) -> String:
	for attempt in 64:
		var syllables := 2 + (1 if rng.next_float() < 0.3 else 0)
		var s := ""
		for i in syllables:
			s += str(ONSETS[rng.next_int(ONSETS.size())])
			s += str(VOWELS[rng.next_int(VOWELS.size())])
			if i == syllables - 1 or rng.next_float() < 0.25:
				s += str(CODAS[rng.next_int(CODAS.size())])
		if s.length() < 4 or s.length() > 10:
			continue
		var nm := s.to_upper()
		if not used.has(nm):
			used[nm] = true
			return nm
	# Fall back to a catalogue number, which is always unique.
	var n := "RBE %04d" % used.size()
	used[n] = true
	return n


static func roman(n: int) -> String:
	return str(ROMAN[n]) if n >= 0 and n < ROMAN.size() else str(n + 1)
