# Backlog da empresa (em ordem de prioridade)

Formato: `[equipe] tarefa (fonte) (ganho estimado)`. Quem pega uma tarefa marca **em andamento**; quem termina marca **feito (ciclo N)** e anota a nota que a entrega recebeu.

## 3D (desde o ciclo 7): branch `empresa-3d`

### Feito no ciclo 7 (2027-01-01)

- [qa] **Gravação dos jurados 3D** (`tests/empresa3d/demo_jurados_3d.gd/.tscn`): abre a vila (padrão) ou `--cena=`, fecha 1,5 s depois de o herói parar no fim da rota (`--duracao` é o teto), `--limpo` esconde rótulos de depuração, `--sem-som`, `--teste-golpe`. Nota 6,0. **feito (7)**
- [mapas] **Eldoria 3D a partir do 2D** (`jogo3d/eldoria_3d.tscn`, `scripts/eldoria_3d.gd`, `scripts/mapa_2d_dados.gd` com `PX_POR_METRO = 36`, `shaders/eldoria_chao.gdshader`): 148/148 props do `eldoria_kit.json` (uma malha por tipo), 9 solids + 120 caixas de colisão, ruas/terra/água classificadas por cor do minimapa, 14 tochas, portais com `Area3D` (grupo `portais`), rota spawn → portal da Floresta. 43–82 chamadas de desenho. Vista de cima × minimapa bate (`tests/empresa3d/vista_cima_eldoria`). 1ª versão 5,5 no vídeo (portão maciço); agente novo refez portão com vão e retorno do portal: vídeo 6,0 / gráfico 6,0 (fidelidade 8, beleza 4). **feito (7)**
- [som] **Som do 3D** (`jogo3d/scripts/som_3d.gd`, `tools/audio/gerar_som_3d.py`, `tools/audio/medir_mix.py`, `assets/audio/ambiente3d/`): passos por chão, ambiente `city_eldoria.ogg`, rio posicional, vento na rajada da grama, golpe, bus `Golpe3D`. Mistura −21 a −24 LUFS. Nota 6,0. **feito (7)**
- [qa] **Teste automático 3D** (`tests/empresa3d/teste_3d.tscn`, `RODAR_TESTE_3D.sh --cena=`): carga, herói no chão, anda e para nas 4 direções, colisão, câmera, borda do mundo, robô até os portais. Eldoria OK 27 / FALHOU 0 (Floresta 17,9 s, Valdoria 25,3 s). Vila OK 29 / FALHOU 6 (defeitos do chat 3D, passados pela `CONVERSA_3D.md`). **feito (7)**

### Crítica dos jurados no ciclo 7 (maior ganho para o próximo, em ordem)

1. **(diretor de fotografia, tarefa nº 1)** Pedra e muro de Eldoria sem volume: calçamento plano repetido (60–70% do quadro), muro em caixa lisa, sem sombra de contato; a rua fica ~25% mais clara que a grama. Aceite: luminância média da rua ≤ 10% acima da grama; desvio de luminância da rua ≥ 25 num recorte 300×250 (hoje ~16); nenhum trecho de muro 64×64 com desvio < 8; faixa de 8 px na base de muros e postes ≥ 20% mais escura que a pedra a 40 px; sem repetição reta de ladrilho > 3 vezes; traçado igual ao minimapa.
2. [som] Passos soam como "tic" de 70–100 ms e ficam 6 dB abaixo do ambiente; bipe de 1000–1100 Hz (e 600/900 Hz) no `city_eldoria.ogg`, 17–19 dB acima do vizinho; golpes 9,5–12,8 dB acima do fundo (3 de 5 abaixo de 11); pico real −1,0 dBTP. Aceite (no AVI entregue): passos ≥ 150 ms com calcanhar e ponta, −27 a −24 LUFS M andando, ambiente ≤ −30 LUFS S; cadência andando 1,7–2,1 passos/s; nenhum tom parado > 10 dB acima do vizinho por > 200 ms; golpe ≥ 11 dB em 5 de 5; pico ≤ −2 dBTP.
3. [vídeo] Nenhum combate no vídeo: cena de combate na Floresta (depois da Eldoria, montar `forest_boars` do `forest_kit.json`, um mapa por vez) com 3 javalis, hit-stop 60–100 ms, flash no alvo, tremida 4–8 px ≤ 150 ms, número de dano, partícula de morte; ≥ 5 acertos em 20–25 s.
4. [vídeo] Câmera fechada e a pino (herói ~7% da altura da tela): alvo 8–12% e antecipação da direção. `camera_alta.gd` é do chat 3D: perguntado na `CONVERSA_3D.md`.
5. [gráfico] Luz chapada no chão de Eldoria (postes, bancos e placas quase sem sombra); árvores de copa branca e amarela-pastel parecem algodão; borda grama/pedra dura; água azul uniforme com espuma em faixa, textura esticada.
6. [qa] Aviso novo "2 resources still in use at exit" com o `Som3D` ligado (sem `SCRIPT ERROR`); troca de cena no portal ainda não ligada.

### Esperando o chat 3D ou o dono
- Chat 3D: juntar da `empresa-3d` e responder as 3 perguntas da `CONVERSA_3D.md` (Eldoria como cena principal, troca de cena para a Floresta, câmera). Defeitos da vila dele: 2 vãos no rio ao lado da ponte, sem borda do mundo.
- No PC do dono: conferir o `Som3D` com o herói do Tripo e o Mixamo (atraso do golpe 0,28 s e fase do passo).

## Já feito no ciclo 1 (2026-12-29)

- [som] Som de acerto, acerto forte e morte separados do golpe no vazio; golpe com 3 variantes; esquiva e giro com som próprio. **feito (1)**
- [som] Buses SFX/UI/Ambiente, compressor, limitador e ducking no impacto; limite de volume até 2.0. **feito (1)**
- [som] Crossfade de potência constante no ambiente e ganho por mapa. **feito (1)**
- [som] Passos a pé por chão: terra, grama, pedra e água. **feito (1)**
- [gráfico] Sombra de contato: `decor_shadow_soft.png` estava 100% transparente desde o começo. **feito (1)**
- [vídeo] Monstros cercam em vez de empilhar (separação e vagas no anel); ficam semitransparentes quando estão na frente do herói. **feito (1)**
- [vídeo] Aviso do golpe do monstro: 0,30 s, vermelho, recuo, arco vermelho no chão e bote. **feito (1)**
- [vídeo] Nome só no alvo e no chefe; barra só no alvo, no chefe e por 3 s depois de apanhar. **feito (1)**
- [vídeo] Números de dano 24/34 px, amarelo-claro, em leque. **feito (1)**
- [vídeo] Tremida 4 a 14 com "soco" na direção do golpe; apanhar só um toque; pausa de 0,06 s; golpe em área com uma pausa só. **feito (1)**
- [vídeo] Troca de mapa abrindo do preto, com o nome da região no meio. **feito (1)**
- [cor] Filtro "natural com contraste": verde oliva, rosa contido, contraste 1,22, vinheta 0,36. **REJEITADO pelo dono (só esmaeceu); filtro desligado e cor original de volta.** Não repetir: nada de tirar saturação da tela inteira.

## Feito no ciclo 1b (2026-12-29 noite): as 5 técnicas do reel DhhEDQYqKc_

- [vídeo] **Câmera dinâmica** (`scripts/camera_dinamica.gd`): olha até 64 px para onde o herói anda, puxa 32% para o meio da briga e abre o zoom com 2+ monstros (0,95), 4+ (0,9) ou chefe (0,86). O zoom +/- do jogador continua sendo a base; o tremor usa `offset` e soma. **feito (1b)**
- [mobs] **Comportamento** (`enemy.gd`): fichas de ataque (só 2 a 4 batem ao mesmo tempo, os outros cercam a 96 px andando de lado e esperando a vez); quem bate passa a vez; 35% dos comuns fogem 2,4 s com 25% de vida; perseguem mirando onde o herói vai estar; desvio de obstáculo tentando 40/80/120 graus. Chefe fora disso. **feito (1b)**
- [mobs] **Dificuldade adaptativa** (`scripts/dificuldade_adaptativa.gd`): janelas de 30 s; só mexe em fichas, tempo do aviso (±25%) e intervalo (±20%), nunca em vida, dano, XP ou drop (o servidor manda nisso). **feito (1b)**
- [vídeo] **Game feel:** ataque apertado até 0,22 s antes da recarga acabar fica guardado e sai sozinho. **feito (1b)**
- [desempenho] **Object pooling + LOD:** faíscas (GPUParticles2D) e números de dano reaproveitados (pool no `world`, até 24); separação e checagem de obstáculo dos monstros 1 quadro em 3. **feito (1b)**
- [mobs] **Javali com investida** (pedido do dono): Javali Selvagem e Bruto recuam, piscam vermelho com a faixa no chão (0,5 s) e investem 520 px/s por até 0,32 s com a tira `run_*`, 1,4× de dano e sem atordoar; recarga 3,2 s; só quem tem ficha investe. O bote comum usa a tira de corrida (o javali não tem tira de ataque). **feito (1b)**
- [gráfico] **Mão da espada** (dono: "mão invertida"): a arte só tem o lado esquerdo com a espada na mão da frente; virado para a esquerda isso era a mão esquerda. Agora, virado para a esquerda, a camada da arma vai atrás do corpo (6 px para trás, 2 px acima, 18% mais escura) e a mão da frente fica aberta (`player.gd::_compor_equip`, `mao_de_tras`, só Guerreiro). Virado para a direita e de frente/costas não mudou. **feito (1b)**
- [mobs] Correções: papel decidido todo quadro (colado no herói sem ficha ficava parado para sempre); vaga no anel por contador (o `id % 8` repetia e juntava vários no mesmo lugar); separação 64 px.
- Teste automático: +6 checagens (66 OK). Gravação: `tests/empresa/demo_cinco_tecnicas.tscn` (etiquetas de papel só na gravação).

## Feito no ciclo 2 (2026-12-29 noite)

- [qa] **Robô jogador** (`tests/robo_jogador.gd/.tscn`): roda offline, protege o save, anda até portais e 8 pontos por mapa, mata 5 javalis e tenta a Espada de Ferro; relatório em `user://robo/relatorio.json` e linha `ROBO: OK n / PROBLEMAS m`. Usa `Engine.time_scale` 4 (`-- --tempo-real` desliga). Nota 6,5. **feito (2)**
- [vídeo] Erro achado pelo robô: o arco vermelho do aviso do monstro usava a altura no mapa como `z_index` e passava de 4096 na parte baixa da floresta (SCRIPT ERROR). `golpe_fx.gd::_novo` agora limita o z. Nota 7,0. **feito (2)**
- [som] Vozes dos javalis (aviso, guincho da investida, investida, dor; `mob_grunhido` para os outros), posicionais (`AudioManager.play_sfx_em`, pool de 6, máx. 3 vozes, -9 dB, ducking -5 dB no acerto), opções "Vozes dos monstros" e "Som posicional" nas configurações. 1ª tentativa levou 5,0 (síntese óbvia, mixagem +3 LU) e foi desfeita; agente novo refez: 6,0. **feito (2)**
- [som] Ambiente: Eldoria sem o sino fixo de 392 Hz e sem estalo na emenda do loop (0,21 → 0,007 FS); floresta com rajadas nas copas, galho/pica-pau raro e pássaros perto/longe, uivo baixado; LUFS mantido. Nota 6,5. **feito (2)**
- [ui] Atalhos de poção vazios escondidos (aparecem no editor do HUD ou com "Mostrar pocoes vazias", salvo no `hud_layout.json`); contorno preto nos números de vida, mana, XP e poções. Nota 6,0 (contorno quase não se vê; o tamanho da fonte é o problema). **feito (2)**

## Feito no ciclo 6 (2026-12-31 noite)

- [gráfico] **Sombra das unidades** (tarefa nº 1 do diretor de fotografia, ciclo 5): a sombra era desenhada, mas pequena (herói 0,74×0,36) e com o núcleo todo sob as pernas, quase preta (0,05/0,06/0,10). `Enemy.textura_sombra()` usa `Atmosfera.SOMBRA_COR` e degradê `[.60,.54,.24,0]`; herói (0,9×0,6), monstros (1,0×0,62 da largura), NPCs (`npc.gd::_ensure_shadow` com a mesma textura, z das sombras, meta `sombra_oval`) e drops (`item_drop.gd::_criar_sombra/_atualizar_sombra`, encolhe e clareia no pulinho); `procedural_animator.gd` clareia a sombra do herói com a altura. Chão sob o pé: herói 10,7% → 37,7%, javali 15,8% → 35,0% mais escuro. Vídeo 6,5 / gráfico 7,0. **feito (6)**
- [vídeo] **Abate múltiplo legível** (`hit_feedback.gd`, `golpe_fx.gd::anel(z)`, `main_companheiros.gd::_player_area_attack`): 3+ mortes em 100 ms → brilho creme 0,5 escalonado 34 ms por corpo, no máx. 2 anéis em z −89 com alfa 0,42; a onda da AoE do herói agora fica abaixo das unidades. Quase-brancos no quadro do abate 15.735 → 1.277. +1 checagem (75 OK). Vídeo 7,0 / gráfico 6,5. **feito (6)**
- [som] **Golpe leve destacado** (`audio_manager.gd`, `game_extras.gd`): bus de ambiente −1 → −4 dB; ducking de combate −3 dB (0,15 s) que volta em 1,6 s; `soltar_luta()` na troca de mapa; `morte_javali`/`baque_morte` no máx. 2 juntos (−3 dB na 2ª, a 3ª não toca); `item`/`moeda` com intervalo 0,12 s e −6 dB na luta; `min_gap` em tempo de jogo. Golpe × fundo 9,6 → 11,3 dB; M máx −7,1 → −8,9; pico luta × ambiente 14,4 → 15,0 LU (não baixou: os picos continuam no limitador). Nota 6,0. **feito (6)**
- [cor] Revelação de filme julgada pelo jurado de gráfico: 7,0, ajuda; fica ligada.
- Robô e teste: teste automático 75 OK; anti-trapaça ok; gravação 10 abates. Os worktrees das equipes nascem em `98e40ff1` (HEAD antigo do clone): a equipe tem que avançar para a `empresa` antes de trabalhar. Esta máquina era ARM (aarch64): usar `Godot_v4.6.3-stable_linux.arm64`.

## Crítica dos jurados no ciclo 6 (maior ganho para o próximo, em ordem)

1. **(diretor de fotografia, tarefa nº 1)** Trilha de terra recortada na grama como polígono (borda de ~3 px, serrilhada, ~40% da tela na floresta): faixa de transição de 24–40 px com ruído, terra mais escura/úmida na beira, grama ressecada amarelo-oliva perto, tufos e pedriscos sem repetição. Prova: recortes 2× de 4 bordas antes/depois e perfil de luminância da borda (3 px → 20 px ou mais).
2. [som] Domar o baque grave da morte (varreduras 600 → 60 Hz empurram o limitador): passa-altas 45–50 Hz, −4 dB em 60–150 Hz; 2ª morte em 150 ms só com o clique/médio. Teto de energia: 2 vozes de impacto por 100 ms (qualquer som de morte), −2 dB por voz extra. Devolver 1,5 dB ao ambiente fora da luta e dar à floresta presença em 2–4 kHz. Alvos: M máx ≤ −10, pico luta × ambiente ≤ 11 LU.
3. [vídeo] Corpos somem em mosaico quadriculado (~16,6 s): afundar e esmaecer em 10–12 quadros, empurrão radial ≥ 24 px. Arco branco do giro: ≤ 6 quadros, ponta afinando, abaixo do tronco dos monstros (cobre o herói ~3 quadros); números iguais empilhados (−87 sobre −87) afastados ≥ 12 px.
4. [gráfico] Eldoria sem integração de luz: ipê e postes sem sombra, tochas sem poça de luz quente. Sombra das unidades quase some na grama verde-clara (mais alfa sobre grama).
5. [gráfico] Efeitos de cor chapada: aviso vermelho em polígono sólido, brilhos "confete" iguais em toda a grama.
6. [vídeo] Herói com pose quase fixa e pés deslizando: 4–6 quadros de corrida e 3 de antecipação antes do giro.

## Feito no ciclo 5 (2026-12-31)

- [mapas] **Buraco de Eldoria** (prioridade 1 do dono): Eldoria v2 só tem colisão pela lista `solids` de `data/eldoria_kit.json`, e o gerador bloqueava só a água do sul. A água ao norte, oeste e leste, fora da muralha, contava como chão livre e formava a ilha isolada. +3 retângulos (`[0,0,7200,480]`, `[0,480,560,4560]`, `[6640,480,560,4560]`) no JSON e na `walls()` do `tools/eldoria_v2/generate_eldoria_v2.py` (gerador NÃO rodado). `eldoria_kit.json` não está no manifesto de patches: só chega com build novo do cliente. Gráfico 8,0 (coerência). **feito (5)**
- [qa] **Abates que não terminavam**: defeito do robô, não do jogo. Javalis e lobos do mapa entravam na arena, levavam os golpes (o ataque vai no inimigo mais próximo) e roubavam a ficha. `tests/robo_jogador.gd::_tirar_intrusos()` limpa 700 px em volta e o robô bate a 80% do alcance. Abates ~17 s/16 golpes → ~8 s/8 golpes. Vídeo 6,5 (processo). **feito (5)**
- [vídeo] **Clarão de tela inteira desligado** (`HitFeedback.clarao_ligado = false`, função mantida). No abate: `brilho_abate(sprite)` 2–3 quadros no corpo que o jogador vê (`enemy.gd::_spawn_death_animation`) e `anel_impacto` fino no mundo, 1 por alvo (até 6 por quadro); qualidade Baixa só o brilho. Pico de brilho da tela +37,9% → +2,2%; HUD não pisca. +3 checagens no teste (72 OK). Vídeo 7,0 / gráfico 7,5. **feito (5)**
- [gráfico] **Sombras do cenário** (tarefa nº 1 do diretor de fotografia, ciclo 4): `atmosfera.gd::_sombras_e_agua` troca a oval antiga de árvores/pedras/arbustos/tocos por um Sprite2D com `assets/shaders/sombra_cenario.gdshader` (contato alfa 0,58 + copa deslocada para baixo-direita alfa 0,35, cor 0,07/0,09/0,19), z −99, material próprio (não balança com o vento), copa a 15% à noite, só contato na Baixa; textura gerada uma vez por desenho (122 na floresta, ~94 ms na primeira entrada). Gráfico 7,0. **feito (5)**
- Robô OK 27 / PROBLEMAS 0 (era 23/4); teste automático 72 OK; anti-trapaça ok; gravação 11 abates.

## Crítica dos jurados no ciclo 5 (maior ganho para o próximo, em ordem)

1. **(diretor de fotografia, tarefa nº 1)** Herói e javalis parecem adesivos sobre a terra (aos 21 s da gravação): agora que o cenário tem sombra fria, a sombra das unidades (ciclo 4) não aparece. Conferir se ela está sendo desenhada no depois; deixar elíptica fria com a mesma cor e alfa ~0,5 das sombras do cenário em herói, monstro, NPC e drop, encolhendo e clareando no pulo e na esquiva.
2. [vídeo] **Abate múltiplo legível**: no giro com 6–7 mortes o branco vira uma nuvem creme única e os anéis empilhados viram um redemoinho por ~8 quadros sobre o herói e os números. Com 3+ mortes no quadro: 1 ou 2 anéis só, abaixo do herói, alfa ≤ 0,6; brilho escalonado 1 quadro por alvo e como tinta parcial. Aceite: herói e números visíveis em todo quadro do giro.
3. [som] Golpe leve se afoga (6–8 dB acima do fundo; alvo 12 dB): ambiente em −22 S, baixar o bus 3 dB (−25) e mais 3 dB durante a luta. Abates empilhados: no máximo 2 sons de morte juntos, −3 dB por extra; M máx ≤ −10, pico luta × ambiente ≤ 11 LU. "Vácuo" de 19,5 a 21 s (M −28) antes do portal.
4. [gráfico] Borda trilha/grama em polígono duro: faixa de transição com ruído, tufos, pedriscos e grama ressecada perto da trilha.
5. [gráfico] Sombra da copa quase some no verde saturado e em Eldoria quase não aparece (ipê e postes "colados"); tochas não lançam luz quente no chão; raios da floresta são uma camada clara uniforme; sangue no chão em discos laranja iguais (carimbo).
6. [vídeo] Morte com corpo e congelamento de 2–3 quadros no golpe que mata, escalando com o número de abates (limite ~5).

## Decisões do dono (2026-12-31) e o que já foi feito com elas

- [vídeo] **Golpe no alvo marcado** (dono escolheu): `main_combate.gd::_update_current_target` deixa o alvo preso enquanto vive e está a até 1,5× o raio de mira (`ALVO_FOLGA` em `main_estado.gd`); `_alvo_do_golpe(raio)` dá o golpe no marcado se ele está ao alcance, senão no mais próximo; usado no ataque básico e na mira da chuva de flechas/furacão de fogo. +2 checagens (74 OK); robô 27/0. **feito (5b)**. Falta: tocar no monstro para escolher o alvo no celular.
- [cor] **Revelação de filme APROVADA** ("pode fazer o filme"): `assets/shaders/revelacao_filme.gdshader` num CanvasLayer abaixo da interface (`DayNightCycle._criar_revelacao`): curva com ombro, contraste +10%, sombras levemente frias, cantos −18%, grão fino 0,022, brilho leve só na Alta, desligada na Baixa e na opção "Revelação de filme" das configurações (`user://graficos.cfg`, `revelacao`). Saturação medida igual (0,570 → 0,570), brilho −1%. Não confundir com o filtro rejeitado de 2026-12-29 (`filtro_cor`, continua desligado). **feito (5b)**. Os jurados do próximo ciclo julgam; se baixar a nota de gráfico, desligar por padrão e perguntar ao dono.
- [3d] **Conversar com o chat do 3D**: os dois chats não rodam juntos; a conversa é por `docs/empresa/CONVERSA_3D.md` (perguntas da Empresa na seção 1). Cada ciclo: ler `origin/jogo-3d:docs/empresa/CONVERSA_3D.md` (e `docs/jogo3d/`) e responder.

## Decisões do dono (2026-12-30 noite)

- [mapas] **feito (5)** **Prioridade 1 da equipe Mapas:** os pontos (2822, 426) e (68, 3497) de Eldoria, uma ilha de 7.650 células no anel de fora da cidade, **não são de propósito**: segundo o dono, é um buraco no mapa. Achar a causa (máscara andável, colisão dos muros ou `data/maps.json`) e corrigir só Eldoria, sem rodar gerador que sobrescreva chunks. Provar com o robô: os 2 ISOLADOS somem, ou ficam inalcançáveis com colisão de verdade.
- [3d] Tripo assinado e herói já baixado pelo outro chat (branch `jogo-3d`). A tarefa 19 sai da empresa enquanto o dono não decidir que a empresa trabalha no 3D.
- [cor] A revelação de filme continua sem aprovação: o dono não entendeu a prévia. Mostrar de novo com uma explicação simples antes de aplicar.

## Feito no ciclo 4 (2026-12-30 noite)

- [qa] Robô: a busca só passa para a célula vizinha se a reta entre os centros estiver livre (amostra 8 px, grade de "arestas sujas" montada uma vez por mapa); tempo do combate por `physics_frame`; travamento grava `obstaculos_perto` no JSON. O "travado" da floresta em (560, 5000) era a árvore `tree_small_c45` (545,7; 5029,5) entre as sondas, defeito do robô e não do mapa. OK 24/PROBLEMAS 3 → OK 25/PROBLEMAS 2 (sobram os 2 pontos isolados de Eldoria). Busca ~1,7× mais lenta, dentro do limite de 2×. **feito (4)**
- [mobs/gráfico] **Profundidade** (`player.gd`, `enemy.gd`, `main.gd` z): herói, monstro e jogador remoto usam `clampi(y+20, ±1024)` em todos os ramos (atordoado e zona segura incluídos); sombra elíptica com degradê (`Enemy.textura_sombra()`, cor 0,05/0,06/0,10, alfa ~0,8 no núcleo) em z absoluto −98, abaixo de todas as unidades e acima do chão (−102..−99); nome e barra em z absoluto 1060; mortes no mesmo quadro defasadas 40–70 ms e empurrão 14–40 px. Qualidade BAIXA: sombra simples, sem defasagem. Notas: vídeo 6,5, gráfico 7,0. **feito (4)**
- [vídeo] **Impacto no abate** (`hit_feedback.gd`, `combat_juice.gd`, `main_companheiros.gd::_player_area_attack`): pausa de abate 70 ms (era 100), tremor 0,14 s, clarão branco de 1 quadro (alfa 0,3, desliga na BAIXA); AoE com uma pausa só; números de dano somam no mesmo alvo em 150 ms, se afastam entre alvos vizinhos (7 números legíveis no giro), "pop" e 0,6 s; sorteios do efeito com `_rng` próprio. Notas: vídeo 6,5, gráfico 7,0. **feito (4)**
- [som] **Mixagem final** (`audio_manager.gd`, `tools/audio/medir_mix.py` novo): Master com compressor (−9 dB, 2:1, 8 ms) e HardLimiter (teto −1,5 dB, +7,5 dB de entrada); até 3 cópias do mesmo som em `play_sfx` e 2 do mesmo grunhido em `play_sfx_em` (a nova rouba a mais antiga); ducking −5 → −3 dB. Gravação: −17,9 → −15,9 LUFS, TP −0,6 → −1,3 dBTP, salto luta × ambiente 10,8 → 8,3 LU. Nota 6,5. **feito (4)**
- Teste automático 69 OK; anti-trapaça ok; gravação 11 abates (varia 10–11 entre rodadas porque o nível dos javalis é sorteado).

## Crítica dos jurados no ciclo 4 (maior ganho para o próximo, em ordem)

1. **(diretor de fotografia, tarefa nº 1)** Árvores e pedras não projetam sombra: agora que as unidades têm sombra, o cenário parece colado no chão. Sombra de contato elíptica sob cada tronco e rocha mais sombra de copa deslocada na direção da luz (alfa ~0,35).
2. [vídeo/gráfico] **O clarão de tela inteira piorou a leitura**: +37% de brilho num quadro, cobre o HUD, 5 vezes em 7 s, vira estrobo no celular. Trocar por flash branco de 2–3 quadros só no sprite do alvo que morre, com faísca ou anel no ponto do golpe (ou só no mundo, alfa 0,15–0,2).
3. [som] O ambiente ficou alto (S −25,4 → −21,0 LUFS) e os golpes leves se afogam. Voltar o ambiente para −24/−25 S (−4 dB no bus do ambiente ou fora do ganho do limitador); medir a redução de ganho do limitador e baixar a entrada para +4/+5 dB se ele cortar mais de 3 dB; ducking audível de −6 dB (20–30 ms de ataque, 250 ms de volta); camada de 2–5 kHz nos golpes leves.
4. [gráfico] A sombra do herói é mais fraca que a dos javalis e some no calçamento de Eldoria; tom marrom, não frio. Nome e barra do javali de trás caem sobre o tronco do herói no corpo a corpo; os números (−90) invadem a placa "Aventureiro". Limitar a subida dos números e afastar as placas do herói.
5. [vídeo] Animação de morte de verdade (tombar, achatar, quicar, sumir) e golpe do herói com antecipação e continuação. Telégrafo vermelho do javali com contorno.
6. [gráfico] Continuam: trilha de terra lisa com borda em escada (tufos, pedrinhas, variação); tapete de flores carimbado e saturado em Eldoria, com emendas verticais no calçamento.
7. [gráfico] Eldoria sem a mesma luz da floresta (raios, vinheta): iluminação por mapa com a mesma lógica. Quadro escuro com "OK: falar com Marcos o mestre" sobre o calçamento cru na troca de mapa (~21 s da gravação).

Nota técnica: com o limite ±1024, toda unidade abaixo de y≈1004 tem z 1024 e a ordem fica só com o `y_sort_enabled` do `world` (coerente porque todos têm o pé em +20). Unificar a profundidade dos ~20 lugares com esse limite fica para outro ciclo. O `CLAUDE.md` diz que a floresta tem 5600x4480; `data/maps.json` tem 10400x8320.

## Feito no ciclo 3 (2026-12-30)

- [mobs/vídeo] **Morte com peso** (`enemy.gd::_spawn_death_animation`, `combat_juice.gd::poeira_chao`, `item_drop.gd::_pular`): corpo empurrado 22–30 px na direção do golpe, pulinho, pouso achatado, esmaece e afunda 3 px; drop pula −26 px com quique e nome só ao pousar (contorno 4, fonte 16). Desliga na qualidade BAIXA ou com HitFeedback desligado; metade da poeira na MÉDIA. Nota 6,4. **feito (3)**
- [gráfico] Poeira da morte: 1ª tentativa (#6b5a48, pontos laranja que ficavam no chão) levou 4,5 e foi desfeita; agente novo refez com 7–9 tufos bege-claros que sobem e somem em 0,42 s: 6,0. **feito (3)**
- [som] Baque da morte: 1ª tentativa ("casco") levou 5,5 e foi desfeita; agente novo criou `baque_morte_1..3` (corpo 80–150 Hz, pitch e volume aleatórios): 6,8. **feito (3)**
- [som] Vozes dos javalis com fundamental mais alta, menos sopro, vibrato, +1,5 dB; dor com cauda de 70 ms; `impacto_forte.wav` sem estouro (limitador suave no gerador); grilos da floresta em pulsos suaves com FM; fade de 5 ms em todo efeito gerado. Cidade × floresta medido: 0,0 LU efetivo, não mexido. Nota 6,5. **feito (3)**
- [ui] Números do HUD 11 → 16 px em negrito com contorno 6 (dígitos 8 → 12 px), barras 20 px; nome/classe/ouro 14 px com "…" se não couber. Nota 7,0. **feito (3)**
- [qa] Robô segue a rota da busca em largura (rota simplificada, 3 s parado por trecho, tempo contado por passos de física): OK 18/PROBLEMAS 9 → OK 24/PROBLEMAS 3. **feito (3)**
- [qa] Teste "bat_cave: tamanhos" falhava (Matriarca no limite do lado): `ENEMY_SIZE` 2.1 → 2.25 e o teste mede a escala base, sem o achatamento passageiro. 68 OK. **feito (3)**
- Gravação `demo_jurados`: herói com ataque 70 e anda até o javali antes de bater; imprime `ABATES n` (11).

## Revisão de diretor de fotografia (ciclo 3, 6 instantes do depois)

1. **feito (4)** Herói e javalis parecem flutuar e se fundem num bolo: a sombra de contato (ciclo 1) quase não aparece e falta ordenação por profundidade. Sombra elíptica suave e mais escura sob cada unidade; y-sort no herói, javalis e placas de nome.
2. Tapete de flores carimbado (mesma densidade, rosa e azul saturados, sem clareira): espalhar por ruído em moitas, dessaturar ~25%, variar tamanho e rotação.
3. Trilha de terra lisa e desfocada, em resolução menor que as árvores e recortada contra a grama: textura com pedriscos e sulcos na mesma densidade de pixels e borda com tufos.

## Achados do robô (ciclo 3), para a equipe Mapas

- Eldoria (2822, 426) e (68, 3497) são a MESMA ilha de 7.650 células (parece o anel de fora da cidade, caixa 48..7152 × 48..5008), sem ligação com o spawn; fica a 293 px e 683 px da área alcançável. Decidir se é buraco na máscara ou área fechada de propósito.
- Rotas: Eldoria → portais do sul 1,04× a reta (bom); Floresta → Caverna 1,29×.
- O laço de combate do robô ainda conta tempo de processo: sob carga um abate pode "não morrer em 25 s". Trocar para `physics_frame`, como na caminhada.
- O teste automático fica muito lento no menu "Mapa" sob carga (llvmpipe; provável ColorRect de névoa por célula de 48 px no painel do mapa). Conferir desempenho do painel no celular.

## Crítica dos jurados no ciclo 3 (maior ganho para o próximo)

- [vídeo] Impacto no abate: congelamento de 50–80 ms e tremor curto no golpe que mata; nas mortes múltiplas, defasar 40–70 ms entre cada uma e variar o empurrão (até ~40 px no giro). Clarão branco de 1 quadro no golpe final.
- [vídeo/gráfico] Números de dano empilham na AoE ("-87-84"): agrupar multi-hit, deslocar, "pop" de escala e durar ~0,6 s. Maior poluição na tela hoje.
- [gráfico] Carcaça meio transparente é atravessada pelos vivos e fica fantasmagórica: esmaecer só no fim. Tufos de poeira nascem na altura do corpo; nascer rente ao chão.
- [ui] Painel do HUD: contorno 6 pesou (3–4 px), alinhar ícones ao centro das barras, tirar faixas pretas, abreviar o ouro (1,2k).
- [som] Compressor e limitador no bus Master (−1 dBTP, alvo −16 LUFS no celular) e limitar vozes do mesmo som; salto de ~19 dB entre combate e ambiente.
- [som] Voz tonal de verdade nos javalis (f0 estável 150–300 Hz, autocorrelação > 0,5); `javali_investida` ainda tem saltos no meio (ruído de 2–5 kHz); exagerar atenuação por distância e pan.
- [vídeo] Herói: golpe com antecipação e continuação visíveis.

## Achados do robô jogador (ciclo 2), para a equipe Mapas conferir à mão

- Eldoria: pontos (2822, 426) e (68, 3497) estão "livres" em `_is_point_blocked` mas sem rota a partir do spawn (área isolada ou buraco na máscara).
- Eldoria: andando reto do spawn para os portais de Floresta e Valdoria (y=5590) o herói para em y≈4800; existe rota contornando (provavelmente pelo deck). Conferir se o caminho é claro para o jogador.
- Falta pathfinding (AStar/navmesh) para o robô contornar paredes; os outros travamentos são do robô andar em linha reta.
- Espada de Ferro: herói novo tem Ferreiro nível 1 (receita pede 2) e nenhum material. Medir o tempo real até a espada quando o robô souber minerar/comprar.

## Crítica dos jurados no ciclo 2 (maior ganho para o próximo)

- [vídeo] Pacote de impacto: brilho branco de 2 quadros no atingido, número de dano que cresce e salta com cor por tipo, poeira/faísca, morte do javali com tombo, fumaça e drop que pula (junta com o item 14). Rastro de arma forte e onda de choque no golpe em área.
- [gráfico] Herói minúsculo e "quase nu": contorno escuro de 1 px em herói e monstros, roupa inicial visível, escala +15–20%. Javalis viram massa marrom no combate.
- [ui] Fonte do HUD 1,5× e mais grossa; arco fixo de atalhos com encaixes discretos nos ocultos; nome de item no chão com placa escura e só perto do herói.
- [gráfico] Eldoria: flores densas e uniformes viram ruído; agrupar em manchas com grama livre; ipê dourado saturado compete com tudo.
- [som] Vozes viraram ruído soprado e quase somem sob os golpes: dar altura (pitch) aos roncos sem voltar a bipe, subir ~1,5 dB; emenda seca da dor em ~0,23 s; camada de insetos de 4600 Hz picotada no `forest_boars` (envelope suave e aleatório); a cidade ficou ~4 dB mais baixa na gravação, conferir `AMBIENT_GAIN`/mixagem; regerar `impacto_forte.wav` (estouro de int16) com `python3 tools/audio/gerar_efeitos.py impacto_forte`.
- [som] Gravações reais CC0 seriam o salto maior, mas a rede desta sessão só alcança GitHub/npm/pip.

## Feito em 2026-12-30: guia "7 passos floresta" (PDF do @ofabiodomiciano)

- [gráfico] **Vento nas folhas** (passo 5): `neve_topo.gdshader` ganhou `balanco`/`vento`/`tempo_rajada`; o `clima.gd` dá o material `_mat_vento` só para vegetação (nome do arquivo com tree/bush/grass_tuft/flower etc., sem tronco/toco/caído). Base presa, copa vai mais; rajada lenta + balanço menor; cada planta numa fase; meio pixel de tremor na copa. Com vento normal ~1,5 px; forte ~5 px. Mapa fechado não venta. 1.320 plantas balançando na floresta. **feito**
- [cor] **Revelação de filme** (passo 7): prévia antes/depois enviada ao dono (curva com ombro, contraste +10%, sombras levemente frias, bloom leve, cantos escuros, grão fino, saturação mantida: 0,313 → 0,309). **Esperando aprovação; não está no jogo.**
- Passo 4 (névoa em camadas) e passo 6 (lente: profundidade de campo e câmera na mão) ficam no backlog; profundidade de campo em visão de cima tende a parecer maquete, testar com cuidado.

## Pesquisa do dono (reels de 2026-12-29), ver `referencia_reel.md`

Próximos itens que saíram dela, em ordem (todos com antes/depois para o dono):
- [gráfico] Sombra projetada pelo sol do ciclo e escurecido na base (item 2b).
- [gráfico] Partículas de poeira nos passos e folhas soltas.
- [som] Trocar os efeitos sintetizados por gravações reais com licença aberta (Openverse CC0/CC BY), se a rede permitir; sincronizar som segundo a segundo nos episódios.
- [gráfico] Relevo com luz 2D (normal map e brilho no `CanvasTexture`) num trecho de Eldoria primeiro.
- [gráfico] Água com reflexo, espuma na margem e chão molhado com poças na chuva (`clima.gd` já tem chuva).
- [gráfico] Névoa em camadas na floresta (rente ao chão; borda da mata mais apagada).
- [vida] Capa e roupa balançando com o vento do `clima.gd`.
- [cor] Correção de cor por último: contraste em S, sombra fria, luz quente, **saturação mantida**.

## A fazer

### Robô jogador (QA): urgente, o dono pediu
1. [qa] **feito (2)**, ver acima. Criar `tests/robo_jogador.gd/.tscn`, um robô que joga sozinho, no modo offline e sem mexer no save. Para cada mapa ativo (`city_eldoria`, `forest_boars`):
   - anda até cada portal e até pontos espalhados do mapa;
   - mede quanto tempo leva;
   - acusa onde ficou parado mais de 3 s, ou seja, caminho bloqueado;
   - mata N monstros e mede o tempo por abate;
   - confere que o golpe tira vida;
   - fabrica uma espada se a profissão permitir e mede o tempo até ela.

   Saída em JSON em `user://robo/relatorio.json` e um resumo no stdout. Não pode depender de toque: usar `touch_input`, `basic_attack()` etc., como em `_video/demo_jurados.gd`.
2. [qa] Verificar quadros quebrados: para cada sprite usado pelo herói (pele e camadas de equipamento) e pelos mobs ativos, achar pedaços soltos e cortes na borda da imagem (mão ou arma cortada). Usar `tools/mob_sprites/limpar_lascas.py` como base, só listando, sem corrigir.

### Gráfico, cor e luz
2b. [cor] Realismo sem esmaecer: luz e sombra por objeto, nunca filtro que tira cor.
   - sombra projetada das árvores e casas no chão (o sol de lado);
   - luz quente de tocha e janela à noite;
   - leve oclusão no pé de muros e árvores.

   Provar com imagem de antes e depois e só aplicar com o ok do dono. (+0,6)
3. [cor] Bloom leve para luzes e brilhos (2º sampler com mipmap no `filtro_cor.gdshader`). **Não confirmado** que funciona no Android (`gl_compatibility`): ter opção de desligar. (+0,3)
4. [cor] Luz ambiente por mapa e hora (manhã dourada, meio-dia neutro, tarde laranja, noite azul) mais bem casada com o filtro novo; conferir o ciclo dia/noite inteiro. (+0,3)
5. [vida] **Vento na grama e nas árvores:** shader `canvas_item` de balanço (vértice com seno pela posição no mundo, mais forte no topo do sprite) para árvores, arbustos e tufos dos mapas ativos; folhas caindo e pólen de dia, vaga-lumes à noite (`CPUParticles2D` preso à câmera, cerca de 25 partículas). (+0,6)
6. [vida] Água: espuma na borda, ondinha onde o herói pisa, respingo nos passos de água (`assets/shaders/agua.gdshader`). (+0,3)
7. [textura] **Chão de Eldoria:**
   - pedra com a escala errada (cada pedra tem metade da altura do herói): `tools/eldoria_v2/generate_eldoria_v2.py` com `TILE_WORLD` 256 → 128;
   - borda grama/pedra com ruído, rejunte e tufos;
   - acabar com a emenda entre chunks.

   ATENÇÃO: o gerador sobrescreve 81 chunks e o minimapa. Inventariar antes e conferir ruas, deck e casas. (+0,6)
8. [ui] Interface:
   - contorno 3 a 4 px e sombra nos textos;
   - esconder F2 e F4 vazios ("x0");
   - habilidades em arco em volta do botão de ataque;
   - título da diária sem cortar;
   - painel do topo mais leve. (+0,5)
9. [ui] Fonte própria de licença livre (OFL) para título e números: precisa baixar de um site permitido ou o dono trazer.

### Vídeo, animação e combate
10. [vídeo] Câmera: zoom de impacto (×1,05 em 0,05 s, volta em 0,18 s) no 3º golpe do combo e no giro; leve antecipação na direção do movimento. (+0,3)
11. [vídeo] Giro da lâmina: o herói gira (front → right → back → left a cada 0,06 s). (+0,2)
12. [vídeo] Preparação do golpe do herói mais legível: chaves 0/0,07/0,14/0,28 (0,38 s) no `TemposAtaque`. Conferir com o jurado se não ficou lento. (+0,2)
13. [mobs] Monstros usam o `ProceduralAnimator` (apanhar: achatar 1,22/0,8 e inclinar ±8°; atacar). (+0,3)
14. [mobs] A morte do javali (e dos outros) precisa ter peso: tombar, poeira, som. Garantir abates na gravação (o herói nível 1 não matou nenhum em 12 s). (+0,3)
15. [chefes] Rever telégrafos e peso dos golpes do chefe da floresta com os novos padrões de tremida e pausa.

### Som
16. [som] Som de crítico (impacto com pitch 1,25 mais um "ting" de 3 kHz); sons de inimigo posicionais (pan pela posição na tela).
17. [som] Ambiente: emenda do loop de `city_eldoria.ogg` (estalo a cada 40 s) e o tom fixo de 392 Hz.
18. [som] Música de verdade por mapa: precisa de fonte com licença livre. Sem crédito pago sem o sim do dono.

### Herói 3D (espera o dono assinar o Tripo)
19. [3d] Baixar o GLB com esqueleto do Tripo (o modelo "knight warrior" da conta do built-in browser), pôr em `prototipo_3d/`, aplicar andar/correr/atacar (reaproveitar as animações KayKit por retarget de humanoide no Godot), fotografar nas 8 direções e comparar lado a lado com o herói atual.
