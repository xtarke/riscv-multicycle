# Buzzer Passive - Dual Song

**Autor:** Sarah Bararua com melhorias feitas por Amanda Fragoso Franceschini

**Plataforma Alvo:** DE10-Lite 

**Clock Base:** 50 MHz

**Linguagem:** VHDL

## Visao Geral
Este projeto implementa um reprodutor de melodias em VHDL, integrado como periférico ao processador RISC-V da disciplina. O sistema gera ondas quadradas nas frequências das notas musicais e controla a duração de cada nota para reproduzir músicas completas. As melodias  ficam armazenadas em uma memória ROM, e o  volume pode ser ajustado, a música escolhida pode ser vista no displays de 7 segmentos. O projeto contém duas melodias selecionaveis: Imperial March e Jingle Bells.


## Funcionamento do Projeto
O sistema opera utilizando o clock do processador RISC-V, de 1 MHz (na versao original, o clock mestre era de 50 MHz). O funcionamento baseia-se na divisao de frequencia e na leitura de uma memoria ROM:

1.  **Banco de Dados de Musicas:** As musicas sao armazenadas em uma memoria ROM (`song_rom.vhd`), separada do circuito que toca as notas. A memoria tem 32 posicoes: o bit 4 do endereco escolhe a musica (0 = Imperial, 1 = Jingle) e os bits 3 a 0 escolhem a nota. Cada posicao guarda uma palavra de 14 bits, que contem:
    * `nota` (bits 13 a 10): O codigo da nota (C4, D4, E4...), que o reprodutor converte no `half_period`, o valor do divisor de clock para gerar a frequencia da nota.
    * `duration_ms` (bits 9 a 0): A duracao da nota em milissegundos
2.  **Seletor:** As chaves `sw_imperial` e `sw_jingle` vem do registrador `music`, escrito pelo programa em C. Se `sw_imperial` estiver ativa, ela tem prioridade. A musica escolhida define o bit 4 do endereco da ROM, e o indice da nota (`note_idx`) define os bits 3 a 0. Se nenhuma estiver ativa, o buzzer permanece em silencio.
3.  **Geracao de Onda:** O sistema conta os ciclos de clock ate atingir o `half_period` da nota atual, invertendo o estado do pino de saida (`wave_out`) para criar uma onda quadrada.
4.  **Controle de Volume:** A onda quadrada passa por um PWM de 3 bits (`buzzer_vol.vhd`). O sinal fica ligado por `volume`/8 do tempo, reduzindo a amplitude media que chega ao buzzer.
5.  **Display:** O registrador `disp`, escrito pelo programa em C com a funcao `buzzer_display()`, escolhe o texto exibido nos displays de 7 segmentos (`1-SItH` para Imperial March e `2-bELL` para Jingle Bells). Assim, o display e controlado pelo processador, independente da musica que esta tocando.

### Registradores do Periferico
O periferico ocupa a posicao 22 do barramento (`MY_WORD_ADDRESS = x"0160"`):

| Endereco | Registrador | Valores |
|---|---|---|
| `+0` | `music` | 0 = parado, 1 = Imperial March, 2 = Jingle Bells |
| `+1` | `volume` | 0 (mudo) a 7 (maximo) |
| `+2` | `disp` | 0 = apagado, 1 = `1-Sith`, 2 = `2-bell` |

## Diagrama de Fluxo de Dados

```mermaid
graph TD
    %% Entradas do Sistema
    SW(CHAVES<br/>SW0, SW1, SW6-SW8) --> CPU[RISC-V + PROGRAMA EM C<br/>main.c]
    CPU -->|escreve| REG[REGISTRADORES<br/>+0 music / +1 volume / +2 disp]
    CLK[CLOCK 1 MHz] --> DIV[DIVISOR DE TEMPO<br/>Gera pulso de 1ms]

    %% Fluxo de Dados
    REG -->|music| MUX{SELETOR<br/>Prioridade Imperial}
    MUX -->|bit 4 do endereco| ROM[(ROM DE MUSICAS<br/>song_rom: 32 x 14 bits)]
    CORE -->|note_idx: bits 3 a 0| ROM
    ROM -->|codigo da nota + duracao| DEC[DECODIFICADOR<br/>codigo da nota para half_period]
    DEC -->|Nota Atual: Freq, Dur| CORE
    DIV -.-> CORE
    REG -->|disp| DISP[DISPLAY 7 SEGMENTOS<br/>1-SItH / 2-bELL]

    %% Logica Principal (Processo)
    CORE[LOGICA PRINCIPAL<br/>1. Contador de Tom: Gera Frequencia<br/>2. Contador de Tempo: Controla Duracao]
    CORE --> VOL[CONTROLE DE VOLUME<br/>PWM de 3 bits]
    REG -->|volume| VOL
    VOL --> OUT((WAVE_OUT))
    OUT --- BUZ[Buzzer/Speaker]

    %% Estilizacao das Caixas
    style CLK fill:#e1f5fe,stroke:#01579b,stroke-width:2px
    style MUX fill:#fff9c4,stroke:#fbc02d,stroke-width:2px
    style CORE fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
    style OUT fill:#ffccbc,stroke:#bf360c,stroke-width:2px
    style CPU fill:#ede7f6,stroke:#4527a0,stroke-width:2px
    style REG fill:#ede7f6,stroke:#4527a0,stroke-width:2px
    style ROM fill:#fce4ec,stroke:#ad1457,stroke-width:2px
    style VOL fill:#fff3e0,stroke:#e65100,stroke-width:2px
``` 

## Maquina de Estados e Logica Principal
Embora nao utilize uma FSM (Maquina de Estados Finitos) formal com declaracao de tipos, o processo principal (`process(clk)`) atua como uma maquina de estados implicita controlada por contadores aninhados:

1.  **Estado IDLE (Reset):** Quando ambas as chaves estao em '0' (ou seja, quando o programa em C escreve 0 no registrador `music`), o indice da musica (`note_idx`) e os contadores sao resetados para 0. O buzzer permanece desligado.
2.  **Estado PLAY (Execucao):**
    * **Sub-estado Frequencia:** Verifica se `cnt_tone` >= `half_period`. Se sim, inverte o bit de saida (`wave_reg`) e zera o contador. Isso cria o tom audivel.
    * **Sub-estado Duracao:** Um divisor gera um sinal de 1ms (`ms_tick`). A cada ms, o `cnt_time` e incrementado.
3.  **Transicao de Nota:**
    * Quando `cnt_time` atinge a `duration_ms` da nota atual, o sistema incrementa o `note_idx`, que passa a apontar para a proxima nota na ROM.
    * Ao encontrar uma nota com duracao 0 (`FIM`), ou ao atingir o final da musica (`MAX_LEN`), o indice volta a 0, criando um loop da musica.

### Diagrama da Maquina de Estados

```mermaid
graph LR
    INI[ ] --> IDLE
    IDLE((IDLE)) -->|music = 1 ou 2| PLAY((PLAY))
    PLAY -->|music = 0| IDLE
    PLAY -->|"cnt_time #lt; duration"| PLAY
    PLAY -->|"cnt_time #gt;= duration"| PROX((PROXIMA<br/>NOTA))
    PROX -->|le a proxima nota da ROM| PLAY
    PLAY -->|nota com duracao 0| FIM((FIM))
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
| **PLAY** | o Contador de Tom gera a frequencia (`half_period`) e o Contador de Tempo soma 1 a cada ms (`cnt_time`) |
| **PROXIMA NOTA** | `note_idx = note_idx + 1`; `cnt_time` e `cnt_tone` zerados |
| **FIM** | nota com duracao 0: `note_idx` volta para 0 e a musica recomeca |

## Testbench e Simulacao
O projeto possui dois testbenches: `testbench.vhd`, que valida a troca de musicas e a geracao de ondas, e `testbench_vol.vhd`, que valida o controle de volume.

### Troca de Musicas (`testbench.vhd`)
* **Clock:** Gera um sinal de 50 MHz (periodo de 20ns).
* **Cenario de Teste:**
    1.  Inicia em silencio (100 us).
    2.  Ativa a Marcha Imperial por 40 ms.
    3.  Pausa curta.
    4.  Ativa Jingle Bells por 35 ms.
* **Nota sobre o tempo:** A simulacao utiliza o arquivo `buzzer1.vhd` onde as duracoes das notas foram reduzidas (ex: 5ms em vez de 500ms) para permitir a validacao rapida da troca de notas.

### Controle de Volume (`testbench_vol.vhd`)
* **Estrutura:** A onda gerada pelo `buzzer1.vhd` entra no `buzzer_vol.vhd`, e a saida do PWM e observada no simulador.
* **Cenario de Teste:** O volume e alterado a cada 5 ms: 7, 4, 1 e 0.
* **Mostra o volume:** Para visualizar o efeito do volume, o sinal `volume` e exibido em decimal no simulador, junto com a entrada (`nota_tb`) e a saida do PWM (`wave_out`). Assim, e possivel relacionar cada trecho da forma de onda ao valor de volume aplicado: quanto maior o volume, mais tempo a saida acompanha a onda de entrada.
* **Script:** O arquivo `tb_vol.do` compila os arquivos e executa a simulacao.

### Questa / ModelSim
O projeto inclui um script de automacao (`tb.do`) para facilitar a simulacao.
Na figura a seguir podemos verificar a simulação do arquivo 'buzzer1.vhd'

<img width="1364" height="262" alt="image" src="https://github.com/user-attachments/assets/c1ffc334-c660-400a-b36f-9643ea9d4b6d" />

O controle de volume possui seu proprio script (`tb_vol.do`). Na figura a seguir podemos verificar a simulacao do arquivo `testbench_vol.vhd`, com o volume variando entre 7, 4, 1 e 0:


![Simulacao do volume - visao geral](imagens/volume_total.png)


Na figura seguinte, o zoom mostra o PWM no volume 7: a saida fica ligada em 7 de cada 8 ciclos do contador.

![Simulacao do volume - zoom no volume 7](imagens/volume_7.png)

A seguir temos o Video do funcionamento do projeto na de10Lite

https://github.com/user-attachments/assets/9129337d-ee25-4f10-86d1-d0d031793b2f

A seguir temos o Video do funcionamento da versão integrada ao softcore, com a troca de música, o controle de volume e o display:

https://github.com/user-attachments/assets/75f105f7-ed8d-4324-be55-53edf80ff209

## Limitacoes do Projeto

### 1. Divisao de Clock (50 MHz)
O projeto foi desenhado para placas como a DE10-Lite, que possuem um clock de 50 MHz.

* **O Desafio:** Para gerar uma nota Do central (C4 - 261 Hz), o FPGA precisa contar aproximadamente 95.785 ciclos de clock antes de inverter o pino.
* **Impacto:** Isso exige contadores de inteiros grandes. Se a frequencia do clock de entrada mudar, todas as notas soarao desafinadas a menos que a constante `CLK_FREQ` seja ajustada.
* **Na versao integrada ao softcore:** O buzzer passa a usar o clock do processador, de 1 MHz, e o `CLK_FREQ` e ajustado para `1_000_000` no `buzzer_softcore.vhd`. Com isso, a nota C4 precisa de apenas 1.915 ciclos, e os contadores ficam menores. A afinacao continua correta: a diferenca para a frequencia real e menor que 0,1%.

### 2. Simulacao vs. Tempo Real
Devido a alta frequencia do clock (50 MHz), simular 1 segundo de musica real exigiria processar 50 milhoes de ciclos, o que e lento em simuladores.
* **Solucao Adotada:** Existem dois arquivos. `buzzer.vhd` possui os tempos reais (segundos) para o hardware fisico. `buzzer1.vhd` possui tempos reduzidos (milissegundos) apenas para validar a logica no simulador.
* **Na versao com ROM:** As musicas da `song_rom.vhd` possuem os tempos reais. Com o clock de 1 MHz, 1 segundo de musica exige 1 milhao de ciclos, 50 vezes menos que antes, o que torna a simulacao mais rapida.

### 3. Monofonia
O sistema so consegue tocar uma nota por vez (onda quadrada simples). Nao ha polifonia (acordes). O controle de volume foi implementado por PWM (`buzzer_vol.vhd`), com 8 niveis (0 a 7).

## Melhorias Implementadas
A versao original deste projeto sugeria quatro melhorias futuras. Este trabalho implementou o controle de volume, a memoria ROM e o display, alem de integrar o buzzer ao processador RISC-V. 

### 1. Controle de Volume (PWM) - `buzzer_vol.vhd`
A onda quadrada gerada pelo reprodutor passa por um PWM antes de chegar ao buzzer. Um contador de 3 bits (`pwm_cont`) conta de 0 a 7 continuamente, e a saida so acompanha a onda de entrada enquanto `pwm_cont < volume`:
* Volume 7: a saida fica ligada em 7 de cada 8 ciclos (volume maximo).
* Volume 1: a saida fica ligada em 1 de cada 8 ciclos.
* Volume 0: a saida fica sempre desligada (mudo).

**Por que 3 bits:** Com 3 bits, a portadora do PWM fica em 125 kHz (1 MHz / 8), bem acima da faixa audivel. Com 8 bits, ela cairia para cerca de 3,9 kHz (1 MHz / 256), que e audivel e apareceria como um chiado junto com a musica. Alem disso, 3 bits correspondem as 3 chaves usadas para o volume (SW6 a SW8).

### 2. Modulo ROM de Musicas - `song_rom.vhd` e `buzzer_rom.vhd`
Na versao original, as musicas eram constantes escolhidas por um multiplexador, e o Quartus as implementava com logica. Agora as musicas ficam em uma memoria separada do circuito que toca:
* `song_rom.vhd`: memoria de 32 posicoes de 14 bits (4 bits do codigo da nota + 10 bits da duracao em ms).
* `buzzer_rom.vhd`: o reprodutor da versao original, com o multiplexador substituido pela leitura da ROM e por um decodificador que converte o codigo da nota na frequencia.

**Escolha dos tamanhos:** o endereco tem 5 bits (1 bit para a musica e 4 bits para a nota, ou seja, 16 notas por musica, onde cabe a maior musica, Jingle Bells, com 11 notas e o `FIM`). O codigo da nota tem 4 bits (8 notas diferentes) e a duracao tem 10 bits (a nota mais longa tem 1000 ms, e 9 bits so chegam a 511).

**Antes e depois no RTL Viewer:**

Na versao original, cada nota das musicas era uma constante dentro de um multiplexador (`Mux10` a `Mux23`), implementado com logica:

![Antes: musicas em multiplexadores](imagens/antes_rtl_musicas_em_mux.png)

Com a ROM, os multiplexadores das musicas deixam de existir. Na figura abaixo, o reprodutor (`buzzer_rom_inst`) aparece como um bloco dentro do periferico, e a memoria com as musicas (`song_rom`) fica dentro dele:

![Depois: periferico com o reprodutor com ROM](imagens/softcore.png)

Detalhe da parte direita do periferico: o reprodutor recebe a musica a partir do registrador `music` (`Equal4` e `Equal5`), enquanto o display recebe o texto a partir do registrador `disp` (`Equal6` e `Equal7`), escrito separadamente pelo programa em C:

![Detalhe: musica e display controlados por registradores diferentes](imagens/zoom.png)

**Vantagem:** uma musica nova, ou mais longa, vira apenas mais uma constante na tabela da ROM, sem alterar o circuito do reprodutor.

### 3. Display de 7 Segmentos - `buzzer_display.vhd`
O nome da musica aparece nos seis displays da placa: `1-SItH` (Imperial March) e `2-bELL` (Jingle Bells). Os displays sao ativos em '0', com a ordem de bits `dp g f e d c b a`. Como algumas letras nao podem ser desenhadas em 7 segmentos, os nomes foram escolhidos com letras possiveis. O texto exibido e escolhido pelo programa em C, atraves do registrador `disp`.

### 4. Integracao ao Softcore RISC-V - `buzzer_softcore.vhd`
O buzzer passou a ser um periferico do processador, no mesmo padrao dos perifericos da disciplina (`gpio.vhd`). O processador escreve nos registradores do periferico (tabela de registradores acima), e o programa em C le as chaves pelo GPIO e escolhe a musica, o volume e o texto do display. Para a integracao, foram alterados:
* `memory/iodatabusmux.vhd`: leitura do periferico no endereco `x"0016"` (posicao 22).
* `software/_core/hardware.h`: `BUZZER_BASE_ADDRESS` na posicao 22.
* `software/passive_buzzer/`: biblioteca (`buzzer.h`, `buzzer.c`) e programa (`main.c`).


