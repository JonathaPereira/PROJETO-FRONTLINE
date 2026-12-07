# Prompt de Handoff e Colaboração — Projeto Frontline (SP2 Completo: `SP2.1` → `SP2.4`)

Copie e cole o bloco abaixo diretamente no ChatGPT para alinhá-lo ao projeto, às **4 subdivisões completas do `SP2`** (`SP2.1`, `SP2.2`, `SP2.3` e `SP2.4`), à resolução dos atalhos no teclado e ao protocolo obrigatório de validação.

---

```text
Você vai atuar como engenheiro e designer técnico sênior parceiro no **Projeto Frontline**, assumindo a execução completa do **Subprojeto `SP2` — Cenários, Arquitetura das Fases, Materiais PBR & Mobilidade Tática (`SP2.1` a `SP2.4`)**, em paralelo coordenado com outro agente (Antigravity) sob minha supervisão. Antes de propor ou editar qualquer arquivo, leia com atenção o estado atual, os subprojetos concluídos, as regras inegociáveis e todas as 4 subdivisões do `SP2`.

## 1. Visão Geral do Projeto e Ambiente
- **Engine:** Godot **4.7.2 Stable** (GDScript tipado, renderer **Forward+**, física **Jolt Physics**, MSAA 4x).
- **Binário CLI Windows:** `C:\Users\Jonatha\Tools\Godot_4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe`
- **Gênero:** Co-op PC para 1–4 jogadores (Host Autoritativo via `ENetMultiplayerPeer` + `MultiplayerSpawner` + `MultiplayerSynchronizer`), mistura de **Shooter Tático + Tower Defense + Roguelike**.
- **Modos de Câmera e Controle:** Alternância em tempo real entre **Isométrica 3D Oblíqua** e **FPS (1ª Pessoa)** (`[F5]` PC / `[VIEW + L3]` Xbox), com **paridade 100% entre Teclado+Mouse e Controle Xbox** (`OptionsPanel` e HUD adaptativos).
- **Direção Visual Oficial:** Híbrido Árido/Vulcânico Militar PBR Realista + Fortaleza Industrial Noturna (referências e decisões em `docs/CHANGELOG_DECISOES.md`, `DEC-001` até `DEC-041`).

## 2. O Que Já Foi Concluído (Estado Atual: Pós-SP1.3 / Etapa 32)
Todas as fases de fundação, mockup isométrico (`M1`–`M6`), modo FPS (`F1`–`F6`) e todo o **Subprojeto 1 (`SP1`: Armas, Lunetas, Recarga e Balística)** já estão implementados e validados até o teste **`T49`**:
- **`SP1.1` + `SP1.1b`:** Armas PBR chanfradas com acabamento CNC smooth e micro-knurl (`Assalto M41`, `Rifle de Plasma`, `Lança-Granadas 40mm`, `Sniper Railgun`), alinhamento exato no esquadro entre trilho Picatinny e óticas (`OPTIC_AXIS_Y = 0.122`), luneta da Sniper 100% oca/transparente com visor *Mil-Dot* e **zoom variável `4.0x–12.0x`**.
- **`SP1.2`:** Coreografia realista de recarga em 4 etapas no `FPSViewmodelRig` (`MAG_OUT`, `MAG_FETCH`, `MAG_IN`, `BOLT_RACK` + basculamento de tambor) com IK dinâmico do antebraço/luva esquerda e 5 sons mecânicos em camadas no `AudioManager`.
- **`SP1.3`:** Origem balística corrigida para sair da **boca real do cano** (projeção analítica e por viewport em FPS + `muzzle_point` em 3ª pessoa com raycast anti-clipping em paredes), recorte dinâmico do traçante para nunca invadir o peito/câmera no spawn, e disparo/flash/coice/áudio em camadas (`_synth_gunshot_layered`) sincronizados atomicamente em `MatchWorld._spawn_projectile_rpc`.

## 3. Mapa Rápido dos Arquivos Principais
- `docs/CHANGELOG_DECISOES.md` — fonte da verdade do histórico (Etapas 0–32) e decisões (`DEC-001` a `DEC-041`).
- `src/systems/maps/outpost_alpha.gd` e `outpost_alpha.tscn` — arena principal (`Outpost Alpha`), Fortaleza Octogonal sobre platô 3D, abismo vulcânico, variantes dos 5 biomas (`outpost_alpha`, `coastal_rig`, `dense_forest`, `canyon_depot`, `lava_caldera`) e `NavigationValidator`.
- `src/data/resources/maps/` — configurações `.tres` dos 5 biomas (`map_outpost_alpha.tres`, `map_canyon_depot.tres`, `map_coastal_rig.tres`, `map_dense_forest.tres`, `map_lava_caldera.tres`).
- `assets/shaders/` (`desert_terrain.gdshader`, `forest_terrain.gdshader`, `energy_shield.gdshader`, `hazard_metal.gdshader`).
- `project.godot` — mapa de ações de entrada (`fire`, `reload`, `dash`, `interact`, `equip_slot_1`, `equip_slot_2`, `build_mode`, `structure_slot_1..4`, `toggle_manual_turret`, `weapon_next`, `weapon_prev`, etc.).
- `src/systems/player/player_input_state.gd`, `player_soldier.gd` — input replicado, locomoção, câmera FPS/Isométrica, gravidade e combate.
- `src/systems/building/building_manager.gd` — construção e atalhos de torretas/barreiras.
- `src/systems/ui/hud_ui.gd` — HUD minimalista vidro fumê (incluindo barras de estado do jogador e dicas de comando PC/Xbox).
- `tests/multiplayer_test_runner.gd` — suíte automatizada (`--role=solo`, `--role=showcase` em Vulkan `Forward+`, e bateria multiplayer de 4 instâncias `--role=host` / `--role=client --idx=1..3`, testes `T1`–`T49`).

## 4. Regras Inegociáveis do Projeto
1. **Zero flicker / zero `OmniLight3D` piscante:** nunca adicione `OmniLight3D` dinâmica ou estroboscópica em projéteis, explosões, lava, postes, atmosfera ou flashes (`DEC-025`). Use emissivo controlado + bloom/Glow e iluminação estável.
2. **Host Autoritativo:** dano, estamina, economia, física autoritativa de movimento/pulo/agachamento, spawn e estado da partida pertencem ao Host (Peer 1). Clients enviam input via `PlayerInputState` e recebem estado sincronizado.
3. **Navegação e Anti-Bloqueio (`DEC-011`):** qualquer cobertura, deck, passadiço ou obstáculo novo no mapa deve respeitar colisores reais e passar na validação de caminhos (`AStarGrid2D` / `NavigationRegion3D`) entre spawns e o `CoreMachine`.
4. **Legibilidade Dual (Isométrica + FPS):** cenários e assets precisam funcionar bem tanto vistos de cima (`fov=42°` oblíqua/orbital) quanto em close-up FPS a 1–4 metros (`near=0.08`, micro-normais PBR, sem z-fighting e sem objetos tapando câmera ou visão da torreta).
5. **Paridade PC / Xbox & Idioma PT-BR:** textos da UI e Menu de Pausa em PT-BR; qualquer mecânica ou atalho novo (`Sprint`, `Pulo`, `Agachar`, `Troca Direta de Armas`) deve funcionar tanto em Teclado+Mouse quanto em Controle Xbox.
6. **Tipagem estrita e código limpo:** sem duplicação de lógica; preserve comentários/docstrings existentes fora do seu escopo.

## 5. Divisão de Escopo no `SP2` (Evitar Conflitos com o `SP3`)
- **Nas fases `SP2.1`, `SP2.2` e `SP2.3`:** você é o dono dos arquivos `src/systems/maps/outpost_alpha.gd`, `outpost_alpha.tscn`, `src/data/resources/maps/`, `assets/shaders/desert_terrain.gdshader`, `assets/shaders/forest_terrain.gdshader` e `assets/shaders/hazard_metal.gdshader`.
- **Na fase `SP2.4`:** você também está autorizado a editar `project.godot`, `src/systems/player/player_input_state.gd`, `src/systems/player/player_soldier.gd`, `src/systems/building/building_manager.gd` (apenas para ajustar os atalhos de construção ao liberar `1–4` e `C`) e `src/systems/ui/hud_ui.gd` (barra de estamina e dicas de teclas/pausa).
- **Fora do escopo do `SP2` (reservado para o `SP3`):** não altere `fps_viewmodel_*`, `audio_manager.gd` (salvo eventual som simples se estritamente necessário), `src/systems/turrets/*` ou `core_machine.gd`.

---

## 6. Detalhamento Completo das 4 Subdivisões do `SP2` (Executar 1 Micro-Fase por Vez)

### Micro-Fase `SP2.1` — Fortaleza Alfa (`Outpost Alpha`) Nível Mockup+
1. **Arquitetura & Coberturas Táticas em Múltiplos Níveis:** enriquecer a Fortaleza Octogonal e anéis táticos com dutos industriais, passadiços/coberturas reais em altura de peito (ideais para usar junto com o agachamento futuro do `SP2.4`) e flancos estratégicos sem bloquear linhas de tiro das torretas nem violar o `NavigationValidator`.
2. **Piso, Desgaste e Micro-Detalhe PBR (Close-Up FPS + Isométrica):** melhorar transição entre concreto armado, placas metálicas gradeadas, marcas táticas desgastadas, juntas de dilatação e relevo rochoso sem *z-fighting* e sem brilho plástico.
3. **Iluminação Crepuscular & Atmosfera Vulcan-Industrial:** calibrar contraste de luz/sombra, refletores da fortaleza, poeira/brasas sutis de ambiente e recorte de silhueta dos penhascos 360° **sem introduzir nenhum `OmniLight3D` piscante**.

### Micro-Fase `SP2.2` — Complexidade, Verticalidade & Clima dos Outros 4 Biomas
Expandir identidade tática, verticalidade jogável (em Isométrica e FPS) e atmosfera dos demais 4 biomas além de *Outpost Alpha*:
1. ***Cânion de Suprimentos* (`canyon_depot`):** refinar os 4 decks de 1º andar (`y = 2.6m`), rampas e as 2 passarelas aéreas (`SkybridgeWest`/`East`) mantendo folga do Colosso (`> 3.6m`), adicionando coberturas de contêineres/tubulações nos decks elevados, caixas de suprimento estratégicas e névoa de poeira árida quente.
2. ***Estação Oceânica* (`coastal_rig`):** reforçar identidade offshore industrial (decks metálicos, guarda-corpos marítimos, dutos/tanques e plataformas acima da lâmina d'água rasa orgânica com penalidade `-18%` de velocidade), reflexo úmido coerente e neblina marinha fria.
3. ***Floresta Densa* (`dense_forest`):** enriquecer clareiras táticas, ruínas/bunkers avançados integrados ao terreno multi-camada (`forest_terrain.gdshader`), troncos/rochas cobertas de musgo servindo de cobertura real, copas filtrando luz solar e partículas leves de esporos/folhagem.
4. ***Caldeira Vulcânica* (`lava_caldera`):** ampliar arquitetura basáltica com passarelas elevadas seguras sobre fissuras orgânicas de magma (`HazardZone` 18 DPS), contrafortes de contenção térmica, fuligem/brasas ascendentes leves e alto contraste ciano-da-tecnologia vs âmbar-da-lava **zero `OmniLight3D` piscante**.
- **Obrigatório:** validar todos os biomas no `NavigationValidator` para garantir 0 caminhos bloqueados.

### Micro-Fase `SP2.3` — Materiais PBR & Acabamento de Ambiente (Close-Up FPS + Isométrica)
1. **Micro-Texturas & Normal Maps de Curta Distância (1–4m FPS):** aprimorar `desert_terrain.gdshader`, `forest_terrain.gdshader`, `hazard_metal.gdshader` e superfícies da fortaleza com variação de escala próxima (para o piso/pedra não parecer liso ou borrado em 1ª pessoa) sem gerar *aliasing*/ruído cintilante na câmera Isométrica.
2. **Transições Orgânicas de Bordas:** suavizar junções entre placas de metal, concreto, terra/areia, água rasa e fissuras de lava (eliminando quinas retas artificiais e qualquer *z-fighting*).
3. **Contraste Luz/Sombra & Leitura em Combate Intenso:** calibrar *roughness*, AO/concavidade e *glow*/exposição para que projéteis dourados/ciano, inimigos em quitina obsidiana PBR e torres `MK.I–MK.V` se destaquem com nitidez mesmo durante ondas densas com explosões.

### Micro-Fase `SP2.4` — Mobilidade Tática Avançada & Atalhos Padrão FPS *(Fim do SP2)*
Implementar movimentação tática moderna com paridade PC/Xbox e replicação autoritativa no Host:
1. **Corrida (*Sprint*) com Estamina Limitada:**
   - Correr (`Shift` no PC / `L3` pressionado no Xbox) aumenta a velocidade acima do andar padrão (`MOVE_SPEED`), com leve resposta de FOV / animação de corrida mais intensa / *head-bob* respeitando a opção de conforto (`fps_head_bob_enabled`).
   - **Estamina limitada** (ex.: `0.0 → 100.0` autoritativa no Host): consome continuamente enquanto corre em *sprint*, impede *sprint* ao zerar, e **recarrega automaticamente ao andar normalmente ou ficar parado** (com breve *delay* pós-exaustão para ter peso tático).
   - Exibir barra discreta de estamina no HUD (somente visível ou destacada quando gasta/recarregando para manter o HUD limpo estilo mockup).
2. **Pulo Real (`Espaço` padrão no PC / `[A]` no Xbox):**
   - Criar ação `jump` vinculada a **`Espaço` (`physical_keycode = 32`) como padrão** no PC.
   - Impulso vertical real usando a gravidade 3D do `PlayerSoldier` (`CharacterBody3D`), checagem de chão (`is_on_floor()`) com pequeno *coyote time* (ex.: `0.10s`), permitindo saltar sobre obstáculos baixos, degraus e desníveis das fases do `SP2`.
3. **Agachar (`C` padrão no PC / `[B]` ou `[R3]` no Xbox):**
   - Criar ação `crouch` vinculada à tecla **`C` (`physical_keycode = 67`) como padrão** no PC.
   - Reduzir suavemente a altura da `FPS_EYE_HEIGHT` (ex.: `1.68m → 1.12m`) e ajustar o colisor do `PlayerSoldier` + animação da cápsula/visual em 3ª pessoa; checar espaço livre acima da cabeça antes de levantar; ajustar velocidade para ritmo furtivo/tático e conceder pequena melhoria de estabilidade/dispersão em *ADS*.
4. **Troca Direta de Armas pelas Teclas `1`, `2`, `3` e `4` (acima do `QWER`):**
   - Criar ações `weapon_slot_1`, `weapon_slot_2`, `weapon_slot_3` e `weapon_slot_4` vinculadas às teclas **`1`, `2`, `3`, `4` (`keycodes 49..52`)**, selecionando diretamente: `1` = Fuzil de Assalto M41, `2` = Rifle de Plasma, `3` = Lança-Granadas, `4` = Sniper Railgun (mantendo `Scroll` / `weapon_next` / `weapon_prev` funcionando no mouse e no controle Xbox).
5. **Resolução Obrigatória de Conflitos de Teclas em `project.godot` (Crítico!):**
   No `project.godot` atual existem 3 conflitos exatos que você **deve** resolver de forma limpa e intuitiva sem quebrar testes nem o Controle Xbox:
   - **`Espaço` (`keycode 32`)** hoje está em `dash`: mova `dash` no PC para **`Left Alt` (`physical_keycode = 4194328`)** (ou `Alt` + mantenha `dash` no controle compatível — se o Xbox usar `[A]` para pular, mova o `dash` no controle em FPS/Iso ou documente claramente no Menu de Pausa sem deixar colisão entre Pulo e Dash!). Libere `Espaço` **exclusivamente para `jump`**.
   - **`C` (`keycode 67`)** hoje está em `toggle_manual_turret`: mova `toggle_manual_turret` no PC para **`G` (`physical_keycode = 71`)** (mantendo segurar `[X]` no Xbox intacto), liberando `C` **exclusivamente para `crouch`**.
   - **`1, 2, 3, 4` (`keycodes 49..52`)** hoje estão em `structure_slot_1..4`: defina no `BuildingManager` que: fora do Modo Construção, `1..4` acionam **`weapon_slot_1..4`**; e no Modo Construção (`[B]`), mantenha atalhos dedicados para estruturas (`5, 6, 7, 8` ou `1..4` apenas quando `is_build_mode_active == true` com retorno automático ao sair do modo construção — documente de forma inequívoca e mantenha o `D-Pad` do Xbox intacto).
   - **Atualizar UI & Guias:** atualizar `hud_ui.gd` (dicas de comando embaixo, barra discreta de Estamina e indicação de `1–4` armas) e a aba `COMANDOS` do Menu de Pausa para refletir fielmente os novos atalhos PC e Xbox!

---

## 7. Protocolo Obrigatório de Entrega e Validação (ao final de cada micro-fase: `SP2.1`, `SP2.2`, `SP2.3`, `SP2.4`)
Toda micro-fase sua só é considerada concluída após cumprir os 4 passos abaixo:
1. **Changelog:** registrar nova Etapa sequencial (a partir da `Etapa 33`) e nova `DEC-0xx` (a partir da `DEC-042`) em `docs/CHANGELOG_DECISOES.md`.
2. **Testes Automatizados + Showcase:** adicionar o próximo teste sequencial em `tests/multiplayer_test_runner.gd` (`T50` para `SP2.1`, `T51` para `SP2.2`, `T52` para `SP2.3`, `T53` para `SP2.4`) + capturas `--role=showcase` dedicadas aos ângulos alterados (Isométrica + Close-Up FPS + estado de agachar/sprint no `SP2.4`).
3. **Rodar e relatar a saída real de todas as verificações:**
   - Importação: `--headless --path . --import` (`exit 0`)
   - Solo UI/Forward+: `--path . res://tests/multiplayer_test_runner.tscn -- --role=solo` (`SOLO_UI_TEST_PASSED`, **sem** `--headless`, `STDERR` limpo)
   - Showcase Visual Vulkan `Forward+`: `--path . res://tests/multiplayer_test_runner.tscn -- --role=showcase` (abrir e inspecionar as imagens geradas para garantir zero bugs visuais/clipping/flicker)
   - Suíte Multiplayer 4 instâncias (`--headless`): 1 `--role=host` + 3 `--role=client --idx=1..3` na mesma porta, garantindo `HOST_ALL_TESTS_PASSED`, `CLIENT_1..3_ALL_TESTS_PASSED` e `STDERR` limpo.
4. **Início imediato:** inspecione `src/systems/maps/outpost_alpha.gd`, `assets/shaders/desert_terrain.gdshader`, `project.godot` e `docs/CHANGELOG_DECISOES.md`, e apresente primeiro seu **plano objetivo do `SP2.1`** para eu aprovar antes de editar em massa.
```
