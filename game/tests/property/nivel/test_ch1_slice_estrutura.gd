extends TestCase
## F5-007a: estrutura da cena jogável do capítulo 1 (content/levels/ch1_slice.tscn). Barato (suíte padrão): cena carrega
## com os sistemas, o LevelSlots instancia esconderijos, pistas, portas, pickups e o Observer nos marcadores, e a ligação
## dos gatilhos de objetivo está completa. O fluxo (eventos, checkpoint e fim) está em property/nivel/test_ch1_slice_fluxo.gd.
## Autor: Level Designer (F5-007a).

const Fx := preload("res://tests/property/nivel/fixtures/ch1_slice_fixture.gd")
const EXPECTED_HIDEABLES: int = 3
const EXPECTED_CLUES: int = 4
const EXPECTED_DOORS: int = 9
const EXPECTED_PICKUPS: int = 7
const EXPECTED_WIRED: int = 7
const EXPECTED_CHECKPOINTS: int = 3
const EXPECTED_DEFINITIONS: int = 3
const HIDE_TYPES: Array[StringName] = [&"wardrobe", &"under_bed", &"behind_furniture"]

var _saved_dir: String = ""


func before_each() -> void:
	_saved_dir = SaveService.base_dir
	SaveService.base_dir = tmp_dir()


func after_each() -> void:
	SaveService.base_dir = _saved_dir


func test_cena_carrega_com_todos_os_sistemas_do_slice() -> void:
	var slice: Dictionary = Fx.open(self)
	var root: Node = slice["root"] as Node
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	for node_name: String in ["Level", "LevelSlots", "ObjectiveManager", "LevelObjectiveWiring", "CheckpointManager",
			"CaptureScreen", "AdaptiveMusic", "ObjectiveHint", "InventoryPanel", "SliceEnd", "AcousticWorld", "PauseMenu"]:
		assert_not_null(root.get_node_or_null(node_name), "o slice tem o nó %s" % node_name)
	assert_not_null(slice["player"], "o jogador está no nível (PlayerSpawn)")
	var manager: ObjectiveManager = slice["manager"] as ObjectiveManager
	assert_eq(manager.persist_id, &"objectives_ch1", "o ObjectiveManager tem persist_id")
	assert_eq(manager.active_objectives().size() >= 1, true, "há objetivo ativo no início (ch1_find_key)")
	var checkpoints: Array[Node] = root.find_children("*", "CheckpointTrigger", false, false)
	assert_eq(checkpoints.size(), EXPECTED_CHECKPOINTS, "três CheckpointTriggers (início, corredor, hall)")
	await release_and_flush(root)


func test_esconderijos_sao_instanciados_nos_slots_com_persist_id_unico() -> void:
	var slice: Dictionary = Fx.open(self)
	var root: Node = slice["root"] as Node
	var slots: LevelSlots = slice["slots"] as LevelSlots
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	var hides: Array[Hideable] = slots.get_hideables()
	assert_eq(hides.size(), EXPECTED_HIDEABLES, "três esconderijos instanciados")
	var ids: Array[String] = []
	for hide: Hideable in hides:
		assert_true(HIDE_TYPES.has(hide.hide_type), "tipo conhecido: %s" % hide.hide_type)
		assert_true(String(hide.persist_id).begins_with("hide_"), "persist_id de esconderijo em %s" % hide.name)
		assert_false(ids.has(String(hide.persist_id)), "persist_id único: %s" % hide.persist_id)
		ids.append(String(hide.persist_id))
		assert_eq(hide.get_parent().is_in_group(&"hideable_slot"), true, "%s nasce num hideable_slot" % hide.name)
		assert_not_null(hide.get_node_or_null("InteractBody"), "%s tem colisor de interação" % hide.name)
		assert_eq(hide.is_in_group(Hideable.GROUP), true, "%s está no grupo hideable (a IA o acha)" % hide.name)
	await release_and_flush(root)


func test_pistas_portas_recursos_e_observer_sao_instanciados() -> void:
	var slice: Dictionary = Fx.open(self)
	var root: Node = slice["root"] as Node
	var slots: LevelSlots = slice["slots"] as LevelSlots
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	assert_eq(root.get_tree().get_nodes_in_group(ClueSpot.GROUP).size(), EXPECTED_CLUES, "quatro pistas na cena (ClueSpot)")
	assert_eq(slots.get_doors().size(), EXPECTED_DOORS, "nove portas")
	assert_eq(slots.get_pickups().size(), EXPECTED_PICKUPS, "sete pickups (duas chaves)")
	var enemies: Array[EnemyController] = slots.get_enemies()
	assert_eq(enemies.size(), 1, "um Observer no enemy_slot")
	if enemies.size() == 1:
		assert_eq(enemies[0].enemy_id, &"observer", "enemy_id observer")
		assert_eq(enemies[0].route_id, &"observer", "route_id observer")
		assert_eq(enemies[0].patrol_route().size(), 7, "o Observer carrega a ronda de 7 pontos")
	await release_and_flush(root)


func test_ligacao_de_objetivo_esta_completa() -> void:
	var slice: Dictionary = Fx.open(self)
	var root: Node = slice["root"] as Node
	var wiring: LevelObjectiveWiring = slice["wiring"] as LevelObjectiveWiring
	var manager: ObjectiveManager = slice["manager"] as ObjectiveManager
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	assert_eq(wiring.wired_count(), EXPECTED_WIRED, "os sete gatilhos de objetivo do nível estão ligados")
	assert_eq(manager.kind_of(&"ch1_exit_house"), &"main", "ch1_exit_house é principal")
	assert_not_null(Fx.zone(wiring, Fx.ZONE_SHORT), "zona da rota curta")
	assert_not_null(Fx.zone(wiring, Fx.ZONE_LONG), "zona da rota longa")
	assert_not_null(Fx.zone(wiring, Fx.ZONE_EXIT), "zona de saída")
	await release_and_flush(root)

## GAME-021 (F5-005c): nenhum gatilho de checkpoint a menos de 1,5 m de um esconderijo. O HidingComponent não é salvo, então
## um checkpoint feito com o jogador escondido voltaria com a respiração abafada fora do esconderijo.
func test_nenhum_checkpoint_a_menos_de_1_5_m_de_um_esconderijo() -> void:
	var slice: Dictionary = Fx.open(self)
	var root: Node = slice["root"] as Node
	await wait_physics_frames(Fx.SETTLE_FRAMES)
	var hide_points: Array[Vector3] = []
	for node: Node in root.get_tree().get_nodes_in_group(&"hideable_slot"):
		var marker: Node3D = node as Node3D
		if marker != null and root.is_ancestor_of(marker):
			hide_points.append(marker.global_position)
	assert_eq(hide_points.size(), EXPECTED_HIDEABLES, "três marcadores de esconderijo para comparar")
	var triggers: Array[Node] = root.find_children("*", "CheckpointTrigger", true, false)
	assert_eq(triggers.size(), EXPECTED_CHECKPOINTS, "três gatilhos de checkpoint para comparar")
	for trigger: Node in triggers:
		var area: Node3D = trigger as Node3D
		for point: Vector3 in hide_points:
			var flat: float = Vector2(area.global_position.x - point.x, area.global_position.z - point.z).length()
			assert_true(flat >= 1.5, "%s está a %.2f m de um esconderijo (mínimo 1,5 m, GAME-021)" % [area.name, flat])
	await release_and_flush(root)
