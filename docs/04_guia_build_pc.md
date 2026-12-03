# Guia de Build PC Windows, Multiplayer e Substituição de Assets — Projeto Frontline

**Versão:** 0.7 (Etapa 7)  
**Engine:** Godot **4.7.2 Stable** (`Forward Plus` + `Jolt Physics`)

---

## 1. Gerar Executável PC Windows (`ProjetoFrontline.exe`)

O projeto já inclui a configuração [export_presets.cfg](file:///c:/Users/Jonatha/Desktop/projeto%20frontline/export_presets.cfg) (`Windows Desktop x86_64`, `.pck` embutido) e o script automatizado [build_windows.ps1](file:///c:/Users/Jonatha/Desktop/projeto%20frontline/scripts/build_windows.ps1):

1. **Instalar Export Templates 4.7.2 (primeira vez):**
   - Abra a Godot 4.7.2 (`C:\Users\Jonatha\Tools\Godot_4.7.2-stable\Godot_v4.7.2-stable_win64.exe`).
   - Vá em **Editor -> Manage Export Templates -> Download and Install** (ou extraia os templates em `%APPDATA%\Godot\export_templates\4.7.2.stable`).
2. **Gerar o `.exe`:**
   - Pelo terminal na raiz do projeto:
     ```powershell
     powershell -ExecutionPolicy Bypass -File scripts/build_windows.ps1
     ```
   - O executável será gerado em `builds/ProjetoFrontline.exe` pronto para distribuição.

---

## 2. Jogar Solo ou Multiplayer Cooperativo (1–4 Jogadores)

- **Solo:** abra o jogo, digite sua identificação, escolha o mapa (**Posto Avançado Alfa** ou **Cânion de Suprimentos**) e clique em **JOGAR SOLO**.
- **LAN / Online (Host + até 3 Amigos):**
  - **Host (Jogador 1):** informe seu nome, escolha o mapa, clique em **CRIAR SALA (HOST)** (porta padrão **`UDP 7777`**). Quando os aliados entrarem no esquadrão, clique em **INICIAR MISSÃO (HOST)**.
  - **Clientes (Jogadores 2–4):** informem o IP do Host (ex.: `127.0.0.1` local, IP da LAN ou túnel VPN/Hamachi/Radmin) e porta `7777`, depois cliquem em **ENTRAR NA SALA**.
- **Firewall Windows / Roteador:** caso jogue pela internet sem túnel VPN, libere a porta **`UDP 7777`** no Firewall do Host e faça *port forwarding* no roteador.

---

## 3. Persistência e Progressão Local (`SaveManager`)

- Arquivo salvo automaticamente em `%APPDATA%\Godot\app_userdata\Projeto Frontline\frontline_profile.json`.
- Armazena: nome do jogador, volume/mudo, tela cheia (`F11`), partidas jogadas, vitórias, abates, estruturas construídas, recorde individual, **XP de Comando** e **Patente (Nv 1 a 10)**.

---

## 4. Drop-In de Modelos 3D Externos (`.glb`)

Conforme [03_estudo_assets_3d.md](file:///c:/Users/Jonatha/Desktop/projeto%20frontline/docs/03_estudo_assets_3d.md), o `AssetSwapHelper` carrega automaticamente qualquer arquivo `.glb` colocado nos caminhos abaixo (sem alterar código ou rede):

| Entidade | Caminho `.glb` esperado |
| :--- | :--- |
| **Soldado** | `res://assets/models/characters/soldier_frontline.glb` |
| **Inimigos** | `res://assets/models/enemies/enemy_horde.glb`, `enemy_runner.glb`, `enemy_brute.glb`, `enemy_artillery.glb`, `enemy_boss.glb` |
| **Estruturas** | `res://assets/models/structures/auto_turret.glb`, `cannon_turret.glb`, `freeze_turret.glb`, `defense_barrier.glb` |
