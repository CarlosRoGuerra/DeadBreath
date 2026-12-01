class_name ObjectiveDefinition
extends Resource
## ObjectiveDefinition (L1, DATA_STRUCTURES §4, F5-004). Definição de um objetivo, em .tres.
## Campos do contrato atual: prerequisites (AND, do objetivo inteiro), completion_events (OR) e reward_items.
## Não há campo de texto: a chave do texto é "objective.<id>" (tabela em content/data/objectives/).
## Limite conhecido: não há pré-requisitos por condição de conclusão (ver ObjectiveGraph e o relatório F5-004).

@export var id: StringName = &""
## main ou secondary. Só afeta a escolha da dica (ObjectiveHint); o grafo trata os dois igual.
@export var kind: StringName = &"main"
@export var prerequisites: Array[StringName] = []
@export var completion_events: Array[StringName] = []
@export var reward_items: Array[StringName] = []
