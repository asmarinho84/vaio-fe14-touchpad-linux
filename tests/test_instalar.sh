#!/usr/bin/env bash
# Simulação do instalador: caminhos temporários e comandos de sistema falsos.
# Não altera o computador. Precisa de root apenas porque o instalador exige.
set -euo pipefail
raiz=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/app"
sed -e "s#^Q=.*#Q=$T/local.quirks#" -e "s#^SVC=.*#SVC=$T/vaio-touchpad-recarregar.service#" \
    -e "s#^HOOK=.*#HOOK=$T/hook/h#" -e "s#^DMI=.*#DMI=$T/dmi#" -e "s#^MODALIAS=.*#MODALIAS=$T/modalias#" \
    -e "s#^MARCA=.*#MARCA=$T/marca#" -e "s#^LOG=.*#LOG=$T/log#" "$raiz/instalar.sh" > "$T/app/instalar.sh"

falso() { printf '#!/bin/sh\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
falso systemctl 'exit 0'
# shellcheck disable=SC2016
falso libinput '[ "$1" = --version ] && echo falso; exit 0'
falso dpkg-query "case \"\$*\" in *'synaptics*'*) [ -f $T/syn ] && echo 'xserver-xorg-input-synaptics install ok installed';; *synaptics) [ -f $T/syn ] && echo 'install ok installed';; *) echo 'install ok installed';; esac; exit 0"
falso apt-get "echo \"\$*\" >> $T/apt.log
case \$1 in -s) echo 'Remv xserver-xorg-input-synaptics [1]'; [ -f $T/perigo ] && echo 'Remv cinnamon [1]';; remove) rm -f $T/syn;; esac; exit 0"

rodar() { env -u SUDO_USER PATH="$T/bin:$PATH" bash "$T/app/instalar.sh" "$@" >"$T/saida" 2>&1; rc=$?; sleep 0.3; return $rc; }
falha() { echo "FALHOU: $1"; cat "$T/saida"; exit 1; }

echo VJFE42F11X-XXXXXX > "$T/dmi"
printf '[Outra]\nMatchName=a\n' > "$T/local.quirks"
touch "$T/syn"
rodar --com-recarga || falha "instalação"
rodar --com-recarga || falha "segunda instalação"
[[ $(grep -c '^# BEGIN' "$T/local.quirks") == 1 ]] || falha "bloco duplicado"
grep -qx 'MatchName=SYNA3602:00 0911:5288\*' "$T/local.quirks" || falha "nome"
rodar reverter || falha "reverter"
[[ $(cat "$T/local.quirks") == $'[Outra]\nMatchName=a' ]] || falha "regra alheia não preservada"

touch "$T/syn" "$T/perigo"; : > "$T/apt.log"
rodar && falha "deveria bloquear remoção perigosa"
grep -q '^remove' "$T/apt.log" && falha "removeu mesmo assim"
rm -f "$T/perigo" "$T/syn"

echo OutroNotebook > "$T/dmi"
rodar && falha "deveria recusar modelo não testado"

# --outro-modelo: identificador falso aprovando e depois reprovando
cat > "$T/app/identificar.py" <<'PY'
import os, sys
class _D: name = "ACME0001:00 1234:5678 Touchpad"
def find_touchpad(): return _D()
if __name__ == "__main__": sys.exit(int(os.environ.get("VEREDITO", "0")))
PY
mkdir -p "$T/py"; : > "$T/py/evdev.py"; export PYTHONPATH="$T/py"
echo 'dmi:bvnX:bvr1:svnAcmeInc.:pnBook(14):pvr1:' > "$T/modalias"
VEREDITO=3 rodar --outro-modelo && falha "instalou com teste reprovado"
VEREDITO=0 rodar --outro-modelo || falha "outro modelo"
grep -qx 'MatchName=ACME0001:00 1234:5678 Touchpad' "$T/local.quirks" || falha "nome do outro modelo"
grep -qx 'MatchDMIModalias=dmi:\*svnAcmeInc.:\*pnBook(14):\*' "$T/local.quirks" || falha "DMI"
echo "instalador: todos os cenários passaram"
