class_name FakeHideActor
extends Node
## Ator falso de interação para os testes de Hideable: recebe request_hide e conta os pedidos. Só dado de teste.

var requests: int = 0
var last_spot: Hideable = null


func request_hide(spot: Hideable) -> void:
	requests += 1
	last_spot = spot
