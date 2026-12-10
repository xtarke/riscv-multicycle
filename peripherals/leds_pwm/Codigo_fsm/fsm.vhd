-------------------------------------------------------------------------------
--! @file   fsm.vhd
--! @brief  Animacao "barrinha" de brilho (modo automatico do periferico).
--!
--! Versao original: Giovanna Liz Souza (PLD 2025.2), Codigo_fsm/fsm.vhd
--!   Estados IDLE, A..E acendem 0..4 LEDs com brilhos 10/30/60/90 %,
--!   progredindo ou regredindo conforme 'progr_regr'.
--! Melhorias (Mateus Fontana Tatim, PLD 2026.2, 12/2026):
--!   1. CORRECAO: o port map original usava pwm_25/pwm_50, portas que nao
--!      existem no pwm_gen (pwm_10/pwm_30) -> o projeto nao compilava.
--!   2. A FSM avancava no clock derivado 'clock_1hz' (na verdade 500 Hz com
--!      DIVISAO = 100_000 a 50 MHz). Agora usa o clock do sistema e avanca
--!      somente no pulso 'step' (clock enable).
--!   3. Reescrita no padrao da disciplina: fsmProcess (transicoes, reset
--!      assincrono) + mooreProcess (saidas dependem so do estado).
--!   4. A FSM nao gera mais o PWM: ela apenas DEFINE os duties (8 bits) e o
--!      pwm_gen produz as ondas. Separacao entre controle e datapath.
--!   5. ieee.numeric_std no lugar de std_logic_arith/std_logic_unsigned.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity fsm is
    port(
        clk        : in  std_logic;
        rst        : in  std_logic;
        enable     : in  std_logic;  --! habilitado = 1 / desabilitado = 0
        step       : in  std_logic;  --! pulso que faz a animacao avancar
        progr_regr : in  std_logic;  --! progressao = 0 / regressao = 1
        --! duties dos LEDs 0..3 (8 bits cada), LED n em duties(8*n+7 downto 8*n)
        duties     : out std_logic_vector(31 downto 0)
    );
end entity fsm;

architecture RTL of fsm is
    type state_type is (IDLE, A, B, C, D, E);
    signal state : state_type;

    -- brilhos do projeto original (10/30/60/90%) na escala de 8 bits
    constant DC_0  : std_logic_vector(7 downto 0) := x"00";  --   0 =  0%
    constant DC_10 : std_logic_vector(7 downto 0) := x"1A";  --  26 = 10%
    constant DC_30 : std_logic_vector(7 downto 0) := x"4D";  --  77 = 30%
    constant DC_60 : std_logic_vector(7 downto 0) := x"99";  -- 153 = 60%
    constant DC_90 : std_logic_vector(7 downto 0) := x"E6";  -- 230 = 90%

begin

fsmProcess : process(clk, rst) is
begin

    if rst = '1' then
        state <= IDLE;
    elsif rising_edge(clk) then
        if enable = '0' then
            state <= IDLE;
        elsif step = '1' then
            case state is
                when IDLE =>
                    state <= A;
                when A =>
                    if progr_regr = '1' then
                        state <= E;
                    else
                        state <= B;
                    end if;
                when B =>
                    if progr_regr = '1' then
                        state <= A;
                    else
                        state <= C;
                    end if;
                when C =>
                    if progr_regr = '1' then
                        state <= B;
                    else
                        state <= D;
                    end if;
                when D =>
                    if progr_regr = '1' then
                        state <= C;
                    else
                        state <= E;
                    end if;
                when E =>
                    if progr_regr = '1' then
                        state <= D;
                    else
                        state <= A;
                    end if;
            end case;
        end if;
    end if;
end process fsmProcess;


mooreProcess : process(state) is
begin
    duties <= (others => '0');
        case state is
            when IDLE =>
                duties <= DC_0  & DC_0  & DC_0  & DC_0;
            when A =>
                duties <= DC_0  & DC_0  & DC_0  & DC_0;
            when B =>
                duties <= DC_0  & DC_0  & DC_0  & DC_10;
            when C =>
                duties <= DC_0  & DC_0  & DC_30 & DC_10;
            when D =>
                duties <= DC_0  & DC_60 & DC_30 & DC_10;
            when E =>
                duties <= DC_90 & DC_60 & DC_30 & DC_10;
        end case;
    end process mooreProcess;

end architecture RTL;
