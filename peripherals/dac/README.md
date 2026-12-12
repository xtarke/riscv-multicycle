# DAC PDM de 1ª ordem com FIFO

<p align="center">
  <a href="README.md"><img alt="Português" src="https://img.shields.io/badge/LANGUAGE-PT--BR-2E7D32?style=for-the-badge"></a>
  <a href="README.en.md"><img alt="English" src="https://img.shields.io/badge/LANGUAGE-ENGLISH-1565C0?style=for-the-badge"></a>
</p>

Um periférico de conversão digital–analógica para o **RISC-V multiciclo**. Ele recebe amostras de 16 bits, armazena-as em uma FIFO e converte cada amostra em um fluxo PDM de 1 bit. Um filtro RC passa-baixas externo recupera uma tensão analógica proporcional ao valor digital.

> **Projeto:** Dispositivos Lógico-Programáveis (PLD22109) · IFSC · 2026.2  
> **Autor:** Matheus de Lima Locatelli  
> **Placa de referência:** Terasic DE10-Lite  
> **Pino de saída:** `ARDUINO_IO(7)`

![Senoide de 100 Hz gerada pelo DAC](img/osc_senoide.jpg)

<p align="center"><sub>Exemplo medido na DE10-Lite: CH1 (amarelo) mostra a saída após o filtro RC; CH2 (ciano), o fluxo PDM diretamente no pino FPGA.</sub></p>

## Visão rápida

| Característica | Implementação |
|---|---|
| Resolução da amostra | 16 bits (offset binário) |
| Saída física | PDM de 1 bit |
| Modulador | Acumulador com carry, 1ª ordem |
| Buffer de amostras | FIFO de 16 posições × 16 bits |
| Clock usado no exemplo | 1 MHz |
| Taxa de amostragem | `fs = clk / DIV` |
| Filtro de saída | RC passa-baixas externo, 1ª ordem |
| Formas de onda do exemplo | Senoidal, quadrada, triangular e dente de serra |

### Como usar — em quatro passos

1. **Conecte** `ARDUINO_IO(7)` ao filtro RC e una o GND do circuito ao GND da placa.
2. **Configure** a taxa de amostragem com `dac_wave_init(fs_hz)`.
3. **Escolha** a forma de onda e sua frequência, por exemplo `dac_sine(100)`.
4. **Alimente** a FIFO chamando `dac_wave_process()` continuamente no laço principal.

Exemplo mínimo:

```c
#include "dac_wave.h"

int main(void)
{
    dac_wave_init(2000);           // fs = 2 kHz (DIV = 500, com clk = 1 MHz)
    dac_wave_set_amplitude(32767); // amplitude máxima: 0 a 32767
    dac_sine(100);                 // senoide de 100 Hz

    while (1)
        dac_wave_process();        // calcula e envia a próxima amostra
}
```

## Como o periférico funciona

O caminho dos dados é:

```mermaid
flowchart LR
    CPU["RISC-V<br/>barramento de dados"] --> BUS["dac_bus<br/>CTRL · DATA · STATUS · DIV"]
    BUS -- "DATA: push" --> FIFO["fifo<br/>16 × 16 bits"]
    TICK["tick<br/>fs = clk / DIV"] -- "pop" --> FIFO
    FIFO -- "amostra" --> DAC["dac<br/>acumulador de 16 bits"]
    TICK -- "tick_fs" --> DAC
    DAC -- "dac_out: 1 bit" --> RC["filtro RC"] --> VOUT(("saída analógica"))
```

1. O software grava uma amostra de 16 bits no registrador `DATA`.
2. A amostra é inserida na FIFO.
3. O bloco `tick` gera um pulso na taxa `fs = clk / DIV`; nesse instante, uma amostra é retirada da FIFO.
4. O modulador PDM processa a amostra usando o clock do sistema e gera um fluxo de 1 bit.
5. O filtro RC atenua as componentes de alta frequência e transforma a densidade de pulsos em uma tensão média.

### O que significa PDM?

PDM (*Pulse Density Modulation*, ou modulação por densidade de pulsos) representa o valor da amostra pela proporção de ciclos em que a saída fica em nível alto. No modulador de 16 bits (`dac.vhd`), a soma entre o acumulador e a amostra gera um carry que é usado como bit de saída:

```text
soma       = acumulador + amostra_registrada   // N + 1 bits
acumulador = soma[N-1:0]                       // N bits menos significativos
bit_out    = soma[N]                           // carry
```

Para uma amostra constante, a densidade média de bits em `1` é aproximadamente `amostra / 2^N`, com `N = 16`:

- `0x0000`: saída sempre em `0`;
- `0x8000`: aproximadamente 50% dos bits em `1`;
- `0xFFFF`: saída quase sempre em `1`.

O filtro RC calcula, na prática, a média desse fluxo. Assim, a tensão de saída varia de acordo com o valor da amostra.

## Organização dos arquivos

| Arquivo ou diretório | Responsabilidade |
|---|---|
| `dac.vhd` | Modulador PDM: acumulador com carry; genérico `N`, configurado com 16 bits no barramento |
| `tick.vhd` | Divisor que gera `tick_fs`, definindo a taxa de consumo das amostras |
| `fifo.vhd` | FIFO circular de 16 posições e 16 bits, com sinais `empty`, `full` e `level` |
| `dac_bus.vhd` | Interface com o barramento do RISC-V, registradores, underrun e interrupção |
| `tb_tick`, `tb_fifo`, `tb_dac`, `tb_dac_bus` | Testbenches VHDL e scripts `.do` para Questa/ModelSim |
| `dac_calc.py` | Calculadora de divisor, filtro RC, ganho, ripple, degraus e amplitude |
| `../../software/dac/` | Driver em C, gerador de formas de onda e programa de exemplo |
| `img/` | Fotografias da montagem e capturas do osciloscópio |

## Interface de software e mapa de registradores

O periférico ocupa o índice **31** do espaço de endereçamento de periféricos. Os registradores são endereçados por palavra, a partir de `MY_WORD_ADDRESS`.

| Offset | Registrador | Acesso | Descrição |
|:---:|---|:---:|---|
| `+0` | `CTRL` | leitura/escrita | `bit 0`: habilita o DAC/tick; `bit 1`: habilita a interrupção |
| `+1` | `DATA` | escrita | Amostra de 16 bits em offset binário (0 a 65535); cada escrita solicita um `push` na FIFO |
| `+2` | `STATUS` | leitura | `bit 0`: FIFO vazia; `bit 1`: FIFO cheia; `bit 2`: underrun; `bits 15..8`: nível da FIFO |
| `+3` | `DIV` | leitura/escrita | Divisor de 16 bits; `fs = clk / DIV`. Com `DIV = 0`, não há pulsos de amostragem |

### Observações importantes sobre STATUS e interrupção

- **Underrun:** ocorre quando chega um `tick` e a FIFO está vazia. O evento ativa `STATUS.bit2`.
- **Leitura destrutiva:** no RTL atual, ler `STATUS` limpa o flag de underrun. Portanto, o flag não funciona como um contador acumulativo de eventos.
- **Atenção ao driver:** `dac_write()` consulta `STATUS` enquanto espera espaço na FIFO, e `dac_level()` também lê esse registrador. Essas leituras podem limpar um underrun antes de uma consulta posterior a `dac_underrun()`. Não use apenas uma leitura tardia desse flag como prova de que nunca houve underrun durante toda a execução.
- **Interrupção:** `dac_interrupt(0)` é ativada quando `CTRL.bit0` e `CTRL.bit1` estão habilitados e o nível da FIFO fica abaixo de `FIFO_SIZE / 4` (4 amostras, para FIFO de 16 posições). No top de exemplo da DE10-Lite, a saída está desconectada (`dac_interrupt => open`); o exemplo utiliza polling de `STATUS.full`.

### Endereço no sistema

O índice 31 é utilizado de forma consistente nos três pontos de integração:

| Local | Configuração |
|---|---|
| `software/_core/hardware.h` | `DAC_BASE_ADDRESS = PERIPH_BASE + 31*16*4` |
| `memory/iodatabusmux.vhd` | seleção `daddress(19 downto 4) = x"001F"` |
| Instância `dac_inst` no top | `MY_CHIPSELECT => "10"` e `MY_WORD_ADDRESS => x"01F0"` |

### Integração com o restante do repositório

Além de `peripherals/dac/` e `software/dac/`, a integração altera:

- `software/_core/hardware.h`: define `DAC_BASE_ADDRESS`;
- `memory/iodatabusmux.vhd`: adiciona a entrada `ddata_r_dac`, com valor padrão `'0'` para não exigir conexão em projetos que não usam o DAC;
- `peripherals/gpio/sint/de10_lite/de0_lite.vhd`: instancia o periférico e conecta a saída em `ARDUINO_IO(7)`;
- `peripherals/gpio/sint/de10_lite/de10_lite.qsf`: inclui os arquivos VHDL do DAC no projeto Quartus.

## Driver em C e formas de onda

O código de software fica em `software/dac/`:

| Função | Descrição |
|---|---|
| `dac_init(div)` | Configura `DIV` e habilita o periférico |
| `dac_write(sample)` | Espera a FIFO deixar de estar cheia e escreve uma amostra |
| `dac_level()` | Retorna o nível atual da FIFO |
| `dac_underrun()` | Consulta o bit de underrun em `STATUS` (a leitura limpa o flag) |
| `dac_wave_init(fs_hz)` | Configura a taxa de amostragem; o firmware limita `fs` a 100 Hz–100 kHz |
| `dac_sine/square/triangle/saw(freq_hz)` | Seleciona forma de onda e frequência |
| `dac_wave_set_amplitude(amp)` | Ajusta a amplitude entre 0 e 32767, centrada em 32768 |
| `dac_wave_process()` | Calcula e envia a próxima amostra; usa acumulador de fase de 32 bits e tabela senoidal de 256 pontos |

No exemplo da DE10-Lite, `DAC_CLK_HZ` é `1 000 000` Hz, pois o PLL fornece 1 MHz (50 MHz ÷ 50). Se o clock do modulador mudar, ajuste essa constante em `software/dac/dac_wave.h`.

### Compilar o software

O alvo padrão do `Makefile` gera `quartus_main_dac.hex`, que pode ser carregado na memória de instruções como nos outros exemplos do repositório. O prefixo do toolchain é configurado por `RISCV_TOOLS_PREFIX`.

Exemplo em Linux/WSL, a partir da raiz do repositório:

```sh
cd software/dac
export RISCV_TOOLS_PREFIX=/caminho/para/riscv-none-embed-
make
```

Use o prefixo correspondente à instalação do toolchain (incluindo o hífen final, se fizer parte do nome dos executáveis). Os alvos `sint` e `fpga` do Makefile dependem dos caminhos locais do Quartus e da placa; confira `QUARTUS_DIR` e os caminhos relativos antes de utilizá-los no seu ambiente.

## Simulação

Os testbenches e scripts `.do` ficam em `peripherals/dac/`. No Questa/ModelSim, abra o simulador, navegue até essa pasta e execute:

```tcl
cd peripherals/dac
do tb_tick.do       ;# divisor de clock
do tb_fifo.do      ;# FIFO
do tb_dac.do       ;# modulador PDM
do tb_dac_bus.do   ;# interface de barramento e registradores
```

Os scripts permitem simular os blocos separadamente. A existência dos testbenches não substitui a verificação dos cenários necessários para uma validação completa, como FIFO cheia/vazia, operações simultâneas e underrun.

## Montagem e teste na DE10-Lite

A saída `ARDUINO_IO(7)` deve alimentar um filtro RC passa-baixas de 1ª ordem. A montagem documentada utiliza:

- `R = 1 kΩ`;
- `C = 100 nF`;
- frequência de corte aproximada `fc = 1,59 kHz`;
- GND do filtro conectado ao GND da placa.

O CH2 do osciloscópio mede o pino PDM diretamente; o CH1 mede a tensão no nó entre o resistor e o capacitor.

![Montagem na bancada](img/montagem_bancada.jpg)

![Detalhe do filtro RC na protoboard](img/filtro_rc.jpg)

### Resultados medidos

Medições realizadas em **03/12/2026**, com osciloscópio Tektronix TBS 1062, `fs = 2 kHz` (20 amostras por período) e sinais de 100 Hz. Base de tempo: 2,5 ms/div; CH1: 1 V/div; CH2: 2 V/div.

| Forma de onda | Frequência medida (CH1) | Observação |
|---|:---:|---|
| Senoidal | 100,005 Hz | Degraus de amostragem visíveis na saída filtrada; densidade PDM acompanha a amplitude |
| Dente de serra | 99,9994 Hz | Rampa crescente com queda abrupta |
| Quadrada | 99,9990 Hz | No extremo, o PDM permanece em nível constante (0 ou 1); nível alto medido de aproximadamente 3,36 V |

Nas três capturas, os cursores indicam `Δt = 10,00 ms`, correspondente a 100,0 Hz.

![Dente de serra de 100 Hz](img/osc_dente_serra.jpg)

![Onda quadrada de 100 Hz](img/osc_quadrada.jpg)

## Projeto do filtro RC

Esta seção reúne as relações utilizadas para escolher o filtro de saída. Os valores identificados como **simulados** são estimativas obtidas por simulação em Python do modulador e do filtro RC; não são medições na placa. As medições experimentais são as apresentadas na seção anterior.

### Modelo e fórmulas

O pino `dac_out` gera um fluxo digital entre 0 V e `Vdd` (3,3 V). Sua média ideal é:

```text
Vmedia = Vdd × amostra / 65536
```

Para um estágio RC:

| Grandeza | Relação |
|---|---|
| Frequência de corte | `fc = 1 / (2πRC)` |
| Ganho em `f` | `\|H(f)\| = 1 / √(1 + (f/fc)²)` |
| Fase em `f` | `φ(f) = −atan(f/fc)` |
| Ripple PDM, pior caso aproximado | `Vdd / (RC × clk) = 2π × Vdd × fc / clk` |
| Degraus de amostragem, estimativa pico a pico | `π × Vpp × (fsig/fs) × |H(fs − fsig)|` |
| Atenuação do segurador de ordem zero | `sinc(fsig/fs)` |

O ripple representa a variação do capacitor durante um período do clock do modulador. Nas simulações descritas no projeto, o pior caso observado ficou entre 5,7 e 6,3 vezes `Vdd × fc / clk` para `fc` entre 339 Hz e 33,9 kHz e clocks de 1 MHz e 50 MHz. Os degraus de amostragem estão relacionados às imagens espectrais em `fs ± fsig`, que devem ser atenuadas pelo filtro.

### Regras práticas para um estágio RC

1. **Preservar a fundamental:** use `fc ≥ 3 × fsig`. Nessa condição, o ganho do estágio em `fsig` fica próximo de 0,95 ou maior.
2. **Reduzir o ripple PDM:** como referência, use `fc ≤ clk / 314` para manter a estimativa de ripple abaixo de 2% de `Vdd`.
3. **Reduzir os degraus:** aumente `fs` (por exemplo, 20 a 50 amostras por período) ou escolha um `fc` menor, considerando o compromisso com a amplitude da fundamental.
4. **Proteger o pino:** use `R ≥ 330 Ω`. Escolha um capacitor adequado (por exemplo, 10 a 100 nF) e calcule `R = 1 / (2πfcC)`.
5. **Considerar a carga:** o cálculo pressupõe uma carga de alta impedância, muito maior que `R`. Para uma carga baixa, como entrada de amplificador ou alto-falante, use um buffer/seguidor com amplificador operacional após o RC. A saída tem offset próximo de `Vdd/2 = 1,65 V`; para uma carga AC, considere acoplamento capacitivo.

As duas primeiras regras deixam uma janela aproximada de `3 × fsig ≤ fc ≤ clk/314`, ou `fsig ≤ clk/942`. Com `clk = 1 MHz`, isso limita o sinal a aproximadamente 1 kHz para um único estágio RC. Para frequências maiores, considere elevar o clock do modulador, utilizar filtro de ordem superior ou aceitar mais ripple.

### Calculadora `dac_calc.py`

A calculadora estima `DIV`, frequência real de amostragem, frequência de corte, ganho/fase, ripple, degraus e o valor de `dac_wave_set_amplitude()` para uma tensão pico a pico desejada na saída do filtro.

Execute os exemplos a partir de `peripherals/dac/`:

```sh
python3 dac_calc.py --fs 2000 --fsig 100 --r 1000 --c 100e-9 --vpp 2.0
python3 dac_calc.py --fs 1000 --fsig 3 --fc 300 --c 100e-9 --vpp 2.0
python3 dac_calc.py --clk 50e6 --fs 100000 --fsig 10000 --r 1000 --c 4.7e-9 --stages 2
```

> **Atenção ao divisor:** o firmware calcula `DIV` por divisão inteira, truncando `DAC_CLK_HZ / fs`. A calculadora Python arredonda `clk / fs`. Para que os dois resultados coincidam, prefira taxas `fs` que dividam o clock exatamente; caso contrário, confira o `DIV` e a taxa real antes de comparar os resultados.

### Estimativas simuladas para a montagem de referência

Configuração: `R = 1 kΩ`, `C = 100 nF`, `clk = 1 MHz`, senoide de 100 Hz.

| Caso | Ganho | Ripple PDM (pico a pico) | Degraus (pico a pico) |
|---|:---:|---:|---:|
| `fs = 2 kHz`, RC 1 kΩ / 100 nF (montagem das fotos) | 0,994 | 46 mV | 284 mV |
| `fs = 20 kHz`, RC 1 kΩ / 100 nF | 0,998 | 36 mV | 3,9 mV |
| `fs = 2 kHz`, RC 1 kΩ / 470 nF (`fc = 339 Hz`) | 0,955 | 9 mV | 80 mV |

*Todos os valores desta tabela são simulados, não medidos.* No primeiro caso, a imagem em torno de 1,9 kHz é pouco atenuada pelo filtro de `fc = 1,59 kHz`, o que explica os degraus visíveis na senoide. Aumentar `fs` reduz esse efeito, enquanto diminuir `fc` aumenta a atenuação das imagens, mas também reduz o ganho da fundamental.

## Configurando a saída

### Taxa de amostragem

O divisor segue `DIV = clk / fs`. O firmware usa divisão inteira e o valor de `fs` utilizado pelo gerador de formas de onda é o valor solicitado. Portanto, escolha uma taxa que divida o clock exatamente para evitar erro na frequência de saída.

Com `clk = 1 MHz`, exemplos exatos são:

| `fs` | `DIV` | `fs` | `DIV` |
|---:|---:|---:|---:|
| 100 Hz | 10000 | 2 kHz | 500 |
| 200 Hz | 5000 | 2,5 kHz | 400 |
| 500 Hz | 2000 | 5 kHz | 200 |
| 1 kHz | 1000 | 8 kHz | 125 |
| 10 kHz | 100 | 20 kHz | 50 |
| 25 kHz | 40 | 50 kHz | 20 |
| 100 kHz | 10 | | |

`dac_wave_init()` limita `fs` ao intervalo de 100 Hz a 100 kHz e garante `DIV ≥ 2`. A frequência do sinal deve ser menor que `fs/2` (Nyquist); para uma forma de onda mais suave, o projeto recomenda trabalhar, na prática, com `fsig` em torno de `fs/20` ou abaixo.

### Amplitude

A saída é centrada em `Vdd/2 = 1,65 V`. A relação aproximada entre amplitude configurada e tensão pico a pico antes do filtro é:

```text
Vpp_dac = k × Vdd × amp / 32768

k = 0,9 para senoide
k = 1,0 para quadrada, triangular e dente de serra
```

Para estimar a amplitude necessária a partir da tensão desejada na saída do filtro:

```text
amp = Vpp_desejado / ganho_do_filtro × 32768 / (k × Vdd)
```

O valor aceito por `dac_wave_set_amplitude()` vai de 0 a 32767. Com `amp = 32767`, os valores máximos teóricos indicados pelo modelo são aproximadamente 2,97 Vpp para senoide e 3,3 Vpp para as demais formas de onda, antes de considerar limitações da carga e do circuito físico. A tabela senoidal é escalada em 90%; a triangular utiliza a expansão de faixa implementada em `dac_wave.c`.

### Frequência

As funções `dac_sine(f)`, `dac_square(f)`, `dac_triangle(f)` e `dac_saw(f)` configuram o incremento do acumulador de fase de 32 bits:

```text
phase_inc = f × 2^32 / fs
```

A precisão efetiva da frequência depende da taxa de amostragem real. Nas medições apresentadas, o osciloscópio registrou 100,005 Hz, 99,9994 Hz e 99,9990 Hz para as três formas de onda testadas.

### Limite de alimentação por software

A taxa máxima sustentável depende do tempo que a CPU leva para calcular e enviar cada amostra. Uma estimativa simplificada é:

```text
fs_max ≈ f_cpu / (CPI × instruções por amostra)
```

Como o core é multiciclo e a geração das formas de onda envolve várias operações, o projeto estima uma capacidade da ordem de alguns milhares de amostras por segundo com CPU a 1 MHz. Esse valor é uma **estimativa**, não uma medição de desempenho. A reprodução de amostras já armazenadas (por exemplo, áudio) tende a exigir menos processamento por amostra do que calcular uma senoide em tempo real.

O underrun indica que a FIFO ficou vazia em um instante de consumo. Porém, como `STATUS` é limpo na leitura e o driver consulta esse registrador durante `dac_write()`, o `dac_underrun()` atual não é um contador persistente de eventos. Para medir a taxa máxima com rigor, use uma instrumentação que registre os eventos sem perdê-los (por exemplo, contador dedicado no RTL ou mecanismo de diagnóstico não destrutivo).


### Exemplos de configuração

**Dente de serra de 3 Hz, 2 Vpp na saída:**

```c
dac_wave_init(1000);              // fs = 1 kHz (DIV = 1000)
dac_wave_set_amplitude(19860);    // estimativa para RC 1 kΩ / 100 nF
dac_saw(3);
```

Para essa configuração, o filtro de `fc ≈ 1,59 kHz` praticamente não atenua a fundamental de 3 Hz. O valor de amplitude é uma estimativa do modelo e deve ser confirmado na montagem.

<details>
<summary><strong>Exemplo avançado: por que uma senoide de 10 kHz não é adequada à configuração atual?</strong></summary>

Uma senoide de 10 kHz não é uma meta realista para a configuração documentada por dois motivos:

- **Geração de amostras por software:** com `fs = 100 kHz`, haveria apenas 10 ciclos do clock de CPU de 1 MHz por amostra, antes de considerar as instruções necessárias para calcular a forma de onda e alimentar a FIFO.
- **Filtro e clock do modulador:** com `clk = 1 MHz` e um único estágio RC, as regras de projeto acima não oferecem uma janela de corte adequada para preservar 10 kHz e, ao mesmo tempo, manter o ripple PDM baixo.

A tabela abaixo reúne estimativas simuladas para uma senoide de 10 kHz, supondo que as amostras estejam disponíveis:

| Filtro | Clock PDM | Ganho | Ripple PDM (pp) | Degraus (pp) |
|---|---:|---:|---:|---:|
| RC 1 kΩ / 100 nF (`fc ≈ 1,6 kHz`) | 1 MHz | 0,15 | 34 mV | 15 mV |
| RC 1 kΩ / 4,7 nF (`fc ≈ 34 kHz`) | 1 MHz | 0,93 | 878 mV | 296 mV |
| 2 × RC 1 kΩ / 4,7 nF, com buffer entre estágios | 1 MHz | 0,90 | 203 mV | 70 mV |
| RC 1 kΩ / 4,7 nF (`fc ≈ 34 kHz`) | 50 MHz | 0,94 | 19 mV | 299 mV |
| 2 × RC 1 kΩ / 4,7 nF, com buffer entre estágios | 50 MHz | 0,90 | 2,2 mV | 69 mV |

*Valores simulados.* Uma implementação capaz de gerar uma senoide limpa de 10 kHz exigiria tratar em conjunto a geração de amostras (por exemplo, DDS/ROM em hardware), o clock do modulador e o filtro analógico. A documentação do core menciona `fmax ≈ 50 MHz`; isso deve ser confirmado para a configuração física e as restrições de temporização utilizadas.

</details>

<details>
<summary><strong>Exemplo avançado: reprodução de áudio</strong></summary>

A reprodução de áudio exige atenção adicional:

1. **Memória:** a RAM de dados do exemplo tem 2 KB (`sections.ld`). Áudio mais longo exige memória externa (por exemplo, SDRAM/flash) ou streaming.
2. **Taxa exata:** com `clk = 1 MHz`, 44,1 kHz e 48 kHz não resultam em um divisor inteiro. Reamostre para uma taxa compatível, como 8 kHz (`DIV = 125`) ou 50 kHz (`DIV = 20`).
3. **Banda:** com `clk = 1 MHz` e um estágio RC, a janela prática de corte limita a largura de banda. Áudio de maior qualidade exige clock do modulador mais alto e filtro mais seletivo.
4. **Preparação:** o exemplo abaixo converte para mono, 8 kHz e PCM de 16 bits. Ajuste o ganho/limitação conforme o material de origem.

```sh
ffmpeg -i entrada.wav -ac 1 -ar 8000 -af "alimiter=limit=0.9" -sample_fmt s16 audio_8k.wav
```

```python
import wave
import numpy as np

with wave.open("audio_8k.wav") as w:
    assert w.getnchannels() == 1 and w.getsampwidth() == 2
    samples = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.int32)

unsigned_samples = np.clip(samples + 32768, 1, 65535).astype(np.uint16)
with open("audio_data.h", "w") as f:
    f.write(
        f"const uint16_t audio[{len(unsigned_samples)}] = {{\n"
        + ",".join(map(str, unsigned_samples))
        + "\n};\n"
    )
```

```c
dac_init(125); // fs = 1 MHz / 125 = 8 kHz
for (uint32_t i = 0; i < sizeof(audio) / sizeof(audio[0]); i++)
    dac_write(audio[i]); // a FIFO regula o ritmo de consumo pelo tick
```

</details>

## Limitações conhecidas

- A saída é digital de 1 bit; um filtro RC externo é necessário para recuperar uma tensão analógica.
- A qualidade depende da taxa `fs`, do clock do modulador e dos valores de R e C.
- O modulador é de primeira ordem; seu ruído de quantização na banda de interesse é maior do que o de moduladores de ordem superior.
- A FIFO pode sofrer underrun se o software não fornecer amostras a tempo. O evento é sinalizado em `STATUS.bit2`, com a ressalva de que a leitura do registrador limpa o flag.
- O exemplo da DE10-Lite usa polling; a saída de interrupção do DAC não está conectada ao vetor de interrupções nesse top.
- Os valores da calculadora e das tabelas de filtro são estimativas de modelo. Confirme o comportamento com a carga e a montagem reais.

## Créditos e contexto

Desenvolvido como projeto final da disciplina **Dispositivos Lógico-Programáveis (PLD22109)**, no Instituto Federal de Santa Catarina (IFSC), em 2026.2.
