#!/usr/bin/env python3
"""Verifica se este computador tem o problema: touchpad com botões físicos
separados que o kernel anuncia como clickpad, fazendo o libinput descartar o
botão direito.

SOMENTE LEITURA: não altera nada no sistema.

    sudo python3 identificar.py
"""
import os
import select
import subprocess
import sys
import time

try:
    import evdev
    from evdev import ecodes as e
except ImportError:
    evdev = None
    from types import SimpleNamespace
    e = None

BUTTONS = {272: "BTN_LEFT", 273: "BTN_RIGHT", 274: "BTN_MIDDLE"}

VERDICTS = {
    "compativel": (0, "COMPATÍVEL: botões separados anunciados como clickpad. A correção se aplica."),
    "sem_touchpad": (2, "Nenhum touchpad multitouch encontrado. O problema é de driver/kernel; esta correção não resolve."),
    "nao_clickpad": (3, "O touchpad não é anunciado como clickpad. A causa é outra; não aplique a correção."),
    "sem_btn_right": (3, "O touchpad não anuncia BTN_RIGHT. A causa é outra; não aplique a correção."),
    "clickpad_real": (3, "Há dedo na superfície ao clicar ou os dois lados geram o mesmo código: parece um clickpad de verdade.\n"
                         "Não aplique a correção. Tente: Mouse e touchpad > método de clique por áreas."),
    "codigos_trocados": (3, "Os botões enviam códigos deslocados/trocados. Esta correção não basta; veja o README."),
    "sem_sinal": (4, "Um dos botões não gerou sinal. Repita o teste; se persistir, o problema é anterior ao libinput."),
}


def classify(is_buttonpad, has_right, left, right):
    """left/right: (código, havia_dedo_na_superfície) ou None."""
    if not is_buttonpad:
        return "nao_clickpad"
    if left is None or right is None:
        return "sem_sinal"
    if left[1] or right[1] or left[0] == right[0]:
        return "clickpad_real"
    if left[0] != 272 or right[0] != 273:
        return "codigos_trocados"
    return "compativel" if has_right else "sem_btn_right"


def find_touchpad():
    for path in evdev.list_devices():
        dev = evdev.InputDevice(path)
        caps = dev.capabilities(absinfo=False)
        axes = caps.get(e.EV_ABS, [])
        props = dev.input_props()
        # INPUT_PROP_DIRECT = tela de toque; não é touchpad.
        if (e.ABS_MT_SLOT in axes and e.BTN_TOOL_FINGER in caps.get(e.EV_KEY, [])
                and e.INPUT_PROP_DIRECT not in props):
            return dev
        dev.close()
    return None


def events(dev, seconds):
    end = time.time() + seconds
    while time.time() < end:
        if select.select([dev.fd], [], [], max(0, end - time.time()))[0]:
            yield from dev.read()


def press(dev, label):
    while True:
        input(f"\nTIRE OS DEDOS do touchpad, aperte ENTER e depois pressione SÓ o botão {label} uma vez,\n"
              "sem deslizar nem apoiar outro dedo na superfície... ")
        for _ in events(dev, 0.4):
            pass
        if e.BTN_TOUCH not in dev.active_keys():
            break
        print("Ainda há um dedo no touchpad.")
    touching = False
    for ev in events(dev, 7):
        if ev.type == e.EV_KEY and ev.code == e.BTN_TOUCH and ev.value:
            touching = True
        if ev.type == e.EV_KEY and ev.code in BUTTONS and ev.value == 1:
            print(f"  recebido {BUTTONS[ev.code]}; dedo na superfície: {'sim' if touching else 'não'}")
            return ev.code, touching
    print("  nenhum sinal")
    return None


def read(path):
    try:
        with open(path) as f:
            return f.read().strip()
    except OSError:
        return "?"


def main():
    if evdev is None:
        sys.exit("Instale: sudo apt install python3-evdev")
    if os.geteuid() != 0:
        sys.exit("Rode com sudo (necessário para ler /dev/input).")
    # Só dados do modelo. Nada de número de série, UUID ou nome do computador.
    print("Fabricante:", read("/sys/class/dmi/id/sys_vendor"))
    print("Modelo:    ", read("/sys/class/dmi/id/product_name"))
    print("Kernel:    ", os.uname().release)
    try:
        print("libinput:  ", subprocess.run(["libinput", "--version"], capture_output=True, text=True).stdout.strip())
    except OSError:
        print("libinput:   (instale libinput-tools para ver a versão)")
    dev = find_touchpad()
    if not dev:
        code, text = VERDICTS["sem_touchpad"]
        print(f"\nRESULTADO [sem_touchpad]\n{text}")
        return code
    keys = dev.capabilities().get(e.EV_KEY, [])
    buttonpad = e.INPUT_PROP_BUTTONPAD in dev.input_props()
    print(f"Touchpad:   {dev.name}  ID {dev.info.vendor:04x}:{dev.info.product:04x}")
    print("Clickpad anunciado:", "sim" if buttonpad else "não")
    print("Botões anunciados: ", ", ".join(v for k, v in BUTTONS.items() if k in keys) or "nenhum")
    left = right = None
    if buttonpad:
        left = press(dev, "ESQUERDO")
        right = press(dev, "DIREITO")
    verdict = classify(buttonpad, e.BTN_RIGHT in keys, left, right)
    code, text = VERDICTS[verdict]
    print(f"\nRESULTADO [{verdict}]\n{text}")
    return code


if __name__ == "__main__":
    sys.exit(main())
