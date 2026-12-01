extends TestCase
## F5-005b, PER-06 (TEST_PLAN §2.6; COMPONENT_CONTRACTS §12): a sequência de captura executa os 8 passos na ordem, verificada
## pelo log instrumentado (categoria "capture"). Também cobre o caminho de recusa: snapshot inválido não aplica nada e o
## reinício do capítulo é a saída (SYSTEM_ARCHITECTURE §14). Autor: Software Architect (F5-005b).

const Fx := preload("res://tests/integration/persistence/fixtures/checkpoint_level.gd")
const CHECKPOINT: StringName = &"ch1_cp_ordem"
const FRAME_S: float = 1.0 / 60.0
const MAX_FRAMES: int = 400

var _saved_dir: String = ""
var _lines: Array[String] = []
var _restarts: Array[int] = [0]


func before_each() -> void:
	_saved_dir = SaveService.base_dir
	SaveService.base_dir = tmp_dir()
	_lines.clear()
	_restarts[0] = 0


func after_each() -> void:
	SaveService.base_dir = _saved_dir


func _collect(_level: int, category: StringName, message: String) -> void:
	if category == &"capture":
		_lines.append(message)


func _count_restart() -> void:
	_restarts[0] += 1


## Roda a captura até a tela terminar (ou MAX_FRAMES). Devolve quantos quadros.
func _run_capture(screen: CaptureScreen) -> int:
	EventBus.player_captured.emit(&"observer_teste")
	var frames: int = 0
	while screen.is_capturing() and frames < MAX_FRAMES:
		screen.advance(FRAME_S)
		frames += 1
	return frames


func _steps_in_log() -> Array[int]:
	var steps: Array[int] = []
	var pattern: RegEx = RegEx.create_from_string("passo (\\d)/8")
	for line: String in _lines:
		var hit: RegExMatch = pattern.search(line)
		if hit != null:
			steps.append(hit.get_string(1).to_int())
	return steps


func test_per06_oito_passos_na_ordem_pelo_log() -> void:
	var level: Dictionary = Fx.open(self)
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var screen: CaptureScreen = level["screen"] as CaptureScreen
	manager.reach(CHECKPOINT)
	Log.message_logged.connect(_collect)
	var frames: int = _run_capture(screen)
	Log.message_logged.disconnect(_collect)
	var steps: Array[int] = _steps_in_log()
	assert_eq(steps, [1, 2, 3, 4, 5, 6, 7, 8], "os oito passos na ordem (%d quadros)" % frames)
	assert_false(screen.is_capturing(), "a tela termina")
	assert_false(get_tree().paused, "o mundo volta a rodar depois do passo 8")
	assert_eq(screen.get_restart_count(), 0, "restauração por checkpoint não reinicia o capítulo")
	release_and_flush(level["root"] as Node)


func test_snapshot_recusado_reinicia_o_capitulo_sem_aplicar() -> void:
	var level: Dictionary = Fx.open(self)
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	var screen: CaptureScreen = level["screen"] as CaptureScreen
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	# Sem checkpoint gravado: a tela não consegue restaurar e reinicia o capítulo.
	screen.restart_callable = Callable(self, "_count_restart")
	Log.message_logged.connect(_collect)
	_run_capture(screen)
	Log.message_logged.disconnect(_collect)
	assert_eq(_restarts[0], 1, "sem snapshot, o capítulo reinicia uma vez")
	assert_eq(screen.get_restart_count(), 1, "o contador da tela marca o reinício")
	assert_false(manager.has_checkpoint(), "nada foi gravado")
	assert_true(_steps_in_log().has(2) and not _steps_in_log().has(4), "os passos 4 a 8 não rodam sem snapshot")
	release_and_flush(level["root"] as Node)
