-------------------------------------------------------------------
-- Name        : de10_lite.vhd
-- Author      : Mateus Fontana Tatim (PLD 2026.2, 12/2026)
-- Copyright   : Departamento de Eletronica, Florianopolis, IFSC
-- Description : Top DE10-Lite: softcore RISC-V + periferico led_pwm
--               (baseado em peripherals/gpio/sint/de10_lite/de0_lite.vhd)
--
--  LEDR(9..0) <- led_pwm (10 canais PWM controlados pelo software)
--  KEY0       -> gpio_input(4)  (alterna modo auto/manual; botao ativo em 0)
--  KEY1       -> gpio_input(5)
--  SW(3..0)   -> gpio_input(3..0) (SW0 = sentido da animacao no modo auto)
--  SW9        -> reset
--  HEX0       <- modo atual (0 = auto, 1 = manual)
-------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.decoder_types.all;

entity de10_lite_led_pwm is
    generic (
        --! Num of 32-bits memory words
        IMEMORY_WORDS : integer := 1024;  --!= 4K (1024 * 4) bytes
        DMEMORY_WORDS : integer := 1024
    );
    port (
        ---------- CLOCK ----------
        ADC_CLK_10    : in std_logic;
        MAX10_CLK1_50 : in std_logic;
        MAX10_CLK2_50 : in std_logic;

        ----------- SDRAM ------------
        DRAM_ADDR  : out std_logic_vector(12 downto 0);
        DRAM_BA    : out std_logic_vector(1 downto 0);
        DRAM_CAS_N : out std_logic;
        DRAM_CKE   : out std_logic;
        DRAM_CLK   : out std_logic;
        DRAM_CS_N  : out std_logic;
        DRAM_DQ    : inout std_logic_vector(15 downto 0);
        DRAM_LDQM  : out std_logic;
        DRAM_RAS_N : out std_logic;
        DRAM_UDQM  : out std_logic;
        DRAM_WE_N  : out std_logic;

        ----------- SEG7 ------------
        HEX0 : out std_logic_vector(7 downto 0);
        HEX1 : out std_logic_vector(7 downto 0);
        HEX2 : out std_logic_vector(7 downto 0);
        HEX3 : out std_logic_vector(7 downto 0);
        HEX4 : out std_logic_vector(7 downto 0);
        HEX5 : out std_logic_vector(7 downto 0);

        ----------- KEY ------------
        KEY : in std_logic_vector(1 downto 0);

        ----------- LED ------------
        LEDR : out std_logic_vector(9 downto 0);

        ----------- SW ------------
        SW : in std_logic_vector(9 downto 0);

        ----------- VGA ------------
        VGA_B  : out std_logic_vector(3 downto 0);
        VGA_G  : out std_logic_vector(3 downto 0);
        VGA_HS : out std_logic;
        VGA_R  : out std_logic_vector(3 downto 0);
        VGA_VS : out std_logic;

        ----------- Accelerometer ------------
        GSENSOR_CS_N : out std_logic;
        GSENSOR_INT  : in std_logic_vector(2 downto 1);
        GSENSOR_SCLK : out std_logic;
        GSENSOR_SDI  : inout std_logic;
        GSENSOR_SDO  : inout std_logic;

        ----------- Arduino ------------
        ARDUINO_IO      : inout std_logic_vector(15 downto 0);
        ARDUINO_RESET_N : inout std_logic
    );
end entity;

architecture rtl of de10_lite_led_pwm is
    -- Clocks and reset
    signal clk        : std_logic;   -- 1 MHz (core e perifericos)
    signal clk_50MHz  : std_logic;   -- clk_32x do core
    signal rst        : std_logic;
    signal locked_sig : std_logic;

    -- Instruction bus signals
    signal idata    : std_logic_vector(31 downto 0);
    signal iaddress : unsigned(15 downto 0);
    signal address  : std_logic_vector(9 downto 0);

    -- Data bus signals
    signal daddress    : unsigned(31 downto 0);
    signal ddata_r     : std_logic_vector(31 downto 0);
    signal ddata_w     : std_logic_vector(31 downto 0);
    signal ddata_r_mem : std_logic_vector(31 downto 0);
    signal dmask       : std_logic_vector(3 downto 0);
    signal dcsel       : std_logic_vector(1 downto 0);
    signal d_we        : std_logic;
    signal d_rd        : std_logic;
    signal d_sig       : std_logic;

    -- CPU state
    signal state : cpu_state_t;

    -- Peripheral data signals
    signal ddata_r_periph   : std_logic_vector(31 downto 0);
    signal ddata_r_gpio     : std_logic_vector(31 downto 0);
    signal ddata_r_segments : std_logic_vector(31 downto 0);
    signal ddata_r_led_pwm  : std_logic_vector(31 downto 0);
    constant ZERO32 : std_logic_vector(31 downto 0) := (others => '0');

    -- I/O signals
    signal gpio_input  : std_logic_vector(31 downto 0);
    signal gpio_output : std_logic_vector(31 downto 0);

    -- Interrupt signals
    signal interrupts      : std_logic_vector(31 downto 0);
    signal gpio_interrupts : std_logic_vector(6 downto 0);

begin

    -- Reset
    rst <= SW(9);

    -- Clocks: c0 = 1 MHz, c1 = 50 MHz (c2 nao e usado)
    pll_inst : entity work.pll
        port map(
            areset => '0',
            inclk0 => MAX10_CLK1_50,
            c0     => clk,
            c1     => clk_50MHz,
            c2     => open,
            locked => locked_sig
        );

    -- 32-bits x 1024 words quartus RAM (porta B -> In-System Memory Editor)
    iram_quartus_inst : entity work.iram_quartus
        port map(
            address => address,
            byteena => "1111",
            clock   => clk,
            data    => (others => '0'),
            wren    => '0',
            q       => idata
        );

    instr_mux : entity work.instructionbusmux
        port map(
            d_rd     => d_rd,
            dcsel    => dcsel,
            daddress => daddress,
            iaddress => iaddress,
            address  => address
        );

    dmem : entity work.dmemory
        generic map(
            MEMORY_WORDS => DMEMORY_WORDS
        )
        port map(
            rst        => rst,
            clk        => clk,
            data       => ddata_w,
            address    => daddress,
            we         => d_we,
            csel       => dcsel(0),
            dmask      => dmask,
            signal_ext => d_sig,
            q          => ddata_r_mem
        );

    datamux : entity work.databusmux
        port map(
            dcsel          => dcsel,
            idata          => idata,
            ddata_r_mem    => ddata_r_mem,
            ddata_r_periph => ddata_r_periph,
            ddata_r_sdram  => ZERO32,
            ddata_r        => ddata_r
        );

    myRiscv : entity work.core
        port map(
            clk        => clk,
            rst        => rst,
            clk_32x    => clk_50MHz,
            iaddress   => iaddress,
            idata      => idata,
            daddress   => daddress,
            ddata_r    => ddata_r,
            ddata_w    => ddata_w,
            d_we       => d_we,
            d_rd       => d_rd,
            d_sig      => d_sig,
            dcsel      => dcsel,
            dmask      => dmask,
            interrupts => interrupts,
            state      => state
        );

    -- IRQ lines (o programa nao usa interrupcoes)
    interrupts(17 downto 0)  <= (others => '0');
    interrupts(24 downto 18) <= gpio_interrupts;
    interrupts(31 downto 25) <= (others => '0');

    -- Leitura dos perifericos: slot 0x32 (x"0032") = led_pwm
    io_data_bus_mux : entity work.iodatabusmux
        port map(
            daddress               => daddress,
            ddata_r_gpio           => ddata_r_gpio,
            ddata_r_segments       => ddata_r_segments,
            ddata_r_uart           => ZERO32,
            ddata_r_adc            => ZERO32,
            ddata_r_i2c            => ZERO32,
            ddata_r_timer          => ZERO32,
            ddata_r_tft            => ZERO32,
            ddata_r_dif_fil        => ZERO32,
            ddata_r_stepmot        => ZERO32,
            ddata_r_lcd            => ZERO32,
            ddata_r_nn_accelerator => ZERO32,
            ddata_r_fir_fil        => ZERO32,
            ddata_r_spwm           => ZERO32,
            ddata_r_crc            => ZERO32,
            ddata_r_key            => ZERO32,
            ddata_r_accelerometer  => ZERO32,
            ddata_r_cordic         => ZERO32,
            ddata_r_RS485          => ZERO32,
            ddata_r_rgb            => ZERO32,
            ddata_r_can            => ZERO32,
            ddata_r_rtc            => ZERO32,
            ddata_r_sv_pwm         => ZERO32,
            ddata_r_raiz           => ZERO32,
            ddata_r_as5600_pwm     => ZERO32,
            ddata_r_led_pwm        => ddata_r_led_pwm,
            ddata_r_periph         => ddata_r_periph
        );

    -- GPIO: so entradas (os LEDs agora sao do led_pwm)
    generic_gpio : entity work.gpio
        port map(
            clk             => clk,
            rst             => rst,
            daddress        => daddress,
            ddata_w         => ddata_w,
            ddata_r         => ddata_r_gpio,
            d_we            => d_we,
            d_rd            => d_rd,
            dcsel           => dcsel,
            dmask           => dmask,
            input           => gpio_input,
            output          => gpio_output,
            gpio_interrupts => gpio_interrupts
        );

    generic_displays : entity work.led_displays
        port map(
            clk      => clk,
            rst      => rst,
            daddress => daddress,
            ddata_w  => ddata_w,
            ddata_r  => ddata_r_segments,
            d_we     => d_we,
            d_rd     => d_rd,
            dcsel    => dcsel,
            dmask    => dmask,
            hex0     => HEX0,
            hex1     => HEX1,
            hex2     => HEX2,
            hex3     => HEX3,
            hex4     => HEX4,
            hex5     => HEX5,
            hex6     => open,
            hex7     => open
        );

    -- Periferico deste trabalho: 10 LEDs com brilho por PWM
    led_pwm_inst : entity work.led_pwm
        generic map(
            MY_CHIPSELECT   => "10",
            MY_WORD_ADDRESS => x"0320",
            N_CHANNELS      => 10,
            PWM_DIV         => 1,         -- f_pwm = 1 MHz / 256 = 3,9 kHz
            ANIM_DIV        => 500_000    -- modo AUTO: 1 passo a cada 0,5 s
        )
        port map(
            clk      => clk,
            rst      => rst,
            daddress => daddress,
            ddata_w  => ddata_w,
            ddata_r  => ddata_r_led_pwm,
            d_we     => d_we,
            d_rd     => d_rd,
            dcsel    => dcsel,
            dmask    => dmask,
            pwm_out  => LEDR
        );

    -- Entradas da placa -> gpio (botoes sao ativos em 0, por isso o "not")
    gpio_input(3 downto 0)  <= SW(3 downto 0);
    gpio_input(4)           <= not KEY(0);
    gpio_input(5)           <= not KEY(1);
    gpio_input(31 downto 6) <= (others => '0');

end architecture;
