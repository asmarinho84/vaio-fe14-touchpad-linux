# Análise técnica

## Evidências no aparelho testado

VAIO VJFE42F11X, Linux Mint 21.3, kernel 6.8.0-149, libinput 1.20.0, driver `hid-multitouch`.

- Capacidades do nó multitouch: `BTN_LEFT`, `BTN_RIGHT`, propriedades `INPUT_PROP_POINTER` e `INPUT_PROP_BUTTONPAD`.
- Gravação com `libinput record`: dois contatos simultâneos; botão esquerdo enviou `BTN_LEFT` 3 vezes e o direito `BTN_RIGHT` 3 vezes, sem contato registrado na superfície (indício de botões separados).
- Após a correção, o libinput emitiu eventos `GESTURE_PINCH_UPDATE` e o usuário relatou tudo funcionando.
- Um primeiro diagnóstico detectou só 1 dedo; a gravação feita depois mostrou 2. A causa dessa diferença não foi determinada.

## Causa no libinput 1.20.0

Em `src/evdev-mt-touchpad-buttons.c`, quando o touchpad é clickpad, qualquer botão diferente de `BTN_LEFT` é descartado e registrado como defeito do kernel.

## Regra

| libinput | Sintaxe |
|---|---|
| 1.20 | `AttrInputPropDisable=INPUT_PROP_BUTTONPAD` e `AttrEventCodeEnable=BTN_RIGHT` |
| 1.25 | `AttrInputProp=-INPUT_PROP_BUTTONPAD` e `AttrEventCode=+BTN_RIGHT` |

O instalador testa as duas com `libinput quirks validate`. A regra usada no teste real tinha só a desativação da propriedade; a habilitação explícita de `BTN_RIGHT` foi acrescentada depois, para sistemas que tragam quirks que o desativem.

## Por que não portar o driver do Windows

Os drivers em uso no Windows para a coleção "HID-compliant mouse" (`Col01`) eram `mouhid.sys` e `mouclass.sys`, genéricos da Microsoft. Uma análise parcial (importações, textos e trechos desmontados) indicou tratamento de botões, eixos X/Y e rolagem de mouse, sem lógica de dedos ou gestos. Por inferência, os gestos passam por outra parte do Windows. No Linux, o equivalente fica com `hid-multitouch` e libinput. Os binários não são distribuídos neste repositório.
