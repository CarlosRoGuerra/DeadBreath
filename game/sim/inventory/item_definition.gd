class_name ItemDefinition
extends Resource
## ItemDefinition (L1, DATA_STRUCTURES §4, F5-003): definição de um item do inventário, em Resource (content/data/items/).
## charges é o número de cargas (doses) de UMA unidade: bombinha = 3, água = 1. Itens sem uso têm charges = 1 e
## categoria que não é de uso (key, distraction, document, tool).
## Sem Node e sem autoload (ARC-03).

const CATEGORY_MEDICATION: StringName = &"medication"
const CATEGORY_CONSUMABLE: StringName = &"consumable"

@export var id: StringName = &""
## Chave de texto da interface (a tabela pt-BR ainda não existe para itens: a apresentação usa o nome pelo id).
@export var name_key: StringName = &""
## medication, consumable, key, tool, document ou distraction.
@export var category: StringName = &""
@export var stackable: bool = false
## Unidades por pilha (só vale com stackable). Sem empilhamento, cada unidade ocupa um slot.
@export var max_stack: int = 1
## Cargas (doses) por unidade.
@export var charges: int = 1
## Ruído do uso em dB a 1 m (DATA §1.3 e §1.7). 0 = sem ruído próprio.
@export var use_noise_db: float = 0.0


## Itens de medicação e consumíveis podem ser usados (Q ou botão da lista). O efeito é decidido pelo mediador do jogador.
func is_usable() -> bool:
	return category == CATEGORY_MEDICATION or category == CATEGORY_CONSUMABLE
