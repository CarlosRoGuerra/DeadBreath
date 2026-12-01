# Relatórios de Bugs — DEAD BREATH

| Campo | Valor |
|---|---|
| Atualizado | 2026-11-30 (F5-000 v2: BUG-026 FECHADO pelo QA (correção do Director no piso de luz de perto e na altura de 0,3 m; observação O8 sobre o tempo de confirmação de rastejar); BUG-017 e BUG-025 FECHADOS (F4-011 v4); BUG-023 e BUG-024 FECHADOS; BUG-022 ACEITO (GAME-018); BUG-018 a BUG-021 FECHADOS na v2; BUG-010 a BUG-015 inalterados; BUG-014 e BUG-016 fechados em F3-011) |
| Severidades | CRÍTICO (bloqueia o jogo ou corrompe dados) · ALTO (quebra mecânica central ou gera informação falsa para a IA) · MÉDIO · BAIXO |
| Estados | ABERTO · EM CORREÇÃO · CORRIGIDO (aguarda verificação) · FECHADO (verificado por quem não corrigiu) · ACEITO (decisão do Director, com reavaliação marcada) · REABERTO (verificação falhou) |

## Abertos

### BUG-022: o comportamento do Observer na sandbox não se repete entre a primeira carga e as seguintes no mesmo processo (F4-011)
| Campo | Valor |
|---|---|
| Severidade | MÉDIO para a reprodutibilidade dos testes (TEST_PLAN §1: teste instável é bug). Não foi observado defeito de jogo |
| Estado | **ACEITO** em 2026-11-30 por decisão do Director: adiado para a F5, registrado em KNOWN_ISSUES como GAME-018, junto com o GAME-013 (`navigation/3d/use_threads`). Causa não caracterizada |
| Componente | `game/components/enemy/enemy_controller.gd` (`_navigation_ready`: espera do sincronismo do mapa, `MAP_MIN_ITERATION`, `MAP_SETTLE_FRAMES`); navegação da sandbox |
| Reprodução | Mesma posição do jogador (sala) em duas cargas da sandbox sem aquecimento: decisões diferentes (`Docs/QA/EVIDENCE/F4-011_diag_firewall4.txt`: "decisões idênticas = false"). Com um aquecimento descartado antes das medições: idênticas (`test_controle_mesma_posicao_duas_vezes_da_o_mesmo_resultado`) |
| Esperado | A mesma posição e o mesmo estado de RNG dão as mesmas decisões em toda carga da mesma build (RSK-06) |
| Teste que documenta | `game/tests/property/qa/test_f4011_firewall.gd::test_controle_mesma_posicao_duas_vezes_da_o_mesmo_resultado` (com aquecimento) |
| Evidência | `Docs/QA/EVIDENCE/F4-011_diag_firewall2.txt`, `_firewall3.txt`, `_firewall4.txt` |

### BUG-010: a porta oscila ao sair do arco: libera e bloqueia de novo no tick seguinte, emitindo blocked duas vezes
| Campo | Valor |
|---|---|
| Severidade | BAIXO. O corpo não se desloca nem penetra. Afeta o sinal `blocked` (gancho de batida da F3) e a aparência do giro no instante da liberação. Vira MÉDIO se o `blocked` for usado para ruído ou para a IA antes da correção |
| Estado | **FECHADO** em 2026-11-20. Correção do Director: histerese na liberação (bloqueada, a porta só volta a andar quando dois incrementos seguidos estão livres). Verificação independente da correção: o teste de reprodução escrito pelo QA antes da correção (`test_porta_sala_corredor_corpo_entra_no_arco_no_meio_da_abertura`) passa com a correção e reprova sem ela (`blocked` 2×); pipeline completo 2× com código 0 |
| Componente | `game/components/world/door.gd` (`_physics_process`: sem histerese entre liberar e bloquear; a folga de 2 cm libera o avanço de um passo e o passo seguinte volta a encostar no corpo ainda próximo) |
| Reprodução | Cena jogável, `door_sala_corredor`. Corpo começa em (7,3; 0; −0,7), olhando para −X. Segurar E por 25 ticks andando para −X (corpo entra no arco), soltar, esperar o bloqueio. Depois, andar para +X: no tick 228 `is_blocked()` vira `false` (corpo em 6,959, porta em 48,8°), no tick 229 volta a `true` (corpo em 6,970, porta em 48,8°), no tick 230 `false` de novo (49,7°). `blocked(Player)` emitido 2 vezes |
| Critério de correção | Na saída do arco, `is_blocked()` vai a `false` uma única vez e a porta completa; `blocked` emitido uma vez por contato. Sugestão do QA: histerese (liberar só com folga maior que o passo do tick) |
| Teste que reproduz | `game/tests/property/qa/test_f1011_portas_quatro.gd::test_porta_sala_corredor_corpo_entra_no_arco_no_meio_da_abertura` (asserção `blocks.size() == 1`) |
| Evidência | `Docs/QA/EVIDENCE/F1-011_diag_blocked_duplo.txt` (tick a tick); `F1-011_suite_final_3.txt` e `_4.txt` |

### BUG-011: o eixo do painel entra no volume do batente (intrusão de até ~2,5 cm na dobradiça; oculta; sem brecha)
| Campo | Valor |
|---|---|
| Severidade | BAIXO (level design). Consequência da regra 1 aceita pelo Director: geometria estática não bloqueia o giro, e o arco livre é responsabilidade do level design. Não é brecha de passagem, não tem efeito de colisão e não aparece nas capturas |
| Estado | **ACEITO** pelo Director: consequência da regra "geometria estática não bloqueia o giro". A intrusão fica oculta no volume da parede e não abre brecha (verificado pelo QA). Regra de level design: o arco da porta precisa estar livre |
| Medição | Encolhimento da caixa do painel que libera a sobreposição com o batente estático (bisseção, aproximação de profundidade): 0° → 0 mm; 10° → 4,5 mm; 20° → 8,0 mm; 27° → 10,1 mm; 35° → 12,4 mm; 45° → 15,0 mm; 60° → 19,0 mm; 75° → 23,7 mm; 90° → ≥ 25 mm (no limite da busca). **Não é "milímetros": são centímetros, dentro do volume da parede**, na quina do eixo |
| Brecha | Não existe: nenhum corpo atravessa o trecho de parede estática (z = −1,32, sala → corredor) com o painel em 0°, 15°, 27°, 45°, 60° e 90° (teste `test_brecha_no_encontro_do_painel_com_o_batente_nao_existe`). A sobreposição fica dentro de parede sólida, então não abre espaço livre |
| Visual | Verificado com janela (`F1-011_captura_dobradica_90_nivel_olhos.png` e `F1-011_captura_dobradica_90_chao.png`, porta aberta a 90°, vista da sala): sem fresta, sem z-fighting e sem quina visível. A sobreposição é oculta pelo volume da parede |
| Critério de correção (LD) | Eixo da dobradiça alinhado à face do batente, ou recorte do batente no vão. Recomendado revisar os dois vãos de passagem (`door_sala_corredor`, `door_corredor_hall`). Confirmar a medição depois da mudança |
| Evidência | `Docs/QA/EVIDENCE/F1-011_v5_portas_quatro.txt` (medição por ângulo e teste de brecha); capturas acima |

### BUG-008: clique do mouse durante a captura de remapeamento grava a ligação
| Campo | Valor |
|---|---|
| Severidade | BAIXO (UX). A captura aceita qualquer clique do mouse como nova ligação, inclusive sobre "Voltar". A ação antiga é substituída (o jogador pode perder a tecla sem perceber). Esc cancela |
| Estado | **ACEITO** pelo Director: aceitar clique do mouse como nova ligação é o comportamento esperado da captura, e Esc cancela. Reavaliar no polimento de UI (F7): botão de cancelar fora da captura e confirmação ao substituir ligação |
| Componente | `game/presentation/ui/controls_menu.gd` (`_input` consome todo clique durante `is_capturing()`) |
| Reprodução | Menu de controles, "Remapear" em crouch, clique esquerdo: `capture_event` devolve `applied` e crouch passa a usar o botão 1 |
| Teste de observação | `game/tests/integration/qa/test_f1011_remap.gd::test_remap_clique_durante_captura_vira_ligacao_observacao` (passa; documenta o comportamento) |

### BUG-012: em build de produção, a tecla F4 é consumida pelo painel de balanceamento mesmo com o painel desligado (R2-13)
| Campo | Valor |
|---|---|
| Severidade | BAIXO. O painel não abre e os comandos de debug são recusados (verificado), então não há exposição da ferramenta. Efeito: F4 fica reservada em produção sem função, e um futuro handler de F4 perderia o aperto |
| Estado | **FECHADO** em 2026-11-20. Correção do Director: o BalancePanel só trata F4 com o debug ligado. Verificação pelo probe do QA (`f2011_probe_producao.gd`) reexecutado: com `--production`, "F4 consumida pelo jogo=false"; em desenvolvimento, o painel continua abrindo. Testes de balanceamento 10/10 |
| Componente | `game/presentation/debug/balance_panel.gd` (`TOGGLE_KEY = KEY_F4`; `_unhandled_input` chama `set_input_as_handled` mesmo com o painel recusado) |
| Reprodução | `godot --headless --path game -s res://tests/integration/qa/probes/f2011_probe_producao.gd -- --production`: "F4: BalancePanel.visible=false; F4 consumida pelo jogo=true". Sem `--production`, o mesmo probe mostra o painel aberto e a tecla consumida. Probe em processo separado, pois o runner roda em desenvolvimento |
| Evidência | `Docs/QA/EVIDENCE/F2-011_producao_producao.txt`; `F2-011_producao_desenvolvimento.txt` |

### BUG-013: a camada de chiado (2,1 a 2,6 s) dura mais que o ciclo em respiração rápida, e as vozes se sobrepõem (R2-03 / GAME-006)
| Campo | Valor |
|---|---|
| Severidade | BAIXO (mixagem; não há limite de vozes especificado). Vira MÉDIO se a escuta do playtest mostrar acúmulo audível ou pico de volume |
| Estado | ABERTO, aguardando a escuta do usuário (GAME-006). Correção a decidir depois da escuta: encurtar a camada, não iniciar um chiado enquanto outro toca, ou reduzir o ganho da camada |
| Componente | `game/presentation/audio/breathing_audio.gd` (`_play_breath`: a camada de chiado é agendada para o fim da inspiração sem verificar a sobreposição com o chiado anterior) |
| Medição (QA) | Corrida gravada (até 34,7 rpm): máximo de 2 chiados simultâneos (2,8 s); máximo de 4 vozes simultâneas contando tosse e puff; 5,2 s com 3 ou mais vozes. Simulação a 40 rpm (`chain_timing` e durações do manifesto): até 3 vozes (2 chiados e 1 expiração) em 40% do tempo. Cálculo, não escuta |
| Evidência | `Docs/QA/EVIDENCE/F2-011_audio_analise.txt` (seções 1 e 3); `F2-011_cenario_played_log.json`; `F2-011_cenario_telemetria.csv` |

### BUG-015: noclip de desenvolvimento suprime o ruído de passo (atalho de debug; recusado em produção)
| Campo | Valor |
|---|---|
| Severidade | BAIXO. Só em build de desenvolvimento: o comando de noclip é recusado com `--production` (verificado pelo probe). Na crise, com noclip, o jogador se move sem emitir passos, então nenhum ruído é percebido pelos inimigos |
| Estado | **ACEITO** pelo Director: noclip é voo sem contato com o chão, então não há passo; existe só em build de desenvolvimento (recusado com `--production`) |
| Componente | `game/components/player/player_motor.gd` (`_step_noclip` não chama `_update_footsteps`) |
| Reprodução | `test_f2011_crise_opcoes.gd::test_noclip_na_crise_some_com_o_ruido_de_passo_e_a_fisiologia_segue` (passos andando: 37; com noclip: 0; estresse segue 100) |
| Evidência | `Docs/QA/EVIDENCE/F2-011_producao_producao.txt` (noclip recusado); saída do pipeline F2-011 |

## Fechados

### BUG-017: objeto no arco do painel trava a porta; o Observer para e não religa o link; depois de retirado o objeto, continua parado e a porta fica travada (F4-011 v3; FECHADO v4)
| Campo | Valor |
|---|---|
| Severidade | ALTO (confirmado pelo QA na v3; era MÉDIO na v2) |
| Estado | **FECHADO** em 2026-11-30 (QA F4-011 v4, verificado por quem não corrigiu). Correção do Director (v4): `game/components/world/door.gd`, `get_blocker()` (só leitura; o movimento não mudou); `game/components/enemy/enemy_controller.gd`, `_door_jammed` só conta como travada a porta cujo bloqueador NÃO é o próprio inimigo. Travada por ele, o link volta, ele anda e o painel termina de abrir |
| Histórico | v2: oscilação do link (13 trocas em 120 s). v3: parada permanente com a porta travada pelo próprio Observer (REABERTO, ALTO). v4: fechado |
| Verificação v4 (confinamento) | Observer confinado no quintal, no ponto 00 (a 1,30 m da dobradiça), com o objeto no arco. Retirado aos 30 s, 60 s e 120 s: passa ao hall em 8,4 s nos três casos; parada máxima 3,13 s; porta sem travamento no fim (`test_v4_bug017_confinado_retirado_aos_30_s_passa_ao_hall`, `..._60_s_...`, `..._120_s_...`; e `test_v3_bug017_arco_de_hall_quintal_120_s_e_remocao`) |
| Verificação v4 (jogador abre a porta com o Observer no giro) | O bloqueador é o Observer, e o link fica ligado. O Observer passa ao hall em 14,0 s; parada máxima **8,07 s**, perto do limite de 9 s; porta livre no fim (`test_v4_bug017_jogador_abre_a_porta_com_o_observer_no_giro`) |
| Verificação v4 (perseguição) | Com o jogador visível pela porta aberta, o Observer alcança o jogador e captura em CHASE, em 14 s (`test_v4_perseguicao_com_porta_aberta_sobre_o_observer_termina_em_captura`). A parada longa depois disso é o estado de captura, não defeito |
| Ressalvas (não reabrem) | (1) Com o objeto no arco, o Observer fica parado no quintal sem destino alcançável por ~117 s; o link fica desligado (confinamento de D4-09; o Observer não ronda o quintal). Observação O5. (2) Porta travada por objeto ignora a interação do jogador (F3: `door.gd`, `if _moving: return`). Observação O6, BAIXO. (3) Parada de 8,07 s no autotravamento, perto do limite |
| Teste | `game/tests/property/qa/test_f4011_v4_verificacao.gd` (quatro testes de BUG-017) e `game/tests/property/qa/test_f4011_v3_travamento.gd::test_v3_bug017_arco_de_hall_quintal_120_s_e_remocao` |
| Evidência | `Docs/QA/EVIDENCE/F4-011_v4_run6_verificacao.txt`; `F4-011_v4_pipeline_run1.txt`; histórico em `F4-011_v3_run5_travamento.txt` |

### BUG-026: rastejando colado no escuro, entre 0,8 e 1,0 m no plano, era visto com 0,035 e não confirmava (F5-000; FECHADO v2)
| Campo | Valor |
|---|---|
| Severidade | MÉDIO (proposta do QA na F5-000 v1) |
| Estado | **FECHADO** em 2026-11-30 (QA F5-000 v2, verificado por quem não corrigiu). Correção do Director em `game/components/perception/vision_sensor.gd`: na faixa de perto (D5-01), o piso de luz de 0,6 vale mesmo com a distância 3D acima de 1,5 m (`light_factor(exposure, distance, peripheral)`); a faixa exige o centro do alvo até `PERIPHERAL_MAX_RISE_M` = 0,3 m acima do olho, para que alguém logo acima da cabeça não seja visto sem o cone (ex.: guarda-corpo do mezanino) |
| Histórico | F5-000 v1: rastejando a 0,5 m no plano dava 0,208 (confirma); a 0,8 e 1,0 m dava 0,035 (visto, nunca confirmado), porque o centro do rastejando fica cerca de 1,4 m abaixo do olho e a distância 3D passava de 1,5 m |
| Verificação v2 (jogador real `player.tscn`, luz fixa de exposição 0) | Rastejando atrás a 0,3, 0,5, 0,8 e 1,0 m: 0,208 em todos (antes 0,035 a 0,8 e 1,0 m). Zero a 1,2 m e mais, em todas as posturas. Agachado (0,358) e em pé (0,598) inalterados (`test_f5000_d501_jogador_real.gd`) |
| Verificação v2 (passagem real na sandbox, a 0,8–1,0 m da rota, o mesmo ponto nas três posturas, exposição 0,46) | O Observer vê o jogador em 17,0–17,1 s, a 0,99 m. Visibilidade máxima: rastejando 0,2077 (antes 0,035), agachado 0,358, em pé 0,598. CHASE: agachado em 18,7 s, em pé em 18,1 s; rastejando não entra em CHASE nos 40 s (ver O8) |
| Verificação v2 (mezanino, jogador real na borda da plataforma em y = 1,15 m, Observer no chão atrás) | Rastejando e agachado na borda, atrás a 0,8 m: 0,209 e 0,359 (vistos). Em pé na borda, atrás: centro 0,388 m acima do olho, fora da faixa de perto; o cone vale e não é visto (0). De frente, em pé: 0,598 (controle) |
| Observação O8 (não reabre o BUG) | A confirmação acumula visibilidade × tempo, com teto de 0,6 s (DATA §3.3). Com 0,208, rastejar precisa de cerca de 2,9 s dentro da zona de visão; uma passagem a 1 m dura cerca de 1 s, então não confirma. Agachado precisa de cerca de 1,7 s e em pé de cerca de 1 s. O erro corrigido foi o limiar (visibilidade); a diferença restante é de tempo. Decisão do Director: aceitar, ou definir tempo próprio para rastejar |
| Teste | `game/tests/integration/qa/test_f5000_v2_bug026.gd` (3), `test_f5000_d501_jogador_real.gd` (1), `test_f5000_d501_sensor.gd` (9), `game/tests/property/qa/test_f5000_v2_passagem.gd` (3); Director: `test_bug026_rastejando_colado_no_escuro_tem_o_piso_de_luz_de_perto` e `test_d501_logo_acima_da_cabeca_o_cone_vale` |
| Evidência | `Docs/QA/EVIDENCE/F5-000_v2_bug026_mezanino_run2.txt`; `F5-000_v2_passagem_posturas_run1.txt`; `F5-000_v2_standard_f5000_run1.txt`; `F5-000_v2_property_f5000_run1.txt`; `F5-000_v2_pipeline_run1.txt`; histórico em `F5-000_d501_jogador_real_run2.txt` e `F5-000_passagem_run1.txt` |

### BUG-025: impacto ouvido pela passagem entre salas tem estimativa fora da área andável e o Observer vai direto a SEARCH, sem investigar (F4-011 v3; FECHADO v4)
| Campo | Valor |
|---|---|
| Severidade | MÉDIO (proposta do QA na v3) |
| Estado | **FECHADO** em 2026-11-30 (QA F4-011 v4). Correção do Director (D4-12, `game/sim/ai/enemy_brain.gd`, `LEAD_SNAP_RADIUS_M` = 2,5 m): destino inalcançável de INVESTIGATE ou de LOST_CONTACT é trocado pelo ponto alcançável mais perto (candidatos de `search_points_near`), escolhido uma vez por pista bruta. SEARCH no lugar só sem nenhum ponto |
| Histórico | v3: SEARCH direto em 5 de 24 impactos (21%). Diagnóstico: o SEARCH direto ocorria só quando a estimativa do cérebro não era alcançável (4 de 4); INVESTIGATE, quando era alcançável (12 de 12) |
| Verificação v4 (amostragem original) | 0 de 24 foram direto a SEARCH; 24 de 24 com INVESTIGATE (`test_v3_bug025_impactos_atras_de_passagem_levam_a_investigacao`) |
| Verificação v4 (outras passagens) | Sala→cozinha (dois pares) e sala→corredor: 36 tentativas; 0 SEARCH direto; 36 de 36 com INVESTIGATE; trocas de destino por tentativa: 0 (`test_v4_bug025_outras_passagens_investigam_o_ponto_alcancavel`) |
| Residual (não é o defeito) | O destino de INVESTIGATE fica até 4,7 m do ponto do impacto. É o erro da própria estimativa (D-07, proporcional aos dB perdidos), não a escolha do destino. Observação O4 para o Director |
| Teste | `game/tests/property/qa/test_f4011_v3_travamento.gd::test_v3_bug025_impactos_atras_de_passagem_levam_a_investigacao`; `game/tests/property/qa/test_f4011_v4_verificacao.gd::test_v4_bug025_outras_passagens_investigam_o_ponto_alcancavel` |
| Evidência | `Docs/QA/EVIDENCE/F4-011_v4_run6_verificacao.txt`; `F4-011_v3_diag2_run1.txt` (diagnóstico da estimativa, na v3) |

### BUG-023: obstáculo no caminho do Observer, fora de porta, congela a IA sem recuperação (F4-011 v2; FECHADO v3)
| Campo | Valor |
|---|---|
| Severidade | ALTO (histórico) |
| Estado | **FECHADO** em 2026-11-30 (QA F4-011 v3; verificado por quem não corrigiu). Correção do Director (D4-11): `_watch_stuck` detecta o travamento, o Observer faz desvio lateral alternado (`DETOUR_SIDE_M`) e, se não consegue, desiste do destino (`world_query.mark_blocked`, 20 s) |
| Verificação v3 (caminho livre) | Bloco de 0,5 × 0,8 × 0,5 m (camada 2) no caminho do quintal, mantido 10 s: parada máxima **2,83 s**; passa ao hall em 8,15 s. Bloco no corredor, mantido 10 s: parada **1,2 s**; passa 10,5 s depois da remoção |
| Verificação v3 (testes do Director) | `test_enemy_travamento.gd::test_bug023_parede_que_fecha_o_caminho_faz_desistir_do_destino` passa (desiste do ponto 0 e vai ao 1); `test_f4011_correcoes.gd::test_b_` (isolado, chega ao ponto) e `::test_g_` (sandbox, afasta-se ≥ 2 m com parada < 9 s) passam |
| Ressalva | Com objeto no arco de porta (outro caso), a parada chega a 9,17 s. Esse é o BUG-017, não este |
| Teste | `game/tests/property/qa/test_f4011_v3_travamento.gd::test_v3_varredura_bloco_no_quintal_arremessado_mantido_e_removido` e `::test_v3_varredura_bloco_no_corredor_arremessado_mantido_e_removido` |
| Evidência | `Docs/QA/EVIDENCE/F4-011_v3_run5_travamento.txt`; `F4-011_v3_pipeline_run1.txt` |

### BUG-024: o Observer fica preso no degrau `Degrau_01` do hall ao investigar ou buscar (F4-011 v2; FECHADO v3)
| Campo | Valor |
|---|---|
| Severidade | ALTO (histórico) |
| Estado | **FECHADO** em 2026-11-30 (QA F4-011 v3). Correção do Director (D4-11): sobe degrau de até 0,3 m em geometria estática (`_try_step_up`, tentado só depois de contato de parede) |
| Correção nos números | O topo de `Degrau_01` é **0,18 m** (caixa 1,2 × 0,18 × 0,28 m, centro em y 0,09). O texto da v2 dizia "degrau de 0,09 m", que era a altura do centro. A subida foi verificada contra 0,18 m |
| Verificação v3 (patrulha, leste → oeste) | Cruza a quina a partir do canto em 5,6 s; sobe até 0,163 m; volta ao piso; parada máxima 1,2 s |
| Verificação v3 (patrulha, oeste → leste) | Cruza a partir do hall em 1,75 s; sobe até 0,158 m; volta ao piso; parada máxima 0,47 s |
| Verificação v3 (impacto antes de sair do canto, condição do playtest) | Parada máxima **2,73 s**. Não há INVESTIGATE nessa tentativa (caso do BUG-025); o Observer sobe a escada até 1,08 m (topo de `Degrau_06`) e volta ao piso |
| Playtest v3 | 2 execuções idênticas (`F4-011_v3_playtest_run1.txt`, `_run2.txt`): cinco fases passam; sem parada no degrau |
| Testes | `test_v3_bug024_patrulha_de_leste_cruza_a_quina_do_degrau_e_desce`, `test_v3_bug024_patrulha_de_oeste_cruza_a_quina_do_degrau_e_desce`, `test_v3_bug024_impacto_antes_de_sair_do_canto_nao_prende_o_observer` (`test_f4011_v3_travamento.gd`); `test_f4011_correcoes.gd::test_i_` (parada < 9 s); `test_enemy_travamento.gd::test_bug024_*` (3) |
| Evidência | `Docs/QA/EVIDENCE/F4-011_v3_run5_travamento.txt`; `F4-011_v3_playtest_run1.txt`; `F4-011_v3_playtest_run2.txt` |

### BUG-018: rastejar torna o jogador impossível de confirmar pela visão (nunca vai a CHASE) (F4-011)
| Campo | Valor |
|---|---|
| Severidade | MÉDIO (balanceamento e coerência de design; afeta EXP-06 "perseguições justas"). Vira ALTO se o playtest confirmar que rastejar encerra a ameaça no jogo |
| Estado | **FECHADO** em 2026-11-30 pelo QA (verificação independente das correções do Director, D4-10). Rastejando, iluminado: a 2,4 m, CHASE em 1,73 s; a 2,7 m, CHASE só depois que o Observer chega a 0,48 m; no escuro, a 2,0 m, só depois de chegar a 0,47 m. Observação (consequência da regra, decisão do Director; não é defeito): agachado no escuro, de frente, a 1,0 m, também confirma (CHASE em 1,67 s), porque 0,6 · 0,6 = 0,36 ≥ 0,2. Evidência: `Docs/QA/EVIDENCE/F4-011_v2_correcoes_3.txt` |
| Componente | `game/components/perception/perceivable_target.gd` (`STANCE_FACTOR_CRAWL = 0.35`); `game/components/perception/vision_sensor.gd` (`visibility_of`); `content/data/ai/observer.tres` (`min_visibility_for_confirm = 0.4`) |
| Reprodução | Jogador rastejando, iluminado, a 1,5 m do Observer parado. Visibilidade medida: 0,347 (máximo possível: 0,35 · 1 · 1 = 0,35 < 0,4). Observado em 10 s: PATROL 25, SUSPICIOUS 27, INVESTIGATE 548 quadros, nenhum CHASE. O Observer vai até o jogador e fica ao lado sem perseguir |
| Esperado | A constante de rastejar (DATA §3.2) deve permitir a confirmação de um jogador rastejando iluminado e muito perto, ou o contrato deve dizer que rastejar é invisível à perseguição. Hoje as duas coisas estão em conflito sem regra escrita |
| Controle | Agachado (0,6), iluminado, a 3 m: CHASE em 1,03 s (`test_v5_agachado_iluminado_a_3_m_vai_a_chase`) |
| Teste que documenta | `game/tests/property/qa/test_f4011_visao.gd::test_v4_rastejando_perto_e_iluminado_nao_vai_a_chase` |
| Evidência | `Docs/QA/EVIDENCE/F4-011_propriedades_final_1.txt` (nota de `test_v4`) |

### BUG-019: o olho do Observer se inclina 30° para o chão em patrulha e estreita o cone efetivo (F4-011)
| Campo | Valor |
|---|---|
| Severidade | BAIXO. O cone horizontal ao nível dos olhos cai de 55° para cerca de 48,5° (≈ 12% de redução), só em patrulha, e não afeta o firewall |
| Estado | **FECHADO** em 2026-11-30 pelo QA. `PITCH_MAX_DEG` = 10°: a 52° ao nível dos olhos, o alvo é visto (visibilidade 0,859). Resíduo teórico de 0,6% no cone (54,4° em vez de 55°). Evidência: `Docs/QA/EVIDENCE/F4-011_v2_propriedades_2.txt` |
| Componente | `game/components/enemy/enemy_controller.gd` (`_look`: o alvo de olhar em patrulha é o ponto de rota no chão; `PITCH_MAX_DEG = 30`); `game/components/perception/vision_sensor.gd` (o cone é medido a partir de −Z local do olho, `_in_view`) |
| Reprodução | Observer parado na patrulha: `eye.rotation.x = −30°`, forward (0; −0,5; −0,866). Alvo ao nível dos olhos a 6 m: a 47° visibilidade 0,859; a 52° visibilidade 0, embora 52° esteja dentro do cone nominal de 55° |
| Esperado | COMPONENT §7.2 e DATA §3.2 definem o cone de `fov_deg` a partir da frente do olho. Ou o cone deve ser de 55° ao nível dos olhos, ou a inclinação do olho deve ser documentada como parte da percepção |
| Teste que documenta | `game/tests/property/qa/test_f4011_visao.gd::test_v3b_olho_em_patrulha_olha_para_o_chao_e_estreita_o_cone_documenta_bug` (e `test_v3_cone_de_55_graus_com_o_olho_nivelado`, que mede a fórmula com o olho nivelado) |
| Evidência | `Docs/QA/EVIDENCE/F4-011_propriedades_final_1.txt` (nota de `test_v3b`) |

### BUG-020: o Observer desconfia da própria porta: abre a porta e fica em SUSPICIOUS por 4 s (F4-011)
| Campo | Valor |
|---|---|
| Severidade | MÉDIO. Sem captura, mas gera informação falsa para a IA (o próprio ato é lido como ameaça): fala "Hm?" ao abrir a porta e fica parado olhando para ela por mais de 4 s. Vira ALTO se a reação levar a INVESTIGATE até a porta que ele abriu |
| Estado | **FECHADO** em 2026-11-30 pelo QA. O ruído de porta aberta pelo Observer sai com a fonte `enemy_observer`; o sensor dele ouviu 0 sons nos 6 quadros seguintes; o monitor do jogador recebe a porta como som de inimigo (1 entrada); a porta aberta pelo jogador mantém a fonte da porta (`door_sala_cozinha`). Evidência: `Docs/QA/EVIDENCE/F4-011_v2_correcoes_3.txt` |
| Componente | `game/components/enemy/enemy_controller.gd` (o filtro de própria fonte, `owner_id`, só cobre os sons `enemy_<id>`); `game/components/world/door.gd` (o ruído de abertura sai com a fonte da porta, 50 dB); `game/components/acoustics/acoustic_world.gd` (entrega ao sensor de qualquer fonte que não seja o `owner_id`) |
| Reprodução | sandbox_ia; Observer abre `door_hall_quintal` no quadro 101 (ruído de 50 dB da própria porta). Primeira mudança de estado: SUSPICIOUS em +0,03 s, com `voice_suspicious`. Nos 4 s seguintes: SUSPICIOUS em 242 quadros (4,0 s), PATROL em 1 |
| Esperado | O Observer não reage ao som da porta que ele mesmo abriu (ou reage a ela sem alarmar-se) |
| Teste que documenta | `game/tests/property/qa/test_f4011_portas.gd::test_d6_o_observer_se_desconfia_da_propria_porta_documenta_bug` |
| Evidência | `Docs/QA/EVIDENCE/F4-011_propriedades_final_1.txt` (nota de `test_d6`) |

### BUG-021: a tela de captura continua contando com o jogo pausado: o reinício acontece durante a pausa (F4-011)
| Campo | Valor |
|---|---|
| Severidade | MÉDIO. Possível recarga da cena com o menu de pausa aberto (não verificado com o reinício real). Requer a tecla pause nos 2,5 s da contagem |
| Estado | **FECHADO** em 2026-11-30 pelo QA. Com a tela pausável: fade 1,00 antes e durante 3 s de pausa; 0 reinícios na pausa; após despausar, o reinício vem em 90 quadros, uma vez. Evidência: `Docs/QA/EVIDENCE/F4-011_v2_correcoes_3.txt` |
| Componente | `game/presentation/ui/capture_screen.gd` (`_ready`: `PROCESS_MODE_ALWAYS`; `_process` chama `advance`, que conta o reinício). `game/presentation/ui/pause_menu.gd` (`_unhandled_input` abre o menu com a tecla `pause` mesmo com a entrada do jogador travada) |
| Reprodução | Captura em CHASE; em seguida `PauseMenu.open_menu()` (árvore pausada). Em 3 s de pausa, o reinício acontece no quadro 150 da pausa (2,5 s). O reinício foi medido pela substituição `restart_callable` (contador), com o jogo pausado |
| Esperado | A contagem para enquanto o jogo está pausado. O reinício acontece só depois de despausar, ou a pausa fica bloqueada durante a captura |
| Teste que documenta | `game/tests/property/qa/test_f4011_captura.gd::test_c3_pausa_durante_a_contagem_da_captura_documenta_bug` |
| Evidência | `Docs/QA/EVIDENCE/F4-011_propriedades_final_1.txt` (nota de `test_c3`) |


### BUG-016: objeto na mão atravessa a parede quando o jogador encosta nela (o objeto segurado não colide com o mundo)
| Campo | Valor |
|---|---|
| Severidade | BAIXO. Visual e de física: o objeto segue a câmera e aparece do outro lado da parede. Sem ganho de jogo direto: soltar e arremessar são recusados dentro de parede (R3-05, verificado). Vira MÉDIO se o objeto na mão permitir ver, ouvir ou alcançar o outro lado |
| Estado | **FECHADO** em 2026-11-21 pelo QA (3ª verificação, commit `b40c218`; verificado por quem não corrigiu). Evidência: 16/16 testes de BUG-016 verdes (`test_f3011_bug016_verificacao.gd` 7, `test_f3011_bug016_pesado.gd` 4, `test_f3011_bug016_b40.gd` 5); pipeline 1× aprovado: padrão 469/469, propriedade 176/176, meta 26/26 (`EVIDENCE/F3-011_bug016_v3_pipeline.txt`). Cenários: leve no original, agachado, olhando para o chão, quina, batente, soltura e arremesso dentro de bloco; pesado de frente, de costas, na quina, diagonal, muro fino de 0,05 m e de 0,10 m, batente estreito, giro de 360° encostado, virar encostado e afastar-se, soltar e arremessar perto da parede. Em todos: 0 ticks com sobreposição, 0 ticks com o centro do objeto além da face próxima, e a mão volta ao alvo quando o caminho fica livre (distância 0,000 m). Limites: geometrias testadas acima; a mutação que o Director descreveu (retirar o avanço) não foi reproduzida pelo QA |
| Componente | `game/components/world/throwable.gd` (`set_hold_transform`: posição direta com `freeze` cinemático, sem checagem de colisão com o mundo); `game/components/player/player_hold.gd` (`step`, acompanha a câmera a 0,7 m) |
| Reprodução | Pegar um objeto leve (`try_pick`) no corredor, virado para +Z (parede sul, z = 0, face externa em z = 0,1). Andar 3,0 m para a parede. Resultado medido: jogador parado em z = -0,352 (sem penetração do corpo); objeto em z = +0,348, do outro lado da parede. Esperado: o objeto para antes da parede (ou a mão recua) |
| Reprodução do pesado (REABERTO) | Corredor, jogador em (9,0; -0,6) virado para +Z; pegar `throwable_heavy` (`try_pick`); andar 150 ticks para a parede sul. Resultado: 139 ticks com o objeto sobre o mundo; profundidade máxima de 0,748 m além da face próxima (z do objeto chegou a 0,348; face externa em 0,10). Esperado: o objeto para do lado do jogador, como o leve (z ≤ -0,10 para o pesado: centro em z ≈ -0,40). Teste: `test_bug016_objeto_pesado_atravessa_a_parede_reaberto` (documenta o defeito; passa enquanto o defeito existir, e deve ser reescrito para assertar que o objeto para quando a correção cobrir o pesado) |
| Teste que reproduz | `game/tests/property/qa/test_f3011_bug016_verificacao.gd` (7 testes: leve no original, pesado (reaberto), agachado, olhando para o chão, quina, batente, soltar e arremessar dentro de bloco). Antes, `test_f3011_portas_arremessaveis.gd::test_objeto_na_mao_ao_encostar_na_parede` registrava o defeito por nota |
| Testes da 2ª verificação | `game/tests/property/qa/test_f3011_bug016_pesado.gd` (4 testes: de costas na parede norte; quina; virar encostado e afastar-se (`test_pesado_nao_gruda_quando_o_alvo_fica_livre`, mede o ponto preso e afirma o retorno ao se afastar); soltar e arremessar perto da parede). Evidência: `Docs/QA/EVIDENCE/F3-011_bug016_v2_pipeline.txt` |
| Evidência | `Docs/QA/EVIDENCE/F3-011_suite_1.txt` (nota do teste) |

### BUG-014: gasp de susto sem chamador de produção: `add_startle` não é chamado no jogo (R2-01)
| Campo | Valor |
|---|---|
| Severidade (original) | MÉDIO (classificação do revisor, R2-01 da F2-010). O caminho do gasp existe e está testado no componente (`startle_gasp` -> `emit_gasp`, 42 dB), mas nenhum fluxo de produção gera susto. A ponte de susto do AcousticWorld é da F3. Não reprova a F2 porque o caminho de produção é da F3 |
| Estado | **FECHADO** em 2026-11-21 pelo QA (F3-011, verificação independente). Verificação: (1) cenário gravado na sandbox_playable.tscn: um evento de outra fonte (`enemy_teste`, impacto a 75 dB, 2 m do ouvido, 68,4 dB percebidos) sobe o estresse em 10 a 25 pela ponte de produção (teste `test_outra_fonte_a_75_db_assusta_pelo_caminho_de_producao`, ver F3-011_cenario_log.txt, evento de controle "susto_outra_fonte"); (2) os sons do próprio jogador (passos, corrida, queda, arremesso) não sobem o estresse (testes `test_passos_do_proprio_jogador_nao_assustam` e `test_arremesso_do_proprio_jogador_nao_assusta`); (3) gasp a partir do susto: `tests/integration/player/test_susto_por_som.gd` (F3-004), na pipeline. Nota: o gasp depende de estresse prévio mínimo (`gasp_min_stress`); o QA não exercitou o gasp no cenário, só o pico |
| Componente | `game/components/player/physiology_component.gd` (`add_startle`); ponte em `game/components/player/player_root.gd` (`_on_heard_noise`) |
| Evidência | `Docs/QA/EVIDENCE/F3-011_cenario_log.txt`; `Docs/QA/EVIDENCE/F3-011_suite_1.txt` e `_2.txt` |


### BUG-006: painel da porta empurra o corpo ao abrir devagar
| Campo | Valor |
|---|---|
| Severidade (original) | MÉDIO, reaberto na segunda rodada (o segurar ainda empurrava o corpo 7,6 cm) |
| Estado | **FECHADO** em 2026-11-20 pelo QA (terceira rodada, F1-011). Correção do Gameplay Engineer: o painel só para por corpos móveis (camadas 2, 3 e 4) e avança só com folga de 2 cm do corpo; bloqueio contínuo emite `blocked` uma vez; liberação observada por `is_blocked() == false` (regras do Director) |
| Verificação do QA (experimentos próprios, as quatro portas da sandbox jogável) | Corpo no arco, toque e segurar, corredor-hall e sala-corredor: **deslocamento do corpo 0,0000 m, penetração 0, `blocked` uma vez, para no arco (12,9° a 17,1° no toque; 15,9° no segurar)**. Corpo que entra no arco no meio da abertura lenta: para em 47,8°, deslocamento 0,0000 m, depois de sair completa 90°. Os testes de (a) e (b1) de `test_exploit_porta_com_corpo_no_arco_*` passam; (b2) passa (90°) |
| Evidência | `Docs/QA/EVIDENCE/F1-011_v4_portas.txt` (4 de 4); `F1-011_v5_portas_quatro.txt`; `F1-011_suite_final_3.txt` e `_4.txt` |

### BUG-009: porta de passagem não abre por inteiro sem corpo no arco
| Campo | Valor |
|---|---|
| Severidade (original) | ALTO: regressão introduzida pela checagem de bloqueio (correção do BUG-006): a porta de passagem parava em 27° sem nenhum corpo no arco |
| Estado | **FECHADO** em 2026-11-20 pelo QA (terceira rodada). Causa: o batente estático era tratado como obstáculo do giro. Correção (regra 1 do Director): a porta só para por corpos móveis |
| Verificação do QA | Sem corpo no arco, as portas de passagem abrem por inteiro: **sala-corredor toque 90°, segurar 90°; corredor-hall toque 90°, segurar 90°**; sem `blocked` e sem bloqueio no fim. Teste de integração do Gameplay (`integration/interaction/test_portas_sandbox.gd`, 17 asserções) passa. Porta de cozinha aberta: não bloqueia (estado OPEN, zero `blocked`). Porta trancada: `locked_feedback` uma vez, nada se move. Consequência da regra 1 (geometria estática no arco não bloqueia o giro): experimento com caixa estática no arco mostra a porta completar 90° atravessando a caixa. Aceito pelo Director como responsabilidade do level design (ver BUG-011) |
| Evidência | `Docs/QA/EVIDENCE/F1-011_v4_portas.txt`; `F1-011_v5_portas_quatro.txt`; `F1-011_suite_final_3.txt` e `_4.txt` |

### BUG-004: canto de pilar prende o colisor enquanto a tecla de saída diagonal está apertada
| Campo | Valor |
|---|---|
| Severidade (original) | MÉDIO: parado 5 s com a tecla pressionada; sai ao soltar a tecla ou apertar outra direção |
| Estado | **FECHADO** em 2026-11-20 pelo QA (verificação F1-011, segunda rodada). **Contorno verificado; a causa raiz não foi identificada** (contato dentro da margem de segurança do piso, segundo o Gameplay Engineer). Dívida técnica: identificar a causa antes da F2, porque o contorno pode esconder outro problema de física |
| Componente | `game/components/player/player_motor.gd`: levanta 1 cm e refaz o movimento horizontal quando o tick trava no chão com comando de andar; zera a velocidade até o deslocamento realizado; faixa morta de 2 mm na compensação visual |
| Verificação do QA | (1) Reprodução: após 240 ticks no canto NE do hall (rastejando) e reversão diagonal, o corpo anda **2,491 m em 300 ticks** (antes: parado). (2) Teste de cantos com limite relativo (80% de velocidade × tempo): sala SO, sala NO, hall SE, cozinha NE e cozinha SE afastam 2,293 m (mínimo 1,920); hall NE sob o mezanino, rastejando, afasta 0,724 m (mínimo 0,600). (3) Efeitos colaterais, 11 empurrões contra a parede norte (em pé andando, em pé correndo, agachado e rastejando, em 0°, 30° e 60°): **sem penetração, sem ar, sem landed; altura do corpo varia no máximo 1 mm depois de assentar; erro da câmera 0,0000 m; footsteps sempre dentro do limite coerente com o deslocamento realizado**. Empurrões oblíquos deslizam ao longo da parede (até 1,5 m em correr a 30°), o que é movimento legítimo. (4) Escada com parede lateral: seis degraus, a altura final é sempre uma altura de degrau, sem penetração, sem ar, sem landed. (5) Porta parcial com o corpo parado encostado: sem penetração e sem deslocamento |
| Evidência | `Docs/QA/EVIDENCE/F1-011_suite_final_1.txt` e `_2.txt` (notas "efeitos do contorno" e "reversão"); `F1-011_v3_verificacao.txt`; `F1-011_diag_reversao.txt`, `F1-011_diag_diagonal_240.txt` (reprodução original) |

### BUG-005: segurar E durante o menu de pausa deixa a interação "segurada" depois de continuar
| Campo | Valor |
|---|---|
| Severidade (original) | MÉDIO na F1 (ALTO antes da F3: o ruído da porta lenta sairia sem a tecla) |
| Estado | **FECHADO** em 2026-11-20 pelo QA (verificação F1-011, segunda rodada) |
| Componente | `game/components/interaction/interaction_component.gd`: `PROCESS_MODE_ALWAYS`, pausa cancela o segurar com `interaction_failed`, aperto durante a pausa é ignorado |
| Verificação do QA | Segurar E, abrir o menu, soltar E com o menu aberto, continuar, esperar 90 ticks: `interaction_failed` emitido 1 vez, porta continua CLOSED, nenhuma abertura, nada segurando. Aperto de E durante a pausa é ignorado (porta continua fechada). Depois da pausa, um toque abre a porta rápido (`opened(slow = false)`). Controle sem pausa: abertura rápida. 6 de 6 testes de interação passam |
| Evidência | `Docs/QA/EVIDENCE/F1-011_v2_interacao.txt` (6 de 6); `F1-011_suite_final_1.txt` e `_2.txt` (runner: 145 de 145) |

### BUG-007: comentários da planta da sandbox divergem do cálculo (documentação)
| Campo | Valor |
|---|---|
| Severidade (original) | BAIXO: não afeta o jogo. Confunde quem mudar a planta |
| Estado | **FECHADO** em 2026-11-20 pelo QA. Correção do Director conferida |
| Verificação do QA | `tools/level/gen_sandbox.py` regenerado pelo QA num arquivo do scratchpad (sem gravar no repositório): o conteúdo é **idêntico** ao de `game/content/levels/sandbox.tscn` (ignorando fim de linha). Os comentários de `MEZZ_TOP` (1,08 m) e `MEZZ_Z1` (−2,68) batem com os cálculos |

### BUG-001: o step-up deixa o jogador sem chão por 1–2 ticks em escadas reais
| Campo | Valor |
|---|---|
| Severidade (original) | ALTO: cada tick sem chão pode gerar `landed` e quebrar a cadência de passos. Na F3, isso vira ruído falso para a IA (pilar "inimigos justos") |
| Estado | **FECHADO** em 2026-11-20 pelo QA (F1-011). Reconfirmado na segunda rodada, com o motor alterado (contorno do BUG-004 e faixa morta de câmera): 15 de 15 testes de escada passam |
| Verificação do QA | Subida, 20 fases de 1 cm: andando devagar (0,9 m/s), agachado, correndo (4,8 m/s), rastejando (10 fases de 2 cm). Subida e descida: **0 ticks sem chão, 0 landed espúrio, 0 penetração** em todas. Diagonal de 14°; entrada deslocada em x dentro da abertura; troca de postura no meio; paradas de 60 ticks em três degraus (queda 0 mm). Entrada pela borda da escada: a guarda do mezanino bloqueia (sem queda) e o corpo sobe depois de recentrar |
| Evidência | `Docs/QA/EVIDENCE/F1-011_exp_bug001_002_run2.txt`; `F1-011_suite_final_1.txt` e `_2.txt` |

### BUG-002: queda de degrau ao descer escada de piso 0,28 m
| Campo | Valor |
|---|---|
| Severidade (original) | ALTO: 16 ticks (~0,27 s) sem chão, queda de ~0,33 m com vy até −2,45 m/s; gera `landed` falso |
| Estado | **FECHADO** em 2026-11-20 pelo QA (F1-011). Reconfirmado na segunda rodada |
| Verificação do QA | Descida a partir do mezanino: 20 fases de 1 cm andando devagar; 20 agachado; 10 rastejando (2 cm). **0 ticks sem chão, 0 landed, 0 penetração.** Parada de 60 ticks em três degraus da descida (queda 0 mm após assentar). Saída lateral do degrau de 0,18 m (sem queda nem landed) |
| Evidência | `Docs/QA/EVIDENCE/F1-011_exp_bug001_002_run2.txt`; `F1-011_suite_final_1.txt` e `_2.txt` |

### BUG-003: câmera afunda em rampa
| Campo | Valor |
|---|---|
| Severidade (original) | MÉDIO: em rampa de 30° correndo, a câmera ficava até 18,7 cm abaixo da altura dos olhos |
| Estado | **FECHADO** em 2026-11-20 pelo QA (F1-011). Reconfirmado na segunda rodada (8 de 8) |
| Verificação do QA (critério: erro ≤ 1 cm em regime, contra a altura de olhos da postura atual) | Andando devagar a 10°, 20°, 30° (subida e descida): erro máximo 5,9 mm. Agachado a 30°: 7,1 mm (subida). Rastejando a 20°: 1,8 mm. Diagonal a 20°: 0,2 mm. Parada a 30° depois de assentar: 0 mm e deslize 0 mm. Inversão no meio da rampa: 1,3 mm. Troca de postura no meio: 0 mm. Saída para plano no topo: 0 mm. **Pior caso: 7,1 mm (agachado, subindo a 30°), margem de 2,9 mm.** Nota: o desvio de 5 a 7 mm com postura baixa é ruído da compensação, abaixo do limite; acompanhar na câmera de efeitos (F2) |
| Evidência | `Docs/QA/EVIDENCE/F1-011_exp_bug003_run2.txt`; `F1-011_suite_final_1.txt` e `_2.txt` |
