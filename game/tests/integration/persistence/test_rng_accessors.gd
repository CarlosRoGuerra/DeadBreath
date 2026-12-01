extends TestCase
## Acessores do estado dos RNG para o snapshot (F5-005a, D5-02): AcousticWorld (clima e acústica) e EnemyController.
## O estado é um int de 64 bits; restaurado, a sequência de sorteios continua idêntica. Autor: Director (Software Architect).

const Fx := preload("res://tests/integration/enemy/fixtures/enemy_test_world.gd")


func test_acoustic_world_devolve_e_restaura_os_dois_rng() -> void:
	var world: Node3D = add_isolated_world()
	var ear: Node3D = Node3D.new()
	world.add_child(ear)
	var acoustic: AcousticWorld = Fx.add_acoustic_world(world, ear)
	await wait_physics_frames(2)
	var saved: Dictionary = acoustic.get_rng_states()
	assert_true(saved.has("weather") and saved.has("acoustics"), "os dois RNG no estado")
	assert_eq(typeof(saved["acoustics"]), TYPE_INT, "estado como int")
	acoustic.set_rng_states({"weather": 12345, "acoustics": -987654321})
	var changed: Dictionary = acoustic.get_rng_states()
	assert_eq(int(changed["weather"]), 12345, "clima restaurado")
	assert_eq(int(changed["acoustics"]), -987654321, "acústica restaurada")
	acoustic.set_rng_states(saved)
	assert_true(acoustic.get_rng_states() == saved, "volta ao estado salvo")
	acoustic.set_rng_states({})
	assert_true(acoustic.get_rng_states() == saved, "dicionário vazio não muda nada")


func test_inimigo_restaura_o_rng_depois_do_reset() -> void:
	var world: Node3D = add_isolated_world()
	Fx.navigation_floor(world, 20.0)
	Fx.add_route(world, &"observer", PackedVector3Array([Vector3(0.0, 0.0, 6.0), Vector3(0.0, 0.0, -6.0)]))
	var enemy: EnemyController = Fx.spawn_observer(world, Vector3.ZERO)
	await wait_physics_frames(8)
	var reference: RandomNumberGenerator = RandomNumberGenerator.new()
	reference.seed = enemy.brain_seed
	var seed_state: int = reference.state
	enemy.set_rng_state(seed_state + 777)
	var saved: int = enemy.get_rng_state()
	assert_eq(saved, seed_state + 777, "estado devolvido é o que foi posto")
	var initial: EnemyInitialState = EnemyInitialState.new()
	initial.spawn_position = Vector3.ZERO
	enemy.reset_to(initial)
	assert_eq(enemy.get_rng_state(), seed_state, "reset_to volta o RNG à semente")
	enemy.set_rng_state(saved)
	assert_eq(enemy.get_rng_state(), saved, "o passo 8 da captura restaura o estado do checkpoint")
