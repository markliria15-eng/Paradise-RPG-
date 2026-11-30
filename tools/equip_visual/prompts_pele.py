"""Pedido ao ChatGPT da folha 'roupa de baixo' (sem armadura) de uma classe.
Uso: python3 prompts_pele.py <classe> <folha> [com_modelo 0/1]"""
import sys
cl, folha = sys.argv[1], sys.argv[2]
com_modelo = len(sys.argv) > 3 and sys.argv[3] == '1'
rows = 2 if folha == 'agachado' else 3
fundo = 'magenta chapado #FF00FF puro' if cl == 'arqueiro' else 'verde chapado #00FF00 puro'

QUEM = {
    'guerreiro': ("E o MESMO jovem guerreiro (mesmo rosto, mesmo cabelo castanho, mesmo corpo e mesma altura), "
                  "mas SEM ARMADURA: usando apenas uma cueca boxer simples de tecido marrom-claro, peito, bracos e "
                  "pernas a mostra, descalco. Sem capa, sem cinto, sem luvas, sem botas."),
    'arqueiro': ("E o MESMO jovem arqueiro (mesmo rosto, mesmo cabelo castanho, mesmo corpo e mesma altura), "
                 "mas SEM A ROUPA DE ARQUEIRO: usando apenas uma cueca boxer simples de tecido verde-escuro, peito, "
                 "bracos e pernas a mostra, descalco. Sem capa, sem capuz, sem aljava, sem cinto, sem luvas, sem botas."),
    'maga_de_fogo': ("E a MESMA jovem maga (mesmo rosto, mesmo cabelo castanho longo e ondulado, mesmo corpo e mesma "
                     "altura), mas SEM O VESTIDO DE MAGA: usando apenas um short curto de tecido simples vermelho-escuro "
                     "e um top de tecido simples vermelho-escuro (roupa discreta de jogo para todas as idades), bracos, "
                     "barriga e pernas a mostra, descalca. Sem vestido, sem mangas, sem joias."),
}
MAOS = {
    'guerreiro': "MAOS VAZIAS: sem espada e sem escudo.",
    'arqueiro': "MAOS VAZIAS: sem arco e sem flechas.",
    'maga_de_fogo': "MAOS VAZIAS: sem cajado e sem fogo nas maos.",
}
DIRS = "Linha 1 de frente, linha 2 de costas, linha 3 de lado olhando para a esquerda."
LINHAS = {
    'caminhada': DIRS + " Coluna 1 parado e colunas 2 a 5 os 4 quadros da caminhada.",
    'parado': DIRS + " Coluna 1 parado e colunas 2 a 5 os 4 quadros da respiracao parado.",
    'ataque': DIRS + " Coluna 1 parado e colunas 2 a 5 os 4 quadros do golpe, com o mesmo movimento de braco mas de maos vazias.",
    'dano': DIRS + " Coluna 1 parado e colunas 2 a 5 os 4 quadros recebendo dano.",
    'morte': DIRS + " Coluna 1 parado e colunas 2 a 5 os 4 quadros caindo morto no chao (nada cai das maos).",
    'golpes': ("Todas as linhas de lado olhando para a esquerda. Coluna 1 parado; linha 1 colunas 2 a 5 martelando na "
               "bigorna, linha 2 minerando com picareta, linha 3 cortando arvore com machado. Aqui o personagem SEGURA "
               "a ferramenta de trabalho igual a da imagem 1 (martelo, picareta, machado)."),
    'agachado': ("Todas as linhas de lado olhando para a esquerda. Coluna 1 parado; linha 1 colunas 2 a 5 agachado "
                 "colhendo erva, linha 2 agachado moendo ervas no pilao (mantenha a erva e o pilao iguais aos da imagem 1)."),
}
maos = '' if folha in ('golpes', 'agachado') else ' ' + MAOS[cl]
modelo = ' O visual da roupa e do corpo tem que ser IGUAL ao da imagem 2.' if com_modelo else ''
print(f"Crie uma imagem: redesenhe a sprite sheet de pixel art da imagem 1 EXATAMENTE na mesma grade (5 colunas x {rows} "
      f"linhas, mesmas posicoes das celulas, mesmo tamanho do personagem, mesmas poses e mesmo angulo de camera em cada "
      f"quadro). {QUEM[cl]}{maos}{modelo} {LINHAS[folha]} Fundo {fundo}, sem sombra no chao, sem texto, sem bordas, sem numeros.")
