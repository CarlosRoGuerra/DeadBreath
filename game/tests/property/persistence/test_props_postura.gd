extends TestCase
## F5-005c (PER-04, lacunas da F5-005b): a postura volta ao checkpoint (PlayerMotor.set_stance_for_restore) e os arremessáveis
## (Throwable, Saveables) voltam ao estado gravado: livres no lugar gravado; na mão, de volta à mão; arremessados depois do
## checkpoint, livres no lugar gravado. Nunca em dois lugares ao mesmo tempo. Luzes: o slice não tem estado de luz (ver
## CHECKPOINT_SYSTEM.md §8), então não há o que restaurar. Autor: Software Architect (F5-005c).

const Fx := preload("res://tests/integration/persistence/fixtures/checkpoint_level.gd")
const CHECKPOINT: StringName = &"ch1_cp_props"
const BOTTLE_ID: StringName = &"throwable_bottle_cozinha"
const SHIFT: Vector3 = Vector3(0.6, 0.0, 0.3)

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


func _throwable(root: Node, throwable_id: StringName) -> Throwable:
	for node: Node in root.find_children("*", "Throwable", true, false):
		var item: Throwable = node as Throwable
		if item != null and item.throwable_id == throwable_id:
			return item
	return null


func test_postura_volta_ao_checkpoint() -> void:
	var level: Dictionary = await _open()
	var player: PlayerRoot = level["player"] as PlayerRoot
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var motor: PlayerMotor = player.get_motor()
	motor.set_stance_for_restore(Enums.Stance.CROUCH)
	manager.reach(CHECKPOINT)
	motor.set_stance_for_restore(Enums.Stance.STAND)
	assert_eq(motor.get_stance(), Enums.Stance.STAND, "a postura mudou depois do checkpoint")
	assert_true(manager.restore_last(), "o snapshot é aceito")
	assert_eq(motor.get_stance(), Enums.Stance.CROUCH, "a postura gravada volta")
	release_and_flush(level["root"] as Node)


func test_objeto_livre_volta_ao_lugar_gravado() -> void:
	var level: Dictionary = await _open()
	var root: Node = level["root"] as Node
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var bottle: Throwable = _throwable(root, BOTTLE_ID)
	assert_not_null(bottle, "a garrafa da cozinha existe no nível")
	var placed: Transform3D = bottle.global_transform
	manager.reach(CHECKPOINT)
	bottle.global_transform = placed.translated(SHIFT)
	await wait_physics_frames(30)
	assert_true(manager.restore_last(), "o snapshot é aceito")
	assert_true(bottle.global_transform == placed, "a garrafa volta ao lugar gravado (exato)")
	assert_false(bottle.is_held(), "livre, não está na mão")
	release_and_flush(root)


func test_objeto_na_mao_no_checkpoint_volta_a_mao_sem_duplicar() -> void:
	var level: Dictionary = await _open()
	var player: PlayerRoot = level["player"] as PlayerRoot
	var root: Node = level["root"] as Node
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var hold: PlayerHold = player.get_hold()
	var bottle: Throwable = _throwable(root, BOTTLE_ID)
	assert_true(hold.try_pick(bottle), "a mão pega a garrafa")
	await wait_physics_frames(3)
	manager.reach(CHECKPOINT)
	assert_true(hold.drop_held(), "a garrafa é solta depois do checkpoint")
	await wait_physics_frames(10)
	assert_false(hold.is_holding(), "a mão está livre antes de restaurar")
	assert_true(manager.restore_last(), "o snapshot é aceito")
	assert_true(hold.get_held() == bottle, "a mão volta a segurar a garrafa")
	assert_true(bottle.is_held(), "a garrafa está na mão")
	assert_true(hold.is_holding(), "a mão segura exatamente um objeto")
	release_and_flush(root)


func test_arremessado_depois_do_checkpoint_volta_livre_e_nao_duplica() -> void:
	var level: Dictionary = await _open()
	var player: PlayerRoot = level["player"] as PlayerRoot
	var root: Node = level["root"] as Node
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var hold: PlayerHold = player.get_hold()
	var bottle: Throwable = _throwable(root, BOTTLE_ID)
	var placed: Transform3D = bottle.global_transform
	manager.reach(CHECKPOINT)
	assert_true(hold.try_pick(bottle), "a mão pega a garrafa")
	await wait_physics_frames(3)
	assert_true(hold.throw_held(), "a garrafa é arremessada")
	await wait_physics_frames(20)
	assert_false(hold.is_holding(), "a mão está livre depois do arremesso")
	assert_true(manager.restore_last(), "o snapshot é aceito")
	assert_false(hold.is_holding(), "a mão continua livre depois da restauração")
	assert_false(bottle.is_held(), "a garrafa está livre")
	assert_true(bottle.global_transform == placed, "a garrafa volta ao lugar gravado (exato)")
	release_and_flush(root)
