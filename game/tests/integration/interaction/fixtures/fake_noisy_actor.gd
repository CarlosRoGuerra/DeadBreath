extends Node
## Ator falso que expõe noise_source_id(), como o EnemyController (BUG-020). Fixture: nunca executado direto.

var source: StringName = &"enemy_teste"


func noise_source_id() -> StringName:
	return source
