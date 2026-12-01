extends TestCase
## D4-12 (Director, correção de BUG-025 da validação F4-011 v3): destino inalcançável de INVESTIGATE ou LOST_CONTACT é
## trocado pelo ponto alcançável mais perto dele, a até LEAD_SNAP_RADIUS_M (amostras de search_points_near). Sem nenhum,
## vale a regra anterior: SEARCH a partir da posição atual (D4-08 e D4-11).
## Autor: Director.

const LEAD: Vector3 = Vector3(8.0, 0.0, 0.0)
const NEAR_A: Vector3 = Vector3(8.0, 0.0, 1.2)
const NEAR_B: Vector3 = Vector3(9.5, 0.0, 1.5)
const FAR: Vector3 = Vector3(8.0, 0.0, 6.0)


func test_pista_inalcancavel_com_ponto_alcancavel_perto_continua_investigando_ate_ele() -> void:
	var world: FakeBrainWorld = AITestSupport.world_with_route()
	world.unreachable_points = PackedVector3Array([LEAD])
	world.search_candidates = PackedVector3Array([FAR, NEAR_B, NEAR_A])
	var brain: EnemyBrain = EnemyBrain.new(AIProfile.new(), AITestSupport.rng(21))
	AITestSupport.drive_to_investigate(brain, world, LEAD)
	var intent: EnemyIntent = brain.tick(0.1, AITestSupport.empty_batch(), world)
	assert_eq(brain.state, Enums.EnemyState.INVESTIGATE, "pista inalcançável com ponto alcançável a 1,2 m: segue em INVESTIGATE")
	assert_true(intent.move_target.distance_to(NEAR_A) <= 0.001, "vai ao ponto alcançável mais perto da pista (%s)" % str(intent.move_target))
	assert_true(world.last_search_center.distance_to(LEAD) <= 0.001, "as amostras são em volta da pista")


func test_o_ponto_escolhido_nao_muda_a_cada_tick() -> void:
	var world: FakeBrainWorld = AITestSupport.world_with_route()
	world.unreachable_points = PackedVector3Array([LEAD])
	world.search_candidates = PackedVector3Array([NEAR_B, NEAR_A])
	var brain: EnemyBrain = EnemyBrain.new(AIProfile.new(), AITestSupport.rng(22))
	AITestSupport.drive_to_investigate(brain, world, LEAD)
	var first: EnemyIntent = brain.tick(0.1, AITestSupport.empty_batch(), world)
	# Se houvesse nova amostragem, a lista nova (só NEAR_B) trocaria o destino.
	world.search_candidates = PackedVector3Array([NEAR_B])
	var changed: bool = false
	for _tick: int in range(30):
		var intent: EnemyIntent = brain.tick(0.1, AITestSupport.empty_batch(), world)
		if intent.move_target.distance_to(first.move_target) > 0.001:
			changed = true
	assert_eq(brain.state, Enums.EnemyState.INVESTIGATE, "pré-condição: INVESTIGATE")
	assert_false(changed, "o destino escolhido fica o mesmo enquanto a pista bruta for a mesma")


func test_pista_inalcancavel_sem_ponto_alcancavel_perto_vai_a_busca_a_partir_de_onde_esta() -> void:
	var world: FakeBrainWorld = AITestSupport.world_with_route()
	world.unreachable_points = PackedVector3Array([LEAD])
	world.search_candidates = PackedVector3Array([FAR])
	var brain: EnemyBrain = EnemyBrain.new(AIProfile.new(), AITestSupport.rng(23))
	AITestSupport.drive_to_investigate(brain, world, LEAD)
	brain.tick(0.1, AITestSupport.empty_batch(), world)
	assert_eq(brain.state, Enums.EnemyState.SEARCH, "só ponto longe (6 m): SEARCH (D4-08)")
	assert_true(world.last_search_center.distance_to(Vector3.ZERO) <= 0.001, "a busca é em volta da posição atual")


func test_perda_de_contato_com_ultima_posicao_inalcancavel_vai_ao_ponto_alcancavel_perto() -> void:
	var world: FakeBrainWorld = AITestSupport.world_with_route()
	world.search_candidates = PackedVector3Array([NEAR_A, FAR])
	var brain: EnemyBrain = EnemyBrain.new(AIProfile.new(), AITestSupport.rng(24))
	world.unreachable_points = PackedVector3Array([LEAD])
	AITestSupport.drive_to_lost(brain, world, LEAD)
	var intent: EnemyIntent = brain.tick(0.1, AITestSupport.empty_batch(), world)
	assert_eq(brain.state, Enums.EnemyState.LOST_CONTACT, "última posição inalcançável com ponto alcançável perto: segue em LOST_CONTACT")
	assert_true(intent.move_target.distance_to(NEAR_A) <= 0.001, "vai ao ponto alcançável mais perto (%s)" % str(intent.move_target))
