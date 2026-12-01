class_name CaptureScreen
extends CanvasLayer
## CaptureScreen (L3, presentation/ui; F4-005 e D4-04; sequência completa na F5-005b, COMPONENT_CONTRACTS §12).
## Ouve EventBus.player_captured e roda a sequência de captura nos 8 passos, na ordem (PER-06), com log da categoria
## "capture" em cada passo:
##   1. entrada travada (CheckpointManager.begin_capture);
##   2. sequência de captura: escurecimento e a legenda "Capturado" (FADE_S);
##   3. transição: tela preta até RESTART_DELAY_S;
##   4 a 8. CheckpointManager.restore_last(): snapshot, inventário, objetivos, mundo, inimigos (reset_to e RNG) e entrada
##      liberada. A captura repetida durante a sequência não faz nada.
## Depois da restauração a tela clareia em FADE_OUT_S e fica pronta para outra captura.
## Sem CheckpointManager no nível, ou com o snapshot recusado (SYSTEM_ARCHITECTURE §14): reinício do capítulo pela
## restart_callable (vazio: reload_current_scene). Esse reinício é único por tela (o nível recarrega de qualquer forma). A
## escolha de UI (continuar ou reiniciar) é da F5-007.
## Decisão F5-005b: o MUNDO NÃO PAUSA durante a captura. Motivos: (i) a restauração (passos 4 a 8) é uma única chamada, então
## nenhum tick de física a divide; (ii) o inimigo que capturou fica travado na área de captura até o reset_to (GAME-014), e
## a entrada do jogador já está travada; (iii) pausar o mundo faria a captura andar por baixo do menu de pausa, o que o
## BUG-021 (F4-011) proibiu. Por isso a tela segue PROCESS_MODE_PAUSABLE: a pausa do menu congela a sequência.
## Esta tela não conhece o jogador (PLR-INV-1): a trava vem do CheckpointManager.
## Testes: advance(delta) dirige o tempo; restart_callable substitui o reload_current_scene.
## Autor: Gameplay Engineer (F4-005); sequência de captura: Software Architect (F5-005b).

const FADE_S: float = 1.0
## Fim do passo 3: a restauração (passos 4 a 8) começa aqui.
const RESTART_DELAY_S: float = 2.5
const FADE_OUT_S: float = 0.6
const CAPTION: String = "Capturado"
const LAYER_ORDER: int = 100
const CAPTION_FONT_SIZE: int = 48
const LOG_CATEGORY: StringName = &"capture"
const STEP_COUNT: int = 8

## RESTORING: reinício do capítulo pedido (a tela não roda mais a sequência; o nível recarrega).
enum Phase { IDLE, SEQUENCE, CLEARING, RESTORING }

## Chamado uma única vez quando não há checkpoint para restaurar. Vazio: get_tree().reload_current_scene().
var restart_callable: Callable = Callable()

var _shade: ColorRect = null
var _caption: Label = null
var _phase: Phase = Phase.IDLE
var _elapsed_s: float = 0.0
var _transition_logged: bool = false
var _restart_count: int = 0


func _ready() -> void:
	# BUG-021 (QA F4-011): pausável; a pausa do menu congela a sequência. A captura não pausa o mundo (ver o cabeçalho).
	process_mode = Node.PROCESS_MODE_PAUSABLE
	layer = LAYER_ORDER
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.color = Color(0.0, 0.0, 0.0, 0.0)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_caption = Label.new()
	_caption.text = CAPTION
	_caption.set_anchors_preset(Control.PRESET_CENTER)
	_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caption.grow_vertical = Control.GROW_DIRECTION_BOTH
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override(&"font_size", CAPTION_FONT_SIZE)
	_caption.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_caption)
	EventBus.player_captured.connect(_on_player_captured)


func _exit_tree() -> void:
	if EventBus.player_captured.is_connected(_on_player_captured):
		EventBus.player_captured.disconnect(_on_player_captured)


func _process(delta: float) -> void:
	advance(delta)


## Avança a sequência. Chamado a cada quadro; os testes chamam direto.
func advance(delta: float) -> void:
	match _phase:
		Phase.SEQUENCE:
			_elapsed_s += delta
			_set_shade(clampf(_elapsed_s / FADE_S, 0.0, 1.0))
			if _elapsed_s >= FADE_S and not _transition_logged:
				_transition_logged = true
				Log.info(LOG_CATEGORY, _step_text(3, "transição (tela preta)"))
			if _elapsed_s >= RESTART_DELAY_S:
				_run_restore()
		Phase.CLEARING:
			_elapsed_s += delta
			_set_shade(1.0 - clampf(_elapsed_s / FADE_OUT_S, 0.0, 1.0))
			if _elapsed_s >= FADE_OUT_S:
				_phase = Phase.IDLE
				_elapsed_s = 0.0
				_set_shade(0.0)
		_:
			pass


func is_capturing() -> bool:
	return _phase != Phase.IDLE


## Opacidade atual do escurecimento (0 a 1).
func get_fade_alpha() -> float:
	return _shade.color.a


func get_caption_text() -> String:
	return _caption.text


## Quantas vezes a tela reiniciou o capítulo (sem checkpoint utilizável). Restauração por checkpoint não conta.
func get_restart_count() -> int:
	return _restart_count


func _on_player_captured(_enemy_id: StringName) -> void:
	if _phase != Phase.IDLE:
		return
	_phase = Phase.SEQUENCE
	_elapsed_s = 0.0
	_transition_logged = false
	var checkpoint: CheckpointManager = _checkpoint()
	if checkpoint != null:
		checkpoint.begin_capture()
	else:
		Log.error(LOG_CATEGORY, _step_text(1, "entrada travada; sem CheckpointManager no nível"))
	Log.info(LOG_CATEGORY, _step_text(2, "sequência de captura (escurecimento e legenda)"))


## Passos 4 a 8 (o CheckpointManager registra cada um). Snapshot indisponível ou recusado: reinício do capítulo.
func _run_restore() -> void:
	var checkpoint: CheckpointManager = _checkpoint()
	var restored: bool = false
	if checkpoint != null and checkpoint.has_checkpoint():
		restored = checkpoint.restore_last()
	if not restored:
		Log.error(LOG_CATEGORY, "sem checkpoint restaurável; reinício do capítulo")
		_restart_chapter()
		return
	_phase = Phase.CLEARING
	_elapsed_s = 0.0


func _restart_chapter() -> void:
	_restart_count += 1
	_phase = Phase.RESTORING
	_elapsed_s = 0.0
	_set_shade(0.0)
	if restart_callable.is_valid():
		restart_callable.call()
	else:
		get_tree().reload_current_scene()


func _set_shade(alpha: float) -> void:
	_shade.color = Color(0.0, 0.0, 0.0, alpha)
	_caption.modulate = Color(1.0, 1.0, 1.0, alpha)


## O CheckpointManager do nível (descendente do pai desta tela). Fora da árvore, nenhum.
func _checkpoint() -> CheckpointManager:
	if not is_inside_tree():
		return null
	var level: Node = get_parent()
	for node: Node in get_tree().get_nodes_in_group(CheckpointManager.GROUP):
		var manager: CheckpointManager = node as CheckpointManager
		if manager != null and (level == null or level.is_ancestor_of(manager)):
			return manager
	return null


func _step_text(step: int, text: String) -> String:
	return "passo %d/%d: %s" % [step, STEP_COUNT, text]
