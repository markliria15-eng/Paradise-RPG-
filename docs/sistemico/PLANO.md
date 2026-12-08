# Sistema sistemico do Paradise RPG — plano revisado

Ideias e regras: ChatGPT (`design_chatgpt.md`, texto original, 138 regras em 3 blocos).
Revisao para ficar real no jogo que existe hoje e programacao: Claude.

Principio (do ChatGPT): elemento → muda o ambiente → alguem e exposto → ganha um estado → muda o comportamento → muda o ambiente de novo.

## Como esta montado (Bloco 1, feito)

- Autoload `Sistemico` (`scripts/sistemico/sistemico.gd`) roda a 4 Hz, so no cliente.
- Desenho: `scripts/sistemico/sistemico_desenho.gd`. Sao dois nos sob o Main: o chao (z -99) e o fogo/estados (z 1100).
- Numeros: `data/sistemico/regras.json`. Nao esta no manifesto de patches: mudar exige build do cliente.
- **Mapa de materiais**: os mapas sao imagens em pedacos, nao tilemaps.
  - `tools/sistemico/gerar_materiais.py` le os pedacos e grava `assets/sistemico/materiais_<mapa>.png`, com 1 pixel por celula de 32 px.
  - Codigos: 0 nada, 1 agua, 2 grama, 3 terra, 4 pedra, 5 madeira.
  - O script so cria arquivos nessa pasta.
  - Eldoria: o calcamento conta como pedra, o deck laranja como madeira, e a fonte e o mar como agua.
  - Floresta: trilha e terra, a arena e pedra e o lago e agua.
  - Mapa sem arquivo de materiais = sistema desligado nele. Assim cada mapa liga quando for reconstruido, como o Mark pediu.
- Ganchos no jogo:
  - `main_companheiros._player_attack` / `_player_area_attack`: `golpe_elemental` (multiplicador e reacao) e `elemento_no_chao`.
  - `enemy.gd`:
    - Inimigo em chamas foge para agua a ate 8 celulas (chefe nao foge).
    - Nao entra em celula com fogo.
    - Lentidao e gelo passam por `Sistemico.mover`.
  - `player.gd`: `Sistemico.mover` (lentidao e escorregao no gelo).
  - `clima.gd`: sinal `relampago_caiu`.
- Teste automatico: 7 checagens (56 no total).

### Elemento de cada habilidade

| Habilidade | Elemento |
| --- | --- |
| Bola de fogo, Bola de fogo ardente, Furacao de fogo | fogo |
| Meteoro azul | gelo |
| Tiro atordoante, Explosao arcana | raio |
| Area da morte (Guerreiro) | veneno |

Golpe basico, Chuva de flechas e Ceifador sao fisicos (sem elemento).

## O que o Bloco 1 ja faz

- **Estados** (mesma ficha para heroi e monstros):
  - molhado, em chamas, envenenado, resfriado, congelado, atordoado, enlameado, aquecido, eletrificado.
  - Renovar so aumenta o tempo.
  - Lentidao somada tem teto de 50%.
  - Depois de congelar ou atordoar, a criatura fica 4 s sem poder ser imobilizada de novo.
  - A queimadura antiga da bola de fogo e o atordoamento antigo sao usados por baixo, como adaptador.
- **Superficies**: poca de agua, lama, veneno, gelo, fogo, grama queimada e agua eletrificada.
  - Limites: 24 celulas de fogo, 160 celulas temporarias e 6 celulas de choque por raio.
- **Regras ativas**: R01–R08, R11–R18, R19 (agua neutraliza veneno), R20, R21, R23 e R26–R30.
- **Chuva**:
  - Molha quem fica 5 s exposto.
  - Apaga fogo em 3 s.
  - Deixa a grama molhada por 120 s, e grama molhada nao pega fogo.
  - Faz pocas na pedra e lama na trilha; a grama bebe a agua.
- **Tempestade**: cada relampago tem 35% de chance de cair perto do heroi. Na agua eletrifica; em grama seca acende; em monstro e golpe de raio.
- **Neve**: congela as pocas.
- **Zona segura** (Eldoria e o portal da Floresta): os estados e as pocas existem, mas ninguem toma dano. Em Eldoria a chuva faz pocas e o relampago eletrifica a fonte.

## Correcoes de realidade feitas no desenho do ChatGPT

1. "Celula = 1 tile do terreno": o jogo nao tem tiles. Foi trocado por um mapa de materiais gerado das imagens (1 celula = 32 px).
2. **Oleo e barris** (R09, R10, R22) foram para o Bloco 2: nao existem barris nem frascos quebraveis no jogo.
3. **Vento** (R24, R25, R31) foi para o Bloco 2: o `Clima` nao tem vento. Ele entra junto com o clima real por cidade.
4. **Tochas como fonte de calor** foram para o Bloco 2: as tochas da Atmosfera sao so luz, sem posicao de gameplay. No Bloco 1 a fonte de calor e o fogo no chao.
5. **Veneno contaminando o lago** foi para o Bloco 2, junto com a transferencia de substancias e os animais que bebem agua. No Bloco 1 o veneno na agua so se dilui.
6. A poca de veneno do heroi nao envenena o proprio heroi. Para o jogo nao punir quem usa a propria habilidade, a poca guarda o "dono".
7. **Lago congelado**: o gelo fica 20 s por cima da agua e depois volta a ser agua. O lago nao desaparece.
8. **Servidor autoritativo e deterministico** ficou fora do Bloco 1: hoje o combate e local. **Online nao confirmado**: outros jogadores nao veem os estados nem o fogo.
9. **Imunidades** sao propriedade da criatura (meta `imune_a`), nunca nome de monstro no codigo, como o ChatGPT pediu. Nenhum monstro tem imunidade ainda.

## Bloco 2 — intermediario (parte feita em 2026-12-08)

Do ChatGPT: transferencia de substancias, animais da cidade, objetos interativos, estado bebado e 75 regras (R32–R75). Desenhos novos tambem do ChatGPT: folhas do gato e da galinha (`tools/animais/*_folha.png`, cortadas por `tools/animais/cortar_folha.py`) e o barril tombado.

O que ja funciona:
- **Vento** no `Clima`: `vento_dir`, `vento_forca`, `vento()`, `vento_forte()`, `definir_vento()`. Muda devagar; tempestade venta forte e neblina quase nao venta.
  - R24: o fogo espalha mais a favor do vento.
  - R31: vento forte seca mais rapido.
  - R49: o vento leva a fumaca.
- **Patas e rastros** (R32, R33, R41, R42): pisar em agua, lama, veneno, oleo, vinho ou sangue suja os pes. No chao limpo fica pegada a cada 2 celulas. Rastro de oleo pega fogo.
- **Oleo** (R09, R10, R22): poca de oleo deixa oleoso e queima mesmo na chuva. O fogo corre pelo oleo a cada 0,5 s. Quem esta oleoso queima 1,5x mais, nem molhado segura.
- **Fumaca e cinzas** (R46–R48, R52): fogo solta fumaca. Ficar 3 s nela da "sufocado" (dano e lentidao). Madeira queimada vira cinza. Pisar em cinza ou grama queimada da fuligem; a agua limpa.
- **Vapor** (R50): fogo em poca d'agua solta vapor (so visual).
- **Sangue** (R56): criatura com menos de 40% de vida deixa gotas ao andar. A chuva lava sangue, rastros e cinzas.
- **Calor** (R28): tochas dos kits de Eldoria e da Floresta esquentam quem fica perto.
- **Barris** (R44): os 4 barris de Eldoria (`data/sistemico/mundo.json`: 2 de vinho, 1 de agua, 1 de oleo).
  - A tecla de interagir perto vira o barril (desenho de barril tombado) e derrama o conteudo. Ele volta em 120 s.
  - Barril de oleo atingido por fogo ou raio estoura em chamas.
- **Animais** (`scripts/sistemico/animal.gd`): 2 gatos e 3 galinhas em Eldoria.
  - IA de utilidade: sede, sono, vagar, descansar.
  - Bebe o liquido mais perto (agua, vinho ou veneno) entrando na poca.
  - O gato lambe as patas sujas e engole o que estava nelas (R34, R35).
  - A dose depende do corpo (massa: gato 0,4, galinha 0,3): o mesmo gole que nao faz nada numa pessoa embebeda o gato (R36). Nao ha regra especifica de "gato bebado".
  - Bebado anda torto, mudando de rumo a cada 2 s (R61). Depois vem o sono e ele dorme (R62, R63).
  - Acorda com trovao, dano ou barulho perto (R64).
  - Fogo perto ou trovao assusta e ele foge (R65).
  - A galinha foge de quem vem na direcao dela; o gato so de quem vem bem em cima. Gente parada nao assusta.
  - Animal da cidade nao morre: com dano, foge e se recupera.

Correcoes de realidade feitas neste bloco:
- **Poca em movimento pelo vento** (R25): ficou de fora. Visualmente parecia erro, poca "andando".
- **Fome e comida** (R58, R59, R67–R71): ficaram para depois, porque ainda nao ha comida no chao. A galinha cisca como animacao.
- **Cachorro e rato**: ficaram para depois; so gato e galinha agora.
- **Olfato e rastro de sangue investigado** (R57, R72): ficaram para depois.
- **Acido** (R54, R55) e **agua suja de cinza** (R53): ficaram para depois.
- **Barril na Floresta**: ainda nao ha. Os barris de Eldoria ficam na zona segura: ninguem toma dano, mas o fogo do oleo existe.

## Bloco 2 — o que falta

- Cachorro e rato, fome e comida (restos de barril de comida, R45).
- Olfato: lobos seguindo rastro de sangue (R57).
- Fumaca/vapor como nuvens maiores, acido.
- Barris e fogueiras na Floresta.

## Bloco 3 — final

Do ChatGPT: temperatura, economia dinamica, dia/noite sistemico, o espirito de luz e a corrupcao (R76–R138).

Ajustes para ficar real:
- A **economia** depende do inventario online, que hoje nao esta provado ponta a ponta (CLAUDE.md). Precisa disso antes, ou comeca so offline.
- O **espirito de luz** entra junto com a missao dele, que ainda esta pendente desde a votacao.
- **Servidor autoritativo**: so quando o combate online for do servidor.

## Como testar

- Teste automatico: `RODAR_TESTES.bat` (56 checagens).
- Em jogo, na Floresta (teste offline; a tecla K troca o clima so na versao de teste):
  - Mago: Furacao de fogo na grama seca. Ela pega fogo, espalha, e o lobo em chamas corre pro lago.
  - K ate "Chuva": o fogo apaga e aparecem pocas e lama.
  - Mago: Meteoro azul num lobo molhado congela o lobo.
  - Arqueiro: Tiro atordoante num lobo molhado da "choque x2!".
- Em Eldoria (Bloco 2): no mercado, perto do barril de vinho (o da esquerda, ao lado da carroca), aperte interagir. O vinho derrama. Se um gato estiver com sede, ele bebe, fica bebado, deixa pegadas roxas e depois dorme.
