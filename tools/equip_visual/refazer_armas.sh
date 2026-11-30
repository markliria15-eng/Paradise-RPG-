set -e
cd /home/claude/equip_pilot; D=/mnt/user-data/uploads/Downloads
for c in guerreiro maga_de_fogo; do rm -rf /home/claude/equip_out/$c/cam_arma; done
O=/home/claude/equip_out/guerreiro/cam_arma; mkdir -p $O
python3 camadas.py $D/mg_guerreiro_arma_caminhada.png caminhada guerreiro arma $O
for j in 27 28 29 30 31 32 33 34 35; do python3 processar.py $j $D/j$j.png; done
O=/home/claude/equip_out/arqueiro/cam_arma2; rm -rf $O; mkdir -p $O
PV=/home/claude/markliria15-eng/paradise-rpg-/assets/sprites/equip_visual/arqueiro/pele
for f in parado caminhada dano ataque morte; do PELE=$PV python3 camadas.py $D/arco3_$f.png $f arqueiro arma $O; done
for c in guerreiro maga_de_fogo arqueiro; do python3 instalar.py $c; done
