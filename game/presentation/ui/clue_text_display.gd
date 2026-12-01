class_name ClueTextDisplay
extends Node
## ClueTextDisplay (L3, F5-007c): mostra a legenda de uma pista sem som (a foto da geladeira, CLUE-C1-02). Pede a legenda ao
## EventBus (subtitle_requested) pela chave da tabela (subtitle_key), por subtitle_duration segundos. Sem áudio, sem
## NoiseEvent e sem AcousticWorld. Um por ponto de pista, ligado na cena ao sinal clue_triggered do ClueSpot.
## Autor: Level Designer (F5-007c).

const DEFAULT_DURATION_S: float = 6.0

## Chave da legenda na tabela (subtitles_pt_br.json), por exemplo clue.c1_02.
@export var subtitle_key: StringName = &""
## Tempo, em segundos, que a legenda fica na tela.
@export var subtitle_duration: float = DEFAULT_DURATION_S

var _shown: int = 0


## Pede a legenda. Devolve false se não há chave.
func play() -> bool:
	if subtitle_key.is_empty():
		return false
	_shown += 1
	EventBus.subtitle_requested.emit(subtitle_key, subtitle_duration)
	return true


## Quantas vezes a legenda foi pedida (teste e depuração).
func shown_count() -> int:
	return _shown
