class_name CheckpointManager
extends Node
## CheckpointManager (L2, COMPONENT_CONTRACTS §12, DATA_STRUCTURES §6, SYSTEM_ARCHITECTURE §8 e §14; F5-005b). Um por nível.
## reach(checkpoint_id) monta o estado (DATA §6) e grava o envelope pelo SaveService, com escrita atômica.
## restore_last() lê o último snapshot do capítulo, abre com SnapshotSchema.open_envelope e aplica nos passos 4 a 8 da
## sequência de captura (PER-06). Os passos 1 a 3 (trava, sequência, transição) são da CaptureScreen, que chama
## begin_capture() no passo 1.
##
## Estado gravado (DATA §6): rng_states (físio, clima, acústica e um por inimigo), player (posição, rotação, postura,
## fisiologia, respiração, monitor de ameaça), inventory e objectives (Saveables próprios), world (os outros Saveables do
## nível, por persist_id), environment_state (vazio na F5), consumed_pickups e pickup_quantities, enemies_initial_state
## e difficulty_metrics.
##
## Decisões (F5-005b):
## - Recusa (versão maior, hash errado, engine diferente, JSON corrompido): nada é aplicado, Log.error, restore_failed e
##   restore_last devolve false. A CaptureScreen oferece o reinício do capítulo (SYSTEM_ARCHITECTURE §14).
## - Pickups: o pickup pego sai do mundo (queue_free, como sempre). O checkpoint guarda quais foram consumidos; na
##   restauração o que foi pego depois do checkpoint volta ao mundo (respawn a partir do catálogo montado na abertura do
##   nível) e o consumido antes não volta. Não duplica item: o inventário volta ao estado do checkpoint junto.
## - Inimigos: voltam ao EnemyInitialState (posição de quando o checkpoint foi gravado, PATROL) e ao RNG gravado.
## - Métricas de dificuldade: o contador de capturas não volta atrás na recarga (é o histórico da sessão); o snapshot
##   guarda o valor para completude, mas a restauração não o aplica.
## - Logs da categoria "capture": "passo N/8: ..." (PER-06). Os 8 passos são registrados na ordem da sequência.
## - Esta classe conhece o jogador (PlayerRoot) e os inimigos; a CaptureScreen só conhece esta classe.
## Autor: Software Architect (F5-005b).

signal checkpoint_saved(checkpoint_id: StringName)
signal restore_started()
signal restore_finished()
## Snapshot recusado (SYSTEM_ARCHITECTURE §14): nada foi aplicado.
signal restore_failed(reason: StringName)

const GROUP: StringName = &"checkpoint_manager"
const LOG_CATEGORY: StringName = &"checkpoint"
const CAPTURE_LOG: StringName = &"capture"
const STEP_COUNT: int = 8
const PICKUP_SCENE: PackedScene = preload("res://components/world/pickup.tscn")
const SLOT_SUFFIX: String = "_checkpoint"
const UNNAMED_CHAPTER: String = "unnamed"
const AI_RNG_PREFIX: String = "ai_"
const PHYSIOLOGY_RNG_KEY: String = "physiology"
const RNG_STATE_FIELD: String = "rng_state"
const REQUIRED_KEYS: PackedStringArray = [
	"rng_states", "player", "inventory", "objectives", "world", "environment_state", "consumed_pickups",
	"pickup_quantities", "enemies_initial_state", "difficulty_metrics",
]
const MAP_KEYS: PackedStringArray = ["rng_states", "player", "world", "pickup_quantities", "enemies_initial_state"]

var capture_count: int = 0

var _last_checkpoint: StringName = &""
var _restoring: bool = false
var _catalog: Array[Dictionary] = []
var _catalog_ready: bool = false
var _chapter_time_s: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	_build_catalog.call_deferred()


func _physics_process(delta: float) -> void:
	_chapter_time_s += delta


## Os nós do nível (o pai deste gerenciador).
func scope() -> Node:
	return get_parent() if get_parent() != null else self


## Slot do último checkpoint do capítulo (um slot por capítulo, sobrescrito a cada checkpoint).
func slot_name() -> StringName:
	var chapter: String = String(GameState.chapter_id)
	if chapter.is_empty():
		chapter = UNNAMED_CHAPTER
	return StringName(chapter + SLOT_SUFFIX)


func has_checkpoint() -> bool:
	return SaveService.has_slot(slot_name())


func is_restoring() -> bool:
	return _restoring


func last_checkpoint_id() -> StringName:
	return _last_checkpoint


func chapter_time_s() -> float:
	return _chapter_time_s


## Passo 1 da captura (COMPONENT_CONTRACTS §12): trava a entrada do jogador. A CaptureScreen chama no início da captura.
func begin_capture() -> void:
	capture_count += 1
	var player: PlayerRoot = _player()
	if player != null:
		player.set_input_locked(true)
	Log.info(CAPTURE_LOG, _step_text(1, "entrada travada"))


## Grava o checkpoint. A fila de sons pendentes é resolvida antes (o estado não guarda eventos). Falha de gravação: Log.error
## e o arquivo anterior continua válido (PER-09).
func reach(checkpoint_id: StringName) -> void:
	if _restoring:
		Log.warn(LOG_CATEGORY, "checkpoint '%s' ignorado: restauração em curso" % checkpoint_id)
		return
	if not _catalog_ready:
		_build_catalog()
	var acoustic: AcousticWorld = _acoustic()
	if acoustic != null:
		acoustic.flush()
	var state: Dictionary = build_state()
	if state.is_empty():
		Log.error(LOG_CATEGORY, "checkpoint '%s' não gravado: sem jogador no nível" % checkpoint_id)
		return
	var envelope: Dictionary = SnapshotSchema.build_envelope(GameState.chapter_id, checkpoint_id, _timestamp(),
			_engine_version(), state)
	if envelope.is_empty():
		Log.error(LOG_CATEGORY, "checkpoint '%s' não montado (estado com tipo não nativo)" % checkpoint_id)
		return
	var err: Error = SaveService.write_json(slot_name(), envelope)
	if err != OK:
		Log.error(LOG_CATEGORY, "checkpoint '%s' não gravado (%s); o snapshot anterior continua válido" % [
			checkpoint_id, error_string(err)])
		return
	_last_checkpoint = checkpoint_id
	checkpoint_saved.emit(checkpoint_id)
	EventBus.checkpoint_reached.emit(checkpoint_id)
	Log.info(LOG_CATEGORY, "checkpoint '%s' gravado" % checkpoint_id)


## Estado do DATA §6 (sem o envelope). Público para os testes de completude (PER-07).
func build_state() -> Dictionary:
	var player: PlayerRoot = _player()
	if player == null:
		return {}
	var physiology_fields: Dictionary = player.get_physiology().to_dict()
	var rng: Dictionary = {PHYSIOLOGY_RNG_KEY: int(str(physiology_fields[RNG_STATE_FIELD]))}
	physiology_fields.erase(RNG_STATE_FIELD)
	var acoustic: AcousticWorld = _acoustic()
	if acoustic != null:
		rng.merge(acoustic.get_rng_states())
	var enemies: Dictionary = {}
	for enemy: EnemyController in _enemies():
		enemies[enemy.enemy_id] = {
			"spawn_position": enemy.global_position,
			"state": int(Enums.EnemyState.PATROL),
		}
		rng["%s%s" % [AI_RNG_PREFIX, enemy.enemy_id]] = enemy.get_rng_state()
	var inventory: InventoryComponent = player.get_inventory()
	var objectives: ObjectiveManager = _objectives()
	var world: Dictionary = SaveableRegistry.save_all(scope(), _excluded_ids(player))
	var consumed: Array = []
	var quantities: Dictionary = {}
	var live: Dictionary = _live_pickups()
	for record: Dictionary in _catalog:
		var persist_id: StringName = record["persist_id"]
		if live.has(persist_id):
			quantities[persist_id] = (live[persist_id] as Pickup).quantity
		else:
			consumed.append(persist_id)
	return {
		"rng_states": rng,
		"player": {
			"position": player.global_position,
			"rotation_y": player.rotation.y,
			"stance": int(player.get_motor().get_stance()),
			"physiology": physiology_fields,
			"breath": player.get_breath_emitter().to_dict(),
			"threat_monitor": player.get_threat_monitor().to_dict(),
		},
		"inventory": inventory.save_state(),
		"objectives": objectives.save_state() if objectives != null else {},
		"world": world,
		"environment_state": {},
		"consumed_pickups": consumed,
		"pickup_quantities": quantities,
		"enemies_initial_state": enemies,
		"difficulty_metrics": {"captures": capture_count, "chapter_time_s": _chapter_time_s},
	}


## Restaura o último checkpoint do capítulo: passos 4 a 8. Devolve false sem aplicar nada se o snapshot foi recusado ou
## não existe (Log.error e restore_failed).
func restore_last() -> bool:
	if _restoring:
		Log.warn(LOG_CATEGORY, "restauração já em curso; nova ignorada")
		return false
	if not _catalog_ready:
		_build_catalog()
	var envelope: Dictionary = SaveService.read_json(slot_name())
	if envelope.is_empty():
		_refuse(SnapshotSchema.EMPTY)
		return false
	var opened: SnapshotOpenResult = SnapshotSchema.open_envelope(envelope, _engine_version())
	if not opened.is_ok():
		_refuse(opened.reason)
		return false
	if not _shape_ok(opened.state):
		_refuse(SnapshotSchema.BAD_ENVELOPE)
		return false
	var player: PlayerRoot = _player()
	if player == null:
		_refuse(&"no_player")
		return false
	_restoring = true
	restore_started.emit()
	_apply(opened.state, player, opened.checkpoint_id)
	_restoring = false
	restore_finished.emit()
	return true


## Passos 4 a 8 (COMPONENT_CONTRACTS §12), nesta ordem.
func _apply(state: Dictionary, player: PlayerRoot, checkpoint_id: StringName) -> void:
	var rng: Dictionary = state["rng_states"]
	var exclude: Array[StringName] = _excluded_ids(player)
	Log.info(CAPTURE_LOG, _step_text(4, "snapshot '%s' carregado" % checkpoint_id))
	var inventory_state: Dictionary = state["inventory"]
	player.get_inventory().load_state(inventory_state)
	Log.info(CAPTURE_LOG, _step_text(5, "inventário restaurado"))
	var objectives: ObjectiveManager = _objectives()
	if objectives != null:
		var objectives_state: Dictionary = state["objectives"]
		objectives.load_state(objectives_state)
	Log.info(CAPTURE_LOG, _step_text(6, "objetivos restaurados"))
	_restore_player(player, state["player"], rng)
	var world: Dictionary = state["world"]
	_release_hand(player)
	var applied: int = SaveableRegistry.load_all(scope(), world, exclude)
	_regrab(player, world)
	_restore_pickups(state)
	Log.info(CAPTURE_LOG, _step_text(7, "mundo e jogador restaurados (%d saveables)" % applied))
	var enemies: Dictionary = state["enemies_initial_state"]
	_restore_enemies(enemies, rng)
	var acoustic: AcousticWorld = _acoustic()
	if acoustic != null:
		acoustic.set_rng_states(rng)
	player.set_input_locked(false)
	Log.info(CAPTURE_LOG, _step_text(8, "inimigos reiniciados, RNG restaurado, entrada liberada"))


func _restore_player(player: PlayerRoot, data: Dictionary, rng: Dictionary) -> void:
	var position: Vector3 = data["position"]
	player.teleport_to(position)
	var yaw: float = data["rotation_y"]
	player.rotation.y = yaw
	var stance: int = int(data["stance"])
	player.get_motor().set_stance_for_restore(stance as Enums.Stance)
	var physiology_data: Dictionary = (data["physiology"] as Dictionary).duplicate()
	physiology_data[RNG_STATE_FIELD] = str(int(rng[PHYSIOLOGY_RNG_KEY]))
	player.get_physiology().from_dict(physiology_data)
	var breath_data: Dictionary = data["breath"]
	player.get_breath_emitter().from_dict(breath_data)
	var monitor_data: Dictionary = data["threat_monitor"]
	player.get_threat_monitor().from_dict(monitor_data)


## Pickups: consumidos antes do checkpoint saem do mundo; os de antes que o checkpoint marca como presentes voltam, com a
## quantidade gravada; o que foi pego depois do checkpoint é respawnado a partir do catálogo.
func _restore_pickups(state: Dictionary) -> void:
	var consumed: Array = state["consumed_pickups"]
	var quantities: Dictionary = state["pickup_quantities"]
	var live: Dictionary = _live_pickups()
	for record: Dictionary in _catalog:
		var persist_id: StringName = record["persist_id"]
		var pickup: Pickup = live.get(persist_id, null) as Pickup
		if consumed.has(persist_id):
			if pickup != null:
				pickup.queue_free()
			continue
		if pickup == null:
			pickup = _respawn(record)
		if pickup != null and quantities.has(persist_id):
			var quantity: int = int(quantities[persist_id])
			pickup.quantity = quantity


## Arremessáveis (F5-005c): se o jogador tem um na mão, solta antes de restaurar o mundo (sem isso, o objeto ficaria em dois
## lugares). Com a mão presa (sem espaço para soltar), avisa e o objeto continua na mão.
func _release_hand(player: PlayerRoot) -> void:
	var hold: PlayerHold = player.get_hold()
	if hold == null or not hold.is_holding():
		return
	var held: Throwable = hold.get_held()
	if not hold.drop_held():
		Log.warn(LOG_CATEGORY, "mão presa: '%s' não pode ser solto; a restauração não o move" % held.persist_id)


## Depois do mundo: se o checkpoint gravou um arremessável na mão, a mão o pega de volta (uma vez, sem duplicar).
func _regrab(player: PlayerRoot, world: Dictionary) -> void:
	var hold: PlayerHold = player.get_hold()
	if hold == null:
		return
	for node: Node in _scope_nodes(Throwable.SAVEABLE_GROUP):
		var item: Throwable = node as Throwable
		if item == null or not world.has(item.persist_id):
			continue
		var item_state: Dictionary = world[item.persist_id]
		if not bool(item_state.get("held", false)):
			continue
		if not hold.try_pick(item):
			Log.warn(LOG_CATEGORY, "'%s' estava na mão no checkpoint, mas a mão está ocupada; fica livre" % item.persist_id)


func _respawn(record: Dictionary) -> Pickup:
	var pickup: Pickup = PICKUP_SCENE.instantiate() as Pickup
	if pickup == null:
		Log.error(LOG_CATEGORY, "cena do pickup não instanciou; '%s' não volta" % record["persist_id"])
		return null
	var persist_id: StringName = record["persist_id"]
	pickup.persist_id = persist_id
	pickup.item_id = record["item_id"]
	pickup.quantity = int(record["quantity"])
	pickup.name = String(persist_id)
	var parent: Node = record["parent"] as Node
	parent.add_child(pickup)
	pickup.global_transform = record["transform"]
	return pickup


func _restore_enemies(enemies: Dictionary, rng: Dictionary) -> void:
	for enemy: EnemyController in _enemies():
		var entry: Dictionary = {}
		if enemies.has(enemy.enemy_id):
			entry = enemies[enemy.enemy_id] as Dictionary
		var spawn: Vector3 = entry.get("spawn_position", enemy.global_position)
		var state_value: int = int(entry.get("state", int(Enums.EnemyState.PATROL)))
		var initial: EnemyInitialState = EnemyInitialState.new()
		initial.spawn_position = spawn
		initial.state = state_value as Enums.EnemyState
		enemy.reset_to(initial)
		var key: String = "%s%s" % [AI_RNG_PREFIX, enemy.enemy_id]
		if rng.has(key):
			enemy.set_rng_state(int(rng[key]))
		else:
			Log.warn(LOG_CATEGORY, "inimigo '%s' sem RNG no snapshot; fica com a semente" % enemy.enemy_id)


## Catálogo dos pickups do nível (posição, parent, item e quantidade de origem), para o respawn. Montado depois do _ready.
func _build_catalog() -> void:
	if _catalog_ready or not is_inside_tree():
		return
	_catalog_ready = true
	_catalog.clear()
	var seen: Dictionary = {}
	for node: Node in _scope_nodes(Pickup.GROUP):
		var pickup: Pickup = node as Pickup
		if pickup == null or pickup.is_queued_for_deletion() or pickup.persist_id.is_empty():
			continue
		if seen.has(pickup.persist_id):
			Log.error(LOG_CATEGORY, "pickup '%s' com persist_id repetido; fica fora do catálogo" % pickup.persist_id)
			continue
		seen[pickup.persist_id] = true
		_catalog.append({
			"persist_id": pickup.persist_id,
			"item_id": pickup.item_id,
			"quantity": pickup.quantity,
			"parent": pickup.get_parent(),
			"transform": pickup.global_transform,
		})


func _live_pickups() -> Dictionary:
	var live: Dictionary = {}
	for node: Node in _scope_nodes(Pickup.GROUP):
		var pickup: Pickup = node as Pickup
		if pickup == null or pickup.is_queued_for_deletion() or pickup.persist_id.is_empty():
			continue
		live[pickup.persist_id] = pickup
	return live


## Ids que o checkpoint trata à parte (inventário e objetivos têm passo próprio na sequência).
func _excluded_ids(player: PlayerRoot) -> Array[StringName]:
	var exclude: Array[StringName] = [SaveableRegistry.persist_id_of(player.get_inventory())]
	var objectives: ObjectiveManager = _objectives()
	if objectives != null:
		exclude.append(SaveableRegistry.persist_id_of(objectives))
	return exclude


func _refuse(reason: StringName) -> void:
	Log.error(LOG_CATEGORY, "snapshot recusado (%s); estado mantido, o reinício do capítulo é a saída" % reason)
	restore_failed.emit(reason)


## Confere a forma do estado depois da abertura (SnapshotSchema só confere o envelope e os tipos nativos).
func _shape_ok(state: Dictionary) -> bool:
	for key: String in REQUIRED_KEYS:
		if not state.has(key):
			return false
	for key: String in MAP_KEYS:
		if typeof(state[key]) != TYPE_DICTIONARY:
			return false
	return typeof(state["consumed_pickups"]) == TYPE_ARRAY and typeof(state["inventory"]) == TYPE_DICTIONARY \
			and typeof(state["objectives"]) == TYPE_DICTIONARY and typeof(state["difficulty_metrics"]) == TYPE_DICTIONARY


func _step_text(step: int, text: String) -> String:
	return "passo %d/%d: %s" % [step, STEP_COUNT, text]


func _engine_version() -> String:
	return SnapshotSchema.engine_version_string(Engine.get_version_info())


func _timestamp() -> String:
	return Time.get_datetime_string_from_system(true) + "Z"


## Nós do grupo que são descendentes do nível (o pai deste gerenciador).
func _scope_nodes(group: StringName) -> Array[Node]:
	var found: Array[Node] = []
	var root: Node = scope()
	if not root.is_inside_tree():
		return found
	for node: Node in root.get_tree().get_nodes_in_group(group):
		if root.is_ancestor_of(node):
			found.append(node)
	return found


func _player() -> PlayerRoot:
	for node: Node in _scope_nodes(PlayerRoot.PLAYER_GROUP):
		var player: PlayerRoot = node as PlayerRoot
		if player != null:
			return player
	return null


func _enemies() -> Array[EnemyController]:
	var found: Array[EnemyController] = []
	for node: Node in _scope_nodes(EnemyController.GROUP):
		var enemy: EnemyController = node as EnemyController
		if enemy != null:
			found.append(enemy)
	return found


func _acoustic() -> AcousticWorld:
	for node: Node in _scope_nodes(AcousticWorld.GROUP):
		var acoustic: AcousticWorld = node as AcousticWorld
		if acoustic != null:
			return acoustic
	return null


func _objectives() -> ObjectiveManager:
	for node: Node in SaveableRegistry.collect(scope()):
		var objectives: ObjectiveManager = node as ObjectiveManager
		if objectives != null:
			return objectives
	return null
