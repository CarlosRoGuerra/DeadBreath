class_name ClueSpot
extends Interactable
## ClueSpot (L2, F5-007a): ponto de pista do capítulo 1 (NARRATIVE §6, CLUE-C1-01..04). Só lógica e sinal: não conhece
## áudio nem legenda. Dois jeitos de ler:
##   - "overheard" (conversa ouvida): uma área no cômodo; lida quando o jogador entra;
##   - "photo" e "recording": interativos (E); lidos ao interagir.
## Ler (uma vez por partida): emite clue_triggered (sem argumentos). A cena liga esse sinal ao play() de um ator de apresentação
## do próprio ponto (ch1_slice.tscn), e o LevelObjectiveWiring liga o mesmo sinal aos objetivos. Assim o L2 não cita camada
## de apresentação. Não emite NoiseEvent. Não é Saveable.
## Autor: Level Designer (F5-007a).

signal clue_triggered

const GROUP: StringName = &"clue_spot"
const PLAYER_GROUP: StringName = &"player"
const OVERHEARD: StringName = &"overheard"
const ZONE_SIZE: Vector3 = Vector3(3.0, 2.0, 3.0)
const BODY_SIZE: Vector3 = Vector3(0.4, 0.4, 0.4)
const INTERACT_LAYER: int = 16
const TRIGGER_LAYER: int = 128
const PLAYER_LAYER: int = 4
const LOG_CATEGORY: StringName = &"clue"

## Id da pista (CLUE-C1-01..04). Obrigatório.
@export var clue_id: StringName = &""
## overheard, photo ou recording.
@export var kind: StringName = &"overheard"

var _read: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	if clue_id.is_empty():
		Log.error(LOG_CATEGORY, "pista '%s' sem clue_id" % name)
	if kind == OVERHEARD:
		_add_zone()
	else:
		_add_body()


func can_interact(_context: InteractionContext) -> bool:
	return not _read


func interact(context: InteractionContext) -> void:
	if not can_interact(context):
		return
	interacted.emit(context.actor)
	read()


func has_been_read() -> bool:
	return _read


## Lê a pista. Devolve false se já tinha sido lida (ou se não há id).
func read() -> bool:
	if _read or clue_id.is_empty():
		return false
	_read = true
	clue_triggered.emit()
	return true


func _add_zone() -> void:
	var area: Area3D = Area3D.new()
	area.name = "Zone"
	area.collision_layer = TRIGGER_LAYER
	area.collision_mask = PLAYER_LAYER
	add_child(area)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = ZONE_SIZE
	shape.shape = box
	area.add_child(shape)
	area.body_entered.connect(_on_body_entered)


func _add_body() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = INTERACT_LAYER
	body.collision_mask = 0
	add_child(body)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = BODY_SIZE
	shape.shape = box
	body.add_child(shape)


func _on_body_entered(body: Node3D) -> void:
	if body != null and body.is_in_group(PLAYER_GROUP):
		read()
