"""Quadros de cada folha (linhas x colunas). Coluna 1 = parado de referencia (so conta na folha 'parado')."""
D = ['front', 'back', 'left']


def folhas(cl):
    return {
        'caminhada': [[f'{cl}_idle_{d}.png'] + [f'{cl}_walk_{d}_{i}.png' for i in range(1, 5)] for d in D],
        'ataque': [[f'{cl}_idle_{d}.png'] + [f'{cl}_attack_{d}_{i}.png' for i in range(1, 5)] for d in D],
        'parado': [[f'{cl}_idle_{d}.png'] + [f'{cl}_idle_{d}_{i}.png' for i in range(1, 5)] for d in D],
        'dano': [[f'{cl}_idle_{d}.png'] + [f'{cl}_hurt_{d}_{i}.png' for i in range(1, 5)] for d in D],
        'morte': [[f'{cl}_idle_{d}.png'] + [f'{cl}_death_{d}_{i}.png' for i in range(1, 5)] for d in D],
    }
