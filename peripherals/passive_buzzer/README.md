# Buzzer Passive - Dual Song

**Autoras:** Sarah Bararua com melhorias de Amanda Fragoso Franceschini

**Plataforma Alvo:** DE10-Lite 

**Clock Base:** 50 MHz (placa) / 1 MHz (processador RISC-V)

**Linguagem:** VHDL

## Visão Geral
Este projeto implementa um reprodutor de melodias em VHDL, integrado como periférico ao processador RISC-V da disciplina. O sistema gera ondas quadradas nas frequências das notas musicais e controla a duração de cada nota para reproduzir músicas completas. As melodias ficam armazenadas em uma memória ROM, e o volume pode ser ajustado. A música escolhida pode ser vista nos displays de 7 segmentos. O projeto contém duas melodias selecionáveis: Imperial March e Jingle Bells.


## Funcionamento do Projeto
O sistema opera utilizando o clock do processador RISC-V. O funcionamento baseia-se na divisão de frequência e na leitura de uma memória ROM:

1.  **Banco de Dados de Músicas:** As músicas são armazenadas em uma memória ROM (`song_rom.vhd`), separada do circuito que toca as notas. A memória tem 32 posições: o bit 4 do endereço escolhe a música (0 = Imperial, 1 = Jingle) e os bits 3 a 0 escolhem a nota. Cada posição guarda uma palavra de 14 bits, que contém:
    * `nota` (bits 13 a 10): O código da nota (C4, D4, E4...), que o reprodutor converte no `half_period`, o valor do divisor de clock para gerar a frequência da nota.
    * `duration_ms` (bits 9 a 0): A duração da nota em milissegundos.

2.  **Seletor:** As chaves `sw_imperial` e `sw_jingle` vêm do registrador `music`, escrito pelo programa em C. Se `sw_imperial` estiver ativa, ela tem prioridade. A música escolhida define o bit 4 do endereço da ROM, e o índice da nota (`note_idx`) define os bits 3 a 0. Se nenhuma estiver ativa, o buzzer permanece em silêncio.

3.  **Geração de Onda:** O sistema conta os ciclos de clock até atingir o `half_period` da nota atual, invertendo o estado do pino de saída (`wave_out`) para criar uma onda quadrada.

4.  **Controle de Volume:** A onda quadrada passa por um PWM de 3 bits (`buzzer_vol.vhd`). O sinal fica ligado por `volume`/8 do tempo, reduzindo a amplitude média que chega ao buzzer.

5.  **Display:** O registrador `disp`, escrito pelo programa em C com a função `buzzer_display()`, escolhe o texto exibido nos displays de 7 segmentos (`1-SItH` para Imperial March e `2-bELL` para Jingle Bells). Assim, o display é controlado pelo processador, independentemente da música que está tocando.

### Registradores do Periférico

O periférico ocupa a posição 22 do barramento (`MY_WORD_ADDRESS = x"0160"`):

| Endereço | Registrador | Valores |
|---|---|---|
| `+0` | `music` | 0 = parado, 1 = Imperial March, 2 = Jingle Bells |
| `+1` | `volume` | 0 (mudo) a 7 (máximo) |
| `+2` | `disp` | 0 = apagado, 1 = `1-Sith`, 2 = `2-bell` |

## Diagrama de Fluxo de Dados

```mermaid
graph TD
    %% Entradas do Sistema
    SW(CHAVES<br/>SW0, SW1, SW6-SW8) --> CPU[RISC-V + PROGRAMA EM C<br/>main.c]
    CPU -->|escreve| REG[REGISTRADORES<br/>+0 music / +1 volume / +2 disp]
    CLK[CLOCK 1 MHz] --> DIV[DIVISOR DE TEMPO<br/>Gera pulso de 1 ms]

    %% Fluxo de Dados
    REG -->|music| MUX{SELETOR<br/>Prioridade Imperial}
    MUX -->|bit 4 do endereço| ROM[(ROM DE MÚSICAS<br/>song_rom: 32 x 14 bits)]
    CORE -->|note_idx: bits 3 a 0| ROM
    ROM -->|código da nota + duração| DEC[DECODIFICADOR<br/>código da nota para half_period]
    DEC -->|Nota Atual: Freq, Dur| CORE
    DIV -.-> CORE
    REG -->|disp| DISP[DISPLAY 7 SEGMENTOS<br/>1-SItH / 2-bELL]

    %% Lógica Principal (Processo)
    CORE[LÓGICA PRINCIPAL<br/>1. Contador de Tom: Gera Frequência<br/>2. Contador de Tempo: Controla Duração]
    CORE --> VOL[CONTROLE DE VOLUME<br/>PWM de 3 bits]
    REG -->|volume| VOL
    VOL --> OUT((WAVE_OUT))
    OUT --- BUZ[Buzzer]

    %% Estilização das Caixas
    style CLK fill:#e1f5fe,stroke:#01579b,stroke-width:2px
    style MUX fill:#fff9c4,stroke:#fbc02d,stroke-width:2px
    style CORE fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
    style OUT fill:#ffccbc,stroke:#bf360c,stroke-width:2px
    style CPU fill:#ede7f6,stroke:#4527a0,stroke-width:2px
    style REG fill:#ede7f6,stroke:#4527a0,stroke-width:2px
    style ROM fill:#fce4ec,stroke:#ad1457,stroke-width:2px
    style VOL fill:#fff3e0,stroke:#e65100,stroke-width:2px
``` 

## Máquina de Estados e Lógica Principal
Embora não utilize uma FSM (Máquina de Estados Finitos) formal com declaração de tipos, o processo principal (`process(clk)`) atua como uma máquina de estados implícita controlada por contadores aninhados:

1.  **Estado IDLE (Reset):** Quando ambas as chaves estão em '0' (ou seja, quando o programa em C escreve 0 no registrador `music`), o índice da música (`note_idx`) e os contadores são resetados para 0. O buzzer permanece desligado.
2.  **Estado PLAY (Execução):**
    * **Sub-estado Frequência:** Verifica se `cnt_tone` >= `half_period`. Se sim, inverte o bit de saída (`wave_reg`) e zera o contador. Isso cria o tom audível.
    * **Sub-estado Duração:** Um divisor gera um sinal de 1 ms (`ms_tick`). A cada ms, o `cnt_time` é incrementado.
3.  **Transição de Nota:**
    * Quando `cnt_time` atinge a `duration_ms` da nota atual, o sistema incrementa o `note_idx`, que passa a apontar para a próxima nota na ROM.
    * Ao encontrar uma nota com duração 0 (`FIM`), ou ao atingir o final da música (`MAX_LEN`), o índice volta a 0, criando um loop da música.

### Diagrama da Máquina de Estados

```mermaid
graph LR
    INI[ ] --> IDLE
    IDLE((IDLE)) -->|music = 1 ou 2| PLAY((PLAY))
    PLAY -->|music = 0| IDLE
    PLAY -->|"cnt_time #lt; duration"| PLAY
    PLAY -->|"cnt_time #gt;= duration"| PROX((PRÓXIMA<br/>NOTA))
    PROX -->|lê a próxima nota da ROM| PLAY
    PLAY -->|nota com duração 0| FIM((FIM))
    FIM -->|note_idx = 0| PLAY

    style INI fill:none,stroke:none
    style IDLE fill:#e1f5fe,stroke:#01579b,stroke-width:2px
    style PLAY fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
    style PROX fill:#fff9c4,stroke:#fbc02d,stroke-width:2px
    style FIM fill:#ffccbc,stroke:#bf360c,stroke-width:2px
```

| Estado | O que acontece |
|---|---|
| **IDLE** | `note_idx`, `cnt_time` e `cnt_tone` zerados; buzzer desligado |
| **PLAY** | o Contador de Tom gera a frequência (`half_period`) e o Contador de Tempo soma 1 a cada ms (`cnt_time`) |
| **PRÓXIMA NOTA** | `note_idx = note_idx + 1`; `cnt_time` e `cnt_tone` zerados |
| **FIM** | nota com duração 0: `note_idx` volta para 0 e a música recomeça |

## Testbench e Simulação
O testbench do projeto é o `testbench_vol.vhd`, que valida a geração das notas e o controle de volume.

* **Estrutura:** A onda gerada pelo `buzzer1.vhd` entra no `buzzer_vol.vhd`, e a saída do PWM é observada no simulador.
* **Cenário de Teste:** O volume é alterado a cada 5 ms: 7, 4, 1 e 0.
* **Mostra o volume:** Para visualizar o efeito do volume, o sinal `volume` é exibido em decimal no simulador, junto com a entrada (`nota_tb`) e a saída do PWM (`wave_out`). Assim, é possível relacionar cada trecho da forma de onda ao valor de volume aplicado: quanto maior o volume, mais tempo a saída acompanha a onda de entrada.
* **Nota sobre o tempo:** A simulação utiliza o arquivo `buzzer1.vhd`, em que as durações das notas foram reduzidas (ex.: 5 ms em vez de 500 ms) para que a simulação seja rápida.
* **Script:** O arquivo `tb_vol.do` compila os arquivos e executa a simulação.

### Questa / ModelSim
O projeto inclui um script de automação (`tb_vol.do`) para facilitar a simulação.
Na figura a seguir, podemos verificar a simulação do arquivo `testbench_vol.vhd`, com o volume variando entre 7, 4, 1 e 0.

![Simulação do volume - visão geral](imagens/volume_total.png)


Na figura seguinte, o zoom mostra o PWM no volume 7: a saída fica ligada em 7 de cada 8 ciclos do contador.

![Simulação do volume - zoom no volume 7](imagens/volume_7.png)

A seguir, temos o vídeo do funcionamento da versão original na DE10-Lite.

https://github.com/user-attachments/assets/9129337d-ee25-4f10-86d1-d0d031793b2f

A seguir, temos o vídeo do funcionamento da versão integrada ao softcore, com a troca de música, o controle de volume e o display:

https://github.com/user-attachments/assets/0e8d90b0-a149-47fd-b5a3-f996fa20660a



## Limitações do Projeto

### 1. Divisão de Clock (50 MHz)
O projeto foi desenhado para placas como a DE10-Lite, que possuem um clock de 50 MHz.

* **O Desafio:** Para gerar uma nota Dó central (C4 - 261 Hz), a FPGA precisa contar aproximadamente 95.785 ciclos de clock antes de inverter o pino.
* **Impacto:** Isso exige contadores de inteiros grandes. Se a frequência do clock de entrada mudar, todas as notas soarão desafinadas a menos que a constante `CLK_FREQ` seja ajustada.
* **Na versão integrada ao softcore:** O buzzer passa a usar o clock do processador, de 1 MHz, e o `CLK_FREQ` é ajustado para `1_000_000` no `buzzer_softcore.vhd`. Com isso, a nota C4 precisa de apenas 1.915 ciclos, e os contadores ficam menores. A afinação continua correta, a diferença para a frequência real é menor que 0,1%.

### 2. Simulação vs. Tempo Real
Devido à alta frequência do clock (50 MHz), simular 1 segundo de música real exigiria processar 50 milhões de ciclos, o que é lento em simuladores.

* **Solução Adotada:** Existem dois arquivos. `buzzer.vhd` possui os tempos reais (segundos) para o hardware físico. `buzzer1.vhd` possui tempos reduzidos (milissegundos) apenas para validar a lógica no simulador.
* **Na versão com ROM:** As músicas da `song_rom.vhd` possuem os tempos reais. Com o clock de 1 MHz, 1 segundo de música exige 1 milhão de ciclos, 50 vezes menos que antes, o que torna a simulação mais rápida.

### 3. Monofonia
O sistema só consegue tocar uma nota por vez (onda quadrada simples). Não há polifonia (acordes). O controle de volume foi implementado por PWM (`buzzer_vol.vhd`), com 8 níveis (0 a 7).

## Melhorias Implementadas
A versão original deste projeto sugeria quatro melhorias futuras. Este trabalho implementou o controle de volume, a memória ROM e o display, além de integrar o buzzer ao processador RISC-V. O gerador de envelope (ADSR) não foi implementado

### 1. Controle de Volume (PWM) - `buzzer_vol.vhd`
A onda quadrada gerada pelo reprodutor passa por um PWM antes de chegar ao buzzer. Um contador de 3 bits (`pwm_cont`) conta de 0 a 7 continuamente, e a saída só acompanha a onda de entrada enquanto `pwm_cont < volume`:
* Volume 7: a saída fica ligada em 7 de cada 8 ciclos (volume máximo).
* Volume 1: a saída fica ligada em 1 de cada 8 ciclos.
* Volume 0: a saída fica sempre desligada (mudo).

**Por que 3 bits:** Com 3 bits, a portadora do PWM fica em 125 kHz (1 MHz / 8), bem acima da faixa audível. Com 8 bits, ela cairia para cerca de 3,9 kHz (1 MHz / 256), que é audível e apareceria como um chiado junto com a música. Além disso, 3 bits correspondem às 3 chaves usadas para o volume (SW6 a SW8).

### 2. Módulo ROM de Músicas - `song_rom.vhd` e `buzzer_rom.vhd`
Na versão original, as músicas eram constantes escolhidas por um multiplexador, e o Quartus as implementava com lógica. Agora as músicas ficam em uma memória separada do circuito que toca:
* `song_rom.vhd`: memória de 32 posições de 14 bits (4 bits do código da nota + 10 bits da duração em ms).
* `buzzer_rom.vhd`: o reprodutor da versão original, com o multiplexador substituído pela leitura da ROM e por um decodificador que converte o código da nota na frequência.

**Escolha dos tamanhos:** o endereço tem 5 bits, 1 bit para a música e 4 bits para a nota, ou seja, 16 notas por música, onde cabe a maior música, Jingle Bells, com 11 notas e o `FIM`. O código da nota tem 4 bits (8 notas diferentes) e a duração tem 10 bits, a nota mais longa tem 1000 ms, e 9 bits só chegam a 511.

**Antes e depois no RTL Viewer:**

Na versão original, cada nota das músicas era uma constante dentro de um multiplexador (`Mux10` a `Mux23`), implementado com lógica:

**Versão anterior com multiplexadores**

<img src="imagens/antes_rtl_musicas_em_mux.png" alt="Antes: músicas em multiplexadores" width="500">

Com a ROM, os multiplexadores das músicas deixam de existir. Na figura abaixo, o reprodutor (`buzzer_rom_inst`) aparece como um bloco dentro do periférico, e a memória com as músicas (`song_rom`) fica dentro dele:

<img src="imagens/softcore.png" alt="Depois: periférico com o reprodutor com ROM" width="800">

Detalhe da parte direita do periférico: o reprodutor recebe a música a partir do registrador `music` (`Equal4` e `Equal5`), enquanto o display recebe o texto a partir do registrador `disp` (`Equal6` e `Equal7`), escrito separadamente pelo programa em C:

<img src="imagens/zoom.png" alt="Detalhe: música e display controlados por registradores diferentes" width="600">

**Vantagem:** uma música nova, ou mais longa, vira apenas mais uma constante na tabela da ROM, sem alterar o circuito do reprodutor.

### 3. Display de 7 Segmentos - `buzzer_display.vhd`
O nome da música aparece nos seis displays da placa: `1-SItH` (Imperial March) e `2-bELL` (Jingle Bells). Os displays são ativos em '0', com a ordem de bits `dp g f e d c b a`. Como algumas letras não podem ser desenhadas em 7 segmentos, os nomes foram escolhidos com letras possíveis. O texto exibido é escolhido pelo programa em C, através do registrador `disp`.
**Display com Imperial March tocando**

<img src="imagens/imperial.jpeg" alt="Display com Imperial March" width="400">

**Display com Jingle Bells tocando**

<img src="imagens/bell.jpeg" alt="Display com Jingle Bells" width="400">

### 4. Integração ao Softcore RISC-V - `buzzer_softcore.vhd`
O buzzer passou a ser um periférico do processador, no mesmo padrão dos periféricos da disciplina (`gpio.vhd`). O processador escreve nos registradores do periférico, e o programa em C lê as chaves pelo GPIO e escolhe a música, o volume e o texto do display. Para a integração, foram alterados:
* `memory/iodatabusmux.vhd`: leitura do periférico no endereço `x"0016"` (posição 22).
* `software/_core/hardware.h`: `BUZZER_BASE_ADDRESS` na posição 22.
* `software/passive_buzzer/`: biblioteca (`buzzer.h`, `buzzer.c`) e programa (`main.c`).


