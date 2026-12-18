library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity testbench is
end entity testbench;

architecture sim of testbench is

    signal clk_tb     : std_logic := '0';
    signal rst_tb     : std_logic := '1';
    signal data_tb    : std_logic := '0';
    signal data_out_tb: std_logic_vector(7 downto 0);

    -- bytes de teste
    constant byte1_tb : std_logic_vector(7 downto 0) := "10100101";
    constant byte2_tb : std_logic_vector(7 downto 0) := "00111100";

begin

    dut : entity work.mx_rm_5v
        port map(
            clk      => clk_tb,
            rst      => rst_tb,
            data     => data_tb,
            data_out => data_out_tb
        );

    process
    begin
        clk_tb <= '0';
        wait for 500 ns;
        clk_tb <= '1';
        wait for 500 ns;
    end process;

    process
    begin
        rst_tb  <= '1';
        data_tb <= '0';
        wait for 50 us;
        rst_tb  <= '0';
        wait for 200 us;

        data_tb <= '1'; 
        wait for 1050 us; -- Bit 1 (3T alto)
        data_tb <= '0'; 
        wait for 350 us;  --       (1T baixo)

        data_tb <= '1'; 
        wait for 350 us;  -- Bit 0 (1T alto)
        data_tb <= '0'; 
        wait for 1050 us; --       (3T baixo)

        data_tb <= '1'; 
        wait for 650 us;  -- Bit invalido
        data_tb <= '0'; 
        wait for 700 us;

        -- Envia um byte inteiro de teste
        for i in 7 downto 0 loop
            if byte1_tb(i) = '1' then
                data_tb <= '1'; 
                wait for 1050 us;
                data_tb <= '0'; 
                wait for 350 us;
            else
                data_tb <= '1'; 
                wait for 350 us;
                data_tb <= '0';
                wait for 1050 us;
            end if;
        end loop;

        -- Envia so 3 bits e espera passar do toff (> 1750 us)
        data_tb <= '1'; 
        wait for 1050 us; 
        data_tb <= '0'; 
        wait for 350 us;
        data_tb <= '1'; 
        wait for 350 us;  
        data_tb <= '0'; 
        wait for 1050 us;
        data_tb <= '1'; 
        wait for 1050 us; 
        data_tb <= '0'; 
        wait for 2200 us;

        -- Envia outro byte inteiro de teste
        for i in 7 downto 0 loop
            if byte2_tb(i) = '1' then
                data_tb <= '1'; wait for 1050 us;
                data_tb <= '0'; wait for 350 us;
            else
                data_tb <= '1'; wait for 350 us;
                data_tb <= '0'; wait for 1050 us;
            end if;
        end loop;
        wait;
    end process;
end architecture sim;
