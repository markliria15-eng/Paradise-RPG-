# Placar dos jurados

10 = indie profissional lançado, no nível da referência. 5 = protótipo funcional.

| Ciclo | Data | Vídeo e animação | Som | Gráfico | Média | O que mudou |
|---|---|---|---|---|---|---|
| 0 | 2026-12-29 | 4,6 | 4,0 | 5,4 | 4,7 | Primeira avaliação, antes da empresa |
| 1 | 2026-12-29 | 5,0 | 4,3 | 5,6 | 5,0 | Som novo (acerto, morte, esquiva, giro, passos, buses, ambiente sem buraco); sombras de contato (a imagem estava vazia); monstros cercam em vez de empilhar, com aviso vermelho e bote; nomes e barras só no alvo; números de dano maiores e em leque; tremida e pausa com peso; fade e nome da região na troca de mapa. A cor "natural com contraste" foi rejeitada pelo dono (esmaecia) e desligada |
| 2 | 2026-12-29 | 5,1 | 5,6 | 5,7 | 5,5 | Robô jogador (QA, 6,5); erro de z_index do aviso vermelho achado pelo robô e corrigido (7,0); vozes dos javalis posicionais com ducking (1ª tentativa 5,0 desfeita, agente novo refez: 6,0); ambiente de Eldoria sem o sino de 392 Hz e sem estalo no loop, floresta com vento, galhos e pássaros em 2 distâncias (6,5); HUD esconde poções vazias e contorno nos números (6,0) |
| 3 | 2026-12-30 | 5,8 | 6,3 | 6,2 | 6,1 | Morte com peso: monstro empurrado, cai achatado, poeira bege que some, baque grave novo, drop que pula (6,4); 11 abates na gravação (eram 0); HUD com números 1,5× maiores em negrito e contorno (7,0); vozes dos javalis com mais tom, dor sem corte seco, impacto_forte sem estouro, grilos sem picote (6,5); poeira 1ª tentativa 4,5 e baque 5,5 desfeitos, agente novo refez: 6,0 e 6,8; robô segue a rota (9 → 3 problemas); teste do bat_cave corrigido (68 OK) |
| 4 | 2026-12-30 | 6,2 | 6,5 | 6,6 | 6,4 | Herói e monstros com a mesma ordem de profundidade e sombra elíptica escura sempre embaixo de todos; placas acima; mortes múltiplas defasadas (vídeo 6,5 / gráfico 7,0); abate com pausa de 70 ms, tremor curto e clarão de 1 quadro; números da AoE separados, somam no mesmo alvo e têm "pop" (vídeo 6,5 / gráfico 7,0); Master com compressor e limitador (−15,9 LUFS, −1,3 dBTP), até 3 cópias do mesmo som (6,5); robô sem falso travamento na floresta (OK 25 / PROBLEMAS 2). Ninguém trocado |
| 5 | 2026-12-31 | 6,5 | 6,5 | 6,9 | 6,6 | Clarão de tela inteira trocado por brilho de 2–3 quadros no corpo que morre e anel no chão (pico de brilho +37,9% → +2,2%; vídeo 7,0 / gráfico 7,5); sombras frias de contato e de copa sob árvores, pedras e arbustos (gráfico 7,0); buraco de Eldoria fechado: anel de água fora da muralha com colisão (gráfico 8,0); robô tira intrusos da arena e bate no alcance, abates ~17 s → ~8 s (6,5). Robô OK 27 / PROBLEMAS 0; teste 72 OK. Ninguém trocado |
| 6 | 2026-12-31 | 6,8 | 6,6 | 7,1 | 6,8 | Sombra das unidades estava escondida sob os pés (pequena e quase preta); agora elipse fria maior, na cor das sombras do cenário, também em NPCs e drops: o chão sob o pé escurece 11% → 38% (vídeo 6,5 / gráfico 7,0); abate múltiplo legível: com 3+ mortes, brilho creme parcial escalonado 1 quadro por corpo, no máx. 2 anéis no chão abaixo das unidades, onda da AoE abaixo do herói; pixels quase brancos no quadro do abate −92% (vídeo 7,0 / gráfico 6,5); som: ambiente −3 dB, ducking de combate −3 dB que volta em 1,6 s, no máx. 2 mortes iguais juntas, coleta sem rajada, golpe × fundo 9,6 → 11,3 dB (6,0). Revelação de filme julgada: ajuda (7,0), fica ligada. Teste 75 OK. Ninguém trocado. O CEO fez também o papel de gerente |

## 3D (desde o ciclo 7, 2027-01-01)

O 2D fica parado no ciclo 6 (tabela acima, histórico). Notas do 3D, julgadas no vídeo da branch `empresa-3d` (na nuvem o herói é a cápsula provisória, sem animação, e a renderização é por software).

| Ciclo | Data | Vídeo e animação | Som | Gráfico | Média | O que mudou |
|---|---|---|---|---|---|---|
| 7 (antes) | 2027-01-01 | 4,5 | 1,0 | 5,5 | 3,7 | Vila 3D do chat 3D: luz e sombra boas, mas muda (−91 dB), sem combate e fora do traçado do 2D |
| 7 | 2027-01-01 | 5,5 | 5,0 | 5,5 | 5,3 | Gravação dos jurados em 3D (`tests/empresa3d/demo_jurados_3d`, 6,0); **Eldoria 3D** lida de `maps.json`, `eldoria_kit.json` e do minimapa (148/148 props, 14 casas, muros, água, portais e spawn no lugar: fidelidade 8; 1ª versão 5,5 no vídeo, portão parecia atravessado; agente novo refez portão com vão, retorno do portal e gravação limpa: vídeo 6,0 / gráfico 6,0); **som do 3D** (`Som3D`: passos por chão, ambiente, rio posicional, vento, golpe: 6,0); **teste automático 3D** (Eldoria OK 27/0, robô chega aos 2 portais; vila OK 29/6 com 2 defeitos do chat 3D). O CEO fez o papel de gerente |

## Tetos previstos pelos jurados no ciclo 0

- Só com código: vídeo cerca de 7,3, som cerca de 7,2, gráfico cerca de 8,1.
- Do 8 ao 10: arte nova (herói 3D, chão pintado, efeitos desenhados, fonte própria), música de verdade e vozes.
