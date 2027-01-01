#!/usr/bin/env bash
# Teste automatico do Paradise 3D (robo jogador). Uso, na raiz do repositorio:
#   tests/empresa3d/RODAR_TESTE_3D.sh                                  # vila
#   tests/empresa3d/RODAR_TESTE_3D.sh --cena=res://jogo3d/eldoria_3d.tscn
# GODOT=/caminho/do/godot muda o executavel. Sai com 0 so se o teste passar E o log
# nao tiver "SCRIPT ERROR" nem "ERROR:". Log em $LOG (padrao: /tmp/teste_3d_<pid>.log).
set -u
cd "$(dirname "$0")/../.."
G="${GODOT:-/home/claude/tools/godot46/Godot_v4.6.3-stable_linux.x86_64}"
LOG="${LOG:-${TMPDIR:-/tmp}/teste_3d_$$.log}"
inicio=$(date +%s)
# --fixed-fps 60: cada quadro = 1/60 s de jogo, sem esperar o relogio (roda mais rapido que o tempo real)
"$G" --headless --fixed-fps 60 --path . res://tests/empresa3d/teste_3d.tscn -- --offline-test "$@" 2>&1 | tee "$LOG"
codigo=${PIPESTATUS[0]}
fim=$(date +%s)
erros=$(grep -cE "SCRIPT ERROR|ERROR:" "$LOG")
echo "---- RODAR_TESTE_3D: godot saiu com $codigo, $erros linha(s) de erro no log, $((fim - inicio)) s ----"
if [ "$erros" -gt 0 ]; then
  grep -nE "SCRIPT ERROR|ERROR:" "$LOG" | head -20
  exit 1
fi
exit "$codigo"
