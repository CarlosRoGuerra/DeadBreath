# LEVEL DESIGN — DEAD BREATH

| Campo | Valor |
|---|---|
| Versão | 0.4 (F5-007c, 2026-12-01; v0.3 F5-007a) — **cena jogável do capítulo 1 montada (ch1_slice.tscn): checkpoints, ligações de objetivo, esconderijos como cenas, pistas e fim do slice** |
| Responsável | Level Designer |
| Estado | Greybox aprovado. Nada aqui tem arte final (greybox só, MASTER §6.7 e ART_DIRECTION §8). A aprovação libera a F5-006 sobre esta planta. |
| Fontes | MASTER_PROMPT §3, §6.7, §9.7, §10; TASK_BOARD §4e (D5-03, F5-001); GAME_DESIGN_DOCUMENT §2, §5, §6, §8; NARRATIVE §6 (capítulo 1); ART_DIRECTION §3, §6, §7; AUDIO_DESIGN §2 (salas acústicas); COMPONENT_CONTRACTS §3, §6, §8, §9; ENEMY_AI; KNOWN_ISSUES GAME-003, GAME-011, GAME-013, GAME-018, GAME-019 |
| Arquivos | `game/content/levels/ch1_terreo.tscn` (gerado), `game/content/levels/ch1_terreo_navmesh.tres` (assada), `game/content/levels/ch1_slice.tscn` (cena jogável, §15 a §22), `tools/level/gen_ch1_terreo.py`, `tools/level/bake_ch1_navmesh.gd`, `tools/level/capture_ch1.gd` |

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
| Lavanderia | 6 × 3 | 18 | concreto | x 0–6, z −3 a 0 | Rota longa, escura. Bombinha. Janela na parede sul (x 2,0 a 3,5) com luz de lua. |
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
| Caminho | quarto → porta do quarto → corredor → porta corredor-hall → hall → entrada (trancada até ch1_find_key) | quarto → porta do quarto → corredor → porta corredor-sala → sala (dá a volta pelo oeste, até a porta do canto) → porta sala-lavanderia → lavanderia → porta lavanderia-hall → hall → entrada |
| Comprimento na malha | **11,9 m** (medido) | **22,4 m** (medido; razão 1,88 contra a rota A) |
| Tempo a andar (1,6 m/s, só o trajeto) | ~7,5 s | ~14,0 s |
| Portas no trajeto (além da porta do quarto e da entrada) | 1 (corredor-hall) | 3 (corredor-sala, sala-lavanderia, lavanderia-hall) |
| Luz | corredor com lâmpada no centro; hall com lâmpada | sala com lâmpada fraca; lavanderia quase no escuro, com a luz de lua pela janela |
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

**Comprimento da rota longa (ajuste aprovado em 2026-12-01).** A rota B tinha 18,1 m (+52% contra a A). Foi alongada para 22,4 m (+88%, cerca de 6,5 s a mais a andar), deslocando a porta sala-lavanderia para a parede oeste da sala: o trajeto dá a volta pela sala.

**Por que a rota longa não passa pelo banheiro e pela despensa.** Esses dois cômodos ficam no leste e só têm acesso pelo hall (banheiro) e pela cozinha (despensa). Um trajeto que passasse por eles ligaria a cozinha ou o corredor ao hall, e isso seria uma terceira rota. Por isso eles continuam becos, e o alongamento vem da volta na sala.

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
| Lamp_lavanderia | lavanderia | (3,0; 2,4; −1,5) | 0,25 | 4 | sim |
| Lua_janela_lavanderia (SpotLight3D) | lavanderia (fonte fora da casa, pela janela) | origem (2,75; 3,4; 1,5), mirando (2,75; 0; −1,0) | 2,0 | 7 | sim (ângulo de 28°, azul frio) |
| Lamp_corredor | corredor | (7,0; 2,5; −7,5) | 0,40 | 6 | sim |
| Lamp_cozinha | cozinha | (11,0; 2,6; −9,5) | 0,40 | 6 | sim |
| Lamp_hall | hall | (9,5; 2,6; −1,5) | 0,45 | 7 | sim |
| Accent_banheiro | banheiro | (9,5; 2,4; −5,0) | 0,30 | 3 | não |
| Accent_despensa | despensa | (12,5; 2,4; −5,0) | 0,05 | 3 | não |
| Accent_quintal | quintal | (10,0; 2,6; 1,5) | 0,60 | 6 | não |

Medição com janela (`tools/level/capture_ch1.gd`, mesma métrica da sandbox: fração de pixels com luminância > 0,05, amostragem a cada 8 px). Alvo do usuário (ajuste de 2026-12-01): salas entre **55% e 69%**; lavanderia entre **20% e 35%**, bem mais escura que as salas, mas com a silhueta das portas e dos móveis visível.

| Vista | Medição final (v0.2) | Observação |
|---|---|---|
| Quarto (POV do início) | 63,5% | dentro da faixa das salas |
| Sala (POV perto da secretária) | 54,9% | no limite inferior da faixa |
| Lavanderia (POV de (1,6; 0; −0,5), de frente para a porta) | **33,7%** | dentro da faixa da lavanderia; a porta para a sala e o batente aparecem no fundo, com o feixe da janela no piso e na parede |
| Visão geral (teto oculto) | 13,7% | |
| Planta (teto oculto) | 24,9% | |

Histórico da lavanderia: na v0.1, sem luz de lua, a vista de jogador ficou entre 14% e 27%, com as silhuetas perdidas (ajuste pedido pelo usuário). Na v0.2, com a janela e a luz de lua (energia 2,0) e a lâmpada da lavanderia em 0,25, ficou em 33,7%. A medição foi feita uma vez nesta captura final; a v0.1 mostrou variação de cerca de 7 pontos entre execuções com as mesmas luzes, então trate 33,7% como o valor de referência e não como precisão.

GAME-003 (sandbox clara demais, 87% a 90%) fica resolvido para este nível no greybox. A medição da janela foi feita pela captura, não pelos testes headless, que não rasterizam (ver §12).

## 6. Esconderijos

> v0.3 (F5-007a): as posições desta tabela são as do greybox da v0.2. Na cena jogável, os esconderijos são cenas com volume próprio, em outras origens; ver §19.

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
| 2 | sala | (3,6; −5,0) | 2,44 m | corredor-sala |
| 3 | lavanderia | (2,0; −1,5) | 2,23 m | sala-lavanderia |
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

- Malha assada em headless com `tools/level/bake_ch1_navmesh.gd`: raio 0,35 m, altura 1,8 m, degrau 0,3 m, inclinação 45°, célula de 0,05 m (mesmos da sandbox, DATA e F4-008). A malha tem 95 polígonos após fechar os nove vãos (199 antes).
- `NavigationLink3D` por porta interna (`NavLink_<door_id>`, bidirecional, meta `door_id`), pontas a 0,6 m de cada lado do centro do vão. Oito links. A porta da entrada não tem link (§4).
- A malha inclui as ilhas de cima dos móveis (topo do guarda-roupa a 2,0 m, da cama, da pia e da bancada). Elas não se ligam ao chão (o degrau é maior que 0,3 m), não afetam as rotas e são inalcançáveis. Aceitas pelo Director (D5-06): o `is_reachable` da IA já as filtra.

## 12. Testes e resultados

Dois arquivos novos, escritos por este agente:

- `game/tests/integration/nivel/test_ch1_estrutura.gd` (suíte padrão): cômodos acústicos, portas e portais, links, esconderijos, recursos, pistas, objetivos, queda, ordem e distância da ronda, regras de luz e grafo acústico montado.
- `game/tests/property/nivel/test_ch1_navegacao.gd` (`--level=property`): alcance dos alvos, as duas chaves do início, duas rotas, passagem pela porta do quarto, ronda, queda com raio de física e ARC-02 com `LevelSlots` real (porta da frente trancada e destrancada).

Resultados (rodados nesta sessão, saídas reais):

| Comando | Resultado |
|---|---|
| `--filter=ch1_estrutura` (integração) | **8/8 PASS** (asserts: 56, 29, 33, 41, 55, 11, 84, 86); 2.514 ms no total do runner |
| `--level=property --filter=ch1_navegacao` | **7/7 PASS** em três rodadas seguidas: 3.600, 3.322 e 3.200 ms |
| `--level=architecture` | **10/10 PASS** (2.026 ms) |
| `--level=arc04` | **1/1 PASS** (4.584 ms) |
| Suíte padrão completa | **796/796 PASS**; 57.046 ms no total (rodada com o runner em alteração pelo F5-011: 3 testes a menos e tempo bem acima do anterior, 13,7 s; não é efeito dos testes deste nível, que somam cerca de 2,5 s; acima do limite de 10 s, pendência TEST-006) |

Os testes cobrem (cada um com nome em português no runner):

- pontos da rota alcançáveis: todos os 3 esconderijos, 6 recursos, 4 pistas, a saída, os 7 pontos da ronda e o topo da queda, a partir do início;
- as duas rotas: com tudo aberto, a rota curta; com a porta corredor-hall bloqueada, a rota B (passa por sala-lavanderia e lavanderia-hall); com a porta sala-lavanderia bloqueada, a rota A; com as duas bloqueadas, sem caminho. A rota B mede **22,4 m** contra **11,9 m** (razão 1,88, limiar 1,5, e pelo menos 22 m);
- rota longa com pelo menos 22 m (22,4 m medidos) e rota curta com 11,9 m; as duas rotas sem terceira: com a porta corredor-hall e a porta sala-lavanderia bloqueadas, não há caminho até a saída;
- passagem da porta do quarto: sem ela, o início não chega ao hall nem ao corredor; religada, o hall volta. As duas chaves (cozinha e lavanderia) são alcançáveis do início, com a porta da frente trancada. A saída (zona no quintal) não entra na malha: a condição "só com a porta destrancada" é verificada pelo estado da porta;
- ronda: cada trecho entre pontos consecutivos é percorrível, e o surgimento chega ao início da ronda;
- queda: há piso a 0 m no ponto de pouso e o topo está a 0,54 m; impacto de 3,25 m/s;
- ARC-02 com o `LevelSlots` real: 7 pickups criados, persist_id único e não vazio; os 3 esconderijos não repetem os IDs dos recursos; 9 portas com door_id único; a porta da frente nasce trancada e abre com `unlock`; a porta do quarto nasce fechada e destrancada;
- estrutura (integração): ordem e distância da ronda com os transforms reais das portas (mínimo 1,45 m); 9 cômodos com piso de ruído e reverb; cada ponto de piso cai só no seu cômodo; grafo acústico com `room_at` e portais fechados.

**Não é testado pelo headless:** a medição de luz. O headless não rasteriza, então o alvo de ART_DIRECTION §3 é medido com a captura de janela (§5). O teste de luz em `test_ch1_estrutura.gd` confere as regras (uma luz por cômodo, até três sombras por cômodo, até seis sem sombra), não a fração de pixels.

**Por que os testes de navegação esperam estabilizar.** A malha só dá caminhos estáveis depois que o iteration id para de mudar. Cada mudança de link dispara uma nova sincronização, e contar quadros fixos deu caminhos vazios ou antigos. O teste espera a iteração 2 e depois três quadros sem mudança, e espera uma mudança de iteração após cada link alterado (GAME-013 e GAME-018). Cada teste também roda num `SubViewport` com `own_world_3d`, porque as malhas de testes anteriores se somavam no mapa compartilhado do runner.

**Capturas (Docs/QA/EVIDENCE, refeitas na v0.2): `F5-001_ch1_planta.png` (planta, teto oculto), `F5-001_ch1_visao_geral.png`, `F5-001_ch1_pov_quarto.png`, `F5-001_ch1_pov_sala.png`, `F5-001_ch1_pov_lavanderia.png`.

## 13. Aprovação do usuário (2026-12-01)

O usuário aprovou o greybox do térreo do capítulo 1 em 2026-12-01, com dois ajustes, ambos aplicados na v0.2:

1. **Rota longa mais longa.** De 18,1 m para 22,4 m (+10,5 m contra a rota curta, que continua em 11,9 m e exposta). O trajeto dá a volta pela sala, com a porta sala-lavanderia na parede oeste. Banheiro e despensa não entram no trajeto, para não criar uma terceira rota (§3). As chaves continuam alcançáveis do início com a porta da frente trancada; nenhum ponto da ronda fica a menos de 1,2 m de uma dobradiça (menor distância: 1,45 m); a passagem pela cozinha foi mantida.
2. **Luz de lua na lavanderia.** Janela na parede sul, com luz de lua fria e fraca (SpotLight3D com sombra, energia 2,0). A lavanderia ficou em 33,7% (alvo 20% a 35%), com a silhueta da porta e do batente visível.

Decisões já tomadas e mantidas (D5-06 e revisões anteriores): quarto destrancado; porta da frente trancada, aberta por `ch1_find_key` (duas fontes de chave: cozinha e lavanderia); `ch1_listen_message` secundário; ilhas da malha no topo dos móveis aceitas; portal da entrada sem NavLink.

Próximos passos fora deste nível (não são pendências deste agente): a F5-006 pode começar a arte sobre esta planta; a F5-004 usa as passagens `route_pass` para decidir o evento de saída (curta ou longa), como descrito em §4; a estabilidade da navegação (GAME-013 e GAME-018) fica para a F5-005b, como descrito em §4 e §11.

## 14. Registro

- v0.2 (2026-12-01): greybox aprovado pelo usuário, com dois ajustes aplicados: rota longa alongada para 22,4 m (deslocamento da porta sala-lavanderia para a parede oeste da sala; banheiro e despensa não entram, para não criar terceira rota) e luz de lua fria na janela da lavanderia (SpotLight3D com sombra; lavanderia em 33,7%). Malha reassada (95 polígonos). Capturas refeitas (cinco).
- D5-06 (2026-11-30, Director): cadeia de objetivos do capítulo 1 resolvida. Quarto destrancado; porta da frente trancada, aberta por ch1_find_key; duas chaves (cozinha e lavanderia); ch1_listen_message secundário; saída com dois eventos de rota. Itens ajustados ao catálogo (house_key, distraction_can). Geometria inalterada: a malha não foi assada de novo; nenhuma captura mudou, porque portas e pickups são criados pelo LevelSlots, que a captura não usa.
- F5-001 (2026-11-30): planta, malha, links e marcadores do térreo do capítulo 1; testes de estrutura e de navegação; capturas com janela para o sub-gate. Versão 0.1.
- Correções durante a implementação: parede faltando entre o banheiro e a despensa (um atalho que a rota B usava, achado pelo teste de duas rotas); calibração de luz (lâmpada da sala de 0,9 para 0,3 e de quarto, corredor, cozinha e hall de 0,8–0,9 para 0,4–0,45).
- Pendências registradas: GAME-013 e GAME-018 (estabilidade da malha, §13, ponto 6 e pedido da F5-005b); TEST-006 (suíte padrão acima de 10 s; a parte deste nível é pequena, o restante vem de outros testes).

## 15. Cena jogável (F5-007a)

`game/content/levels/ch1_slice.tscn` é a cena jogável do capítulo 1 (a main_scene é troca do Director). Monta o térreo (`ch1_terreo.tscn`, com o jogador no PlayerSpawn) e os sistemas do slice, na mesma convenção de `sandbox_playable.tscn` e `sandbox_ia.tscn`:

| Nó | Componente | Papel |
|---|---|---|
| `Level` | `ch1_terreo.tscn` | o térreo (greybox, arte de F5-006, malha, marcadores) e o jogador no PlayerSpawn |
| `LevelSlots` | `level_slots.gd` (spawn_enemies = true) | instancia portas, pickups, esconderijos e o Observer nos marcadores (as pistas são pontos da própria cena, §19) |
| `LevelObjectiveWiring` | `level_objective_wiring.gd` | liga os gatilhos de objetivo (§17) |
| `ObjectiveManager` | `objective_manager.gd` (persist_id `objectives_ch1`) | três definições: ch1_listen_message, ch1_find_key, ch1_exit_house |
| `CheckpointManager` e 3 `CheckpointTrigger` | persistência (F5-005b) | checkpoints do capítulo (§16) |
| `CaptureScreen`, `AdaptiveMusic`, `ObjectiveHint`, `InventoryPanel` | UI e música | como nas cenas da sandbox (`AdaptiveMusic` com `bind_player_monitor`) |
| `SliceEnd` | `presentation/ui/slice_end_screen.gd` (L3) | tela de fim, só texto (§18) |
| `AcousticWorld`, `BreathingAudio`, `NoiseAudioRouter`, `RainAmbience`, `CameraEffects`, `Subtitles`, `PauseMenu` | suporte, como `sandbox_playable` | o jogador precisa do AcousticWorld do nível (ruído, ouvido, susto) |

Não entram: `DebugOverlay`, `BalancePanel` e `AcousticDebugView` (ferramentas de desenvolvimento; a sandbox continua com elas). A ação Tab do inventário depende de `project.godot`, que é do Director.

**Mudanças no térreo (v0.3):** o greybox sólido do guarda-roupa, da cama (e dos pés) e da estante saiu. No lugar, os esconderijos trazem o próprio volume de colisão (§19). A malha foi reassada com esses volumes: o assador `bake_ch1_navmesh.gd` põe a cena de cada esconderijo na malha, do mesmo jeito que faz com os vãos das portas. Resultado: 179 polígonos antes de fechar os vãos e 103 depois (doze vãos fechados: nove portas e três esconderijos). Os props de ambientação da arte (F5-006) acompanharam os novos centros do guarda-roupa, da cama e da estante.

## 16. Checkpoints

Três gatilhos (`CheckpointTrigger`, área de 1,6 a 2,2 m de largura por 2 m de altura) gravam o checkpoint do capítulo no `CheckpointManager` do slice:

| checkpoint_id | Onde (x; z) | Por quê |
|---|---|---|
| `ch1_inicio` | quarto, junto da porta do quarto, em (4,6; -8,2) | o início: a primeira gravação, antes de qualquer decisão. Se o jogador for capturado logo no começo, a recarga volta à porta do quarto, não ao PlayerSpawn. Fica a 2,2 m do guarda-roupa e a 3,2 m da cama (regra GAME-021, abaixo). |
| `ch1_corredor` | corredor, em (7,0; -7,5) | o último ponto comum às duas rotas: antes de escolher a rota curta (corredor-hall) ou a longa (corredor-sala). Quem falha depois da escolha não refaz o trecho inicial. |
| `ch1_hall` | hall, em (8,0; -1,8) | depois das duas chaves (a da cozinha e a da lavanderia levam ao hall) e antes da porta da frente e da saída. Protege a última decisão: se a porta já foi destrancada, a recarga a deixa destrancada, porque o estado do objetivo volta junto. |

**Regra GAME-021 (F5-005c).** Nenhum gatilho de checkpoint fica a menos de 1,5 m de um esconderijo (medido do centro do gatilho à origem do esconderijo). Motivo: o `HidingComponent` não é salvo; um checkpoint feito com o jogador escondido voltaria com a respiração abafada, fora do esconderijo. O teste `test_nenhum_checkpoint_a_menos_de_1_5_m_de_um_esconderijo` confere a regra na cena. Distâncias atuais: `ch1_inicio` a 2,2 m do guarda-roupa; `ch1_corredor` a 3,4 m da estante; `ch1_hall` a mais de 5 m de qualquer esconderijo.\n\nRestauração (decisões de F5-005b, valem aqui): o pickup apanhado depois do checkpoint volta ao mundo; por isso `ch1_find_key` volta a ativo e a porta da frente volta a trancar (sincronização de §17). O apanhado antes continua apanhado.

## 17. Ligações de objetivo

`LevelObjectiveWiring` lê os marcadores `objective_trigger` (D5-06) e os liga. Não define objetivos (isso é da F5-004): só traduz fatos do mundo em eventos.

| Marcador | Fato do mundo | Evento ou efeito |
|---|---|---|
| `pickup` (pickup_chave_cozinha) | pickup `house_key` apanhado (EventBus.item_picked, pelo persist_id) | `ch1_key_found_kitchen` |
| `pickup` (pickup_chave_lavanderia) | idem | `ch1_key_found_service` |
| `event_or` (ch1_find_key) | estado do objetivo | porta `door_entrada` destrancada enquanto `ch1_find_key` está concluído, trancada enquanto não está (também depois de uma restauração) |
| `clue_read` (CLUE-C1-03) | secretária lida (ClueSpot, interativo) | `ch1_clue_c1_03_heard` |
| `route_pass` curta | zona de 1,6 × 2 × 1,6 m no corredor, em (7,0; -3,8), antes da porta corredor-hall (só a rota curta passa) | guarda `short` |
| `route_pass` longa | zona na lavanderia, em (3,0; -1,5) (só a rota longa passa) | guarda `long` |
| `exit_zone` | zona de 1,2 m de raio no quintal, em (8,5; 1,5) | se `ch1_find_key` concluiu: `ch1_exit_reached_short_route` ou `ch1_exit_reached_long_route`, conforme a última passagem |

Quando `ch1_exit_house` conclui, a `SliceEnd` mostra o fim (§18). Os sete gatilhos ficam ligados (`wired_count() == 7`).

## 18. Fim do slice

Tela de texto, sem botões (o Director decide o que vem depois). Textos provisórios, em pt-BR, em `slice_end_screen.gd`:

- rota curta: "Você saiu pela rota curta. / Fim do slice do capítulo 1: THE INTRUSION.";
- rota longa: "Você saiu pela rota longa. / Fim do slice do capítulo 1: THE INTRUSION.";
- sem rota conhecida: "Você saiu da casa. / Fim do slice do capítulo 1: THE INTRUSION.".

A tela não pausa o jogo (é texto sobre a cena). Sair sem a chave não conclui nada e não mostra o fim.

## 19. Esconderijos, pistas e inimigo na cena

**Esconderijos** (`LevelSlots`, grupo `hideable_slot`): a cena do tipo (`content/hideables/hideable_*.tscn`) é posta na origem do marcador. A origem é a frente, onde o jogador entra e onde a IA inspeciona (ponto de aproximação, que está no grupo de navegação).

| persist_id | Tipo | Origem (x; y; z) | Rotação | Volume (z) |
|---|---|---|---|---|
| `hide_guarda_roupa_quarto` | wardrobe | (4,5; 0; -10,4) | 0 graus | de -11,32 a -10,4 (parede do quarto a 0,6 m) |
| `hide_debaixo_cama_quarto` | under_bed | (1,4; 0; -8,6) | 0 graus | de -8,6 a -10,6: o vão sob o estrado (0,6 m de altura) |
| `hide_atras_estante_sala` | behind_furniture | (4,4; 0; -5,38) | 90 graus | estante de -5,78 a -6,18; vão de 0,8 m até a parede (z -7,0) |

Os colisores de interação (camada 16, nó `InteractBody`) estão nas próprias cenas dos esconderijos (`content/hideables/`, F5-007c). O LevelSlots não põe mais nenhum colisor de remendo: o raio de E acha o esconderijo pela própria cena.

**Pistas** (`ClueSpot`, grupo `clue_spot`, colocadas na cena ch1_slice.tscn nas posições dos marcadores `clue_point`; o LevelSlots não as cria, para que a ligação de voz fique na cena):

| clue_id | Tipo | Como é lida | subtitle_key | voice_id (provisória, F5-007b) | Texto proposto (NARRATIVE) |
|---|---|---|---|---|---|
| CLUE-C1-01 | overheard (sala) | ao entrar na área (3 x 2 x 3 m) | `clue.c1_01` | `voice_clue_c1_01_intruders` | [Invasor] Não é isso aqui, a coisa tá no painel. Lembra da planta? |
| CLUE-C1-02 | photo (cozinha) | E, na porta da geladeira | `clue.c1_02` | (sem voz: só legenda) | [Foto] Família Teixeira num churrasco. Aurélio, com um caderno no bolso. |
| CLUE-C1-03 | recording (sala) | E, na secretária | `clue.c1_03` | `voice_clue_c1_03_bianca` | [Secretária] Pai, o senhor não atende mais. Me liga. |
| CLUE-C1-04 | overheard (corredor) | ao entrar na área | `clue.c1_04` | `voice_clue_c1_04_rocha` | [Rocha] Essa casa tem rota de fuga. Não fica parado na porta. |

Cada pista é lida uma vez por partida. O `ClueSpot` (L2) só emite o sinal `clue_triggered` (sem argumentos). A cena liga esse sinal ao `play()` de um `ClueVoicePlayer` (L3, do Audio Engineer) filho do próprio ponto, com `clue_sound_id` e `subtitle_key` definidos na cena. A voz é de **apresentação só**: não emite NoiseEvent e não passa pelo AcousticWorld, para o Observer não investigar a conversa roteirizada. CLUE-C1-03 é lida pela interação (secretária); CLUE-C1-01 e CLUE-C1-04 pela área, uma vez.

Ligação na cena (`ch1_slice.tscn`): `Clue_CLUE_C1_01`, `Clue_CLUE_C1_03` e `Clue_CLUE_C1_04` com a conexão `clue_triggered -> ClueVoicePlayer.play`. CLUE-C1-02 (foto) não tem voz nem player. As vozes estão em `content/audio/voice_clues/` e as legendas `clue.c1_01`, `clue.c1_03` e `clue.c1_04` em `content/data/subtitles/subtitles_pt_br.json`. Falta a legenda `clue.c1_02` (foto, sem voz).
**Observer:** o marcador `EnemySpawn_observer` (despensa, em (12,5; 0; -5,0)) vira o Observer no LevelSlots (perfil observer, route observer). Ele fica como filho do nível, não do marcador, porque a ronda (`patrol_point`) e as portas são achadas pelo pai (o escopo do EnemyController). A ronda tem sete pontos (§8).

## 20. Montagem pelo Director (não feita aqui)

- `main_scene` = `res://content/levels/ch1_slice.tscn` (troca do Director).
- Ação `inventory` (Tab): project.godot, do Director (D5-07).

## 21. Pendências e riscos

- **Foto (CLUE-C1-02):** legenda `clue.c1_02` na tabela e `ClueTextDisplay` na cena (F5-007c).
- **Colisor de interação dos esconderijos:** resolvido na F5-007c (está nas cenas `content/hideables/`).
- **Estante e props:** a estante do greybox saiu. O prop visual de estante (1,6 m) é mais largo que o esconderijo atrás dela (vão de 0,8 m, 1,2 m de largura rotacionada). É só visual; a arte pode ajustar.
- **Portas e checkpoint:** verificado na F5-007c (teste em property, ``test_ch1_slice_portas.gd``): a porta é Saveable e o estado volta ao do checkpoint depois da restauração. A porta da frente também é resincronizada pelo objetivo (§17).
- **Fim:** resolvido na F5-007c: a tela pausa o jogo e solta o mouse; Esc ou fechar a janela saem.
- **TEST-006** (suíte padrão acima de 10 s) é do runner, não deste nível.

## 22. Registro (v0.3)

- v0.3 (2026-12-01, F5-007a, revisão com GAME-021 e voz de apresentação): gatilho `ch1_inicio` movido para (4,6; -8,2) e teste de 1,5 m dos esconderijos; ClueSpot com a ligação ao ClueVoicePlayer.\n- v0.3 (2026-12-01, F5-007a): cena jogável `ch1_slice.tscn`; `LevelSlots` com esconderijos, pistas e inimigo; `LevelObjectiveWiring`, `ClueSpot` e `SliceEndScreen` (cola nova em `components/world/` e `components/objectives/`); malha reassada com os volumes dos esconderijos; greybox sólido do guarda-roupa, da cama e da estante removido; props da arte realinhados.

## 23. Acabamento (v0.4, F5-007c)

- **Tela de fim** (`presentation/ui/slice_end_screen.gd`, L3): mostra "Fim da demonstração", a rota e a instrução de saída (Esc ou fechar a janela). Ao aparecer, pausa o jogo (a tela roda com PROCESS_MODE_ALWAYS) e solta o mouse, para o Observer não capturar o jogador depois do fim. A cola de objetivo (L2, `LevelObjectiveWiring`) só emite `slice_ended(route)`; a cena liga o sinal à tela.
- **Colisor de interação dos esconderijos** nas cenas de `content/hideables/`: `InteractBody` na camada 16 (a mesma de `INTERACTABLE_MASK` do InteractionComponent), na frente de cada abertura. O remendo do LevelSlots saiu. Os testes de esconderijo (F5-002) seguem verdes (27 no padrão, 4 em property).
- **Foto da geladeira** (CLUE-C1-02): legenda `clue.c1_02` (`[Foto] Família Teixeira num churrasco.` / `[Foto] Aurélio, com um caderno no bolso.`, duas linhas de até 72 caracteres) em `subtitles_pt_br.json`. Na interação, `ClueTextDisplay` (L3, `presentation/ui/clue_text_display.gd`) pede a legenda por alguns segundos, sem som, pela ligação `clue_triggered -> play` da cena.
- **Portas e checkpoint:** a porta da casa é Saveable (grupo `saveable`, `persist_id` = `door_id`). Teste na cena jogável: abrir uma porta depois do checkpoint e restaurar traz o estado do checkpoint de volta. Nenhuma mudança em `door.gd` nem no `CheckpointManager`.
- **Fora do acabamento:** a tabela de legendas tem texto de pista com duas linhas; o teste de tabela (F5-007b) cobre o formato.

## 24. Registro (v0.4)

- v0.4 (2026-12-01, F5-007c): tela de fim movida para `presentation/ui/` (pausa e mouse); cola emite `slice_ended`; colisor de interação dos esconderijos nas cenas (remendo do LevelSlots removido); legenda e texto da foto; porta verificada na cena (Saveable, volta ao checkpoint).
- v0.4 (ajuste de tempo): os testes de estrutura do térreo (test_ch1_estrutura) foram para property; a suíte padrão ficou em 9,28 s (835/835).
