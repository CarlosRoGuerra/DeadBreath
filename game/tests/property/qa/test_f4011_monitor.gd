extends TestCase
## F4-011 (QA Engineer): monitor de ameaça percebida pelo jogador (COMPONENT §5, DATA §1.5, D4-01) e balanço do painel.
## Cenários de propriedade em mundo isolado, com o jogador de verdade (player.tscn) e um inimigo de teste (ThreatWorld).
## Cobre: o estresse sobe quando o Observer iluminado é visto a 8 m; a exposição sobre o inimigo no limite de 0,15 (0,14 não
## conta, 0,15 e 0,16 contam); fora do campo de visão não sobe; a corrida ouvida sobe a ameaça; e o painel de balanço
## troca a fonte pelo stub e devolve o monitor ao fechar. O PHY-12 existente cobre a parede e o escuro além de 3 m.

const PlayerWorld := preload("res://tests/integration/player/fixtures/player_world.gd")
const ThreatWorld := preload("res://tests/integration/player/fixtures/threat_world.gd")
const Mundo := preload("res://tests/integration/qa/fixtures/f4011_mundo.gd")
const BalancePanelScript: GDScript = preload("res://presentation/debug/balance_panel.gd")
const SETTLE_FRAMES: int = 6
const SECOND_FRAMES: int = 60
const ENEMY_AT: Vector3 = Vector3(0.0, 0.0, -8.0)
## Proximidade esperada a 8 m: a distância da câmera ao centro do inimigo (origem + 0,9 m) é 8,03 m. 1 − (8,03 − 3)/12 = 0,58.
const SEEN_AT_8_M: float = 0.58
const SEEN_TOLERANCE: float = 0.02


func _setup(root: Node3D) -> Dictionary:
	var world: AcousticWorld = AcousticWorld.new()
	root.add_child(world)
	ThreatWorld.add_floor(root)
	var player: PlayerRoot = PlayerWorld.spawn_player(root, Vector3.ZERO)
	return {"world": world, "player": player}


## Inimigo de teste a 8 m com uma sonda de luz de exposição fixa (a sonda do próprio inimigo, como no Observer real).
func _enemy_with_light(root: Node3D, exposure: float) -> Array:
	var enemy: CharacterBody3D = ThreatWorld.make_enemy(root, ENEMY_AT)
	var probe: LightExposureProbe = Mundo.FixedLightScript.new() as LightExposureProbe
	probe.set("exposure_value", exposure)
	enemy.add_child(probe)
	return [enemy, probe]


func _stress(player: PlayerRoot) -> float:
	return player.get_physiology().get_snapshot().stress


func test_m1_observer_iluminado_a_8_m_sobe_o_estresse_e_a_ameaca() -> void:
	var root: Node3D = add_isolated_world()
	var parts: Dictionary = _setup(root)
	var player: PlayerRoot = parts["player"] as PlayerRoot
	var pair: Array = _enemy_with_light(root, 1.0)
	await wait_physics_frames(SETTLE_FRAMES)
	var before: float = _stress(player)
	await wait_physics_frames(SECOND_FRAMES)
	var gain: float = _stress(player) - before
	var sample: ThreatSample = player.get_threat_source().sample()
	note("iluminado (exposição 1,0) a 8 m, em frente: proximidade %.3f, ameaça %.3f, estresse +%.2f em 1 s" % [
		sample.seen_proximity, sample.threat_level, gain])
	assert_almost_eq(sample.seen_proximity, SEEN_AT_8_M, SEEN_TOLERANCE, "visto a 8 m: proximidade ≈ 0,58 (DATA §1.5)")
	assert_true(gain > 0.0, "o estresse sobe quando o Observer iluminado é visto a 8 m (+%.2f)" % gain)
	assert_true(sample.threat_level >= sample.seen_proximity - 0.001, "a ameaça é ao menos a proximidade vista")
	pair.clear()


func test_m2_limiar_de_exposicao_sobre_o_inimigo_fica_em_0_15() -> void:
	# COMPONENT §5: visto com exposição sobre o inimigo ≥ 0,15 (ou a até 3 m). Mesmo inimigo, só a exposição muda.
	var root: Node3D = add_isolated_world()
	var parts: Dictionary = _setup(root)
	var player: PlayerRoot = parts["player"] as PlayerRoot
	var pair: Array = _enemy_with_light(root, 0.14)
	var probe: LightExposureProbe = pair[1] as LightExposureProbe
	await wait_physics_frames(SETTLE_FRAMES)
	var seen_014: float = player.get_threat_source().sample().seen_proximity
	probe.set("exposure_value", 0.15)
	await wait_physics_frames(2)
	var seen_015: float = player.get_threat_source().sample().seen_proximity
	probe.set("exposure_value", 0.16)
	await wait_physics_frames(2)
	var seen_016: float = player.get_threat_source().sample().seen_proximity
	note("exposição sobre o inimigo a 8 m: 0,14 → %.3f; 0,15 → %.3f; 0,16 → %.3f" % [seen_014, seen_015, seen_016])
	assert_eq(seen_014, 0.0, "exposição 0,14 a 8 m: não é vista (zero)")
	assert_almost_eq(seen_015, SEEN_AT_8_M, SEEN_TOLERANCE, "exposição 0,15 a 8 m: vista (≈ 0,58)")
	assert_almost_eq(seen_016, SEEN_AT_8_M, SEEN_TOLERANCE, "exposição 0,16 a 8 m: vista (≈ 0,58)")
	pair.clear()


func test_m3_fora_do_campo_de_visao_nao_sobe_o_estresse() -> void:
	var root: Node3D = add_isolated_world()
	var parts: Dictionary = _setup(root)
	var player: PlayerRoot = parts["player"] as PlayerRoot
	var pair: Array = _enemy_with_light(root, 1.0)
	await wait_physics_frames(SETTLE_FRAMES)
	# O jogador vira 90° para a direita: o Observer iluminado, a 8 m, sai do campo da câmera.
	player.rotation.y = -PI / 2.0
	await wait_physics_frames(4)
	var before: float = _stress(player)
	await wait_physics_frames(2 * SECOND_FRAMES)
	var gain: float = _stress(player) - before
	var sample: ThreatSample = player.get_threat_source().sample()
	note("Observer iluminado a 8 m, fora do campo (jogador virado 90°): proximidade %.3f, estresse %+.2f em 2 s" % [
		sample.seen_proximity, gain])
	assert_eq(sample.seen_proximity, 0.0, "fora do campo de visão o inimigo não é visto")
	assert_true(gain <= 0.0, "o estresse não sobe com o Observer fora do campo (%+.2f)" % gain)
	pair.clear()


func test_m4_corrida_ouvida_sobe_a_ameaca_sem_ver() -> void:
	var root: Node3D = add_isolated_world()
	var parts: Dictionary = _setup(root)
	var player: PlayerRoot = parts["player"] as PlayerRoot
	var body: CharacterBody3D = ThreatWorld.make_enemy(root, ENEMY_AT)
	player.rotation.y = -PI / 2.0
	await wait_physics_frames(SETTLE_FRAMES)
	ThreatWorld.emitter_of(body).emit_noise(Enums.NoiseCategory.RUNNING, 50.0, 0.0, &"footstep_wood")
	await wait_physics_frames(SECOND_FRAMES)
	var sample: ThreatSample = player.get_threat_source().sample()
	note("corrida do inimigo a 8 m, sem ver (jogador de costas): proximidade %.3f, fator de audição %.3f, em perseguição %s, ameaça %.3f" % [
		sample.seen_proximity, sample.heard_factor, str(sample.in_chase), sample.threat_level])
	assert_eq(sample.seen_proximity, 0.0, "a corrida não é vista (fora do campo)")
	assert_true(sample.heard_factor > 0.0, "a corrida de 50 dB do inimigo é ouvida pelo jogador")
	assert_true(sample.in_chase, "corrida de inimigo ouvida vale perseguição (DATA §6.1)")
	assert_almost_eq(sample.threat_level, 1.0, 0.001, "em perseguição, a ameaça vale 1 (DATA §1.5)")


func test_m5_balanco_do_painel_troca_a_fonte_e_devolve_o_monitor() -> void:
	var root: Node3D = add_isolated_world()
	var parts: Dictionary = _setup(root)
	var player: PlayerRoot = parts["player"] as PlayerRoot
	var monitor_source: ThreatSource = player.get_threat_monitor().get_threat_source()
	var panel: CanvasLayer = BalancePanelScript.new() as CanvasLayer
	root.add_child(panel)
	await wait_physics_frames(2)
	var debug_on: bool = bool(panel.call("is_debug_enabled"))
	panel.call("set_player", player)
	panel.call("toggle_panel")
	var applied: bool = bool(panel.call("set_threat", "seen_proximity", 0.8))
	var during: ThreatSource = player.get_threat_source()
	var during_seen: float = during.sample().seen_proximity
	panel.call("toggle_panel")
	var after: ThreatSource = player.get_threat_source()
	note("painel: depuração ligada %s; ameaça aplicada %s; fonte durante o balanço é o monitor? %s; visto %.2f; depois de fechar, é o monitor? %s" % [
		str(debug_on), str(applied), str(during == monitor_source), during_seen, str(after == monitor_source)])
	assert_true(debug_on, "pré-condição: o painel de balanço está ativo fora de produção")
	assert_true(applied, "o painel aplica a ameaça")
	assert_false(during == monitor_source, "durante o balanço, o jogador usa o stub do painel")
	assert_almost_eq(during_seen, 0.8, 0.001, "o stub entrega o valor do slider")
	assert_true(after == monitor_source, "ao fechar, o painel devolve o monitor ao jogador")
	panel.queue_free()
	await wait_physics_frames(2)
