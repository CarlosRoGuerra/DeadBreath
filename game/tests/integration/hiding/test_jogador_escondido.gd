extends TestCase
## F5-002 (PlayerRoot como mediador, PLR-INV-1; COMPONENT_CONTRACTS §1 e §9): com o jogador escondido, o movimento fica
## travado (o corpo não sai do lugar), o corpo não colide, a ocultação chega ao PerceivableTarget um tick depois da
## entrada, e a respiração sai abafada (muffle_db). Ao sair, tudo volta. Autor: Gameplay Engineer (F5-002).

const Fx := preload("res://tests/integration/hiding/fixtures/hiding_world.gd")
const EnemyWorld := preload("res://tests/integration/enemy/fixtures/enemy_test_world.gd")
const PlayerWorld := preload("res://tests/integration/player/fixtures/player_world.gd")
const SETTLE_FRAMES: int = 6
const WALK_FRAMES: int = 60
const GASP_DB: float = 42.0
const WARDROBE_MUFFLE_DB: float = 6.0

var _gasp_levels: Array[float] = []


func _on_resolved(event: NoiseEvent, _result: PropagationResult) -> void:
	if event.category == Enums.NoiseCategory.BREATHING and event.sound_id == &"gasp":
		_gasp_levels.append(event.intensity_db)


func _scene() -> Dictionary:
	var root: Node3D = add_isolated_world()
	EnemyWorld.navigation_floor(root, 20.0)
	var player: PlayerRoot = PlayerWorld.spawn_player(root, Vector3(0.0, 0.0, -4.0))
	var hideable: Hideable = Fx.spawn_hideable(root, &"wardrobe", Vector3(0.0, 0.0, -4.0), &"hide_jogador")
	var world: AcousticWorld = EnemyWorld.add_acoustic_world(root, player.get_camera())
	world.noise_resolved_for_player.connect(_on_resolved)
	return {"root": root, "player": player, "hideable": hideable}


func test_escondido_trava_o_movimento_e_o_corpo_nao_sai() -> void:
	var parts: Dictionary = _scene()
	var player: PlayerRoot = parts["player"] as PlayerRoot
	var hideable: Hideable = parts["hideable"] as Hideable
	await wait_physics_frames(SETTLE_FRAMES)
	player.request_hide(hideable)
	await wait_physics_frames(1)
	var hide_point: Vector3 = player.global_position
	assert_true(player.get_motor().is_hidden_locked(), "o movimento está travado")
	assert_eq(player.get_motor().get_collision_mask(), 0, "sem máscara de colisão enquanto escondido")
	player.get_motor().set_scripted_input(PlayerWorld.move_input(Vector2(0.0, -1.0)))
	await wait_physics_frames(WALK_FRAMES)
	player.get_motor().set_scripted_input(null)
	assert_true(player.global_position.distance_to(hide_point) < 0.01, "andar não tira o corpo do esconderijo")
	player.request_hide(hideable)
	await wait_physics_frames(1)
	assert_false(player.get_motor().is_hidden_locked(), "saiu: o movimento destrava")
	assert_true(player.get_motor().get_collision_mask() != 0, "saiu: a máscara de colisão volta")


func test_ocultacao_chega_ao_perceivable_um_tick_depois() -> void:
	var parts: Dictionary = _scene()
	var player: PlayerRoot = parts["player"] as PlayerRoot
	var hideable: Hideable = parts["hideable"] as Hideable
	await wait_physics_frames(SETTLE_FRAMES)
	assert_almost_eq(player.get_perceivable_target().get_concealment(), 0.0, 0.001, "fora: sem ocultação")
	player.request_hide(hideable)
	await wait_physics_frames(1)
	assert_almost_eq(player.get_perceivable_target().get_concealment(), 1.0, 0.001, "escondido: ocultação total")
	player.request_hide(hideable)
	await wait_physics_frames(1)
	assert_almost_eq(player.get_perceivable_target().get_concealment(), 0.0, 0.001, "saiu: sem ocultação de novo")


func test_respiracao_sai_abafada_enquanto_escondido() -> void:
	var parts: Dictionary = _scene()
	var player: PlayerRoot = parts["player"] as PlayerRoot
	var hideable: Hideable = parts["hideable"] as Hideable
	await wait_physics_frames(SETTLE_FRAMES)
	_gasp_levels.clear()
	player.get_breath_emitter().emit_gasp()
	await wait_physics_frames(1)
	player.request_hide(hideable)
	await wait_physics_frames(1)
	_gasp_levels.clear()
	player.get_breath_emitter().emit_gasp()
	await wait_physics_frames(1)
	assert_eq(_gasp_levels.size(), 1, "um gasp escondido")
	if _gasp_levels.size() == 1:
		assert_almost_eq(_gasp_levels[0], GASP_DB - WARDROBE_MUFFLE_DB, 0.001, "gasp escondido: 42 − 6 dB")
	player.request_hide(hideable)
	await wait_physics_frames(1)
	_gasp_levels.clear()
	player.get_breath_emitter().emit_gasp()
	await wait_physics_frames(1)
	if _gasp_levels.size() == 1:
		assert_almost_eq(_gasp_levels[0], GASP_DB, 0.001, "fora: gasp sem abafamento")
