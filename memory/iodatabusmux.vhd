-------------------------------------------------------
--! @file
--! @brief RISCV Simple io data bux mux.
--         Multiplex io data bus accordingly to address space.
--         See hardware.h (software/_core directory)
--         Address space is multiplexed using WORD address.
-------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity iodatabusmux is

        port(
                daddress               : in  unsigned(31 downto 0); --! Connect to RISC-V data bus address

                ddata_r_gpio           : in  std_logic_vector(31 downto 0);
                ddata_r_segments       : in  std_logic_vector(31 downto 0);
                ddata_r_uart           : in  std_logic_vector(31 downto 0);
                ddata_r_adc            : in  std_logic_vector(31 downto 0);
                ddata_r_i2c            : in  std_logic_vector(31 downto 0);
                ddata_r_timer          : in  std_logic_vector(31 downto 0);
                ddata_r_tft            : in  std_logic_vector(31 downto 0);
                ddata_r_dif_fil        : in  std_logic_vector(31 downto 0);
                ddata_r_stepmot        : in  std_logic_vector(31 downto 0);
                ddata_r_lcd            : in  std_logic_vector(31 downto 0);
                ddata_r_nn_accelerator : in  std_logic_vector(31 downto 0);
                ddata_r_fir_fil        : in  std_logic_vector(31 downto 0);
                ddata_r_spwm           : in  std_logic_vector(31 downto 0);
                ddata_r_crc            : in  std_logic_vector(31 downto 0);
                ddata_r_key            : in  std_logic_vector(31 downto 0);
                ddata_r_accelerometer  : in  std_logic_vector(31 downto 0);
                ddata_r_cordic         : in  std_logic_vector(31 downto 0);
                ddata_r_RS485          : in  std_logic_vector(31 downto 0);
                ddata_r_rgb            : in  std_logic_vector(31 downto 0);
                ddata_r_can            : in  std_logic_vector(31 downto 0);
                ddata_r_rtc            : in  std_logic_vector(31 downto 0);
                ddata_r_sv_pwm         : in  std_logic_vector(31 downto 0);
                ddata_r_raiz           : in  std_logic_vector(31 downto 0);
                ddata_r_as5600_pwm     : in  std_logic_vector(31 downto 0);
                ddata_r_led_pwm        : in  std_logic_vector(31 downto 0);
                ddata_r_dac            : in  std_logic_vector(31 downto 0) := (others => '0'); -- default: designs without the DAC need not connect it
                ddata_r_rf_transmissor : in  std_logic_vector(31 downto 0);
                ddata_r_buzzer         : in  std_logic_vector(31 downto 0);
                ddata_r_periph         : out std_logic_vector(31 downto 0); --! Connect to data bus mux
                ddata_r_mx_rm_5v       : in  std_logic_vector(31 downto 0)


        );
end entity iodatabusmux;

architecture RTL of iodatabusmux is

begin
-- Word address, ignoring least significant 4 bytes

with daddress(19 downto 4) select ddata_r_periph <=
        ddata_r_gpio when x"0000",
        ddata_r_segments when x"0001",
        ddata_r_uart when x"0002",
        ddata_r_adc when x"0003",
        ddata_r_i2c when x"0004",
        ddata_r_timer when x"0005",
        ddata_r_tft when x"0007",
        ddata_r_dif_fil when x"0008",
        ddata_r_stepmot when x"0009",
        ddata_r_lcd when x"000A",
        ddata_r_nn_accelerator when x"000B",
        ddata_r_fir_fil when x"000D",
        ddata_r_key when x"000E",
        ddata_r_crc when x"000F",
        ddata_r_spwm when x"0011",
        ddata_r_accelerometer when x"0012",
        ddata_r_cordic when x"0015",

        ddata_r_buzzer when x"0016",

        ddata_r_RS485 when x"0017",

        ddata_r_rgb when x"0020",

        -- 2026.1
        ddata_r_can when x"0025",
        ddata_r_rtc when x"0026",
        ddata_r_sv_pwm when x"0027",
        ddata_r_raiz when x"001C",
        ddata_r_as5600_pwm when x"0029",

        -- 2026.2
        ddata_r_mx_rm_5v when x"0021",
        ddata_r_rf_transmissor when x"01E0",
        ddata_r_dac when x"001F",
        ddata_r_led_pwm when x"0200",

        (others => '0') when others;
end architecture RTL;