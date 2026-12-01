class_name EnemyWorldQuery
extends BrainWorldQuery
## EnemyWorldQuery (L2, COMPONENT_CONTRACTS §8.1 e §8.2, DATA_STRUCTURES §3; F4-004): adaptador do EnemyController para o
## EnemyBrain. Responde só com geometria do mundo e com a posição do próprio inimigo. Nenhum método devolve dado do
## jogador (FW-INV-1): a consulta não recebe nem procura o jogador.
##
## Decisões (F4-004):
## - is_reachable: consulta barata. map_get_path até o destino; é alcançável se o fim do caminho fica a até
##   REACH_TOLERANCE_M do destino (horizontal). Tolerância de 0,5 m: a navmesh é recuada pelo raio do agente (0,35 m),
##   então um ponto de patrulha junto a parede cai fora da malha e o servidor devolve o ponto mais próximo. Resultado
##   em cache por ponto (0,1 m), invalidado quando o mapa muda (map_get_iteration_id): links de porta ligados ou
##   desligados e malha reassada zeram o cache. O cérebro consulta a cada tick em INVESTIGATE.
## - search_points_near: amostras no disco de raio `radius` em volta do centro, puxadas para a malha
##   (map_get_closest_point) e descartadas se ficarem longe demais ou perto de outra amostra. O RNG é o do inimigo,
##   então a mesma semente dá a mesma sequência de pontos.
## - hideables_near (F5-002): os nós do grupo "hideable" do mesmo nível, dentro do raio (horizontal), como HideableInfo
##   (persist_id e posição). Não diz quem está dentro: a ocupação não entra no cérebro (AI-06).
## - patrol_points: a rota do controlador, na ordem dos marcadores (metadado order).
## - mark_blocked (BUG-023, QA F4-011 v2): o controlador marca o destino de que desistiu (preso num obstáculo que a
##   malha não conhece). Por `seconds`, is_reachable devolve falso a até BLOCKED_RADIUS_M do ponto, antes do cache.
## Autor: AI Engineer (F4-004).

const REACH_TOLERANCE_M: float = 0.5
const BLOCKED_RADIUS_M: float = 1.0
const CACHE_CELL_M: float = 0.1
const CACHE_MAX_ENTRIES: int = 256
const SAMPLE_TRIES: int = 16
const SAMPLE_MAX: int = 8
const SAMPLE_MIN_SEPARATION_M: float = 0.5
const SNAP_TOLERANCE_M: float = 0.5
const LOG_CATEGORY: StringName = &"enemy"
const HIDEABLE_GROUP: StringName = &"hideable"
const PERSIST_META: StringName = &"persist_id"

var _controller: EnemyController = null
var _map: RID = RID()
var _sampling_rng: RandomNumberGenerator = null
var _reach_cache: Dictionary = {}
var _cache_iteration: int = -1
## Destinos marcados como bloqueados: [ponto, quadro de física em que a marca expira].
var _blocked: Array = []


## controller: o inimigo dono (posição e rota). navigation_map: o mapa do agente. sampling_rng: o RNG do inimigo.
func _init(controller: EnemyController, navigation_map: RID, sampling_rng: RandomNumberGenerator) -> void:
	_controller = controller
	_map = navigation_map
	if sampling_rng == null:
		Log.error(LOG_CATEGORY, "EnemyWorldQuery sem RNG; usando semente 1 (amostragem determinística)")
		sampling_rng = RandomNumberGenerator.new()
		sampling_rng.seed = 1
	_sampling_rng = sampling_rng


func self_position() -> Vector3:
	if _controller == null:
		return Vector3.ZERO
	return _controller.global_position


## Consulta barata (ver o cabeçalho): cache por ponto, zerado quando o mapa muda.
func is_reachable(point: Vector3) -> bool:
	if _is_blocked(point):
		return false
	var iteration: int = NavigationServer3D.map_get_iteration_id(_map)
	if iteration != _cache_iteration or _reach_cache.size() > CACHE_MAX_ENTRIES:
		_reach_cache.clear()
		_cache_iteration = iteration
	var key: Vector2i = _cache_key(point)
	if _reach_cache.has(key):
		return bool(_reach_cache[key])
	var reachable: bool = _compute_reachable(point)
	_reach_cache[key] = reachable
	return reachable


## BUG-023: o destino `point` fica inalcançável por `seconds` (raio BLOCKED_RADIUS_M). Usado pelo EnemyController.
func mark_blocked(point: Vector3, seconds: float) -> void:
	var ticks: int = maxi(Engine.physics_ticks_per_second, 1)
	_blocked.append([point, Engine.get_physics_frames() + int(ceilf(maxf(seconds, 0.0) * float(ticks)))])


func search_points_near(center: Vector3, radius: float) -> PackedVector3Array:
	var found: PackedVector3Array = PackedVector3Array()
	if radius <= 0.0:
		return found
	for _attempt: int in range(SAMPLE_TRIES):
		if found.size() >= SAMPLE_MAX:
			break
		var angle: float = _sampling_rng.randf() * TAU
		var distance: float = sqrt(_sampling_rng.randf()) * radius
		var candidate: Vector3 = center + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
		var snapped: Vector3 = NavigationServer3D.map_get_closest_point(_map, candidate)
		if _flat_distance(snapped, center) > radius + SNAP_TOLERANCE_M:
			continue
		if _too_close_to_any(snapped, found):
			continue
		found.append(snapped)
	return found


## Esconderijos do nível (grupo "hideable", com metadado persist_id) a até radius do centro, no plano. Sem dado do jogador.
func hideables_near(center: Vector3, radius: float) -> Array[HideableInfo]:
	var found: Array[HideableInfo] = []
	if _controller == null or radius <= 0.0 or not _controller.is_inside_tree():
		return found
	var scope: Node = _controller.get_parent() if _controller.get_parent() != null else _controller
	for node: Node in _controller.get_tree().get_nodes_in_group(HIDEABLE_GROUP):
		var hideable: Node3D = node as Node3D
		if hideable == null or not scope.is_ancestor_of(hideable):
			continue
		if _flat_distance(hideable.global_position, center) > radius:
			continue
		if not hideable.has_meta(PERSIST_META):
			continue
		found.append(HideableInfo.create(StringName(str(hideable.get_meta(PERSIST_META))), hideable.global_position))
	return found


func patrol_points() -> PackedVector3Array:
	if _controller == null:
		return PackedVector3Array()
	return _controller.patrol_route()


## O ponto é projetado na malha antes do caminho: uma pista de som vem na altura da fonte (ex.: respiração a 1,6 m), e
## map_get_path não acha caminho para um ponto muito acima da malha. A tolerância é medida contra o ponto original.
func _compute_reachable(point: Vector3) -> bool:
	if not _map.is_valid():
		return false
	var goal: Vector3 = NavigationServer3D.map_get_closest_point(_map, point)
	var path: PackedVector3Array = NavigationServer3D.map_get_path(_map, self_position(), goal, true)
	if path.is_empty():
		return false
	return _flat_distance(path[path.size() - 1], point) <= REACH_TOLERANCE_M


## Marcas vencidas saem da lista; o ponto está bloqueado se cai no raio de uma marca ativa.
func _is_blocked(point: Vector3) -> bool:
	if _blocked.is_empty():
		return false
	var frame: int = Engine.get_physics_frames()
	var active: Array = []
	var hit: bool = false
	for entry: Array in _blocked:
		if frame >= int(entry[1]):
			continue
		active.append(entry)
		if _flat_distance(entry[0] as Vector3, point) <= BLOCKED_RADIUS_M:
			hit = true
	_blocked = active
	return hit


func _cache_key(point: Vector3) -> Vector2i:
	return Vector2i(roundi(point.x / CACHE_CELL_M), roundi(point.z / CACHE_CELL_M))


func _too_close_to_any(point: Vector3, others: PackedVector3Array) -> bool:
	for other: Vector3 in others:
		if _flat_distance(point, other) < SAMPLE_MIN_SEPARATION_M:
			return true
	return false


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
