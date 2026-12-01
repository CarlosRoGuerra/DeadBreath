extends LightExposureProbe
## Sonda de luz com exposição fixa (fixture da validação F4-011, QA Engineer). Permite pôr a exposição do alvo no limite
## exato (0,15; 0,47; 0,49) sem depender das lâmpadas da cena. Não contém asserts.

var exposure_value: float = 0.0


func get_exposure() -> float:
	return exposure_value
