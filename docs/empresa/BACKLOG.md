# Backlog da empresa (em ordem de prioridade)

Formato: `[equipe] tarefa (fonte) (ganho estimado)`. Quem pega uma tarefa marca **em andamento**; quem termina marca **feito (ciclo N)** e anota a nota que a entrega recebeu.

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
