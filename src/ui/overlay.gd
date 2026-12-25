class_name Overlay
extends Control
## A modal card over everything else: a dimmed chart behind and one centred card in front. The pause
## menu, settings, save and load, event cards and the end of a game are all overlays.

signal closed

var card: PanelContainer
var box: VBoxContainer


func _init(width: float = 560.0) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Pal.with_alpha(Pal.INK, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	card = UI.panel("CardPanel")
	card.custom_minimum_size.x = width
	center.add_child(card)
	box = UI.vbox(10)
	card.add_child(box)


func close() -> void:
	closed.emit()


## The first button in the card, for keyboard focus when the card opens.
func focus_first() -> void:
	if not is_inside_tree():
		return
	var b := _first_button(box)
	if b != null:
		b.grab_focus()


func _first_button(n: Node) -> Button:
	for c in n.get_children():
		if c is Button and not (c as Button).disabled:
			return c
		var inner := _first_button(c)
		if inner != null:
			return inner
	return null
