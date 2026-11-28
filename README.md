# VAIO FE14: correção do touchpad no Linux Mint

Correção para notebooks em que o touchpad tem **botões físicos separados**, mas é anunciado ao Linux como **clickpad**. Com isso o **botão direito não funciona**.

> **English summary:** fixes a touchpad with separate physical buttons that is wrongly flagged `INPUT_PROP_BUTTONPAD`, so libinput drops `BTN_RIGHT`. Run `identificar.py` (read-only) to check whether your machine is affected.

## Compatibilidade

| Item | Situação |
|---|---|
| VAIO **VJFE42F11X**, `SYNA3602:00 0911:5288`, Linux Mint 21.3, kernel 6.8.0-149, libinput 1.20.0 | A correção (remover `synaptics`, retirar a marcação de clickpad e ativar rolagem/toque) funcionou no aparelho real |
| `instalar.sh` e `identificar.py` na forma publicada aqui | Testados em simulação; **ainda não executados em hardware real** |
| libinput 1.25 | Somente a sintaxe da regra foi validada |
| Outros computadores | Experimental: só após o resultado `compativel` do identificador |
| Outras distribuições | Não testadas. O instalador usa `apt` e os ajustes de rolagem são do Cinnamon |

## Sintomas

- O botão direito físico não faz nada; o esquerdo funciona.
- Rolagem com dois dedos (vertical/horizontal) ou pinça não funcionam bem.
- O log do Xorg/libinput pode mostrar `received BTN_RIGHT button event on a clickpad`.

Sintomas parecidos podem ter outras causas. Por isso, **identifique antes de corrigir**.

## Passo a passo

### 1. Baixe o projeto

```bash
sudo apt update
sudo apt install git python3-evdev libinput-tools
git clone https://github.com/asmarinho84/vaio-fe14-touchpad-linux.git
cd vaio-fe14-touchpad-linux
```

Tenha um **mouse USB** por perto.

### 2. Identifique o problema (não altera nada)

```bash
sudo python3 identificar.py
```

Siga as instruções: **tire os dedos do touchpad** antes de apertar cada botão.

| Resultado | Significado | O que fazer |
|---|---|---|
| `compativel` | Botões separados marcados como clickpad | Siga para o passo 3 |
| `nao_clickpad` / `sem_btn_right` | A causa é outra | Não instale |
| `clickpad_real` | A superfície é que clica | Não instale; use o método de clique "por áreas" |
| `codigos_trocados` | Botões enviam códigos errados | Não instale; veja [Projetos relacionados](#projetos-relacionados) |
| `sem_sinal` | O botão não chega ao kernel | Repita; se persistir, é problema de driver/hardware |
| `sem_touchpad` | Sem multitouch | Veja [Solução de problemas](#solução-de-problemas) |

### 3. Instale

No **modelo testado** (VJFE42F11X):

```bash
sudo bash instalar.sh
```

Em **outro computador** com resultado `compativel`:

```bash
sudo bash instalar.sh --outro-modelo
```

Esse modo repete o teste e só continua se o resultado for `compativel`. A regra fica limitada ao nome do seu touchpad e ao seu modelo.

**Reinicie o computador.**

O instalador:

1. instala `libinput-tools` e `xserver-xorg-input-libinput`, se faltarem;
2. remove o driver `xserver-xorg-input-synaptics` (para sem remover se o `apt` fosse levar outro pacote junto);
3. grava uma regra em `/etc/libinput/local-overrides.quirks`, preservando as suas, e a valida;
4. ativa toque e rolagem com dois dedos no Cinnamon.

### 4. Confira

- [ ] Botão esquerdo e direito
- [ ] Rolagem vertical e horizontal
- [ ] Pinça: `sudo libinput debug-events | grep PINCH` (Ctrl+C para sair)
- [ ] Tudo continua após reiniciar e após suspender

Se aparecer `PINCH` mas a tela não ampliar, o gesto está chegando ao libinput; falta o suporte ou a configuração no programa ou nos Gestos do ambiente.

## Comandos

| Comando | Função |
|---|---|
| `sudo bash instalar.sh` | Instala no modelo testado |
| `sudo bash instalar.sh --outro-modelo` | Instala em outro PC, após o teste |
| `sudo bash instalar.sh --com-recarga` | Também recarrega `i2c_hid_acpi` no boot e após suspensão |
| `sudo bash instalar.sh verificar` | Mostra o estado atual |
| `sudo bash instalar.sh reverter` | Remove regra e recarga; reinstala o `synaptics` se o instalador o removeu |

As opções `--com-recarga` e `--outro-modelo` podem ser usadas juntas. `reverter` não desfaz os ajustes de toque e rolagem. Registro: `/var/log/touchpad_clickpad_fix.log`.

## Solução de problemas

**Sem multitouch, só 1 dedo, ou o touchpad para após ligar/suspender.** Teste a recarga manual (reinicia também outros dispositivos que usem o módulo, como tela de toque):

```bash
sudo modprobe -r i2c_hid_acpi && sleep 2 && sudo modprobe i2c_hid_acpi
```

Se resolver, instale com `--com-recarga`.

**Ainda falha.** Abra uma [issue](../../issues) com a saída do `identificar.py`. Opcionalmente, grave os sinais com `sudo libinput record /dev/input/eventN > toque.yml`. **Revise o arquivo antes de publicar**: ele contém dados do modelo do aparelho. Não digite senhas durante gravações.

## Como funciona

O kernel anuncia `INPUT_PROP_BUTTONPAD`. Em clickpads, o libinput 1.20 ignora todo botão que não seja `BTN_LEFT`. A regra retira essa marcação **somente** no touchpad e modelo selecionados. Não há daemon de remapeamento. Detalhes em [docs/analise-tecnica.md](docs/analise-tecnica.md).

## Testes

```bash
python3 -m unittest tests/test_identificar.py
sudo bash tests/test_instalar.sh   # simulação: não altera o sistema
```

## Projetos relacionados

Abordagens diferentes para o mesmo ID de touchpad, úteis se os seus códigos forem outros (não foram testadas aqui):

- [ThHSzR/positivo-vaio-vjfe-touchpad-linux-fix](https://github.com/ThHSzR/positivo-vaio-vjfe-touchpad-linux-fix) (códigos deslocados)
- [AZIT0/syna3602-fix](https://github.com/AZIT0/syna3602-fix)

## Aviso e licença

Use por sua conta e risco. Projeto independente, sem vínculo com VAIO, Positivo, Synaptics, Microsoft ou Linux Mint. Licença [MIT](LICENSE).
