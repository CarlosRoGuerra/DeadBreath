extends TestCase
## D4-11 (Director, correção de BUG-023 da validação F4-011 v2): o cérebro troca de destino quando o controlador desiste
## de um destino (EnemyWorldQuery.mark_blocked torna o ponto inalcançável).
## - LOST_CONTACT com a última posição vista inalcançável vai a SEARCH, com âncora na posição atual (como a INVESTIGATE
##   na D4-08), e fala "Cadê você?".
## - SEARCH pula o ponto que deixou de ser alcançável; sem nenhum ponto alcançável, fica parado.
## Autor: Director.

const SEEN_AT: Vector3 = Vector3(0.0, 0.0, -8.0)
const HERE: Vector3 = Vector3(3.0, 0.0, -2.0)
const DT: float = 1.0 / 60.0


func _profile() -> AIProfile:
	return load("res://content/data/ai/observer.tres") as AIProfile


## Persegue por 5 s vendo o jogador em SEEN_AT e depois perde a visão. Devolve o tempo do último tick.
func _chase_then_lose(brain: EnemyBrain, world: FakeBrainWorld) -> float:
	var t: float = 0.0
	for _tick: int in range(300):
		t += DT
		brain.tick(DT, AITestSupport.sight(0.75, SEEN_AT, t), world)
	return t


func test_lost_contact_com_ultima_posicao_inalcancavel_vai_a_busca_a_partir_de_onde_esta() -> void:
	var world: FakeBrainWorld = AITestSupport.world_with_route()
	world.position = HERE
	world.search_candidates = PackedVector3Array([HERE + Vector3(2.0, 0.0, 0.0), HERE + Vector3(-2.0, 0.0, 0.0)])
	var brain: EnemyBrain = EnemyBrain.new(_profile(), AITestSupport.rng(11))
	var t: float = _chase_then_lose(brain, world)
	assert_eq(brain.state, Enums.EnemyState.CHASE, "pré-condição: CHASE")
	world.unreachable_points = PackedVector3Array([SEEN_AT])
	var voices: Array[StringName] = []
	var entered_search_s: float = -1.0
	var elapsed: float = 0.0
	for _tick: int in range(120):
		elapsed += DT
		t += DT
		var intent: EnemyIntent = brain.tick(DT, AITestSupport.empty_batch(), world)
		if intent.voice_line != &"":
			voices.append(intent.voice_line)
		if entered_search_s < 0.0 and brain.state == Enums.EnemyState.SEARCH:
			entered_search_s = elapsed
	note("SEARCH %.3f s depois de perder a visão; falas %s; centro da busca %s" % [entered_search_s, str(voices), str(world.last_search_center)])
	assert_eq(brain.state, Enums.EnemyState.SEARCH, "última posição vista inalcançável: busca")
	assert_true(absf(entered_search_s - EnemyBrain.LOST_CONTACT_NO_SIGHT_S) <= 0.05,
		"vai a SEARCH no mesmo tick em que perde o contato (%.3f s)" % entered_search_s)
	assert_true(world.last_search_center.distance_to(HERE) <= 0.001, "a busca é em volta da posição atual")
	assert_true(voices.has(EnemyBrain.VOICE_SEARCH), "fala de busca na transição")


func test_lost_contact_com_ultima_posicao_alcancavel_continua_indo_ate_ela() -> void:
	var world: FakeBrainWorld = AITestSupport.world_with_route()
	world.position = HERE
	var brain: EnemyBrain = EnemyBrain.new(_profile(), AITestSupport.rng(12))
	var t: float = _chase_then_lose(brain, world)
	var last: EnemyIntent = null
	for _tick: int in range(120):
		t += DT
		last = brain.tick(DT, AITestSupport.empty_batch(), world)
	assert_eq(brain.state, Enums.EnemyState.LOST_CONTACT, "controle: alcançável, continua em LOST_CONTACT")
	assert_true(last.move_target.distance_to(SEEN_AT) <= 0.001, "e vai à última posição vista")


func test_busca_pula_ponto_que_ficou_inalcancavel_e_para_sem_nenhum() -> void:
	var world: FakeBrainWorld = AITestSupport.world_with_route()
	world.position = HERE
	var a: Vector3 = HERE + Vector3(3.0, 0.0, 0.0)
	var b: Vector3 = HERE + Vector3(-3.0, 0.0, 0.0)
	var c: Vector3 = HERE + Vector3(0.0, 0.0, 3.0)
	world.search_candidates = PackedVector3Array([a, b, c])
	var brain: EnemyBrain = EnemyBrain.new(_profile(), AITestSupport.rng(13))
	var t: float = _chase_then_lose(brain, world)
	world.unreachable_points = PackedVector3Array([SEEN_AT])
	var intent: EnemyIntent = null
	for _tick: int in range(120):
		t += DT
		intent = brain.tick(DT, AITestSupport.empty_batch(), world)
	assert_eq(brain.state, Enums.EnemyState.SEARCH, "pré-condição: SEARCH")
	var first: Vector3 = intent.move_target
	assert_true(first.distance_to(a) < 0.01 or first.distance_to(b) < 0.01 or first.distance_to(c) < 0.01,
		"pré-condição: vai a um dos pontos de busca (%s)" % str(first))
	world.unreachable_points = PackedVector3Array([SEEN_AT, first])
	t += DT
	intent = brain.tick(DT, AITestSupport.empty_batch(), world)
	assert_true(intent.move_target.distance_to(first) > 0.5, "o ponto que ficou inalcançável é pulado (%s)" % str(intent.move_target))
	assert_true(intent.move_speed > 0.0, "e segue para outro ponto")
	world.unreachable_points = PackedVector3Array([SEEN_AT, a, b, c])
	t += DT
	intent = brain.tick(DT, AITestSupport.empty_batch(), world)
	assert_eq(intent.move_speed, 0.0, "nenhum ponto alcançável: fica parado")
	assert_eq(brain.state, Enums.EnemyState.SEARCH, "e continua em SEARCH até o fim do tempo de busca")
