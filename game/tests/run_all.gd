extends SceneTree
## Runner headless do DEAD BREATH (F1-005, contrato TEST_PLAN §4 v1.0).
##
## Uso (com o projeto já importado; tools/run_tests.ps1 faz a importação antes, com --fixed-fps 60):
##   godot --headless --fixed-fps 60 --path game -s res://tests/run_all.gd -- [--filter=<texto>] [--level=<nivel>]
## Níveis: unit, integration, scenarios, architecture (padrão: os quatro) e meta.
## Opções extras, usadas pelos meta-testes: --root=<pasta> substitui as pastas padrão;
## --stall-frames=<n> e --wall-ms=<n> trocam os limites do watchdog.
## Opções de medição (F5-011, fora do padrão; o comportamento padrão não muda):
##   --profile            imprime a decomposição do custo do runner (tempo por categoria) no fim;
##   --flush-frames=<n>   troca o número de frames de física do flush entre testes (padrão 2; 0 = sem flush,
##                        só para experimento: quebra os testes de navegação de f4008_sandbox_ia, ver KNOWN_ISSUES).
##
## Saída: uma linha por teste (PASS/FAIL, arquivo::teste, tempo em ms) e um resumo.
## Código de saída: 0 só com ao menos 1 teste e nenhuma falha; 1 nos demais casos.
##
## Regras:
##   - teste sem nenhum assert reprova (vacuidade justificada usa assert explícito);
##   - erro de script (tipo SCRIPT) reprova o teste em execução, com arquivo:linha, a não ser que o
##     teste o declare com expect_script_error(); erro de engine (ERROR) não reprova, é nota, a não ser
##     que o teste o declare com expect_engine_error(); declarado e não ocorrido reprova;
##   - entre um teste e o próximo o runner espera FLUSH_PHYSICS_FRAMES frames de física (R1-07);
##   - watchdog: reprova o teste após STALL_PHYSICS_FRAMES frames de física sem progresso (wait_* ou fim
##     do teste); teto de tempo de parede (WALL_CEILING_MS) como rede de segurança. Ao disparar, a
##     execução termina: a corrotina travada não pode ser cancelada em GDScript. Um laço síncrono sem
##     await não passa pelo watchdog (limite conhecido).
## tools/run_tests.ps1 barra também qualquer linha "SCRIPT ERROR" da saída (segunda linha de defesa).

const LEVEL_DIRS: Dictionary = {
	"unit": "res://tests/unit",
	"integration": "res://tests/integration",
	"scenarios": "res://tests/scenarios",
	"architecture": "res://tests/architecture",
	"arc04": "res://tests/arc04",
	"meta": "res://tests/meta",
	"property": "res://tests/property",
}
## Execução padrão: comportamento (unit, integration, scenarios). Ficam fora dela e têm etapa própria no pipeline
## (tools/run_tests.ps1): as verificações estáticas do código (architecture e arc04, etapa "estatico"), property
## (varreduras longas e determinísticas) e meta. Decisão do Director na F4: as varreduras de código passaram de 2 s na
## suíte padrão e não precisam rodar a cada iteração; o pipeline continua rodando todas.
const DEFAULT_LEVELS: Array[String] = ["unit", "integration", "scenarios"]
## Pastas com este nome não são descobertas (fixtures de teste, nunca executadas direto).
const FIXTURE_DIR_NAME: String = "fixtures"
## Frames de física sem progresso até o watchdog reprovar o teste (600 = 10 s de física a 60 Hz).
const STALL_PHYSICS_FRAMES_DEFAULT: int = 600
## Teto de tempo de parede por fase de teste: rede de segurança, generosa de propósito.
const WALL_CEILING_MS_DEFAULT: int = 300000
const TESTS_PREFIX: String = "res://tests/"
## Quantos erros de engine não declarados são listados como nota por fase.
const MAX_UNDECLARED_NOTES: int = 3


class RunnerResult:
	extends RefCounted
	var file_name: String = ""
	var test_name: String = ""
	var passed: bool = false
	var duration_ms: int = 0
	var assert_count: int = 0
	var messages: PackedStringArray = PackedStringArray()
	var notes: PackedStringArray = PackedStringArray()


class ErrorVerdict:
	extends RefCounted
	var failures: PackedStringArray = PackedStringArray()
	var notes: PackedStringArray = PackedStringArray()


var _filter: String = ""
var _levels: Array[String] = []
var _root_override: String = ""
var _stall_frames: int = STALL_PHYSICS_FRAMES_DEFAULT
var _wall_ms: int = WALL_CEILING_MS_DEFAULT
var _arg_error: String = ""
var _results: Array[RunnerResult] = []
var _started: bool = false
var _finished: bool = false
var _run_start_ms: int = 0
var _capture: ErrorCapture = null
## Fase em execução (before_all, um teste ou after_all) observada pelo watchdog.
var _active: TestCase = null
var _active_file: String = "(inicializacao)"
var _active_test: String = ""
var _active_start_ms: int = 0
var _seen_progress: int = 0
var _stall_base_physics: int = 0
## Opções de medição (ver o cabeçalho). O padrão reproduz o runner de F1-005 a F4-011.
var _profile: bool = false
var _flush_frames: int = TestCase.FLUSH_PHYSICS_FRAMES
## Tempo acumulado (microssegundos) e contagem por categoria de custo, preenchidos só com --profile.
var _prof_usec: Dictionary = {}
var _prof_count: Dictionary = {}
var _prof_flush_frames: int = 0
## Custo por arquivo (carga, montagem, before_all, after_all, desmontagem), só com --profile.
var _prof_file_usec: Dictionary = {}
## Linhas de saída aguardando o fim do arquivo (ver _flush_output).
var _output_lines: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	_run_start_ms = Time.get_ticks_msec()
	_capture = ErrorCapture.new()
	OS.add_logger(_capture)


func _process(_delta: float) -> bool:
	# A execução começa no primeiro frame, quando os autoloads já estão na árvore.
	if not _started:
		_started = true
		_execute()
		return false
	if not _finished and _active != null:
		# Teto de tempo de parede primeiro: vale mesmo quando o teste está progredindo.
		if Time.get_ticks_msec() - _active_start_ms > _wall_ms:
			_timeout("teto de tempo de parede de %d ms excedido" % _wall_ms)
			return false
		var physics_now: int = Engine.get_physics_frames()
		if _active.harness_progress != _seen_progress:
			_seen_progress = _active.harness_progress
			_stall_base_physics = physics_now
		elif physics_now - _stall_base_physics > _stall_frames:
			_timeout("sem progresso por %d frames de fisica (nenhum wait_* do teste nem fim da fase)" % (physics_now - _stall_base_physics))
	return false


## Reprova a fase em execução pelo watchdog e encerra a execução.
func _timeout(reason: String) -> void:
	var elapsed_ms: int = Time.get_ticks_msec() - _active_start_ms
	_add_result(_active_file, _active_test, false, elapsed_ms,
		PackedStringArray(["tempo esgotado: %s em '%s::%s' (await que nao termina ou laco de script; ver SCRIPT ERROR)" % [reason, _active_file, _active_test]]),
		0, PackedStringArray())
	_active = null
	_finish()


func _execute() -> void:
	if not _parse_args():
		print("ERRO de argumentos: " + _arg_error)
		_finish()
		return
	var roots: Array[String] = []
	if _root_override.is_empty():
		for level: String in _levels:
			var level_dir: String = LEVEL_DIRS[level]
			roots.append(level_dir)
	else:
		roots.append(_root_override)
	var files: PackedStringArray = PackedStringArray()
	var discover_start: int = Time.get_ticks_usec()
	for root_dir: String in roots:
		_discover(root_dir, files)
	_prof_add("descoberta", discover_start)
	print("Descoberta: %d arquivo(s) de teste em: %s" % [files.size(), ", ".join(PackedStringArray(roots))])
	for file_path: String in files:
		await _run_file(file_path)
	_finish()


func _parse_args() -> bool:
	var levels_given: Array[String] = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--filter="):
			_filter = arg.trim_prefix("--filter=")
		elif arg.begins_with("--level="):
			var level: String = arg.trim_prefix("--level=")
			if not LEVEL_DIRS.has(level):
				_arg_error = "nivel desconhecido '%s' (use unit, integration, scenarios, architecture, arc04, property ou meta)" % level
				return false
			levels_given.append(level)
		elif arg.begins_with("--root="):
			_root_override = arg.trim_prefix("--root=")
		elif arg.begins_with("--stall-frames="):
			_stall_frames = int(arg.trim_prefix("--stall-frames="))
			if _stall_frames <= 0:
				_arg_error = "--stall-frames precisa ser positivo"
				return false
		elif arg.begins_with("--wall-ms="):
			_wall_ms = int(arg.trim_prefix("--wall-ms="))
			if _wall_ms <= 0:
				_arg_error = "--wall-ms precisa ser positivo"
				return false
		elif arg == "--profile":
			_profile = true
		elif arg.begins_with("--flush-frames="):
			_flush_frames = int(arg.trim_prefix("--flush-frames="))
			if _flush_frames < 0:
				_arg_error = "--flush-frames nao pode ser negativo"
				return false
		else:
			_arg_error = "argumento desconhecido '%s'" % arg
			return false
	if levels_given.is_empty():
		_levels.assign(DEFAULT_LEVELS)
	else:
		_levels = levels_given
	return true


## Coleta test_*.gd recursivamente, ordenado, sem entrar em pastas "fixtures" nem em pastas ocultas.
func _discover(dir_path: String, out: PackedStringArray) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	var files_here: PackedStringArray = PackedStringArray()
	var subdirs: PackedStringArray = PackedStringArray()
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			if dir.current_is_dir():
				if entry != FIXTURE_DIR_NAME:
					subdirs.append(entry)
			elif entry.begins_with("test_") and entry.ends_with(".gd"):
				files_here.append(entry)
		entry = dir.get_next()
	dir.list_dir_end()
	files_here.sort()
	subdirs.sort()
	for file_name: String in files_here:
		out.append(dir_path.path_join(file_name))
	for subdir: String in subdirs:
		_discover(dir_path.path_join(subdir), out)


func _run_file(file_path: String) -> void:
	var display: String = _display_name(file_path)
	_begin_phase(display, "(carga)", null)
	var load_start: int = Time.get_ticks_usec()
	var test_script: GDScript = ResourceLoader.load(file_path, "GDScript", ResourceLoader.CACHE_MODE_REUSE) as GDScript
	_prof_add("carga_script", load_start)
	_prof_file(display, load_start)
	_end_phase()
	if test_script == null or not test_script.can_instantiate():
		_add_result(display, "(carga)", false, 0,
			PackedStringArray(["script nao carrega: erro de parse ou aviso tratado como erro (veja SCRIPT ERROR acima)"]),
			0, PackedStringArray())
		return
	var selected: Array[String] = []
	for method_name: String in _test_names(test_script):
		if _matches_filter(display + "::" + method_name):
			selected.append(method_name)
	if selected.is_empty():
		return
	var mount_start: int = Time.get_ticks_usec()
	var instance: TestCase = test_script.new() as TestCase
	if instance == null:
		_add_result(display, "(carga)", false, 0,
			PackedStringArray(["o script nao estende TestCase"]), 0, PackedStringArray())
		return
	root.add_child(instance)
	_prof_add("montagem_arquivo", mount_start)

	_begin_phase(display, "before_all", instance)
	instance.harness_begin_test("before_all")
	_capture.begin_window()
	var hook_start: int = Time.get_ticks_usec()
	await instance.call("before_all")
	_prof_add("before_all", hook_start)
	_prof_file(display, hook_start)
	var judge_start: int = Time.get_ticks_usec()
	var file_verdict: ErrorVerdict = _judge_errors(PackedStringArray(), PackedStringArray(), _capture.take_window())
	_prof_add("juiz_captura", judge_start)
	var file_failures: PackedStringArray = PackedStringArray(instance.failures)
	file_failures.append_array(file_verdict.failures)
	instance.harness_end_test()
	_end_phase()

	for index: int in selected.size():
		var test_name: String = selected[index]
		var start_ms: int = Time.get_ticks_msec()
		if not file_failures.is_empty():
			_add_result(display, test_name, false, 0,
				PackedStringArray(["before_all falhou: " + "; ".join(file_failures)]), 0, PackedStringArray())
			continue
		_begin_phase(display, test_name, instance)
		instance.harness_begin_test(test_name)
		_capture.begin_window()
		var each_start: int = Time.get_ticks_usec()
		await instance.call("before_each")
		_prof_add("before_each", each_start)
		var body_start: int = Time.get_ticks_usec()
		await instance.call(test_name)
		_prof_add("corpo_teste", body_start)
		var after_each_start: int = Time.get_ticks_usec()
		await instance.call("after_each")
		_prof_add("after_each", after_each_start)
		var verdict_start: int = Time.get_ticks_usec()
		var verdict: ErrorVerdict = _judge_errors(instance.expected_script_errors, instance.expected_engine_errors, _capture.take_window())
		var messages: PackedStringArray = PackedStringArray(instance.failures)
		messages.append_array(verdict.failures)
		var notes: PackedStringArray = PackedStringArray(instance.notes)
		notes.append_array(verdict.notes)
		var asserts: int = instance.assert_count
		_prof_add("juiz_captura", verdict_start)
		var harness_end_start: int = Time.get_ticks_usec()
		instance.harness_end_test()
		_prof_add("liberacao_teste", harness_end_start)
		# O watchdog só observa entre frames; um teste que termina entre dois frames também é medido aqui.
		var test_elapsed_ms: int = Time.get_ticks_msec() - start_ms
		if test_elapsed_ms > _wall_ms:
			messages.append("teto de tempo de parede de %d ms excedido (o teste levou %d ms)" % [_wall_ms, test_elapsed_ms])
		if messages.is_empty() and asserts == 0:
			messages.append("teste sem nenhum assert: passa sem provar nada (vacuidade precisa de assert explicito, ex.: assert_true(true, 'vacuo: <motivo>'))")
		var print_start: int = Time.get_ticks_usec()
		_add_result(display, test_name, messages.is_empty(), Time.get_ticks_msec() - start_ms, messages, asserts, notes)
		_prof_add("saida", print_start)
		# R1-07: os nós do teste saem do espaço de física antes do próximo teste.
		var flush_start: int = Time.get_ticks_usec()
		await instance.wait_physics_frames(_flush_frames)
		_prof_add("flush", flush_start)
		_prof_flush_frames += _flush_frames
		_end_phase()

	_begin_phase(display, "after_all", instance)
	var after_start: int = Time.get_ticks_usec()
	instance.harness_begin_test("after_all")
	_capture.begin_window()
	await instance.call("after_all")
	var after_verdict: ErrorVerdict = _judge_errors(PackedStringArray(), PackedStringArray(), _capture.take_window())
	var after_failures: PackedStringArray = PackedStringArray(instance.failures)
	after_failures.append_array(after_verdict.failures)
	instance.harness_end_test()
	_prof_add("after_all", after_start)
	_prof_file(display, after_start)
	_end_phase()
	if not after_failures.is_empty():
		_add_result(display, "(after_all)", false, 0,
			PackedStringArray(["after_all falhou: " + "; ".join(after_failures)]), 0, PackedStringArray())

	var teardown_start: int = Time.get_ticks_usec()
	root.remove_child(instance)
	instance.free()
	_prof_add("desmontagem_arquivo", teardown_start)
	_flush_output()


## Acumula o custo de uma categoria (só com --profile). start_usec vem de Time.get_ticks_usec().
func _prof_add(key: String, start_usec: int) -> void:
	if not _profile:
		return
	var elapsed: int = Time.get_ticks_usec() - start_usec
	_prof_usec[key] = int(_prof_usec.get(key, 0)) + elapsed
	_prof_count[key] = int(_prof_count.get(key, 0)) + 1


## Acumula o custo de um arquivo de teste (carga, before_all, after_all), só com --profile.
func _prof_file(display: String, start_usec: int) -> void:
	if not _profile:
		return
	_prof_file_usec[display] = int(_prof_file_usec.get(display, 0)) + Time.get_ticks_usec() - start_usec


func _begin_phase(file_name: String, test_name: String, instance: TestCase) -> void:
	_active_file = file_name
	_active_test = test_name
	_active = instance
	_active_start_ms = Time.get_ticks_msec()
	if instance != null:
		_seen_progress = instance.harness_progress
	_stall_base_physics = Engine.get_physics_frames()


func _end_phase() -> void:
	_active = null


## Confronta os erros capturados numa fase com as declarações do teste.
func _judge_errors(expected_script: PackedStringArray, expected_engine: PackedStringArray,
		errors: Array[ErrorCapture.CapturedError]) -> ErrorVerdict:
	var verdict: ErrorVerdict = ErrorVerdict.new()
	var consumed: Array[bool] = []
	for i: int in errors.size():
		consumed.append(false)
	_consume_expected(expected_script, Logger.ERROR_TYPE_SCRIPT, errors, consumed,
		verdict, "erro de script esperado nao ocorreu: '%s'")
	_consume_expected(expected_engine, Logger.ERROR_TYPE_ERROR, errors, consumed,
		verdict, "erro de engine esperado nao ocorreu: '%s'")
	var undeclared_engine: int = 0
	for i: int in errors.size():
		if consumed[i]:
			continue
		var error: ErrorCapture.CapturedError = errors[i]
		var where: String = "%s:%d" % [error.file, error.line]
		if error.kind == Logger.ERROR_TYPE_SCRIPT:
			verdict.failures.append("erro de script em tempo de execucao: %s (%s, funcao %s)" % [error.message, where, error.function])
		elif error.kind == Logger.ERROR_TYPE_ERROR:
			undeclared_engine += 1
			if undeclared_engine <= MAX_UNDECLARED_NOTES:
				verdict.notes.append("erro do engine nao declarado (nao reprova): %s (%s)" % [error.message, where])
	if undeclared_engine > MAX_UNDECLARED_NOTES:
		verdict.notes.append("... mais %d erro(s) do engine nao declarado(s)" % (undeclared_engine - MAX_UNDECLARED_NOTES))
	return verdict


## Marca como consumido o primeiro erro de cada tipo que contém o trecho esperado.
func _consume_expected(patterns: PackedStringArray, kind: int, errors: Array[ErrorCapture.CapturedError],
		consumed: Array[bool], verdict: ErrorVerdict, missing_format: String) -> void:
	for pattern: String in patterns:
		var found: bool = false
		for i: int in errors.size():
			if not consumed[i] and errors[i].kind == kind and errors[i].message.contains(pattern):
				consumed[i] = true
				found = true
				break
		if not found:
			verdict.failures.append(missing_format % pattern)


func _test_names(test_script: GDScript) -> Array[String]:
	var names: Array[String] = []
	for method: Dictionary in test_script.get_script_method_list():
		var method_name: String = str(method.get("name", ""))
		var args: Array = method.get("args", [])
		if method_name.begins_with("test_") and args.is_empty():
			names.append(method_name)
	names.sort()
	return names


func _matches_filter(label: String) -> bool:
	return _filter.is_empty() or label.to_lower().contains(_filter.to_lower())


## Nome curto para a saída: relativo a res://tests/ ou à raiz informada com --root.
func _display_name(file_path: String) -> String:
	if not _root_override.is_empty() and file_path.begins_with(_root_override + "/"):
		return file_path.trim_prefix(_root_override + "/")
	if file_path.begins_with(TESTS_PREFIX):
		return file_path.trim_prefix(TESTS_PREFIX)
	return file_path


func _add_result(file_name: String, test_name: String, passed: bool, duration_ms: int,
		messages: PackedStringArray, asserts: int, notes: PackedStringArray) -> void:
	var result: RunnerResult = RunnerResult.new()
	result.file_name = file_name
	result.test_name = test_name
	result.passed = passed
	result.duration_ms = duration_ms
	result.assert_count = asserts
	result.messages = messages
	result.notes = notes
	_results.append(result)
	var status: String = "PASS" if passed else "FAIL"
	_output_lines.append("%s  %s::%s  %d ms  (asserts: %d)" % [status, file_name, test_name, duration_ms, asserts])
	for note_text: String in notes:
		_output_lines.append("      nota: " + note_text)
	for message: String in messages:
		_output_lines.append("      - " + message)


## Emite as linhas acumuladas em um único print. Cada print no console do Windows custa cerca de 1 ms
## (medido com --profile: 796 linhas, 0,8 s); em lote por arquivo a ordem e o texto são os mesmos.
func _flush_output() -> void:
	if _output_lines.is_empty():
		return
	print("\n".join(_output_lines))
	_output_lines.clear()


## Decomposição do custo (--profile). As categorias são fatias disjuntas do tempo do runner.
func _print_profile(elapsed_ms: int) -> void:
	var test_sum_ms: int = 0
	for result: RunnerResult in _results:
		test_sum_ms += result.duration_ms
	var order: PackedStringArray = PackedStringArray([
		"descoberta", "carga_script", "montagem_arquivo", "before_all", "before_each", "corpo_teste",
		"after_each", "after_all", "juiz_captura", "liberacao_teste", "saida", "flush", "desmontagem_arquivo"])
	print("")
	print("PERFIL (ms; categorias disjuntas; media = por chamada):")
	print("  soma de duracao_ms dos testes (before_each + corpo + after_each + juiz + liberacao): %d" % test_sum_ms)
	var categories_us: int = 0
	for key: String in order:
		if not _prof_usec.has(key):
			continue
		var us: int = int(_prof_usec[key])
		var count: int = int(_prof_count.get(key, 0))
		categories_us += us
		print("  %-20s %9.1f  x%-5d  media %.3f" % [key, us / 1000.0, count, us / 1000.0 / maxi(count, 1)])
	print("  soma das categorias: %.1f ms; nao medido (laco do watchdog e outros trechos pequenos): %.1f ms" % [
		categories_us / 1000.0, elapsed_ms - categories_us / 1000.0])
	print("  frames de fisica do flush: %d" % _prof_flush_frames)
	# Os cinco arquivos mais caros em carga + before_all + after_all (o custo fixo por arquivo).
	var remaining: Dictionary = _prof_file_usec.duplicate()
	for rank: int in 5:
		var best_name: String = ""
		var best_us: int = -1
		for name_key: String in remaining.keys():
			if int(remaining[name_key]) > best_us:
				best_us = int(remaining[name_key])
				best_name = name_key
		if best_us < 0:
			break
		print("  arquivo mais caro #%d: %s  %.1f ms (carga + before_all + after_all)" % [rank + 1, best_name, best_us / 1000.0])
		remaining.erase(best_name)


func _finish() -> void:
	if _finished:
		return
	_finished = true
	if _capture != null:
		OS.remove_logger(_capture)
		_capture = null
	_flush_output()
	var total: int = _results.size()
	var passed_count: int = 0
	var failed_names: PackedStringArray = PackedStringArray()
	var without_assert: int = 0
	for result: RunnerResult in _results:
		if result.assert_count == 0:
			without_assert += 1
		if result.passed:
			passed_count += 1
		else:
			failed_names.append(result.file_name + "::" + result.test_name)
	var elapsed_ms: int = Time.get_ticks_msec() - _run_start_ms
	var ok: bool = total >= 1 and failed_names.is_empty()
	print("")
	print("RESUMO: total=%d passou=%d falhou=%d sem_assert=%d tempo_total_ms=%d" % [
		total, passed_count, failed_names.size(), without_assert, elapsed_ms])
	for failed: String in failed_names:
		print("  falhou: " + failed)
	if total == 0:
		print("  nenhum teste executado (ver filtro, nivel e pastas)")
	if _profile:
		_print_profile(elapsed_ms)
	print("RESULTADO: %s (codigo de saida %d)" % ["APROVADO" if ok else "REPROVADO", 0 if ok else 1])
	quit(0 if ok else 1)
