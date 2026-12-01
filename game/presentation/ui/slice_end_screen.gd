class_name SliceEndScreen
extends CanvasLayer
## SliceEndScreen (L3, F5-007c): tela de fim da demonstração do capítulo 1. A cola de objetivo (L2) só emite o sinal de
## fim; a cena liga esse sinal a show_ending(route). Ao aparecer, pausa o jogo (esta tela roda com PROCESS_MODE_ALWAYS),
## solta o mouse (o Observer não captura o jogador depois do fim) e mostra a rota e a instrução de saída. Esc ou fechar a
## janela saem. dismiss() desfaz a pausa (para testes e para o Director).
## Autor: Level Designer (F5-007c).

const ROUTE_SHORT: StringName = &"short"
const ROUTE_LONG: StringName = &"long"
const TITLE: String = "Fim da demonstração"
const EXIT_HINT: String = "Pressione Esc ou feche a janela para sair."
const TEXT_SHORT: String = "Você saiu pela rota curta."
const TEXT_LONG: String = "Você saiu pela rota longa."
const TEXT_UNKNOWN: String = "Você saiu da casa."
const BACKDROP_ALPHA: float = 0.9
const TITLE_SIZE: int = 40
const BODY_SIZE: int = 26

var _label: Label = null


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	_label.add_theme_font_size_override(&"font_size", BODY_SIZE)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(_label)


## Mostra o fim: texto da rota, pausa o jogo e solta o mouse. route: short, long ou vazio.
func show_ending(route: StringName) -> void:
	if _label == null:
		_ready()
	_label.text = full_text_for(route)
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Esconde a tela e desfaz a pausa (o jogo volta a rodar).
func dismiss() -> void:
	visible = false
	get_tree().paused = false


func is_showing() -> bool:
	return visible


func shown_text() -> String:
	return _label.text if _label != null else ""


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_tree().quit()


## Texto da rota (sem o título e a instrução).
static func text_for(route: StringName) -> String:
	if route == ROUTE_SHORT:
		return TEXT_SHORT
	if route == ROUTE_LONG:
		return TEXT_LONG
	return TEXT_UNKNOWN


## Texto completo da tela: título, rota e instrução de saída.
static func full_text_for(route: StringName) -> String:
	return TITLE + "\n\n" + text_for(route) + "\n\n" + EXIT_HINT
