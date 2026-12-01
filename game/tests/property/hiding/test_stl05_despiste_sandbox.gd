extends TestCase
## STL-05 (TEST_PLAN §2.5; F5-002): perseguição, quebra de linha de visão e esconderijo levam a RETURN sem captura, na
## sandbox_ia real (PlayerRoot de verdade, Observer de produção, AcousticWorld do nível). Configuração: o jogador fica
## 2,4 m à frente do Observer, no cone de visão, dentro da sala da casa. No primeiro quadro em CHASE (sinal da IA, antes
## da área de captura do mesmo quadro), o jogador some: vai para um guarda-roupa na sala a oeste, a mais de 15 m da área da
## perseguição (fora do raio de busca de 6 m e do de inspeção de 2 m). O teste segue o Observer até RETURN: CHASE → SEARCH →
## RETURN, sem captura. Autor: Gameplay Engineer + AI Engineer (F5-002).

const Fx := preload("res://tests/integration/hiding/fixtures/hiding_world.gd")
const SCENE_PATH: String = "res://content/levels/sandbox_ia.tscn"
const OBSERVER_NAME: String = "Observer"
const PLAYER_NAME: String = "Player"
const SETTLE_FRAMES: int = 30
const RETURN_MAX_FRAMES: int = 5400
const FRONT_DISTANCE_M: float = 2.4
const CHASE_MAX_FRAMES: int = 900
## Esconderijo longe da área da perseguição (a sala, a oeste; a perseguição é perto de x = 14 a 23).
const HIDE_NEAR: Vector3 = Vector3(1.0, 0.0, -5.0)
const HIDE_ID: StringName = &"hide_sala_despiste"

var _captured: bool = false
var _states: Array[int] = []


func _on_state(_old_state: Enums.EnemyState, new_state: Enums.EnemyState) -> void:
	_states.append(int(new_state))


func _on_caught() -> void:
	_captured = true


func test_stl05_despiste_leva_a_return_sem_captura() -> void:
	var root: Node = (load(SCENE_PATH) as PackedScene).instantiate()
	add_child_autofree(root)
	var screen: CaptureScreen = root.get_node("CaptureScreen") as CaptureScreen
	screen.restart_callable = func() -> void: pass
	var observer: EnemyController = root.get_node(OBSERVER_NAME) as EnemyController
	var player: PlayerRoot = root.find_child(PLAYER_NAME, true, false) as PlayerRoot
	assert_not_null(observer, "a sandbox tem o Observer")
	assert_not_null(player, "a sandbox tem o jogador")
	if observer == null or player == null:
		return
	await wait_physics_frames(SETTLE_FRAMES)
	var map: RID = observer.get_world_3d().navigation_map
	var hide_at: Vector3 = NavigationServer3D.map_get_closest_point(map, HIDE_NEAR)
	var hideable: Hideable = Fx.spawn_hideable(root, &"wardrobe", hide_at, HIDE_ID)
	# 2,4 m à frente do Observer, no cone de visão. Mais perto (1,4 m), ele andava até o jogador e confirmava já sobreposto:
	# a área de captura usa a sobreposição do quadro anterior, e a captura acontecia no mesmo quadro do CHASE.
	player.teleport_to(_in_front(observer, FRONT_DISTANCE_M))
	observer.state_changed.connect(_on_state)
	observer.player_caught.connect(_on_caught)
	# No primeiro quadro em CHASE (sinal da IA, antes da área de captura do mesmo quadro), o jogador some: teleporte
	# para o esconderijo longe e entrada. A perseguição perde a linha de visão e a captura nunca tem sobreposição.
	var escape: Array[bool] = [false]
	var on_chase: Callable = func(_old_state: Enums.EnemyState, new_state: Enums.EnemyState) -> void:
		if new_state == Enums.EnemyState.CHASE and not escape[0]:
			escape[0] = true
			player.teleport_to(hide_at)
			player.request_hide(hideable)
	observer.state_changed.connect(on_chase)
	var frames: int = 0
	while not escape[0] and frames < CHASE_MAX_FRAMES and not _captured:
		await wait_physics_frames(1)
		frames += 1
	assert_true(escape[0], "o Observer chega a CHASE depois de ver o jogador de perto (%d quadros)" % frames)
	if not escape[0]:
		return
	assert_true(player.get_hiding().is_hidden(), "escondido no guarda-roupa da sala")
	frames = 0
	while observer.get_state() != Enums.EnemyState.RETURN and frames < RETURN_MAX_FRAMES and not _captured:
		await wait_physics_frames(1)
		frames += 1
	assert_false(_captured, "despiste: nenhuma captura durante a perseguição, a busca e o retorno")
	assert_eq(observer.get_state(), Enums.EnemyState.RETURN, "o Observer chega a RETURN (%d quadros)" % frames)
	# LOST_CONTACT é opcional: o Observer já está na última posição vista (perto do jogador), e a regra (DATA §3.3, D4-11) o
	# leva direto a SEARCH. A sequência que importa: CHASE → SEARCH → RETURN.
	var ordered: bool = _contains_in_order(_states, [
		int(Enums.EnemyState.CHASE), int(Enums.EnemyState.SEARCH), int(Enums.EnemyState.RETURN)])
	assert_true(ordered, "a sequência de estados é CHASE → SEARCH → RETURN")
	note("STL-05 estados vistos (0 PATROL, 1 SUSPICIOUS, 2 INVESTIGATE, 3 SEARCH, 4 CHASE, 5 LOST_CONTACT, 6 RETURN): %s" % str(_states))


## Ponto `distance` à frente do Observer (direção -Z do corpo), no plano.
func _in_front(observer: EnemyController, distance: float) -> Vector3:
	var forward: Vector3 = -observer.global_transform.basis.z
	forward.y = 0.0
	return observer.global_position + forward.normalized() * distance


## Verdadeiro se `wanted` aparece em `sequence` na mesma ordem (não precisa ser contígua).
func _contains_in_order(sequence: Array[int], wanted: Array[int]) -> bool:
	var index: int = 0
	for value: int in sequence:
		if index < wanted.size() and value == wanted[index]:
			index += 1
	return index == wanted.size()
