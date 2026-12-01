extends TestCase
## F4-011 (QA Engineer): áudio das falas do Observer e regressões das fases 1 a 3 que a F4 tocou, na sandbox_ia real.
## Áudio: cada transição com fala sai uma vez (sem repetir por quadro), com 55 dB (fala) ou 75 dB (grito) e legenda
## "[Observador] …" pedida ao EventBus. Regressões: player.tscn com monitor, sonda de luz e alvo; susto por outra fonte
## (sobe o estresse) e som do próprio jogador (não sobe); porta trancada pelo jogador continua trancada.
## Não há escuta: tudo aqui é medido pelos eventos e pelo estresse. A escuta fica com o usuário (ver F4-011_VALIDATION).

const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const SETTLE_FRAMES: int = 12
const SECOND_FRAMES: int = 60
const FRONT_DISTANCE_M: float = 1.4
const CHASE_MAX_FRAMES: int = 600
const VOICE_TALK_DB: float = 55.0
const VOICE_SHOUT_DB: float = 75.0
const VOICE_IDS: Array[StringName] = [&"voice_suspicious", &"voice_investigate", &"voice_chase_shout", &"voice_search"]


func _load_level() -> Dictionary:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var root: Node = packed.instantiate()
	add_child(root)
	var screen: CaptureScreen = root.get_node("CaptureScreen") as CaptureScreen
	screen.restart_callable = func() -> void: pass
	await wait_physics_frames(SETTLE_FRAMES)
	return {"root": root}


func _in_front(observer: EnemyController, distance: float) -> Vector3:
	var forward: Vector3 = -observer.global_transform.basis.z
	forward.y = 0.0
	return observer.global_position + forward.normalized() * distance


func test_h1_falas_saem_uma_vez_por_transicao_com_55_ou_75_db_e_legenda() -> void:
	var setup: Dictionary = await _load_level()
	var root: Node = setup["root"] as Node
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var world: AcousticWorld = get_tree().get_first_node_in_group(AcousticWorld.GROUP) as AcousticWorld
	var transitions: Array = []
	var voices: Array = []
	var subtitles: Array = []
	var on_state: Callable = func(old_state: Enums.EnemyState, new_state: Enums.EnemyState) -> void:
		transitions.append([int(old_state), int(new_state)])
	var on_resolved: Callable = func(event: NoiseEvent, _result: PropagationResult) -> void:
		if event.source_id == &"enemy_observer" and event.category == Enums.NoiseCategory.VOICE:
			voices.append([str(event.sound_id), event.intensity_db])
	var on_subtitle: Callable = func(text_key: StringName, _duration: float) -> void:
		if String(text_key).begins_with("subtitle.voice_"):
			subtitles.append(String(text_key))
	observer.state_changed.connect(on_state)
	world.noise_resolved_for_player.connect(on_resolved)
	EventBus.subtitle_requested.connect(on_subtitle)
	player.teleport_to(_in_front(observer, FRONT_DISTANCE_M))
	var frames: int = 0
	while observer.get_state() != Enums.EnemyState.CHASE and frames < CHASE_MAX_FRAMES:
		await wait_physics_frames(1)
		frames += 1
	await wait_physics_frames(2 * SECOND_FRAMES)
	observer.state_changed.disconnect(on_state)
	world.noise_resolved_for_player.disconnect(on_resolved)
	EventBus.subtitle_requested.disconnect(on_subtitle)
	note("transições: %s" % str(transitions))
	note("falas (sound_id, dB): %s" % str(voices))
	note("legendas pedidas: %s" % str(subtitles))
	assert_true(transitions.size() >= 1, "pré-condição: o Observer muda de estado")
	var voiced_transitions: int = 0
	for index: int in range(transitions.size()):
		var new_state: int = int((transitions[index] as Array)[1])
		if new_state == Enums.EnemyState.SUSPICIOUS or new_state == Enums.EnemyState.INVESTIGATE \
				or new_state == Enums.EnemyState.CHASE or new_state == Enums.EnemyState.SEARCH:
			voiced_transitions += 1
	assert_eq(voices.size(), voiced_transitions, "uma fala por transição que tem fala (nada de repetição por quadro)")
	assert_eq(subtitles.size(), voices.size(), "cada fala pede uma legenda")
	var chase_seen: bool = false
	for voice: Variant in voices:
		var pair: Array = voice as Array
		var sound_id: String = str(pair[0])
		var db: float = float(pair[1])
		assert_true(VOICE_IDS.has(StringName(sound_id)), "fala conhecida: %s" % sound_id)
		if sound_id == "voice_chase_shout":
			chase_seen = true
			assert_almost_eq(db, VOICE_SHOUT_DB, 0.001, "o grito de perseguição sai a 75 dB")
		else:
			assert_almost_eq(db, VOICE_TALK_DB, 0.001, "fala de %s sai a 55 dB" % sound_id)
	assert_true(chase_seen, "a perseguição tem o grito (voice_chase_shout) uma vez")
	for key: String in ["subtitle.voice_suspicious", "subtitle.voice_investigate", "subtitle.voice_chase_shout"]:
		assert_true(subtitles.has(key), "legenda pedida para %s" % key)
	await release_and_flush(root)


func test_g1_player_tscn_tem_monitor_sonda_e_alvo_ligados() -> void:
	var packed: PackedScene = load("res://components/player/player.tscn") as PackedScene
	var player: PlayerRoot = packed.instantiate() as PlayerRoot
	add_child(player)
	await wait_physics_frames(2)
	assert_not_null(player.get_threat_monitor(), "o monitor de ameaça está no player.tscn")
	assert_not_null(player.get_light_probe(), "a sonda de luz do jogador está no player.tscn")
	var target: PerceivableTarget = player.get_perceivable_target()
	assert_not_null(target, "o alvo perceptível está no player.tscn")
	if target != null:
		assert_true(target.is_in_group(&"perceivable"), "o alvo está no grupo perceivable")
		assert_true(target.get_sample_points().size() == 3, "o alvo tem três pontos de amostra (cabeça, tronco e pés)")
	assert_true(player.get_threat_source() == player.get_threat_monitor().get_threat_source(),
		"a fonte de ameaça do jogador é a do monitor (D4-01)")
	player.queue_free()
	await wait_physics_frames(2)


func test_g2_susto_de_outra_fonte_sobe_o_estresse_e_o_proprio_som_nao() -> void:
	var setup: Dictionary = await _load_level()
	var root: Node = setup["root"] as Node
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var world: AcousticWorld = get_tree().get_first_node_in_group(AcousticWorld.GROUP) as AcousticWorld
	var source: NoiseEmitter = NoiseEmitter.new()
	source.source_id = &"object_teste"
	source.position = player.global_position + Vector3(0.0, 1.0, -2.0)
	root.add_child(source)
	var own: NoiseEmitter = NoiseEmitter.new()
	own.source_id = AcousticWorld.PLAYER_SOURCE_ID
	own.position = player.global_position + Vector3(0.0, 1.0, 0.0)
	root.add_child(own)
	await wait_physics_frames(SETTLE_FRAMES)
	# Pré-condição: a 2 m, uma fonte de 75 dB (outra fonte, não o jogador) percebida acima de 55 dB.
	var before_other: float = player.get_physiology().get_snapshot().stress
	source.emit_noise(Enums.NoiseCategory.OBJECT_IMPACT, 75.0, 0.0, &"impact_test")
	await wait_physics_frames(SECOND_FRAMES)
	var after_other: float = player.get_physiology().get_snapshot().stress
	var before_own: float = player.get_physiology().get_snapshot().stress
	own.emit_noise(Enums.NoiseCategory.RUNNING, 75.0, 0.0, &"footstep_wood")
	await wait_physics_frames(SECOND_FRAMES)
	var after_own: float = player.get_physiology().get_snapshot().stress
	note("susto de outra fonte (75 dB a 2 m): estresse %+.2f; som do próprio jogador (75 dB): %+.2f" % [
		after_other - before_other, after_own - before_own])
	assert_true(after_other - before_other >= 5.0, "outra fonte a 75 dB sobe o estresse (+%.2f)" % (after_other - before_other))
	assert_true(after_own - before_own <= 1.0, "o próprio som do jogador não assusta (%+.2f)" % (after_own - before_own))
	await release_and_flush(root)


func test_g3_porta_trancada_pelo_jogador_continua_trancada_e_a_porta_destrancada_abre() -> void:
	var setup: Dictionary = await _load_level()
	var root: Node = setup["root"] as Node
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var locked: Door = root.find_child("door_cozinha_corredor", true, false) as Door
	var sala: Door = root.find_child("door_sala_corredor", true, false) as Door
	assert_not_null(locked, "pré-condição: a porta trancada existe")
	assert_not_null(sala, "pré-condição: a porta da sala existe")
	if locked == null or sala == null or player == null:
		await release_and_flush(root)
		return
	var context: InteractionContext = InteractionContext.new()
	context.actor = player
	context.held = false
	var feedback: Array = [0]
	var on_feedback: Callable = func(_actor: Node) -> void: feedback[0] = int(feedback[0]) + 1
	locked.locked_feedback.connect(on_feedback)
	locked.interact(context)
	locked.interact(context)
	assert_eq(locked.get_state(), Door.State.LOCKED, "a porta trancada continua trancada depois de dois toques")
	assert_eq(int(feedback[0]), 2, "cada toque na porta trancada dá o aviso de trancada")
	sala.interact(context)
	await wait_physics_frames(int(0.4 * SECOND_FRAMES))
	assert_eq(sala.get_state(), Door.State.OPEN, "a porta destrancada abre com o toque do jogador")
	locked.locked_feedback.disconnect(on_feedback)
	await release_and_flush(root)
