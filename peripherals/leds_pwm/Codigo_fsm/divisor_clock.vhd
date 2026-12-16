-------------------------------------------------------------------------------
--! @file   divisor_clock.vhd
--! @brief  Divisor de frequencia -> gerador de pulso de habilitacao.
--!
--! Versao original: Giovanna Liz Souza (PLD 2025.2), Codigo_fsm/divisor_clock.vhd
--! Melhorias (Mateus Fontana Tatim, PLD 2026.2, 12/2026):
--!   1. A saida deixa de ser um clock derivado (clock_div, usado como clock
--!      da FSM) e passa a ser um pulso de 1 ciclo (enable_out). Toda a logica
--!      continua no MESMO clock -> sem skew, analise de timing correta.
--!   2. Reset assincrono e entrada 'enable' (contador parado quando desligado).
--!   3. 'cont' com faixa limitada (integer range) -> o Quartus infere apenas
--!      os bits necessarios, e nao um contador de 32 bits.
--!   4. ieee.numeric_std no lugar das bibliotecas nao padronizadas
--!      std_logic_arith / std_logic_unsigned.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity divisor_clock is
    generic(
        DIVISAO : positive := 4     --! um pulso a cada DIVISAO ciclos de clock
    );
    port(
        clock      : in  std_logic;
        reset      : in  std_logic;
        enable     : in  std_logic;  --! '0' zera e para o contador
        enable_out : out std_logic   --! pulso de 1 ciclo (clock enable)
    );
    
end entity divisor_clock;

architecture RTL of divisor_clock is
    signal cont : integer range 0 to DIVISAO - 1;
begin

    process(clock, reset) is
    begin
        if reset = '1' then
            cont       <= 0;
            enable_out <= '0';
        elsif rising_edge(clock) then
            enable_out <= '0';
            if enable = '0' then
                cont <= 0;
            elsif cont = DIVISAO - 1 then
                cont       <= 0;
                enable_out <= '1';
            else
                cont <= cont + 1;
            end if;
        end if;
    end process;

end architecture RTL;
