extends TestCase
## F5-005b, PER-08 (TEST_PLAN §2.6; SYSTEM_ARCHITECTURE §14; DATA_STRUCTURES §6): snapshot inválido é recusado pelo
## CheckpointManager, com Log.error, sinal restore_failed e nada aplicado (a posição do jogador fica como estava). JSON
## corrompido com uma cópia .bak válida volta para a cópia (AtomicFile). Os casos de SnapshotSchema puro estão em
## tests/unit/persistence. Autor: Software Architect (F5-005b).

const Fx := preload("res://tests/integration/persistence/fixtures/checkpoint_level.gd")
const CHECKPOINT: StringName = &"ch1_cp_invalido"
const SECOND: StringName = &"ch1_cp_segundo"
const OFFSET: Vector3 = Vector3(1.5, 0.0, 0.0)

var _saved_dir: String = ""
var _reasons: Array[StringName] = []


func before_each() -> void:
	_saved_dir = SaveService.base_dir
	SaveService.base_dir = tmp_dir()
	_reasons.clear()


func after_each() -> void:
	SaveService.base_dir = _saved_dir


func _on_refused(reason: StringName) -> void:
	_reasons.append(reason)


func _open_with_checkpoint() -> Dictionary:
	var level: Dictionary = Fx.open(self)
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	(level["manager"] as CheckpointManager).reach(CHECKPOINT)
	return level


## Move o jogador, tenta restaurar e confere a recusa: motivo, sinal, e posição mantida.
func _expect_refused(level: Dictionary, reason: StringName) -> void:
	var player: PlayerRoot = level["player"] as PlayerRoot
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	manager.restore_failed.connect(_on_refused)
	player.teleport_to(player.global_position + OFFSET)
	var moved: Vector3 = player.global_position
	var accepted: bool = manager.restore_last()
	manager.restore_failed.disconnect(_on_refused)
	assert_false(accepted, "o snapshot é recusado (%s)" % reason)
	assert_eq(_reasons.size(), 1, "restore_failed sai uma vez")
	assert_eq(_reasons[0] if _reasons.size() > 0 else &"", reason, "motivo da recusa")
	assert_true(player.global_position == moved, "nada foi aplicado: a posição continua a mesma")


func _envelope(manager: CheckpointManager) -> Dictionary:
	return SaveService.read_json(manager.slot_name())


func _store(manager: CheckpointManager, envelope: Dictionary) -> void:
	assert_eq(SaveService.write_json(manager.slot_name(), envelope), OK, "o envelope adulterado é gravado para o teste")


func test_per08_json_corrompido_sem_copia_e_recusado() -> void:
	var level: Dictionary = Fx.open(self)
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var file: FileAccess = FileAccess.open(SaveService.get_slot_path(manager.slot_name()), FileAccess.WRITE)
	file.store_string("{ isto nao e json")
	file.close()
	_expect_refused(level, SnapshotSchema.EMPTY)
	release_and_flush(level["root"] as Node)


func test_per08_versao_maior_e_recusada() -> void:
	var level: Dictionary = await _open_with_checkpoint()
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var envelope: Dictionary = _envelope(manager)
	envelope["schema_version"] = SnapshotSchema.SCHEMA_VERSION + 1
	_store(manager, envelope)
	_expect_refused(level, SnapshotSchema.NEWER_VERSION)
	release_and_flush(level["root"] as Node)


func test_per08_hash_errado_e_recusado() -> void:
	var level: Dictionary = await _open_with_checkpoint()
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var envelope: Dictionary = _envelope(manager)
	envelope["payload_sha256"] = "0".repeat(64)
	_store(manager, envelope)
	_expect_refused(level, SnapshotSchema.HASH_MISMATCH)
	release_and_flush(level["root"] as Node)


func test_per08_engine_diferente_e_recusada() -> void:
	var level: Dictionary = await _open_with_checkpoint()
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var envelope: Dictionary = _envelope(manager)
	envelope["engine_version"] = "4.6.0.stable"
	_store(manager, envelope)
	_expect_refused(level, SnapshotSchema.ENGINE_MISMATCH)
	release_and_flush(level["root"] as Node)


func test_per08_base64_invalido_e_recusado() -> void:
	var level: Dictionary = await _open_with_checkpoint()
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var envelope: Dictionary = _envelope(manager)
	envelope["payload"] = "%%% nao e base64 %%%"
	_store(manager, envelope)
	_expect_refused(level, SnapshotSchema.BAD_BASE64)
	release_and_flush(level["root"] as Node)


## Duas gravações: a segunda deixa a primeira em .bak. Com o arquivo principal corrompido, a leitura usa a cópia válida
## (AtomicFile.read_text), e a posição restaurada é a do primeiro checkpoint.
func test_per08_json_corrompido_usa_a_copia_anterior() -> void:
	var level: Dictionary = await _open_with_checkpoint()
	var player: PlayerRoot = level["player"] as PlayerRoot
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var first_position: Vector3 = player.global_position
	player.teleport_to(first_position + OFFSET)
	manager.reach(SECOND)
	var file: FileAccess = FileAccess.open(SaveService.get_slot_path(manager.slot_name()), FileAccess.WRITE)
	file.store_string("{ corrompido")
	file.close()
	player.teleport_to(first_position + OFFSET * 3.0)
	assert_true(manager.restore_last(), "a cópia .bak válida é aceita")
	assert_true(player.global_position == first_position, "volta ao primeiro checkpoint, da cópia anterior")
	release_and_flush(level["root"] as Node)
