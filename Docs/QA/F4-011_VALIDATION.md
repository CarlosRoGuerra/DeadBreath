# Validação independente da Fase 4 — F4-011

| Campo | Valor |
|---|---|
| Data | 2026-11-24 (validação); 2026-11-30 (v2, correções); 2026-11-30 (v3, BUG-017 reaberto e BUG-023/024 com D4-11); **2026-11-30 (v4: BUG-017 e BUG-025 com as correções de D4-11 e D4-12; este documento substitui o anterior)** |
| Responsável | QA Engineer (contexto novo; não implementou nada da F4) |
| Base | commit `839fb52` (`main`). Sem git: nada commitado. Working tree com as correções do Director até D4-12 |
| Arquivos do QA | `game/tests/integration/qa/test_f4011_contratos.gd`; `game/tests/integration/qa/fixtures/f4011_mundo.gd` e `f4011_luz_fixa.gd`; `game/tests/property/qa/test_f4011_{visao,firewall,portas,captura,monitor,regressao_audio,playtest,distracao,correcoes,v3_travamento,v4_verificacao}.gd` (+ `.uid`); `Docs/QA/F4-011_VALIDATION.md`; `Docs/QA/EVIDENCE/F4-011_*`; seções em `TEST_RESULTS.md` e `BUG_REPORTS.md`. Nenhum arquivo de produção, cena, `.tres` ou teste de outro autor foi alterado pelo QA |
| Ambiente | Windows 11, Godot 4.7.2.stable (`D:\DevTools\Godot\4.7.2`), `--headless --fixed-fps 60`. Áudio não ouvido: a evidência de som vem de eventos e logs |
| Isolamento | Pipeline com o perfil padrão. Os testes de cena usam `restart_callable` (contador), nunca `reload_current_scene`. Diagnósticos temporários (leitura apenas) ficaram fora de `game/tests`, no scratchpad da sessão |

## 1. Veredito

**APROVADO COM RESSALVAS.** Nenhum CRÍTICO ou ALTO em aberto.

- **BUG-017 (ALTO na v3): FECHADO.** A parada permanente e a porta travada pelo próprio Observer não ocorrem mais. Retirado o objeto com o Observer confinado no quintal (aos 30, 60 ou 120 s), ele passa ao hall em 8,4 s, com parada máxima de 3,1 s e a porta livre. Com o jogador abrindo a porta com o Observer no giro, ele passa em 14,0 s e a parada máxima é de 8,07 s.
- **BUG-025 (MÉDIO na v3): FECHADO.** SEARCH direto em 0 de 24 impactos da amostragem original (v3: 5 de 24) e em 0 de 36 nas outras passagens (sala-cozinha e sala-corredor). Os 60 impactos foram a INVESTIGATE, sem troca de destino por tick.
- **BUG-023 e BUG-024: continuam FECHADOS** depois de D4-12 (que mexeu em INVESTIGATE e LOST_CONTACT). Obstáculo no caminho contornado (parada de 1,2 a 2,8 s); quina do `Degrau_01` cruzada nos dois sentidos, com subida de 0,16 m e volta ao piso.
- **Ressalvas (não reabrem):** PERF-001 (propagação com 3 inimigos, 0,385 ms contra o orçamento de 0,2; agravado frente a 0,291 ms no F4-007; sem A/B, não atribuído a D4-11); observações O1, O4, O5 e O6 (seção 11, para decisão do Director). BUG-018 com consequência a decidir; ARC-01 com resíduo GAME-015; BUG-022 ACEITO (GAME-018, F5).
- **Playtest de cinco fases:** duas execuções idênticas às da v3 (`EVIDENCE/F4-011_v4_playtest_run1.txt` e `_run2.txt`); as fases (a) a (e) são alcançadas e as 13 asserções passam.
- **Pipeline completo, 1×, verde:** estático 10/10; padrão 678/678; propriedade 268/268; meta 26/26; código 0; total 306,05 s.

## 2. Pipeline completo

Comando: `powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1`.

| Etapa | Base 1 (839fb52) | Final v2 | Final v3 | **Final v4** |
|---|---|---|---|---|
| importacao | OK (3067 ms) | OK (3074 ms) | OK (3163 ms) | **OK (3179 ms)** |
| estatico | 10/10 | 10/10 | 10/10 | **10/10** |
| padrão | 660/660, 8143 ms | 670/670, 7491 ms | 673/673, 7589 ms | **678/678, 9915 ms** |
| propriedade | 208/208, 156585 ms | 248/248, 173520 ms | 262/262, 196645 ms | **268/268, 271025 ms** |
| meta | 26/26 | 26/26 | 26/26 | **26/26** |
| Tempo total | 187,43 s | 204,23 s | 228,11 s | **306,05 s** |
| Código | 0 | 0 | 0 | **0** |

Saída: `EVIDENCE/F4-011_v4_pipeline_run1.txt`. ERROR do engine contado, não reprova: padrão 16, propriedade 1 (já conhecidos).

**Tempo da suíte padrão (pedido do Director, medido nesta rodada):**
- No pipeline: 9,9 s (9915 ms em testes; 10,2 s de processo).
- Isolada, pelo PowerShell (mesmo comando do pipeline): 10,1 s de parede; 9,87 s em testes. Registrado em `EVIDENCE/F4-011_v4_padrao_isolado_ps_run1.txt`.
- Isolada, pelo shell Bash, duas rodadas: 48,7 s e 43,7 s (`EVIDENCE/F4-011_v4_padrao_isolado_run1.txt`, `_run2.txt`). A diferença de quatro vezes para a mesma linha de comando não foi investigada. Nenhum processo Godot residual foi encontrado. Nenhum teste isolado domina o tempo (o mais lento leva 1,6 s).
- A suíte padrão continua abaixo de 10 s quando rodada como o pipeline roda. O aumento frente à v2 (7,5 s) vem de carga da máquina, não de um teste específico, segundo o coordenador; a causa não foi isolada aqui.
- Propriedade: 271 s no pipeline contra 196 s na v3. Os seis testes novos da v4 levam de 1 a 4 s cada, e o tempo extra não foi isolado.

## 3. Verificação das correções (v4, 2026-11-30)

Arquivos: `game/tests/property/qa/test_f4011_v3_travamento.gd` (9 testes, revisados pelo QA; as expectativas da v4 do Director foram julgadas) e `game/tests/property/qa/test_f4011_v4_verificacao.gd` (6 testes novos). Testes que afirmam o esperado da correção passam: se algum falhar, o defeito reabre.

| Bug | Estado | Como foi tentado quebrar | Resultado medido |
|---|---|---|---|
| BUG-017 (objeto no arco) | **FECHADO** (era ALTO, REABERTO na v3) | Observer confinado no quintal, no ponto 00 (a 1,30 m da dobradiça), objeto no arco por 30, 60 e 120 s, retirado; jogador abre a porta com o Observer no giro; perseguição com o jogador visível pela porta aberta | Retirado aos 30/60/120 s: passa ao hall em 8,4 s, parada máxima 3,13 s, porta livre no fim. Autotravamento: bloqueador = Observer, link ligado, passa em 14,0 s, parada máxima 8,07 s. Perseguição: alcança o jogador e captura em 14 s (a parada longa depois é o estado de captura, descontado) |
| BUG-025 (estimativa fora da área andável) | **FECHADO** (era MÉDIO, ABERTO na v3) | Amostragem original (4 combinações, 24 tentativas) e outras passagens sala-cozinha e sala-corredor (3 pares, 36 tentativas); destino de INVESTIGATE acompanhado por tick | Original: 0 SEARCH direto (v3: 5); 24 de 24 INVESTIGATE. Outras passagens: 0 SEARCH direto; 36 de 36 INVESTIGATE; 0 trocas de destino por tentativa. Residual: destino até 4,7 m do impacto (erro da estimativa, D-07; observação O4) |
| BUG-023 (obstáculo no caminho) | **FECHADO** (confirmado) | Bloco de 0,5 m no caminho do quintal e do corredor, por 10 s, retirado | Quintal: parada 2,83 s; corredor: 1,2 s; ambos passam depois da remoção. Testes do Director (`test_b_`, `test_g_`, `test_bug023_...`) passam |
| BUG-024 (degrau `Degrau_01`) | **FECHADO** (confirmado) | Patrulha nos dois sentidos; impacto no corredor com o Observer ainda no canto | Leste→oeste: cruza em 5,6 s, sobe 0,163 m, volta ao piso, parada 1,2 s. Oeste→leste: cruza em 1,75 s, sobe 0,158 m, volta ao piso, parada 0,47 s. Impacto no canto (com INVESTIGATE agora): parada 3,05 s, sobe 0,17 m |
| BUG-018 a BUG-021 | FECHADOS (v2) | Suíte completa | Todos os testes de visão, captura e som passam nas 268 da propriedade e nas 678 do padrão |
| BUG-022 | ACEITO (GAME-018) | — | Adiado para a F5 |

**Testes do Director que passam com a v4:** `test_enemy_brain_d412.gd` (4), `test_porta_fechar.gd::test_get_blocker_...`, `test_enemy_travamento.gd` (5), e `test_f4011_correcoes.gd` (a, b, g, i). O `test_a_` aceita o link desligado enquanto há objeto no arco (confinamento); a parada sem objeto é coberta pelos testes da v3 e da v4.

## 4. Playtest de cinco fases (`test_f4011_playtest.gd`, 13 asserções, passa nas duas execuções)

Logs: `EVIDENCE/F4-011_v4_playtest_run1.txt` e `_run2.txt`. Idênticos entre si e aos da v3: o D4-12 não trocou nenhum destino neste roteiro (as pistas dele são alcançáveis). As ações do jogador são entradas simuladas; a montagem é declarada no cabeçalho do teste (checkpoints `reset_to` nas fases b, c e e; lâmpada de teste só na fase c).

| Fase | O que foi feito | Resultado medido | Veredito |
|---|---|---|---|
| (a) | Agachado no ponto mais escuro perto da rota (exposição 0,03) | 25 s sem CHASE: PATROL 382, SUSPICIOUS 141, INVESTIGATE 531, SEARCH 446 quadros; distância mínima **0,00 m** (observação O1) | **cumprida** |
| (b) | Queda de objeto a 3 m do jogador agachado (75 dB) | INVESTIGATE em **720** quadros; destino a **0,44 m** da queda; sem captura | **cumprida** |
| (c) | Jogador em pé no corredor iluminado; Observer no hall | CHASE em **48,45 s**, a 9,75 m; grito de 75 dB; música de perseguição **1,00**; estresse **72,6 → 100** | **cumprida** |
| (d) | Fuga para a sala e porta fechada atrás do jogador | LOST_CONTACT com **perda de contato de 1,52 s** (D4-09); SEARCH alcançado | **cumprida** |
| (e) | Segunda tentativa: Observer no corredor (checkpoint), atraído por impacto na sala | **Captura**; 1 captura, **1 reinício**, entrada travada | **cumprida** |

## 5. Varreduras e autotravamento

| Varredura | Medido | Resultado |
|---|---|---|
| Bloco no caminho do quintal, 10 s, retirado | Parada 2,83 s; passa ao hall em 8,15 s; sem o bloco, do mesmo ponto, passa em 2,97 s | OK |
| Bloco no caminho do corredor, 10 s, retirado | Parada 1,2 s; sem o bloco, passa em 10,5 s | OK |
| Objeto no arco, 3 ciclos de 10 s, retirado | Paradas 8,52 s, 9,17 s, 9,17 s (caracterização; limite de 9 s passado em 2 ciclos); passa 2,5 s depois | OK, limítrofe |
| Objeto no arco, 120 s, retirado com o Observer confinado | Passa ao hall em 8,4 s; parada máxima 3,13 s; porta livre | **OK (era a falha do BUG-017 na v3)** |
| Objeto no arco aos 30 s e aos 60 s | Idêntico ao caso de 120 s (o Observer já estava parado desde os primeiros segundos) | OK |
| Jogador abre a porta com o Observer no giro (jogador fora de vista) | Bloqueador = Observer; link ligado; passa em 14,0 s; parada máxima 8,07 s | OK, mas próximo do limite de 9 s (ressalva) |
| Jogador abre a porta com o Observer no giro, jogador visível pela porta | Observer sai do painel em ~8 s, entra em CHASE e alcança o jogador: **captura** em 14 s | Observado (caracterização); a parada longa depois é o estado de captura |
| Impacto no corredor com o Observer no canto, antes de sair | Parada máxima 3,05 s; INVESTIGATE e depois SEARCH; sobe 0,17 m | OK (BUG-024) |

**Nota de método:** a versão de teste não reinicia a fase depois da captura, então qualquer parada medida depois de `player_captured` é o estado de captura, não um travamento. Foi o caso do candidato de perseguição (parada de 76 s, com captura em 14 s).

## 6. Cards F4-001 a F4-009

| Card | Resultado | Evidência e ressalvas |
|---|---|---|
| F4-001 PerceivableTarget + VisionSensor | **atende com ressalva** | Fórmula (contratos); BUG-018 e BUG-019 fechados. Consequência do BUG-018: agachado no escuro a 1 m confirma |
| F4-002 HearingSensor + entrega | **atende** | NOI-01 verde; som de queda atrai ao ponto. BUG-025 fechado (estimativa fora da área andável agora investiga o ponto alcançável mais perto) |
| F4-003 EnemyBrain (FSM) | **atende** | DATA §3.3 conferidas; D4-12 mantém o estado e troca só o destino |
| F4-004 EnemyController + navegação + Observer | **atende com ressalvas** | BUG-017, BUG-023 e BUG-024 fechados. Ressalvas: O5 (Observer confinado fica parado no quintal enquanto o objeto estiver no arco); O6 |
| F4-005 Captura básica | **atende com ressalva** | C1 a C4 verdes; BUG-021 fechado. GAME-014 (sem rearme) continua |
| F4-006a Música e falas | **atende** | H1 verde. Regeneração de áudio não refeita na v4 (sem mudança de áudio nesta rodada) |
| F4-006b PlayerThreatMonitor | **atende** | M1 a M5 verdes |
| F4-007 Medição de desempenho | **atende com ressalva** | Reexecutada na v4 (seção 7); PERF-001 agravado |
| F4-008 Sandbox para a IA | **atende com ressalva** | Rota e portas verdes; a geometria do degrau foi medida: topo de 0,18 m |
| F4-009 Integração do jogador | **atende** | G1 a G3 verdes |

## 7. Custo por quadro e desempenho

**Gate do passo de subida e do desvio (contadores lidos com `get()`):** patrulha livre de 40 s (2400 quadros): contato de parede em **25** quadros (única situação em que `_try_step_up` é tentado); **0** quadros em desvio e **0** desvios iniciados; contagem de travamento acima de zero em 1004 quadros, com máximo de 0,28 s (abaixo do gatilho de 2,0 s). Esse gate não mudou com D4-12.

**Desempenho (`tools/perf/run_perf.ps1`, 3 execuções por configuração, médias em ms).** Saída: `EVIDENCE/F4-011_v4_perf_run1.txt`. O `F4-007_perf.txt` do Director foi preservado: cópia de segurança (`F4-011_v3_perf_F4-007_original_backup.txt`), execução, restauração e conferência por hash (idêntico ao original).

| Medida | 1 inimigo: Director (F4-007) | 1 inimigo: v4 | 3 inimigos: Director | 3 inimigos: v4 |
|---|---|---|---|---|
| Total física, média | 0,184 | **0,203** (+10%) | 0,314 | **0,320** (+2%) |
| Total processo, média | 0,060 | 0,060 | 0,063 | 0,061 |
| **Propagação por evento** | 0,150 | 0,139 | **0,291** | **0,385** (+32%) |

Orçamentos: inimigos ≤ 1,0 ✔; propagação ≤ 0,2: ✔ com 1 inimigo, **✗ com 3 (PERF-001 / GAME-016, agravado de 0,291 para 0,385 ms)**. A v4 não mudou o caminho da propagação; a diferença frente ao F4-007 vem de mudanças acumuladas desde 2026-11-24 (portas, som de porta, visão), e não foi atribuída a D4-11/D4-12 sem A/B com o código base. A busca de ponto alcançável de D4-12 roda só quando o destino de INVESTIGATE ou LOST_CONTACT é inalcançável, e não por quadro. O harness de perf não exercita essa troca, então o custo de D4-12 não foi medido diretamente.

## 8. Áudio

- Falas uma vez por transição, com 55 e 75 dB e legenda (`test_h1_`): verde na suíte da v4.
- Regeneração determinística (`check_regen.py`): feita na v2 (PASS). Não refeita na v4.
- **Não ouvi nada.** Ver seção 12.

## 9. Bugs (estado em `Docs/QA/BUG_REPORTS.md`)

| ID | Sev. | Título | Estado (v4) |
|---|---|---|---|
| BUG-017 | ALTO | Objeto no arco: o Observer para e não religa o link; retirado o objeto, continuava parado e a porta ficava travada | **FECHADO** (v4) |
| BUG-025 | MÉDIO | Estimativa de audição fora da área andável: SEARCH direto (21% na v3) | **FECHADO** (v4) |
| BUG-023 | ALTO | Obstáculo fora de porta congela o Observer | **FECHADO** (v3, confirmado v4) |
| BUG-024 | ALTO | Observer preso no degrau `Degrau_01` | **FECHADO** (v3, confirmado v4) |
| BUG-022 | MÉDIO | Comportamento não repetível entre a primeira carga e as seguintes | **ACEITO** (Director; F5; GAME-018) |
| BUG-018 a BUG-021 | MÉDIO/BAIXO | Rastejar, olho inclinado, porta própria, pausa na captura | **FECHADOS** (v2) |

## 10. Testes que falham de propósito

Nenhum. Os testes da v4 afirmam o comportamento esperado da correção (BUG-017, BUG-025, BUG-023, BUG-024) e passam. O caso de perseguição com porta aberta é caracterização (afirma a captura observada) e passa. Se uma correção falhar, o teste correspondente falha e o defeito reabre.

## 11. Observações para o Director (não são bugs ainda)

- **O1 — passagem a 0,00 m sem detecção:** na fase (a) do playtest, o Observer passou a 0,00 m do jogador agachado no escuro, sem CHASE e sem captura. O Observer (camada 4) e o jogador (camada 3) não colidem; a captura é por área, só em CHASE. Decisão de design, a levar ao gate com recomendação (o GDD não define detecção por proximidade ou contato).
- **O2 — escada até o mezanino:** em SEARCH ou INVESTIGATE, o Observer sobe até 1,08 m e volta ao piso. Confirmado pelo Director como intencional (escada e mezanino na malha; o jogador pode se esconder lá).
- **O3 — texto da v2:** "degrau de 0,09 m" em BUG-024 era a altura do centro; o topo é 0,18 m. Corrigido no `BUG_REPORTS.md`.
- **O4 — erro da estimativa de audição:** o destino de INVESTIGATE fica até 4,7 m do ponto real do impacto (D-07, erro proporcional aos dB perdidos). Não é a escolha do destino (que está correta), mas o Observer pode investigar outro cômodo. Decidir se o erro é aceito.
- **O5 — confinamento parado:** com o objeto no arco de `door_hall_quintal`, o Observer fica parado no quintal, no ponto 00, sem destino alcançável, por ~117 s medidos. Não ronda o quintal. Confinamento de D4-09 como descrito; a ociosidade é decisão do Director.
- **O6 — porta travada por objeto:** com um objeto no arco, a interação do jogador com a porta é ignorada (`door.gd`: `if _moving: return`), comportamento de F3. Ele pode retirar o objeto, então não há travamento permanente. Severidade BAIXO; o Director decide se a porta deve responder ao jogador nesse caso.

## 12. Ficou sem verificar

- **Escuta do usuário** (áudio não ouvido): timbre das falas procedurais, crossfade de música, volume do grito, limitador do Master, chiado sobreposto (BUG-013).
- **Arremesso real** como distração: os testes usam emissor de teste no ponto da queda, pelo mesmo caminho do `NoiseEmitter`. A mira e a física do arremesso não foram exercitadas.
- **Atribuição do desempenho:** sem A/B com o código base, não é possível atribuir o aumento de propagação a D4-11 ou D4-12.
- **Comparação com a base `839fb52`** para BUG-023 e BUG-024: não feita.
- **Reinício real** (`reload_current_scene`) com o jogo pausado: só o contador foi exercido.
- **Desempenho** em janela, com GPU e na especificação mínima (F7). Só headless.
- **Causa do tempo da suíte** entre execuções (10 s no PowerShell; 43–49 s no Bash com a mesma linha de comando; 271 s de propriedade): não investigada.

## 13. Itens para o Director decidir

1. **O1 (passagem a 0 m sem detecção):** decisão de design, levada ao gate com recomendação.
2. **O4 (erro da estimativa de até 4,7 m):** aceitar o erro (D-07) ou reduzir o disco de erro.
3. **O5 (confinamento parado):** aceitar a ociosidade no quintal enquanto o objeto estiver no arco, ou fazer o Observer rondar o que ainda é alcançável.
4. **O6 (porta travada por objeto):** BAIXO; decidir se a porta deve responder ao jogador.
5. **PERF-001:** agravado (0,291 → 0,385 ms com 3 inimigos; orçamento 0,2). Planejado antes da F6 (GAME-016); vale A/B para atribuir.
6. **BUG-018, consequência:** decidir se agachado no escuro a até 1,5 m deve confirmar (hoje confirma).
7. **BUG-022:** aceito (GAME-018, F5), com GAME-013.
8. **Escuta do usuário** (seção 12).

## 14. Estado dos arquivos

- **Alterados (documentação do QA):** `Docs/QA/BUG_REPORTS.md` (BUG-017 e BUG-025 fechados; BUG-023 e BUG-024 confirmados; cabeçalho), `Docs/QA/TEST_RESULTS.md` (seção F4-011 v4), `Docs/QA/F4-011_VALIDATION.md` (este).
- **Novos e alterados do QA (testes):** `game/tests/property/qa/test_f4011_v3_travamento.gd` (+ `.uid`; testes renomeados, expectativas da v4 julgadas e aceitas); `game/tests/property/qa/test_f4011_v4_verificacao.gd` (+ `.uid`, 6 testes).
- **Evidências:** `Docs/QA/EVIDENCE/F4-011_v4_*`: `pipeline_run1`; `playtest_run1/2`; `perf_run1`, `perf_stdout`; `padrao_isolado_run1/2` e `padrao_isolado_ps_run1`; `run1_v3_travamento`, `final_v3_travamento`; `run1` a `run6` de verificação, `final_verificacao`; `run6_candidato` (rodada com filtro errado, 0 testes; mantida como histórico); `import`.
- **Temporários fora do repositório:** diagnósticos de leitura (`test_f4011_v3_diagnostico.gd`, `test_f4011_v3_diagnostico2.gd`) ficaram no scratchpad da sessão, não em `game/tests`.
- **Artefatos meus para limpeza:** `F4-011_*_done.flag` e `F4-011_*.flag`, backups de perf (`F4-011_perf_F4-007_original_backup.txt`, `F4-011_v3_perf_F4-007_original_backup.txt`). Podem ficar fora do commit.
- **Não alterados pelo QA:** código de produção; cenas; `.tres`; testes do Director; `Docs/QA/EVIDENCE/F4-007_perf.txt` (restaurado e conferido por hash).
