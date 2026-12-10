-------------------------------------------------------------------------------
--! @file   testbench.vhd
--! @brief  Testbench do periferico led_pwm (sem o core).
--!         Substitui o testbench.vhd original (Giovanna Liz Souza, 2025.2).
--! Autor:  Mateus Fontana Tatim (PLD 2026.2, 12/2026)
--!         O testbench faz o papel do core: escreve nos registradores pelo
--!         barramento e o resultado e conferido nas formas de onda.
--!
--!  t (us)   acao                              o que ver na forma de onda
--!  0..5     reset                             pwm_out = 0
--!  10..13   DUTY0..3 = 26, 77, 153, 230       duty_reg recebe os valores
--!  14       CTRL = 1 (EN)                     LEDs 0..3 com larguras diferentes
--!  535      le DUTY2                          ddata_r = 153 (x99)
--!  557      CTRL = 3 (EN + AUTO)              barrinha: estados A, B, C, D, E
--!  2158     CTRL = 7 (EN + AUTO + REGR)       barrinha ao contrario
--!  3759     CTRL = 0                          pwm_out = 0
--!  Periodo do PWM = 256 us; a animacao avanca 1 estado a cada 256 us.
-------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_led_pwm is
end entity tb_led_pwm;

architecture sim of tb_led_pwm is

    signal clk      : std_logic;
    signal rst      : std_logic;
    signal daddress : unsigned(31 downto 0) := (others => '0');
    signal ddata_w  : std_logic_vector(31 downto 0) := (others => '0');
    signal ddata_r  : std_logic_vector(31 downto 0);
    signal d_we     : std_logic := '0';
    signal d_rd     : std_logic := '0';
    signal dcsel    : std_logic_vector(1 downto 0) := "00";
    signal dmask    : std_logic_vector(3 downto 0) := "1111";
    signal pwm_out  : std_logic_vector(9 downto 0);

begin

    -- clock de 1 MHz, igual ao do core
    clock_driver : process
        constant period : time := 1 us;
    begin
        clk <= '0';
        wait for period / 2;
        clk <= '1';
        wait for period / 2;
    end process clock_driver;

    reset : process
    begin
        rst <= '1';
        wait for 5 us;
        rst <= '0';
        wait;
    end process reset;

    -- ANIM_DIV = 256: um passo da animacao a cada 256 us = 1 periodo do PWM
    -- (na placa sao 0,5 s; aqui e reduzido para a simulacao ficar curta)
    dut : entity work.led_pwm
        generic map (
            MY_WORD_ADDRESS => x"0320",
            N_CHANNELS      => 10,
            PWM_DIV         => 1,
            ANIM_DIV        => 256
        )
        port map (
            clk      => clk,
            rst      => rst,
            daddress => daddress,
            ddata_w  => ddata_w,
            ddata_r  => ddata_r,
            d_we     => d_we,
            d_rd     => d_rd,
            dcsel    => dcsel,
            dmask    => dmask,
            pwm_out  => pwm_out
        );

    -- Estimulos: cada escrita dura 1 ciclo de clock com d_we = 1 e dcsel = "10"
    -- Enderecos: x"0320" + offset (0..9 = DUTY0..9, 10 = CTRL = x"032A")
    stimulus : process
    begin
        wait for 10 us;

        -- Modo manual: o "software" escreve o brilho de 4 LEDs
        dcsel    <= "10";
        d_we     <= '1';
        daddress <= x"00000320";        -- DUTY0 = 26  (10 %)
        ddata_w  <= x"0000001A";
        wait for 1 us;
        daddress <= x"00000321";        -- DUTY1 = 77  (30 %)
        ddata_w  <= x"0000004D";
        wait for 1 us;
        daddress <= x"00000322";        -- DUTY2 = 153 (60 %)
        ddata_w  <= x"00000099";
        wait for 1 us;
        daddress <= x"00000323";        -- DUTY3 = 230 (90 %)
        ddata_w  <= x"000000E6";
        wait for 1 us;
        daddress <= x"0000032A";        -- CTRL = 1: liga o PWM (EN)
        ddata_w  <= x"00000001";
        wait for 1 us;
        d_we     <= '0';
        dcsel    <= "00";

        wait for 520 us;                -- 2 periodos do PWM no modo manual

        -- Leitura de DUTY2: ddata_r deve mostrar x99 (153)
        dcsel    <= "10";
        d_rd     <= '1';
        daddress <= x"00000322";
        wait for 2 us;
        d_rd     <= '0';
        dcsel    <= "00";

        wait for 20 us;

        -- Modo auto: CTRL = 3 (EN + AUTO), a fsm anima os LEDs 0..3
        dcsel    <= "10";
        d_we     <= '1';
        daddress <= x"0000032A";
        ddata_w  <= x"00000003";
        wait for 1 us;
        d_we     <= '0';
        dcsel    <= "00";

        wait for 1600 us;               -- ~6 passos da animacao

        -- Modo auto ao contrario: CTRL = 7 (EN + AUTO + REGR)
        dcsel    <= "10";
        d_we     <= '1';
        daddress <= x"0000032A";
        ddata_w  <= x"00000007";
        wait for 1 us;
        d_we     <= '0';
        dcsel    <= "00";

        wait for 1600 us;               -- ~6 passos da animacao

        -- Desliga: CTRL = 0, todas as saidas em 0
        dcsel    <= "10";
        d_we     <= '1';
        daddress <= x"0000032A";
        ddata_w  <= x"00000000";
        wait for 1 us;
        d_we     <= '0';
        dcsel    <= "00";

        wait;
    end process stimulus;

end architecture sim;
