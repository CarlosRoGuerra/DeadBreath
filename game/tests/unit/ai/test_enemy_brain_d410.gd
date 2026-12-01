extends TestCase
## D4-10 (BUG-018, QA F4-011; correção do Director): até 2,5 m, a visibilidade mínima para confirmar cai para 0,2.
## Rastejando colado no inimigo (0,35 · luz mínima de perto 0,6 = 0,21), ele confirma e persegue; longe, rastejar
## continua só levantando suspeita.

const DT: float = 1.0 / 60.0


func _profile() -> AIProfile:
	return load("res://content/data/ai/observer.tres") as AIProfile


func _chase_after(visibility: float, at: Vector3, seconds: float) -> float:
	var world: FakeBrainWorld = AITestSupport.world_with_route()
	var brain: EnemyBrain = EnemyBrain.new(_profile(), AITestSupport.rng(21))
	var t: float = 0.0
	while t < seconds:
		t += DT
		brain.tick(DT, AITestSupport.sight(visibility, at, t), world)
		if brain.state == Enums.EnemyState.CHASE:
			return t
	return -1.0


func test_rastejando_a_1_m_no_escuro_confirma() -> void:
	# 0,6 de confirmação a 0,21 de visibilidade = 2,86 s.
	var t: float = _chase_after(0.21, Vector3(0.0, 0.0, -1.0), 6.0)
	assert_true(t > 2.8 and t < 2.95, "rastejando a 1 m, visibilidade 0,21: CHASE em ~2,86 s (%.3f)" % t)


func test_rastejando_a_4_m_iluminado_nao_confirma() -> void:
	var t: float = _chase_after(0.35, Vector3(0.0, 0.0, -4.0), 10.0)
	assert_eq(t, -1.0, "a 4 m, 0,35 está abaixo do mínimo de longe (0,4): sem CHASE")


func test_limite_de_perto_e_2_5_m() -> void:
	assert_true(_chase_after(0.25, Vector3(0.0, 0.0, -2.4), 6.0) > 0.0, "a 2,4 m, 0,25 confirma")
	assert_eq(_chase_after(0.25, Vector3(0.0, 0.0, -2.7), 6.0), -1.0, "a 2,7 m, 0,25 não confirma")
