# Enemy AI — DEAD BREATH

| Campo | Valor |
|---|---|
| Versão | 1.1 (2026-11-30: D5-01, percepção de muito perto; 1.0 na F4-012) |
| Estado | **Validado**: revisão técnica F4-010 (com nova verificação) e validação independente F4-011 v4 do QA (APROVADO COM RESSALVAS, sem ALTO aberto) |
| Código | `game/sim/ai/` (EnemyBrain, PerceptionMemory, AIProfile, tipos); `game/components/perception/` (VisionSensor, HearingSensor, PerceivableTarget, LightExposureProbe); `game/components/enemy/` (EnemyController, EnemyWorldQuery, EnemyDoorLinkGate, EnemyCaptureArea); `game/components/player/player_threat_monitor.gd`; `game/presentation/ui/capture_screen.gd`; `game/presentation/audio/adaptive_music.gd` |
| Conteúdo | `game/content/enemies/observer.tscn`; `game/content/data/ai/{observer,aggressive,leader}.tres`; `game/content/levels/sandbox_ia.tscn` (cena principal), `sandbox_navmesh.tres` |
| Fontes | DATA_STRUCTURES §1.5, §2.3, §3–§3.3, §5; COMPONENT_CONTRACTS §3, §5, §7, §8 (API em §8.3); decisões D4-01..D4-12 (TASK_BOARD §4d) |

## 1. O que o jogador enfrenta

Na F4 há um inimigo, **THE OBSERVER**: cauteloso, enxerga longe e investiga com calma (GDD). Ele não sabe onde o jogador está. Só sabe o que vê e o que ouve, pelas mesmas regras de luz e de som que o jogador usa para se esconder.
- **Patrulha:** percorre uma rota pela casa, abre as portas fechadas no caminho (com o barulho de uma porta normal) e nunca passa pela trancada.
- **Desconfiança:** ao ver de relance ou ouvir algo, para e olha ("Hm?").
- **Investigação:** com suspeita maior, vai até onde acha que o som veio ("Quem está aí?"). A posição estimada erra mais quando o som chegou fraco.
- **Perseguição:** ao confirmar o jogador pela visão, grita ("Ali!"), corre a 4,2 m/s (o jogador corre a 4,8) e captura se encostar.
- **Perda de contato:** 1,5 s sem ver o jogador. Ele vai à última posição vista, procura em volta ("Cadê você?") por até 60 s e volta à patrulha.

O jogador sente a ameaça pelo que **ele** percebe: ver o Observer e ouvir seus passos e falas sobem o estresse e mudam a música (calma, tensão, perseguição).

## 2. Percepção (o firewall)

A IA recebe informação do jogador só por dois caminhos (FW-INV-1):
- `VisionSensor.evaluate_all(scope)`: o único código que conhece o `PerceivableTarget` (alvo filho do jogador, com cabeça, tronco e pés);
- `HearingSensor.receive(HeardNoise)`: chamado só pelo AcousticWorld (NOI-01).

**Visão (DATA §3.2)**

```
além do alcance → 0; fora do FOV (cone total) → 0, exceto colado: a até 1,0 m no plano e não acima da cabeça (D5-01)
visibilidade = fração de linha de visão · (1 − (d/alcance)²) · lerp(0,1; 1; luz) · postura · (1 − ocultação)
luz mínima 0,6 a até 1,5 m ou colado; postura: em pé 1, agachado 0,6, rastejando 0,35; ocultação 0 até a F5
```

- A linha de visão é medida por raios até os pontos de amostra, contra mundo, props e `vision_occluder`.
- O corpo do jogador não oclui.
- A luz sobre o jogador vem do `LightExposureProbe` dele.
- Um percept sem visibilidade sai com posição zero: nada do jogador vaza fora de visão.

**Audição (DATA §2.3, D-07, D4-08)**
- O AcousticWorld propaga cada som até cada `HearingSensor` do nível.
- O limiar efetivo é `max(limiar do perfil; piso da sala + clima + margem do perfil)`.
- Se o som é audível, o sensor recebe um `HeardNoise` com:
  - o nível percebido;
  - a posição estimada: um disco em volta do ponto de entrada, de raio 0,05 m por dB perdido;
  - a confiança;
  - o limiar efetivo.
- O próprio som do inimigo não chega a ele.

## 3. Cérebro (L1, DATA §3.3)

```
suspeita    += ganho_visual · visibilidade · dt
suspeita    += min(teto, ganho_por_dB · (percebido − limiar efetivo))     por som audível
suspeita    −= decaimento · dt                                             após 2 s sem estímulo
confirmação += visibilidade · dt  (com visibilidade ≥ 0,4; até 2,5 m, ≥ 0,2: D4-10), com teto em visual_confirm_time_s (D4-09)
confirmação −= 2 · dt             sem visibilidade suficiente
```

| De | Para | Condição |
|---|---|---|
| qualquer | CHASE | confirmação ≥ `visual_confirm_time_s` |
| PATROL | SUSPICIOUS | suspeita ≥ 0,25 |
| SUSPICIOUS | INVESTIGATE / PATROL | suspeita ≥ 0,5 / < 0,15 |
| INVESTIGATE | SEARCH | chegou à pista e passou 3 s sem visão; 15 s sem chegar (D4-08); pista inalcançável e nenhum ponto alcançável a até 2,5 m dela (D4-08, D4-12) |
| CHASE | LOST_CONTACT | 1,5 s sem visão (a confirmação zera: voltar exige visão nova, D4-09) |
| LOST_CONTACT | SEARCH | chegou à última posição vista; passou `lost_contact_pursuit_s`; última posição inalcançável e nenhum ponto alcançável a até 2,5 m dela (D4-11, D4-12) |
| SEARCH | RETURN | `search_duration_s` sem pista nova |
| RETURN | PATROL | chegou; destino inalcançável; 30 s sem chegar (D4-09) |
| PATROL, SUSPICIOUS, SEARCH, RETURN | INVESTIGATE | som novo com suspeita ≥ 0,5 |

- A patrulha pula ponto inalcançável e desiste de um ponto depois de 30 s. Sem ponto alcançável, o inimigo fica parado.
- A busca pula ponto que deixou de ser alcançável (D4-11).
- Pista de som estimada fora da área caminhável (o disco de erro atravessa a parede) ou última posição vista fora da malha: o inimigo vai ao ponto alcançável mais perto dela, a até 2,5 m (D4-12).
- Transições em cascata no mesmo tick são permitidas.
- O cérebro é determinístico pelo RNG injetado.
- As falas saem uma vez por transição:

| Transição | Fala | Intensidade |
|---|---|---|
| SUSPICIOUS | "Hm?" | 55 dB |
| INVESTIGATE | "Quem está aí?" | 55 dB |
| CHASE | "Ali!" | 75 dB |
| SEARCH | "Cadê você?" | 55 dB |

**Perfis (DATA §3.1):** OBSERVER (usado na F4), AGGRESSIVE e LEADER, em `.tres`.

## 4. Controlador, navegação e portas

- **Tick do `EnemyController` (prioridade −40):**
  1. percepts dos dois sensores;
  2. `PerceptBatch` (esquadrão vazio até a F6);
  3. `EnemyBrain.tick`;
  4. aplica o intent: alvo do `NavigationAgent3D`, olhar do corpo e do olho, fala e passos.
- **Passos audíveis:** 32, 40 ou 60 dB, conforme a marcha e a superfície.
- **Navegação:**
  - a navmesh da sandbox é assada em headless (`tools/level/bake_navmesh.gd`), com célula de 0,05 m, igual à do mapa do projeto;
  - os vãos de porta ficam fechados na malha e são atravessados por `NavLink_<door_id>`.
- **Portas (D4-03):**
  - no link de uma porta fechada, o inimigo para e abre (`Door.interact`);
  - se o painel bate nele, recua 0,8 m e espera;
  - o `EnemyDoorLinkGate` desliga o link da porta trancada e religa ao destrancar;
  - se a porta não abre em 6 s (um objeto travando o painel), o inimigo desiste e desliga o link. O link só volta com a porta destravada; se o bloqueio era outro, cada nova suspensão dobra (12 s até 120 s).
- **Travamento (D4-11):** a malha não conhece objetos soltos (um objeto arremessado no caminho).
  - O corpo sobe degrau de até 0,3 m (o mesmo da malha), só em geometria estática.
  - Preso por 2 s: até dois desvios laterais; depois desiste do destino por 20 s e recua. O cérebro troca de destino pelas regras de inalcançável.
- **Prontidão:** o controlador só age depois de dois sincronismos do mapa de navegação (GAME-013).

## 5. Captura e ameaça do jogador

- **Captura (ENM-INV-1):** a `EnemyCaptureArea` (−30) dispara só com sobreposição do corpo do jogador **e** o estado CHASE. Nunca entra no `PerceptBatch`. Ela emite `EventBus.player_captured`.
- **Tela de captura (D4-04, provisória):** escurece, mostra "Capturado", trava a entrada e reinicia a cena uma vez. Os checkpoints de verdade são da F5, e o mundo não pausa na captura.
- **PlayerThreatMonitor (D4-01):** componente do jogador. A fonte de ameaça é exposta por composição. Ele lê:
  - **visão:** inimigo na tela, com linha de visão, iluminado (≥ 0,15) ou a até 3 m;
  - **audição:** sons de inimigo nos últimos 3 s;
  - **perseguição:** grito, corrida ou inimigo visto em CHASE.
  
  Ele alimenta o estresse (PHY-12), o susto (sons de outra fonte a partir de 55 dB) e a `AdaptiveMusic`.

## 6. Testes

| Critério | Arquivos |
|---|---|
| AI-01 (rota em ordem, portas) | `tests/property/enemy/` (sandbox real) |
| AI-02..AI-05 | `tests/unit/ai/` (L1) e `tests/property/enemy/` (mundo de teste com navmesh) |
| AI-06 (invariância) | `tests/unit/ai/test_ai06_invariancia_smoke.gd`, `tests/property/ai/test_ai06_invariancia.gd`, `tests/property/enemy/test_ai06_controlador.gd` |
| AI-07, AI-08 | `tests/unit/enemy/`, `tests/integration/enemy/` |
| D4-09 | `tests/unit/ai/test_enemy_brain_d409.gd` |
| D4-10 | `tests/unit/ai/test_enemy_brain_d410.gd` |
| D4-11 (travamento, degrau, links) | `tests/unit/ai/test_enemy_brain_d411.gd`, `tests/property/enemy/test_enemy_travamento.gd` |
| D4-12 (pista fora da malha) | `tests/unit/ai/test_enemy_brain_d412.gd` |
| Validação independente | `tests/integration/qa/`, `tests/property/qa/test_f4011_*.gd` |
| PHY-12 | `tests/property/player/test_phy12_ameaca_percebida.gd`, `tests/integration/player/test_monitor_ve_observer.gd` |
| ARC-01 | `tests/architecture/test_arc01_perception_firewall.gd` (por texto, com resíduo aceito: GAME-015; o AI-06 é a prova comportamental) |
| Ponta a ponta | `tests/property/scenarios/test_sandbox_ia.gd` (visto, perseguido e capturado em cerca de 1 s) |

Resultados: `Docs/QA/TEST_RESULTS.md` e `Docs/QA/F4-011_VALIDATION.md`.

## 7. Desempenho

Veja `Docs/QA/PERFORMANCE.md`:
- 3 inimigos custam 0,148 ms por quadro;
- o total de scripts fica em cerca de 0,38 ms;
- a propagação de um som passa do orçamento com 3 inimigos (0,291 contra 0,2 ms; PERF-001, GAME-016), com plano antes da F6. Na validação F4-011 v4, o QA mediu 0,385 ms, sem A/B que atribua a diferença.

## 8. Pendências

- **F5:** esconderijos (inspeção já tem o caminho: `inspect_hideable`, AI-08), checkpoints (`reset_to`, rearme da captura), queda alcançável no nível, inimigo confinado que não ronda (GAME-019), porta travada que ignora o jogador (GAME-020), determinismo da primeira carga (GAME-018).
- **Decidido no Gate F4 (D5-01):** percepção de muito perto. A até 1,0 m no plano o cone não se aplica: o Observer não passa mais por dentro do jogador agachado no escuro sem vê-lo.
- **F6:** esquadrão (`SquadCoordinator`, falas de esquadrão), ruído de colegas (GAME-017), otimização da propagação (GAME-016).
- **Escuta do usuário:** falas e música provisórias (procedurais).
