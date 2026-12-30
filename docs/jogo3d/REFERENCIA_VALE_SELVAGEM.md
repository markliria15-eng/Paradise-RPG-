# Referência visual e de jogo: Vale Selvagem (alvo do Paradise 3D)

Fonte: reel `instagram.com/reel/Dhiyqt9BAYl` ("Estamos criando um RPG de mundo aberto usando IA! | Parte 3", 120 s, 720×1280), visto quadro a quadro em 2026-12-30.
Decisão do dono (Mark, 2026-12-30): **o Paradise passa a ser 3D, com câmera mais de cima**, e o alvo é "praticamente esse jogo". O 2,5D com sprites fica congelado (só correções).
Os quadros do vídeo NÃO vão para o repositório (o jogo é de outra pessoa e o repo é público); aqui só a descrição e as medidas.

## 1. Câmera
- Terceira pessoa **alta e fixa**: inclinação de cerca de 50° a 60° em relação ao chão (bem de cima, mas ainda vendo a frente das casas e o rosto do herói).
- **Não gira** com o jogador e não desce para o lado. Só segue o herói, suave.
- Distância média: o herói ocupa cerca de 1/8 a 1/10 da altura da tela no celular em pé (vídeo vertical 9:16); o enquadramento mostra uns 12 a 15 m de chão à frente.
- Perspectiva com campo de visão estreito (parece quase ortográfica): FOV vertical de cerca de 30° a 35°, câmera longe.
- No combate e no barco a câmera abre um pouco (mostra a arena inteira).

## 2. Cor e luz (o que o dono quer)
- **Verde de folha de verdade, mais escuro e calmo, nunca neon.** Medido nos quadros:
  - pasto e grama de dia: `#687828`, `#586828`, `#485818` (matiz ~72°, saturação 0,6 a 0,7, brilho 0,35 a 0,47: verde-oliva, puxado para o amarelo);
  - copas à noite / sombra de árvore: `#182818`, `#283828`, `#384838`;
  - palmeiras: `#283808`, `#384818` com troncos `#887848`;
  - para comparar, a grama atual do Paradise 2D é `#68a838` / `#589838` (matiz ~95°, brilho 0,66): mais clara, mais azulada e mais "estourada".
- Pedra da praça e da arena: cinzas quentes `#685858`, `#786868`, `#887878`, `#585848`.
- Água: azul profundo `#082848` com reflexos `#183858` / `#284868`; ondas com espuma branca.
- Madeira: `#987848`, `#886838`; trigo dourado `#c88828`.
- Outono e cor de destaque: árvores laranja-avermelhadas `#a85030` e cerejeiras rosa, usadas como manchas de cor no meio do verde.
- **Noite/entardecer azulado** com **poças de luz quente** dos postes e lanternas (amarelo-laranja, alcance de 3 a 4 m), vaga-lumes e partículas de brilho no ar.
- Contraste moderado, sombras suaves e macias (sem preto puro), nada estourado. Visual "cartoon realista" (estilo Albion/Torchlight): formas simples, texturas pintadas, iluminação real.

## 3. Mundo e ambiente
- **Vegetação densa e variada**: grama com tufos 3D que balançam, arbustos, flores pequenas, cerejeiras, pinheiros, árvores de copa redonda, palmeiras na ilha, árvores secas retorcidas nas ruínas.
- **Trigal que dá para atravessar** (a planta se abre/balança quando o herói passa por dentro).
- Calçamento de pedra em círculos (praça com desenho de mosaico no chão), pontes de madeira, cercas, bancos, postes de luz.
- Vila com moinho, casas de enxaimel com telhado azul, carroça com sacos, estábulo com cavalo e vaca andando.
- Rio com correnteza: **o herói nada** (só cabeça e ombros para fora, rastro na água).
- Ilhas flutuantes de pedra com pontes (arena, farol), mar aberto com barco.
- Coordenadas X/Y (e altitude em metros) no topo da tela.

## 4. Herói
- 3D estilizado, proporção levemente cabeçuda (chibi suave), capuz azul-petróleo, cachecol vermelho, mochila, espada na mão direita.
- Anel dourado no chão embaixo do herói (marca de seleção).
- Animações: andar, correr, nadar, sentar (no banco), atacar com espada, conjurar.

## 5. Sistemas que aparecem
- **Sentar no banco**: "Descansando · Vida e fôlego em recuperação"; ao sair, "Você levantou".
- **Vender na carroça** (ponto de venda no mundo).
- **NPC com missão**: ícone "!" num escudo em cima do NPC (ex.: Gael); janela de missão com título, descrição, objetivos e recompensas ("O jantar dos remadores").
- **Faróis ativáveis**: "Farol do Sol aceso · +20 vida +35 mana" (bônus permanente) e coluna de luz quando aceso; "Farol aceso" flutua no mundo.
- **Barco**: atracar no cais ("[E] Atracar no Porto de Tábuas"), soltar o timão, resgate, viajar para o continente (janela "Viajar para o continente": desembarcar no porto / continuar no barco), rastro de espuma.
- **Carta náutica** e **Atlas do continente** (mapa grande com portos e regiões, lista lateral).
- **Combate** em arena: chefe "Orc da Ruptura" com nome e barra; números de dano flutuando ("−8,8"); estados ("Encharcado"); magias de gelo (estacas azuis) e fogo (rastro de chamas); **áreas de perigo no chão** (círculos laranja com espiral) que o jogador evita; "Recuperando mana · 14 necessários".
- **Níveis/zonas**: "Nível 4 · Fortim da Hera" e "Arcos do Orvalho" no banner de entrada de zona; nomes de bairro ao andar ("Norte · Bastião", "Leste · Cais de pesca").
- **HUD** de celular: barra de atalhos embaixo com 7 espaços numerados (espada, cajado com "100+", bandagem, frutinhas, poção), ícone de mochila à direita e de poção à esquerda; vida/mana pequenas no canto superior.

## 6. O vídeo (formato)
- Devlog "Parte N", narrado em cima do jogo, legenda grande com palavras-chave em amarelo, vinheta com o logo do jogo entre trechos.
- Ponto fraco: abre com "E aí, pessoal" e passa 2 min passeando sem pico. Nos nossos episódios, seguir a skill `roteiro-que-segura`.

## 7. Como chegar nesse nível no Godot 4.6 (plano técnico inicial)
1. Projeto 3D novo dentro do mesmo repositório (branch `jogo-3d`), reaproveitando dados (`data/*.json`), servidor e regras; a cena 2D fica intacta.
2. Câmera: `Camera3D` com FOV ~32°, inclinação ~55°, seguindo o herói com suavização; sem rotação livre.
3. Luz: `DirectionalLight3D` com sombras suaves (PCSS/soft shadows), `WorldEnvironment` com céu procedural, AO (SSAO), glow leve, tonemap AgX, névoa de distância leve; noite com `OmniLight3D` quentes nos postes.
4. Grama: `MultiMeshInstance3D` com tufos low-poly + shader de vento no vértice (base presa, ponta mexe, ruído de rajada); cor no intervalo medido acima. Trigal com o mesmo shader + empurrão pela posição do herói.
5. Árvores: modelos low-poly estilizados (Tripo ou kits CC0), folhagem com vento no shader, cor de folha escura.
6. Herói: o modelo do Tripo (`heroi_tripo_knight.glb`, esqueleto Mixamo de 65 ossos, sem animações). Animações: Mixamo (precisa do login do dono) ou as animações do Tripo (podem custar créditos: perguntar antes).
7. Água: shader com ondas, profundidade (mais escura no fundo), espuma na borda e reflexo do céu.
8. Desempenho no celular primeiro: medir FPS a cada camada (ver aviso do reel dos 18 comandos: 535 draw calls e 2,9 milhões de triângulos deixam pesado).
