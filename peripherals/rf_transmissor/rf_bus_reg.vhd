--  @file rf_bus_reg.vhd
--
--  Registrador de barramento do transmissor RF (chip select + decodificação de endereço)
--
--  SOFTCORE --> rf_bus_reg --> rf_tx
--
-- Mapa de registradores (endereço de palavra, base = MY_WORD_ADDRESS):
--   base + 0 : RF_DATA (W) bits 7..0 = byte a transmitir
--   base + 1 : RF_CTRL (W) bit 0 = START (escrever 1 gera um pulso de 1 clock)
-- Só escrita: o softcore não lê nada deste periférico.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity rf_bus_reg is

    generic(
        --! Chip select
        MY_CHIPSELECT     : std_logic_vector(1 downto 0) := "10";
        -- Periférico 30 do hardware.h: 30 * 16 palavras = 480 = x"01E0"
        MY_WORD_ADDRESS   : unsigned(15 downto 0) := x"1E00"; -- x"01E0"; slot 30
        -- MY_WORD_ADDRESS   : unsigned(15 downto 0) := x"0300";
        DADDRESS_BUS_SIZE : integer := 32
    );

    port(
        clk   : in std_logic;
        rst_a : in std_logic;

        -- Barramento do softcore
        daddress : in unsigned(DADDRESS_BUS_SIZE-1 downto 0);
        ddata_w  : in std_logic_vector(31 downto 0);
        d_we     : in std_logic;
        dcsel    : in std_logic_vector(1 downto 0);

        -- Saídas para o rf_tx
        busy : out std_logic;                       -- Pulso de 1 clock para iniciar transmissão
        -- tx  : out std_logic_vector(7 downto 0)     -- Byte a transmitir
        tx : out std_logic 
    );
end entity;



architecture rtl of rf_bus_reg is

    signal start : std_logic;                       -- Pulso de 1 clock para iniciar transmissão
    signal data  : std_logic_vector(7 downto 0);     -- Byte a transmitir

begin

    rf_tx_inst : entity work.rf_tx
        generic map(
            CLK_HZ => 1000000,
            T_US   => 350
        )
        port map(
            clk   => clk,
            rst_a => rst_a,
            start => start,
            data  => data,
            tx    => tx,
            busy  => busy
        );
    

    process(clk, rst_a)
    begin
        if rst_a = '1' then
            start <= '0';
            data  <= (others => '0');

        elsif rising_edge(clk) then
            -- Padrão: start dura só 1 clock (volta a 0 no ciclo seguinte)
            start <= '0';
            -- Escrita na região de I/O do periférico
            if d_we = '1' and dcsel = MY_CHIPSELECT then
                if daddress(15 downto 0) = MY_WORD_ADDRESS then
                    -- RF_DATA: guarda o byte a transmitir
                    data <= ddata_w(7 downto 0);
                elsif daddress(15 downto 0) = (MY_WORD_ADDRESS + 1) then
                    -- RF_CTRL: bit 0 = START (escrever 0 não faz nada)
                    start <= ddata_w(0);
                end if;

            end if;
        end if;
    end process;

end architecture rtl;
