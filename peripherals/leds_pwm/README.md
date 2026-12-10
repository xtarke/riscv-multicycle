# Controle de LEDs com PWM em VHDL: periférico `led_pwm` para o RISC-V

**Dispositivos Lógicos Programáveis** (IFSC), **Professor: Renan Augusto Starke**

| Versão | Autor | Semestre | O que foi feito |
|---|---|---|---|
| 1 (original) | Giovanna Liz Souza | 2025.2 | Controle de 4 LEDs com PWM de brilho fixo (10, 30, 60 e 90%) e animação "barrinha" por máquina de estados, isolado do processador |
| 2 (atual) | **Mateus Fontana Tatim** | 2026.2 (10/12/2026) | Melhoria do código original e integração ao softcore RISC-V como periférico de barramento: 10 canais com brilho programável, HAL em C, aplicação, testbench e síntese na DE10-Lite |

---

## Sumário
- **Versão 2: integração ao RISC-V (Mateus Fontana Tatim, 2026.2)**: [o que mudou](#o-que-mudou-na-versão-2), [melhorias](#melhorias-sobre-o-código-da-giovanna), [arquitetura](#arquitetura), [registradores](#registradores-slot-0x32), [arquivos](#arquivos), [simulação](#simulação), [síntese e placa](#síntese-e-placa), [aplicação](#aplicação-main_led_pwmc), [HAL](#hal)
- **Versão 1: projeto original (Giovanna Liz Souza, 2025.2)**: [Introdução](introducao.md), [Metodologia](metodologia.md), [Desenvolvimento](desenvolvimento.md), [Conclusão](conclusao.md)

---

## O que mudou na versão 2

**Autor:** Mateus Fontana Tatim (PLD 2026.2), atualizado em 10/12/2026.
**Base:** projeto original de Giovanna Liz Souza (PLD 2025.2), documentado em [Introdução](introducao.md), [Metodologia](metodologia.md), [Desenvolvimento](desenvolvimento.md) e [Conclusão](conclusao.md).

O projeto original era isolado: gerava 4 brilhos fixos em 4 LEDs, com a animação "barrinha" feita
por máquina de estados, sem comunicação com o processador. Na versão 2 o código da Giovanna foi
corrigido e melhorado, e o conjunto virou um periférico do softcore RISC-V: um programa em C escolhe
o brilho de cada um dos 10 LEDs da DE10-Lite, e a animação original continua disponível como modo
automático (`CTRL.AUTO`).

**Incrementos:**
- **10 canais PWM** com brilho programável de 8 bits (0 a 255) por LED, em vez de 4 valores fixos.
- **Periférico de barramento** (`led_pwm.vhd`): registradores `DUTY0..9` e `CTRL` mapeados em memória, no mesmo padrão dos periféricos do repositório.
- **Uma máquina de estados por canal** (`pwm_channel.vhd`, estados DESLIGADO/BAIXO/ALTO), com contador de 8 bits compartilhado.
- **Dois modos de operação:** manual (brilhos escritos pelo software) e automático (animação da Giovanna em hardware, com sentido configurável pelo bit `REGR`).
- **HAL em C** (`software/led_pwm/led_pwm.h/.c`) e **aplicação de demonstração** (`main_led_pwm.c`): KEY0 alterna o modo, SW0 inverte o sentido, HEX0 mostra o modo.
- **Testbench** no padrão da disciplina (`Codigo_fsm/testbench.vhd` + `script.do`).
- **Projeto de síntese** para a DE10-Lite em `sint/de10_lite/`.

Os arquivos `divisor_clock.vhd`, `fsm.vhd` e `pwm_gen.vhd` da pasta `Codigo_fsm` foram substituídos
pelas versões melhoradas. O cabeçalho de cada um registra a versão original (Giovanna) e as melhorias.

## Melhorias sobre o código da Giovanna

| Original | Problema | Agora |
|---|---|---|
| `divisor_clock` gera um novo clock (`clock_1hz`, na verdade 500 Hz) | clock derivado: atraso de roteamento e domínio de clock extra | gera um **pulso de enable** de 1 ciclo; tudo roda no clock do core |
| `pwm_gen` com 4 duties fixos (10/30/60/90%, contador 0..99) | brilho não programável | **10 canais**, duty de 8 bits escrito pelo software; uma FSM por canal (`pwm_channel`) |
| `fsm` com port map para `pwm_25`/`pwm_50`, sinais que não existem | **não compilava** | port map corrigido, FSM no padrão da disciplina (`fsmProcess` + `mooreProcess`), entradas `enable`/`step`/`progr_regr` |
| `integer` sem `range`, sem reset, `std_logic_arith` | registradores de 32 bits, estado inicial indefinido | `integer range`, reset assíncrono em tudo, só `numeric_std` |
| sem barramento | não conversa com o processador | `led_pwm.vhd`: registradores mapeados em memória no **slot 0x32** |

## Arquitetura

```
led_pwm (registradores + decodificação de endereço, padrão do gpio)
├── divisor_clock  div_pwm   -> tick (avança o contador do PWM)
├── divisor_clock  div_anim  -> step (avança a animação no modo AUTO)
├── fsm            animacao  -> duties da "barrinha" da Giovanna (LEDs 0..3)
├── mux AUTO                 -> duties do software ou da fsm
└── pwm_gen        gerador   -> contador de 8 bits compartilhado
    └── pwm_channel ×10      -> FSM DESLIGADO / BAIXO / ALTO por LED
```

Clock do core = 1 MHz, contador de 8 bits: `f_pwm = 1 MHz / 256 ≈ 3,9 kHz` (sem cintilação).

### FSM do `pwm_channel`

```
           en='1'                     tick, cont=255, duty/=0
DESLIGADO ───────► BAIXO (pwm=0) ─────────────────────────► ALTO (pwm=1)
    ▲                 ▲                                         │
    │ en='0'          └──────── tick, cont+1 >= duty ───────────┘
    └──── (de qualquer estado)
```

## Registradores (slot 0x32)

Base em C: `0x04000C80` (`PERIPH_BASE + 0x32*16*4`). VHDL: `MY_WORD_ADDRESS = x"0320"`.

| Offset (palavra) | Nome | Acesso | Descrição |
|---|---|---|---|
| 0 a 9 | `DUTY0..DUTY9` | R/W | bits [7:0]: brilho do LED *n* (0 = apagado, 255 = máximo) |
| 10 | `CTRL` | R/W | bit 0 `EN` (liga o PWM), bit 1 `AUTO` (animação em hardware), bit 2 `REGR` (sentido da animação) |

Reset: tudo em 0.

## Arquivos

| Arquivo | O que é |
|---|---|
| `Codigo_fsm/divisor_clock.vhd`, `Codigo_fsm/pwm_gen.vhd`, `Codigo_fsm/fsm.vhd` | código da Giovanna, melhorado |
| `Codigo_fsm/pwm_channel.vhd`, `Codigo_fsm/led_pwm.vhd` | novos |
| `Codigo_fsm/testbench.vhd`, `Codigo_fsm/script.do` | testbench do periférico (substitui o original) |
| `sint/de10_lite/` | top (`de10_lite.vhd`), PLL e projeto Quartus da DE10-Lite (core + gpio + displays + led_pwm), no mesmo padrão dos outros periféricos |
| `software/led_pwm/` | HAL (`led_pwm.h/.c`), aplicação (`main_led_pwm.c`) e `Makefile` |
| `memory/iodatabusmux.vhd` | 1 porta e 1 linha novas (`ddata_r_led_pwm when x"0032"`) |

## Simulação

No ModelSim/Questa, a partir de `Codigo_fsm`:

```
do script.do
```

O testbench faz o papel do core: escreve DUTY0..3 = 26, 77, 153, 230, liga o PWM (`CTRL = 1`),
lê o DUTY2 (`ddata_r` = 153), passa para o modo auto (`CTRL = 3`), inverte o sentido (`CTRL = 7`)
e desliga (`CTRL = 0`). O resultado é conferido nas formas de onda (`pwm_out`, `duty`,
`estado_animacao`, `estado_canal0`, `ddata_r`). Duração: 4 ms (no testbench a animação avança a cada
256 µs; na placa, a cada 0,5 s).

## Síntese e placa

1. Compilar o programa: `cd software/led_pwm && make sint_hex`. O `.hex` é copiado para
   `sint/de10_lite/software/quartus_blink.hex`, que é o arquivo carregado pelo `iram_quartus`
   (arquivo gerado, não versionado).
2. Abrir `sint/de10_lite/de10_lite.qpf` no Quartus e compilar.
3. Gravar o `.sof`. Alternativa sem recompilar o hardware: carregar o `.hex` pelo
   *In-System Memory Editor* e dar reset no SW9.

| Placa | Função |
|---|---|
| `LEDR0..9` | saídas PWM |
| `KEY0` | alterna entre o modo auto (animação da Giovanna) e o modo manual (duty escrito pelo C) |
| `SW0` | no modo auto, inverte o sentido da animação |
| `SW9` | reset |
| `HEX0` | modo atual (0 = auto, 1 = manual) |

## Aplicação (`main_led_pwm.c`)

O software só configura o periférico; a forma de onda e a animação são feitas pelo hardware.

- **Modo auto** (início, HEX0 = 0): `CTRL.AUTO = 1`, a animação da Giovanna roda nos LEDs 0 a 3. O SW0 inverte o sentido (`CTRL.REGR`).
- **Modo manual** (HEX0 = 1): `CTRL.AUTO = 0`, os LEDs 0 a 3 mostram os brilhos 10/30/60/90% que o programa escreveu em `DUTY0..3`. Prova que o duty é programável pelo software.
- O KEY0 alterna entre os dois modos e o HEX0 mostra o modo atual.

## HAL

```c
#include "led_pwm.h"

ledpwm_enable();          // CTRL.EN = 1
ledpwm_set(2, 128);       // LED2 com meio brilho
ledpwm_auto(1, 0);        // animação da Giovanna, sentido progressivo
ledpwm_disable();         // apaga tudo
```

## Trabalhos futuros

Prescaler configurável, efeitos em software (fade, varredura), fade em hardware, correção gama,
máscara por canal e interrupção ao fim da animação.
