# Animação do personagem: os 12 comandos (referência para o jogo 3D)

Fonte: reel `instagram.com/reel/DhlRKm9plQP` (créditos a @ezectech), visto quadro a quadro em 2026-12-31 no chat "Episódios do Paradise".
Ideia: "seu personagem anda igual robô? O problema não é a IA, é como você pede". Pedir um comando por vez, cada um com o nome técnico. O vídeo compara SEM e COM lado a lado.

| # | Nome técnico | O que faz (legenda do vídeo) | Como fazer no Godot 4.6 (sugestão) |
|---|---|---|---|
| 1 | Gait | calcanhar toca, ponta empurra | ciclo de andar com rolamento do pé (animação do Mixamo/Tripo já traz; conferir) |
| 2 | Foot locking | o pé gruda onde pousa | `SkeletonModifier3D`/IK de pé com raycast no chão; travar o pé apoiado enquanto o corpo passa |
| 3 | Counter-rotation | ombro gira contra o quadril | somar rotação oposta no `Spine1`/`Spine2` proporcional ao passo |
| 4 | Overlapping action | cabelo e pano chegam atrasados | `SpringBoneSimulator3D` (cachecol, capa, cabelo) com atraso e amortecimento |
| 5 | Additive lean | o corpo entra na curva (~13°) | inclinar o tronco pela velocidade angular ao virar (animação aditiva) |
| 6 | Stride warping | a passada estica e dispara | ajustar o tamanho da passada à velocidade real para o pé não "patinar" |
| 7 | Anticipation | agacha antes de pular | 0,1 a 0,15 s de agachar antes do impulso |
| 8 | Hang time | segura no topo do pulo | gravidade menor perto do ápice (curva de pulo) |
| 9 | Landing recovery | dobra o joelho e já sai | animação curta de aterrissagem que se mistura com a corrida |
| 10 | Hand IK | a mão encosta de verdade | IK de mão (`TwoBoneIK3D`/`SkeletonIK3D`) em parede, corrimão, alavanca |
| 11 | Inertialization | um movimento derrete no outro | transições do `AnimationTree` com cross-fade curto e blend por inércia |
| 12 | Active ragdoll | o golpe sobe do pé ao braço | `PhysicalBoneSimulator3D` parcial: o golpe recebido empurra os ossos de baixo para cima e volta para a animação |

Para o Paradise: começar por 1, 2, 4, 5 e 11 (andar e virar de forma natural), depois 7 a 9 (pulo), 10 e 12 (contato e golpe).
