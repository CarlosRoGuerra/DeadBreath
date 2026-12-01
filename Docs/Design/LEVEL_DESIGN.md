# LEVEL DESIGN — DEAD BREATH

| Campo | Valor |
|---|---|
| Versão | 0.1 (F5-001, 2026-11-30) — **greybox aguardando sub-gate do usuário** |
| Responsável | Level Designer |
| Estado | Planta, malha e testes do térreo do capítulo 1 prontos. Nada aqui tem arte final (greybox só, MASTER §6.7 e ART_DIRECTION §8). A aprovação do greybox libera a F5-006. |
| Fontes | MASTER_PROMPT §3, §6.7, §9.7, §10; TASK_BOARD §4e (D5-03, F5-001); GAME_DESIGN_DOCUMENT §2, §5, §6, §8; NARRATIVE §6 (capítulo 1); ART_DIRECTION §3, §6, §7; AUDIO_DESIGN §2 (salas acústicas); COMPONENT_CONTRACTS §3, §6, §8, §9; ENEMY_AI; KNOWN_ISSUES GAME-003, GAME-011, GAME-013, GAME-018, GAME-019 |
| Arquivos | `game/content/levels/ch1_terreo.tscn` (gerado), `game/content/levels/ch1_terreo_navmesh.tres` (assada), `tools/level/gen_ch1_terreo.py`, `tools/level/bake_ch1_navmesh.gd`, `tools/level/capture_ch1.gd` |

## 1. Escopo do nível

Térreo parcial da casa dos Teixeira, capítulo 1 (THE INTRUSION, NARRATIVE §6). O jogador começa no quarto de hóspedes (destrancado), pega uma das duas chaves (cozinha ou lavanderia), abre a porta da frente trancada e sai pela entrada. Há um inimigo (THE OBSERVER), três esconderijos, duas rotas e recursos. O nível não põe o Observer na cena: o Director monta a cena jogável com ele, como fez com a `sandbox_ia.tscn`.

Não entram neste nível: andar superior, porão, sótão e garagem (capítulos 2 a 5 e F6); arte final; lógica de objetivos (F5-004) e de esconderijos (F5-002). Aqui só há marcadores.

## 2. Planta

Planta de 14,0 m (leste) × 12,0 m (norte-sul), com 168 m² de área interna. A entrada fica na parede sul. Eixo: x cresce para o leste, z cresce para o sul e vai de −12 (norte) a 0 (sul). Pé-direito de 3,0 m (teto em 3,05 m). Paredes de 0,2 m.

```
 z = -12 +---------+------+----------------------+
         | QUARTO  |  C  |      COZINHA         |
         | 6 x 5   |  O  |      6 x 5           |
         | (início)|  R  |                      |
 z = -7  +---------+  R  +-----+-------+--------+
         |  SALA   |  E  |BANH.|DESPENS|
         |  6 x 4  |  D  | 3x4 | 3 x 4 |
 z = -3  +---------+  O  +-----+-------+
         |  LAV.   |  R  |        HALL          |
         |  6 x 3  |     |       8 x 3          |
 z = 0   +---------+-----+----------+-----------+
                                    | ENTRADA (saída) x 8,5
                                    |  QUINTAL (exterior, fora da malha)
```

| Cômodo | Dimensões (m) | Área (m²) | Piso | Eixo x, z | Função |
|---|---|---|---|---|---|
| Quarto de hóspedes | 6 × 5 | 30 | carpete | x 0–6, z −12 a −7 | Início. Trancado. Chave no criado-mudo. Dois esconderijos. |
| Sala | 6 × 4 | 24 | madeira | x 0–6, z −7 a −3 | Secretária (CLUE-C1-03), conversa (CLUE-C1-01), plataforma de queda, esconderijo atrás da estante, distração. |
| Lavanderia | 6 × 3 | 18 | concreto | x 0–6, z −3 a 0 | Rota longa, escura. Bombinha. |
| Corredor | 2 × 9 | 18 | madeira | x 6–8, z −12 a −3 | Espinha central. Rota curta. Conversa (CLUE-C1-04). |
| Cozinha | 6 × 5 | 30 | azulejo | x 8–14, z −12 a −7 | Beco. Geladeira (CLUE-C1-02), bombinha. |
| Banheiro | 3 × 4 | 12 | azulejo | x 8–11, z −7 a −3 | Beco a partir do hall. Água. |
| Despensa | 3 × 4 | 12 | concreto | x 11–14, z −7 a −3 | Beco a partir da cozinha. Surgimento do Observer. |
| Hall (entrada) | 8 × 3 | 24 | azulejo | x 6–14, z −3 a 0 | Ponto de encontro das rotas. Distração. Porta da frente. |
| Quintal | 8 × 3 | — | concreto | x 6–14, z 0 a 3 | Exterior. Zona de saída. Sem teto, fora da malha. |

Dimensões de referência de ART_DIRECTION §5.3 (1 unidade = 1 m; porta 2,0 × 0,9 m; teto 2,6 a 3,0 m; corredor de ~1,2 m): o corredor tem 2,0 m, mais largo que a referência, para o agente (0,35 m de raio) e a câmera passarem sem parar nas quinas. Revisar se o playtest achar o corredor largo demais.

## 3. Rotas do início à saída

As duas rotas compartilham só o quarto e o corredor. Depois se separam: a rota A segue direto para o hall; a rota B passa pela sala e pela lavanderia. Não há terceira rota: a cozinha e o banheiro são becos, e a despensa só se acessa pela cozinha.

| | Rota A: curta e exposta | Rota B: longa e escura |
|---|---|---|
| Caminho | quarto → porta do quarto → corredor → porta corredor-hall → hall → entrada (trancada até ch1_find_key) | quarto → corredor → porta corredor-sala → sala → porta sala-lavanderia → lavanderia → porta lavanderia-hall → hall → entrada |
| Comprimento na malha | **11,9 m** (medido) | **18,1 m** (medido; razão 1,52 contra a rota A) |
| Tempo a andar (1,6 m/s, só o trajeto) | ~7,5 s | ~11,3 s |
| Portas no trajeto (além da porta do quarto e da entrada) | 1 (corredor-hall) | 3 (corredor-sala, sala-lavanderia, lavanderia-hall) |
| Luz | corredor com lâmpada no centro; hall com lâmpada | sala com lâmpada fraca; lavanderia quase no escuro |
| Acústica | corredor e hall com reverb largo (eco de passos) | sala com reverb pequeno e piso de ruído alto (28 dB); lavanderia com reverb pequeno |
| Esconderijos | nenhum | atrás da estante na sala |
| Recursos | distração no hall | secretária e conversa na sala; distração na sala; bombinha na lavanderia |
| Patrulha do Observer | o corredor e o hall fazem parte da ronda | a sala e a lavanderia fazem parte da ronda |

**Raciocínio de risco.**

- **Rota A é rápida e pode ser vista.** Não tem onde se esconder entre o quarto e o hall. O corredor tem 2 m de largura e 9 m de comprimento, com uma lâmpada no meio: quem está na sala ou na cozinha tem linha de visão para o trecho. A ronda do Observer passa pelo corredor duas vezes, então a rota A é a mais provável de ser cortada. O risco é a exposição, e o prêmio é o tempo: quem chega ao hall sem ser visto ganha uns 4 s sobre a rota B e não gasta uma porta a mais.
- **Rota B é lenta e tem mais chance de esconderijo, mas é escura.** A lavanderia tem só uma luz fraca (ver §5), então o jogador enxerga pouco e ouve mais. Ela passa por três portas, e cada porta é um evento de ruído (abrir e fechar). O prêmio são os recursos: a bombinha, a distração, o esconderijo atrás da estante e a secretária com a gravação. A sala tem o degrau e a plataforma de queda, que deixa o jogador escolher pular.
- **Os dois caminhos se cruzam no hall**, então a rota A e a rota B convergem no último trecho, com a saída. Quem chega ao hall sem ser visto vai pela porta da frente sem disputa.
- **Os dois são legítimos.** A rota A ensina a leitura de risco (a luz mostra onde o corredor é exposto); a rota B ensina a dosar a respiração no escuro. Um jogador que escolhe A perde os recursos e a pista da sala. Um jogador que escolhe B perde tempo e aumenta o ruído. Nenhuma das duas é obrigatória para sair.

Os dois trajetos dependem só de portas abertas (a do quarto começa destrancada; a da frente é a saída, §4), e foram verificados com a malha: com a porta corredor-hall bloqueada, a rota B liga o início à saída; com a porta sala-lavanderia bloqueada, só a rota A liga; com as duas bloqueadas, não há caminho (ver §12).

**Limite de longa.** A rota B é 6,2 m mais longa que a A (+52%). É longa para uma casa de 168 m², mas é um desvio de cerca de 4 s a andar. Ver §13, ponto 2.

## 4. Início, chaves, porta da frente e objetivos

Cadeia D5-06 (decisão do Director). Os IDs e os eventos são os de `content/data/objectives/ch1/` (F5-004); o nível só marca.

- **Início:** `PlayerSpawn` no quarto de hóspedes, em (4,2; 0; −8,6). O quarto não é trancado: `door_qh_corredor` (x = 6, z = −9,5) começa fechada e destrancada. A chave do criado-mudo foi retirada.
- **Porta da frente trancada:** `door_entrada` (x = 8,5, z = 0) começa `locked`. É a única porta trancada do nível. Ela abre quando `ch1_find_key` conclui.
- **Duas fontes da chave (OR):**
  - Cozinha (`pickup_chave_cozinha`, sobre a bancada, em (9,5; 0,92; −11,5)): evento `ch1_key_found_kitchen`. É um beco com luz, mas a ronda do Observer passa pela cozinha (ponto 5). Risco médio.
  - Lavanderia (`pickup_chave_lavanderia`, no chão, em (1,6; 0,05; −2,6)): evento `ch1_key_found_service`. Fica na rota longa e escura, sem luz principal. Risco alto, sem outro acesso.
- **Objetivos (marcados; a lógica é da F5-004):**
  1. `ch1_find_key` (principal, sem pré-requisito): concluído por `ch1_key_found_kitchen` OU `ch1_key_found_service`. Gatilho `event_or` no hall, em (8,5; 0; −1,0), com `unlocks = door_entrada`, que abre a porta da frente.
  2. `ch1_exit_house` (principal, pré-requisito `ch1_find_key`): concluído por `ch1_exit_reached_short_route` OU `ch1_exit_reached_long_route`. A rota é dada pelas passagens `route_pass`, que só uma das duas atravessa: a curta, no corredor em (7,0; 0; −3,8), antes da porta corredor-hall; a longa, na lavanderia em (3,0; 0; −1,5). A zona de saída fica no quintal, em (8,5; 0; 1,5), raio de 1,2 m. A F5-004 decide o evento a partir da última passagem.
  3. `ch1_listen_message` (secundário, sem pré-requisito, não bloqueia nada): gatilho `clue_read` na secretária (CLUE-C1-03), evento `ch1_clue_c1_03_heard`.
- **Saída:** a porta da frente (`door_entrada`) não tem `NavigationLink3D`, e a malha não entra no quintal. Por isso a condição "só com a porta destrancada" é verificada pelo estado da porta (trancada; depois de `unlock` fica fechada e pronta para abrir), não pela malha.

## 5. Luz

Regras de ART_DIRECTION §3 aplicadas: uma luz principal com sombra por cômodo (no máximo três com sombra por cômodo; seis sem sombra no total, §7); acentos sem sombra; corte de luz com fonte de salvação (a lanterna do jogador, §3.3). Névoa por cômodo, densidade 0,03 (§4).

| Luz | Cômodo | Posição (x; y; z) | Energia | Alcance (m) | Sombra |
|---|---|---|---|---|---|
| Lamp_quarto | quarto | (3,0; 2,6; −9,5) | 0,45 | 6 | sim |
| Lamp_sala | sala | (3,0; 2,6; −5,0) | 0,30 | 7 | sim |
| Lamp_lavanderia | lavanderia | (3,0; 2,4; −1,5) | 0,12 | 4 | sim |
| Lamp_corredor | corredor | (7,0; 2,5; −7,5) | 0,40 | 6 | sim |
| Lamp_cozinha | cozinha | (11,0; 2,6; −9,5) | 0,40 | 6 | sim |
| Lamp_hall | hall | (9,5; 2,6; −1,5) | 0,45 | 7 | sim |
| Accent_banheiro | banheiro | (9,5; 2,4; −5,0) | 0,30 | 3 | não |
| Accent_despensa | despensa | (12,5; 2,4; −5,0) | 0,05 | 3 | não |
| Accent_quintal | quintal | (10,0; 2,6; 1,5) | 0,60 | 6 | não |

Medição com janela (`tools/level/capture_ch1.gd`, mesma métrica da sandbox: fração de pixels com luminância > 0,05, amostragem a cada 8 px). Alvo de ART_DIRECTION §3, item 4: **40% a 70%** em cena normal.

| Vista | Medição 1 (luzes iniciais) | Medição 2 (luzes reduzidas) | Medição final |
|---|---|---|---|
| Quarto (POV do início) | 78,2% | 63,5% | **63,5% a 68,7%** |
| Sala (POV perto da secretária) | 96,2% | 87,8% | **54,9% a 56,1%** |
| Lavanderia (POV da rota escura) | 43,6% | 16,6% | **13,9% a 27,2%** |
| Visão geral (teto oculto) | 14,6% | 13,2% | 13,1% |
| Planta (teto oculto) | — | — | 23,8% |

Leitura: o quarto e a sala ficaram dentro da faixa do alvo na medição final. A sala tinha 96% com a lâmpada inicial, por causa do ponto de vista perto da lâmpada; a energia foi reduzida de 0,9 para 0,3. A lavanderia é a exceção de propósito: é a rota escura, e a fração de 14% a 27% é a de uma cena com corte de luz (ART_DIRECTION §3, item 4: ≥ 15% e a rota legível). Os valores variam entre execuções da captura (a lavanderia foi de 27% para 14% com as mesmas luzes), então a faixa é o número a citar. Esta é a medição de greybox: sem arte, sem névoa calibrada e sem as luzes finais de F5-006.

GAME-003 (sandbox clara demais, 87% a 90%) fica resolvido para este nível no greybox. A medição da janela foi feita pela captura, não pelos testes headless, que não rasterizam (ver §12).

## 6. Esconderijos

Três marcadores do grupo `hideable_slot`, com metadados `hide_type`, `persist_id` e `approach` (ponto caminhável de onde se entra):

| persist_id | Tipo (hide_type) | Cômodo | Posição do volume | Entrada (approach) | Observação |
|---|---|---|---|---|---|
| `hide_guarda_roupa_quarto` | `wardrobe` | quarto | (4,5; 1,0; −11,45) | (4,5; 0; −10,4) | Guarda-roupa de 2,2 × 2,0 × 0,9 m, encostado na parede norte. |
| `hide_debaixo_cama_quarto` | `under_bed` | quarto | (1,4; 0,3; −9,8) | (1,4; 0; −8,0) | Cama com vão de 0,6 m embaixo: passa rastejando (GDD §5). |
| `hide_atras_estante_sala` | `behind_furniture` | sala | (4,4; 0,9; −6,6) | (3,2; 0; −6,6) | Espaço de 0,8 m entre a estante e a parede norte da sala. |

Os três são alcançáveis a partir do início (§12). O volume de ocultação, a entrada e a saída (com ruído) são de F5-002 (Gameplay e AI). Este documento não define a inspeção pela IA, só onde os esconderijos ficam.

## 7. Recursos e pistas

Pickups (`pickup_slot`, `persist_id` único, ARC-02):

| persist_id | item_id | Cômodo | Rota | Observação |
|---|---|---|---|---|
| `pickup_chave_cozinha` | `house_key` | cozinha | beco | Bancada. Fonte 1 de `ch1_find_key`. |
| `pickup_chave_lavanderia` | `house_key` | lavanderia | rota B | No chão, escuro. Fonte 2 de `ch1_find_key`. |
| `pickup_bombinha_cozinha` | `inhaler` | cozinha | beco | Sobre a bancada. |
| `pickup_bombinha_lavanderia` | `inhaler` | lavanderia | rota B | No chão, escuro. Recompensa da rota escura. |
| `pickup_agua_banheiro` | `water` | banheiro | beco | Sobre a pia. GAME-005 (água sem uso até a F5). |
| `pickup_distracao_sala` | `distraction_can` | sala | rota B | No chão. |
| `pickup_distracao_hall` | `distraction_can` | hall | rota A e B | No chão, perto da porta da frente. |

Os item_ids são os do catálogo de F5-003 (`content/data/items/item_catalog.tres`): `house_key`, `inhaler`, `water`, `distraction_can`.

Pistas (`clue_point`, metadado `clue_id`), de NARRATIVE §6:

| clue_id | Tipo | Cômodo | Posição | Entrega (NARRATIVE) |
|---|---|---|---|---|
| CLUE-C1-01 | `overheard` | sala | (3,6; 0; −4,4) | Conversa ouvida de invasores, "não é isso aqui, a coisa tá no painel". |
| CLUE-C1-02 | `photo` | cozinha | (12,4; 1,2; −11,4) | Foto na porta da geladeira. |
| CLUE-C1-03 | `recording` | sala | (5,25; 0,85; −3,65) | Secretária eletrônica, sobre o aparador. Gatilho secundário `ch1_listen_message`. |
| CLUE-C1-04 | `overheard` | corredor | (7,0; 0; −8,5) | Conversa ouvida no corredor, "essa casa tem rota de fuga". |

O texto e a gravação são de F5-007 (roteiro). Aqui só há o ponto e o tipo.

## 8. Rota do Observer e dobradiças

Sete pontos de patrulha (`patrol_point`, `route_id = observer`, `order` 0 a 6, laço fechado). O surgimento (`enemy_slot`, `enemy_id = observer`, `profile = observer`, `route_id = observer`) fica na despensa, atrás de uma porta fechada, em (12,5; 0; −5,0).

| order | Cômodo | Posição (x; z) | Menor distância a uma dobradiça | Porta mais próxima |
|---|---|---|---|---|
| 0 | hall | (11,0; −1,2) | 2,65 m | banheiro |
| 1 | corredor | (7,3; −4,4) | 1,59 m | corredor-hall |
| 2 | sala | (3,6; −5,0) | 2,26 m | sala-lavanderia |
| 3 | lavanderia | (2,0; −1,5) | 1,60 m | sala-lavanderia |
| 4 | hall | (9,5; −1,5) | 1,57 m | banheiro |
| 5 | cozinha | (11,0; −9,0) | 2,26 m | despensa |
| 6 | corredor | (7,0; −11,0) | **1,45 m** | cozinha |

**Regra de dobradiça (GAME-019 e BUG-017).** Nenhum ponto de patrulha fica a menos de 1,2 m de uma dobradiça. O painel da porta gira 0,9 m em torno da dobradiça (borda −Z do vão, 0,45 m do centro, como o `LevelSlots` monta). Com 1,2 m há 0,3 m de folga para o corpo do inimigo (raio 0,3 m). O menor valor da rota é 1,45 m. O teste de integração confere essa regra com os transforms reais das portas (§12).

A ronda passa pelas portas corredor-hall, corredor-sala, sala-lavanderia, lavanderia-hall, banheiro-hall e cozinha-corredor, e nenhum ponto da ronda fica no quarto. O quintal fica fora da ronda: o inimigo não sai da casa.

## 9. Salas acústicas e portais

Um `RoomVolume` por cômodo (piso a teto, quintal sem teto) e um `Portal` por porta, com `door` apontando para a porta que o `LevelSlots` cria. Piso de ruído e barramento de reverb seguem a mesma convenção da sandbox (DATA 2.3, madrugada com chuva).

| Cômodo | Piso de ruído (dB) | Reverb |
|---|---|---|
| Quarto | 22 | reverb_small |
| Sala | 28 | reverb_small |
| Lavanderia | 24 | reverb_small |
| Corredor | 22 | reverb_large |
| Cozinha | 22 | reverb_small |
| Banheiro | 22 | reverb_small |
| Despensa | 22 | reverb_small |
| Hall | 22 | reverb_large |
| Quintal | 38 | — (exterior) |

Portais (um por porta): `portal_qh_corredor`, `portal_corr_cozinha`, `portal_corr_sala`, `portal_lav_hall`, `portal_sala_lav`, `portal_corr_hall`, `portal_hall_banheiro`, `portal_coz_despensa`, `portal_entrada`. Com as portas fechadas ou trancadas, o grafo acústico do nível tem todos os portais fechados (o `AcousticWorld` liga cada um ao estado da porta, COMPONENT_CONTRACTS §6.5).

## 10. Queda alcançável (GAME-011)

A sala tem uma plataforma de 1,5 × 2,8 m com piso a 0,54 m, alcançada por três degraus de 0,18 m no lado leste (a malha aceita degrau de até 0,3 m). A borda sul da plataforma (`fall_point`, (0,75; 0,54; −4,2)) dá para o chão da sala. O ponto de pouso no chão fica em (0,75; 0; −3,6), a 0,4 m da borda. Velocidade de impacto: √(2 · 9,81 · 0,54) = **3,25 m/s**, acima de 2,5 m/s (GAME-011). O teste confere o piso abaixo do ponto de pouso com um raio de física (§12).

A plataforma não é atalho: a rota B passa pela sala no piso, e a plataforma só serve para quem quer descer dela. O ruído do pouso fica com o Gameplay (F3-004 e a categoria de queda).

## 11. Navegação

- Malha assada em headless com `tools/level/bake_ch1_navmesh.gd`: raio 0,35 m, altura 1,8 m, degrau 0,3 m, inclinação 45°, célula de 0,05 m (mesmos da sandbox, DATA e F4-008). A malha tem 100 polígonos após fechar os nove vãos (210 antes).
- `NavigationLink3D` por porta interna (`NavLink_<door_id>`, bidirecional, meta `door_id`), pontas a 0,6 m de cada lado do centro do vão. Oito links. A porta da entrada não tem link (§4).
- A malha inclui as ilhas de cima dos móveis (topo do guarda-roupa a 2,0 m, da cama, da pia e da bancada). Elas não se ligam ao chão (o degrau é maior que 0,3 m), não afetam as rotas e são inalcançáveis. Aceitas pelo Director (D5-06): o `is_reachable` da IA já as filtra.

## 12. Testes e resultados

Dois arquivos novos, escritos por este agente:

- `game/tests/integration/nivel/test_ch1_estrutura.gd` (suíte padrão): cômodos acústicos, portas e portais, links, esconderijos, recursos, pistas, objetivos, queda, ordem e distância da ronda, regras de luz e grafo acústico montado.
- `game/tests/property/nivel/test_ch1_navegacao.gd` (`--level=property`): alcance dos alvos, as duas chaves do início, duas rotas, passagem pela porta do quarto, ronda, queda com raio de física e ARC-02 com `LevelSlots` real (porta da frente trancada e destrancada).

Resultados (rodados nesta sessão, saídas reais):

| Comando | Resultado |
|---|---|
| `--filter=ch1_estrutura` (integração) | **8/8 PASS** (asserts: 56, 29, 33, 38, 55, 11, 84, 86); 2.397 ms no total do runner |
| `--level=property --filter=ch1_navegacao` | **7/7 PASS** em três rodadas seguidas: 3.213, 3.231 e 3.199 ms |
| `--level=architecture` | **9/9 PASS** (1.291 ms) |
| `--level=arc04` | **1/1 PASS** (4.785 ms) |
| Suíte padrão completa | **799/799 PASS**; 13.678 ms no total (acima do limite de 10 s, pendência TEST-006) |

Os testes cobrem (cada um com nome em português no runner):

- pontos da rota alcançáveis: todos os 3 esconderijos, 6 recursos, 4 pistas, a saída, os 7 pontos da ronda e o topo da queda, a partir do início;
- as duas rotas: com tudo aberto, a rota curta; com a porta corredor-hall bloqueada, a rota B (passa por sala-lavanderia e lavanderia-hall); com a porta sala-lavanderia bloqueada, a rota A; com as duas bloqueadas, sem caminho. A rota B mede **18,1 m** contra **11,9 m** (razão 1,52, limiar 1,5);
- passagem da porta do quarto: sem ela, o início não chega ao hall nem ao corredor; religada, o hall volta. As duas chaves (cozinha e lavanderia) são alcançáveis do início, com a porta da frente trancada. A saída (zona no quintal) não entra na malha: a condição "só com a porta destrancada" é verificada pelo estado da porta;
- ronda: cada trecho entre pontos consecutivos é percorrível, e o surgimento chega ao início da ronda;
- queda: há piso a 0 m no ponto de pouso e o topo está a 0,54 m; impacto de 3,25 m/s;
- ARC-02 com o `LevelSlots` real: 7 pickups criados, persist_id único e não vazio; os 3 esconderijos não repetem os IDs dos recursos; 9 portas com door_id único; a porta da frente nasce trancada e abre com `unlock`; a porta do quarto nasce fechada e destrancada;
- estrutura (integração): ordem e distância da ronda com os transforms reais das portas (mínimo 1,45 m); 9 cômodos com piso de ruído e reverb; cada ponto de piso cai só no seu cômodo; grafo acústico com `room_at` e portais fechados.

**Não é testado pelo headless:** a medição de luz. O headless não rasteriza, então o alvo de ART_DIRECTION §3 é medido com a captura de janela (§5). O teste de luz em `test_ch1_estrutura.gd` confere as regras (uma luz por cômodo, até três sombras por cômodo, até seis sem sombra), não a fração de pixels.

**Por que os testes de navegação esperam estabilizar.** A malha só dá caminhos estáveis depois que o iteration id para de mudar. Cada mudança de link dispara uma nova sincronização, e contar quadros fixos deu caminhos vazios ou antigos. O teste espera a iteração 2 e depois três quadros sem mudança, e espera uma mudança de iteração após cada link alterado (GAME-013 e GAME-018). Cada teste também roda num `SubViewport` com `own_world_3d`, porque as malhas de testes anteriores se somavam no mapa compartilhado do runner.

**Capturas (Docs/QA/EVIDENCE):** `F5-001_ch1_planta.png` (planta, teto oculto), `F5-001_ch1_visao_geral.png`, `F5-001_ch1_pov_quarto.png`, `F5-001_ch1_pov_sala.png`, `F5-001_ch1_pov_lavanderia.png`.

## 13. Pontos para o usuário aprovar (sub-gate do greybox) e dúvidas

Decidido (D5-06, Director): quarto destrancado; porta da frente trancada e aberta por `ch1_find_key`; duas fontes de chave (cozinha e lavanderia); `ch1_listen_message` secundário. Ilhas da malha no topo dos móveis: aceitas. Portal da entrada sem NavLink: aceito.

1. **Planta e escala.** 14 × 12 m, 168 m², oito cômodos e um quintal. A casa é pequena para um slice de 15 a 25 minutos? Se for, o caminho é um cômodo a mais no beco do banheiro, não uma terceira rota.
2. **A rota longa é longa o bastante?** Mede 18,1 m contra 11,9 m: +6,2 m, cerca de 4 s a andar. A diferença real é de portas (3 contra 1) e de escuridão. Se o usuário quiser uma rota que cansa de verdade, o caminho é acrescentar um trecho (por exemplo, passar pelo banheiro e pela despensa). Decisão do usuário.
3. **A lavanderia escura.** Está em 14% a 27% de pixels acima de 0,05. Legível para a rota escura? Validar com os olhos do usuário na captura `F5-001_ch1_pov_lavanderia.png`.
4. **Chaves e risco.** A chave da cozinha (risco médio, perto da ronda) e a da lavanderia (risco alto, rota escura) são as duas fontes de `ch1_find_key`. O usuário aprova essa escolha de risco? Se preferir uma só fonte visível, a lavanderia pode sair.
5. **Greybox sem arte.** Materiais de F1 (madeira, carpete, azulejo, concreto, reboco). Arte fica para F5-006, depois da aprovação.

**Para a F5-005b (Software Architect) e para a IA (AI Engineer):** a navegação precisa de estabilidade para o checkpoint (PER-07). O teste deste nível mostrou que a malha só responde de forma estável após a iteração 2 e após cada mudança de link (GAME-013 e GAME-018). A recarga e a captura precisam esperar essa estabilidade antes de consultar a navegação.

**Para a F5-004:** as passagens `route_pass` decidem o evento de saída (curta ou longa). A zona de saída deve usar a última passagem atravessada antes de sair.

## 14. Registro

- D5-06 (2026-11-30, Director): cadeia de objetivos do capítulo 1 resolvida. Quarto destrancado; porta da frente trancada, aberta por ch1_find_key; duas chaves (cozinha e lavanderia); ch1_listen_message secundário; saída com dois eventos de rota. Itens ajustados ao catálogo (house_key, distraction_can). Geometria inalterada: a malha não foi assada de novo; nenhuma captura mudou, porque portas e pickups são criados pelo LevelSlots, que a captura não usa.
- F5-001 (2026-11-30): planta, malha, links e marcadores do térreo do capítulo 1; testes de estrutura e de navegação; capturas com janela para o sub-gate. Versão 0.1, aguardando aprovação do greybox.
- Correções durante a implementação: parede faltando entre o banheiro e a despensa (um atalho que a rota B usava, achado pelo teste de duas rotas); calibração de luz (lâmpada da sala de 0,9 para 0,3 e de quarto, corredor, cozinha e hall de 0,8–0,9 para 0,4–0,45).
- Pendências registradas: GAME-013 e GAME-018 (estabilidade da malha, §13, ponto 6 e pedido da F5-005b); TEST-006 (suíte padrão em 13,7 s, acima de 10 s; a parte deste nível é pequena, o restante vem de outros testes).
