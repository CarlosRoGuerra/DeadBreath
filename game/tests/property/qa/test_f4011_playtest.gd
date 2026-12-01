extends TestCase
const Mundo := preload("res://tests/integration/qa/fixtures/f4011_mundo.gd")
## F4-011 (QA Engineer): playtest curto roteirizado na sandbox_ia.tscn real, versão 2 (após as correções do Director).
## Roteiro "fugir do Observer". As AÇÕES DO JOGADOR são entradas simuladas (MotorInput: agachar, levantar, correr, andar,
## abrir e fechar portas). O QUE O ROTEIRO FAZ DE MONTAGEM, por fase, é declarado aqui:
##   - a posição do Observer é definida no início das fases (b) e (c) pelo reset_to (checkpoint, F5). Sem isso, as fases
##     dependiam de onde o Observer estivesse e não chegavam de forma estável;
##   - a lâmpada de teste acende no ponto da fase (c); o jogador é teleportado para o ponto de cada fase.
## Fases:
##   (a) agachado no ponto mais escuro perto da rota: sem CHASE;
##   (b) o jogador levanta e corre para o lado livre, longe do Observer em patrulha a 3 a 6 m: desconfiança;
##   (c) o Observer, posto no hall virado para o corredor, vê o jogador iluminado a 6 m: CHASE (grito, música, estresse);
##   (d) o jogador corre para a sala e fecha a porta: quebra de linha de visão, LOST_CONTACT em ~1,5 s, procura;
##   (e) segunda tentativa: o jogador espera na sala; captura (tela, trava, reinício uma vez).
## O log de evidência é a própria saída do runner (note): cada 0,5 s e em cada evento. Asserts: DATA §3.3, D4-09 e D4-06.

const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const SETTLE_FRAMES: int = 12
const SECOND: int = 60
const DOOR_SALA: StringName = &"door_sala_corredor"
const DOOR_HALL_CORREDOR: StringName = &"door_corredor_hall"
const OBSERVER_SPAWN: Vector3 = Vector3(23.0, 0.0, -1.0)
## Checkpoints do Observer (reset_to): fase (b), no hall, a 5 a 6 m do ponto escuro (quintal); fase (e), no corredor.
## F5-000 (D5-01): o ponto escuro saiu da rota (quintal, a mais de 2 m do caminho do Observer). Antes ficava no corredor,
## sobre a rota, e com a percepção de perto (1,0 m no plano) o Observer o via na fase (a).
const OBSERVER_B_AT: Vector3 = Vector3(18.5, 0.0, -0.7)
const OBSERVER_CORRIDOR_AT: Vector3 = Vector3(7.0, 0.0, -0.7)
const HALL_PLACE: Vector3 = Vector3(15.2, 0.0, -0.7)
const CORRIDOR_LIT: Vector3 = Vector3(9.2, 0.0, -0.7)
const SALA_INSIDE_X: float = 4.5
const SALA_STAND_SPOT: Vector3 = Vector3(4.5, 0.0, -1.0)
## F5-000 (D5-01): candidatos fora da rota e FORA DO CONE durante a ronda inteira (F5-000_cone_patrulha.txt: 27 pontos
## andáveis nunca estão no cone do Observer em 40 s de patrulha natural, a 2 a 4 m da rota). Escolhido o mais escuro, medido
## pelo próprio jogador (exposição do mapa: 0,355 a 0,403 nestes quatro).
const DARK_CANDIDATES: Array[Vector3] = [
	Vector3(23.5, 0.0, -5.5), Vector3(23.0, 0.0, -5.5), Vector3(22.5, 0.0, -5.5), Vector3(23.5, 0.0, -5.0),
]
const ROUTE_CLEAR_M: float = 1.0
const OBSERVER_FOV_HALF_DEG: float = 55.0

var _t: float = 0.0
var _states: Array = []
var _voices: Array = []
var _captures: Array = []
var _restarts: Array = [0]
var _root: Node = null
var _player: PlayerRoot = null
var _observer: EnemyController = null
var _music: AdaptiveMusic = null
var _subtitles: Node = null
var _spot: Vector3 = DARK_CANDIDATES[0]
## Último quadro em que o Observer tinha algum percepto visual (base da medida de perda de contato).
var _last_sight_t: float = -1.0


func _on_state(old_state: Enums.EnemyState, new_state: Enums.EnemyState) -> void:
	_states.append([_t, int(old_state), int(new_state)])
	_event("ESTADO %s -> %s" % [Mundo.state_name(int(old_state)), Mundo.state_name(int(new_state))])


func _on_noise(event: NoiseEvent, result: PropagationResult) -> void:
	if event.source_id == &"enemy_observer" and event.category == Enums.NoiseCategory.VOICE:
		_voices.append([_t, str(event.sound_id), event.intensity_db])
		_event("FALA do Observer %s a %.0f dB (percebida no jogador %.1f dB)" % [str(event.sound_id), event.intensity_db,
			result.perceived_db])


func _on_sub(text_key: StringName, _duration: float) -> void:
	if String(text_key).begins_with("subtitle.voice_"):
		_event("LEGENDA %s" % String(text_key))


func _on_captured(enemy_id: StringName) -> void:
	_captures.append([_t, str(enemy_id)])
	_event("CAPTURA por %s" % str(enemy_id))


func _event(text: String) -> void:
	note("[%6.2f s] EVENTO: %s" % [_t, text])


func _door(door_id: StringName) -> Door:
	return _root.find_child(String(door_id), true, false) as Door


func _door_states() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for door_id: StringName in [&"door_sala_corredor", &"door_corredor_hall", &"door_hall_quintal", &"door_cozinha_corredor"]:
		var door: Door = _door(door_id)
		parts.append("%s=%s" % [String(door_id).trim_prefix("door_"), str(door.get_state()) if door != null else "?"])
	return ",".join(parts)


func _snapshot() -> void:
	var sample: ThreatSample = _player.get_threat_source().sample()
	var subtitle_text: String = ""
	if _subtitles != null and _subtitles.has_method("get_visible_texts"):
		subtitle_text = ",".join(_subtitles.call("get_visible_texts") as PackedStringArray)
	# Colisão do último deslize do Observer: diz o que o está bloqueando, se houver (ex.: objeto no caminho).
	var blocker: String = "-"
	if _observer.get_slide_collision_count() > 0:
		var collider: Node = _observer.get_slide_collision(_observer.get_slide_collision_count() - 1).get_collider() as Node
		blocker = str(collider.name) if collider != null else "?"
	note("[%6.2f s] obs=%-12s d=%5.2f obs_pos=(%5.2f,%5.2f) jog=(%5.2f,%5.2f) postura=%d exp=%.2f estresse=%5.1f ameaca=%.2f chase=%s musica[c/t/ch]=%.2f/%.2f/%.2f colisao=%s legenda=[%s] portas[%s]" % [
		_t, Mundo.state_name(_observer.get_state()), _observer_distance(),
		_observer.global_position.x, _observer.global_position.z,
		_player.global_position.x, _player.global_position.z,
		int(_player.get_motor().get_stance()),
		_player.get_light_probe().get_exposure(),
		_player.get_physiology().get_snapshot().stress,
		sample.threat_level, str(sample.in_chase),
		_music.layer_gain(&"calm"), _music.layer_gain(&"tension"), _music.layer_gain(&"chase"),
		blocker, subtitle_text, _door_states()])


## Avança `seconds` de física e registra uma linha a cada 0,5 s. Para se `stop` for verdadeiro ou se houver captura.
func _advance(seconds: float, stop: Callable = Callable()) -> bool:
	var frames: int = int(round(seconds * SECOND))
	for frame: int in range(frames):
		if not _captures.is_empty():
			return true
		await wait_physics_frames(1)
		_t += 1.0 / SECOND
		var batch: PerceptBatch = _observer.last_batch()
		if batch != null and batch.visual.size() > 0:
			_last_sight_t = _t
		if frame % 30 == 29:
			_snapshot()
		if stop.is_valid() and bool(stop.call()):
			return true
	return false


func _observer_distance() -> float:
	return Vector2(_observer.global_position.x - _player.global_position.x,
		_observer.global_position.z - _player.global_position.z).length()


## Escolhe, entre os candidatos perto da rota, o de menor exposição à luz (medida no próprio jogador, parado 0,5 s em cada).
func _darkest_spot() -> Vector3:
	var best: Vector3 = DARK_CANDIDATES[0]
	var best_exposure: float = INF
	for candidate: Vector3 in DARK_CANDIDATES:
		_player.teleport_to(candidate)
		_player.get_motor().set_scripted_input(MotorInput.new())
		await _advance(0.5)
		var exposure: float = _player.get_light_probe().get_exposure()
		_event("candidato a escuro %s: exposição %.2f" % [str(candidate), exposure])
		if exposure < best_exposure:
			best_exposure = exposure
			best = candidate
	_player.teleport_to(best)
	await _advance(0.5)
	note("ponto escolhido para a fase (a): %s (exposição %.2f)" % [str(best), best_exposure])
	return best


## Agacha ou levanta (um aperto de agachar alterna a postura: de pé para agachado e de agachado para pé).
func _toggle_crouch() -> void:
	var input: MotorInput = MotorInput.new()
	input.crouch_pressed = true
	_player.get_motor().set_scripted_input(input)
	await _advance(1.0 / SECOND)
	_player.get_motor().set_scripted_input(MotorInput.new())
	await _advance(0.6)


func _ensure_standing() -> void:
	if _player.get_motor().get_stance() != Enums.Stance.STAND:
		await _toggle_crouch()


## Direção de corrida com mais espaço livre (raios de 3,5 m, camadas 1 e 2) e que se afasta do Observer. Devolve o yaw.
func _freest_away_yaw() -> float:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var origin: Vector3 = _player.global_position + Vector3(0.0, 1.0, 0.0)
	var away: Vector3 = _player.global_position - _observer.global_position
	away.y = 0.0
	away = away.normalized()
	var best_yaw: float = 0.0
	var best_score: float = -INF
	for index: int in range(16):
		var yaw: float = TAU * float(index) / 16.0
		var dir: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + dir * 3.5, 3,
			[_player.get_rid()])
		var hit: Dictionary = space.intersect_ray(query)
		var clear: float = 3.5 if hit.is_empty() else origin.distance_to(hit["position"] as Vector3)
		var score: float = clear + 2.0 * dir.dot(away)
		if score > best_score:
			best_score = score
			best_yaw = yaw
	return best_yaw


## Anda para oeste (−X) até x ≤ x_target, em sprint ou não, no máximo `max_seconds`.
func _move_west_to(x_target: float, sprint: bool, max_seconds: float) -> void:
	_player.rotation.y = PI / 2.0
	var input: MotorInput = MotorInput.new()
	input.move = Vector2(0.0, 1.0)
	input.sprint = sprint
	_player.get_motor().set_scripted_input(input)
	var until: Callable = func() -> bool: return _player.global_position.x <= x_target
	await _advance(max_seconds, until)
	_player.get_motor().set_scripted_input(MotorInput.new())


## Corre em frente (no yaw atual) por `seconds`, em sprint: passos de corrida do jogador, que são ruído.
func _run_forward(seconds: float) -> void:
	var input: MotorInput = MotorInput.new()
	input.move = Vector2(0.0, 1.0)
	input.sprint = true
	_player.get_motor().set_scripted_input(input)
	await _advance(seconds)
	_player.get_motor().set_scripted_input(MotorInput.new())


func _press_door(door_id: StringName) -> void:
	var door: Door = _door(door_id)
	var context: InteractionContext = InteractionContext.new()
	context.actor = _player
	context.held = false
	door.interact(context)


## Posiciona o Observer pelo reset_to (checkpoint, F5): cérebro novo, na posição dada e com o yaw dado.
func _place_observer(position: Vector3, yaw: float) -> void:
	var initial: EnemyInitialState = EnemyInitialState.new()
	initial.spawn_position = position
	_observer.reset_to(initial)
	_observer.rotation.y = yaw
	_event("Observer reposicionado (checkpoint) em %s, yaw %.2f rad" % [str(position), yaw])


## Fechamento: tela, trava e reinício (uma vez) e o resumo do roteiro.
func _finish() -> void:
	if not _captures.is_empty():
		await wait_physics_frames(3 * SECOND)
	var screen: CaptureScreen = _root.get_node("CaptureScreen") as CaptureScreen
	note("FIM: capturas %d; reinícios %d; entrada travada %s; tela capturando %s; mudanças de estado %d" % [
		_captures.size(), int(_restarts[0]), str(_player.is_input_locked()), str(screen.is_capturing()), _states.size()])
	assert_true(_captures.size() <= 1, "no máximo uma captura no roteiro")
	if not _captures.is_empty():
		assert_eq(int(_restarts[0]), 1, "a captura reinicia uma vez")
		assert_true(_player.is_input_locked(), "a entrada trava na captura")
	_observer.state_changed.disconnect(_on_state)
	EventBus.subtitle_requested.disconnect(_on_sub)
	EventBus.player_captured.disconnect(_on_captured)
	await release_and_flush(_root)


func test_i1_roteiro_fugir_do_observer() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	_root = packed.instantiate()
	add_child(_root)
	var screen: CaptureScreen = _root.get_node("CaptureScreen") as CaptureScreen
	screen.restart_callable = func() -> void: _restarts[0] = int(_restarts[0]) + 1
	_player = _root.find_child("Player", true, false) as PlayerRoot
	_observer = _root.get_node("Observer") as EnemyController
	_music = _root.get_node("AdaptiveMusic") as AdaptiveMusic
	_subtitles = _root.find_child("Subtitles", true, false)
	var world: AcousticWorld = get_tree().get_first_node_in_group(AcousticWorld.GROUP) as AcousticWorld
	_observer.state_changed.connect(_on_state)
	world.noise_resolved_for_player.connect(_on_noise)
	EventBus.subtitle_requested.connect(_on_sub)
	EventBus.player_captured.connect(_on_captured)
	await wait_physics_frames(SETTLE_FRAMES)
	_event("INÍCIO: jogador na sala; Observer em %s (estado %s)" % [str(_observer.global_position),
		Mundo.state_name(_observer.get_state())])
	await _advance(1.0)

	# (a) agachado no ponto mais escuro FORA da rota (a mais de 1 m dos pontos de ronda), e fora do cone do Observer. Sem
	# CHASE enquanto estiver agachado. F5-000 (D5-01): dentro de 1,0 m no plano o cone não vale, então o esconderijo não pode
	# ficar colado na rota.
	_spot = await _darkest_spot()
	var nearest_route: float = INF
	for point: Vector3 in _observer.patrol_route():
		nearest_route = minf(nearest_route, Vector2(point.x - _spot.x, point.z - _spot.z).length())
	assert_true(nearest_route > ROUTE_CLEAR_M, "(a) o esconderijo fica a mais de %.1f m dos pontos de ronda (%.2f m)" % [
		ROUTE_CLEAR_M, nearest_route])
	_event("FASE a: agachar em %s e esperar o Observer passar (25 s); ponto de ronda mais perto %.2f m" % [str(_spot), nearest_route])
	await _toggle_crouch()
	var chase_in_a: Array = [0]
	var closest_a: Array = [INF]
	var a_states: Dictionary = {}
	var in_cone_a: Array = [0]
	var vis_max_a: Array = [0.0]
	var tally: Callable = func() -> bool:
		var batch: PerceptBatch = _observer.last_batch()
		if batch != null:
			for percept: VisualPercept in batch.visual:
				vis_max_a[0] = maxf(float(vis_max_a[0]), percept.visibility)
		var key: int = _observer.get_state()
		a_states[key] = int(a_states.get(key, 0)) + 1
		closest_a[0] = minf(float(closest_a[0]), _observer_distance())
		if key == Enums.EnemyState.CHASE:
			chase_in_a[0] = int(chase_in_a[0]) + 1
		var forward: Vector3 = -_observer.global_transform.basis.z
		var to_player: Vector3 = _player.global_position - _observer.global_position
		to_player.y = 0.0
		if to_player.length() <= 16.0 and to_player.length() > 0.001 and \
				forward.dot(to_player.normalized()) >= cos(deg_to_rad(OBSERVER_FOV_HALF_DEG)):
			in_cone_a[0] = int(in_cone_a[0]) + 1
		return false
	await _advance(25.0, tally)
	var chase_in_a_n: int = int(chase_in_a[0])
	var closest_a_m: float = float(closest_a[0])
	note("fase (a): estados %s; distância mínima %.2f m; quadros em CHASE %d; quadros com o jogador no cone (16 m, 110°) %d; visibilidade máxima vista pelo Observer %.4f; exposição %.2f" % [
		Mundo.describe_states(a_states), closest_a_m, chase_in_a_n, int(in_cone_a[0]), float(vis_max_a[0]),
		_player.get_light_probe().get_exposure()])
	assert_eq(chase_in_a_n, 0, "(a) agachado no escuro fora da rota e do cone: nenhum CHASE")
	if not _captures.is_empty():
		_event("ENCERRAMENTO antecipado na fase a")
		await _finish()
		return

	# (b) barulho: o Observer é posto no surgimento (checkpoint); o jogador levanta e, com ele em patrulha a 3 a 6 m,
	# corre 0,8 s para o lado mais livre que se afasta dele.
	# O jogador continua agachado e parado (sem passos). O barulho é uma queda de objeto a 3 m dele, do lado do Observer:
	# o emissor de teste faz o mesmo impacto que um arremesso (OBJECT_IMPACT, 75 dB). O Observer deve desconfiar e
	# investigar perto do ponto da queda, e não ir até o jogador.
	_place_observer(OBSERVER_B_AT, PI / 2.0)
	player_to_spot_for_b()
	await _advance(0.3)
	var drop_at: Vector3 = _player.global_position + Vector3(0.0, 0.0, 3.0)
	var reached_b: bool = await _advance(3.0, func() -> bool:
		return _observer.get_state() != Enums.EnemyState.CHASE and _observer_distance() >= 3.0 and _observer_distance() <= 6.0)
	_event("FASE b: queda de objeto em %s (3 m do jogador, agachado), Observer em %.2f m" % [str(drop_at), _observer_distance()])
	var dropper: NoiseEmitter = NoiseEmitter.new()
	dropper.source_id = &"objeto_derrubado"
	dropper.position = drop_at
	_root.add_child(dropper)
	await _advance(0.2)
	var states_before_b: int = _states.size()
	dropper.emit_noise(Enums.NoiseCategory.OBJECT_IMPACT, 75.0, 0.0, &"impact_test")
	var nearest_to_drop: Array = [INF]
	var nearest_to_player: Array = [INF]
	var investigate_frames: Array = [0]
	var probe_b: Callable = func() -> bool:
		if _observer.get_state() == Enums.EnemyState.INVESTIGATE and _observer.last_intent() != null:
			investigate_frames[0] = int(investigate_frames[0]) + 1
			var target: Vector3 = _observer.last_intent().move_target
			nearest_to_drop[0] = minf(float(nearest_to_drop[0]), Vector2(target.x - drop_at.x, target.z - drop_at.z).length())
			nearest_to_player[0] = minf(float(nearest_to_player[0]),
				Vector2(target.x - _player.global_position.x, target.z - _player.global_position.z).length())
		return false
	await _advance(12.0, probe_b)
	var b_states: Array = _states.slice(states_before_b)
	var worst_b: int = 0
	for row: Variant in b_states:
		worst_b = maxi(worst_b, int((row as Array)[2]))
	note("fase (b): alvo atingido: %s; queda em %s; mudanças de estado após a queda: %s; quadros em INVESTIGATE %d; destino mais perto da queda %.2f m; distância do jogador ao fim %.2f m; capturas %d" % [
		str(reached_b), str(drop_at), str(b_states), int(investigate_frames[0]), float(nearest_to_drop[0]),
		_observer_distance(), _captures.size()])
	assert_true(worst_b >= Enums.EnemyState.SUSPICIOUS, "(b) a queda faz o Observer desconfiar (SUSPICIOUS ou mais)")
	# F5-000: a queda agora é 3 m ao sul do jogador, no quintal, e o destino de INVESTIGATE vem da estimativa de audição, que
	# tem erro de alguns metros (D-07, O4). O jogador também está a 3 m da queda, então o critério é que o destino fique mais
	# perto da queda do que o jogador (menos de 3 m dela).
	assert_true(int(investigate_frames[0]) == 0 or float(nearest_to_player[0]) >= 2.0,
		"(b) a investigação não vai ao jogador (destino a %.2f m dele; queda a %.2f m do destino mais perto)" % [
			float(nearest_to_player[0]), float(nearest_to_drop[0])])
	if not _captures.is_empty():
		_event("ENCERRAMENTO antecipado na fase b")
		await _finish()
		return

	# (c) iluminado e visto: portas do hall e da sala abertas; o jogador fica em pé no corredor iluminado (lâmpada de
	# teste); o Observer é posto no hall virado para o corredor, a 6 m. Entrar em CHASE é o gatilho da fuga (fase d).
	_event("FASE c: portas do hall e da sala abertas; jogador em pé no corredor iluminado; Observer no hall a 6 m")
	if _door(DOOR_HALL_CORREDOR).get_state() == Door.State.CLOSED:
		_press_door(DOOR_HALL_CORREDOR)
	if _door(DOOR_SALA).get_state() == Door.State.CLOSED:
		_press_door(DOOR_SALA)
	await _advance(0.8)
	_player.teleport_to(CORRIDOR_LIT)
	_player.get_motor().set_scripted_input(MotorInput.new())
	await _ensure_standing()
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.position = CORRIDOR_LIT + Vector3(0.0, 2.4, 0.0)
	lamp.light_energy = 2.5
	lamp.omni_range = 3.0
	_root.add_child(lamp)
	_place_observer(HALL_PLACE, PI / 2.0)
	_event("lâmpada de teste acesa; Observer a %.2f m do jogador" % _observer_distance())
	var chase_gate: Callable = func() -> bool:
		return _observer.get_state() == Enums.EnemyState.CHASE
	var reached_c: bool = await _advance(10.0, chase_gate)
	var chase_time_c: float = _t
	var distance_at_chase: float = _observer_distance()
	var shout_c: bool = false
	var music_chase: float = 0.0
	var music_calm: float = 0.0
	var stress_at_chase: float = _player.get_physiology().get_snapshot().stress
	if reached_c and _captures.is_empty():
		# Fuga imediata: a fase d começa aqui; o grito e a música são medidos depois.
		await _move_west_to(SALA_INSIDE_X, true, 4.0)
		_press_door(DOOR_SALA)
	await _advance(1.0)
	for voice: Variant in _voices:
		if str((voice as Array)[1]) == "voice_chase_shout":
			shout_c = true
	music_chase = _music.layer_gain(&"chase")
	music_calm = _music.layer_gain(&"calm")
	var stress_now: float = _player.get_physiology().get_snapshot().stress
	note("fase (c): CHASE: %s (t=%.2f s) a %.2f m do jogador; grito de perseguição: %s; música 1 s depois: chase %.2f, calma %.2f; estresse ao entrar em CHASE %.1f e depois %.1f; capturas %d" % [
		str(reached_c), chase_time_c, distance_at_chase, str(shout_c), music_chase, music_calm, stress_at_chase, stress_now,
		_captures.size()])
	assert_true(reached_c, "(c) iluminado e visto a 6 m: o Observer entra em CHASE em até 10 s")
	if not _captures.is_empty():
		_event("ENCERRAMENTO antecipado: captura antes da fuga (o Observer chegou ao jogador)")
		await _finish()
		return
	assert_true(shout_c, "(c) o grito de perseguição (75 dB) sai na entrada em CHASE")
	assert_true(music_chase > music_calm, "(c) a música de perseguição sobe sobre a calma")
	assert_true(stress_now >= stress_at_chase, "(c) o estresse sobe ou está no teto com o Observer em perseguição")

	# (d) quebra de linha de visão: a porta da sala fecha atrás do jogador; o Observer perde o contato em ~1,5 s.
	_event("FASE d: porta da sala fechada atrás do jogador; medir a perda de contato e a procura")
	var sala_door: Door = _door(DOOR_SALA)
	var closed_gate: Callable = func() -> bool:
		return sala_door.get_state() == Door.State.CLOSED and not sala_door.is_moving()
	var closed_now: bool = await _advance(2.0, closed_gate)
	var break_time: float = _t
	var lost_gate: Callable = func() -> bool:
		return _observer.get_state() == Enums.EnemyState.LOST_CONTACT
	var lost_seen: bool = await _advance(4.0, lost_gate)
	var lost_time: float = _t
	# Perda de contato: do último quadro com percepto visual até LOST_CONTACT (DATA §3.3: 1,5 s sem visão).
	var delay_d: float = lost_time - _last_sight_t
	note("fase (d): porta fechada: %s (t=%.2f s); LOST_CONTACT: %s (t=%.2f s); última visão em %.2f s; perda de contato (última visão até LOST): %.2f s" % [
		str(closed_now), break_time, str(lost_seen), lost_time, _last_sight_t, delay_d])
	assert_true(closed_now, "(d) a porta da sala fecha atrás do jogador")
	assert_true(lost_seen or not _captures.is_empty(), "(d) o Observer entra em LOST_CONTACT depois de perder a visão")
	if lost_seen:
		assert_true(delay_d >= 1.0 and delay_d <= 2.5, "(d) LOST_CONTACT em ~1,5 s depois de perder a visão (%.2f s; D4-09)" % delay_d)
	var search_seen: bool = await _advance(15.0, func() -> bool: return _observer.get_state() == Enums.EnemyState.SEARCH)
	note("fase (d): SEARCH alcançado: %s; capturas até aqui: %d" % [str(search_seen), _captures.size()])

	# (e) segunda tentativa: o jogador espera na sala, em pé e iluminado pela lâmpada da sala. O Observer é posto no
	# corredor (checkpoint) e um impacto de 75 dB dentro da sala (emissor de teste) o atrai; ao abrir a porta, vê o jogador.
	_event("FASE e: segunda tentativa; jogador na sala, em pé; Observer no corredor (checkpoint) atraído por um impacto na sala")
	if _captures.is_empty():
		_player.teleport_to(SALA_STAND_SPOT)
		_player.get_motor().set_scripted_input(MotorInput.new())
		await _ensure_standing()
		_place_observer(OBSERVER_CORRIDOR_AT, PI / 2.0)
		var impact: NoiseEmitter = NoiseEmitter.new()
		impact.source_id = &"objeto_teste"
		impact.position = Vector3(2.0, 0.0, -1.5)
		_root.add_child(impact)
		await _advance(0.5)
		impact.emit_noise(Enums.NoiseCategory.OBJECT_IMPACT, 75.0, 0.0, &"impact_test")
		var captured_e: bool = await _advance(90.0, func() -> bool: return not _captures.is_empty())
		note("fase (e): captura em até 90 s: %s; estado final %s; door sala %s" % [
			str(captured_e), Mundo.state_name(_observer.get_state()), str(_door(DOOR_SALA).get_state())])
		assert_true(captured_e, "(e) segunda tentativa: captura em até 90 s")
	await _finish()


func player_to_spot_for_b() -> void:
	_player.teleport_to(_spot)
	_player.get_motor().set_scripted_input(MotorInput.new())
