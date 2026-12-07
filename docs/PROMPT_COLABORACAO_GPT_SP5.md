# Prompt Completo — Subprojeto `SP5` (Áudio Imersivo & Feedback Sensorial)

Copie e cole o bloco abaixo no ChatGPT para executar o **`SP5`** (`SP5.1` e `SP5.2`), uma micro-fase por vez, partindo do estado **pós-`SP4.3` / `Etapa 43` / `DEC-052` / `T61`**.

---

```text
Você vai atuar como engenheiro e designer técnico sênior parceiro no **Projeto Frontline**, assumindo a execução completa do **Subprojeto `SP5` — Áudio Imersivo & Feedback Sensorial (`SP5.1` e `SP5.2`)**.

## 1. Ambiente, Estado do Projeto & Sincronização Inicial
- **Engine:** Godot **4.7.2 Stable** (GDScript tipado, **Forward+**, **Jolt Physics**).
- **CLI Windows:** `C:\Users\Jonatha\Tools\Godot_4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe`
- **Gênero & Rede:** Co-op PC 1–4 jogadores, **Host Autoritativo** (`ENetMultiplayerPeer`), Shooter Tático + Tower Defense + Roguelike.
- **Câmera Dual:** Isométrica 3D ↔ FPS (`[F5]` PC / `[VIEW + L3]` Xbox), paridade 100% PC/Xbox, textos em **PT-BR**.
- **Estado confirmado:** `SP1`–`SP4` concluídos até **`Etapa 43` / `DEC-052` / `T61`** (armas e miras, mapas e mobilidade, torretas/CORE, críticos/IA/balanceamento).
- **Primeira checagem obrigatória:** leia `docs/CHANGELOG_DECISOES.md` (próximo deve ser `Etapa 44` / `DEC-053`) e `tests/multiplayer_test_runner.gd` (próximo teste `T62`). Use sempre o próximo número sequencial real do repositório.

## 2. Estado Atual do Áudio (confirmado no código)
- `src/core/audio_manager.gd` (autoload): `MIX_RATE = 22050`, pools `POOL_2D_SIZE = 16` / `POOL_3D_SIZE = 16`, `play_sfx()`, `play_sfx_3d()`, `play_music()` com crossfade, `get_required_sfx_ids()`, `_load_sfx()`, `_connect_bus_events()`, `_synth_tone()`, `_synth_chime()`, `_resolve_assault_fire_playback()` (alterna tiro único / rajada do M4 por intervalo ≤ 220 ms) e `AudioStreamPlayer3D` com `unit_size = 12.0` / `max_distance = 55.0`.
- Gravações reais em `assets/audio/weapons/`: `weapon_assault.wav`, `weapon_assault_auto.wav`, `weapon_plasma.wav`, `weapon_grenade.wav`, `weapon_sniper.wav`, `reload_mag_out.wav`, `reload_mag_in.wav`, `reload_bolt_rack.wav`, `reload_plasma_cell.wav`, `reload_drum_spin.wav`.
- Música em `assets/audio/music/`: `menu_frontline.ogg`, `combat_tactical.ogg`, `boss_suspense.mp3`.
- **Lacunas conhecidas:** ids como `&"hit"` e `&"explosion"` e vários SFX de UI/mundo ainda são sintetizados (`_synth_tone` / `_synth_chime`); não há passos por superfície, clique de pente vazio, som de impacto por material, casquilhos caindo, nem música ligada à pressão da onda/CORE.

## 3. Arquivos do Escopo `SP5`
- `src/core/audio_manager.gd` (dono principal), `assets/audio/**`.
- Pontos de disparo de som (alterar apenas para chamar o `AudioManager`): `src/systems/player/player_soldier.gd` (passos, pulo, dash, pente vazio), `src/systems/player/fps_viewmodel_rig.gd` (casquilhos), `src/systems/combat/projectile.gd` e `hit_spark_vfx.gd` (impactos), `src/systems/turrets/*` (disparos de torreta), `src/systems/mission/core_machine.gd` e `src/systems/waves/wave_director.gd` (pressão musical), `src/core/event_bus.gd`.
- Menu: `src/systems/ui/options_panel.gd` (volumes Master/SFX/Música já existentes) e `src/core/save_manager.gd`.
- **Fora do escopo:** mapas/shaders (`SP2`), balanceamento (`SP4.3`), geometria de armas e miras. Não altere números de dano, cadência ou economia.

## 4. Regras Inegociáveis
1. **Headless seguro:** o `AudioManager` retorna cedo em `--headless`; toda lógica nova deve respeitar isso, e os testes `--headless` devem validar apenas dados e funções puras (ids, mapeamento, seleção de som, curvas de mixagem).
2. **Host Autoritativo:** eventos que afetam o jogo continuam decididos pelo Host; o áudio é apresentação local. Sons de outros jogadores/inimigos usam `play_sfx_3d()` com posição real; sons do próprio jogador usam `play_sfx()` sem latência.
3. **Zero latência perceptível em disparos:** preserve a sincronia atômica disparo/flash/som da `DEC-041` e a alternância tiro único/rajada do M4.
4. **Licenças:** só use áudio CC0/CC-BY com crédito em `assets/CREDITS_CC0.md`, ou síntese procedural original. Nunca inclua material de licença desconhecida. Gravações enviadas pelo usuário têm prioridade sobre sintetizadas.
5. **Mixagem legível:** nenhuma camada nova pode mascarar tiro do jogador, aviso de dano, alarme do CORE ou alerta de chefe. Respeite `master_volume_linear`, `sfx_volume_linear`, `music_volume_linear` e `is_muted`.
6. **Pools sem roubo de voz:** controle prioridade e limites por categoria (passos, impactos, casquilhos) para não esgotar `POOL_2D_SIZE`/`POOL_3D_SIZE`.
7. **Paridade PC/Xbox, PT-BR, tipagem estrita e zero lógica duplicada.**

---

## 5. Plano Detalhado

### Micro-Fase `SP5.1` — Paisagem Sonora & Superfícies (`Etapa 44` / `DEC-053` / `T62`)
1. **Passos por superfície:** identificar o material sob o jogador (metal, concreto, rocha/terra, água rasa, grade/passarela, madeira/floresta) via camada de colisão, grupo ou metadado nos pisos criados pelos mapas; tocar passos distintos em andar, correr (sprint), agachar (mais baixo), pulo e aterrissagem. Aplicar o mesmo para aliados em 3D. Respeitar cadência ligada à velocidade real e à estamina.
2. **Clique de pente vazio:** som de gatilho seco quando o jogador tenta atirar sem munição (sem iniciar recarga automática duplicada), cobrindo as 4 armas.
3. **Impacto de projétil por material:** variar o som e as faíscas ao acertar metal, concreto, rocha, terra, vidro/escudo do CORE e carne/quitina dos inimigos; manter hit marker sonoro e o som de crítico do `SP4.1` distintos e audíveis.
4. **Casquilhos caindo:** som curto de latão ao tocar o chão (M41/Assalto e Sniper), com limite de instâncias e variação de pitch.
5. **Substituir sons sintetizados fracos** de maior impacto (explosão, hit, dash, UI principal) por gravações CC0 de qualidade (com créditos) ou síntese em camadas, sem alterar ids públicos.

### Micro-Fase `SP5.2` — Mixagem Espacial 3D & Música Dinâmica (`Etapa 45` / `DEC-054` / `T63`)
1. **Percepção 360° em FPS:** calibrar `AudioStreamPlayer3D` (atenuação, `unit_size`, `max_distance`, filtro de abafamento por oclusão simples via raycast contra mundo/cobertura) para que inimigos, torretas e explosões sejam localizáveis, inclusive atrás do jogador; garantir que a câmera FPS e a isométrica ouçam relativas à câmera ativa.
2. **Sons de inimigos por classe:** passos/chiados/ataques e avisos distintos para Horda, Corredor, Brutamonte, Artilheiro, Suporte e Colosso, com direção legível e prioridade para ameaças próximas.
3. **Música dinâmica por pressão:** ligar intensidade (volume de camadas, troca entre `menu`, `combat` e `boss` com crossfade já existente) a sinais reais: onda ativa vs preparação, quantidade de inimigos vivos, integridade do CORE (`CoreState`), chefe presente e fim de partida. Evitar trocas bruscas (histerese e tempo mínimo por faixa).
4. **Equilíbrio final:** curva de ducking (música abaixa durante alarmes do CORE, aviso de chefe e explosões grandes) e revisão dos volumes relativos de armas, torretas, inimigos, UI e música; manter os controles de volume existentes funcionando.

---

## 6. Protocolo Obrigatório de Entrega (cada micro-fase)
1. **Changelog:** nova Etapa e `DEC-0xx` sequenciais em `docs/CHANGELOG_DECISOES.md`, e créditos em `assets/CREDITS_CC0.md` para qualquer áudio novo.
2. **Testes:** próximo `Txx` em `tests/multiplayer_test_runner.gd` cobrindo seleção de superfície, mapeamento de ids, limites de pool, prioridades, curvas de música/ducking e carregamento de todos os arquivos novos (duração mínima, taxa de amostragem e ausência de silêncio inicial excessivo). Como o áudio não toca em `--headless`, valide por dados e funções puras.
3. **Verificações reais, reportando saída completa:**
   - `--headless --path . --import` (`exit 0`, `STDERR` limpo)
   - `--path . res://tests/multiplayer_test_runner.tscn -- --role=solo` (`SOLO_UI_TEST_PASSED`, sem `--headless`)
   - `--path . res://tests/multiplayer_test_runner.tscn -- --role=showcase` (sem regressão visual)
   - Suíte multiplayer 4 instâncias (`--headless`): 1 host + 3 clientes `--idx=1..3` na mesma porta (`HOST_ALL_TESTS_PASSED`, `CLIENT_1..3_ALL_TESTS_PASSED`, `STDERR` limpo).
4. **Limite honesto:** você não consegue ouvir o resultado. Diga explicitamente o que foi verificado por teste e o que depende de escuta humana (volume relativo, timbre, sensação dos passos), e peça meu feedback auditivo antes de dar a micro-fase como definitivamente fechada.
5. **Ritmo:** antes de editar, inspecione `audio_manager.gd`, `player_soldier.gd`, `event_bus.gd` e o changelog, e apresente primeiro o plano objetivo da micro-fase `SP5.1` para minha aprovação.
```
