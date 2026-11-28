#!/usr/bin/env bash
# Corrige touchpad com botões separados anunciado como clickpad (Linux Mint Cinnamon).
# Testado no VAIO VJFE42F11X (SYNA3602 0911:5288), Linux Mint 21.3.
#
#   sudo bash instalar.sh                   modelo testado
#   sudo bash instalar.sh --outro-modelo    outro PC: roda identificar.py antes
#   sudo bash instalar.sh --com-recarga     + recarrega o driver I2C no boot e pós-suspensão
#   sudo bash instalar.sh verificar         mostra o estado atual
#   sudo bash instalar.sh reverter          desfaz regra e recarga
set -euo pipefail

Q=/etc/libinput/local-overrides.quirks
SVC=/etc/systemd/system/vaio-touchpad-recarregar.service
HOOK=/usr/lib/systemd/system-sleep/vaio-touchpad
DMI=/sys/class/dmi/id/product_name
MODALIAS=/sys/class/dmi/id/modalias
AQUI=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# Padrões do modelo testado; --outro-modelo substitui pelos do aparelho atual.
NOME='SYNA3602:00 0911:5288*'
DMIMATCH='dmi:*svnPositivoBahia-VAIO:pnVJFE42F11X*'
MARCA=/var/lib/vaio-fe14-synaptics-removido
LOG=/var/log/touchpad_clickpad_fix.log
INI='# BEGIN vaio-fe14-clickpad'
FIM='# END vaio-fe14-clickpad'

erro() { echo "ERRO: $*" >&2; exit 1; }
passo() { echo; echo "==> $*"; }
instalado() { dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q 'install ok installed'; }
sem_bloco() { if [[ -f $Q ]]; then awk -v i="$INI" -v f="$FIM" '$0==i{s=1;next} $0==f{s=0;next} !s' "$Q"; fi; }

dependencias() {
    local faltam=() p
    for p in libinput-tools xserver-xorg-input-libinput; do
        instalado "$p" || faltam+=("$p")
    done
    if ((${#faltam[@]})); then
        apt-get update || echo "Aviso: 'apt-get update' falhou em algum repositório; tentando instalar."
        DEBIAN_FRONTEND=noninteractive apt-get install -y "${faltam[@]}" || erro "não instalou: ${faltam[*]}"
    else
        echo "Já instaladas."
    fi
}

remover_synaptics() {
    local pacotes sim extras
    mapfile -t pacotes < <(dpkg-query -W -f='${Package} ${Status}\n' 'xserver-xorg-input-synaptics*' 2>/dev/null |
        awk '/install ok installed/{print $1}')
    if ((${#pacotes[@]} == 0)); then echo "Driver synaptics não está instalado."; return; fi
    # Simula antes: só segue sozinho se nada além do synaptics for removido.
    sim=$(apt-get -s remove "${pacotes[@]}") || erro "o apt não conseguiu simular a remoção."
    extras=$(awk '$1=="Remv" && $2 !~ /synaptics/ {print $2}' <<<"$sim")
    [[ -z $extras ]] || erro "a remoção levaria junto: ${extras//$'\n'/ }. Nada foi removido."
    DEBIAN_FRONTEND=noninteractive apt-get remove -y "${pacotes[@]}"
    printf '%s\n' "${pacotes[@]}" > "$MARCA"
}

# $1 = "antiga" (libinput até 1.21) ou "nova" (1.22 em diante)
bloco() {
    printf '%s\n' "$INI" \
        '[Touchpad com botoes separados anunciado como clickpad]' \
        'MatchUdevType=touchpad' \
        "MatchName=$NOME" \
        "MatchDMIModalias=$DMIMATCH"
    if [[ $1 == antiga ]]; then
        printf '%s\n' 'AttrInputPropDisable=INPUT_PROP_BUTTONPAD' 'AttrEventCodeEnable=BTN_RIGHT'
    else
        printf '%s\n' 'AttrInputProp=-INPUT_PROP_BUTTONPAD' 'AttrEventCode=+BTN_RIGHT'
    fi
    echo "$FIM"
}

aplicar_regra() {
    local antes existia=0 resto sintaxe
    mkdir -p "$(dirname "$Q")"
    antes=$(mktemp)
    if [[ -f $Q ]]; then
        existia=1; cp "$Q" "$antes"
        [[ -f $Q.bak-vaio ]] || cp "$Q" "$Q.bak-vaio"
    fi
    resto=$(sem_bloco)
    # O próprio verificador do libinput instalado decide qual sintaxe vale.
    for sintaxe in antiga nova; do
        { if [[ -n $resto ]]; then printf '%s\n\n' "$resto"; fi; bloco "$sintaxe"; } > "$Q"
        chmod 644 "$Q"
        if libinput quirks validate >/dev/null 2>&1; then
            echo "Regra gravada (sintaxe $sintaxe)."
            rm -f "$antes"; return
        fi
    done
    if ((existia)); then cp "$antes" "$Q"; else rm -f "$Q"; fi
    rm -f "$antes"
    libinput quirks validate || true
    erro "o libinput recusou a regra; arquivo anterior restaurado."
}

ajustar_cinnamon() {
    local user=${SUDO_USER:-} uid chave valor falhou=0
    if [[ -z $user || $user == root ]]; then
        echo "Aviso: rode com sudo a partir do seu usuário, dentro do Mint, para ajustar a rolagem."
        return
    fi
    uid=$(id -u "$user")
    while read -r chave valor; do
        if sudo -u "$user" env "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$uid/bus" \
            gsettings set org.cinnamon.desktop.peripherals.touchpad "$chave" "$valor"; then
            echo "  $chave = $valor"
        else
            falhou=1
        fi
    done <<'EOF'
send-events enabled
two-finger-scrolling-enabled true
edge-scrolling-enabled false
tap-to-click true
EOF
    if ((falhou)); then echo "Aviso: ajuste o que faltou em Configurações > Mouse e touchpad."; fi
}

instalar_recarga() {
    local cmd='/sbin/modprobe -r i2c_hid_acpi && sleep 2 && /sbin/modprobe i2c_hid_acpi'
    cat > "$SVC" <<EOF
[Unit]
Description=Recarrega o touchpad I2C do VAIO FE14
After=multi-user.target

[Service]
Type=oneshot
ExecStartPre=/bin/sleep 6
ExecStart=/bin/sh -c '$cmd'

[Install]
WantedBy=multi-user.target
EOF
    mkdir -p "$(dirname "$HOOK")"
    # shellcheck disable=SC2016  # $1 deve ser gravado literalmente no hook
    printf '#!/bin/sh\n[ "$1" = post ] && { %s; }\nexit 0\n' "$cmd" > "$HOOK"
    chmod 755 "$HOOK"
    systemctl daemon-reload
    systemctl enable "$(basename "$SVC")"
}

# Troca caracteres que teriam significado especial no padrão do libinput.
literal() { printf '%s' "$1" | tr '*[]\\\n' '?????'; }

# Só libera outro aparelho se o teste interativo disser COMPATÍVEL.
detectar_outro_modelo() {
    local dados svn pn nome
    [[ -f $AQUI/identificar.py ]] || erro "identificar.py precisa estar na mesma pasta."
    python3 -c 'import evdev' 2>/dev/null || erro "instale antes: sudo apt install python3-evdev"
    python3 "$AQUI/identificar.py" || erro "o teste não confirmou o problema; nada alterado."
    # Entra na pasta do projeto para não importar um identificar.py de outro lugar.
    nome=$(cd "$AQUI" && python3 -B -c 'import identificar as i; print(i.find_touchpad().name)') ||
        erro "não consegui obter o nome do touchpad."
    dados=$(cat "$MODALIAS")
    svn=$(sed -n 's/.*:svn\([^:]*\):.*/\1/p' <<<"$dados")
    pn=$(sed -n 's/.*:pn\([^:]*\):.*/\1/p' <<<"$dados")
    [[ -n $nome && -n $svn && -n $pn ]] || erro "dados do modelo incompletos; nada alterado."
    NOME=$(literal "$nome")
    DMIMATCH="dmi:*svn$(literal "$svn"):*pn$(literal "$pn"):*"
}

instalar() {
    local modelo outro=$2
    modelo=$(cat "$DMI" 2>/dev/null || true)
    if [[ $outro == sim ]]; then
        detectar_outro_modelo
    else
        [[ $modelo == VJFE42F11X* ]] ||
            erro "modelo '$modelo' não foi testado. Rode identificar.py e use --outro-modelo."
    fi
    exec > >(tee -a "$LOG") 2>&1
    echo "---- $(date) ----"
    passo "1/4 Dependências";                 dependencias
    passo "2/4 Driver antigo do Xorg";        remover_synaptics
    passo "3/4 Botões do touchpad";           aplicar_regra
    passo "4/4 Rolagem e toque no Cinnamon";  ajustar_cinnamon
    if [[ $1 == sim ]]; then passo "Extra: recarga do driver"; instalar_recarga; fi
    echo
    echo "CONCLUÍDO. Reinicie o notebook. (Registro: $LOG)"
}

verificar() {
    echo "Modelo:    $(cat "$DMI" 2>/dev/null || echo '?')"
    echo "libinput:  $(libinput --version 2>/dev/null || echo 'libinput-tools ausente')"
    if instalado xserver-xorg-input-synaptics; then echo "synaptics: INSTALADO"; else echo "synaptics: ausente (certo)"; fi
    if [[ -f $Q ]] && grep -qF "$INI" "$Q"; then echo "regra:     presente"; else echo "regra:     AUSENTE"; fi
    if [[ -f $SVC ]]; then echo "recarga:   instalada"; else echo "recarga:   não instalada"; fi
}

reverter() {
    local resto pacotes
    if [[ -f $Q ]]; then
        resto=$(sem_bloco)
        if [[ -n $resto ]]; then printf '%s\n' "$resto" > "$Q"; else rm -f "$Q"; fi
    fi
    if [[ -f $SVC ]]; then systemctl disable "$(basename "$SVC")" || true; fi
    rm -f "$SVC" "$HOOK"
    systemctl daemon-reload
    if [[ -s $MARCA ]]; then
        mapfile -t pacotes < "$MARCA"
        apt-get install -y "${pacotes[@]}"
        rm -f "$MARCA"
    fi
    echo "Revertido. Reinicie. (Os ajustes de rolagem ficam em Mouse e touchpad.)"
}

[[ $EUID -eq 0 ]] || erro "rode com sudo."
acao=instalar recarga=nao outro=nao
for arg in "$@"; do
    case $arg in
        instalar|verificar|reverter) acao=$arg ;;
        --com-recarga) recarga=sim ;;
        --outro-modelo) outro=sim ;;
        *) erro "opção desconhecida: $arg" ;;
    esac
done
if [[ $acao == instalar ]]; then instalar "$recarga" "$outro"; else "$acao"; fi
