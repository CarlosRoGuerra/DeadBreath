extends TestCase
## F4-011 (QA Engineer), verificação independente das correções do Director no working tree (BUG-017 a BUG-021).
## Tenta quebrar cada correção: objeto no arco de outra porta, obstáculo sem porta (isolado), oscilação do link suspenso,
## rastejar a 2,0, 2,4 e 2,7 m (isolado, com e sem luz), som de porta aberta pelo inimigo (fonte, sensor dele e monitor do
## jogador), pausa durante a captura. Asserções dos defeitos afirmam o comportamento CORRIGIDO; o que falhar vira REABERTO.

const Fx := preload("res://tests/integration/enemy/fixtures/enemy_test_world.gd")
const Mundo := preload("res://tests/integration/qa/fixtures/f4011_mundo.gd")
const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const SETTLE_FRAMES: int = 12
const SECOND: int = 60
const SPOT_COZINHA: Vector3 = Vector3(9.0, 0.0, -4.5)
const HALL_SPOT: Vector3 = Vector3(16.0, 0.0, -1.0)
const DOOR_HALL_QUINTAL_CENTRE: Vector3 = Vector3(20.0, 0.0, -1.2)
## Arco de door_hall_quintal (dobradiça em (20; −1,65); painel de 0,9 m abre para o quintal): 45°.
const ARC_HALL_QUINTAL: Vector3 = Vector3(20.35, 0.1, -1.30)
const HALL_X_LIMIT: float = 19.0


func _load_level() -> Node:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var root: Node = packed.instantiate()
	add_child(root)
	var screen: CaptureScreen = root.get_node("CaptureScreen") as CaptureScreen
	screen.restart_callable = func() -> void: pass
	await wait_physics_frames(SETTLE_FRAMES)
	return root


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Observa o Observer por `frames` quadros: maior parada (sem sair 0,5 m), trocas de `enabled` do link, entradas a 2,5 m
## do centro da porta e se passou para o hall.
func _watch(observer: EnemyController, link: NavigationLink3D, centre: Vector3, frames: int) -> Dictionary:
	var anchor: Vector3 = observer.global_position
	var still: int = 0
	var worst: int = 0
	var toggles: int = 0
	var entries: int = 0
	var last_enabled: bool = link.enabled
	var was_near: bool = false
	var passed: bool = false
	for _frame: int in range(frames):
		await wait_physics_frames(1)
		if link.enabled != last_enabled:
			toggles += 1
			last_enabled = link.enabled
		var p: Vector3 = observer.global_position
		if p.x < HALL_X_LIMIT:
			passed = true
		if _flat(p, anchor) > 0.5:
			anchor = p
			still = 0
		else:
			still += 1
			worst = maxi(worst, still)
		var near: bool = _flat(p, centre) < 2.5
		if near and not was_near:
			entries += 1
		was_near = near
	return {"worst_stall_s": float(worst) / SECOND, "toggles": toggles, "entries": entries, "passed": passed,
		"final": Mundo.state_name(observer.get_state())}


func test_a_objeto_no_arco_de_outra_porta_nao_prende_o_observer_para_sempre() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var link: NavigationLink3D = root.find_child("NavLink_door_hall_quintal", true, false) as NavigationLink3D
	player.teleport_to(SPOT_COZINHA)
	var blocker: StaticBody3D = StaticBody3D.new()
	blocker.collision_layer = 2
	blocker.collision_mask = 0
	blocker.position = ARC_HALL_QUINTAL
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.2, 0.2, 0.2)
	shape.shape = box
	blocker.add_child(shape)
	root.add_child(blocker)
	var stats: Dictionary = await _watch(observer, link, DOOR_HALL_QUINTAL_CENTRE, 120 * SECOND)
	note("objeto no arco de door_hall_quintal (outra porta), 120 s: %s" % str(stats))
	# Director, depois da correção (D4-11): o link suspenso só volta com a porta destravada. Com o objeto no arco, ele
	# fica desligado e o Observer não volta ao arco. A parada longa que sobra é o Observer no ponto 00: com o quintal
	# fechado, é o único ponto alcançável e ele fica nele (D4-09), sem forçar a porta.
	assert_false(bool(stats["passed"]), "com o objeto no arco, o Observer não atravessa para o hall")
	assert_true(int(stats["toggles"]) >= 1, "pré-condição: o link é suspenso (%d trocas)" % int(stats["toggles"]))
	assert_true(int(stats["toggles"]) <= 2,
		"BUG-017 corrigido: sem oscilação do link (%d trocas em 120 s)" % int(stats["toggles"]))
	assert_false(link.enabled, "com a porta travada, o link continua desligado")
	assert_true(int(stats["entries"]) <= 2,
		"BUG-017 corrigido: o Observer não volta ao arco a cada ciclo (%d entradas a 2,5 m da porta)" % int(stats["entries"]))
	await release_and_flush(root)


func _world_with_observer(route: PackedVector3Array) -> Dictionary:
	var world: Node3D = add_isolated_world()
	Fx.navigation_floor(world, 40.0)
	Fx.add_route(world, &"observer", route)
	var enemy: EnemyController = Fx.spawn_observer(world, Vector3.ZERO)
	await wait_physics_frames(8)
	return {"world": world, "enemy": enemy}


func test_b_obstaculo_no_meio_da_rota_sem_porta_nao_prende_o_observer() -> void:
	# Isolado: sem porta por perto, a suspensão de link não se aplica. Obstáculo na linha reta até o ponto de patrulha.
	var parts: Dictionary = await _world_with_observer(PackedVector3Array([Vector3(0.0, 0.0, 8.0)]))
	var world: Node3D = parts["world"] as Node3D
	var enemy: EnemyController = parts["enemy"] as EnemyController
	Mundo.add_box(world, Vector3(0.0, 0.4, 4.0), Vector3(1.0, 0.8, 0.5), Mundo.LAYER_WORLD_DYNAMIC)
	await wait_physics_frames(2)
	var anchor: Vector3 = enemy.global_position
	var still: int = 0
	var worst: int = 0
	var arrived: bool = false
	for _frame: int in range(60 * SECOND):
		await wait_physics_frames(1)
		var p: Vector3 = enemy.global_position
		if _flat(p, Vector3(0.0, 0.0, 8.0)) <= 1.0:
			# Director (D4-11): a medição para na chegada; depois dela o Observer fica no único ponto da rota.
			arrived = true
			break
		if _flat(p, anchor) > 0.5:
			anchor = p
			still = 0
		else:
			still += 1
			worst = maxi(worst, still)
	note("obstáculo de 1 m no meio da rota (sem porta), 60 s: chegou ao ponto: %s; maior parada %.1f s; posição final %s; estado %s" % [
		str(arrived), float(worst) / SECOND, str(enemy.global_position), Mundo.state_name(enemy.get_state())])
	# Director, depois da correção do BUG-023 (D4-11): preso, o Observer desvia para o lado e contorna o obstáculo.
	assert_true(arrived, "BUG-023 corrigido (isolado): o Observer contorna o obstáculo e chega ao ponto")
	assert_true(float(worst) / SECOND < 9.0,
		"BUG-023 corrigido (isolado): parada máxima de %.1f s antes de chegar (esperado: menos de 9 s)" % (float(worst) / SECOND))


func _crawl_chase(distance: float, exposure: float, seconds: float, stance: Enums.Stance = Enums.Stance.CRAWL) -> Dictionary:
	var parts: Dictionary = await _world_with_observer(PackedVector3Array([Vector3.ZERO]))
	var world: Node3D = parts["world"] as Node3D
	var enemy: EnemyController = parts["enemy"] as EnemyController
	var target: PerceivableTarget = Mundo.add_target_at_eye_height(world, Vector3(0.0, 0.0, -distance), exposure)
	target.set_stance(stance)
	var chase_frame: int = -1
	var chase_distance: float = -1.0
	var frames: int = int(seconds * SECOND)
	for frame: int in range(frames):
		await wait_physics_frames(1)
		if enemy.get_state() == Enums.EnemyState.CHASE:
			chase_frame = frame
			chase_distance = _flat(enemy.global_position, target.global_position)
			break
	return {"chase_s": float(chase_frame) / SECOND if chase_frame >= 0 else -1.0, "distance": chase_distance}


func test_c_rastejando_colado_e_iluminado_e_confirmado_longe_nao_confirma_parado() -> void:
	var near: Dictionary = await _crawl_chase(2.4, 1.0, 6.0)
	var far: Dictionary = await _crawl_chase(2.7, 1.0, 8.0)
	var dark_near: Dictionary = await _crawl_chase(2.0, 0.0, 25.0)
	note("rastejando, iluminado, 2,4 m: %s" % str(near))
	note("rastejando, iluminado, 2,7 m: %s" % str(far))
	note("rastejando, no escuro, 2,0 m: %s" % str(dark_near))
	assert_true(float(near["chase_s"]) > 0.0 and float(near["chase_s"]) <= 3.0,
		"rastejando colado e iluminado (2,4 m) é confirmado em até 3 s")
	if float(far["chase_s"]) > 0.0:
		assert_true(float(far["distance"]) <= 2.5 + 0.3,
			"rastejando a 2,7 m, só há CHASE depois de o Observer chegar a até 2,5 m (%.2f m)" % float(far["distance"]))
	assert_true(float(dark_near["chase_s"]) < 0.0 or float(dark_near["distance"]) <= 1.5 + 0.3,
		"no escuro, rastejando, a confirmação só acontece depois de o Observer chegar a até 1,5 m (%.2f m)" % float(dark_near["distance"]))
	# Consequência da regra nova (observação): agachado no escuro, de frente, a 1,0 m, também confirma (0,6 · 0,6 = 0,36 ≥ 0,2).
	var crouch_close: Dictionary = await _crawl_chase(1.0, 0.0, 6.0, Enums.Stance.CROUCH)
	note("agachado, no escuro, de frente a 1,0 m (consequência de BUG-018): %s" % str(crouch_close))


func test_d_porta_aberta_pelo_inimigo_sai_com_fonte_dele_e_nao_volta_ao_sensor_dele() -> void:
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var world: AcousticWorld = get_tree().get_first_node_in_group(AcousticWorld.GROUP) as AcousticWorld
	var hall_door: Door = root.find_child("door_hall_quintal", true, false) as Door
	player.teleport_to(HALL_SPOT)
	var flags: Dictionary = {"door_sources": [], "monitor_heard_after_open": -1, "heard_during": 0, "open_frame": -1}
	var on_resolved: Callable = func(event: NoiseEvent, _result: PropagationResult) -> void:
		if event.category == Enums.NoiseCategory.DOOR:
			(flags["door_sources"] as Array).append(str(event.source_id))
	var on_opened: Callable = func(actor: Node) -> void:
		if actor == observer and int(flags["open_frame"]) < 0:
			flags["open_frame"] = -2
	world.noise_resolved_for_player.connect(on_resolved)
	hall_door.interacted.connect(on_opened)
	var monitor: PlayerThreatMonitor = player.get_threat_monitor()
	var frame_of_open: int = -1
	for frame: int in range(30 * SECOND):
		await wait_physics_frames(1)
		if int(flags["open_frame"]) == -2:
			flags["open_frame"] = frame
			frame_of_open = frame
		if frame_of_open >= 0 and frame <= frame_of_open + 6:
			# O som sai no quadro da abertura e chega ao monitor no flush seguinte: mede-se a janela de 6 quadros.
			var recent: Array = monitor.to_dict()["recent_enemy_heard"] as Array
			flags["monitor_heard_after_open"] = maxi(int(flags["monitor_heard_after_open"]), recent.size())
			var batch: PerceptBatch = observer.last_batch()
			if batch != null:
				flags["heard_during"] = int(flags["heard_during"]) + batch.heard.size()
		if frame_of_open >= 0 and frame > frame_of_open + 6:
			break
	world.noise_resolved_for_player.disconnect(on_resolved)
	hall_door.interacted.disconnect(on_opened)
	var sources: Array = flags["door_sources"] as Array
	note("porta aberta pelo Observer: fontes dos ruídos de porta ouvidos pelo jogador %s; sons no sensor do Observer nos 6 quadros seguintes %d; eventos de inimigo na memória do monitor logo depois %d" % [
		str(sources), int(flags["heard_during"]), int(flags["monitor_heard_after_open"])])
	assert_true(frame_of_open >= 0, "pré-condição: o Observer abre a porta quintal-hall")
	assert_true(sources.has("enemy_observer"), "o ruído da porta aberta pelo inimigo sai com a fonte dele")
	assert_eq(int(flags["heard_during"]), 0, "o sensor do próprio Observer não ouve a porta que ele abriu")
	assert_true(int(flags["monitor_heard_after_open"]) >= 1, "o monitor do jogador recebe a porta do inimigo como som de inimigo")
	await release_and_flush(root)


func test_e_pausa_na_captura_congela_a_contagem_e_o_reinicio_vem_depois() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var root: Node = packed.instantiate()
	add_child(root)
	var screen: CaptureScreen = root.get_node("CaptureScreen") as CaptureScreen
	var restarts: Array = [0]
	screen.restart_callable = func() -> void: restarts[0] = int(restarts[0]) + 1
	await wait_physics_frames(SETTLE_FRAMES)
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var forward: Vector3 = -observer.global_transform.basis.z
	forward.y = 0.0
	player.teleport_to(observer.global_position + forward.normalized() * 1.4)
	var captured: Array = [0]
	var on_capture: Callable = func(_id: StringName) -> void: captured[0] = int(captured[0]) + 1
	EventBus.player_captured.connect(on_capture)
	var frames: int = 0
	while int(captured[0]) == 0 and frames < 600:
		await wait_physics_frames(1)
		frames += 1
	await wait_physics_frames(SECOND)
	var before_pause: float = screen.get_fade_alpha()
	get_tree().paused = true
	await wait_physics_frames(3 * SECOND)
	var in_pause: int = int(restarts[0])
	var alpha_paused: float = screen.get_fade_alpha()
	get_tree().paused = false
	var after: int = 0
	for _frame: int in range(4 * SECOND):
		await wait_physics_frames(1)
		if int(restarts[0]) > 0:
			after = _frame + 1
			break
	EventBus.player_captured.disconnect(on_capture)
	note("captura: fade antes da pausa %.2f; durante 3 s de pausa: fade %.2f, reinícios %d; após despausar, reinício em %d quadros; capturas %d" % [
		before_pause, alpha_paused, in_pause, after, int(captured[0])])
	assert_eq(int(captured[0]), 1, "pré-condição: uma captura")
	assert_eq(in_pause, 0, "nenhum reinício com o jogo pausado")
	assert_true(int(restarts[0]) == 1 and after > 0, "após despausar, o reinício acontece uma vez")
	assert_false(get_tree().paused, "o teste devolve o jogo despausado")
	await release_and_flush(root)


func test_g_obstaculo_no_quintal_sem_porta_por_perto_nao_prende_o_observer_na_sandbox() -> void:
	# Sandbox real: um bloco de 0,5 m entre o surgimento (23; −1) e o ponto de patrulha 00 (21; −2). Nenhum link de porta
	# fica a 2,5 m do Observer parado, então a suspensão de link não se aplica.
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	player.teleport_to(SPOT_COZINHA)
	var blocker: StaticBody3D = StaticBody3D.new()
	blocker.collision_layer = 2
	blocker.collision_mask = 0
	blocker.position = Vector3(22.0, 0.4, -1.5)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.5, 0.8, 0.5)
	shape.shape = box
	blocker.add_child(shape)
	root.add_child(blocker)
	var start: Vector3 = observer.global_position
	var anchor: Vector3 = start
	var still: int = 0
	var worst: int = 0
	var moved: float = 0.0
	for _frame: int in range(60 * SECOND):
		await wait_physics_frames(1)
		var p: Vector3 = observer.global_position
		moved = maxf(moved, _flat(p, start))
		if moved >= 2.0:
			# Director (D4-11): a medição para quando o Observer passou do bloco (2 m do surgimento). Depois disso a
			# patrulha segue e pode terminar em CHASE parado no jogador (o reinício da captura está desligado).
			break
		if _flat(p, anchor) > 0.5:
			anchor = p
			still = 0
		else:
			still += 1
			worst = maxi(worst, still)
	note("bloco no caminho do surgimento ao ponto 00 (sandbox), 60 s: afastou-se no máximo %.2f m do surgimento; maior parada %.1f s; estado %s" % [
		moved, float(worst) / SECOND, Mundo.state_name(observer.get_state())])
	# Director, depois da correção do BUG-023 (D4-11), na sandbox real: o Observer contorna o bloco e segue.
	assert_true(moved >= 2.0 and float(worst) / SECOND < 9.0,
		"BUG-023 corrigido (sandbox): o Observer passa do bloco (afastou-se %.2f m; parada máxima %.1f s; esperado: menos de 9 s)" % [moved, float(worst) / SECOND])
	await release_and_flush(root)


func test_h_patrulha_natural_do_surgimento_ao_ponto_01_passa_a_escada_do_hall() -> void:
	# Sem estímulo, jogador longe e silencioso: o Observer vai do surgimento ao ponto 01 (16; −0,5), passando o hall, onde
	# há a escada do mezanino (Degrau_*). Mede se chega e qual colisão o segura.
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	player.teleport_to(SPOT_COZINHA)
	var target: Vector3 = Vector3(16.0, 0.0, -0.5)
	var arrived: bool = false
	var anchor: Vector3 = observer.global_position
	var still: int = 0
	var worst: int = 0
	var blockers: Dictionary = {}
	for _frame: int in range(40 * SECOND):
		await wait_physics_frames(1)
		var p: Vector3 = observer.global_position
		if _flat(p, target) <= 1.0:
			arrived = true
			break
		if _flat(p, anchor) > 0.5:
			anchor = p
			still = 0
		else:
			still += 1
			worst = maxi(worst, still)
		if observer.get_slide_collision_count() > 0:
			var collider: Node = observer.get_slide_collision(observer.get_slide_collision_count() - 1).get_collider() as Node
			if collider != null:
				blockers[collider.name] = int(blockers.get(collider.name, 0)) + 1
	note("patrulha natural do surgimento ao ponto 01 (sem estímulo): chegou %s; maior parada %.1f s; colisões que seguraram: %s; posição %s; estado %s" % [
		str(arrived), float(worst) / SECOND, str(blockers), str(observer.global_position), Mundo.state_name(observer.get_state())])
	assert_true(arrived, "a patrulha natural chega ao ponto 01 sem estímulo em 40 s (parada máxima %.1f s)" % (float(worst) / SECOND))
	await release_and_flush(root)


func test_i_investigacao_a_partir_do_canto_do_degrau_do_hall_prende_o_observer() -> void:
	# Reprodução determinística do que o playtest mostrou: o Observer parado no canto do Degrau_01 (17,9; −0,95) recebe um
	# impacto de 75 dB no corredor (INVESTIGATE). Mede se chega ao destino ou fica preso no degrau.
	var root: Node = await _load_level()
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	player.teleport_to(SPOT_COZINHA)
	var initial: EnemyInitialState = EnemyInitialState.new()
	initial.spawn_position = Vector3(17.9, 0.0, -0.95)
	observer.reset_to(initial)
	await wait_physics_frames(2 * SECOND)
	var emitter: NoiseEmitter = NoiseEmitter.new()
	emitter.source_id = &"objeto_teste"
	emitter.position = Vector3(12.0, 0.0, -0.6)
	root.add_child(emitter)
	await wait_physics_frames(2)
	emitter.emit_noise(Enums.NoiseCategory.OBJECT_IMPACT, 75.0, 0.0, &"impact_test")
	var target: Vector3 = Vector3(12.0, 0.0, -0.6)
	var arrived: bool = false
	var anchor: Vector3 = observer.global_position
	var still: int = 0
	var worst: int = 0
	var blocker: String = "-"
	var states: Dictionary = {}
	for _frame: int in range(40 * SECOND):
		await wait_physics_frames(1)
		var key: int = observer.get_state()
		states[key] = int(states.get(key, 0)) + 1
		var p: Vector3 = observer.global_position
		if _flat(p, target) <= 3.0:
			arrived = true
			break
		if _flat(p, anchor) > 0.5:
			anchor = p
			still = 0
		else:
			still += 1
			worst = maxi(worst, still)
		if observer.get_slide_collision_count() > 0:
			var collider: Node = observer.get_slide_collision(observer.get_slide_collision_count() - 1).get_collider() as Node
			if collider != null:
				blocker = str(collider.name)
	note("investigação a partir do canto do degrau (impacto no corredor): chegou a 3 m do impacto %s; maior parada %.1f s; colisão final %s; estados %s; posição %s" % [
		str(arrived), float(worst) / SECOND, blocker, Mundo.describe_states(states), str(observer.global_position)])
	# Director, depois da correção do BUG-024 (D4-11): o corpo sobe degrau de até 0,3 m e não para no Degrau_01.
	# Observação: com a correção o Observer sai do canto nos 2 s de espera, e a pista do impacto (estimada fora da
	# parede do corredor) é inalcançável: vai a SEARCH pela D4-08. A subida do degrau tem teste próprio em
	# tests/property/enemy/test_enemy_travamento.gd.
	assert_true(float(worst) / SECOND < 9.0,
		"BUG-024 corrigido: o Observer não fica preso no degrau (parada %.1f s; chegou %s; esperado: menos de 9 s)" % [float(worst) / SECOND, str(arrived)])
	await release_and_flush(root)


func test_f_porta_aberta_pelo_jogador_sai_com_a_fonte_da_porta() -> void:
	var root: Node = await _load_level()
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var world: AcousticWorld = get_tree().get_first_node_in_group(AcousticWorld.GROUP) as AcousticWorld
	var sources: Array = []
	var on_resolved: Callable = func(event: NoiseEvent, _result: PropagationResult) -> void:
		if event.category == Enums.NoiseCategory.DOOR:
			sources.append(str(event.source_id))
	world.noise_resolved_for_player.connect(on_resolved)
	player.teleport_to(SPOT_COZINHA)
	var door: Door = root.find_child("door_sala_cozinha", true, false) as Door
	var context: InteractionContext = InteractionContext.new()
	context.actor = player
	context.held = false
	door.interact(context)
	await wait_physics_frames(SECOND)
	world.noise_resolved_for_player.disconnect(on_resolved)
	note("porta aberta pelo jogador: fontes dos ruídos de porta %s" % str(sources))
	assert_true(sources.has("door_sala_cozinha"), "o ruído da porta aberta pelo jogador sai com a fonte da porta (F3)")
	assert_false(sources.has("player"), "o jogador não vira fonte de som de porta")
	await release_and_flush(root)
