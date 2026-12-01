extends TestCase
## F5-005b (pickups no checkpoint): o pickup pego ANTES do checkpoint não volta depois da restauração; o pego DEPOIS volta ao
## mundo, junto com o inventário do checkpoint (não duplica). Autor: Software Architect (F5-005b).

const Fx := preload("res://tests/integration/persistence/fixtures/checkpoint_level.gd")
const CHECKPOINT: StringName = &"ch1_cp_pickups"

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


func test_pickup_pego_antes_do_checkpoint_nao_volta() -> void:
	var level: Dictionary = await _open()
	var player: PlayerRoot = level["player"] as PlayerRoot
	var root: Node = level["root"] as Node
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	var pickup: Pickup = Fx.pickup(root, Fx.PICKUP_HALL)
	assert_not_null(pickup, "a água do hall existe no nível")
	pickup.interact(Fx.context(player))
	var after_take: int = Fx.count(player, &"water")
	assert_eq(after_take, 1, "a água entrou no inventário")
	manager.reach(CHECKPOINT)
	await wait_physics_frames(3)
	assert_null(Fx.pickup(root, Fx.PICKUP_HALL), "o pickup pego sai do mundo")
	assert_true(manager.restore_last(), "o snapshot é aceito")
	assert_null(Fx.pickup(root, Fx.PICKUP_HALL), "o pickup pego antes do checkpoint não volta")
	assert_eq(Fx.count(player, &"water"), 1, "a água continua no inventário, sem duplicar")
	release_and_flush(root)


func test_pickup_pego_depois_do_checkpoint_volta_e_nao_duplica() -> void:
	var level: Dictionary = await _open()
	var player: PlayerRoot = level["player"] as PlayerRoot
	var root: Node = level["root"] as Node
	var manager: CheckpointManager = level["manager"] as CheckpointManager
	manager.reach(CHECKPOINT)
	var baseline: int = Fx.count(player, &"water")
	var pickup: Pickup = Fx.pickup(root, Fx.PICKUP_HALL)
	assert_not_null(pickup, "a água do hall existe no checkpoint")
	pickup.interact(Fx.context(player))
	await wait_physics_frames(3)
	assert_eq(Fx.count(player, &"water"), baseline + 1, "a água foi pega")
	assert_true(manager.restore_last(), "o snapshot é aceito")
	assert_not_null(Fx.pickup(root, Fx.PICKUP_HALL), "o pickup volta ao mundo depois da restauração")
	assert_eq(Fx.count(player, &"water"), baseline, "o inventário volta ao do checkpoint")
	var again: Pickup = Fx.pickup(root, Fx.PICKUP_HALL)
	again.interact(Fx.context(player))
	assert_eq(Fx.count(player, &"water"), baseline + 1, "pegar de novo soma uma vez só")
	release_and_flush(root)
