class_name SliceEndScreen
extends CanvasLayer
## SliceEndScreen (F5-007a): tela simples de fim do slice, só texto, sobre a cena. Aparece quando o objetivo
## ch1_exit_house conclui (pela LevelObjectiveWiring), com o texto da rota usada. Sem botões: o Director decide o que
## vem depois (menu, reinício ou próxima cena). O texto é provisório (pt-BR), até a F5-007b/F5-009.
## Autor: Level Designer (F5-007a).

const ROUTE_SHORT: StringName = &"short"
const ROUTE_LONG: StringName = &"long"
const FOOTER: String = "Fim do slice do capítulo 1: THE INTRUSION."
const TEXT_SHORT: String = "Você saiu pela rota curta.\n\n" + FOOTER
const TEXT_LONG: String = "Você saiu pela rota longa.\n\n" + FOOTER
const TEXT_UNKNOWN: String = "Você saiu da casa.\n\n" + FOOTER
const BACKDROP_ALPHA: float = 0.9
const FONT_SIZE: int = 28

var _label: Label = null


func _ready() -> void:
	layer = 60
	visible = false
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, BACKDROP_ALPHA)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(_label)


## Mostra o fim. route: short, long ou vazio (texto genérico).
func show_ending(route: StringName) -> void:
	if _label == null:
		_ready()
	_label.text = text_for(route)
	visible = true


func is_showing() -> bool:
	return visible


func shown_text() -> String:
	return _label.text if _label != null else ""


static func text_for(route: StringName) -> String:
	if route == ROUTE_SHORT:
		return TEXT_SHORT
	if route == ROUTE_LONG:
		return TEXT_LONG
	return TEXT_UNKNOWN
