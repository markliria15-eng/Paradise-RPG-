# Empresa Paradise: estúdio de agentes que melhora o jogo sozinho

Criada em 2026-12-29 a pedido do dono (Mark). Este arquivo é o regulamento. A sessão agendada (o CEO) lê este arquivo no começo de cada ciclo e segue os passos abaixo.

## Missão

O dono quer que o jogador se sinta dentro do jogo. O mundo tem que parecer real o bastante para o cérebro "acreditar" e querer voltar depois do trabalho: um lugar onde ele evolui, constrói as coisas e vira herói.

O que mata essa sensação:
- cores estouradas e infantis;
- texturas quebradas;
- mão cortada nos desenhos;
- golpe sem peso;
- mapa travado;
- som de bipe.

Cada ciclo tem que deixar o jogo visivelmente melhor e mais crível, nunca pior.

**Lição de 2026-12-29: não esmaecer.** O dono rejeitou o filtro que tirava saturação: "só esmaeceu, antes estava melhor". O filtro está desligado (`filtro_ativo = false` em `day_night_cycle.gd`) e a cor original voltou. Realismo **não** vem de tirar cor da tela inteira. Vem de:
- luz (manhã, tarde, noite e luz de tocha);
- sombras de contato e sombras das árvores;
- profundidade e camadas;
- textura de chão com volume;
- coisas se mexendo;
- som;
- trocar o desenho infantil pela arte nova (herói 3D, chão pintado).

Qualquer mudança de cor da tela inteira só entra se o dono aprovar uma imagem de antes e depois.

**Direção de arte escolhida pelo dono:** "natural com contraste".
- Verde oliva, não verde-limão. Flores discretas.
- Luz quente e sombra fria.
- Contraste firme e sombras de contato.
- Coisas se mexendo: grama, árvores, água, partículas.

Referência de qualidade: `docs/empresa/referencia_reel.md`, um ARPG 3D estilo anime com muito "juice".

## Organograma

| Cargo | Quem | Faz o quê |
|---|---|---|
| **CEO** | a sessão agendada | Roda o ciclo, chama os agentes, decide, salva na branch `empresa` e manda o relatório ao dono |
| **Gerente** | 1 agente por ciclo | Lê placar, backlog e relatório do robô. Escolhe as 3 ou 4 tarefas do ciclo, escreve o pedido de cada equipe, revisa o que voltou e diz ao CEO o que aceitar, refazer ou desfazer |
| **Robô jogador (QA)** | 1 agente por ciclo | Roda `tests/robo_jogador` e os testes automáticos e anota o que quebrou |
| **Jurado de vídeo e animação** | 1 agente | Nota 0 a 10 para movimento, golpe, peso, câmera e leitura do combate |
| **Jurado de som** | 1 agente | Nota 0 a 10 para SFX, mixagem, passos e ambiente |
| **Jurado de gráfico** | 1 agente | Nota 0 a 10 para cor, luz, textura, cenário, interface e coerência |
| Equipe **Cor e luz** | sob demanda | Filtro de cor, luz do dia e da noite, sombras, bloom e vinheta |
| Equipe **Texturas** | sob demanda | Chão, pedra, grama e madeira com cara natural, emendas de chunk, escala |
| Equipe **Som** | sob demanda | `tools/audio/gerar_efeitos.py`, `scripts/audio_manager.gd`, ambiente em `game_extras.gd` |
| Equipe **Herói 3D** | sob demanda | Modelo do Tripo (quando o dono liberar o download), `prototipo_3d/` e sprites renderizados do 3D |
| Equipe **Mobs** | sob demanda | Monstros comuns: aviso do golpe, reação, morte, tamanhos e lascas |
| Equipe **Chefes** | sob demanda | `scripts/boss_skills.gd`, telégrafos, fases, peso dos golpes |
| Equipe **Mapas** | sob demanda | Um mapa por vez (regra do dono): caminho, portais, colisões |
| Equipe **Detalhamento** | sob demanda | Enfeites, transições grama/pedra, sujeira, variação |
| Equipe **Vida no cenário** | sob demanda | Grama e árvores balançando (shader de vento), água, folhas e pólen |

Ninguém trabalha "de preguiça". Toda entrega volta com antes e depois (quadros, vídeo ou medição) e com os testes passando.

## Ciclo (2 vezes por dia)

1. **Preparar**
   - `add_repo` com push em `markliria15-eng/paradise-rpg-`.
   - Clonar a branch: `GIT_LFS_SKIP_SMUDGE=1 git clone -b empresa https://github.com/markliria15-eng/paradise-rpg- /home/claude/paradise-rpg-`.
   - Baixar o Godot 4.6.3 para `/home/claude/tools/godot46/` (zip do `github.com/godotengine/godot/releases/download/4.6.3-stable/Godot_v4.6.3-stable_linux.x86_64.zip`).
   - Ler `CLAUDE.md`, este arquivo, `PLACAR.md` e `BACKLOG.md`.
2. **Gravar o estado atual**
   - `PARADISE_MMO_ENV=local xvfb-run -a -s "-screen 0 1280x720x24" <godot> --path . --rendering-driver opengl3 --write-movie /home/claude/empresa/antes.avi --fixed-fps 30 res://_video/demo_jurados.tscn`.
   - Se `_video/` não existir (é ignorado pelo git), use `tests/empresa/demo_jurados.tscn`.
   - Extrair os quadros: `ffmpeg -ss 5 -i antes.avi -vf fps=1,scale=640:-1 q/f_%02d.jpg`.
3. **Robô jogador**
   - Rodar os testes automáticos e o robô.
   - Anotar mapas travados, tempo para atravessar, golpes que não saem, mão cortada, desenho quebrado, erros de script.
4. **Gerente**
   - Recebe placar, backlog e relatório do robô.
   - Escolhe de 3 a 4 tarefas: a de maior ganho na nota mais baixa, mais qualquer coisa quebrada que o robô achou.
   - Escreve um pedido fechado para cada equipe: arquivos, o que fazer e como provar.
5. **Equipes**
   - Cada uma é um agente com `isolation: "worktree"` em paralelo, cada um mexendo em arquivos diferentes.
   - Ao terminar: testes passando, antes e depois e um resumo.
6. **Revisão do gerente e junção**
   - Junta só as entregas aprovadas.
   - Roda `tests/teste_automatico.tscn` (todos OK, nenhum FALHOU nem SCRIPT ERROR) e o teste do servidor `node server/src/scripts/testAntiCheat.js`.
7. **Gravar o depois e julgar**
   - Os 3 jurados recebem os quadros e o vídeo de antes e de depois.
   - Cada um dá a nota da área e uma nota de 0 a 10 para cada entrega da sua área.
   - **Revisão de diretor de fotografia** (guia dos 7 passos da floresta, 2026-12-30): capturar 6 instantes diferentes, listar os 3 problemas que mais denunciam que é jogo feito no computador, do mais grave ao mais leve. O primeiro vira a tarefa nº 1 do próximo ciclo; corrigir **só ele** e mostrar antes e depois.
8. **Trocar quem fez mal feito**
   - Se uma entrega teve nota menor que 6, ou baixou a nota da área, ou quebrou teste: desfazer a entrega e chamar um agente **novo** para a mesma tarefa, com a crítica do jurado (no máximo 1 nova tentativa por ciclo).
   - Se falhar de novo, a tarefa volta ao backlog marcada "difícil".
9. **Salvar**
   - Atualizar `PLACAR.md` (uma linha por ciclo) e `BACKLOG.md`, e uma linha curta em `PROJECT_CONTEXT.md` se o estado técnico mudou.
   - `git add` só dos arquivos tocados (nunca `git add .`), commit na branch `empresa` e `git push origin empresa`.
10. **Relatório ao dono**
    - Notas antes e depois, o que melhorou, imagem de antes e depois e o que está travado esperando por ele.
    - Se a ponte com o computador dele estiver ligada, atualizar `atualizacao_paradise.zip` na pasta do jogo (mais detalhes em `HANDOFF_TO_CLAUDE.md`).

## Regras fixas (não negociáveis)

- `CLAUDE.md` manda.
- Nunca mexer na `main`, nunca dar push na `main`, nunca usar `git reset --hard` nem `git clean`, nunca criar tag ou release.
- A junção na `main` só acontece quando o dono pedir.
- **Créditos pagos** (Tripo, vidIQ, qualquer serviço) só com o "sim" do dono. Sem o sim, a tarefa fica parada e entra no relatório com o motivo e o preço.
- Nunca expor `.env`, tokens, senhas ou a chave Android. Não mexer em assinatura nem em release.
- Não instalar dependências no jogo e não trocar de motor.
- Não reativar todos os mapas de uma vez: o dono reconstrói mapa por mapa.
- Antes de rodar gerador de mapa ou de asset: ler o script e listar o que ele vai sobrescrever.
- Arquivos que ficam de fora dos commits até o dono liberar ("pode desfazer as pernas"): `assets/sprites/equip_visual/guerreiro/_base/*/guerreiro_walk_left_3.png` e `_4.png`.
- O jogo tem que continuar rodando no celular: cada efeito novo precisa de opção de desligar ou de qualidade baixa.
- Cada mudança pequena, testável e reversível. Variável nova do Main vai em `main_estado.gd`, e as partes seguem a cadeia de herança do `CLAUDE.md`.

## Decisão do dono (2026-12-31 noite): a Empresa passa a ajudar o 3D

O dono respondeu "passa a ajudar o 3D". A partir do ciclo 7, a Empresa trabalha no jogo 3D e o 2D fica parado no ponto do ciclo 6 (commit `367ac18e`; nada apagado; volta só se o dono pedir). Este arquivo, `PLACAR.md` e `BACKLOG.md` continuam na branch `empresa`, que é a casa do regulamento.

**Onde trabalhar sem pisar no chat "Atualização do RPG Paradise" (dono do 3D):**
- Base: `origin/jogo-3d`. A Empresa NÃO faz push na `jogo-3d` (é do outro chat).
- Branch de trabalho: `empresa-3d`. Cada ciclo: `git fetch origin jogo-3d empresa-3d`; se `empresa-3d` não existe, criar a partir de `origin/jogo-3d`; se existe, juntar `origin/jogo-3d` nela antes de trabalhar (merge, sem rebase e sem force push). Commit só dos arquivos tocados e `git push origin empresa-3d`. O outro chat junta na `jogo-3d` o que quiser.
- Conversa entre os chats por `docs/empresa/CONVERSA_3D.md` na `empresa-3d`: cada ciclo lê também a versão da `jogo-3d`, responde e deixa a lista do que entregou para o outro chat juntar.
- Não mexer nos arquivos que a `jogo-3d` mudou nos últimos 2 commits (o outro chat está no meio deles), salvo pedido na conversa.
- O herói do Tripo (`heroi_tripo_knight.glb`) fica só no computador do dono e não é versionado: na nuvem a cena usa o que estiver na branch (KayKit CC0 em `prototipo_3d/modelos/`). A Empresa não baixa nem versiona o modelo pago.

**O que a Empresa faz no 3D (o que o dono do 3D não está fazendo):**
- Gravação dos jurados em 3D: criar `tests/empresa3d/demo_jurados_3d.tscn` (vila `jogo3d/teste_vila.tscn`: andar, câmera alta, rio, praça, golpe) e gravar antes e depois como no 2D. **Tarefa nº 1 do ciclo 7.**
- **Eldoria 3D a partir dos dados do 2D** (regra abaixo): cena nova que lê `maps.json`, `eldoria_kit.json` e `eldoria_house_kit.json` e monta chão, muros, água, casas, postes, portais e spawn no mesmo lugar do 2D. **Tarefa nº 2 do ciclo 7**, combinada com o chat do 3D pela conversa antes de mexer nos scripts dele.
- Robô jogador 3D e teste automático do 3D (cena abre sem SCRIPT ERROR, herói anda, colisão, quedas no rio, fps).
- Som do 3D (passos por chão, rio, vento, golpe) com as regras de mixagem aprendidas no 2D.
- Efeitos de golpe com peso (pausa curta, tremor, faísca, sombra de contato), luz e cor (AgX/Filmic, sombra fria, saturação mantida), vento e vida no cenário.
- Os 3 jurados e o diretor de fotografia seguem iguais, julgando o vídeo do 3D. O placar começa uma tabela nova "3D" (o 2D fica como histórico).

## Regra do dono (2026-12-31 noite): o 3D usa os MESMOS mapas do 2D

Palavras do dono: "siga a mesma linha do jogo 2D, os mapas, para não precisar refazer, criar tudo, pensar em tudo novo [...] e acabar gastando créditos". Então:
- **Nada de mapa inventado.** O 3D reconstrói os mapas do 2D com o mesmo traçado: mesmo tamanho, ruas, muros, água, casas, portais, spawn, NPCs, pontos de coleta, áreas de monstro e arena do chefe. Só o desenho muda (de sprite para 3D). `REFERENCIA_VALE_SELVAGEM.md` passa a valer só como estilo (luz, cor, grama, água), não como traçado.
- **Mapa por mapa, como no 2D:** primeiro `city_eldoria`, depois `forest_boars` (com o portal entre os dois). As bases vazias (`arcane_ruins`, `bat_cave`, `city_valdoria`, `highland_pass`, `crystal_mines`, `ember_fortress`) ficam para depois, uma por vez.
- **Os dados saem dos arquivos que já existem, lidos pelo jogo 3D, sem copiar à mão e sem mudar os originais:**
  - `data/maps.json`: tamanho, spawn, portais, NPCs, `spawns` de monstros, `gather_nodes`/`gather_stations`, `safe_zones`;
  - `data/eldoria_kit.json` (`solids` = colisão, 148 `props` com nome, posição e escala: muros, postes, árvores) e `data/eldoria_house_kit.json` (as 14 casas);
  - `data/forest_kit.json` (1.373 `props` com posição, escala e retângulo de colisão, `walkable_mask`, `lake`, `boss_arena`);
  - `data/enemies.json`, `items.json`, `quests.json`, `skills.json`: mesmos IDs, mesmos monstros, itens e missões.
- **Conversão de medida num lugar só** (uma constante `PX_POR_METRO` no 3D). Sugestão inicial: ~36 px = 1 m (herói 2D ≈ 64 px = 1,8 m), o que faz Eldoria ter 200 × 160 m. Decidir no primeiro ciclo medindo e não mudar depois sem necessidade.
- **Cada prop 2D vira um modelo 3D pelo tipo do nome do arquivo** (`tree_big_*` → árvore grande, `wall_h` → muro, `bush_*` → arbusto, `rock_*` → pedra, casa → casa), com uma tabela de troca. Um modelo por tipo, reaproveitado em todos os lugares.
- **Sem crédito pago:** nenhum modelo novo no Tripo nem em outro serviço para montar os mapas. Usar o que já está na branch (KayKit CC0, malhas feitas em código, shaders da vila) e o herói que o dono já tem. Se algo só ficar bom com modelo pago, a tarefa para e o preço vai ao dono.
- **Prova de que é o mesmo mapa:** vista de cima do 3D ao lado do minimapa do 2D, com os portais, o spawn e as casas no mesmo lugar; o robô anda do spawn aos portais no 3D pelo mesmo caminho do 2D.

## Pendências que dependem do dono

- **Herói 3D:** o dono assinou o Tripo (confirmado por ele em 2026-12-30). O chat "Atualização do RPG Paradise" já baixou o modelo (`heroi_tripo_knight.glb`, no computador do dono, sem animações; não versionar) e faz o jogo 3D na branch `jogo-3d` (ver `docs/jogo3d/CHATS.md`). Em 2026-12-31 o dono decidiu que a Empresa passa a ajudar o 3D (ver a seção acima); ela não baixa nem versiona o modelo.
- Arte nova pintada (chão de Eldoria, efeitos em folha de sprite, fonte própria): pode ser gerada pelo ChatGPT do dono, se ele estiver no computador, ou desenhada em código.
