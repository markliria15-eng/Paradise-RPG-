"""Pedido do ciclo de caminhada de verdade (pernas trocando) no corpo de roupa de baixo.
Uso: python3 prompts_andar.py <classe>"""
import sys
cl = sys.argv[1]
fundo = 'magenta chapado #FF00FF puro' if cl == 'arqueiro' else 'verde chapado #00FF00 puro'
QUEM = {'guerreiro': 'o MESMO jovem guerreiro de cueca boxer marrom-clara, descalco',
        'arqueiro': 'o MESMO jovem arqueiro de cueca boxer verde-escura, descalco',
        'maga_de_fogo': 'a MESMA jovem maga de short e top vermelho-escuros, descalca'}[cl]
print(f"Crie uma imagem: redesenhe a sprite sheet de pixel art da imagem 1 EXATAMENTE na mesma grade (5 colunas x 3 linhas, "
      f"mesmas posicoes das celulas, mesmo tamanho do personagem, mesmo rosto, cabelo, corpo e roupa, mesmo estilo). E {QUEM}, maos vazias. "
      f"Linha 1 de frente, linha 2 de costas, linha 3 de lado olhando para a esquerda. Coluna 1: parado, igual a imagem 1. "
      f"Colunas 2 a 5: um CICLO DE CAMINHADA DE VERDADE em que as pernas TROCAM, como uma pessoa andando: "
      f"coluna 2 = passo com a perna DIREITA na frente e a esquerda atras; coluna 3 = passagem, a perna esquerda passando por baixo do corpo; "
      f"coluna 4 = passo com a perna ESQUERDA na frente e a direita atras (o contrario da coluna 2); coluna 5 = passagem, a perna direita passando. "
      f"Os bracos balancam ao contrario das pernas. De frente e de costas, o pe que vai a frente aparece mais abaixo e o outro levantado, "
      f"e eles trocam de lado entre a coluna 2 e a coluna 4. De lado, na coluna 2 a perna de perto da camera vai a frente e na coluna 4 a perna de longe vai a frente. "
      f"As colunas 2 e 4 NAO podem ser iguais. Fundo {fundo}, sem sombra no chao, sem texto, sem bordas, sem numeros.")
