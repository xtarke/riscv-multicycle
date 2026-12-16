-------------------------------------------------------------------------------
--! @file   pwm_channel.vhd
--! @brief  Um canal PWM implementado como maquina de estados de Moore.
--! Autor:  Mateus Fontana Tatim (PLD 2026.2, 12/2026)
--!
--! Estados:
--!   DESLIGADO : periferico desabilitado (EN = 0), saida em 0
--!   BAIXO     : parte baixa do periodo, saida em 0
--!   ALTO      : parte alta do periodo, saida em 1
--!
--! Transicoes (avaliadas apenas quando tick = '1'):
--!   DESLIGADO -> BAIXO     : en = '1'
--!   BAIXO     -> ALTO      : fim do periodo (contador = 255) e duty /= 0
--!   ALTO      -> BAIXO     : proximo valor do contador alcanca o duty
--!   qualquer  -> DESLIGADO : en = '0'
--!
--! Resultado: a saida fica em '1' durante 'duty' ticks a cada 256 ticks.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pwm_channel is
    port(
        clk     : in std_logic;
        rst     : in std_logic;
        en      : in std_logic;
        tick    : in std_logic;
        counter : in unsigned(7 downto 0);
        duty    : in unsigned(7 downto 0);

        pwm     : out std_logic
    );
end entity pwm_channel;

architecture RTL of pwm_channel is
    type state_type is (DESLIGADO, BAIXO, ALTO);
    signal state : state_type;

begin

fsmProcess : process(clk, rst) is
begin

    if rst = '1' then
        state <= DESLIGADO;
    elsif rising_edge(clk) then
        case state is
            when DESLIGADO =>
                if en = '1' then
                    state <= BAIXO;
                end if;
            when BAIXO =>
                if en = '0' then
                    state <= DESLIGADO;
                elsif tick = '1' and counter = 255 and duty /= 0 then
                    state <= ALTO;
                end if;
            when ALTO =>
                if en = '0' then
                    state <= DESLIGADO;
                -- counter + 1 em 9 bits para 255 + 1 nao virar 0
                elsif tick = '1' and ('0' & counter) + 1 >= ('0' & duty) then
                    state <= BAIXO;
                end if;
        end case;
    end if;
end process fsmProcess;


mooreProcess : process(state) is
begin
    pwm <= '0';
        case state is
            when DESLIGADO =>
                pwm <= '0';
            when BAIXO =>
                pwm <= '0';
            when ALTO =>
                pwm <= '1';
        end case;
    end process mooreProcess;

end architecture RTL;
