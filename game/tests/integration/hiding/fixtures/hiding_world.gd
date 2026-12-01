extends RefCounted
## Fixture dos testes de esconderijo (F5-002). Pasta "fixtures": o runner não a descobre. Monta o mundo de teste por
## código (piso de navmesh, paredes, esconderijos greybox de content/hideables, Observer e jogador real). Só dado de
## teste. Autor: Gameplay Engineer (F5-002).

const WARDROBE_SCENE: PackedScene = preload("res://content/hideables/hideable_wardrobe.tscn")
const UNDER_BED_SCENE: PackedScene = preload("res://content/hideables/hideable_under_bed.tscn")
const BEHIND_SCENE: PackedScene = preload("res://content/hideables/hideable_behind_furniture.tscn")
const FAKE_ACTOR: GDScript = preload("res://tests/integration/hiding/fixtures/fake_hide_actor.gd")
const EnemyWorld := preload("res://tests/integration/enemy/fixtures/enemy_test_world.gd")
const PlayerWorld := preload("res://tests/integration/player/fixtures/player_world.gd")

const KIND_SCENES: Dictionary = {
	&"wardrobe": WARDROBE_SCENE,
	&"under_bed": UNDER_BED_SCENE,
	&"behind_furniture": BEHIND_SCENE,
}
const LAMP_HEIGHT_M: float = 3.0
const LAMP_ENERGY: float = 2.0
const LAMP_RANGE_M: float = 10.0


## Esconderijo do tipo kind (wardrobe, under_bed, behind_furniture) com a origem (aproximação) em at e o persist_id dado.
static func spawn_hideable(container: Node, kind: StringName, at: Vector3, persist_id: StringName) -> Hideable:
	var packed: PackedScene = KIND_SCENES[kind] as PackedScene
	var hideable: Hideable = packed.instantiate() as Hideable
	hideable.persist_id = persist_id
	hideable.position = at
	container.add_child(hideable)
	return hideable


## Ator falso que só recebe o pedido de interação (request_hide).
static func spawn_fake_actor(container: Node3D) -> FakeHideActor:
	var actor: FakeHideActor = FAKE_ACTOR.new() as FakeHideActor
	container.add_child(actor)
	return actor


## Luz de teto sobre o ponto, para o jogador e os alvos terem exposição à luz.
static func add_lamp(container: Node3D, at: Vector3) -> OmniLight3D:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.position = at + Vector3(0.0, LAMP_HEIGHT_M, 0.0)
	lamp.light_energy = LAMP_ENERGY
	lamp.omni_range = LAMP_RANGE_M
	container.add_child(lamp)
	return lamp


## Piso de navmesh grande (meia-largura half_m) e o piso físico, como nos testes do inimigo.
static func floor(container: Node3D, half_m: float) -> void:
	EnemyWorld.navigation_floor(container, half_m)


## Rota de patrulha (marcadores) com o route_id dado.
static func route(container: Node3D, route_id: StringName, points: PackedVector3Array) -> void:
	EnemyWorld.add_route(container, route_id, points)
