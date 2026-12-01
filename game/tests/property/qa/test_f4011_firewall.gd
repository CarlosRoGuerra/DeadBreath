extends TestCase
## F4-011 (QA Engineer): firewall da percepção na prática, na sandbox_ia real (FW-INV-1, AI-06 em jogo; ARC-01 por
## comportamento). O jogador fica parado, em silêncio e fora de visão e de audição, em dois lugares diferentes (sala e
## cozinha). As decisões do Observer (estado, destino, velocidade, olhar e fala) têm de ser idênticas em todos os quadros
## de uma janela de 10 s, antes de o Observer chegar às salas. Cada lado roda numa cena recém-carregada, com o nível no
## mesmo estado inicial. Nenhum dado do jogador deve chegar ao cérebro fora de visão e de audição.

const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const SETTLE_FRAMES: int = 12
const WINDOW_FRAMES: int = 600
const SPOT_SALA: Vector3 = Vector3(1.5, 0.0, -1.0)
const SPOT_COZINHA: Vector3 = Vector3(9.0, 0.0, -4.5)

const SETTLE_AFTER_TELEPORT_FRAMES: int = 60

var _player_events: int = 0
var _player_event_log: PackedStringArray = PackedStringArray()


var _all_log: PackedStringArray = PackedStringArray()


func _on_resolved(event: NoiseEvent, result: PropagationResult) -> void:
	_all_log.append("%s cat=%d %.1fdB→%.1fdB t=%.2f" % [str(event.source_id), int(event.category),
		event.intensity_db, result.perceived_db, event.timestamp])
	if event.source_id == AcousticWorld.PLAYER_SOURCE_ID:
		_player_events += 1
		_player_event_log.append("cat=%d %.1fdB→%.1fdB t=%.2f" % [int(event.category), event.intensity_db, result.perceived_db, event.timestamp])


## Todo som do jogador na janela é calmo (respiração de 20 dB ou menos): inaudível para o Observer a mais de 1 m.
static func _all_calm(log: PackedStringArray) -> bool:
	for line: String in log:
		var db_text: String = line.split("dB")[0].split(" ")[1]
		if float(db_text) > 20.0:
			return false
	return true


## Carrega a sandbox_ia, põe o jogador em `spot` e grava as decisões do Observer por WINDOW_FRAMES quadros.
## Devolve: decisões (uma lista por quadro), visões do Observer com visibilidade (quadros), eventos de ruído do jogador.
func _run_side(spot: Vector3) -> Dictionary:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var root: Node = packed.instantiate()
	add_child(root)
	await wait_physics_frames(SETTLE_FRAMES)
	var player: PlayerRoot = root.find_child("Player", true, false) as PlayerRoot
	var observer: EnemyController = root.get_node("Observer") as EnemyController
	var world: AcousticWorld = get_tree().get_first_node_in_group(AcousticWorld.GROUP) as AcousticWorld
	# A janela começa no primeiro tick real do Observer (ele só decide com o mapa de navegação sincronizado).
	var waited: int = 0
	while observer.last_intent() == null and waited < 900:
		await wait_physics_frames(1)
		waited += 1
	player.teleport_to(spot)
	await wait_physics_frames(SETTLE_AFTER_TELEPORT_FRAMES)
	_player_events = 0
	_player_event_log = PackedStringArray()
	_all_log = PackedStringArray()
	world.noise_resolved_for_player.connect(_on_resolved)
	var decisions: Array = []
	var visible_frames: int = 0
	var heard_frames: int = 0
	var trace: Array = []
	for _frame: int in range(WINDOW_FRAMES):
		await wait_physics_frames(1)
		var intent: EnemyIntent = observer.last_intent()
		var batch: PerceptBatch = observer.last_batch()
		if batch != null and batch.visual.size() > 0:
			visible_frames += 1
		if batch != null and batch.heard.size() > 0:
			heard_frames += 1
		decisions.append([
			observer.get_state(),
			intent.move_target,
			intent.move_speed,
			intent.look_target,
			intent.voice_line,
			intent.inspect_hideable,
		])
		trace.append("q%d vis=%d ouv=%d" % [_frame, batch.visual.size() if batch != null else -1,
			batch.heard.size() if batch != null else -1])
	world.noise_resolved_for_player.disconnect(_on_resolved)
	var events: int = _player_events
	var event_log: PackedStringArray = _player_event_log
	var all_log: PackedStringArray = _all_log
	await release_and_flush(root)
	return {"decisions": decisions, "visible_frames": visible_frames, "player_events": events, "event_log": event_log,
		"heard_frames": heard_frames, "trace": trace, "all_log": all_log}


## Controle de determinismo: a mesma posição duas vezes. Se não der o mesmo resultado, a diferença entre sala e cozinha
## não é da percepção, e sim da física do nível.
func test_controle_mesma_posicao_duas_vezes_da_o_mesmo_resultado() -> void:
	# Aquecimento descartado: a primeira carga da sandbox no processo tem o navmesh e o servidor de navegação em
	# sincronização diferente (GAME-013). Sem o aquecimento, a primeira execução não se repete.
	await _run_side(SPOT_SALA)
	var first: Dictionary = await _run_side(SPOT_SALA)
	var second: Dictionary = await _run_side(SPOT_SALA)
	var same: bool = (first["decisions"] as Array) == (second["decisions"] as Array)
	note("controle: sala e sala de novo (após aquecimento): decisões idênticas = %s" % str(same))
	if not same:
		var a: Array = first["decisions"] as Array
		var b: Array = second["decisions"] as Array
		for index: int in range(mini(a.size(), b.size())):
			if a[index] != b[index]:
				note("primeiro quadro diferente no controle: %d" % index)
				break
	assert_true(same, "controle de determinismo: a mesma posição do jogador dá as mesmas decisões do Observer")


func test_jogador_fora_de_visao_e_silencioso_dah_a_mesma_decisao_em_dois_lugares() -> void:
	await _run_side(SPOT_SALA)
	var sala: Dictionary = await _run_side(SPOT_SALA)
	var cozinha: Dictionary = await _run_side(SPOT_COZINHA)
	var a: Array = sala["decisions"] as Array
	var b: Array = cozinha["decisions"] as Array
	note("sala %s: quadros com o jogador visível %d; eventos de ruído do jogador %d" % [
		str(SPOT_SALA), int(sala["visible_frames"]), int(sala["player_events"])])
	note("cozinha %s: quadros com o jogador visível %d; eventos de ruído do jogador %d" % [
		str(SPOT_COZINHA), int(cozinha["visible_frames"]), int(cozinha["player_events"])])
	assert_eq(int(sala["visible_frames"]), 0, "pré-condição: na sala, o Observer nunca vê o jogador na janela")
	assert_eq(int(cozinha["visible_frames"]), 0, "pré-condição: na cozinha, o Observer nunca vê o jogador na janela")
	assert_true(_all_calm(sala["event_log"] as PackedStringArray), "pré-condição: o jogador só respira calmo na sala (≤ 20 dB)")
	assert_true(_all_calm(cozinha["event_log"] as PackedStringArray), "pré-condição: o jogador só respira calmo na cozinha (≤ 20 dB)")
	assert_eq(a.size(), WINDOW_FRAMES, "a janela da sala tem %d quadros" % WINDOW_FRAMES)
	assert_eq(b.size(), WINDOW_FRAMES, "a janela da cozinha tem %d quadros" % WINDOW_FRAMES)
	note("eventos do jogador na sala: %s" % str(sala["event_log"]))
	note("eventos do jogador na cozinha: %s" % str(cozinha["event_log"]))
	var differing: int = -1
	var count: int = mini(a.size(), b.size())
	for index: int in range(count):
		if a[index] != b[index]:
			differing = index
			break
	note("quadros com percepts ouvidos: sala %d; cozinha %d" % [int(sala["heard_frames"]), int(cozinha["heard_frames"])])
	note("todos os eventos resolvidos na sala: %s" % str(sala["all_log"]))
	note("todos os eventos resolvidos na cozinha: %s" % str(cozinha["all_log"]))
	if differing >= 0:
		note("primeiro quadro diferente %d: sala %s | cozinha %s" % [differing, str(a[differing]), str(b[differing])])
		var lo: int = maxi(differing - 3, 0)
		note("trace sala: %s" % str((sala["trace"] as Array).slice(lo, differing + 1)))
		note("trace cozinha: %s" % str((cozinha["trace"] as Array).slice(lo, differing + 1)))
	assert_eq(differing, -1, "as decisões do Observer são idênticas em todos os quadros (primeiro diferente: %d)" % differing)
	var states: Dictionary = {}
	for item: Variant in a:
		var state: int = int((item as Array)[0])
		states[state] = true
	note("estados do Observer na janela (sala): %d tipos; primeiros 3 quadros: %s" % [states.size(), str(a.slice(0, 3))])
