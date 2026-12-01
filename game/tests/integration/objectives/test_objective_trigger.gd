extends TestCase
## F5-004: ObjectiveTrigger, L2. Gatilho por interação (Interactable.interacted, ator no grupo "player"),
## por área (Area3D com física real, corpo no grupo "player") e por chamada explícita (pista lida).
## Autor: Gameplay Engineer.

const SETTLE_FRAMES: int = 3
const PLAYER_GROUP: StringName = &"player"


func _def(id: StringName, events: Array[StringName]) -> ObjectiveDefinition:
	var none: Array[StringName] = []
	var definition: ObjectiveDefinition = ObjectiveDefinition.new()
	definition.id = id
	definition.prerequisites = none
	definition.completion_events = events
	return definition


func _rig(root: Node3D, event_id: StringName) -> Array[Node]:
	# Retorna [manager, trigger, interactable, area]. Nomes fixos para os caminhos relativos do gatilho.
	var defs: Array[ObjectiveDefinition] = [_def(&"objetivo", [event_id] as Array[StringName])]
	var manager: ObjectiveManager = ObjectiveManager.new()
	manager.name = "Manager"
	manager.persist_id = &"objectives"
	manager.definitions = defs
	root.add_child(manager)
	var interactable: Interactable = Interactable.new()
	interactable.name = "Alvo"
	root.add_child(interactable)
	var area: Area3D = Area3D.new()
	area.name = "Area"
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(2.0, 2.0, 2.0)
	shape.shape = box
	area.add_child(shape)
	root.add_child(area)
	var trigger: ObjectiveTrigger = ObjectiveTrigger.new()
	trigger.name = "Gatilho"
	trigger.manager_path = NodePath("../Manager")
	trigger.event_id = event_id
	trigger.interactable_path = NodePath("../Alvo")
	trigger.area_path = NodePath("../Area")
	root.add_child(trigger)
	return [manager, trigger, interactable, area]


func _status_of(manager: ObjectiveManager) -> Enums.ObjectiveStatus:
	return manager.status(&"objetivo")


func test_interacao_de_jogador_dispara_o_evento() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var parts: Array[Node] = _rig(root, &"ev_interacao")
	var manager: ObjectiveManager = parts[0] as ObjectiveManager
	var interactable: Interactable = parts[2] as Interactable
	var player: Node3D = add_child_autofree(Node3D.new()) as Node3D
	player.add_to_group(PLAYER_GROUP)
	var context: InteractionContext = InteractionContext.new()
	context.actor = player
	interactable.interact(context)
	assert_eq(_status_of(manager), Enums.ObjectiveStatus.COMPLETED, "ator do grupo player conclui o objetivo")


func test_interacao_de_ator_sem_grupo_player_nao_dispara() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var parts: Array[Node] = _rig(root, &"ev_interacao")
	var manager: ObjectiveManager = parts[0] as ObjectiveManager
	var interactable: Interactable = parts[2] as Interactable
	var stranger: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var context: InteractionContext = InteractionContext.new()
	context.actor = stranger
	interactable.interact(context)
	assert_eq(_status_of(manager), Enums.ObjectiveStatus.ACTIVE, "ator fora do grupo player não conclui")


func test_area_com_corpo_do_jogador_dispara_o_evento() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var parts: Array[Node] = _rig(root, &"ev_area")
	var manager: ObjectiveManager = parts[0] as ObjectiveManager
	var body: CharacterBody3D = CharacterBody3D.new()
	var body_shape: CollisionShape3D = CollisionShape3D.new()
	var body_box: BoxShape3D = BoxShape3D.new()
	body_box.size = Vector3(0.5, 0.5, 0.5)
	body_shape.shape = body_box
	body.add_child(body_shape)
	body.add_to_group(PLAYER_GROUP)
	root.add_child(body)
	await wait_physics_frames(SETTLE_FRAMES)
	assert_eq(_status_of(manager), Enums.ObjectiveStatus.COMPLETED, "corpo do jogador dentro da área conclui")


func test_area_com_corpo_sem_grupo_player_nao_dispara() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var parts: Array[Node] = _rig(root, &"ev_area")
	var manager: ObjectiveManager = parts[0] as ObjectiveManager
	var body: CharacterBody3D = CharacterBody3D.new()
	var body_shape: CollisionShape3D = CollisionShape3D.new()
	var body_box: BoxShape3D = BoxShape3D.new()
	body_box.size = Vector3(0.5, 0.5, 0.5)
	body_shape.shape = body_box
	body.add_child(body_shape)
	root.add_child(body)
	await wait_physics_frames(SETTLE_FRAMES)
	assert_eq(_status_of(manager), Enums.ObjectiveStatus.ACTIVE, "corpo que não é o jogador não conclui")


func test_fire_envia_o_evento_e_repetir_nao_conclui_duas_vezes() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var parts: Array[Node] = _rig(root, &"ev_pista")
	var manager: ObjectiveManager = parts[0] as ObjectiveManager
	var trigger: ObjectiveTrigger = parts[1] as ObjectiveTrigger
	assert_true(trigger.fire(), "fire com manager e event_id devolve true")
	assert_eq(_status_of(manager), Enums.ObjectiveStatus.COMPLETED, "pista lida conclui")
	assert_true(trigger.fire(), "segundo fire ainda envia")
	assert_eq(_status_of(manager), Enums.ObjectiveStatus.COMPLETED, "continua concluído, sem efeito repetido")


func test_fire_sem_event_id_ou_manager_devolve_false() -> void:
	var root: Node3D = add_child_autofree(Node3D.new()) as Node3D
	var trigger: ObjectiveTrigger = ObjectiveTrigger.new()
	root.add_child(trigger)
	assert_false(trigger.fire(), "sem manager nem event_id não envia")
