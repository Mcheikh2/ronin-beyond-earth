class_name TitleScreen
extends Control
## The title: a galaxy chart turning slowly behind the name, and the way in (continue, new campaign,
## load, settings, quit). The backdrop is a real generated galaxy, drawn with the map's own hairlines.

signal chosen(what: String)

const BACKDROP_SEED := 1969

var _galaxy: Galaxy
var _angle := 0.0
var _menu: VBoxContainer
var _continue_text := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_galaxy = Galaxy.generate(BACKDROP_SEED, Galaxy.SIZE_STANDARD, 4)
	var left := UI.vbox(10)
	left.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	left.offset_left = 110
	left.offset_top = 150
	left.offset_right = 110 + 560
	left.offset_bottom = -60
	add_child(left)
	left.add_child(UI.label("R O N I N", 18, Pal.ORANGE, Pal.mono_bold()))
	left.add_child(UI.heading("Beyond Earth", 76, Pal.WHITE))
	left.add_child(UI.para("Chart a procedural galaxy from Sol outward. Survey, settle and mine it, design the ships, and meet the three civilisations already out there: the Vell, the Oruun and the Tavhar.", 520, 17, Pal.CREAM))
	left.add_child(UI.gap(18))
	_menu = UI.vbox(6)
	_menu.custom_minimum_size.x = 340
	_menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(_menu)
	left.add_child(UI.spacer(false))
	left.add_child(UI.label("v0.1.1   GODOT 4.5.1   CODE MIT   ASSETS CC BY 4.0", 11, Pal.FAINT))
	build_menu()


## Rebuild the menu (CONTINUE appears when an autosave can be read).
func build_menu() -> void:
	UI.clear(_menu)
	var auto := SaveIO.describe(SaveIO.autosave_path())
	_continue_text = auto
	if auto.begins_with("CYCLE"):
		var c := UI.button("CONTINUE   %s" % auto, _pick.bind("continue"), "AccentButton")
		c.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_menu.add_child(c)
	for item in [["NEW CAMPAIGN", "new"], ["LOAD GAME", "load"], ["SETTINGS", "settings"], ["QUIT", "quit"]]:
		var b := UI.button(str(item[0]), _pick.bind(str(item[1])), "AccentButton" if str(item[1]) == "new" and not auto.begins_with("CYCLE") else "")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_menu.add_child(b)


func focus_first() -> void:
	if is_inside_tree() and _menu.get_child_count() > 0:
		(_menu.get_child(0) as Button).grab_focus()


func _pick(what: String) -> void:
	Sound.play("click")
	chosen.emit(what)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_angle += delta * 0.006
		queue_redraw()


func _draw() -> void:
	var vp := size
	draw_rect(Rect2(Vector2.ZERO, vp), Pal.INK, true)
	if _galaxy == null:
		return
	var c := Vector2(vp.x * 0.68, vp.y * 0.52)
	var k := minf(vp.x, vp.y) * 0.62 / _galaxy.radius
	var rot := Transform2D(_angle, Vector2.ZERO)
	var ring := Pal.with_alpha(Pal.LINE, 0.7)
	var r := 20.0
	while r < _galaxy.radius * 1.2:
		draw_arc(c, r * k, 0.0, TAU, 128, ring, 1.0, true)
		r += 20.0
	for i in 12:
		var d := Vector2.from_angle(i * TAU / 12.0 + _angle)
		draw_line(c + d * 20.0 * k, c + d * _galaxy.radius * 1.2 * k, Pal.with_alpha(Pal.LINE, 0.45), 1.0)
	var lanes := PackedVector2Array()
	for i in _galaxy.lane_a.size():
		lanes.append(c + rot * _galaxy.star_pos[_galaxy.lane_a[i]] * k)
		lanes.append(c + rot * _galaxy.star_pos[_galaxy.lane_b[i]] * k)
	draw_multiline(lanes, Pal.with_alpha(Pal.CREAM, 0.13), -1.0)
	for s in _galaxy.star_count:
		var p := c + rot * _galaxy.star_pos[s] * k
		var cls := _galaxy.star_class[s]
		draw_circle(p, float(Pal.STAR_CORE[cls]) * 0.55, Pal.with_alpha(Pal.STAR_TINT[cls], 0.75))
	for e in _galaxy.home_star.size():
		var hp := c + rot * _galaxy.star_pos[_galaxy.home_star[e]] * k
		draw_arc(hp, 7.0, 0.0, TAU, 24, Pal.with_alpha(Pal.SPECIES[e], 0.9), 1.2, true)
	var font := Pal.mono()
	draw_string(font, Vector2(vp.x - 360, vp.y - 30), "CHART %d   %d STARS   %d LANES" % [BACKDROP_SEED, _galaxy.star_count, _galaxy.lane_a.size()], HORIZONTAL_ALIGNMENT_RIGHT, 330, 11, Pal.FAINT)
