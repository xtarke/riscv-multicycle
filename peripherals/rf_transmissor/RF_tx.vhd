
 --  @file RF_tx_tb.vhd usando o RF_tx_1.vhd
 --
 --  Created on: 27/11/2026
 --      Author: Lucas Martins Wollinger
 --      Instituto Federal de Santa Catarina

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity rf_tx is

    generic(
        CLK_HZ : natural := 1000000;   -- Frequência de clock usada: 1 MHz
        T_US   : natural := 350         -- Período básico T: 350 us
    );

    port(
        clk   : in  std_logic;
        rst_a : in  std_logic;
        start : in  std_logic;          -- Pulso de 1 clock para iniciar transmissão
        data  : in  std_logic_vector(7 downto 0); -- Byte a transmitir, ex: x"34"
        tx    : out std_logic;          -- DATA do transmissor RF 433 MHz
        busy  : out std_logic           -- Indica transmissão ou TOFF em andamento
    );
end entity;

architecture rtl of rf_tx is

    -- Estados da máquina de estados
    type state_t is (IDLE, BIT_H, BIT_L, TOFF);

    -- Número de clocks necessários para gerar o período T
    -- Para 1 MHz e T = 350 us:
    -- TICKS = 1 * 350 = 350 clocks
    constant TICKS : natural := (CLK_HZ / 1000000) * T_US;

    -- Estado
    signal state : state_t := IDLE;

    -- Contador de clocks para gerar o tick de período T
    signal cnt : natural range 0 to TICKS - 1 := 0;

    -- Conta quantos períodos T já passaram no segmento atual
    -- Vai até 4 para contar os 5 períodos do TOFF
    signal seg_cnt : natural range 0 to 4 := 0;

    -- Conta os bits transmitidos: 0 até 7
    signal nbit : natural range 0 to 7 := 0;

    -- Registrador de deslocamento dos dados
    -- O bit mais significativo é transmitido primeiro (MSB)
    signal sh : std_logic_vector(7 downto 0) := (others => '0');

    -- Pulso de um clock a cada período T
    signal tick : std_logic;

    -- Função que define a duração do segmento atual
    -- Retorna a duração em unidades de T
    function seg_len(actual_state : state_t; bit_value : std_logic) return natural is
    begin
        case actual_state is

            -- Estado BIT HIGH
            when BIT_H =>
                if bit_value = '1' then
                    return 3;           -- Bit 1: HIGH dura 3T
                else
                    return 1;           -- Bit 0: HIGH dura 1T
                end if;

            -- Estado BIT LOW
            when BIT_L =>
                if bit_value = '1' then
                    return 1;           -- Bit 1: LOW dura 1T
                else
                    return 3;           -- Bit 0: LOW dura 3T
                end if;
            
                -- Outros estados
            when others =>
                return 1;
        end case;
    end function seg_len;

begin

    tick <= '1' when cnt = TICKS - 1 else '0'; -- O tick é um indicador que o segmento foi finalizado (FLAG DE PERIODO)

    -- Saída TX fica em HIGH somente durante BIT_H
    -- Nos estados IDLE, BIT_L e TOFF, TX fica em LOW
    tx <= '1' when state = BIT_H else '0';
    busy <= '0' when state = IDLE else '1'; -- BUSY fica ativo durante transmissão e durante TOFF (FLAG DE PACOTE)

    process(clk, rst_a)
    begin
        -- Reset assíncrono ativo em nível alto
        if rst_a = '1' then
            state   <= IDLE;
            cnt     <= 0;
            seg_cnt <= 0;
            nbit    <= 0;
            sh      <= (others => '0');

        elsif rising_edge(clk) then

            -- Contador de T
            -- Fica zerado em IDLE
            -- Reinicia quando chega ao final do período T
            if state = IDLE or cnt = TICKS - 1 then
                cnt <= 0;
            else
                cnt <= cnt + 1;
            end if;

            -- Máquina de estados
            case state is
                -- Estado de espera
                when IDLE =>
                    if start = '1' then -- só inicia a transmissão com o start = 1
                        -- Carrega o byte que será transmitido
                        sh <= data;
                        seg_cnt <= 0;
                        nbit    <= 0;
                        -- Inicia a transmissão pelo segmento HIGH
                        state <= BIT_H;
                    end if;

                -- Estados de transmissão dos bits
                when BIT_H | BIT_L => -- bitH ou bitL
                    -- Atualiza os segmentos somente a cada período T
                    if tick = '1' then
                        -- Verifica se o segmento atual terminou
                        if seg_cnt = seg_len(state, sh(7)) - 1 then
                            -- Reinicia o contador do segmento
                            seg_cnt <= 0;
                            if state = BIT_H then
                                -- Após HIGH, passa para LOW
                                state <= BIT_L;
                            else
                                -- SHIFT (O próximo bit passa para sh(7))
                                sh <= sh(6 downto 0) & '0';
                                -- Verifica se o último bit foi transmitido
                                if nbit = 7 then
                                    -- Entra no estado de silêncio TOFF
                                    state   <= TOFF;
                                    seg_cnt <= 0;
                                    nbit <= 0; -- reset da variável bit (testbench ficava em 7 sempre se não houvesse outro envio)
                                else
                                    -- Avança para o próximo bit
                                    nbit  <= nbit + 1;
                                    state <= BIT_H;
                                end if;
                            end if;
                        else
                            -- Continua contando a duração do segmento
                            seg_cnt <= seg_cnt + 1;
                        end if;
                    end if;

                -- Estado de TOFF entre transmissões
                when TOFF =>
                    -- Aguarda os períodos T do silêncio
                    if tick = '1' then
                        -- Conta 5 períodos T: 0, 1, 2, 3 e 4
                        if seg_cnt = 4 then
                            -- TOFF terminou
                            seg_cnt <= 0;
                            -- Retorna para espera de novo start
                            state <= IDLE;
                        else
                            -- Continua contando o TOFF
                            seg_cnt <= seg_cnt + 1;
                        end if;
                    end if;
            end case;
        end if;
    end process;

end architecture rtl;