extends TestCase
## F5-005b, PER-01 a PER-04 (TEST_PLAN §2.6): o checkpoint restaura jogador, inventário, objetivos e mundo, na sandbox_ia
## com o CheckpointManager do nível. A restauração (restore_last) é feita sem quadros entre o estado gravado e a comparação,
## exceto onde o teste diz que o mundo andou. Autor: Software Architect (F5-005b).

const Fx := preload("res://tests/integration/persistence/fixtures/checkpoint_level.gd")
const CHECKPOINT: StringName = &"ch1_cp_teste"

var _saved_dir: String = ""


func before_each() -> void:
	_saved_dir = SaveService.base_dir
	SaveService.base_dir = tmp_dir()


func after_each() -> void:
	SaveService.base_dir = _saved_dir


func _open() -> Dictionary:
	var level: Dictionary = Fx.open(self)
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	return level


func test_per01_jogador_volta_a_posicao_rotacao_e_fisiologia() -> void:
	var level: Dictionary = await _open()
	var player: PlayerRoot = level["player"] as PlayerRoot
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var physiology: PhysiologyComponent = player.get_physiology()
	player.rotation.y = 0.7
	physiology.apply_consumable(&"water")
	await wait_physics_frames(20)
	var position: Vector3 = player.global_position
	var yaw: float = player.rotation.y
	var physiology_before: Dictionary = physiology.to_dict()
	manager.reach(CHECKPOINT)
	assert_true(manager.has_checkpoint(), "o checkpoint foi gravado no slot do capítulo")
	await wait_physics_frames(40)
	player.teleport_to(position + Vector3(2.0, 0.0, 2.0))
	player.rotation.y = -1.1
	physiology.apply_consumable(&"water")
	assert_true(manager.restore_last(), "o snapshot é aceito")
	assert_true(player.global_position == position, "posição igual à gravada")
	assert_eq(player.rotation.y, yaw, "rotação igual à gravada")
	assert_true(physiology.to_dict() == physiology_before, "fisiologia igual, campo a campo (inclui o RNG)")
	release_and_flush(level["root"] as Node)


func test_per02_inventario_volta_com_itens_e_cargas() -> void:
	var level: Dictionary = await _open()
	var player: PlayerRoot = level["player"] as PlayerRoot
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var inventory: InventoryComponent = player.get_inventory()
	inventory.add_units(&"house_key", 1)
	manager.reach(CHECKPOINT)
	var saved: Dictionary = inventory.save_state()
	var doses: int = inventory.get_doses(&"inhaler")
	inventory.consume_dose(&"inhaler")
	inventory.add_units(&"water", 2)
	await wait_physics_frames(10)
	assert_true(manager.restore_last(), "o snapshot é aceito")
	assert_true(inventory.save_state() == saved, "inventário igual ao gravado")
	assert_eq(inventory.get_count(&"house_key"), 1, "a chave continua")
	assert_eq(inventory.get_count(&"water"), 0, "a água pega depois do checkpoint sai")
	assert_eq(inventory.get_doses(&"inhaler"), doses, "as cargas da bombinha voltam")
	release_and_flush(level["root"] as Node)


func test_per03_objetivos_voltam_ao_status_do_checkpoint() -> void:
	var level: Dictionary = await _open()
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var objectives: ObjectiveManager = level["objectives"] as ObjectiveManager
	objectives.notify_event(Fx.FIND_KEY_EVENT)
	assert_eq(objectives.status(&"ch1_find_key"), Enums.ObjectiveStatus.COMPLETED, "a chave conclui")
	assert_eq(objectives.status(&"ch1_exit_house"), Enums.ObjectiveStatus.ACTIVE, "a saída fica ativa")
	manager.reach(CHECKPOINT)
	objectives.notify_event(Fx.EXIT_EVENT)
	assert_eq(objectives.status(&"ch1_exit_house"), Enums.ObjectiveStatus.COMPLETED, "a saída conclui depois do checkpoint")
	assert_true(manager.restore_last(), "o snapshot é aceito")
	assert_eq(objectives.status(&"ch1_find_key"), Enums.ObjectiveStatus.COMPLETED, "a chave continua concluída")
	assert_eq(objectives.status(&"ch1_exit_house"), Enums.ObjectiveStatus.ACTIVE, "a saída volta a ativa, como no checkpoint")
	release_and_flush(level["root"] as Node)


func test_per04_mundo_porta_e_relogio_acustico_voltam() -> void:
	var level: Dictionary = await _open()
	var player: PlayerRoot = level["player"] as PlayerRoot
	var root: Node = level["root"] as Node
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var door: Door = Fx.door(root, Fx.DOOR_ID)
	var acoustic: AcousticWorld = root.find_child("AcousticWorld", true, false) as AcousticWorld
	assert_not_null(door, "a porta do teste existe")
	assert_eq(door.get_state(), Door.State.CLOSED, "a porta começa fechada")
	var door_before: Dictionary = door.save_state()
	var acoustic_before: Dictionary = acoustic.save_state()
	manager.reach(CHECKPOINT)
	door.interact(Fx.context(player))
	await wait_physics_frames(90)
	assert_eq(door.get_state(), Door.State.OPEN, "a porta abriu depois do checkpoint")
	await wait_physics_frames(30)
	assert_true(manager.restore_last(), "o snapshot é aceito")
	assert_eq(door.get_state(), Door.State.CLOSED, "a porta volta fechada")
	assert_true(door.save_state() == door_before, "estado da porta igual ao gravado (estado, movimento e ângulo)")
	assert_true(acoustic.save_state() == acoustic_before, "relógio e clima do mundo acústico iguais ao gravado")
	release_and_flush(root)
