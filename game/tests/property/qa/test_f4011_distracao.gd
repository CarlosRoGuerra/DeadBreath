extends TestCase
## F4-011 (QA Engineer): distração. Um objeto que cai perto do Observer (impacto de 75 dB, categoria OBJECT_IMPACT, fonte
## que não é o jogador) o atrai ao ponto do impacto, e não à posição do jogador, que está escondido e em silêncio na cozinha.
## Mesmo caminho de um arremesso real (o NoiseEmitter do objeto), só que o impacto é emitido por um emissor de teste no
## ponto de queda (o arremesso exato depende da mira e não é o foco aqui).

const Mundo := preload("res://tests/integration/qa/fixtures/f4011_mundo.gd")
const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const SETTLE_FRAMES: int = 12
const SECOND: int = 60
const IMPACT_POINT: Vector3 = Vector3(22.5, 0.0, -4.5)
const PLAYER_SPOT: Vector3 = Vector3(9.0, 0.0, -4.5)
const WATCH_SECONDS: float = 6.0


func test_impacto_de_objeto_atrai_o_observer_ao_ponto_da_queda_e_nao_ao_jogador() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var root: Node = packed.instantiate()
	add_child(root)
	var screen: CaptureScreen = root.get_node("CaptureScreen") as CaptureScreen
	screen.restart_callable = func() -> void: pass
	await wait_physics_frames(SETTLE_FRAMES)
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	player.teleport_to(PLAYER_SPOT)
	var emitter: NoiseEmitter = NoiseEmitter.new()
	emitter.source_id = &"objeto_teste"
	emitter.position = IMPACT_POINT
	root.add_child(emitter)
	await wait_physics_frames(SECOND)
	var states: Dictionary = {}
	var min_to_impact: float = INF
	var min_to_player: float = INF
	var investigate_frames: int = 0
	emitter.emit_noise(Enums.NoiseCategory.OBJECT_IMPACT, 75.0, 0.0, &"impact_test")
	for _frame: int in range(int(WATCH_SECONDS * SECOND)):
		await wait_physics_frames(1)
		var key: int = observer.get_state()
		states[key] = int(states.get(key, 0)) + 1
		if key == Enums.EnemyState.INVESTIGATE:
			investigate_frames += 1
			var target: Vector3 = observer.last_intent().move_target
			min_to_impact = minf(min_to_impact, Vector2(target.x - IMPACT_POINT.x, target.z - IMPACT_POINT.z).length())
			min_to_player = minf(min_to_player, Vector2(target.x - PLAYER_SPOT.x, target.z - PLAYER_SPOT.z).length())
	note("impacto de 75 dB em %s, jogador escondido em %s: estados %s; quadros em INVESTIGATE %d; destino mais perto da queda %.2f m; mais perto do jogador %.2f m" % [
		str(IMPACT_POINT), str(PLAYER_SPOT), Mundo.describe_states(states), investigate_frames, min_to_impact, min_to_player])
	assert_true(investigate_frames > 0, "a queda de objeto de 75 dB leva o Observer a INVESTIGATE")
	if investigate_frames > 0:
		assert_true(min_to_impact <= 2.0, "o destino de investigação fica a até 2 m do ponto da queda (%.2f m)" % min_to_impact)
		assert_true(min_to_player > 3.0, "o destino de investigação não é a posição do jogador escondido (%.2f m dele)" % min_to_player)
	await release_and_flush(root)
