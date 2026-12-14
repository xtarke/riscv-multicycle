# Transmissor RF 433 MHz (FS1000A) em VHDL

Projeto de PLD (IFSC) - FPGA DE10-Lite (MAX 10).

Autor: Lucas Martins Wollinger

---

## 1. Objetivo

Desenvolver um transmissor digital em VHDL para comunicação RF de 433 MHz, utilizando o módulo **FS1000A**.

O projeto recebe um byte de 8 bits e realiza a transmissão serial através de um único sinal digital `tx`, utilizando uma codificação por largura de pulso.

A temporização é gerada por contadores internos, permitindo controlar a duração dos pulsos HIGH e LOW e o intervalo de silêncio entre pacotes.

O desenvolvimento é realizado em VHDL e validado inicialmente por simulação no ModelSim.

## 2. O módulo FS1000A

O FS1000A é um transmissor RF ASK/OOK de 433 MHz, utilizado em aplicações simples de comunicação sem fio.

- Possui pinos `VCC`, `GND` e `DATA`.
- Não utiliza barramento SPI, I2C ou UART.
- O pino `DATA` controla diretamente a transmissão da portadora.
- `DATA = 1`: transmite a portadora RF.
- `DATA = 0`: desliga a portadora.

O módulo não interpreta bytes ou protocolos. Toda a codificação dos dados e a temporização são implementadas digitalmente no FPGA.

## 3. Protocolo de transmissão

O transmissor utiliza uma codificação por largura de pulso, na qual cada bit é representado por dois segmentos: HIGH e LOW.

Cada bit possui duração total de **4T**, sendo `T` a unidade básica de tempo.

### 3.1 Codificação dos bits

<div align="center">

| Bit | HIGH | LOW | Duração total |
|---|---|---|---|
| `0` | 1T | 3T | 4T |
| `1` | 3T | 1T | 4T |

</div>


A informação é representada pela duração dos níveis lógicos, e não apenas pela presença de uma transição.

<div align="center">
  <img src="./img/8bits segmento.PNG" alt="" width="60%">
  <p>Figura 1 - Exemplo de transmissão (00110100 - 0x34)</p>
</div>

### 3.2 Temporização

O período básico `T` é configurado através dos parâmetros genéricos. Considerando `T = 350 µs`, os tempos de transmissão são:

<div align="center">

| Parâmetro | Cálculo | Duração |
|---|---|---|
| `T` | Período básico | 350 µs |
| `T1bit` | 4T | 1,4 ms |
| `T8bits` | 8 × 4T | 11,2 ms |
| `TOFF` | 5T | 1,75 ms |
| `Ttotal` | T8bits + TOFF | 12,95 ms |

</div>

- **T1bit:** duração total de um bit, composto pelos segmentos HIGH e LOW.
- **T8bits:** tempo necessário para transmitir um byte completo (8 bits).
- **TOFF:** intervalo de silêncio após a transmissão do byte, mantendo a saída `tx` em nível LOW durante 5 períodos T.
- **Ttotal:** duração de uma transmissão completa, considerando os 8 bits e o intervalo TOFF.

## 4. Arquitetura do transmissor

O transmissor é implementado através de uma máquina de estados finitos (FSM), responsável por controlar a sequência de transmissão.

### 4.1 Máquina de estados

A FSM possui quatro estados:

<div align="center">

| Estado | Descrição |
|---|---|
| `IDLE` | Aguarda o pulso de início `start` |
| `BIT_H` | Transmite o segmento HIGH do bit atual |
| `BIT_L` | Transmite o segmento LOW do bit atual |
| `TOFF` | Mantém a saída em LOW durante 5T após o byte |

</div>


Fluxo de transmissão:

Durante os estados `BIT_H` e `BIT_L`, a máquina alterna entre os segmentos HIGH e LOW de cada bit.

Após o término do segmento LOW, o registrador de deslocamento é atualizado e o próximo bit é transmitido.

Quando o último bit do byte é concluído, a FSM entra no estado `TOFF`, garantindo um intervalo de silêncio antes de retornar para `IDLE`.

<div align="center">
  <img src="./img/FSM.png" alt="" width="90%">
  <p>Figura 2 - Maquina de Estados</p>
</div>

### 4.2 Função `seg_len()`

A função `seg_len()` determina a duração do segmento atual, em unidades de T.

Ela recebe dois parâmetros:

- `actual_state`: estado atual da FSM (`BIT_H` ou `BIT_L`);
- `bit`: valor do bit que está sendo transmitido.

A função retorna a quantidade de períodos T que o segmento deve durar.

<div align="center">

| Estado | Bit | Retorno |
|---|---|---|
| `BIT_H` | `0` | 1 |
| `BIT_H` | `1` | 3 |
| `BIT_L` | `0` | 3 |
| `BIT_L` | `1` | 1 |

</div>




Dessa forma, a função concentra a lógica de temporização dos bits em um único lugar, evitando a necessidade de duplicar a lógica de contagem para cada combinação.

A função não gera o sinal diretamente. Ela apenas informa ao contador de segmentos quanto tempo o segmento atual deve durar.

### 4.3 Contadores

O transmissor utiliza três contadores principais:

| Sinal | Função |
|---|---|
| `cnt` | Conta os ciclos de clock para gerar o período T |
| `seg_cnt` | Conta os períodos T dentro do segmento atual |
| `nbit` | Conta os bits transmitidos, de 0 a 7 |

O contador `cnt` gera o sinal `tick`, que indica o final de cada período T.

O contador `seg_cnt` é atualizado somente quando `tick = '1'`, permitindo contar períodos T completos.

Para segmentos de 1T, o contador utiliza apenas o valor 0.

Para segmentos de 3T, o contador percorre:

```text
0 → 1 → 2
```

A comparação é realizada com:

```vhdl
seg_cnt = seg_len(state, sh(7)) - 1
```

O valor `-1` é necessário porque o contador começa em zero. Assim, para um segmento de 3T, o valor final da comparação é 2.

### 4.4 Registrador de deslocamento

O sinal `sh` armazena o byte recebido pela entrada `data`.

O transmissor envia os bits começando pelo mais significativo (MSB).

Após cada bit completo, o registrador é deslocado:

```vhdl
sh <= sh(6 downto 0) & '0';
```

Isso permite que o próximo bit ocupe a posição `sh(7)`.

O contador `nbit` controla a quantidade de bits transmitidos. Quando chega ao valor 7, o transmissor identifica que o byte foi concluído e inicia o intervalo `TOFF`.

### 4.5 Estado TOFF

Após a transmissão dos 8 bits, a FSM entra no estado `TOFF`.

Esse estado mantém a saída `tx` em nível LOW durante cinco períodos T:

Para T = 350 µs, 5T = 1750us

O contador `seg_cnt` percorre os valores de 0 a 4, totalizando cinco períodos.

O estado `TOFF` permite separar os pacotes transmitidos e cria um intervalo de silêncio entre transmissões.



### 4.6 Testes de transmissão e tempos

A transmissão foi feita a partir do softcore enviando o valor de 0x34.

O período básico `T` é configurado através dos parâmetros genéricos. Considerando `T = 350 µs`, os tempos de transmissão relembrando, são:

<div align="center">

| Parâmetro | Cálculo | Duração |
|---|---|---|
| `T` | Período básico | 350 µs |
| `T1bit` | 4T | 1,4 ms |
| `T8bits` | 8 × 4T | 11,2 ms |
| `TOFF` | 5T | 1,75 ms |
| `Ttotal` | T8bits + TOFF | 12,95 ms |

</div>

Portanto, foram verificadas no osciloscópio, sendo:

<div align="center">
  <img src="./img/1bit_segmento.PNG" alt="" width="60%">
  <p>Figura 3 - Tempo de 1 bit do segmento</p>
</div>

<div align="center">
  <img src="./img/8bits segmento.PNG" alt="" width="60%">
  <p>Figura 4 - Tempo de transmissão de 1 Byte (8 bits)</p>
</div>

<div align="center">
  <img src="./img/toff.PNG" alt="" width="60%">
  <p>Figura 5 - Tempo Toff</p>
</div>

## 5. Interface do periférico

<div align="center">

| Sinal | Direção | Descrição |
|---|---|---|
| `clk` | Entrada | Clock do FPGA |
| `rst_a` | Entrada | Reset assíncrono ativo em nível alto |
| `start` | Entrada | Pulso de um clock para iniciar transmissão |
| `data` | Entrada | Byte de 8 bits a transmitir |
| `tx` | Saída | Sinal digital conectado ao FS1000A |
| `busy` | Saída | Indica transmissão ou intervalo TOFF |


</div>



O sinal `busy` permanece em nível alto durante os estados `BIT_H`, `BIT_L` e `TOFF`.

Quando a FSM retorna para `IDLE`, o sinal `busy` volta para nível LOW, indicando que o transmissor está pronto para receber outro byte.

## 6. Simulação

A validação inicial do transmissor é realizada no ModelSim através do testbench `RF_tx_tb.vhd` e do script `tb_RF_tx.do`.

O testbench realiza:

1. Geração do clock de 1 MHz.
2. Aplicação do reset.
3. Envio de um byte de teste (`x"34"`).
4. Observação dos sinais `tx` e `busy`.
5. Verificação da sequência de estados e temporização.

Os sinais internos da FSM podem ser observados na waveform:

- `state`: estado atual da máquina;
- `cnt`: contador de clocks;
- `seg_cnt`: contador de períodos T;
- `nbit`: índice do bit transmitido;
- `sh`: registrador de deslocamento;
- `tick`: pulso de temporização.

<div align="center">
  <img src="./img/simulação.png" alt="" width="100%">
  <p>Figura 6 - Simulação ModelSim</p>
</div>


