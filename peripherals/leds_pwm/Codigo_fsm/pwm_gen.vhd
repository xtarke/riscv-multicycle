-------------------------------------------------------------------------------
--! @file   pwm_gen.vhd
--! @brief  Gerador PWM de N canais com duty programavel.
--!
--! Versao original: Giovanna Liz Souza (PLD 2025.2), Codigo_fsm/pwm_gen.vhd
--!   - contador 0..99 e 4 saidas com duty FIXO (10, 30, 60 e 90 %).
--! Melhorias (Mateus Fontana Tatim, PLD 2026.2, 12/2026):
--!   1. Duty PROGRAMAVEL de 8 bits por canal (0..255) em vez de 4 valores fixos.
--!   2. N canais (generic N_CHANNELS, 10 na DE10-Lite) via for generate.
--!   3. Contador de 8 bits compartilhado (0..255) que avanca no pulso 'tick'
--!      vindo do divisor_clock (frequencia ajustavel sem clock derivado).
--!   4. Cada canal e uma maquina de estados de Moore (pwm_channel.vhd), no
--!      padrao fsmProcess + mooreProcess visto em aula.
--!   5. Reset assincrono e ieee.numeric_std.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pwm_gen is
    generic(
        N_CHANNELS : positive := 10
    );
    port(
        clock  : in  std_logic;
        reset  : in  std_logic;
        en     : in  std_logic;
        tick   : in  std_logic;
        --! duties concatenados: canal n em duties(8*n+7 downto 8*n)
        duties : in  std_logic_vector(8 * N_CHANNELS - 1 downto 0);
        pwm    : out std_logic_vector(N_CHANNELS - 1 downto 0)
    );
end entity pwm_gen;

architecture RTL of pwm_gen is
    signal cont : unsigned(7 downto 0);
    -- duties ja convertidos para unsigned: a conversao fica fora do port map
    type duty_array_t is array (0 to N_CHANNELS - 1) of unsigned(7 downto 0);
    signal duty_u : duty_array_t;
begin

    -- contador compartilhado: 0..255, avanca a cada tick
    contador : process(clock, reset) is
    begin
        if reset = '1' then
            cont <= (others => '0');
        elsif rising_edge(clock) then
            if tick = '1' then
                cont <= cont + 1;          -- 255 -> 0 automaticamente
            end if;
        end if;
    end process contador;

    -- um canal (FSM de Moore) por saida
    canais : for n in 0 to N_CHANNELS - 1 generate
        duty_u(n) <= unsigned(duties(8 * n + 7 downto 8 * n));

        canal : entity work.pwm_channel
            port map(
                clk     => clock,
                rst     => reset,
                en      => en,
                tick    => tick,
                counter => cont,
                duty    => duty_u(n),
                pwm     => pwm(n)
            );
    end generate canais;

end architecture RTL;
