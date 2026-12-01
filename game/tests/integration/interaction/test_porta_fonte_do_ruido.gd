extends TestCase
## BUG-020 (QA F4-011; correção do Director): o ruído da porta sai com a fonte de quem a moveu, se o ator expõe
## noise_source_id() (os inimigos). Assim o próprio sensor do inimigo não ouve a porta que ele abriu, e o jogador ouve
## um som de inimigo. Ator sem o método (o jogador): a fonte continua a da porta, como na F3.

const DOOR_SCENE: PackedScene = preload("res://components/world/door.tscn")
const FakeActor := preload("res://tests/integration/interaction/fixtures/fake_noisy_actor.gd")

var _events: Array[NoiseEvent] = []


func before_each() -> void:
	_events.clear()


func _on_resolved(event: NoiseEvent, _result: PropagationResult) -> void:
	_events.append(event)


func _scene() -> Dictionary:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var world: AcousticWorld = AcousticWorld.new()
	root.add_child(world)
	world.noise_resolved_for_player.connect(_on_resolved)
	var door: Door = DOOR_SCENE.instantiate() as Door
	door.door_id = &"porta_teste"
	door.initial_state = Door.State.CLOSED
	root.add_child(door)
	return {"world": world, "door": door, "root": root}


func test_porta_aberta_por_inimigo_sai_com_a_fonte_dele() -> void:
	var parts: Dictionary = _scene()
	var actor: Node = FakeActor.new()
	(parts["root"] as Node3D).add_child(actor)
	var context: InteractionContext = InteractionContext.new()
	context.actor = actor
	(parts["door"] as Door).interact(context)
	(parts["world"] as AcousticWorld).flush()
	assert_eq(_events.size(), 1, "um ruído de porta")
	if _events.size() == 1:
		assert_eq(_events[0].source_id, &"enemy_teste", "a fonte é a do inimigo que abriu")


func test_porta_aberta_sem_fonte_de_ator_sai_com_a_fonte_da_porta() -> void:
	var parts: Dictionary = _scene()
	var context: InteractionContext = InteractionContext.new()
	context.actor = Node.new()
	(parts["door"] as Door).interact(context)
	(parts["world"] as AcousticWorld).flush()
	context.actor.free()
	assert_eq(_events.size(), 1, "um ruído de porta")
	if _events.size() == 1:
		assert_eq(_events[0].source_id, &"porta_teste", "sem noise_source_id, a fonte é a porta (F3)")
