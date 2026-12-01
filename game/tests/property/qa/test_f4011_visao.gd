extends TestCase
## F4-011 (QA Engineer, validação independente da Fase 4): tentativas de quebrar a visão da IA. Mundo isolado com navmesh,
## o Observer de produção (observer.tscn) parado na origem (rota de um ponto: o próprio spawn) e alvos de teste com um
## ponto de amostra à altura dos olhos. Cobre: esconderijo atrás de vision_occluder e de objeto móvel; limite do cone de
## 55°; postura (agachado confirma, rastejando não); exposição 0,15 e os limiares exatos 0,47 e 0,49 a 8 m em pé.
## Os testes de comportamento documentam o que o jogo faz hoje. Os defeitos viram BUG em BUG_REPORTS.md (ver F4-011).

const Fx := preload("res://tests/integration/enemy/fixtures/enemy_test_world.gd")
const Mundo := preload("res://tests/integration/qa/fixtures/f4011_mundo.gd")
const SETTLE_FRAMES: int = 8
const OBSERVER_AT: Vector3 = Vector3.ZERO
const DIST_8_M: float = 8.0
const DIST_CRAWL_M: float = 1.5
const DIST_CROUCH_M: float = 3.0
const SECOND_FRAMES: int = 60


## Mundo isolado com navmesh e um Observer parado na origem, olhando para −Z.
func _stationary_observer() -> Dictionary:
	var world: Node3D = add_isolated_world()
	Fx.navigation_floor(world, 40.0)
	Fx.add_route(world, &"observer", PackedVector3Array([OBSERVER_AT]))
	var enemy: EnemyController = Fx.spawn_observer(world, OBSERVER_AT)
	await wait_physics_frames(SETTLE_FRAMES)
	return {"world": world, "enemy": enemy}


## Roda `frames` quadros de física e conta os estados do Observer.
func _run_states(enemy: EnemyController, frames: int) -> Dictionary:
	var seen: Dictionary = {}
	for _frame: int in range(frames):
		await wait_physics_frames(1)
		var key: int = enemy.get_state()
		seen[key] = int(seen.get(key, 0)) + 1
	return seen


## Roda até CHASE ou até `frames`. Devolve o quadro da primeira entrada em CHASE (−1 se não houve).
func _frames_until_chase(enemy: EnemyController, frames: int) -> int:
	for frame: int in range(frames):
		await wait_physics_frames(1)
		if enemy.get_state() == Enums.EnemyState.CHASE:
			return frame + 1
	return -1


func test_v1_vision_occluder_esconde_o_jogador() -> void:
	var setup: Dictionary = await _stationary_observer()
	var world: Node3D = setup["world"] as Node3D
	var enemy: EnemyController = setup["enemy"] as EnemyController
	var eye: VisionSensor = enemy.get_node("Eye") as VisionSensor
	var target: PerceivableTarget = Mundo.add_target_at_eye_height(world, Vector3(0.0, 0.0, -DIST_8_M), 1.0)
	await wait_physics_frames(2)
	var control: float = eye.evaluate(target).visibility
	Mundo.add_box(world, Vector3(0.0, 1.0, -4.0), Vector3(2.0, 2.0, 0.2), Mundo.LAYER_VISION_OCCLUDER)
	await wait_physics_frames(2)
	var hidden: float = eye.evaluate(target).visibility
	note("vision_occluder a meio caminho: visibilidade sem objeto %.3f, com objeto %.3f" % [control, hidden])
	assert_almost_eq(control, 0.75, 0.001, "controle: a 8 m, em pé, iluminado, linha livre: 0,75 (AI-03)")
	assert_eq(hidden, 0.0, "vision_occluder entre os dois: visibilidade 0")
	var states: Dictionary = await _run_states(enemy, 3 * SECOND_FRAMES)
	note("3 s escondido atrás do vision_occluder: %s" % Mundo.describe_states(states))
	assert_eq(states.size(), 1, "3 s escondido: o Observer não muda de estado")
	assert_true(states.has(Enums.EnemyState.PATROL), "continua em PATROL")


func test_v2_objeto_movel_na_camada_2_tambem_esconde() -> void:
	var setup: Dictionary = await _stationary_observer()
	var world: Node3D = setup["world"] as Node3D
	var enemy: EnemyController = setup["enemy"] as EnemyController
	var eye: VisionSensor = enemy.get_node("Eye") as VisionSensor
	var target: PerceivableTarget = Mundo.add_target_at_eye_height(world, Vector3(0.0, 0.0, -DIST_8_M), 1.0)
	Mundo.add_box(world, Vector3(0.0, 1.0, -4.0), Vector3(1.0, 2.0, 0.3), Mundo.LAYER_WORLD_DYNAMIC)
	await wait_physics_frames(2)
	var hidden: float = eye.evaluate(target).visibility
	note("objeto móvel (camada 2) no caminho: visibilidade %.3f" % hidden)
	assert_eq(hidden, 0.0, "a camada 2 (objetos e painéis de porta) também bloqueia a linha de visão")


func test_v3_cone_de_55_graus_com_o_olho_nivelado() -> void:
	# Fórmula do sensor (DATA §3.2): o cone é o ângulo a partir da frente do olho. Aqui o olho está nivelado, para isolar a
	# fórmula. O efeito da inclinação do olho em patrulha é medido em v3b.
	var setup: Dictionary = await _stationary_observer()
	var world: Node3D = setup["world"] as Node3D
	var enemy: EnemyController = setup["enemy"] as EnemyController
	var eye: VisionSensor = enemy.get_node("Eye") as VisionSensor
	var half: float = enemy.profile.fov_deg * 0.5
	var inside: PerceivableTarget = Mundo.add_target_at_eye_height(world, Mundo.point_at_angle(half - 1.0, 6.0), 1.0)
	var outside: PerceivableTarget = Mundo.add_target_at_eye_height(world, Mundo.point_at_angle(half + 1.0, 6.0), 1.0)
	await wait_physics_frames(2)
	eye.rotation.x = 0.0
	var v_in: float = eye.evaluate(inside).visibility
	var v_out: float = eye.evaluate(outside).visibility
	note("olho nivelado, cone de %.0f°: alvo a %.0f° visibilidade %.3f; alvo a %.0f° visibilidade %.3f" % [
		half * 2.0, half - 1.0, v_in, half + 1.0, v_out])
	assert_true(v_in > 0.5, "a 54° (dentro do cone de 55°): visto, visibilidade %.3f" % v_in)
	assert_eq(v_out, 0.0, "a 56° (fora do cone de 55°): visibilidade 0, mesmo a 6 m e iluminado")


func test_v3b_olho_em_patrulha_olha_para_o_chao_e_estreita_o_cone_documenta_bug() -> void:
	# Documenta BUG-019. Em patrulha, o Observer mira o ponto da rota, que está no chão, e o olho se inclina até
	# PITCH_MAX_DEG (30°) para baixo. O cone de 55° vira um cone inclinado: ao nível dos olhos, o limite horizontal cai de
	# 55° para cerca de 48,5°. Esperado pelo contrato (COMPONENT §7.2: o cone de fov_deg a partir de −Z local do olho):
	# o cone de 55° para todos os ângulos do olho, ou a inclinação não deve afetar a visão.
	var setup: Dictionary = await _stationary_observer()
	var world: Node3D = setup["world"] as Node3D
	var enemy: EnemyController = setup["enemy"] as EnemyController
	var eye: VisionSensor = enemy.get_node("Eye") as VisionSensor
	await wait_physics_frames(SETTLE_FRAMES)
	var pitch_deg: float = rad_to_deg(eye.rotation.x)
	var v_47: float = eye.evaluate(Mundo.add_target_at_eye_height(world, Mundo.point_at_angle(47.0, 6.0), 1.0)).visibility
	var v_52: float = eye.evaluate(Mundo.add_target_at_eye_height(world, Mundo.point_at_angle(52.0, 6.0), 1.0)).visibility
	note("olho em patrulha: inclinação %.1f°; alvo a 47° (ao nível dos olhos) visibilidade %.3f; alvo a 52° visibilidade %.3f" % [
		pitch_deg, v_47, v_52])
	# Director, depois da correção do BUG-019: inclinação máxima de 10°; o cone efetivo volta perto do nominal.
	assert_true(pitch_deg >= -10.5, "em patrulha o olho inclina no máximo 10° (%.1f°)" % pitch_deg)
	assert_true(v_47 > 0.5, "a 47° (dentro do cone nominal de 55°) o Observer em patrulha vê")
	assert_true(v_52 > 0.0, "BUG-019 corrigido: a 52° (dentro do cone de 55°) o Observer em patrulha vê (%.3f)" % v_52)


func test_v4_rastejando_perto_e_iluminado_nao_vai_a_chase() -> void:
	# Visibilidade máxima ao rastejar = 0,35 (postura) · 1 (luz) · 1 (distância) = 0,35 < 0,4 (min_visibility_for_confirm).
	# Nenhuma distância nem luz leva a confirmação, então a perseguição por visão não começa (DATA §3.2 e §3.3).
	var setup: Dictionary = await _stationary_observer()
	var world: Node3D = setup["world"] as Node3D
	var enemy: EnemyController = setup["enemy"] as EnemyController
	var eye: VisionSensor = enemy.get_node("Eye") as VisionSensor
	var target: PerceivableTarget = Mundo.add_target_at_eye_height(world, Mundo.point_at_angle(0.0, DIST_CRAWL_M), 1.0)
	target.set_stance(Enums.Stance.CRAWL)
	await wait_physics_frames(2)
	var vis: float = eye.evaluate(target).visibility
	var states: Dictionary = await _run_states(enemy, 10 * SECOND_FRAMES)
	note("rastejando a 1,5 m, iluminado: visibilidade %.3f; 10 s: %s" % [vis, Mundo.describe_states(states)])
	var expected: float = 0.35 * (1.0 - pow(DIST_CRAWL_M / 16.0, 2.0))
	assert_almost_eq(vis, expected, 0.001, "rastejando, iluminado, a 1,5 m: 0,35 · (1 − (1,5/16)²) = %.4f" % expected)
	assert_true(vis < 0.4, "a visibilidade ao rastejar é menor que 0,4 (o mínimo de longe)")
	# Director, depois da correção do BUG-018 (D4-10): até 2,5 m o mínimo para confirmar é 0,2.
	assert_true(states.has(Enums.EnemyState.CHASE), "BUG-018 corrigido: rastejando colado no Observer, iluminado, ele confirma e persegue")


func test_v5_agachado_iluminado_a_3_m_vai_a_chase() -> void:
	# Controle da v4: a mesma luz e distância menor, agachado (0,6), confirma e leva a CHASE.
	var setup: Dictionary = await _stationary_observer()
	var world: Node3D = setup["world"] as Node3D
	var enemy: EnemyController = setup["enemy"] as EnemyController
	var target: PerceivableTarget = Mundo.add_target_at_eye_height(world, Mundo.point_at_angle(0.0, DIST_CROUCH_M), 1.0)
	target.set_stance(Enums.Stance.CROUCH)
	var frames: int = await _frames_until_chase(enemy, 5 * SECOND_FRAMES)
	note("agachado, iluminado, a 3 m: CHASE em %d quadros (%.2f s)" % [frames, float(frames) / 60.0])
	assert_true(frames > 0, "agachado a 3 m iluminado: CHASE em até 5 s")


func test_v6_limiares_de_exposicao_a_8_m_em_pe() -> void:
	# Fórmula exata (DATA §3.2): vis = 0,75 · (0,1 + 0,9 · e). Limiar de confirmação 0,4 ⇒ e ≥ 0,4815.
	var setup: Dictionary = await _stationary_observer()
	var world: Node3D = setup["world"] as Node3D
	var enemy: EnemyController = setup["enemy"] as EnemyController
	var eye: VisionSensor = enemy.get_node("Eye") as VisionSensor
	var t15: PerceivableTarget = Mundo.add_target_at_eye_height(world, Mundo.point_at_angle(0.0, DIST_8_M), 0.15)
	var t47: PerceivableTarget = Mundo.add_target_at_eye_height(world, Mundo.point_at_angle(10.0, DIST_8_M), 0.47)
	var t49: PerceivableTarget = Mundo.add_target_at_eye_height(world, Mundo.point_at_angle(20.0, DIST_8_M), 0.49)
	await wait_physics_frames(2)
	var v15: float = eye.evaluate(t15).visibility
	var v47: float = eye.evaluate(t47).visibility
	var v49: float = eye.evaluate(t49).visibility
	note("a 8 m em pé: exposição 0,15 → %.4f; 0,47 → %.4f; 0,49 → %.4f (limiar de confirmação 0,40)" % [v15, v47, v49])
	assert_almost_eq(v15, 0.1757, 0.002, "exposição 0,15: 0,75 · 0,235 = 0,176")
	assert_almost_eq(v47, 0.3923, 0.002, "exposição 0,47: 0,392, abaixo de 0,4")
	assert_almost_eq(v49, 0.4058, 0.002, "exposição 0,49: 0,406, acima de 0,4")
	assert_true(v47 < 0.4 and v49 >= 0.4, "o limiar de confirmação a 8 m, em pé, está entre 0,47 e 0,49")


func test_v7_exposicao_015_a_8_m_nao_confirma_de_longe_mas_confirma_de_perto() -> void:
	# A exposição 0,15 não confirma a 8 m (0,176). O piso de 0,6 a até 1,5 m (DATA §3.2) vale mesmo no escuro, então o
	# Observer, ao se aproximar, confirma a perseguição. Mede a que distância entra em CHASE.
	var setup: Dictionary = await _stationary_observer()
	var world: Node3D = setup["world"] as Node3D
	var enemy: EnemyController = setup["enemy"] as EnemyController
	var target: PerceivableTarget = Mundo.add_target_at_eye_height(world, Mundo.point_at_angle(0.0, DIST_8_M), 0.15)
	var frames_to_chase: int = -1
	var distance_at_chase: float = -1.0
	var seen: Dictionary = {}
	for frame: int in range(15 * SECOND_FRAMES):
		await wait_physics_frames(1)
		var key: int = enemy.get_state()
		seen[key] = int(seen.get(key, 0)) + 1
		if key == Enums.EnemyState.CHASE:
			frames_to_chase = frame + 1
			distance_at_chase = Vector2(enemy.global_position.x - target.global_position.x,
				enemy.global_position.z - target.global_position.z).length()
			break
	note("exposição 0,15, alvo parado a 8 m: estados %s; CHASE em %d quadros, a %.2f m do alvo" % [
		Mundo.describe_states(seen), frames_to_chase, distance_at_chase])
	assert_true(frames_to_chase > 0, "com exposição 0,15, o Observer chega e persegue em até 15 s")
	assert_true(distance_at_chase <= 1.6, "a perseguição começa perto (≤ 1,5 m; piso de 0,6): %.2f m" % distance_at_chase)
