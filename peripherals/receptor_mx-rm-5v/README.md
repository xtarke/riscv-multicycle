# Periférico Receptor RF 433 MHz (MX-RM-5V)

Este projeto implementa, em VHDL, um periférico receptor e decodificador de sinais RF para o módulo **MX-RM-5V** (433 MHz ASK/OOK), integrado ao barramento de dados do processador softcore **RISC-V multiciclo** na placa FPGA **DE10-Lite (MAX 10)**.

O periférico decodifica quadros seriais de 8 bits modulados por largura de pulso (PWM) recebidos pelo pino físico `ARDUINO_IO(0)` e disponibiliza o último byte válido em um registrador mapeado em memória (MMIO). O software em C executado pelo softcore RISC-V lê continuamente esse registrador e exibe o valor recebido nos displays de 7 segmentos da placa (`HEX0..HEX5`).

---

## Protocolo de Comunicação

O protocolo de recepção foi definido em conjunto com o projeto parceiro do transmissor RF, operando sobre o clock principal de **1 MHz** ($1\text{ ciclo} = 1\,\mu\text{s}$), com unidade base de tempo $T = 350\,\mu\text{s}$ e transmissão **MSB primeiro** (bit 7 até bit 0):

| Símbolo / Evento | Tempo em Nível Alto | Tempo em Nível Baixo | Duração Total |
|---|---|---|---|
| **Bit `0`** | $1T = 350\,\mu\text{s}$ | $3T = 1050\,\mu\text{s}$ | $4T = 1400\,\mu\text{s}$ |
| **Bit `1`** | $3T = 1050\,\mu\text{s}$ | $1T = 350\,\mu\text{s}$ | $4T = 1400\,\mu\text{s}$ |
| **Timeout ($t_{\text{off}}$)** | — | $\ge 5T = 1750\,\mu\text{s}$ | Limpa byte incompleto |

---

## Arquitetura do Hardware (`mx-rm-5v.vhd`)

### 1. Amostragem Síncrona
Em vez de utilizar detecção de borda assíncrona no sinal externo de dados, o circuito mantém todo o processamento síncrono ao `rising_edge(clk)` de 1 MHz. O processo `tick_gen` divide o clock contando `SAMPLE_CYCLES = 50` ciclos e gera um pulso de habilitação (`sample_tick`) a cada **50 µs**.

Com amostragem de $50\,\mu\text{s}$, definiram-se janelas de tolerância para absorver variações de largura de pulso e rejeitar ruídos fora de faixa:
* **Bit `0` (ideal = 7 amostras / $350\,\mu\text{s}$):** aceito entre **5 e 9 amostras** ($250\,\mu\text{s}$ a $450\,\mu\text{s}$).
* **Bit `1` (ideal = 21 amostras / $1050\,\mu\text{s}$):** aceito entre **19 e 23 amostras** ($950\,\mu\text{s}$ a $1150\,\mu\text{s}$).
* **Timeout de inatividade ($t_{\text{off}}$):** **36 amostras** consecutivas em nível baixo ($1800\,\mu\text{s} \ge 1750\,\mu\text{s}$).

### 2. Máquina de Estados Finitos (FSM)
A decodificação em `mx-rm-5v.vhd` é controlada por uma FSM de **5 estados**:
1. **`IDLE`**: a cada `sample_tick`, conta a quantidade de amostras consecutivas em nível alto (`cnt_high`). Caso ultrapasse `HIGH_MAX` (23 amostras), transita para `BIT_INVALIDO`. Quando o sinal retorna a `'0'` com `cnt_high > 0`, classifica o pulso em `BIT_LOW` (`5..9`), `BIT_HIGH` (`19..23`) ou `BIT_INVALIDO` (demais valores). Enquanto permanece em `'0'` com um byte parcial em andamento (`bit_cnt > 0`), incrementa `cnt_low` até `TOFF_SAMPLES` (36 amostras), descartando o byte incompleto em caso de timeout.
2. **`BIT_HIGH`**: armazena `'1'` na posição `rx_byte(7 - bit_cnt)`. Se `bit_cnt = 7` (8º bit recebido), avança para `SEND`; caso contrário, incrementa `bit_cnt` e retorna a `IDLE`.
3. **`BIT_LOW`**: armazena `'0'` na posição `rx_byte(7 - bit_cnt)`. Se `bit_cnt = 7`, avança para `SEND`; caso contrário, incrementa `bit_cnt` e retorna a `IDLE`.
4. **`BIT_INVALIDO`**: zera `bit_cnt`, `rx_byte`, `cnt_high` e `cnt_low`, aguardando a linha `data` retornar a `'0'` antes de voltar para `IDLE`.
5. **`SEND`**: transfere o byte completo `rx_byte` para o registrador de saída `data_out_reg`, limpa os registradores temporários e retorna a `IDLE`.

---

## Integração com o Softcore RISC-V e Depuração de Endereçamento

A integração ao processador RISC-V utiliza mapeamento em memória (*Memory-Mapped I/O*) no espaço de periféricos (`MY_CHIPSELECT = "10"`, base `0x04000000`). Durante a integração e depuração junto ao professor, dois detalhes críticos da arquitetura `riscv-multicycle` foram identificados e solucionados:

### 1. Conversão Decimal vs. Hexadecimal do Endereço Base
No cabeçalho C `software/_core/hardware.h`, o periférico foi alocado no **slot 33 (decimal)**:

```c
#define MX_RM_5V_BASE_ADDRESS (*(_IO32 *) (PERIPH_BASE + 33*16*4))
```

* Em bytes, o endereço acessado pelo software em C é `0x04000000 + 2112 = 0x04000840`.
* No hardware do processador (`core/core.vhd`), o barramento `daddress` opera endereçado por **palavra de 32 bits** (`addr(31 downto 2)`, ou seja, divisão por 4), resultando em `daddress = 0x01000210` (pois $33_{10} = 21_{16}$).
* Assim, para que o hardware VHDL responda exatamente ao slot `33` decimal do C:
  * Em `memory/iodatabusmux.vhd` (`with daddress(19 downto 4) select`): mapeado `ddata_r_mx_rm_5v when x"0021"`.
  * Em `mx-rm-5v.vhd`: configurado `MY_WORD_ADDRESS : unsigned(15 downto 0) := x"0210"`.

### 2. Estabilidade de `ddata_r` na Leitura Multiciclo
No processo `bus_read`, o barramento `ddata_r` inicialmente era zerado por padrão a cada borda de subida do clock quando `d_rd` deixava de estar ativo. Como o núcleo RISC-V é **multiciclo**, limpar `ddata_r` imediatamente fazia com que o dado fosse perdido antes da captura no estágio de *write-back*. Ao manter o valor registrado em `ddata_r` após a leitura válida no endereço `x"0210"`, a transferência para os registradores da CPU passou a ocorrer de forma consistente.

---

## Estrutura de Arquivos

* **Hardware e Simulação (`peripherals/receptor_mx-rm-5v/`):**
  * `mx-rm-5v.vhd`: implementação da FSM do receptor RF e registrador MMIO de leitura.
  * `testbench.vhd` e `tb.do`: testbench unitário do hardware (valida recepção de bits válidos, pulso inválido, timeout `toff` e recepção de bytes completos `0xA5` e `0x3C`).
  * `core_testbench.vhd` e `core_testbench.do`: testbench completo integrando o `mx_rm_5v` ao softcore RISC-V executando o firmware compilado (`quartus_main.hex`) e atualizando os displays `HEX0..HEX5`.
  * `sint/de10_lite/`: projeto Quartus Prime (`de10_lite.qpf`, `de10_lite.qsf`, `de10_lite.vhd`) configurado para síntese na DE10-Lite.
* **Software C (`software/receptor_mx-rm-5v/`):**
  * `mx_rm_5v.h` e `mx_rm_5v.c`: driver de leitura do registrador `MX_RM_5V_DATA`.
  * `main.c` e `Makefile`: aplicação que lê continuamente o byte decodificado (`mx_rm_5v_read()`) e escreve o valor em `SEGMENTS_BASE_ADDRESS`.

---

## Como Executar as Simulações (ModelSim)

Abra o ModelSim dentro da pasta `peripherals/receptor_mx-rm-5v/`:

1. **Simulação unitária do periférico (somente hardware):**
   ```tcl
   do tb.do
   ```
   Valida a recepção de bits válidos (`BIT_HIGH`, `BIT_LOW`), o descarte de pulsos fora da janela (`BIT_INVALIDO`), a recepção completa do byte `0xA5`, a limpeza automática de quadro incompleto por timeout (`toff >= 1750 us`) e a recepção alinhada do byte seguinte `0x3C`:

   ![Simulação Unitária do Hardware](./images/simulacao_hardware.png)

2. **Simulação completa integrada ao Softcore RISC-V:**
   ```tcl
   do core_testbench.do
   ```
   Na simulação integrada, o estímulo injeta quadros PWM correspondentes aos bytes `0xA5` e `0x3C` no pino `ARDUINO_IO(0)`. É possível observar a máquina de estados decodificando os bits, o softcore RISC-V lendo `0x000000A5` / `0x0000003C` em `ddata_r_mx_rm_5v` (endereço `0x01000210`) e atualizando os displays de 7 segmentos (`raw_data = 000000A5` → `HEX1 = 0x88` [`A`] / `HEX0 = 0x92` [`5`], e em seguida `raw_data = 0000003C` → `HEX1 = 0xB0` [`3`] / `HEX0 = 0xA7` [`c`]):

   ![Simulação Integrada com Softcore RISC-V](./images/simulacao_softcore.png)

---

## Validação e Trabalhos Futuros (`TODO`)

Durante os testes em bancada, observou-se a presença de elevado ruído elétrico/RF na saída digital do módulo receptor **MX-RM-5V** (comportamento típico de receptores regenerativos ASK/OOK com ganho automático AGC quando na ausência ou variação de portadora), o que inviabilizou o teste limpo de transmissão sem fio em hardware real dentro do tempo disponível. Por orientação do professor, toda a validação funcional do decodificador e de sua comunicação com o softcore RISC-V foi concluída e comprovada por simulação completa no ModelSim.

### TODO para próximos alunos
* [ ] **Validar em hardware real na DE10-Lite** utilizando o par transmissor/receptor 433 MHz em bancada (lembrando de adequar o nível lógico de 5 V do pino `DATA` do MX-RM-5V para o padrão 3,3 V LVTTL do `ARDUINO_IO(0)` da DE10-Lite por meio de divisor resistivo ou conversor de nível, além do uso de antena $\lambda/4 \approx 17{,}3\text{ cm}$).
* [ ] **Implementar pré-filtragem / sincronismo de quadro (preâmbulo + *sync byte* ou *checksum*)** no protocolo entre transmissor e receptor para mitigar falsos disparos provocados pelo ruído contínuo do AGC do MX-RM-5V em repouso.
