extends TestCase
## F5-007b (D5-10, GAME-017): ClueVoicePlayer toca a fala de uma pista (presentation/audio), pede a legenda certa pelo
## EventBus e não emite NoiseEvent. Confere: carga das três pistas, legenda pedida, nenhum NoiseEvent no AcousticWorld,
## não repetir enquanto toca, sinal finished, e id desconhecido sem quebrar.
## Autor: Audio Engineer (F5-007b).

const Rooms := preload("res://tests/integration/audio/fixtures/acoustic_rooms.gd")
const CASES: Array[Array] = [
	["voice_clue_c1_01_intruders", "clue.c1_01"],
	["voice_clue_c1_03_bianca", "clue.c1_03"],
	["voice_clue_c1_04_rocha", "clue.c1_04"],
]

var _keys: Array[StringName] = []
var _noise_events: int = 0


func before_each() -> void:
	_keys.clear()
	_noise_events = 0
	EventBus.subtitle_requested.connect(_collect_key)


func after_each() -> void:
	if EventBus.subtitle_requested.is_connected(_collect_key):
		EventBus.subtitle_requested.disconnect(_collect_key)


func _collect_key(text_key: StringName, _duration: float) -> void:
	_keys.append(text_key)


func _count_noise(_event: NoiseEvent, _result: PropagationResult) -> void:
	_noise_events += 1


func _player(sound_id: String) -> ClueVoicePlayer:
	var player: ClueVoicePlayer = ClueVoicePlayer.new()
	player.clue_sound_id = StringName(sound_id)
	add_child_autofree(player)
	return player


func test_carrega_cada_uma_das_tres_pistas() -> void:
	for case: Array in CASES:
		var player: ClueVoicePlayer = _player(str(case[0]))
		assert_true(player.is_ready_to_play(), "%s carrega o clipe" % str(case[0]))
		assert_true(player.clip_duration() > 0.0 and player.clip_duration() <= 45.0,
			"%s: duração dentro da dosagem" % str(case[0]))
		assert_eq(String(player.effective_subtitle_key()), str(case[1]), "%s: chave do manifesto" % str(case[0]))


func test_play_pede_a_legenda_certa() -> void:
	for case: Array in CASES:
		_keys.clear()
		var player: ClueVoicePlayer = _player(str(case[0]))
		assert_true(player.play(), "%s começa a tocar" % str(case[0]))
		assert_eq(_keys.size(), 1, "%s: uma legenda pedida" % str(case[0]))
		if _keys.size() == 1:
			assert_eq(String(_keys[0]), str(case[1]), "%s: chave pedida ao EventBus" % str(case[0]))
		player.stop()


func test_chave_exportada_tem_precedencia_sobre_a_do_manifesto() -> void:
	var player: ClueVoicePlayer = _player("voice_clue_c1_03_bianca")
	player.subtitle_key = &"clue.teste"
	_keys.clear()
	assert_true(player.play(), "toca")
	assert_eq(_keys.size(), 1, "uma legenda")
	if _keys.size() == 1:
		assert_eq(String(_keys[0]), "clue.teste", "chave exportada")


func test_nao_emite_noise_event_no_acoustic_world() -> void:
	var level: Node3D = Node3D.new()
	add_child_autofree(level)
	var world: AcousticWorld = Rooms.build_plain_world(level)
	world.noise_resolved_for_player.connect(_count_noise)
	var player: ClueVoicePlayer = ClueVoicePlayer.new()
	player.clue_sound_id = &"voice_clue_c1_01_intruders"
	level.add_child(player)
	player.global_position = Vector3(1.0, 0.0, 0.0)
	assert_true(player.play(), "toca")
	world.advance(0.0)
	world.advance(1.0)
	assert_eq(_noise_events, 0, "pista de apresentação não gera NoiseEvent")


func test_nao_repete_enquanto_toca() -> void:
	var player: ClueVoicePlayer = _player("voice_clue_c1_04_rocha")
	assert_true(player.play(), "primeira chamada toca")
	assert_true(player.is_playing(), "está tocando")
	assert_false(player.play(), "segunda chamada enquanto toca é ignorada")
	assert_eq(_keys.size(), 1, "legenda pedida uma vez")
	player.stop()
	assert_false(player.is_playing(), "parada")


func test_sinal_finished_ao_terminar() -> void:
	var player: ClueVoicePlayer = _player("voice_clue_c1_03_bianca")
	var done: Array[int] = [0]
	player.finished.connect(func() -> void: done[0] += 1)
	assert_true(player.play(), "toca")
	player._on_player_finished()
	assert_eq(done[0], 1, "finished emitido uma vez")
	assert_false(player.is_playing(), "não está mais tocando")
	assert_true(player.play(), "pode tocar de novo depois de terminar")


func test_id_desconhecido_nao_quebra() -> void:
	var player: ClueVoicePlayer = _player("voice_clue_nao_existe")
	assert_false(player.is_ready_to_play(), "sem clipe")
	assert_false(player.play(), "não toca")
	assert_eq(_keys.size(), 0, "nenhuma legenda pedida")
