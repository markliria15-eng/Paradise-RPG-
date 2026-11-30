"""Pedido do mapa de partes do corpo (corpo de roupa de baixo pintado por parte, cores lisas).
Uso: python3 prompts_partes.py <classe> <folha>"""
import sys
cl, folha = sys.argv[1], sys.argv[2]
rows = 2 if folha == 'agachado' else 3
fundo = 'magenta chapado #FF00FF puro' if cl == 'arqueiro' else 'verde chapado #00FF00 puro'
ferr = ''
if folha == 'golpes':
    ferr = ' As ferramentas (martelo, picareta, machado) ficam BRANCAS #FFFFFF.'
if folha == 'agachado':
    ferr = ' A erva e o pilao ficam BRANCOS #FFFFFF.'
print(f"Crie uma imagem: redesenhe a sprite sheet de pixel art da imagem 1 EXATAMENTE na mesma grade (5 colunas x {rows} linhas, "
      f"mesmas posicoes das celulas, mesmo tamanho, mesmas poses, mesma silhueta). Transforme cada personagem num MAPA DE CORES das "
      f"partes do corpo, cada parte com UMA cor lisa, sem sombra, sem contorno preto e sem detalhe: "
      f"cabeca inteira (cabelo, rosto e orelhas) VERMELHO #FF0000; pescoco, peito, barriga e costas"
      f"{' (e o top)' if cl == 'maga_de_fogo' else ''} AMARELO #FFFF00; o calcao/short LARANJA #FF8000; os dois bracos inteiros (ombro, braco, cotovelo, antebraco e mao) "
      f"AZUL #0000FF; as duas pernas inteiras (coxa, joelho, canela e pe) CIANO #00FFFF.{ferr} "
      f"A divisa entre as partes deve seguir a anatomia (o braco termina no ombro, a perna comeca na barra do calcao, o calcao comeca na cintura). "
      f"Fundo {fundo}, sem texto, sem bordas.")
