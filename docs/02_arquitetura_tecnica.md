# Documento Técnico de Arquitetura — Etapa 2
**Projeto:** Frontline  
**Versão:** 0.2 (Etapa 2 — Arquitetura e Estrutura do Projeto)  
**Engine Recomendada:** Godot **4.7.2 Stable** (edição padrão GDScript — alternativa conservadora: 4.6.x Stable)  
**Renderer:** `Forward Plus` (`Forward+`)  
**Motor Físico 3D:** `Jolt Physics`  
**Base de Design:** [01_gdd_v0.2.md](file:///c:/Users/Jonatha/Desktop/projeto%20frontline/docs/01_gdd_v0.2.md) | [CHANGELOG_DECISOES.md](file:///c:/Users/Jonatha/Desktop/projeto%20frontline/docs/CHANGELOG_DECISOES.md)

---

## 1. Stack Técnica Oficial (`DEC-001`)

| Componente | Especificação | Justificativa Técnica |
| :--- | :--- | :--- |
| **Engine** | **Godot 4.7.2 Stable** (Standard / GDScript) | Última versão estável madura da série 4.x, reunindo **Jolt Physics** como padrão 3D (estabilidade e desempenho para hordas e projéteis), **Stencil Buffer** (desde 4.5, ideal para silhuetas de jogadores/inimigos atrás de coberturas), **AreaLight3D** e otimizações 3D da 4.7. *Alternativa conservadora:* Godot 4.6.x Stable. |
| **Linguagem** | **GDScript estritamente tipado** | Uso obrigatório de anotações de tipo (`var`, `func -> Tipo`, `Array[T]`), garantindo detecção precoce de erros, autocomplete e menor sobrecarga de toolchain. |
| **Renderização** | **Forward+** (PC Desktop) | Suporte completo a sombras dinâmicas de qualidade, iluminação sci-fi legível, shaders de oclusão e pós-processamento controlado. |
| **Física 3D** | **Jolt Physics** (`3d/physics_engine="Jolt Physics"`) | Melhor desempenho e menor tunelamento em dezenas de corpos e projéteis simultâneos do que Godot Physics 3D legado. |
| **Rede** | `ENetMultiplayerPeer` + `MultiplayerSpawner` + `MultiplayerSynchronizer` + `@rpc` | API oficial de alto nível da Godot 4 para até 4 jogadores em Listen Server autoritativo, desacoplada da UI para permitir modo *headless* futuro. |

---

## 2. Diagramas de Arquitetura e Fluxo Autoritativo

### 2.1. Camadas e Dependências (Direção Única)

```mermaid
flowchart TD
    UI["Camada de Apresentação (HUD, Menus, Placar, Cartas)"]
    CORE["Camada Core / Autoloads (EventBus, InputDeviceManager, NetworkManager, Audio, Save)"]
    GAME["Camada de Domínios (Player, Combat, Weapons, Enemies, AI, Building, Turrets, Economy, Roguelike, Waves, Mission)"]
    DATA["Camada de Dados (Schemas Resource .gd e Instâncias .tres)"]

    UI -->|"Lê estado local e ouve sinais"| CORE
    UI -->|"Envia intenções do jogador"| GAME
    GAME -->|"Emite eventos locais de feedback"| CORE
    GAME -->|"Lê definições e atributos base"| DATA
    CORE -->|"Sincronização ENet / RPC"| GAME
```

**Regra de Dependência:**
- `DATA` não depende de ninguém (recursos puros).
- `CORE` não instancia cenas de gameplay nem conhece detalhes internos de armas/torretas.
- `GAME` não referencia nós concretos de `UI` (comunica-se por sinais locais ou `EventBus`).
- `UI` nunca altera estado autoritativo (carteira de sucatas, vida, placar, construção) diretamente — solicita ao sistema autoritativo via comando/RPC.

### 2.2. Sequência Autoritativa Multiplayer (Construção em Mapa Extenso)

```mermaid
sequenceDiagram
    participant C as "Cliente (Jogador Local)"
    participant B_L as "BuildingPreview (Local)"
    participant H_B as "BuildingManager (Host Peer 1)"
    participant H_E as "EconomyManager (Host)"
    participant H_N as "NavigationValidator (Host)"
    participant MS as "MultiplayerSpawner"

    C->>B_L: "Ativa modo construção e posiciona holograma"
    B_L-->>C: "Feedback visual prévio (colisão/saldo local)"
    C->>H_B: "request_build_structure(structure_id, pos, rot)"
    H_B->>H_E: "can_afford(peer_id, custo)"
    H_E-->>H_B: "true / false (carteira individual)"
    H_B->>H_N: "validate_placement_and_path(pos, footprint)"
    H_N-->>H_B: "true (não bloqueia 100% das rotas ao CORE)"
    H_B->>H_E: "debit_scrap(peer_id, custo)"
    H_B->>MS: "spawn_structure(structure_id, pos, rot, owner_peer_id)"
    MS-->>C: "Replica instância DefenseStructureBase em todos os peers"
    H_B->>H_N: "mark_chunk_dirty(pos) -> rebake assíncrono"
    H_E-->>C: "RPC sync_wallet(peer_id, novo_saldo) + log de auditoria"
```

---

## 3. Organização de Pastas do Projeto

```text
projeto frontline/
├── .gitignore
├── project.godot                          # Config Godot 4.7, Jolt Physics, Input Map (KBM+Gamepad), Layers e Autoloads
├── docs/
│   ├── 00_auditoria_e_planejamento.md     # Auditoria da Etapa 0
│   ├── 01_gdd_v0.1.md                     # Histórico da Etapa 1
│   ├── 01_gdd_v0.2.md                     # GDD vigente consolidado
│   ├── 02_arquitetura_tecnica.md          # Este documento (Etapa 2)
│   └── CHANGELOG_DECISOES.md              # Registro vivo de decisões e pendências
├── src/
│   ├── main.tscn                          # Cena raiz de bootstrap (WorldRoot + UIRoot)
│   ├── main.gd                            # Gerenciador de estado raiz (Lobby <-> MatchWorld)
│   ├── core/                              # Autoloads globais de infraestrutura
│   │   ├── event_bus.gd                   # Sinais locais desacoplados para HUD, VFX e Áudio
│   │   ├── input_device_manager.gd        # Detecção em tempo real Teclado+Mouse vs. Gamepad
│   │   └── network_manager.gd             # Sessão ENet (Host/Client, até 4 peers, sinais de conexão)
│   ├── data/
│   │   ├── schemas/                       # Classes Resource (.gd) com tipagem estrita e valores # TBD
│   │   │   ├── stat_modifier_data.gd
│   │   │   ├── weapon_data.gd
│   │   │   ├── structure_data.gd
│   │   │   ├── enemy_data.gd
│   │   │   ├── card_data.gd
│   │   │   ├── equipment_data.gd
│   │   │   ├── wave_data.gd
│   │   │   └── map_data.gd
│   │   └── resources/                     # Futuros arquivos .tres de balanceamento (Etapas 3+)
│   │       ├── weapons/
│   │       ├── structures/
│   │       ├── enemies/
│   │       ├── cards/
│   │       ├── equipment/
│   │       ├── waves/
│   │       └── maps/
│   ├── systems/                           # Módulos independentes por domínio (Etapas 3+)
│   │   ├── player/                        # Controlador do soldado, movimento, dash, câmera individual, revive
│   │   ├── combat/                        # Saúde, escudo, dano autoritativo, projéteis, status elementais
│   │   ├── weapons/                       # Instâncias de armas, recarga, disparo e modificadores
│   │   ├── enemies/                       # Entidades inimigas por categoria e estados
│   │   ├── ai/                            # Avaliador de utilidade de alvos + steering/navegação
│   │   ├── building/                      # Pré-visualização local + validação anti-bloqueio no Host
│   │   ├── turrets/                       # Mira, disparo, sobrecarga, reparo e controle manual de torretas
│   │   ├── economy/                       # Carteiras individuais (peer_id -> sucatas) e auditoria
│   │   ├── roguelike/                     # Sorteio de 1 de 3 cartas, tags de sinergia e StatContainer
│   │   ├── loot/                          # Caches de sucatas/recursos no mapa extenso
│   │   ├── mission/                       # Máquina central CORE (Shield/Hull), fases e vitória/derrota
│   │   ├── waves/                         # Diretor de ondas e escalonamento para 1–4 jogadores
│   │   ├── multiplayer/                   # Coordenadores de replicação da partida e modo espectador
│   │   ├── ui/                            # HUD, prompts dinâmicos KBM/Gamepad, placar, cartas, pós-partida
│   │   ├── audio/                         # Gerenciador de SFX espaciais e alertas do CORE
│   │   └── save/                          # Persistência de configurações e meta-progressão horizontal
│   └── maps/                              # Cenas de mapas extensos, chunks de navegação e coberturas
├── assets/                                # Modelos 3D, materiais, texturas, shaders, VFX, áudio, fontes
└── tests/                                 # Cenas e scripts de validação funcional e multiplayer
```

---

## 4. Estrutura das Cenas Principais

### 4.1. `Main` (`res://src/main.tscn`)
```text
Main (Node) [main.gd]
├── WorldRoot (Node)        # Recebe Lobby3D ou MatchWorld em tempo de execução
└── UIRoot (CanvasLayer)    # Menus de título/lobby, overlay de conexão e telas modais
```

### 4.2. `MatchWorld` (Planejada para Etapa 3)
```text
MatchWorld (Node3D) [match_world.gd]
├── MapRoot (Node3D)                     # Cena do mapa extenso + coberturas + NavigationChunks
├── CoreMachine (StaticBody3D)           # Máquina central protegida (Shield + Hull)
├── PlayersContainer (Node3D)            # Alvo do PlayersSpawner
├── EnemiesContainer (Node3D)            # Alvo do EnemiesSpawner
├── StructuresContainer (Node3D)         # Alvo do StructuresSpawner
├── ProjectilesContainer (Node3D)        # Alvo do ProjectilesSpawner (quando aplicável)
├── LootContainer (Node3D)               # Alvo do LootSpawner
├── Spawners (Node)
│   ├── PlayersSpawner (MultiplayerSpawner)
│   ├── EnemiesSpawner (MultiplayerSpawner)
│   ├── StructuresSpawner (MultiplayerSpawner)
│   └── LootSpawner (MultiplayerSpawner)
├── MatchSystems (Node)                  # Lógica autoritativa (roda simulação no Host)
│   ├── MissionManager
│   ├── WaveDirector
│   ├── EconomyManager
│   ├── ScoreManager
│   ├── BuildingManager
│   ├── NavigationValidator
│   └── RoguelikeManager
└── HUDRoot (CanvasLayer)                # HUD do jogador local (desacoplado da simulação)
```

### 4.3. `PlayerSoldier` (Planejada para Etapa 3)
```text
PlayerSoldier (CharacterBody3D) [player_soldier.gd]
├── CollisionShape3D
├── VisualRig (Node3D)                   # Modelo, indicador de cor do jogador, lanterna/traços
├── HealthComponent (Node)               # Vida, estado ALIVE / DOWNED / DEAD_WAITING_ROUND
├── InputComponent (Node)                # Lê Input Map apenas se is_multiplayer_authority()
├── MovementComponent (Node)             # Movimento 8 direções, dash e rotação independente
├── WeaponHolder (Node3D)                # Arma ativa + ponto de disparo
├── EquipmentHolder (Node)               # 2 slots de equipamentos ativos (DEC-010)
├── StatContainer (Node)                 # Atributos resolvidos (base + cartas + tags)
├── InteractionDetector (Area3D)         # Detecta CORE, estruturas reparáveis, caches e aliados caídos
├── ReviveZone (Area3D)                  # Ativa somente quando estado == DOWNED
├── PlayerCameraRig (Node3D)             # Camera3D elevada individual (current = true só para autoridade)
└── MultiplayerSynchronizer              # Posição, rotação de mira, estado de vida e animação
```

### 4.4. `CoreMachine`, `EnemyBase` e `DefenseStructureBase` (Planejadas para Etapa 3)
- **`CoreMachine` (`StaticBody3D`):** `CoreHealthComponent` (`OUTPOST SHIELD` + `CORE HULL` sem regeneração passiva), `InteractionZone` (reparo manual), `ShieldDomeVisuals`, `CoreVisuals`, `MultiplayerSynchronizer`.
- **`EnemyBase` (`CharacterBody3D`):** `CollisionShape3D`, `NavigationAgent3D`, `TargetEvaluatorAI` (ativo somente no Host), `HealthComponent`, `CombatComponent`, `Visuals`, `MultiplayerSynchronizer`.
- **`DefenseStructureBase` (`StaticBody3D`):** `CollisionShape3D`, `StructureHealthComponent`, `NavigationObstacle3D`, `TargetAcquisition` (Host), `TurretController` (rotação/disparo/sobrecarga/controle manual), `InteractionZone` (reparo/upgrade/sobrecarga), `MultiplayerSynchronizer`.

---

## 5. Responsabilidade dos Scripts por Módulo

| Módulo | Autoridade Principal | Responsabilidade Central | Dependências Diretas |
| :--- | :--- | :--- | :--- |
| **`core`** | Local / Transversal | `EventBus` (sinais locais), `InputDeviceManager` (KBM/Gamepad), `NetworkManager` (`ENetMultiplayerPeer`). | Nenhuma de gameplay. |
| **`player`** | Cliente dono (input/mov) + Host (vida/estado) | Movimentação 8 direções, mira 360°, dash, câmera individual, máquina de estados (`ALIVE`/`DOWNED`/`DEAD_WAITING_ROUND`) e espectador. | `core`, `combat`, `weapons`, `roguelike`. |
| **`combat`** | Host | Cálculo autoritativo de dano, escudos, status elementais (`eletrico`, `fogo`, `gelo`), hitboxes e projéteis relevantes. | `core`, `data/schemas`. |
| **`weapons`** | Host (validação) + Local (feedback) | Execução de `WeaponData`, cadência, munição/calor, recarga e disparo por projétil/hitscan/cone. | `combat`, `roguelike`, `data/schemas`. |
| **`enemies`** | Host | Estado dos inimigos por categoria (Horda, Corredor, Brutamonte, Artilheiro, Suporte, Chefe), ataques e morte/drop. | `ai`, `combat`, `data/schemas`. |
| **`ai`** | Host | Avaliação ponderada de utilidade (CORE, jogadores, torretas, barreiras), contorno de obstáculos e ticks escalonados. | `enemies`, `mission`, `NavigationServer3D`. |
| **`building`** | Host (validação) + Local (preview) | Pré-visualização holográfica, verificação de colisão, débito em carteira individual e checagem anti-bloqueio (`DEC-011`). | `economy`, `turrets`, `data/schemas`. |
| **`turrets`** | Host | Aquisição de alvos, prioridade de alvo, reparo manual, sobrecarga temporária, upgrade e controle manual opcional. | `combat`, `building`, `data/schemas`. |
| **`economy`** | Host | Carteira individual por `peer_id`, pagamento por abate/assistência/reparo/onda, compras atômicas e log de auditoria. | `core`, `mission`. |
| **`roguelike`** | Host (sorteio/validação) | Pool de `CardData`, sorteio 1 de 3 simultâneo por jogador (`DEC-007`), raridades, tags de sinergia e `StatContainer`. | `core`, `data/schemas`. |
| **`loot`** | Host | Spawn e coleta de caches/recursos espalhados no mapa extenso. | `economy`, `core`. |
| **`mission`** | Host | Gerencia as 7 fases da partida, estado do CORE (`OUTPOST SHIELD` / `CORE HULL`), condições de vitória/derrota. | `core`, `waves`, `roguelike`. |
| **`waves`** | Host | Spawners distribuídos no mapa, composição de ondas (`WaveData`) e escalonamento para 1–4 jogadores. | `enemies`, `mission`, `data/schemas`. |
| **`multiplayer`** | Host / Peers | Spawning via `MultiplayerSpawner`, estado de prontidão (Ready), reconexão/desconexão limpa e modo espectador. | `core`, `player`, `mission`. |
| **`ui`** | Local (Cliente) | HUD superior, carteira individual, barra inferior adaptativa KBM/Gamepad, placar individual, escolha de cartas e tela final. | `core` (`EventBus`, `InputDeviceManager`). |
| **`audio` / `save`** | Local | SFX espaciais, alertas do CORE, preferências de áudio/controles e meta-progressão horizontal. | `core`. |

---

## 6. Comunicação entre Sistemas

1. **Intra-entidade (Filho $\rightarrow$ Pai):** Sinais diretos do nó componente para o nó raiz da entidade (ex.: `HealthComponent.died` $\rightarrow$ `PlayerSoldier`).
2. **Transversal Local (`EventBus`):** Sinais tipados para notificar `UI` e `Audio` sem acoplamento (ex.: `EventBus.core_health_updated`, `EventBus.wallet_updated`, `EventBus.player_state_changed`). **Regra:** O `EventBus` é estritamente local à instância; nunca dispara rede automaticamente.
3. **Rede (Host $\leftrightarrow$ Clientes):**
   - Estado contínuo (posição, rotação de mira, vida do CORE, fase): `MultiplayerSynchronizer`.
   - Eventos discretos importantes (solicitar construção, confirmar carta, pedido de disparo/reparo, alerta de chefe): `@rpc` validado no Host.
   - Criação/remoção de entidades (jogadores, inimigos, estruturas, caches): `MultiplayerSpawner`.

---

## 7. Modelo de Dados (`Resource`) e Sistema de Atributos

Todos os atributos de balanceamento ficam isolados em classes `Resource` dentro de `src/data/schemas/` (criadas nesta etapa com valores padrão neutros e comentários `# TBD`), permitindo criar variações `.tres` no Inspetor sem duplicar scripts.

### 7.1. Resolução Dinâmica de Atributos (`StatContainer`)
Quando cartas (`CardData`) ou sobrecargas modificam armas, jogadores ou torretas, o `StatContainer` calcula cada atributo em ordem determinística:

$$\text{ValorFinal} = (\text{Base} + \sum \text{Aditivos}) \times \left(1 + \sum \text{Percentuais}\right) \times \prod \text{Multiplicativos}$$

### 7.2. Sinergias por Tags
`WeaponData`, `StructureData` e `CardData` possuem `tags: Array[StringName]` (ex.: `&"eletrico"`, `&"gelo"`, `&"fogo"`, `&"perfuracao"`, `&"explosivo"`, `&"torreta"`). Quando uma carta exige pré-requisito ou aplica reação elemental, consulta apenas as tags ativas no `StatContainer` ou no componente de status do alvo, evitando `if/elif` específicos por nome de carta.

---

## 8. Arquitetura de Input Híbrida (Teclado+Mouse e Controle/Joystick — `DEC-010`)

O suporte a **Controle/Joystick** está integrado desde a camada `core` (`InputDeviceManager`) e no `[input]` do `project.godot`:

| Ação (`InputMap`) | Teclado + Mouse | Controle / Joystick | Comportamento |
| :--- | :--- | :--- | :--- |
| `move_*` (`left/right/up/down`) | `A`, `D`, `W`, `S` | Analógico Esquerdo (Eixo X/Y) | Vetor normalizado 2D (`Input.get_vector`) projetado no plano XZ da câmera. |
| `aim_*` (`left/right/up/down`) | Posição do Cursor (Raycast no plano Y do soldado) | Analógico Direito (Eixo X/Y) | Mouse aponta exatamente ao ponto no mundo; Gamepad orienta pelo vetor do analógico (deadzone `0.25`). |
| `fire` | Botão Esquerdo do Mouse | Gatilho Direito (`RT / R2`) | Disparo contínuo ou semiautomático conforme `WeaponData`. |
| `reload` | `R` | `X / Quadrado` (`JoyButton 2`) | Inicia recarga da arma ativa. |
| `dash` | `Espaço` | `A / Cruz` (`JoyButton 0`) | Esquiva na direção de movimento (ou da mira se parado). |
| `interact` | `E` | `Y / Triângulo` (`JoyButton 3`) | Reparo manual (CORE/estrutura), sobrecarga, revive ou coleta. |
| `equip_slot_1` / `equip_slot_2` | `Q` / `F` | `LB / L1` (`JoyButton 9`) / `RB / R1` (`JoyButton 10`) | Ativa equipamentos dos 2 slots (`DEC-010`). |
| `build_mode` | `B` | `D-Pad Cima` (`JoyButton 11`) | Alterna modo de pré-visualização de construção. |
| `structure_slot_1..4` | Teclas `1`, `2`, `3`, `4` | `D-Pad Esq/Dir/Baixo` + ciclo | Seleciona estrutura ativa para posicionamento. |
| `build_confirm` / `build_cancel` | Mouse Esq. / Mouse Dir. ou `Esc` | `A / Cruz` (`0`) / `B / Círculo` (`1`) | Confirma ou cancela construção no holograma. |
| `scoreboard` / `pause` | `Tab` / `Esc` | `Back/Select` (`4`) / `Start` (`6`) | Abre placar individual / menu de pausa. |

---

## 9. Mapa Extenso, Coberturas e Navegação Anti-Bloqueio (`DEC-011`)

Conforme a documentação oficial da Godot 4, `NavigationObstacle3D` atua apenas em **evasão local** (*avoidance*) e **não altera** os caminhos globais calculados por `NavigationServer3D.map_get_path()`. Para suportar mapas extensos com validação anti-bloqueio estrita (`DEC-011`) e alta performance:

1. **Grid Lógico de Conectividade no Host (`AStarGrid2D`):**
   - Cada mapa extenso possui uma projeção leve em `AStarGrid2D` sincronizada com os obstáculos fixos, os `SpawnPoint`s e a posição do `CORE`.
   - Ao receber `request_build_structure()`, o Host marca temporariamente as células do *footprint* da estrutura como sólidas e testa se **todos os pontos de spawn continuam tendo caminho válido até o CORE**. Se algum ficar isolado, a construção é recusada instantaneamente (`< 1 ms`) sem precisar reprocessar a malha 3D inteira.
2. **Chunks de `NavigationRegion3D`:**
   - O mapa extenso é dividido em quadrantes/chunks de `NavigationRegion3D` costurados automaticamente pelo `NavigationServer3D`.
   - Quando uma estrutura (como a Barreira Defensiva) é aprovada e instanciada, apenas o chunk afetado executa rebake em thread secundária (`bake_navigation_mesh(true)`), mantendo o framerate fluido.
3. **Camadas de Física 3D (`Physics Layers`) para Coberturas Reais:**
   - `1: world_static` (terreno, paredes intransponíveis)
   - `2: cover` (rochas, barricadas, veículos — bloqueiam projéteis e `RayCast3D` de linha de visão da IA sem prender o movimento livre do jogador)
   - `3: player`
   - `4: enemy`
   - `5: structure` (torretas, barreiras, CORE)
   - `6: projectile_ally` (colide com `world_static`, `cover`, `enemy`)
   - `7: projectile_enemy` (colide com `world_static`, `cover`, `player`, `structure`)
   - `8: interaction_zone` (áreas de reparo/revive/coleta, sem colisão física sólida)

---

## 10. Estratégia de Sincronização Multiplayer (1–4 Jogadores)

- **Topologia:** Listen Server (`Peer 1` = Host; `MAX_PLAYERS = 4` no `NetworkManager`).
- **Economia Individual Segura:** Todas as carteiras (`Dictionary[int, int]` no Host) só sofrem crédito/débito no servidor. Compras concorrentes são processadas sequencialmente no thread principal do Host antes de enviar `RPC` de confirmação ao dono.
- **Ciclo de Vida Modo Horda (`DEC-005`):**
  - `ALIVE` $\rightarrow$ vida chega a 0 $\rightarrow$ Host muda para `DOWNED` e inicia timer de sangramento (`TBD` s).
  - Aliado completa interação de revive dentro do tempo $\rightarrow$ volta a `ALIVE` com fração de vida (`TBD`%).
  - Timer expira $\rightarrow$ Host muda estado para `DEAD_WAITING_ROUND`; câmera local do jogador morto entra em modo espectador seguindo aliados vivos até a transição para a Fase 3 (Recompensas/Próximo Round), onde é revivido automaticamente no ponto de retorno do CORE.
- **Otimização de Banda para Hordas:**
  - IA e pathfinding rodam **apenas no Host** (clientes não instanciam cálculos de `TargetEvaluatorAI` nem `NavigationAgent3D` ativos).
  - `MultiplayerSynchronizer` de inimigos replica apenas posição, rotação Y e enum de estado de animação em taxa controlada (`TBD` Hz), evitando saturar UDP em ondas grandes.
