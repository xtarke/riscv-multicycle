# DAC PDM de 1ª ordem com FIFO

Periférico de conversão digital-analógica para o RISC-V multiciclo. A amostra de 16 bits
vira um fluxo de **1 bit** por modulação por densidade de pulsos (PDM, também chamada de
sigma-delta de 1ª ordem). Um filtro RC passa-baixas externo recupera o sinal analógico.

Projeto final da disciplina de Dispositivos Lógico-Programáveis (PLD22109, IFSC, 2026.2).
Autor: Matheus de Lima Locatelli.

![Senoide de 100 Hz gerada pelo DAC](img/osc_senoide.jpg)

*Senoide de 100 Hz na DE10-Lite. Amarelo (CH1): saída do filtro RC. Ciano (CH2): fluxo PDM direto do pino.*

## Visão geral

```mermaid
flowchart LR
    CPU["RISC-V<br/>barramento de dados"] --> BUS["dac_bus<br/>CTRL · DATA · STATUS · DIV"]
    BUS -- "DATA: push" --> FIFO["fifo<br/>16 x 16 bits"]
    TICK["tick<br/>fs = clk / DIV"] -- "pop" --> FIFO
    FIFO -- "amostra" --> DAC["dac<br/>acumulador de 16 bits"]
    TICK -- "tick_fs" --> DAC
    DAC -- "dac_out (1 bit)" --> RC["filtro RC"] --> VOUT(("saída analógica"))
```

O software escreve amostras no registrador `DATA`. Elas entram na FIFO e saem uma a cada
`tick`, na taxa de amostragem `fs = clk / DIV`. O modulador roda no `clk` do sistema e
precisa de uma nova amostra só a cada `tick`.

### Como o modulador funciona (`dac.vhd`)

A cada borda de clock:

```
soma     = acumulador + amostra        (N + 1 bits)
acumulador <= soma[N-1:0]              (parte baixa)
dac_out    <= soma[N]                  (carry = bit de saída)
```

A fração de bits em `1` no fluxo é `amostra / 2^N` (`N = 16`). Amostra `0x0000` dá saída
sempre em `0`, `0x8000` dá 50 % de bits em `1`, e `0xFFFF` fica quase sempre em `1`. O filtro
RC faz a média desse fluxo, e a tensão média é proporcional à amostra.

## Arquivos

| Arquivo | Função |
|---|---|
| `dac.vhd` | Modulador PDM: acumulador com carry (`generic N`, 16 bits no `dac_bus`) |
| `tick.vhd` | Divisor de clock que gera `tick_fs`, com `fs = clk / DIV` |
| `fifo.vhd` | FIFO circular (`FIFO_SIZE = 16`, 16 bits) com `empty`, `full` e `level` |
| `dac_bus.vhd` | Interface com o barramento do core: registradores, underrun e interrupção |
| `tb_tick`, `tb_fifo`, `tb_dac`, `tb_dac_bus` (`.vhd` e `.do`) | Testbenches e scripts do Questa/ModelSim |
| `dac_calc.py` | Calculadora: DIV, fc, ganho, ripple, degraus e o valor de `dac_wave_set_amplitude` para uma tensão desejada |
| `../../software/dac/` | Driver em C (`dac.c/.h`), gerador de formas de onda (`dac_wave.c/.h`) e exemplo (`main_dac.c`) |

## Mapa de registradores

Endereçamento por palavra, a partir de `MY_WORD_ADDRESS`. No C, a struct `DAC_TYPE`
(`software/dac/dac.h`) já tem os campos nesta ordem.

| Offset | Registrador | Acesso | Bits |
|:---:|---|:---:|---|
| `+0` | `CTRL` | leitura/escrita | `bit0` = enable (liga o tick), `bit1` = habilita interrupção |
| `+1` | `DATA` | escrita | amostra de 16 bits, offset binário (0 a 65535); cada escrita faz um *push* na FIFO |
| `+2` | `STATUS` | leitura | `bit0` = empty, `bit1` = full, `bit2` = underrun, `bits 15..8` = nível da FIFO |
| `+3` | `DIV` | leitura/escrita | divisor de 16 bits: `fs = clk / DIV` (com `DIV = 0` não há tick) |

- **Underrun:** ocorre quando há um tick com a FIFO vazia. O flag fica em `STATUS.bit2` e
  **é limpo ao ler o `STATUS`**.
- **Interrupção:** `dac_interrupt(0)` sobe quando `CTRL.bit0` e `CTRL.bit1` estão ligados e o
  nível da FIFO está abaixo de `FIFO_SIZE / 4` (4 amostras). No top de exemplo da DE10-Lite
  a saída não está ligada ao vetor de interrupções (`dac_interrupt => open`) e o driver
  usa *polling* em `STATUS.full`.

### Endereço no sistema

O DAC usa o índice **31** do espaço de periféricos. O mesmo valor aparece em três lugares:

| Onde | Valor |
|---|---|
| `software/_core/hardware.h` | `DAC_BASE_ADDRESS` = `PERIPH_BASE + 31*16*4` |
| `memory/iodatabusmux.vhd` (`daddress(19 downto 4)`) | `ddata_r_dac when x"001F"` |
| Instância `dac_inst` no top | `MY_CHIPSELECT => "10"`, `MY_WORD_ADDRESS => x"01F0"` |

## Integração com o restante do repositório

Além dos arquivos novos em `peripherals/dac` e `software/dac`, o periférico mexe em:

- `software/_core/hardware.h`: define `DAC_BASE_ADDRESS`.
- `memory/iodatabusmux.vhd`: nova porta `ddata_r_dac` e a entrada `x"001F"`. A porta tem valor
  padrão `'0'`, então os projetos que não usam o DAC continuam compilando sem alteração.
- `peripherals/gpio/sint/de10_lite/de0_lite.vhd` e `de10_lite.qsf`: instância do `dac_bus` e
  arquivos do DAC no projeto Quartus. A saída do DAC está em `ARDUINO_IO(7)`.

## Driver e exemplo em C (`software/dac`)

```c
#include "dac_wave.h"

int main(void)
{
    dac_wave_init(2000);           // fs = 2 kHz  (DIV = 500)
    dac_wave_set_amplitude(32767); // amplitude máxima (0 a 32767)
    dac_sine(100);                 // senoide de 100 Hz

    while (1)
        dac_wave_process();        // gera e envia a próxima amostra
}
```

| Função | O que faz |
|---|---|
| `dac_init(div)` | Escreve `DIV` e liga o DAC (`CTRL.enable`) |
| `dac_write(sample)` | Espera haver vaga na FIFO e escreve a amostra |
| `dac_level()` / `dac_underrun()` | Nível da FIFO e flag de underrun |
| `dac_wave_init(fs_hz)` | Calcula `DIV = DAC_CLK_HZ / fs` e inicializa (fs de 100 Hz a 100 kHz) |
| `dac_sine/square/triangle/saw(freq_hz)` | Escolhe a forma de onda e a frequência |
| `dac_wave_set_amplitude(amp)` | Amplitude de 0 a 32767 em torno de 32768 |
| `dac_wave_process()` | Gera a próxima amostra (acumulador de fase de 32 bits, tabela de seno de 256 pontos) |

`DAC_CLK_HZ` (em `dac_wave.h`) é `1 000 000`: no projeto `gpio/sint/de10_lite` o PLL gera
`clk = 1 MHz` (50 MHz ÷ 50). Ajuste esse valor se usar outro clock.

### Compilar

O alvo padrão do `Makefile` gera `quartus_main_dac.hex`, que se carrega na memória de
instruções como nos outros exemplos. O `Makefile` lê o prefixo do toolchain da variável de
ambiente `RISCV_TOOLS_PREFIX`:

```sh
cd software/dac
export RISCV_TOOLS_PREFIX=/caminho/do/xpack-riscv-none-embed-gcc/bin/riscv-none-embed-
make
```

`make sint` compila o projeto Quartus `peripherals/gpio/sint/de10_lite` e `make fpga` grava
o `.sof` na placa.

## Simulação

Os scripts usam caminhos relativos. No Questa/ModelSim, entre na pasta do DAC e rode:

```tcl
cd peripherals/dac
do tb_tick.do       ;# divisor de clock
do tb_fifo.do       ;# FIFO
do tb_dac.do        ;# modulador PDM
do tb_dac_bus.do    ;# barramento completo (escrita/leitura, FIFO, underrun, interrupção)
```

## Teste na placa (DE10-Lite)

Montagem: a saída `ARDUINO_IO(7)` alimenta um filtro RC passa-baixas de 1ª ordem
(R = 1 kΩ, C = 100 nF, ou seja, fc ≈ 1,59 kHz), com a referência no GND da placa.
CH2 do osciloscópio mede o pino direto, e CH1 mede o nó entre R e C.

![Montagem na bancada](img/montagem_bancada.jpg)

![Detalhe do filtro RC na protoboard](img/filtro_rc.jpg)

Medições de 03/12/2026, no osciloscópio Tektronix TBS 1062, com `fs = 2 kHz` (20 amostras por
período) e ondas de 100 Hz. Base de tempo de 2,5 ms/div, CH1 em 1 V/div e CH2 em 2 V/div.

| Forma de onda | Frequência medida (CH1) | Observação |
|---|:---:|---|
| Senoide | 100,005 Hz | Os degraus de `1/fs` aparecem na saída filtrada, e a densidade de pulsos acompanha a amplitude |
| Dente de serra | 99,9994 Hz | Rampa crescente com queda abrupta |
| Quadrada | 99,9990 Hz | No extremo, o PDM fica em nível constante (0 ou 1); nível alto de ≈ 3,36 V |

Em todas, os cursores marcam Δt = 10,00 ms, ou seja, 100,0 Hz, igual ao programado.

![Dente de serra de 100 Hz](img/osc_dente_serra.jpg)

![Onda quadrada de 100 Hz](img/osc_quadrada.jpg)

## Projeto do filtro RC

O pino `dac_out` entrega um fluxo de bits de 3,3 V (Vdd) cuja média é `Vdd · amostra / 65536`.
O filtro passa-baixas tira essa média. Esta seção mostra como escolher R e C para uma dada
configuração. Os valores marcados como *simulado* vêm de simulação do modulador em Python
(modelo do `dac.vhd` + filtro RC), e **não foram medidos na placa**. As únicas medições
reais são as três da seção anterior.

### Fórmulas

| Grandeza | Fórmula |
|---|---|
| Frequência de corte | `fc = 1 / (2π·R·C)` |
| Ganho e fase em `f` (por estágio) | `\|H\| = 1 / √(1 + (f/fc)²)`, `fase = −atan(f/fc)` |
| Ripple do PDM (pico a pico, pior caso, 1 estágio) | `≈ Vdd / (R·C·clk) = 2π·Vdd·fc/clk` |
| Degraus da amostragem (pico a pico na saída, estimativa) | `≈ π · Vpp · (fsig/fs) · \|H(fs − fsig)\|` |
| Queda do segurador de ordem zero | ganho × `sinc(fsig/fs)` |

O ripple é o quanto o capacitor se move em **um** período de clock. Em simulação, o pior caso
ficou entre 5,7 e 6,3 vezes `Vdd·fc/clk` para `fc` de 339 Hz a 33,9 kHz e clock de 1 e 50 MHz.
Os degraus vêm do fato de que cada amostra é mantida por `1/fs`: aparecem imagens do sinal em
`fs ± fsig`, e o filtro precisa atenuá-las.

### Regras de projeto (1 estágio RC)

1. **`fc ≥ 3 · fsig`**: o ganho em `fsig` fica acima de 0,95 (perda de 0,5 dB).
2. **`fc ≤ clk / 314`**: o ripple do PDM fica abaixo de 2 % de Vdd (66 mV pico a pico).
3. **Degraus pequenos**: use `fs` alto (de 20 a 50 amostras por período) ou um `fc` menor.
4. **R ≥ 330 Ω**, para não sobrecarregar o pino. Escolha C (por exemplo, de 10 a 100 nF) e
   calcule `R = 1 / (2π · fc · C)`.
5. **Carga**: o filtro só vale com carga de alta impedância (≫ R, como a ponta de prova do
   osciloscópio). Para áudio, amplificador ou qualquer carga baixa, coloque um seguidor com
   amp-op depois do RC. O sinal tem offset de Vdd/2 = 1,65 V, então use um capacitor de
   acoplamento se a carga for AC.

As regras 1 e 2 juntas dão `fsig ≤ clk / 940`. Com `clk = 1 MHz` e um único estágio RC, isso
limita o sinal a **cerca de 1 kHz**. Acima disso, é preciso um clock de modulador mais alto,
um filtro de 2ª ordem, ou aceitar mais ripple.

### Calculadora

`dac_calc.py` aplica essas fórmulas e já devolve o valor de `dac_wave_set_amplitude` para uma
tensão pico a pico desejada **na saída do filtro**:

```sh
cd peripherals/dac
python3 dac_calc.py --fs 2000 --fsig 100 --r 1000 --c 100e-9 --vpp 2.0   # montagem das fotos
python3 dac_calc.py --fs 1000 --fsig 3 --fc 300 --c 100e-9 --vpp 2.0     # calcula o R para fc = 300 Hz
python3 dac_calc.py --clk 50e6 --fs 100000 --fsig 10000 --r 1000 --c 4.7e-9 --stages 2
```

### A montagem usada (R = 1 kΩ, C = 100 nF, clk = 1 MHz)

| Caso (senoide de 100 Hz) | Ganho | Ruído do PDM (pico a pico) | Degraus (pico a pico) |
|---|:---:|:---:|:---:|
| `fs = 2 kHz`, RC 1 kΩ / 100 nF (fotos) | 0,994 | 46 mV | 284 mV |
| `fs = 20 kHz`, RC 1 kΩ / 100 nF | 0,998 | 36 mV | 3,9 mV |
| `fs = 2 kHz`, RC 1 kΩ / 470 nF (fc = 339 Hz) | 0,955 | 9 mV | 80 mV |

*Valores simulados.* Os degraus de 284 mV da primeira linha são os degraus que se veem na
senoide da foto: com `fs = 2 kHz`, a imagem em 1,9 kHz passa quase inteira por um filtro com
`fc = 1,59 kHz`. Para uma saída mais limpa, aumente `fs` ou diminua `fc`.

## Configurando a saída desejada

### 1. Taxa de amostragem

`DIV = clk / fs`, e o firmware calcula `DIV = DAC_CLK_HZ / fs`, truncando. Escolha um `fs` que
divida o clock **exatamente**. Senão, o `fs` real muda e **toda a frequência de saída sai
errada na mesma proporção**, porque a conta da fase usa o `fs` nominal. Com `clk = 1 MHz`:

Com `clk = 1 MHz`, são exatos (entre parênteses, o `DIV`): 100 Hz (10000), 200 Hz (5000),
500 Hz (2000), 1 kHz (1000), 2 kHz (500), 2,5 kHz (400), 5 kHz (200), 8 kHz (125), 10 kHz (100),
20 kHz (50), 25 kHz (40), 50 kHz (20) e 100 kHz (10).

`dac_wave_init` limita `fs` entre 100 Hz e 100 kHz e usa `DIV ≥ 2`. A frequência do sinal
precisa ficar abaixo de `fs/2`, e na prática em `fs/20` ou menos para uma senoide limpa.

### 2. Amplitude

O offset é fixo em Vdd/2 = 1,65 V. A tensão pico a pico **na saída do DAC** (antes do filtro) é:

```
Vpp_dac = k · Vdd · amp / 32768        k = 0,9 (senoide)   k = 1 (quadrada, triangular, dente de serra)
amp     = Vpp_desejado / (ganho_do_filtro) · 32768 / (k · Vdd)        (amp de 0 a 32767)
```

Máximos com `amp = 32767`: **2,97 Vpp** para a senoide (a tabela é escalada em 90 %) e **3,3 Vpp**
para as demais. Conferido com o `dac_wave.c` compilado no PC: senoide em 0,166 a 3,134 V,
quadrada e triangular em 0 a 3,3 V. A triangular usa `p <<= 1` no `dac_wave.c` para ocupar a
faixa inteira.

### 3. Frequência

`dac_sine(f)`, `dac_square(f)`, `dac_triangle(f)` e `dac_saw(f)` programam o incremento de
fase `f · 2³² / fs`. A resolução em frequência é muito menor que 1 Hz, e a precisão vem do `fs`
exato (item 1). Nas fotos, o contador do osciloscópio mediu 100,005 Hz, 99,9994 Hz e 99,9990 Hz.

### 4. Exemplos

**Dente de serra de 3 Hz com 2 Vpp na saída.** Cabe no hardware atual:

```c
dac_wave_init(1000);              // fs = 1 kHz (DIV = 1000), 333 amostras por período
dac_wave_set_amplitude(19860);    // 2 Vpp na saída do RC 1 kΩ / 100 nF (dac_calc.py)
dac_saw(3);
```

O filtro com `fc = 1,59 kHz` não atrapalha: ganho de 1,00 em 3 Hz e degraus da ordem de 10 mV.
O ripple do PDM chega a cerca de 33 mV pico a pico no pior caso (1,6 % do sinal).

**Senoide de 10 kHz.** *Não cabe* no hardware atual, por dois motivos independentes:

- **Software:** o `dac_write` só alimenta o modulador a cada `1/fs`. Com `fs = 100 kHz`
  (10 amostras por período), o RISC-V a 1 MHz teria só 10 ciclos por amostra. Veja a seção
  "Quantas amostras por segundo o software gera" abaixo.
- **Filtro e clock:** com `clk = 1 MHz`, o limite do item anterior é `fsig ≈ 1 kHz`.

Simulação de uma senoide de 10 kHz com `fs = 100 kHz`, supondo que as amostras existam:

| Filtro | Clock do PDM | Ganho | Ruído do PDM (pp) | Degraus (pp) |
|---|:---:|:---:|:---:|:---:|
| RC 1 kΩ / 100 nF (fc = 1,6 kHz) | 1 MHz | 0,15 | 34 mV | 15 mV |
| RC 1 kΩ / 4,7 nF (fc = 34 kHz) | 1 MHz | 0,93 | **878 mV** | 296 mV |
| 2 × RC 1 kΩ / 4,7 nF com buffer | 1 MHz | 0,90 | 203 mV | 70 mV |
| RC 1 kΩ / 4,7 nF (fc = 34 kHz) | 50 MHz | 0,94 | 19 mV | 299 mV |
| 2 × RC 1 kΩ / 4,7 nF com buffer | 50 MHz | 0,90 | 2,2 mV | 69 mV |

*Valores simulados.* Para chegar a uma senoide limpa de 10 kHz são necessários três ajustes
juntos: um **gerador de amostras em hardware** (um DDS lendo uma ROM de seno e alimentando o
`dac.vhd`, sem passar pela CPU), um **clock de modulador mais alto** (o README do repositório
cita fmax ≈ 50 MHz para o core) e um **filtro de 2ª ordem**.

**Áudio.** Um arquivo de áudio exige cuidados além dos de uma forma de onda sintética:

1. **Memória:** a RAM de dados do exemplo tem 2 KB (`sections.ld`). Um trecho de áudio só cabe
   com memória externa (SDRAM ou flash do repositório) ou com *streaming* pela UART.
2. **`fs` exato:** com `clk = 1 MHz`, 44,1 e 48 kHz não existem (`DIV` não é inteiro).
   Reamostre o arquivo para um `fs` da tabela, por exemplo 8 kHz (DIV = 125) ou 50 kHz (DIV = 20).
3. **Banda:** com `clk = 1 MHz` e 1 estágio RC, `fc ≤ 3,2 kHz`. Isso limita a banda a qualidade de
   telefonia. Áudio de verdade pede o clock do modulador mais alto e um filtro de 2ª ordem.
4. **Preparo do arquivo:** mono, 16 bits, reamostrado (o `ffmpeg` aplica o filtro anti-alias),
   com o pico limitado a 90 % do fundo de escala (o `alimiter` só reduz picos; para aumentar o
   volume use `volume` ou `dynaudnorm`) e convertido para offset binário (`u = s + 32768`):

```sh
ffmpeg -i entrada.wav -ac 1 -ar 8000 -af "alimiter=limit=0.9" -sample_fmt s16 audio_8k.wav
```

```python
import wave, numpy as np
w = wave.open("audio_8k.wav"); assert w.getnchannels() == 1 and w.getsampwidth() == 2
s = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.int32)
u = np.clip(s + 32768, 1, 65535).astype(np.uint16)             # offset binário
with open("audio_data.h", "w") as f:
    f.write(f"const uint16_t audio[{len(u)}] = {{\n" + ",".join(map(str, u)) + "\n};\n")
```

```c
dac_init(125);                                  // fs = 1 MHz / 125 = 8 kHz
for (uint32_t i = 0; i < sizeof(audio)/2; i++)
    dac_write(audio[i]);                        // bloqueia até haver vaga: o ritmo vem do tick
```

### Quantas amostras por segundo o software gera

O `fs` máximo é o que a CPU consegue alimentar: `fs_max ≈ f_cpu / (ciclos por instrução × instruções por amostra)`.
Como o core é multiciclo e a conta da senoide tem dezenas de instruções, o número de amostras por
segundo a 1 MHz é da ordem de alguns milhares (estimativa, não medida). A forma confiável de saber
é pelo flag de underrun:

```c
dac_wave_init(FS);  dac_sine(100);
for (int i = 0; i < 32; i++) dac_wave_process();     // enche a FIFO
dac_underrun();                                      // ler o STATUS limpa o flag
for (int i = 0; i < 20000; i++) dac_wave_process();
if (dac_underrun()) { /* a CPU não acompanha esse fs: reduza fs */ }
```

Um laço de reprodução (`dac_write(audio[i])`) é bem mais leve que a geração de senoide, então
sustenta um `fs` maior.

## Limitações

- A saída é de 1 bit e precisa do filtro RC externo. A qualidade do sinal depende de `fs`, do
  clock do modulador e dos valores de R e C (veja "Projeto do filtro RC"). Com `clk = 1 MHz` e
  um estágio RC, o limite é de cerca de 1 kHz de sinal.
- O modulador é de 1ª ordem, então o ruído de quantização na banda de interesse é maior do
  que em um modulador de ordem superior.
- Com a FIFO vazia no tick ocorre underrun, sinalizado em `STATUS.bit2`.
