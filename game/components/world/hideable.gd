class_name Hideable
extends Interactable
## Hideable (L2, COMPONENT_CONTRACTS §9; F5-002): esconderijo do jogador (guarda-roupa, debaixo da cama, atrás de móvel).
## A origem do nó é o ponto de aproximação (de pé, na frente do esconderijo): é dali que o jogador entra e para onde a
## IA vai inspecionar. O filho HidePoint (Marker3D) é o lugar onde o jogador fica escondido.
##
## Ocupação: quem entra chama occupy() (ruído de entrada); quem sai chama vacate() (ruído de saída). A ocupação é
## interna ao esconderijo: a IA nunca a lê (AI-06). A IA só pergunta com inspect(by_enemy_id): se houver jogador dentro
## e o esconderijo for inspecionável, emite discovered (o HidingComponent força a saída, o jogador vai para o
## ponto de aproximação, junto do inimigo) e devolve true. Não achou: false, sem efeito.
##
## Interação: Interactable.interact passa o pedido ao ator (PlayerRoot, método request_hide), que é quem sabe se o
## jogador já está escondido. Este componente não conhece o jogador (ARC-06 e FW-INV-1).
##
## Ruído (STEALTH_SYSTEM §2.1): o emissor filho usa a fonte "player_hideable" (som causado pelo jogador: não o assusta,
## pela regra "o próprio barulho não assusta"). Categoria FURNITURE. Sem AcousticWorld, o NoiseEmitter avisa uma vez.
## Grupo "hideable" e metadado persist_id (contrato §8.1, ENM-INV-2): o EnemyController acha o esconderijo por eles.
## Autor: Gameplay Engineer + AI Engineer (F5-002).

signal discovered(by_enemy_id: StringName)

const GROUP: StringName = &"hideable"
const PERSIST_META: StringName = &"persist_id"
const NOISE_SOURCE: StringName = &"player_hideable"
const HIDE_POINT_NAME: String = "HidePoint"
const EMITTER_NAME: String = "NoiseEmitter"
const LOG_CATEGORY: StringName = &"hiding"

## Tipo do esconderijo (wardrobe, under_bed, behind_furniture): rótulo de dados e de level design.
@export var hide_type: StringName = &""
## Ocultação 0..1 que o jogador escondido recebe (PerceivableTarget.set_concealment). 1 = proteção total.
@export_range(0.0, 1.0) var visual_protection: float = 1.0
## Ruído ao entrar e ao sair, dB a 1 m (categoria FURNITURE). 0 não emite.
@export var enter_noise_db: float = 55.0
@export var exit_noise_db: float = 55.0
## Atenuação (dB) dos sons do corpo do jogador escondido (BreathEmitter).
@export var muffle_db: float = 6.0
## Se falso, a IA nunca acha o jogador aqui (inspect devolve false).
@export var inspectable: bool = true
## Identificador estável (ARC-02). Vai para a meta persist_id no _ready.
@export var persist_id: StringName = &""

var _occupied: bool = false
var _noise: NoiseEmitter = null


func _ready() -> void:
	add_to_group(GROUP)
	if persist_id.is_empty():
		Log.error(LOG_CATEGORY, "esconderijo '%s' sem persist_id; a IA não o inspeciona" % [name])
	else:
		set_meta(PERSIST_META, persist_id)
	_noise = get_node_or_null(EMITTER_NAME) as NoiseEmitter
	if _noise == null:
		_noise = NoiseEmitter.new()
		_noise.name = EMITTER_NAME
		add_child(_noise)
	_noise.source_id = NOISE_SOURCE


## Posição de esconderijo: o HidePoint do filho, ou a origem do nó se não houver.
func get_hide_position() -> Vector3:
	var point: Node3D = get_node_or_null(HIDE_POINT_NAME) as Node3D
	if point != null:
		return point.global_position
	return global_position


## Ponto de aproximação (de onde se entra e se sai, e onde a IA inspeciona): a origem do nó.
func get_approach_position() -> Vector3:
	return global_position


func is_occupied() -> bool:
	return _occupied


## Marca o esconderijo como ocupado e emite o ruído de entrada. Falso se já estava ocupado.
func occupy() -> bool:
	if _occupied:
		return false
	_occupied = true
	_emit_sound(enter_noise_db)
	return true


## Libera o esconderijo e emite o ruído de saída. Sem ocupante, não faz nada.
func vacate() -> void:
	if not _occupied:
		return
	_occupied = false
	_emit_sound(exit_noise_db)


## Pedido de interação: o ator (PlayerRoot) decide entrar ou sair. Sem o método, nada acontece.
func interact(context: InteractionContext) -> void:
	interacted.emit(context.actor)
	if context.actor != null and context.actor.has_method(&"request_hide"):
		context.actor.call(&"request_hide", self)


## Pergunta do inimigo (ENM-INV-2). Só responde com a presença de jogador, que o inimigo nunca vê diretamente: achou
## o jogador escondido → discovered (o ocupante sai) e true. A decisão de inspecionar não depende da ocupação (AI-06).
func inspect(by_enemy_id: StringName) -> bool:
	if not inspectable or not _occupied:
		return false
	discovered.emit(by_enemy_id)
	return true


func _emit_sound(level_db: float) -> void:
	if level_db <= 0.0 or _noise == null:
		return
	_noise.emit_noise(Enums.NoiseCategory.FURNITURE, level_db, 0.0, &"")
