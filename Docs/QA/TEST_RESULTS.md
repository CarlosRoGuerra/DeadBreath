# Resultados de Testes — DEAD BREATH

| Campo | Valor |
|---|---|
| Atualizado | 2026-11-20 |
| Regra | Só entram resultados com saída real registrada (arquivo em `Docs/QA/EVIDENCE/` ou bloco copiado da execução) |

---

## DISC-003 — Spike de verificação da engine (Gate F0)

| Campo | Valor |
|---|---|
| Data | 2026-11-20 |
| Executor | Project Director (sessão principal) |
| Engine | `4.7.2.stable.official.ed1daf0bf`, binário oficial do GitHub; SHA-512 do zip igual ao de `SHA512-SUMS.txt` do release |
| Máquina | i7-14700KF, RX 9070 XT, 32 GB, Windows 11 Pro 26300 |
| Projeto | `spikes/disc003/` (descartável; não é o jogo) |
| Reexecução | `bash spikes/disc003/run_spike.sh D:/DevTools/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe` (executado 1 vez com sucesso; gera os logs abaixo) |
| Verificação independente | Pendente: o QA reexecuta na F1-011 |

| # | Critério (ENGINE_DECISION §7) | Resultado | Evidência |
|---|---|---|---|
| V1 | Versão começa com `4.7.2.stable` | **PASSOU**: `4.7.2.stable.official.ed1daf0bf` | `EVIDENCE/DISC-003/V1_V2_V4.log` |
| V2 | Script headless retorna 0/1 | **PASSOU**: `pass` → 0; `fail` → 1 | `V1_V2_V4.log` |
| V3 | Forward+ com névoa volumétrica e luz pontual renderiza com janela | **PASSOU**: Vulkan 1.4.359, Forward+, RX 9070 XT, 1920×1080; luminância média 0,207; 98,8% das amostras acima de 0,05; imagem inspecionada | `V3_default.log`, `V3_screenshot.png` |
| V4 | `--check-only` após `--import` falha com erro proposital | **PASSOU**: `parse_error.gd` → 1; `untyped.gd` → 1 (warning tratado como erro); `unsafe.gd` → 1; `ok.gd` → 0 | `V1_V2_V4.log` |
| V5 | p95 ≤ 6,9 ms (vsync off, 1080p, 600 frames após 120) | **PASSOU**. Execução 1: Vulkan 1,921 ms, D3D12 0,902 ms. Execução 2 (logs gravados): Vulkan 1,206 ms, D3D12 0,962 ms | `V5_vulkan.log`, `V5_d3d12.log`, `V5_frametimes_*.csv` |
| V6 | CharacterBody3D em escada, rampa e vão de 0,6 m com Jolt e GodotPhysics3D | **PASSOU**: 16/16 pistas nos dois motores; resultados idênticos em execução repetida | `V6_JoltPhysics.*`, `V6_GodotPhysics3D.*` |

### V6 — comparação dos motores (execução final)

Controlador mínimo do spike (`spikes/disc003/mover.gd`), 60 Hz, `floor_snap_length` 0,3 m, `floor_max_angle` 45°, step-up de até 0,30 m. "Sem chão" = ticks em movimento com `is_on_floor() == false`.

| Pista | Jolt | GodotPhysics3D |
|---|---|---|
| Cápsula · rampa 30° (sobe até 1,5 m) | passou, tick 258 | passou, tick 258 |
| Cápsula · parado na rampa por 2 s | deslocamento 0,0000 m | 0,0000 m |
| Cápsula · sobe escada (8 × 0,18 m) | passou; 8 step-ups; sem chão 40/220 | passou; 8 step-ups; sem chão 40/220 |
| Cápsula · escada sem step-up | bloqueia em x = 1,760 (informativo) | idem |
| Cápsula · desce escada | passou; sem chão **59/215** | passou; sem chão **60/215** |
| Cápsula 0,55 m · vão de 0,6 m rastejando | passou; teto bloqueado 168/168 sob a laje, 0/230 fora | idem |
| Cápsula 1,75 m · vão de 0,6 m em pé | bloqueia em x = 2,747 | idem |
| Cápsula · obstáculo 0,35 m (acima do step) | bloqueia | bloqueia |
| Cápsula · obstáculo 0,29 m (abaixo do step) | sobe (1 step-up) | sobe (1 step-up) |
| Cilindro · rampa 30° | passou; **1 step-up espúrio** na base | passou; 0 step-up |
| Cilindro · sobe escada | passou; sem chão 2/218 | passou; sem chão **0/216** |
| Cilindro · desce escada | passou; sem chão **60/215** | passou; sem chão **0/216** |
| Cilindro · obstáculos e vão | iguais à cápsula | iguais à cápsula |
| Tempo de parede (721 ticks, 16 corpos), 2 execuções; o log gravado é o da 2ª | 381,6 e 370,5 ms | 387,2 e 405,9 ms |

**Execução 1 (descartada para a escolha):** o step-up do controlador do spike não disparava (sondagem de 1 tick = 2,7 cm; a base arredondada da cápsula batia na quina). Essa execução mostrou que `DEFAULT` = GodotPhysics3D no 4.7.2 (números idênticos). Logs preservados em `V6_run1_*`.

**Decisão:** GodotPhysics3D (ENGINE_DECISION §6). Achados para o PlayerMotor em ENGINE_DECISION §7.1.

---

## F1-004 / F1-005 — Núcleo L0 e framework de testes

| Campo | Valor |
|---|---|
| Data | 2026-11-20 |
| Commit | `b3598d8` |
| Comando | `powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1` |
| Execuções | QA Engineer (evidência completa em `EVIDENCE/F1-005_run_tests.txt`) e, de forma independente, o Project Director |

| Etapa | Resultado (execução do Director) |
|---|---|
| Importação headless | código 0, sem `SCRIPT ERROR` |
| ARC-04 (compilação de todos os scripts no processo, com autoloads) | 1/1 |
| Runner (unit, integration, scenarios, architecture) | **35/35**, código 0, 287 ms internos |
| Runner meta (passa, falha, erro de parse, warning como erro, raiz vazia, filtro, contexto, detectores) | **15/15**, código 0 |

- Testes do L0 (29): Log 4, Settings 7 (inclui **ACC-06**), GameState 2, AtomicFile 6, EventBus 4 (catálogo e tipos por reflexão), SaveService 6 (inclui **PER-09 versão L0**).
- Arquitetura: ARC-03, ARC-04 e ARC-05 com alvo real. ARC-01 passou por vacuidade (pastas-alvo vazias), o que é dito na própria saída. ARC-06 já varre `components/player/` (arquivos da F1-006 em andamento).
- As linhas `[ERROR]` e o `ConfigFile parse error` na saída vêm de testes que provocam erros de propósito.
- Prova de sensibilidade feita pelo QA (`EVIDENCE/F1-005_mutation_check.txt`): violações injetadas em cópia fizeram ARC-01, 03, 04, 05 e 06 reprovarem (pipeline código 1).
- **Complemento do framework (mesmo dia):** o runner registra um `Logger` (Godot 4.5+, verificado no 4.7.2 em `EVIDENCE/F1-005_logger_verification.txt`) e reprova o teste em que ocorre um erro de script não declarado. Erros de engine esperados são declarados com `expect_engine_error()`. O runner passou a rodar com `--fixed-fps 60` (suíte com os testes do jogador: 28 s → 1,2 s, resultados idênticos). Execução do Director: meta **17/17**, arquitetura **6/6**, testes do L0 **24/24** (filtro `autoload`) + AtomicFile, todos com código 0.

---

## F1-006 — PlayerRoot e PlayerMotor

| Campo | Valor |
|---|---|
| Data | 2026-11-20 |
| Comando | `tools/run_tests.ps1` (pipeline) e `godot --headless --fixed-fps 60 --path game -s res://tests/run_all.gd -- --filter=player` |
| Execuções | Gameplay Engineer (3× a suíte do jogador + pipeline; `EVIDENCE/F1-006_tests.txt`, `F1-006_estabilidade.txt`) e Project Director (pipeline + 2× a suíte do jogador) |

| Etapa | Resultado (execução do Director) |
|---|---|
| Pipeline completo | código 0: runner **62/62**, meta **17/17**, ARC-04 verde |
| Suíte do jogador, 2 repetições | **26/26** nas duas (423 e 441 ms) |

- Cobertura: MOT-01 (não levanta sob laje de 0,6 m; agachado não entra), MOT-02 (esforço por marcha e postura), MOT-03 (limites só reduzem), MOT-04 (bot por input roteirizado: vão rastejando, escada de 8 degraus, parede intransponível, descida), step-up até 0,30 m e bloqueio a 0,31 e 0,35 m, `landed`, `footstep` por metadado `surface`, mouse look, head bob com redução total, FOV das opções, config ausente → padrões + `Log.error`. ARC-06 com alvo real: 2 componentes em `components/player/`.
- Bug achado e corrigido durante a tarefa: degrau de exatamente 0,30 m travava o step-up (topo encostava na sondagem). Folga de 2 mm.
- Mutações (`EVIDENCE/F1-006_mutacoes.txt`): 7 alterações do código (sem checagem de teto, sem step-up, superfície fixa etc.), cada uma reprovou ao menos um teste.
- Sem verificação visual ainda: depende da sandbox (F1-009).

---

## F1-007 / F1-008 / F1-013 / BUG-001 / F1-009 — Interação, debug, remapeamento, escada e sandbox

| Campo | Valor |
|---|---|
| Data | 2026-11-20 |
| Comando | `tools/run_tests.ps1` |
| Execução do Director (após a integração da sandbox) | importação OK; ARC-04 OK; runner **123/123**; meta **17/17**; código 0 |

| Área | Testes | Observação |
|---|---|---|
| Interação (F1-007) | 20 | Foco e oclusão, toque/segurar, porta lenta/normal/trancada, pickup; 3× estáveis (Gameplay) |
| Debug (F1-008) | 6 | Inclui a flag de produção |
| Input (F1-013) | 17 | **ACC-05**: remapear → reiniciar → persiste; conflito avisado; regressão das ações `ui_*` |
| Escada (BUG-001) | 5 | 0 ticks sem chão; varredura de 12 fases; a mutação com a folga de 5 mm reprova |
| Sandbox MOT-04 (F1-009) | 8 | Rasteja sob a mesa, não levanta sob ela, sobe ao mezanino com 0 ticks no ar, não atravessa paredes, vãos |
| LevelSlots (integração) | 5 | 4 portas nos estados dos slots, porta aberta nasce aberta, portas fechadas bloqueiam o vão, persist_id único (ARC-02 parcial), cena com jogador/pausa/overlay. Mutação "painel sempre fechado" → 2 testes reprovam |

- Evidências visuais inspecionadas: `EVIDENCE/F1-009_sandbox_pov_sala.png`, `F1-009_sandbox_pov_escada.png`, `F1-009_playable_portas.png` (porta aberta para a cozinha e porta fechada para o corredor, renderizadas na cena jogável).
- Achado visual (ART_DIRECTION §3): a sandbox está mais clara do que o alvo (87–90% das amostras acima de 0,05 contra 40–70%). Ajuste previsto para a F5.

---

## Cobertura pendente de fase (registrada na revisão F1-010, R1-16)

| Teste | Situação na F1 |
|---|---|
| ARC-01 (firewall de percepção) | Passa por **vacuidade**: as pastas de IA e percepção ainda não existem. Ganha alvo real na F4 |
| ARC-02 (`persist_id` único) | Parcial: `test_level_slots.gd` confere unicidade dos pickups da sandbox. A versão completa (grupo `saveable` de cada nível) depende do Saveable (F5) |
| ARC-07 (config ausente) | Parcial: config ausente do motor → padrões + `Log.error`. O comportamento de falha imediata em debug ainda não existe |
| ACC-01 | Coberto na F2 (balanço, tremor e solavanco zeram com redução total) |
| ACC-02, ACC-03 | Cobertos na F2 (escala linear de `effects_intensity`; indicador desligado por padrão e atualizado no frame seguinte) |
| ACC-04 | Sem cobertura: legendas são da F3 |
| PER-07 | **Só em memória** na F2: o ida e volta por JSON altera floats (ARCH-001). A versão com arquivo depende da decisão de formato antes da F5 |

---

## Gate F1 — execução consolidada

| Campo | Valor |
|---|---|
| Data | 2026-11-20 |
| Comando | `powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1` (2 execuções seguidas, Director) |
| Evidência | `EVIDENCE/F1-GATE_pipeline_run1.txt`, `F1-GATE_pipeline_run2.txt` |
| Resultado | **APROVADO nas duas** (código 0; ~99 s de parede) |

| Etapa | Execução 1 | Execução 2 |
|---|---|---|
| Importação | OK | OK |
| ARC-04 (compilação de todos os scripts) | 1/1 | 1/1 |
| Suíte padrão (unit, integration, scenarios, architecture) | **146/146**, 8,7 s | **146/146**, 8,7 s |
| Propriedade (varreduras de escada e exploits do QA) | **63/63**, 75 s | **63/63**, 75 s |
| Meta (framework) | **26/26** | **26/26** |

Validações independentes da fase:
- **Revisão técnica F1-010** (`REVIEWS/F1-010.md`, `F1-010_VERIFICATION.md`): REPROVADA (2 ALTO) → correções → APROVADA COM RESSALVAS.
- **Validação QA F1-011** (`F1-011_VALIDATION.md`): 3 rodadas; 33 tentativas de exploit; BUG-001..007 e 009/010 fechados por quem não corrigiu (BUG-010 pelo teste de reprodução do QA); BUG-008 e BUG-011 aceitos.

---

## Fase 2 — ondas A e B e revisão técnica (2026-11-20)

| Execução | Resultado |
|---|---|
| Director, após a integração da onda B (commit `63dca84`; `EVIDENCE/F2-waveB_integracao_pipeline.txt`) | padrão **285/285** (7,5 s), property **84/84**, meta **26/26**, código 0 |
| Revisor técnico F2-010, commit `083d308` (APPDATA isolado) | padrão 285/285, property 84/84, meta 26/26, código 0 |

- **Fisiologia:** PHY-01..PHY-11 verdes (PHY-06/07/09 com 200 sequências na property). Calibração recalculada pelo revisor: sprint 8,333 s; LABORED 5,550 s; PHY-03 6,67 s; bombinha −0,440 em 3 s; estresse 100 → 0 em 37,333 s. PHY-INV-5: 1 043 tosses com aviso ≥ 1,5 s, 0 violações.
- **PER-07:** continuação de 240 s após restaurar, sem divergência (em memória).
- **Sons do corpo:** 41 WAV determinísticos (42/42 idênticos em regeneração). Produtor único verificado: `NoiseEvent` só é criado no BreathEmitter e `AudioStreamPlayer` só no BreathingAudio.
- **Integração:** cadeia completa na cena jogável (`test_playable_body_chain.gd`, 4/4). A mutação sem o step do emissor reprova.
- **Acessibilidade:** ACC-01..ACC-03 verdes.
- **Revisão técnica F2-010:** APROVADO COM RESSALVAS (`REVIEWS/F2-010.md`).

---

## F2-011 — validação independente da Fase 2 (QA)

| Campo | Valor |
|---|---|
| Relatório | `Docs/QA/F2-011_VALIDATION.md` |
| Pipeline (QA, 2×) | padrão **293/293**, property **99/99**, meta **26/26**, código 0 (`EVIDENCE/F2-011_suite_1.txt`, `_2.txt`) |
| Veredito | **APROVADO COM RESSALVAS** |

- PHY-01..11 refeitos pelo QA com configs de produção: PHY-01 8,333 s; PHY-03 6,667 s; PHY-04 −0,531 em 3 s; PHY-06 severidade final máx. 0,0003; PHY-07 530 tosses, aviso mínimo 1,5 s; PHY-11 diferença 0,0000.
- Cenário gravado com janela: SYMPTOMATIC em 9,0 s, exaustão em 9,83 s, aviso de tosse em 13,88 s, tosse em 15,38 s, bombinha em 16,40 s, NORMAL em 22,12 s.
- Exploits sem quebra: spam de Q, pausa no meio da crise (fisiologia e áudio param; tosse agendada dispara 1,5 s após retomar; inspirações e expirações pareadas), acessibilidade alterada na crise, estresse máximo por 10 min, salvar e restaurar no aviso (em memória).
- Bugs: BUG-012 (F4 em produção) corrigido e fechado pelo probe do QA; BUG-015 aceito; BUG-013 (sobreposição do chiado a 40 rpm) aguarda a escuta; BUG-014 (ponte de susto) vai para a F3-002.

---

## F3-011 — validação independente da Fase 3 (QA)

| Campo | Valor |
|---|---|
| Relatório | `Docs/QA/F3-011_VALIDATION.md` |
| Data e commit | 2026-11-21, base `c32de8a` |
| Pipeline (QA, 2×) | padrão **472/472** (9,8 s e 8,5 s), propriedade **156/156**, meta **26/26**, código 0 (`EVIDENCE/F3-011_suite_1.txt`, `_2.txt`). Testes `f3011`: 38/38 nas duas execuções (4 no padrão, 34 na propriedade) |
| Comando | `powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1` |
| Regeneração do áudio | `python -I tools/audio/check_regen.py --set world` e `--set body`: PASS bit a bit (`EVIDENCE/F3-011_regen_world.txt`, `_body.txt`) |
| Filtro usado nos testes novos | `godot --headless --fixed-fps 60 --path game -s res://tests/run_all.gd -- --level=property --filter=f3011` (e sem `--level`, para o padrão) |
| Veredito | **APROVADO COM RESSALVAS**. BUG-014 fechado; BUG-016 aberto (BAIXO) |

- **Cenário gravado** na `sandbox_playable.tscn` (roteiro "atravessar a casa em silêncio", `EVIDENCE/F3-011_cenario_log.txt`, 126 eventos, 0 desvios): porta fechada 15,00 dB no ouvido; corrida 47,4 dB contra caminhada 35,5 dB; impacto do próprio arremesso a 72,4 dB sem susto; trovão eleva o limiar de 38 para 58 no quintal; camada de chuva muda de `rain_interior` para `rain_exterior` ao entrar no quintal; outra fonte a 75 dB sobe o estresse em 16,7.
- **Achado de coerência (decisão do Director, DATA §2.4):** a porta batida (75 dB) tem corte perceptivo de 15 dB, mas o volume tocado cai só 3,75 dB (compressão acima de 45 dB). Fixado no teste `test_porta_batida_tem_corte_audivel_comprimido`.
- **Achado de cobertura de nível:** o mezanino da sandbox não tem queda alcançável por entradas (guardas, paredes e degraus de 1,2 m). Queda de altura de 1,5 m gera FALL (4,90 m/s).
- **Defeito novo:** BUG-016 (BAIXO): objeto segurado atravessa parede quando o jogador encosta nela (`test_objeto_na_mao_ao_encostar_na_parede`, registrado por nota).
- **Testes que falham de propósito:** nenhum.
- **Revisão do pipeline:** o `--import` regravou `game/default_bus_layout.tres` (só formato, sem mudança de comportamento); não revertido, para o Director decidir.

**Verificação do BUG-016 (commit `8c158df`, QA, 2026-11-21).** Pipeline 1× aprovado (código 0): padrão 469/469, propriedade 167/167, meta 26/26 (`EVIDENCE/F3-011_bug016_pipeline.txt`). Testes novos `test_f3011_bug016_verificacao.gd`: 7/7 verdes. Resultado: objeto leve corrigido (original, agachado, olhando para o chão, quina, batente e soltura recusada dentro de bloco, sem sobreposição em nenhum tick). **Objeto pesado: BUG-016 reaberto**, objeto atravessa a parede (profundidade de 0,748 m, 139 ticks); o teste documenta o defeito. Sem testes que falham de propósito.

**2ª verificação do BUG-016 (commit `a992082`, QA, 2026-11-21).** Pipeline 1× aprovado (código 0): padrão 469/469, propriedade 171/171, meta 26/26 (`EVIDENCE/F3-011_bug016_v2_pipeline.txt`). Testes `test_f3011_bug016_pesado.gd` (4) e `test_f3011_bug016_verificacao.gd` (7): 11/11 verdes nesta execução do pipeline. Pesado corrigido no caso principal, de costas, quina, soltura e arremesso. **BUG-016 reaberto**: pesado virado de costas, encostado na parede, fica no ponto antigo (0,70 m do alvo) até o jogador se afastar (defeito visual, BAIXO). Sem testes que falham de propósito.

**3ª verificação do BUG-016 (commit `b40c218`, QA, 2026-11-21): FECHADO.** Pipeline 1× aprovado (código 0): padrão 469/469, propriedade 176/176, meta 26/26 (`EVIDENCE/F3-011_bug016_v3_pipeline.txt`). 16/16 testes de BUG-016 verdes, incluindo muro de 0,05 m e 0,10 m, batente estreito, diagonal, giro de 360° encostado (`test_f3011_bug016_b40.gd`, 5 testes novos) e o de virar encostado, que a 2ª rodada reprovava (distância 0,000 m). Sem testes que falham de propósito.

## F4-011 — validação independente da Fase 4 (QA)

| Campo | Valor |
|---|---|
| Relatório | `Docs/QA/F4-011_VALIDATION.md` |
| Data e commit | 2026-11-24, base `839fb52`. Sem git: nada commitado |
| Veredito | **APROVADO COM RESSALVAS** (nenhum CRÍTICO ou ALTO em aberto; 5 MÉDIO e 1 BAIXO novos). Ressalva principal: o playtest (d) e (e) não foi alcançado no roteiro |
| Pipeline base (2×, sem os testes do QA) | 660/660 padrão (8143 e 8607 ms); propriedade 208/208 (156585 e 177130 ms); meta 26/26; estático 10/10. Código 0 nas duas (`EVIDENCE/F4-011_pipeline_run1.txt`, `_run2.txt`) |
| Pipeline final (2×, com os testes do QA) | 665/665 padrão (9193 e 9099 ms); propriedade 238/238 e 239/239; meta 26/26; estático 10/10. Código 0 nas duas (`EVIDENCE/F4-011_pipeline_final_run1.txt`, `_run2.txt`) |
| Comando | `powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1` |
| Filtro usado | `godot --headless --fixed-fps 60 --path game -s res://tests/run_all.gd -- --level=property --filter=f4011_` (lote final: 30 testes, 33,5 s; `EVIDENCE/F4-011_propriedades_final_1.txt`). Também `--filter=f4011_playtest` (`EVIDENCE/F4-011_playtest_log.txt`), `--filter=f4011_distracao` (`EVIDENCE/F4-011_distracao.txt`) e `--filter=f4011_contratos` sem `--level` (`EVIDENCE/F4-011_contratos_padrao.txt`, 5/5 em 0 ms cada) |
| Desempenho | `powershell -NoProfile -ExecutionPolicy Bypass -File tools/perf/run_perf.ps1` (uma execução, 3 repetições por configuração; `EVIDENCE/F4-011_perf_run1.txt`). O `F4-007_perf.txt` do Director foi preservado (backup e restauração, conferidos por `cmp`) |
| Áudio | `python -I tools/audio/check_regen.py --set world` → PASS (`EVIDENCE/F4-011_regen_world.txt`); `--set music` → PASS, hashes iguais aos do F4-010 (`EVIDENCE/F4-011_regen_music.txt`) |
| Testes que falham de propósito | **Nenhum.** Os que documentam defeitos (BUG-017, 018, 019, 020, 021 e 022) afirmam o comportamento observado e passam enquanto o defeito existir, na convenção do F3-011 |

- **Matriz do gate F4:** AI-01 a AI-08, PHY-12 e ARC-01 verdes, todos reexecutados nas quatro execuções do pipeline. Em jogo, AI-06 (firewall: sala e cozinha, 600 quadros, decisões idênticas após aquecimento), AI-02 (queda de objeto de 75 dB leva a INVESTIGATE, destino a 0,32 m do impacto) e PHY-12 (monitor a 8 m iluminado, +8,71 de estresse em 1 s) foram confirmados no jogo.
- **Cards F4-001 a F4-009:** 001 e 003 atendem com ressalva; 002, 006b, 008 e 009 atendem; 004, 005, 006a e 007 atendem com ressalvas (detalhes no relatório, seção 4).
- **Bugs novos:** BUG-017 (objeto no arco trava a porta por 76,7 s; MÉDIO), BUG-018 (rastejar nunca confirma; MÉDIO, decisão de design), BUG-019 (inclinação do olho em patrulha; BAIXO), BUG-020 (o Observer se desconfia da própria porta; MÉDIO), BUG-021 (contagem da captura durante a pausa; MÉDIO), BUG-022 (comportamento não repetível entre a primeira carga e as seguintes da sandbox; MÉDIO).
- **Playtest:** fase (a) cumprida (agachado no escuro, exposição 0,03, sem CHASE, Observer a 1,48 m no mínimo); fase (b) cumprida (INVESTIGATE após a corrida); fase (c) parcial (CHASE verificado, mas a captura veio no mesmo quadro, com o Observer a 0,40 m); fases (d) e (e) **não alcançadas** no roteiro.
- **Desempenho (média de 3 execuções):** com 1 inimigo, dentro de ±10% da tabela do Director; com 3, a propagação de um evento é 0,311 ms (orçamento 0,2; PERF-001 confirmado).
- **Suíte padrão:** subiu de 8,1–8,6 s para 9,1–9,2 s. Os 5 contratos do QA levam 0–1 ms; a causa do aumento não foi investigada.

### F4-011 — verificação v2 (QA, 2026-11-30)

| Campo | Valor |
|---|---|
| Relatório | `Docs/QA/F4-011_VALIDATION.md` (seção "Versão 2") |
| Working tree | Correções do Director para BUG-017 a BUG-021, sem commit, sem alteração de código de produção pelo QA |
| Pipeline final (1×, verde) | `powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1`: importação 10/10; estático 10/10; padrão **670/670 em 7491 ms**; propriedade **248/248 em 173520 ms**; meta 26/26; código 0. Saída em `EVIDENCE/F4-011_pipeline_v2_final.txt` |
| Playtest completo | `test_f4011_playtest.gd::test_i1_roteiro_fugir_do_observer`: 14 asserções, passa. Log completo em `EVIDENCE/F4-011_playtest_log.txt` (192 linhas). Montagem por checkpoints (`reset_to`) nas fases b, c e e, declarada no cabeçalho do teste |
| Verificação das correções | `test_f4011_correcoes.gd` (9 testes), saída em `EVIDENCE/F4-011_v2_correcoes_3.txt`. Resultados abaixo |
| Veredito | **REPROVADO** pelo critério (dois ALTO em aberto: BUG-023 e BUG-024). Se o Director reclassificar os dois como MÉDIO, o veredito vira APROVADO COM RESSALVAS |

- **BUG-017 — REABERTO (parcial).** O caso original (objeto no arco de `door_corredor_hall`) fica com parada máxima de 6,7 s (era 59,8 s), e o Observer atravessa depois de retirado o objeto. O caso de outra porta (`door_hall_quintal`) oscila: 13 trocas do link em 120 s, parada máxima 17,8 s (`test_a_...`).
- **BUG-018 — FECHADO.** Rastejando iluminado: a 2,4 m, CHASE em 1,73 s; a 2,7 m, só depois de o Observer chegar a 0,48 m; no escuro, a 2,0 m, só depois de chegar a 0,47 m. Consequência observada (decisão do Director): agachado no escuro, de frente, a 1,0 m, também confirma (CHASE em 1,67 s).
- **BUG-019 — FECHADO.** `PITCH_MAX_DEG` = 10°: a 52° ao nível dos olhos, o alvo é visto (0,859).
- **BUG-020 — FECHADO.** Porta aberta pelo Observer sai com a fonte `enemy_observer`; o sensor dele ouve 0 sons nos 6 quadros seguintes; o monitor do jogador recebe como som de inimigo; porta aberta pelo jogador mantém a fonte da porta.
- **BUG-021 — FECHADO.** Com a tela pausável: fade 1,00 antes e durante 3 s de pausa, 0 reinícios na pausa; após despausar, reinício em 90 quadros, uma vez.
- **BUG-022 — ACEITO** por decisão do Director: adiado para a F5, registrado em KNOWN_ISSUES como GAME-018, junto com o GAME-013.
- **BUG-023 — ABERTO, ALTO (novo).** Obstáculo de ~0,5 m fora de porta prende o Observer: isolado, parada de 57,4 s; na sandbox real (bloco no caminho do surgimento), parada de 59,1 s e afastamento de 0,58 m (`test_b_...`, `test_g_...`).
- **BUG-024 — ABERTO, ALTO (novo).** O Observer fica preso no degrau `Degrau_01` do hall ao investigar ou buscar: no playtest, de 37 s a 91 s e de 208 s a 267 s; de forma determinística, parada de 33,5 s em 40 s (`test_i_...`). A patrulha natural sem estímulo passa (`test_h_...`, parada máxima 1,3 s).
- **Playtest, fases:** (a) agachado no escuro, exposição 0,03, sem CHASE em 25 s (mínimo 0,00 m; estados PATROL 404, SUSPICIOUS 141, INVESTIGATE 703, SEARCH 252 quadros); (b) queda de objeto a 3 m do jogador agachado: INVESTIGATE em 720 quadros, destino a 0,15 m da queda, sem captura; (c) jogador em pé no corredor iluminado, Observer posto no hall virado para o corredor: CHASE em 48,82 s, grito de 75 dB, música de perseguição 1,00, estresse 71,6 → 100, sem captura no mesmo quadro; (d) porta da sala fechada atrás do jogador: SEARCH alcançado, perda de contato de 1,52 s desde a última visão (cumpre D4-09); (e) segunda tentativa: captura em 60,03 s (2,4 s depois do checkpoint no corredor), 1 captura, 1 reinício, entrada travada.
- **Testes que falham de propósito:** nenhum. Os defeitos (BUG-017 reaberto, BUG-023, BUG-024) são documentados por testes que afirmam o observado (`*_documenta` ou asserções "BUG-0NN reproduzido"), com o esperado escrito no `BUG_REPORTS.md`.
- **Suíte padrão nesta execução:** 7491 ms (a execução anterior deu 9193 ms; a variação não foi investigada).

### F4-011 — verificação v3 (QA, 2026-11-30)

| Campo | Valor |
|---|---|
| Relatório | `Docs/QA/F4-011_VALIDATION.md` (seções 1 e 3 a 7) |
| Working tree | Correções do Director de D4-11 (BUG-017 reaberto; BUG-023 e BUG-024), sem commit; sem alteração de código de produção pelo QA |
| Pipeline (1×, verde) | `powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1` (saída: `EVIDENCE/F4-011_v3_pipeline_run1.txt`): importação OK; estático 10/10; padrão **673/673 em 7589 ms**; propriedade **262/262 em 196645 ms**; meta 26/26; código 0; total 228,11 s |
| Testes novos do QA | `game/tests/property/qa/test_f4011_v3_travamento.gd`, 9 testes, todos passam. Filtro: `--level=property --filter=f4011_v3_travamento`. Saídas `EVIDENCE/F4-011_v3_run1_travamento.txt` a `_run5_travamento.txt` (a `run5` é a final) |
| Playtest de cinco fases | `test_f4011_playtest.gd` (13 asserções), duas execuções idênticas: `EVIDENCE/F4-011_v3_playtest_run1.txt` e `_run2.txt` |
| Desempenho | `tools/perf/run_perf.ps1`; cópia em `EVIDENCE/F4-011_v3_perf_run1.txt`. `F4-007_perf.txt` restaurado do backup e conferido por `cmp` |
| Testes que falham de propósito | **Nenhum.** Os que documentam defeito (BUG-017 e BUG-025) afirmam o observado e passam. Os de correção (BUG-023 e BUG-024) afirmam o esperado e passam |
| Veredito | **REPROVADO** (ALTO: BUG-017 reaberto e elevado a ALTO). Se o Director reclassificar BUG-017 como MÉDIO, o veredito vira APROVADO COM RESSALVAS |

- **BUG-017 — REABERTO, ALTO.** Objeto de 0,2 m no arco de `door_hall_quintal` por 120 s: parada máxima **117,65 s**; o link foi suspenso uma vez e não religou. Retirado o objeto com o Observer no arco, ele trava o próprio painel (bloqueador `Observer`, ângulo 72,9°): porta em movimento e bloqueada, link desligado, sem passagem em 150 s, e a interação do jogador é ignorada (`test_v3_bug017_arco_de_hall_quintal_120_s_e_remocao_documenta_parada`). Varredura de 10 s no arco, em três ciclos a partir do quintal: não reproduz; passa 2,5 s depois da remoção (`test_v3_varredura_arco_tres_vezes_arremessar_e_remover`, caracterização; paradas de 8,52 s, 9,17 s e 9,17 s).
- **BUG-023 — FECHADO.** Bloco de 0,5 m no caminho do quintal: parada máxima 2,83 s; no corredor: 1,2 s. Os dois passam depois da remoção (`test_v3_varredura_bloco_no_quintal_*` e `_no_corredor_*`).
- **BUG-024 — FECHADO.** Quina do `Degrau_01` cruzada nos dois sentidos, em patrulha: leste→oeste em 5,6 s; oeste→leste em 1,75 s; sobe 0,16 m (o topo real é 0,18 m) e volta ao piso; parada máxima 1,2 s. Impacto no canto antes de o Observer sair: parada 2,73 s (`test_v3_bug024_*`). Os dois playtests idênticos não param no degrau.
- **BUG-025 — ABERTO, MÉDIO (candidato novo).** Amostragem de 24 impactos (`test_v3_bug025_...`): 5 foram direto a SEARCH, sem INVESTIGATE; destino de INVESTIGATE até 4,98 m do impacto. Diagnóstico de 16 tentativas (`EVIDENCE/F4-011_v3_diag2_run1.txt`): o SEARCH direto ocorreu só quando a estimativa do cérebro não era alcançável (4 de 4), e a INVESTIGATE, quando era (12 de 12).
- **Custo por quadro (`test_v3_custo_*`).** Patrulha livre de 40 s: contato de parede em 25 de 2400 quadros (única situação em que a subida é tentada); 0 quadros de desvio; 0 desvios iniciados.
- **Desempenho (média de 3 execuções).** Física com 1 inimigo: 0,215 ms (Director: 0,184). Com 3 inimigos: 0,326 ms (0,314). Propagação por evento com 3 inimigos: **0,382 ms** (Director: 0,291; orçamento 0,2; PERF-001 agravado). Não atribuído a D4-11, sem A/B com o código base.
- **Lacuna no teste do Director.** `game/tests/property/qa/test_f4011_correcoes.gd::test_a_...` passa com o caso de BUG-017 (1 troca do link, 0 passagens), porque aceita `link.enabled == false`.
- **Diagnósticos temporários (só leitura)** ficaram fora de `game/tests`; logs em `EVIDENCE/F4-011_v3_diag_run2.txt`, `F4-011_v3_diag_run3.txt` e `F4-011_v3_diag2_run1.txt`.
- **Suíte padrão nesta execução:** 7589 ms.

### F4-011 — verificação v4 (QA, 2026-11-30)

| Campo | Valor |
|---|---|
| Relatório | `Docs/QA/F4-011_VALIDATION.md` (v4; seções 1 e 3 a 7) |
| Working tree | Correções do Director de D4-11 e D4-12 (BUG-017 via `door.gd` `get_blocker()` e `enemy_controller.gd` `_door_jammed`; BUG-025 via `enemy_brain.gd` `_snap_target`), sem commit; sem alteração de código de produção pelo QA |
| Pipeline (1×, verde) | `powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1` (saída: `EVIDENCE/F4-011_v4_pipeline_run1.txt`): importação OK; estático 10/10; padrão **678/678 em 9915 ms**; propriedade **268/268 em 271025 ms**; meta 26/26; código 0; total 306,05 s |
| Tempo da suíte padrão (medido a pedido do Director) | Pelo PowerShell, mesmo comando do pipeline: 10,1 s de parede, 9870 ms em testes (`EVIDENCE/F4-011_v4_padrao_isolado_ps_run1.txt`). Pelo Bash, duas rodadas: 48,7 s e 43,7 s (`EVIDENCE/F4-011_v4_padrao_isolado_run1.txt`, `_run2.txt`). Diferença de quatro vezes não investigada |
| Testes novos do QA | `game/tests/property/qa/test_f4011_v4_verificacao.gd`, 6 testes (todos passam; `EVIDENCE/F4-011_v4_final_verificacao.txt`). `test_f4011_v3_travamento.gd`, 9 testes com expectativas da v4 (todos passam; `EVIDENCE/F4-011_v4_final_v3_travamento.txt`) |
| Playtest de cinco fases | `test_f4011_playtest.gd` (13 asserções), duas execuções idênticas às da v3: `EVIDENCE/F4-011_v4_playtest_run1.txt` e `_run2.txt` |
| Desempenho | `tools/perf/run_perf.ps1`; cópia em `EVIDENCE/F4-011_v4_perf_run1.txt`. `F4-007_perf.txt` restaurado do backup e conferido por hash |
| Testes que falham de propósito | **Nenhum.** Os de correção (BUG-017, BUG-023, BUG-024, BUG-025) afirmam o esperado e passam; a caracterização da perseguição com porta aberta afirma a captura observada |
| Veredito | **APROVADO COM RESSALVAS.** Nenhum ALTO aberto. Ressalvas: PERF-001 (propagação com 3 inimigos, 0,385 ms, orçamento 0,2), observações O1, O4, O5 e O6 |

- **BUG-017 — FECHADO.** Com o Observer confinado no quintal (ponto 00, a 1,30 m da dobradiça) e o objeto no arco, retirado aos 30, 60 ou 120 s: passa ao hall em 8,4 s, parada máxima 3,13 s, porta livre no fim (`test_v4_bug017_confinado_retirado_aos_{30,60,120}_s_passa_ao_hall`). Jogador abre a porta com o Observer no giro: bloqueador = Observer, link ligado, passa em 14,0 s, parada máxima 8,07 s (`test_v4_bug017_jogador_abre_a_porta_com_o_observer_no_giro`). Perseguição com o jogador visível: captura em 14 s (`test_v4_perseguicao_com_porta_aberta_sobre_o_observer_termina_em_captura`).
- **BUG-025 — FECHADO.** Amostragem original: 0 de 24 foram direto a SEARCH (v3: 5 de 24); 24 de 24 com INVESTIGATE (`test_v3_bug025_impactos_atras_de_passagem_levam_a_investigacao`). Outras passagens (sala-cozinha e sala-corredor): 0 de 36 direto a SEARCH; 36 de 36 com INVESTIGATE; 0 trocas de destino por tentativa (`test_v4_bug025_outras_passagens_investigam_o_ponto_alcancavel`). Residual de estimativa (até 4,7 m do impacto, D-07) registrado como O4.
- **BUG-023 e BUG-024 — continuam FECHADOS** após D4-12. Obstáculo no caminho: parada máxima 2,83 s (quintal) e 1,2 s (corredor). Quina do `Degrau_01` nos dois sentidos: cruza em 5,6 s e 1,75 s, sobe 0,16 m, volta ao piso, parada máxima 1,2 s. Impacto no canto (com INVESTIGATE agora): parada 3,05 s.
- **Playtest:** fases (a) a (e) cumpridas; (c) CHASE em 48,45 s; (d) perda de contato 1,52 s; (e) captura com 1 reinício; 13 asserções, duas execuções idênticas.
- **Desempenho (média de 3 execuções).** Física com 1 inimigo: 0,203 ms (Director: 0,184). Com 3 inimigos: 0,320 ms (0,314). Propagação por evento com 3 inimigos: **0,385 ms** (Director: 0,291; orçamento 0,2; PERF-001 agravado). Não atribuído a D4-11/D4-12, sem A/B com o código base.
- **Nota de método:** parada medida depois de `player_captured` é estado de captura (a fase não reinicia no teste), não travamento. Foi o caso do candidato de perseguição (parada de 76 s, com captura em 14 s).
- **Execuções com falha de montagem do próprio teste, mantidas como histórico:** `EVIDENCE/F4-011_v4_run1_verificacao.txt` (o jogador ficava a 1,1 m do ponto de origem da cozinha; o Observer o via e entrava em CHASE; corrigido na run2 com o jogador no quintal) e `_run3_verificacao.txt` (o jogador ficava visível pela porta aberta; a captura foi confundida com travamento; corrigido na run4 afastando o jogador sem linha de visão). `_run6_candidato.txt` é uma rodada com filtro errado (0 testes).
- **Suíte padrão nesta execução:** 9915 ms no pipeline; 10,1 s isolada pelo PowerShell.

### F5-000 — verificação independente de D5-01 (percepção de perto; QA, 2026-11-30)

| Campo | Valor |
|---|---|
| Mudança verificada | `game/components/perception/vision_sensor.gd` (Director): `PERIPHERAL_RANGE_M` = 1,0 m no plano do olho ao centro do alvo dispensa o cone; o resto da fórmula de DATA §3.2 e a confirmação de DATA §3.3 não mudam |
| Pipeline (1×, verde) | `powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1` (saída: `EVIDENCE/F5-000_pipeline_run1.txt`): importação OK; estático 10/10; padrão **691/691 em 10339 ms**; propriedade **273/273 em 277450 ms**; meta 26/26; código 0; total 313,06 s |
| Testes do QA | `game/tests/integration/qa/test_f5000_d501_sensor.gd` (9, sensor real com fórmula); `game/tests/integration/qa/test_f5000_d501_jogador_real.gd` (1, jogador real de `player.tscn`, luz fixa de exposição 0); `game/tests/property/qa/test_f5000_passagem.gd` (3, passagem real na sandbox); `game/tests/property/qa/test_f5000_cone_patrulha.gd` (1, cone sobre a ronda); `game/tests/property/qa/test_f5000_esconderijo.gd` (1, mapa de esconderijos); `game/tests/property/qa/test_f4011_playtest.gd` (fase a adaptada) |
| Testes que falham de propósito | **Nenhum.** O candidato BUG-026 é documentado por asserção do observado |
| Veredito | **APROVADO COM RESSALVA.** D5-01 funciona para agachado e em pé e cumpre o pedido (colado visto; 1,2 a 2,0 m fora do cone invisível; atrás de parede e de porta fechada não visto). Ressalva: BUG-026 (rastejando colado a 0,8–1,0 m não confirma), MÉDIO, para decisão do Director |

- **Fórmula (código lido e confirmado).** `_in_view` aceita o alvo a até 1,0 m no plano sem o teste do cone; `visibility_of` continua produto de linha de visão × distância × luz × postura × (1 − ocultação). A distância da fórmula é a 3D do olho ao centro; o piso de luz (0,6) vale até 1,5 m 3D. Testes do Director (3) passam, e a mutação deles (`PERIPHERAL_RANGE_M = −1`) quebra dois, como descrito.
- **Sensor (`test_f5000_d501_sensor.gd`, 9 testes, todos passam).** Esperados pela fórmula com a distância 3D. Agachado colado atrás a 0,5 m: 0,358 (visto, acima de 0,2). Em pé: 0,598. Limite de 1,0 m no plano: 0,99 m visto, 1,01 m não visto. Rastejando colado a 0,5 m com marcadores sintéticos (centro a 1,505 m em 3D): 0,035 (acima do piso, por pouco fora). Fora do cone e de 1,0 m: 1,2 m e 2,0 m, de lado, atrás e na diagonal: zero em todas as posturas. Controle à frente a 1,5 m: visto pela fórmula. Parede de 0,1 m e porta fechada real (`door.tscn`) entre sensor e alvo colado: zero; sem a porta, visto (0,357).
- **Jogador real (`test_f5000_d501_jogador_real.gd`, luz fixa exposição 0; pior caso para o inimigo).** Visibilidade por postura e posição: em pé atrás a 0,3/0,5/0,8/1,0 m: 0,598/0,598/0,597/0,596; agachado: 0,358/0,358/0,357/0,357; rastejando: **0,208/0,208/0,035/0,035**. A 1,2 m atrás, 1,2 m ao lado e 2,0 m ao lado: zero nas três posturas. Controle à frente a 1,5 m (no cone): em pé 0,099, agachado 0,059, rastejando 0,034.
- **Passagem real (`test_f5000_passagem.gd`, sandbox, Observer em patrulha natural, jogador sobre a rota no corredor, exposição 0,03 a 0,76).** Agachado: visto em 7,8 s, visibilidade máxima 0,358, distância mínima 0,49 m, **CHASE em 16,7 s** (8,9 s depois da visão). Em pé: visto em 7,9 s, máximo 0,598, mínima 0,48 m, **CHASE em 14,8 s** (6,9 s depois). Rastejando: visto em 7,8 s, máximo **0,208**, mínima 0,48 m, **CHASE em 20,0 s** (12,3 s depois, confirmação lenta no limite do mínimo). Respostas à pergunta do coordenador: agachado e rastejando colados confirmam; o rastejando confirma só quando o Observer passa a cerca de 0,5 m.
- **Esperados da primeira versão do QA, corrigidos.** As minhas primeiras expectativas usavam a distância no plano na fórmula; a fórmula usa a 3D. Os números observados batem com a fórmula 3D. Corrigido nos testes; não é defeito de produção.
- **Esconderijo da fase (a) (`test_f4011_playtest.gd`, adaptado).** A fase (a) saiu da rota: o esconderijo é (23,5; −5,5), exposição 0,35, a 4,30 m do ponto de ronda mais próximo (verificado pelo teste: mais de 1,0 m) e a 6,20 m do Observer no mínimo da fase. Havia 27 pontos andáveis que nunca ficam no cone durante os 40 s de patrulha (`test_f5000_cone_patrulha.gd`), todos no lado leste do quintal, a 2,0 a 4,3 m da rota; o escolhido é o mais escuro deles. A fase (a) continua afirmando zero CHASE: passa.
- **Limitação da fase (a).** Na janela da fase (a), o Observer contou 46 quadros com o jogador no cone por ângulo (16 m, 110°), mas visibilidade máxima **zero** (linha de visão bloqueada pelas paredes e pela porta). Na medição estática, sem o jogador, o mesmo ponto teve zero quadros no cone em 40 s. A diferença entre as duas medições (janela de tempo, ou efeito do jogador) não foi investigada. Então "fora do cone" vale na medição estática e "fora de vista" vale na fase.
- **Fase (b) do playtest, também adaptada.** A queda passou para 3 m ao sul do jogador (quintal, atrás da porta fechada), e o Observer foi posto no hall (18,5; −0,7). O destino de INVESTIGATE ficou a 3,99 m da queda e a 6,2 m do jogador: o Observer não foi ao jogador. Mudei a asserção de "a até 2 m da queda" para "a pelo menos 2 m do jogador": a primeira era minha, sem base de distância, e a estimativa de audição tem erro de vários metros (D-07, O4). Declaro a mudança: o critério do teste é o que importa (não ir ao jogador).
- **Playtest das cinco fases (adaptado).** Execuções finais `EVIDENCE/F5-000_playtest_adaptado_v3_run1.txt` e `_run2.txt` (idênticas; passam). Cinco fases cumpridas; 14 asserções. Fase (c) CHASE em 49,02 s; (d) perda de contato 1,52 s; (e) captura com 1 reinício.
- **Firewall e AI-06 intactos.** `test_f4011_firewall`: 2/2 (`EVIDENCE/F5-000_firewall_run1.txt`). `test_ai06_invariancia_smoke`: 4/4 (`EVIDENCE/F5-000_ai06_run1.txt`). Sensor do Director (`test_vision_sensor.gd`): 15/15 (`EVIDENCE/F5-000_vision_sensor_diretor_run1.txt`).
- **Achado:** BUG-026 (MÉDIO, aberto para o Director): rastejando colado no escuro, a 0,8 e 1,0 m no plano, é visto com 0,035 e não confirma; a luz de 1,5 m é medida em 3D e não cobre o centro baixo da postura. Ver `BUG_REPORTS.md`.
- **Suíte padrão nesta execução:** 10339 ms no pipeline.

### F5-000 v2 — verificação independente da correção do BUG-026 (QA, 2026-11-30)

| Campo | Valor |
|---|---|
| Mudança verificada | `game/components/perception/vision_sensor.gd` (Director): na faixa de perto (D5-01: centro até 1,0 m no plano e até `PERIPHERAL_MAX_RISE_M` = 0,3 m acima do olho), o piso de luz de 0,6 vale mesmo com a distância 3D acima de 1,5 m (`light_factor(exposure, distance, peripheral)`) |
| Pipeline (1×, verde) | `powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1` (saída: `EVIDENCE/F5-000_v2_pipeline_run1.txt`): importação OK; estático 10/10; padrão **696/696 em 9993 ms**; propriedade **276/276 em 277595 ms**; meta 26/26; código 0; total 313,61 s |
| Testes novos do QA (v2) | `game/tests/integration/qa/test_f5000_v2_bug026.gd` (3: mezanino com o jogador real na borda, controle de frente, rastejando atrás a 0,8 e 1,0 m no chão); `game/tests/property/qa/test_f5000_v2_passagem.gd` (3: passagem real a 0,8–1,0 m da rota, nas três posturas, no mesmo ponto). Testes da v1 e o sensor/jogador real foram reexecutados e passam |
| Testes que falham de propósito | **Nenhum.** |
| Veredito | **BUG-026 FECHADO.** Observação O8 (tempo de confirmação de rastejar, BAIXO) para decisão do Director. Veredito F5-000: **APROVADO**, com a observação O8 registrada |

- **Correção confirmada (jogador real, luz fixa de exposição 0).** Rastejando atrás a 0,3, 0,5, 0,8 e 1,0 m: visibilidade 0,208 em todos (antes da correção: 0,035 a 0,8 e 1,0 m). Zero a 1,2 m e mais, em todas as posturas. Agachado (0,358) e em pé (0,598) inalterados (`test_f5000_d501_jogador_real.gd`).
- **Passagem real na sandbox (a 0,8–1,0 m da rota, o mesmo ponto nas três posturas; exposição 0,46; Observer em patrulha natural).** Vê o jogador em 17,0–17,1 s, a 0,99 m. Visibilidade máxima: rastejando **0,2077** (antes 0,035), agachado 0,358, em pé 0,598. CHASE: agachado em 18,7 s, em pé em 18,1 s; rastejando **não** entra em CHASE nos 40 s (`EVIDENCE/F5-000_v2_passagem_posturas_run1.txt`).
- **Por que rastejando não confirma na passagem (O8).** A confirmação acumula `visibilidade × dt` por quadro, com teto de 0,6 s (`enemy_brain.gd`, `_add_confirmation`; DATA §3.3). Com 0,208, precisa de cerca de 2,9 s dentro da zona de visão; agachado (0,358) precisa de cerca de 1,7 s, e em pé (0,598) de cerca de 1,0 s. Uma passagem a 1 m dura cerca de 1 s. O erro corrigido foi o limiar de visibilidade; a diferença restante é de tempo, e é a regra de confirmação. Decisão do Director: aceitar, ou definir tempo próprio para rastejar.
- **Mezanino (jogador real, plataforma em y = 1,15 m, Observer no chão atrás, a 0,8 m; modelo sintético, sem guarda-corpo).** Rastejando na borda: 0,209 (visto). Agachado na borda: 0,359 (visto). Em pé na borda: centro 0,388 m acima do olho, fora da faixa de perto; o cone vale e não é visto (0,0). De frente, em pé (controle): 0,598. A altura de 0,3 m funciona como esperado. Limite: a geometria real do mezanino e o guarda-corpo não foram modelados.
- **Limpeza do teste (não de produção).** O auxiliar de postura do meu teste não saía de rastejar (o motor usa `crawl_pressed` para sair de rastejar); corrigido antes da medição. A passagem por "trajetória de referência" foi descartada: com o jogador visível no ponto de partida, o Observer reagia em 1466 de 2400 quadros e a trajetória não era de patrulha. A referência passou a ser a rota de navegação entre os pontos de ronda.
- **Suíte padrão nesta execução:** 9993 ms no pipeline.

