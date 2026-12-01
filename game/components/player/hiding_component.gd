class_name HidingComponent
extends Node
## HidingComponent (L2, COMPONENT_CONTRACTS §9; F5-002): estado de esconderijo do jogador. Componente-filho do
## PlayerRoot, que é o mediador: este arquivo não conhece os outros componentes do jogador (PLR-INV-1, ARC-06).
## Conhece só o Hideable (o esconderijo em que está), como a interação conhece o Interactable.
##
## enter(spot): ocupa o esconderijo (ruído de entrada pelo próprio Hideable). exit(): libera (ruído de saída).
## Se a IA achar o jogador (Hideable.discovered), a saída é forçada. hidden_changed(is_hidden, spot) é o aviso para o
## PlayerRoot, que move o corpo, trava o movimento, aplica a ocultação e o abafamento.
## A ocultação não vale no tick da entrada: o PlayerRoot lê get_concealment() no começo do tick seguinte, então o
## VisionSensor vê o jogador que acabou de entrar (§9: entrar à vista é descoberta).
## Autor: Gameplay Engineer (F5-002).

signal hidden_changed(is_hidden: bool, spot: Hideable)

var _spot: Hideable = null


## Entra no esconderijo. Recusa (sem efeito) se já está escondido, se o esconderijo é nulo ou se está ocupado.
func enter(spot: Hideable) -> void:
	if _spot != null or spot == null or spot.is_occupied():
		return
	if not spot.occupy():
		return
	_spot = spot
	spot.discovered.connect(_on_discovered)
	hidden_changed.emit(true, spot)


## Sai do esconderijo. Sem esconderijo, não faz nada.
func exit() -> void:
	if _spot == null:
		return
	var spot: Hideable = _spot
	_spot = null
	if spot.discovered.is_connected(_on_discovered):
		spot.discovered.disconnect(_on_discovered)
	spot.vacate()
	hidden_changed.emit(false, spot)


func is_hidden() -> bool:
	return _spot != null


func get_spot() -> Hideable:
	return _spot


## Ocultação que o jogador recebe agora (0 fora do esconderijo). Lida pelo PlayerRoot para o PerceivableTarget.
func get_concealment() -> float:
	if _spot == null:
		return 0.0
	return _spot.visual_protection


## Abafamento (dB) dos sons do corpo agora (0 fora do esconderijo). Lido pelo PlayerRoot para o BreathEmitter.
func get_muffle_db() -> float:
	if _spot == null:
		return 0.0
	return _spot.muffle_db


## A IA achou o jogador: sai à força (o ocupante vai para o ponto de aproximação, junto do inimigo).
func _on_discovered(_by_enemy_id: StringName) -> void:
	exit()
