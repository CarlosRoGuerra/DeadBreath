extends TestCase
## F5-005b, PER-09 (TEST_PLAN §2.6; SYSTEM_ARCHITECTURE §14): falha simulada no meio da gravação do checkpoint. O gancho
## AtomicFile.simulate_failure_after_bytes (só em build de debug) corta a escrita no .tmp. O arquivo anterior continua
## legível e restaurável; o checkpoint que falhou não é emitido nem vira o último. Autor: Software Architect (F5-005b).

const Fx := preload("res://tests/integration/persistence/fixtures/checkpoint_level.gd")
const FIRST: StringName = &"ch1_cp_primeiro"
const SECOND: StringName = &"ch1_cp_falho"
const CUT_BYTES: int = 40

var _saved_dir: String = ""
var _saved_events: Array[StringName] = []


func before_each() -> void:
	_saved_dir = SaveService.base_dir
	SaveService.base_dir = tmp_dir()
	_saved_events.clear()


func after_each() -> void:
	SaveService.base_dir = _saved_dir
	AtomicFile.simulate_failure_after_bytes = -1


func _on_saved(checkpoint_id: StringName) -> void:
	_saved_events.append(checkpoint_id)


func test_per09_falha_na_gravacao_preserva_o_checkpoint_anterior() -> void:
	var level: Dictionary = Fx.open(self)
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	var player: PlayerRoot = level["player"] as PlayerRoot
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	manager.checkpoint_saved.connect(_on_saved)
	manager.reach(FIRST)
	var saved_position: Vector3 = player.global_position
	assert_eq(_saved_events, [FIRST], "o primeiro checkpoint grava")
	player.teleport_to(saved_position + Vector3(2.0, 0.0, 0.0))
	AtomicFile.simulate_failure_after_bytes = CUT_BYTES
	manager.reach(SECOND)
	assert_eq(_saved_events, [FIRST], "a gravação que falhou não emite checkpoint_saved")
	assert_eq(AtomicFile.simulate_failure_after_bytes, -1, "o gancho de falha volta sozinho ao valor padrão")
	assert_eq(manager.last_checkpoint_id(), FIRST, "o último checkpoint continua o primeiro")
	var envelope: Dictionary = SaveService.read_json(manager.slot_name())
	assert_eq(envelope.get("checkpoint_id", ""), String(FIRST), "o arquivo principal continua o primeiro checkpoint")
	assert_true(manager.restore_last(), "o snapshot anterior ainda restaura")
	assert_true(player.global_position == saved_position, "a posição é a do primeiro checkpoint")
	manager.checkpoint_saved.disconnect(_on_saved)
	release_and_flush(level["root"] as Node)
