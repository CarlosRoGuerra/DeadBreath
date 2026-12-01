extends TestCase
## F5-007c (pergunta 4): o estado das portas da casa volta ao do checkpoint depois de uma captura, na cena jogável
## (ch1_slice.tscn)? A porta é Saveable (grupo saveable, persist_id = door_id). Teste de montagem: se falhar, o problema é
## do door.gd ou do CheckpointManager (não mexer na persistência; reportar ao Director). Autor: Level Designer (F5-007c).

const Fx := preload("res://tests/property/nivel/fixtures/ch1_slice_fixture.gd")
const DOOR: StringName = &"door_corr_cozinha"
const OPEN_WAIT_FRAMES: int = 120

var _saved_dir: String = ""


func before_each() -> void:
	_saved_dir = SaveService.base_dir
	SaveService.base_dir = tmp_dir()


func after_each() -> void:
	SaveService.base_dir = _saved_dir
	if get_tree().paused:
		get_tree().paused = false


func test_porta_da_casa_e_saveable_com_o_id_da_porta() -> void:
	var slice: Dictionary = Fx.open(self)
	var root: Node = slice["root"] as Node
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	var door: Door = Fx.door(root, DOOR)
	assert_not_null(door, "a porta %s existe" % DOOR)
	if door != null:
		assert_true(door.is_in_group(&"saveable"), "a porta está no grupo saveable")
		assert_eq(door.persist_id, DOOR, "persist_id da porta é o door_id")
	await release_and_flush(root)


func test_estado_da_porta_volta_ao_do_checkpoint_depois_da_captura() -> void:
	var slice: Dictionary = Fx.open(self)
	var root: Node = slice["root"] as Node
	var checkpoint: CheckpointManager = slice["checkpoint"] as CheckpointManager
	var player: Node = slice["player"] as Node
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	var door: Door = Fx.door(root, DOOR)
	assert_not_null(door, "a porta existe")
	if door == null:
		return
	var at_checkpoint: Door.State = door.get_state()
	checkpoint.reach(Fx.CHECKPOINT_HALL)
	var context: InteractionContext = InteractionContext.new()
	context.actor = player
	door.interact(context)
	for _frame: int in range(OPEN_WAIT_FRAMES):
		await wait_physics_frames(1)
		if door.get_state() == Door.State.OPEN:
			break
	var opened: Door.State = door.get_state()
	assert_eq(opened, Door.State.OPEN, "a porta foi aberta depois do checkpoint")
	assert_true(checkpoint.restore_last(), "a captura restaura o checkpoint")
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	assert_eq(door.get_state(), at_checkpoint, "o estado da porta volta ao do checkpoint (%s)" % at_checkpoint)
	await release_and_flush(root)
