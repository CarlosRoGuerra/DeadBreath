extends TestCase
## F5-005b, cenários longos de persistência na sandbox_ia com a sequência de captura completa (CaptureScreen, passos 1 a 8):
##   PER-05: 10 ciclos de pegar o item, capturar e carregar; a soma (inventário + pickup no mundo) é constante e o item não
##           duplica;
##   PER-10: objetivo concluído antes do checkpoint continua concluído depois de 3 capturas;
##   GAME-014: depois de uma restauração, o Observer captura de novo (a área de captura foi rearmada pelo reset_to).
## Autor: Software Architect (F5-005b).

const Fx := preload("res://tests/integration/persistence/fixtures/checkpoint_level.gd")
const CHECKPOINT: StringName = &"ch1_cp_ciclos"
const CYCLES: int = 10
const FRAME_S: float = 1.0 / 60.0
const MAX_FRAMES: int = 400
const FRONT_DISTANCE_M: float = 1.4
const CHASE_MAX_FRAMES: int = 900
const RESTORE_MAX_FRAMES: int = 400

var _saved_dir: String = ""
var _captures: Array[StringName] = []


func before_each() -> void:
	_saved_dir = SaveService.base_dir
	SaveService.base_dir = tmp_dir()
	_captures.clear()


func after_each() -> void:
	SaveService.base_dir = _saved_dir


func _on_captured(enemy_id: StringName) -> void:
	_captures.append(enemy_id)


## Captura pela tela (sinal, depois quadros de avanço, sem física): o caminho completo dos passos 1 a 8.
func _capture_cycle(screen: CaptureScreen) -> void:
	EventBus.player_captured.emit(&"observer_ciclo")
	var frames: int = 0
	while screen.is_capturing() and frames < MAX_FRAMES:
		screen.advance(FRAME_S)
		frames += 1


func _open() -> Dictionary:
	var level: Dictionary = Fx.open(self)
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	return level


func test_per05_dez_ciclos_sem_duplicar_item() -> void:
	var level: Dictionary = await _open()
	var player: PlayerRoot = level["player"] as PlayerRoot
	var root: Node = level["root"] as Node
	var screen: CaptureScreen = level["screen"] as CaptureScreen
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	manager.reach(CHECKPOINT)
	var baseline: int = Fx.count(player, &"water")
	var total_ok: int = 0
	for cycle: int in range(CYCLES):
		var pickup: Pickup = Fx.pickup(root, Fx.PICKUP_HALL)
		if pickup == null:
			break
		pickup.interact(Fx.context(player))
		_capture_cycle(screen)
		var in_world: int = 1 if Fx.pickup(root, Fx.PICKUP_HALL) != null else 0
		var total: int = Fx.count(player, &"water") + in_world
		if Fx.count(player, &"water") == baseline and total == baseline + 1:
			total_ok += 1
	assert_eq(total_ok, CYCLES, "em todos os ciclos: o inventário volta ao do checkpoint e o item existe uma vez só")
	assert_eq(Fx.count(player, &"water"), baseline, "no fim, o inventário está como no checkpoint")
	assert_not_null(Fx.pickup(root, Fx.PICKUP_HALL), "no fim, o item está no mundo (nenhum ciclo o perdeu)")
	release_and_flush(root)


func test_per10_objetivo_concluido_sobrevive_a_tres_capturas() -> void:
	var level: Dictionary = await _open()
	var player: PlayerRoot = level["player"] as PlayerRoot
	var root: Node = level["root"] as Node
	var screen: CaptureScreen = level["screen"] as CaptureScreen
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var objectives: ObjectiveManager = level["objectives"] as ObjectiveManager
	objectives.notify_event(Fx.FIND_KEY_EVENT)
	manager.reach(CHECKPOINT)
	for capture: int in range(3):
		_capture_cycle(screen)
		assert_eq(objectives.status(&"ch1_find_key"), Enums.ObjectiveStatus.COMPLETED,
				"captura %d: a chave continua concluída" % (capture + 1))
	assert_eq(objectives.status(&"ch1_exit_house"), Enums.ObjectiveStatus.ACTIVE, "a saída segue ativa, como no checkpoint")
	release_and_flush(root)


## GAME-014: a área de captura do Observer é rearmada no reset_to. Captura real (chase), restauração pela tela, e nova
## captura real depois de o jogador voltar à frente do Observer.
func test_game014_observer_captura_de_novo_depois_da_restauracao() -> void:
	var level: Dictionary = await _open()
	var player: PlayerRoot = level["player"] as PlayerRoot
	var root: Node = level["root"] as Node
	var screen: CaptureScreen = level["screen"] as CaptureScreen
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	manager.reach(CHECKPOINT)
	EventBus.player_captured.connect(_on_captured)
	_place_in_front(player, observer)
	var waited: int = await _wait_for_captures(1, CHASE_MAX_FRAMES)
	assert_eq(_captures.size(), 1, "primeira captura real em %d quadros" % waited)
	var restored: int = 0
	while screen.is_capturing() and restored < RESTORE_MAX_FRAMES:
		await wait_physics_frames(1)
		restored += 1
	assert_false(screen.is_capturing(), "a sequência termina e o mundo volta a rodar")
	assert_eq(screen.get_restart_count(), 0, "a restauração foi pelo checkpoint, não pelo reinício do capítulo")
	assert_false(player.is_input_locked(), "a entrada voltou depois do passo 8")
	_place_in_front(player, observer)
	var again: int = await _wait_for_captures(2, CHASE_MAX_FRAMES)
	EventBus.player_captured.disconnect(_on_captured)
	assert_eq(_captures.size(), 2, "segunda captura real depois da restauração (%d quadros)" % again)
	release_and_flush(root)


func _place_in_front(player: PlayerRoot, observer: EnemyController) -> void:
	var forward: Vector3 = -observer.global_transform.basis.z
	forward.y = 0.0
	player.teleport_to(observer.global_position + forward.normalized() * FRONT_DISTANCE_M)


func _wait_for_captures(count: int, limit: int) -> int:
	var frames: int = 0
	while _captures.size() < count and frames < limit:
		await wait_physics_frames(1)
		frames += 1
	return frames
