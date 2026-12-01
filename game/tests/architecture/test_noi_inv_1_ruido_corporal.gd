extends TestCase
## NOI-INV-1 (COMPONENT_CONTRACTS §6.2–§6.3): só os scripts listados emitem ou criam ruído; o caminho para a IA é
## AcousticWorld.emit_noise, pelo NoiseEmitter. Varredura do código de game/ (sem testes).
## Origem: F2-006b (Audio Engineer), com as formas indiretas da revisão F3-010 (R3-02). Movido da suíte padrão
## (integration/acoustics/test_acoustic_world.gd) para a etapa estática pelo Director na F5 (TEST-006: é uma
## varredura de código, a mais cara da suíte padrão).

## F3-002: NoiseEmitter (COMPONENT_CONTRACTS §6.3) é o emissor das fontes do mundo; cria o NoiseEvent e o entrega
## ao AcousticWorld, que é o único caminho para a IA (NOI-INV-1).
const ALLOWED_EMITTER_FILES: Array[String] = [
	"res://components/player/breath_emitter.gd",
	"res://components/acoustics/acoustic_world.gd",
	"res://components/acoustics/noise_emitter.gd",
]
## A fábrica NoiseEvent.create usa NoiseEvent.new() por dentro (revisão F3-010, R3-02).
const EVENT_FACTORY_FILE: String = "res://sim/acoustics/noise_event.gd"
const ALLOWED_EVENT_CREATORS: Array[String] = [
	"res://components/player/breath_emitter.gd",
	"res://components/acoustics/noise_emitter.gd",
]


func test_noi_inv_1_only_listed_scripts_emit_or_create_body_noise() -> void:
	# NOI-INV-1 (na F2): o som do corpo só nasce no BreathEmitter e só chega à IA por AcousticWorld.emit_noise.
	# Varre o código de game/ (sem testes) à procura de chamadas e criações fora da lista.
	# Director, integração da F3-004: fontes do mundo (porta, arremessável, passos e queda do jogador) emitem pelo
	# NoiseEmitter (§6.3), o caminho autorizado. Fora da lista, emit_noise só vale com receptor declarado como
	# NoiseEmitter; qualquer outro receptor (o AcousticWorld direto, um get_node(...), uma variável sem tipo) viola.
	var violations: PackedStringArray = PackedStringArray()
	var scanned: int = 0
	for path: String in SourceScan.list_gd_files("res://"):
		if path.begins_with("res://tests/"):
			continue
		scanned += 1
		var code: String = SourceScan.code_of(SourceScan.read(path), true)
		if not ALLOWED_EMITTER_FILES.has(path):
			for receiver: String in _emit_noise_receivers(code):
				if not _declared_as_noise_emitter(code, receiver):
					violations.append("%s chama emit_noise em '%s' (fora da lista, só em NoiseEmitter)" % [path, receiver])
		if not SourceScan.find_all(code, "NoiseEvent\\.create\\(").is_empty() and not ALLOWED_EVENT_CREATORS.has(path):
			violations.append("%s cria NoiseEvent" % path)
		# Revisão F3-010, R3-02: formas indiretas. NoiseEvent.new() fora dos criadores; "emit_noise" como texto
		# (call, callv, Callable) fora da lista de emissores.
		if not SourceScan.find_all(code, "NoiseEvent\\.new\\(").is_empty() and not ALLOWED_EVENT_CREATORS.has(path) \
				and path != EVENT_FACTORY_FILE:
			violations.append("%s cria NoiseEvent com new()" % path)
		var with_strings: String = SourceScan.code_of(SourceScan.read(path), false)
		if not SourceScan.find_all(with_strings, "[\"']emit_noise[\"']").is_empty() and not ALLOWED_EMITTER_FILES.has(path):
			violations.append("%s cita \"emit_noise\" como texto (chamada indireta)" % path)
	note("arquivos de game/ varridos (sem testes): %d" % scanned)
	assert_eq(violations.size(), 0, "violações de NOI-INV-1: " + "; ".join(violations))


## Receptor de cada chamada ".emit_noise(" (identificador logo antes do ponto; vazio se for outra expressão).
func _emit_noise_receivers(code: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var regex: RegEx = RegEx.new()
	regex.compile("(\\w*)\\s*\\.emit_noise\\(")
	for found: RegExMatch in regex.search_all(code):
		out.append(found.get_string(1))
	return out


func _declared_as_noise_emitter(code: String, receiver: String) -> bool:
	if receiver.is_empty():
		return false
	var regex: RegEx = RegEx.new()
	regex.compile("var\\s+" + receiver + "\\s*:\\s*NoiseEmitter\\b")
	return regex.search(code) != null
