# HANDOFF_TO_CLAUDE.md

Transferencia tecnica do Paradise RPG para Claude Code.

Data da auditoria: 2026-10-23.

## Referencia Git

- Repositorio: `git@github.com:markliria15-eng/Paradise-RPG-.git`.
- Branch: `main`.
- Commit base: `275ca459f9390c41b5c081738170e0444e3869e8` (`275ca45`).
- Assunto: `Publica Paradise RPG v0.1.16`.
- Primeiro commit da documentacao de transferencia: `6cbac2c` (`docs: add Claude Code technical handoff`).
- Upstream: `origin/main`.
- Divergencia no momento da auditoria: `0` ahead / `0` behind.
- Staging area: vazia.
- Estado do trabalho do aplicativo apos versionar os documentos: 124 arquivos modificados, 9 deletados e 794 nao rastreados.

**Atencao:** o commit base nao representa o jogo atual. Eldoria, Floresta, assets, scripts, dados e correcoes recentes estao no working tree local. Nao resetar, limpar ou trocar de branch sem preservar esse estado.

## Documentos de entrada

- `CLAUDE.md`: regras permanentes e comandos seguros.
- `PROJECT_CONTEXT.md`: memoria tecnica completa, arquitetura, contratos, mapas, riscos e historico.
- `HANDOFF_TO_CLAUDE.md`: snapshot operacional desta data.
- Nao havia `AGENTS.md` no repositorio durante a auditoria.

## Objetivo atual do produto

RPG 2D top-down em Godot 4 com modo offline jogavel e estrutura MMO parcial. O boot passa por launcher online/offline; o gameplay principal continua no cliente Godot, enquanto o backend Node/PostgreSQL cobre autenticacao, sessoes, movimento, chat, save parcial e modulos MMO.

## Estado funcional confirmado no codigo

### Cliente Godot

- Cena inicial: `client/scenes/mmo_launcher.tscn`.
- Cena principal: `scenes/main.tscn`.
- Autoloads: `MMOClient`, `PatchClient`, `ThemeManager`, `AudioManager`, `DayNightCycle`, `Atmosfera`, `Clima`, `Sistemico` (sistema sistemico, Bloco 1 em 2026-12-07: `docs/sistemico/PLANO.md`).
- Launcher oferece registro, login e abertura offline.
- Gameplay local possui player, inimigos, combate, habilidades, drops, inventario, equipamento, quests, loja, save, HUD, minimapa, chat e companions.
- Save local: `user://arcadia_realms_save.json`.
- Patch client baixa JSONs para `user://patches/data/`, que tem precedencia sobre `res://data/`.

### Mapas

- `city_eldoria`: ativo, seguro, 7200x5760, 9x9 chunks, 81 chunks, rio externo, muros, deck inferior, portal para Floresta, 14 casas separadas e 211 retangulos de colisao do kit.
- `forest_boars`: ativo, 5600x4480, 7x7 chunks, Guarda Doran, seis tipos de mob, coletaveis e portal para Eldoria.
- `world_reset`: alias/base de compatibilidade da Floresta.
- `arcane_ruins`, `bat_cave`, `city_valdoria`, `highland_pass`, `crystal_mines`: IDs preservados com bases vazias; nao reimplantar em lote.
- `ember_fortress` (Fortaleza de Cinzas): kit novo de 2026-11-19, entrada pelo portal norte do pantano (ver PROJECT_CONTEXT, historico 2026-11-19); lava animada (`chao_animado` do kit) desde 2026-11-22.
- `swamp_almas` (Pantano das Almas Perdidas): kit novo de 2026-11-18, entrada pelo portal leste de Valdoria, 4 inimigos + chefe Rei Afogado (ver PROJECT_CONTEXT, historico 2026-11-18). Chunks antigos de `pantano` apagados em 2026-11-17.

### Dados ativos

- 3 classes, 23 inimigos, 165 itens, 9 mapas, 2 quests, 88 receitas locais, 4 skills e 21 slots de equipamento.
- MMO: 6 conquistas, 63 receitas, 10 pets, 5 montarias, 1 definicao de profissoes e 1 temporada.
- Quests ativas no JSON: `furia_javalis` e `tutorial_forest`.
- `tutorial_forest` parece inacessivel para novos saves: nao esta em `BEGINNER_QUESTS` e nenhum NPC ativo referencia essa quest.

### Backend e banco

- Node.js 20+, Express, WebSocket e PostgreSQL.
- HTTP: health, download, patches, world status, registro e login.
- WebSocket: auth, movimento, save parcial, chat, PvP, boss, trade, guild, party, profissoes, crafting, pets, mounts, dungeons, ranks, mercado, VIP, conquistas e seasons.
- Schema com 30 tabelas em `database/schema.sql`.
- Persistencia online comprovada no contrato: level, XP, HP, mana, ouro, diamantes, mapa, posicao e quatro skills.
- Inventario, equipamento, quests e exploracao online nao estao comprovados ponta a ponta.

### Distribuicao

- Render: `render.yaml`, web service Node + PostgreSQL.
- GitHub Pages: publica `website/`.
- Android: preset em `export_presets.cfg`; CI de release por tag em `.github/workflows/release-android.yml`.
- `website/game/` e placeholder.

## Alteracoes locais relevantes ainda nao commitadas

- Reconstrucao de Eldoria e Floresta por chunks, minimapas, agua animada, casas, colisoes e geradores.
- Mudancas grandes em `scripts/main.gd` e `scripts/player.gd`.
- Correcao do fluxo offline e tratamento de erros HTTP em `client/scripts/mmo_client.gd` e `client/scripts/mmo_launcher.gd`.
- Dados atuais em `data/maps.json`, `data/quests.json`, `data/items.json` e copias de patch.
- Remocao local das cenas/scripts antigos `city_eldoria`, `arcane_ruins` e `bat_cave`; nenhuma referencia executavel restante foi encontrada.
- Assets novos de NPCs, players, mobs, harvest, mapas, casas e agua.
- 2026-11-22: lava viva na Fortaleza, Tita de Cristal refeita e icone proprio para todos os 210 itens (`assets/items/icones/`, `tools/itens_arte/`).
- 2026-11-22: zoom da camera escolhido pelo jogador (botoes +/- ao lado do mini mapa, roda do mouse, Configuracoes); Draco Jovem, javalis e 11 golpes especiais de mobs refeitos (ver PROJECT_CONTEXT).
- 2026-11-22: profissoes locais de verdade (coleta no mapa, alquimia, culinaria, nivel de Ferreiro na forja; `scripts/profissoes.gd`, `data/profissoes.json`). Saves antigos comecam todas no nivel 1, entao receitas raras da forja pedem subir Ferreiro.
- 2026-11-22: chance de criar por nivel, ranks das profissoes, encantamento +1..+10 com aura (Ferreiro 50), coletores melhoram drops raros; mercador com venda e limite ate o Ouro; mercado entre jogadores com preco recomendado pronto para o online (precisa rodar `npm run migrate` para criar `market_payouts`).
- 2026-11-22: versao Android 0.1.22 (export_presets), manifesto de patch regenerado e tag `v0.1.22` enviada para o CI publicar o APK na Release (o site baixa de releases/latest/download/Paradise-RPG.apk). Site (`website/`) refeito: video do jogo na abertura, trilha das 7 regioes, classes, profissoes/encantamento/mercado, novidades e passo a passo do download.
- 2026-11-22: joystick novo (flutuante, sem a zona morta do Input Map) e profissoes visiveis: animacao de trabalho do heroi nas 3 classes (machado, picareta, colher agachado, pilao, martelo), arvore tomba e cresce de novo, fogueira com espeto, bigorna nas cidades. Ainda nao enviado ao GitHub.
- 2026-11-22: cartao do item criado + chance em cada receita/forja; toda arvore do mapa cortavel; minerio so nas cavernas; Caverna Profunda maior (6400x4480, 3 saloes novos) e lago menor. Ainda nao enviado ao GitHub.
- 2026-11-23: mapas de caca maiores, um bloco por vez: Floresta 10400x8320, Ruinas 9600x7040, Pantano 8000x7040, Fortaleza 8000x7040 (Caverna 6400x4480 no dia anterior), com areas, mobs e pontos de coleta novos.
- 2026-11-23: mata da Floresta andavel (colisao so no pe das arvores, passa por tras) e ancora de Valdoria deitada com degrau. Tudo enviado ao GitHub com autorizacao do Mark ("pode subir tudo").

Use `git diff --numstat`, `git status --short` e revisao por pasta antes de decidir commits. Nao use `git add .`.

## Validacoes desta auditoria

| Verificacao | Resultado |
| --- | --- |
| Parse de JSONs | Aprovado: 39 arquivos |
| Sintaxe Node `server/src` | Aprovado: 40 arquivos com `node --check` |
| Manifesto de patch | Aprovado: 16 arquivos, tamanho e SHA-256 conferem |
| Referencias a cenas deletadas | Nenhuma referencia executavel encontrada |
| Suite automatizada | Ausente |
| Godot 4.6.3 headless | Aprovado apos scan de classes globais: boot curto do launcher sem erros de script |
| Godot 4.2.2 headless | Inconclusivo: editor iniciou, mas o scan foi abortado durante quit |
| PostgreSQL/backend local | Nao executado nesta auditoria |
| Render/login/WebSocket remoto | HTTP 503 confirmado novamente em 2026-10-26 |
| APK Android/dispositivo | Nao executado nesta auditoria |

Historico verificavel anterior: em 2026-09-12, cenas principais carregaram em Godot 4.2.2 e o fluxo offline abriu `scenes/main.tscn`; em 2026-10-05, a validacao registrada confirmou 14 casas, 211 colisoes, 81 chunks, 32 chunks de agua animada e vias/deck livres. Esses resultados sao historicos e devem ser repetidos antes de release.

## Riscos bloqueadores antes de publicar

1. **Segredo Android rastreado:** existe keystore de release versionado e configuracao sensivel no preset. Nao exibir valores. Remover do Git, rotacionar quando aplicavel e migrar a CI para secrets antes de nova publicacao.
2. **Estado nao reproduzivel:** 930 arquivos modificados/deletados/nao rastreados nao estao em `origin/main`. Publicar apenas os documentos nao transfere o projeto atual.
3. **Versao divergente:** HEAD/tag `v0.1.16`, preset local `0.1.21` e default manual antigo no workflow.
4. **Engine:** resolvido em 2026-11-15; `project.godot`, CI e atalhos usam Godot 4.6.3.
5. **Online nao confirmado:** ultimo teste registrado do Render retornou servico suspenso em 2026-09-12; estado atual desconhecido.
6. **Health acoplado ao DB:** Express so escuta depois de conectar ao PostgreSQL.
7. **Autoridade parcial:** servidor nao valida colisoes/portais e PvE continua majoritariamente no cliente.
8. **Boss em mapa vazio:** evento automatico cria boss em `arcane_ruins`, atualmente base vazia.
9. **Quest inacessivel:** `tutorial_forest` nao tem gatilho/NPC ativo.
10. **Sem testes:** features MMO avancadas existem no codigo, mas nao tem cobertura/end-to-end comprovado.

## Atualizacao de desenvolvimento PC (2026-10-26)

- Adicionados perfis `local`, `staging` e `production` em `client/config/`.
- `MMOClient` escolhe perfil por `PARADISE_MMO_ENV`; desktop usa `staging` e Android usa `production` por padrao.
- `PatchClient` reutiliza exatamente a configuracao selecionada pelo `MMOClient`.
- `tools/run_pc_online.bat`, `tools/run_pc_local.bat` e `tools/run_pc_production.bat` iniciam o Godot 4.6.3 com viewport mobile.
- Mouse passa a simular toque pelo `project.godot`.
- Smoke tests `local` e `staging` passaram; detalhes em `docs/teste-pc-mobile.md`.
- O backend Render continua indisponivel com HTTP 503; reativacao/redeploy e a proxima dependencia para testes online reais.
- A fase atual usa somente teste offline: `TESTAR_JOGO_OFFLINE.bat` pula o launcher e abre o gameplay sem login, patch ou backend. Esse fluxo passou no Godot 4.6.3.

## Decisoes anteriores que nao devem ser revertidas por acidente

- Boot pelo launcher, mantendo `scenes/main.tscn` como gameplay.
- Mapas gerados/carregados em runtime; cenas antigas de mapa foram substituidas localmente.
- Somente Eldoria e Floresta ficam ativas enquanto os demais mapas sao refeitos um por um.
- IDs antigos de mapa permanecem para compatibilidade com saves/backend.
- Casas de Eldoria ficam como sprites separados sobre base limpa, sem piso colado por cima das ruas e sem placas descritivas.
- Colisao das casas usa somente areas vermelhas dos guias; a parte superior permite passagem visual por tras.
- Dados patchados em `user://` prevalecem sobre dados empacotados.
- Save offline continua coexistindo com save online parcial.

## Tentativas/problemas anteriores registrados

- Uma iteracao de Eldoria colou piso ao redor das casas sobre ruas/base. Foi corrigida usando a base limpa e casas separadas; nao repetir essa composicao.
- Os mapas antigos foram esvaziados/deletados para evitar manter conteudo que o usuario quer reconstruir. Nomes, mobs e NPCs planejados foram preservados em `PROJECT_CONTEXT.md`.
- Em 2026-09-12, backend local nao subiu por falta de PostgreSQL e Docker nao estava no PATH; o Render retornava 503.
- Nesta auditoria, a primeira execucao 4.6.3 ocorreu antes do scan das classes globais e mostrou erros em cascata de tipos ausentes. O scan do editor corrigiu o cache e o boot seguinte passou. Em 4.2.2, o scan ainda encerra abortado; nao tratar esse resultado como erro confirmado de GDScript nem como teste aprovado.

## Proximos passos prioritarios

### P0 - Preservar e tornar reproduzivel

1. Fazer backup/snapshot do working tree inteiro antes de qualquer limpeza.
2. Revisar os 124 modificados, 9 deletados e 797 nao rastreados por grupos logicos.
3. Resolver o segredo Android antes de push publico.
4. Criar commits pequenos e tematicos para codigo/dados, mapas/assets, tooling e documentacao.
5. Atualizar este arquivo com os novos SHAs depois dos commits.

### P1 - Validar o estado atual

1. Concluir import do Godot e testar launcher offline.
2. Entrar em Floresta e Eldoria; testar spawn, portal, deck, rios, muros, casas, colisoes, minimapa e save/load.
3. Testar em Godot 4.2.2 e 4.6.3 para decidir a versao suportada.
4. Subir PostgreSQL, rodar migracao e testar health, register/login, WebSocket, movimento e save.
5. Reconfirmar Render apenas depois de revisar configuracao/segredos.

### P2 - Corrigir inconsistencias conhecidas

1. Tornar `tutorial_forest` acessivel ou remove-la temporariamente.
2. Desativar/mover o boss automatico de `arcane_ruins` enquanto o mapa estiver vazio.
3. Decidir versao Android e alinhar preset, workflow, tag e site.
4. Separar health/liveness da disponibilidade imediata do banco.
5. Adicionar validadores/testes minimos para JSON, auth, WebSocket e schema.

### P3 - Continuar conteudo

1. Escolher um unico mapa vazio.
2. Implantar base, colisao, portal, NPCs, mobs e quests somente desse mapa.
3. Validar fluxo completo antes de iniciar o mapa seguinte.

## Verificacao contra o codigo (2026-10-26)

Conferencia feita por leitura de arquivos, sem terminal: `git status`/`git diff`, Godot, PostgreSQL e Render nao foram executados nessa conferencia. As contagens de arquivos do Git acima seguem **nao reconfirmadas**.

Confirmado no codigo:

- `data/maps.json` tem 9 IDs; somente `city_eldoria` (0 NPCs, portal para a Floresta) e `forest_boars` (so o Guarda Doran) tem conteudo. `data/quests.json` tem so `furia_javalis` e `tutorial_forest`.
- `tutorial_forest` inacessivel: `BEGINNER_QUESTS` e `[]` em `scripts/main.gd` e o NPC da quest ("Arion, o Mestre de Classes") nao existe em nenhum mapa.
- Boss em mapa vazio: `server/src/managers/eventManager.js` cria o Rei Esqueleto em `arcane_ruins` a cada 20 minutos e anuncia o boss; o mapa e vazio e `safe: false`.
- `server/src/managers/mapManager.js` define PvP como `!safe`, entao os mapas vazios viram PvP.
- `ELDORIA_REBUILD_BASE_ONLY` continua `true` e a cena usa `EldoriaChunks9x9`; o 7x7 e so historico.
- `server/src/index.js` faz `pool.query("SELECT 1")` antes do `listen`: `/health` depende do banco.
- Contrato WebSocket: o cliente envia 21 tipos de mensagem, todos tratados por `wsGateway.js`; o gateway aceita 9 a mais (trade, guild, party e `boss_attack`) que o cliente nao envia.
- `project.godot` mantem `config/features` 4.2 e a cena inicial e o launcher; `client/config/mmo_client_config.json` esta com `online_enabled: true`.

Achados novos:

- **Loja inacessivel:** a unica chamada de `_show_shop()` fica no tratamento de NPC do tipo curandeira (`healer`) e Eldoria nao tem NPCs; pelo codigo nao ha caminho para a loja no jogo atual. Falta confirmar jogando.
- `scripts/main.gd` tem 7.132 linhas (os documentos citavam 7.075).
- `AGENTS.md` nao existe na raiz e `.agents/` esta vazia.

Proximas correcoes pequenas sugeridas, uma de cada vez e com autorizacao: (1) parar ou redirecionar o evento do boss; (2) decidir `tutorial_forest` e a loja (recolocar NPCs de Eldoria, a Curandeira primeiro); (3) desacoplar `/health` do banco.

## Publicacao dos documentos

Os tres documentos foram adicionados, commitados e enviados para `origin/main` apos autorizacao explicita. Nenhum arquivo de codigo, dados ou assets do working tree foi incluido nesse commit; nenhuma tag ou release foi criada.

Para revisar e preparar futuras atualizacoes somente da documentacao:

```powershell
git diff --no-index -- NUL PROJECT_CONTEXT.md
git diff --no-index -- NUL CLAUDE.md
git diff --no-index -- NUL HANDOFF_TO_CLAUDE.md
git add -- PROJECT_CONTEXT.md CLAUDE.md HANDOFF_TO_CLAUDE.md
git diff --cached --check
git diff --cached --stat
```

Commit sugerido para futuras atualizacoes, somente apos nova autorizacao:

```powershell
git commit -m "docs: add Claude Code technical handoff"
```

Push sugerido para futuras atualizacoes, somente apos nova autorizacao e depois de decidir como transferir o working tree real:

```powershell
git push origin main
```

Recomendacao: nao publicar os documentos isoladamente como se fossem um snapshot reproduzivel. Primeiro preservar/versionar as mudancas intencionais do jogo ou declarar claramente que Claude Code continuara na mesma maquina e no mesmo working tree.
