# Relatório de Auditoria e Planejamento — Etapa 0
**Projeto:** Frontline  
**Data:** 2026-11-29  
**Versão:** 0.1  
**Workspace Auditado:** `c:\Users\Jonatha\Desktop\projeto frontline`

---

## 1. Escopo e Estado Atual do Repositório / Workspace

A inspeção direta do diretório `c:\Users\Jonatha\Desktop\projeto frontline` confirmou que o workspace está **completamente vazio** (projeto *greenfield*).

| Item Verificado | Estado Atual | Observação |
| :--- | :--- | :--- |
| `project.godot` | Inexistente | Projeto Godot ainda não inicializado. |
| Cenas (`.tscn`) | Inexistentes | Nenhuma cena criada. |
| Scripts (`.gd` / `.cs`) | Inexistentes | Nenhum código implementado. |
| Recursos (`.tres` / `.res`) | Inexistentes | Nenhuma estrutura de dados configurável criada. |
| Assets (3D, áudio, UI) | Inexistentes | Nenhuma arte ou imagem de referência presente no diretório. |
| Controle de Versão (`.git`) | Inexistente | Repositório Git ainda não inicializado no workspace. |
| Dependências / Addons | Inexistentes | Nenhum plugin ou biblioteca de terceiros instalada. |

---

## 2. Auditoria de Ambiente e Engine

Foram verificadas as ferramentas instaladas no ambiente Windows local:

- **Sistema Operacional:** Windows.
- **Git:** Instalado e acessível (`C:\Program Files\Git\cmd\git.exe`).
- **Godot 4:** **Não localizada** no `PATH` do sistema nem nos diretórios padrão (`Program Files`, `Program Files (x86)`, `LocalAppData`, `Desktop`, `Downloads`, `Documents`, `C:\Godot`, `C:\Tools`, `Steam\steamapps\common`).
  - **Impacto:** A versão exata da Godot 4.x (ex.: 4.3, 4.4, etc.) ainda está indefinida (`TBD`). Conforme a **Regra 2 (Compatibilidade)**, nenhuma API específica deve ser assumida sem confirmar a versão exata da engine que será utilizada e consultar sua documentação oficial.
- **Imagem de Referência Visual (Seção 1.3 do Prompt Mestre):** **Ausente** na conversa e no workspace.
  - **Impacto:** O GDD v0.1 e o planejamento visual inicial baseiam-se estritamente na descrição textual das Seções 1.3 e 15 do Prompt Mestre até que a imagem seja fornecida ou o usuário confirme avançar apenas com a direção descritiva.

---

## 3. Sistemas Reaproveitáveis

Não existem sistemas, cenas ou scripts pré-existentes no workspace. Todo o projeto será concebido de forma modular desde a base na **Etapa 2 (Arquitetura e Estrutura do Projeto)**, evitando débitos técnicos legados.

---

## 4. Estrutura Inicial Recomendada (Visão de Alto Nível para a Etapa 2)

> [!NOTE]
> Esta estrutura representa a organização planejada para a **Etapa 2**. Nenhuma pasta executável da engine, `project.godot` ou script de gameplay foi criado nesta etapa, respeitando o bloqueio obrigatório das Etapas 0 e 1.

A arquitetura futura separará estritamente lógica de sistema, dados configuráveis (`Resource`), mapas e ativos visuais/sonoros:

```text
projeto frontline/
├── docs/                       # Documentação viva: auditoria, GDD, arquitetura e changelog de decisões
├── src/
│   ├── core/                   # Autoloads e serviços transversais (rede, barramento de eventos, áudio, save, config)
│   ├── systems/                # Módulos independentes por domínio de gameplay:
│   │   ├── player/             # Controlador de soldado, movimentação, dash e interação
│   │   ├── combat/             # Sistema de dano, hitboxes, status elementais e projéteis
│   │   ├── weapons/            # Lógica modular de armas e modos de disparo
│   │   ├── enemies/            # Entidades inimigas, categorias e estados
│   │   ├── ai/                 # Avaliação de alvos, navegação 3D e comportamento tático
│   │   ├── building/           # Pré-visualização, validação de grade/rota e construção
│   │   ├── turrets/            # Lógica de torretas, miras, reparo, sobrecarga e controle manual
│   │   ├── economy/            # Banco de sucatas, transações, recompensas e log de auditoria
│   │   ├── roguelike/          # Pool de cartas, sorteio, raridades e aplicação de sinergias
│   │   ├── loot/               # Coletáveis no cenário e feedback de recompensas
│   │   ├── mission/            # Ciclo de fases da partida, CORE (escudo/casco) e vitória/derrota
│   │   ├── waves/              # Diretor de ondas, escalonamento por nº de jogadores e spawns
│   │   ├── multiplayer/        # Topologia host/cliente, autoridade, spawners e sincronização
│   │   └── ui/                 # HUD, barra de construção, placar, seleção de cartas e telas finais
│   └── data/                   # Arquivos .tres configuráveis (armas, inimigos, estruturas, cartas, ondas, mapas)
├── src/maps/                   # Cenas de mapas, blocos de cobertura e malhas de navegação
├── assets/                     # Modelos 3D, materiais, texturas, shaders, VFX, áudio e fontes
└── tests/                      # Cenas e scripts dedicados a testes funcionais e validação multiplayer
```

---

## 5. Matriz de Riscos Técnicos

| ID | Risco Técnico | Probabilidade | Impacto | Estratégia de Mitigação |
| :--- | :--- | :---: | :---: | :--- |
| **R1** | **Multiplayer adicionado tarde ou acoplado à lógica local**, gerando dessincronização e reescrita em massa. | Alta | Crítico | Tratar multiplayer como requisito base desde a Etapa 2 e validar 1–4 jogadores com **Host Autoritativo** já no Vertical Slice (Etapa 3). |
| **R2** | **Conflito entre mapa grande e câmera cooperativa** para 4 jogadores espalhados pelo cenário. | Alta | Alto | Definir explicitamente o modelo de câmera (`DEC-002`): priorizar câmera individual por cliente no multiplayer online/LAN; validar legibilidade em mapa amplo antes da Etapa 3. |
| **R3** | **Bloqueio total de rotas / exploits de pathfinding** por posicionamento de barreiras e torretas. | Média | Alto | Validar conectividade mínima do `NavigationRegion3D` antes de confirmar qualquer construção (`DEC-011`) e dar aos *Brutamontes* prioridade para destruir bloqueios. |
| **R4** | **Gargalos de performance** com dezenas/centenas de inimigos, projéteis, IA de avaliação de alvos e replicação em rede. | Média | Alto | Escalonar ticks de avaliação da IA, manter dados enxutos de replicação, medir com profiler antes de otimizar e aplicar *object pooling* apenas onde validado por testes. |
| **R5** | **Indefinição da versão exata da Godot 4 e renderer**, causando uso de APIs incompatíveis ou recursos gráficos inadequados. | Média | Médio | Congelar a versão da Godot 4 e o renderer (`DEC-001`) antes de iniciar a Etapa 2, consultando sempre a documentação oficial da versão escolhida. |
| **R6** | **Explosão de escopo (feature creep)** ao tentar implementar muitas armas, cartas e inimigos cedo demais. | Alta | Alto | Cumprir rigorosamente o recorte mínimo do Vertical Slice (Etapa 3): 1 mapa, 1 CORE, 1 arma, 1 inimigo, 1 torreta, provando diversão e rede antes de expandir. |
| **R7** | **Desequilíbrio entre competição individual e cooperação** (farming artificial de pontos ou desperdício de sucatas). | Média | Médio | Vincular pontuação a dano/contribuição real com travas anti-farming; manter log transparente de entradas/despesas na economia compartilhada (`DEC-003`). |
| **R8** | **Ausência da imagem de referência visual**, podendo gerar divergência estética de câmera, escala ou HUD. | Média | Médio | Registrar a pendência em `DEC-012`; usar descrição textual do prompt como base provisória e solicitar a imagem ao usuário antes do refinamento visual. |

---

## 6. Decisões Pendentes Identificadas na Auditoria

As decisões técnicas e de Game Design que precisam de validação do usuário antes de avançar para a arquitetura detalhada (Etapa 2) e implementação estão catalogadas de **`DEC-001` a `DEC-012`** no documento [CHANGELOG_DECISOES.md](file:///c:/Users/Jonatha/Desktop/projeto%20frontline/docs/CHANGELOG_DECISOES.md) e detalhadas com suas recomendações e impactos no [01_gdd_v0.1.md](file:///c:/Users/Jonatha/Desktop/projeto%20frontline/docs/01_gdd_v0.1.md).

Resumo das pendências críticas de ambiente/etapa inicial:
1. **`DEC-001`**: Versão exata da Godot 4.x instalada/desejada pelo usuário e perfil de renderização.
2. **`DEC-002`**: Modelo prioritário de câmera e sessão cooperativa (Online/LAN com câmera individual por jogador vs. co-op local).
3. **`DEC-003`**: Modelo econômico (Economia compartilhada vs. individual vs. híbrida).
4. **`DEC-006`**: Topologia de rede inicial (Host Autoritativo / Listen Server vs. Servidor Dedicado).
5. **`DEC-012`**: Envio da imagem de referência visual citada na Seção 1.3 ou confirmação para seguir com a base textual.
