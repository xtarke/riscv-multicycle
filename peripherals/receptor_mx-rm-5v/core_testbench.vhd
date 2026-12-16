-------------------------------------------------------
--! @file   core_testbench.vhd
--! @brief  Testbench completo do softcore RISC-V integrado
--!         ao receptor RF MX-RM-5V (executado da pasta do periferico)
-------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.decoder_types.all;

entity core_main_testbench is
	generic(
		--! Num of 32-bits memory words
		IMEMORY_WORDS : integer := 1024;	--!= 4K (1024 * 4) bytes
		DMEMORY_WORDS : integer := 1024  	--!= 2k (512 * 2) bytes
	);

	port(
		----------- SEG7 ------------
		HEX0 : out std_logic_vector(7 downto 0);
		HEX1 : out std_logic_vector(7 downto 0);
		HEX2 : out std_logic_vector(7 downto 0);
		HEX3 : out std_logic_vector(7 downto 0);
		HEX4 : out std_logic_vector(7 downto 0);
		HEX5 : out std_logic_vector(7 downto 0);
		----------- SW ------------
		SW   : in  std_logic_vector(9 downto 0);
		LEDR : out std_logic_vector(9 downto 0);

		---------- ARDUINO IO -----
		ARDUINO_IO : inout std_logic_vector(15 downto 0)
	);
end entity core_main_testbench;

architecture RTL of core_main_testbench is
	-- Clocks and reset
	signal clk     : std_logic;
	signal clk_32x : std_logic;
	signal rst     : std_logic;

	-- Instruction bus and instruction memory
	signal address  : std_logic_vector(9 downto 0);
	signal iaddress : unsigned(15 downto 0);
	signal idata    : std_logic_vector(31 downto 0);

	-- Data bus
	signal daddress    : unsigned(31 downto 0);
	signal ddata_r     : std_logic_vector(31 downto 0);
	signal ddata_w     : std_logic_vector(31 downto 0);
	signal dmask       : std_logic_vector(3 downto 0);
	signal dcsel       : std_logic_vector(1 downto 0);
	signal d_we        : std_logic := '0';
	signal ddata_r_mem : std_logic_vector(31 downto 0);
	signal d_rd        : std_logic;
	signal d_sig       : std_logic;

	-- Modelsim debug signals
	signal cpu_state   : cpu_state_t;
	signal debugString : string(1 to 40) := (others => '0');

	-- I/O signals
	signal interrupts   : std_logic_vector(31 downto 0);
	signal ddata_r_gpio : std_logic_vector(31 downto 0);
	signal gpio_input   : std_logic_vector(31 downto 0);
	signal gpio_output  : std_logic_vector(31 downto 0);

	signal ddata_r_timer   : std_logic_vector(31 downto 0);
	signal timer_interrupt : std_logic_vector(5 downto 0);
	signal ddata_r_periph  : std_logic_vector(31 downto 0);
	signal ddata_r_stepmot : std_logic_vector(31 downto 0);
	signal ddata_r_sdram   : std_logic_vector(31 downto 0);

	signal gpio_interrupts        : std_logic_vector(6 downto 0);
	signal ddata_r_segments       : std_logic_vector(31 downto 0);
	signal ddata_r_uart           : std_logic_vector(31 downto 0);
	signal ddata_r_adc            : std_logic_vector(31 downto 0);
	signal ddata_r_tft            : std_logic_vector(31 downto 0);
	signal ddata_r_i2c            : std_logic_vector(31 downto 0);
	signal ddata_r_dif_fil        : std_logic_vector(31 downto 0);
	signal ddata_r_lcd            : std_logic_vector(31 downto 0);
	signal ddata_r_nn_accelerator : std_logic_vector(31 downto 0);
	signal ddata_r_fir_fil        : std_logic_vector(31 downto 0);
	signal ddata_r_spwm           : std_logic_vector(31 downto 0);
	signal ddata_r_crc            : std_logic_vector(31 downto 0);
	signal ddata_r_key            : std_logic_vector(31 downto 0);
	signal ddata_r_accelerometer  : std_logic_vector(31 downto 0);
	signal ddata_r_cordic         : std_logic_vector(31 downto 0);
	signal ddata_r_RS485          : std_logic_vector(31 downto 0);
	signal ddata_r_rgb            : std_logic_vector(31 downto 0);

	signal ddata_r_can        : std_logic_vector(31 downto 0);
	signal ddata_r_rtc        : std_logic_vector(31 downto 0);
	signal ddata_r_sv_pwm     : std_logic_vector(31 downto 0);
	signal ddata_r_raiz       : std_logic_vector(31 downto 0);
	signal ddata_r_as5600_pwm : std_logic_vector(31 downto 0);
	signal ddata_r_mx_rm_5v   : std_logic_vector(31 downto 0);

	signal data_out_receptor_RF : std_logic_vector(7 downto 0);
	signal rf_data_tb           : std_logic := '0';

	constant byte1_tb : std_logic_vector(7 downto 0) := x"A5"; -- 10100101
	constant byte2_tb : std_logic_vector(7 downto 0) := x"3C"; -- 00111100

	-- Timer
	signal ifcap : std_logic;

begin

	ARDUINO_IO(0) <= rf_data_tb;

	clock_driver : process
		constant period : time := 1000 ns;
	begin
		clk <= '0';
		wait for period / 2;
		clk <= '1';
		wait for period / 2;
	end process clock_driver;

	--! Division unit clock
	clock_driver_32x : process
		constant period : time := 20 ns;
	begin
		clk_32x <= '0';
		wait for period / 2;
		clk_32x <= '1';
		wait for period / 2;
	end process clock_driver_32x;

	reset : process is
	begin
		rst <= '1';
		wait for 150 ns;
		rst <= '0';
		wait;
	end process reset;

	-- Estimulos RF no pino ARDUINO_IO(0) para o softcore ler e exibir nos displays HEX
	rf_stimulus : process
	begin
		rf_data_tb <= '0';
		-- Aguarda inicializacao do softcore RISC-V (_start -> main)
		wait for 3500 us;

		-- 1) Envia byte 0xA5 (10100101, MSB primeiro, T = 350 us)
		for i in 7 downto 0 loop
			if byte1_tb(i) = '1' then
				rf_data_tb <= '1'; wait for 1050 us;
				rf_data_tb <= '0'; wait for 350 us;
			else
				rf_data_tb <= '1'; wait for 350 us;
				rf_data_tb <= '0'; wait for 1050 us;
			end if;
		end loop;

		-- Pausa para o softcore ler 0xA5 e atualizar os displays HEX
		wait for 3000 us;

		-- 2) Envia byte 0x3C (00111100, MSB primeiro, T = 350 us)
		for i in 7 downto 0 loop
			if byte2_tb(i) = '1' then
				rf_data_tb <= '1'; wait for 1050 us;
				rf_data_tb <= '0'; wait for 350 us;
			else
				rf_data_tb <= '1'; wait for 350 us;
				rf_data_tb <= '0'; wait for 1050 us;
			end if;
		end loop;

		wait;
	end process rf_stimulus;

	-- Connect gpio data to output hardware
	LEDR <= gpio_output(9 downto 0);
	gpio_input <= (others => '0');

	instr_mux : entity work.instructionbusmux
		port map(
			d_rd     => d_rd,
			dcsel    => dcsel,
			daddress => daddress,
			iaddress => iaddress,
			address  => address
		);

	-- Memoria de instrucoes carregando o firmware compilado do receptor RF
	iram_quartus_inst : entity work.iram_quartus
		generic map(
			init_file => "../../software/receptor_mx-rm-5v/quartus_main.hex"
		)
		port map(
			address => address(9 downto 0),
			byteena => "1111",
			clock   => clk,
			data    => (others => '0'),
			wren    => '0',
			q       => idata
		);

	-- Data Memory RAM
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
			signal_ext => d_sig,
			csel       => dcsel(0),
			dmask      => dmask,
			q          => ddata_r_mem
		);

	data_bus_mux : entity work.databusmux
		port map(
			dcsel          => dcsel,
			idata          => idata,
			ddata_r_mem    => ddata_r_mem,
			ddata_r_periph => ddata_r_periph,
			ddata_r_sdram  => ddata_r_sdram,
			ddata_r        => ddata_r
		);

	io_data_bus_mux : entity work.iodatabusmux
		port map(
			daddress               => daddress,
			ddata_r_gpio           => ddata_r_gpio,
			ddata_r_segments       => ddata_r_segments,
			ddata_r_uart           => ddata_r_uart,
			ddata_r_adc            => ddata_r_adc,
			ddata_r_i2c            => ddata_r_i2c,
			ddata_r_timer          => ddata_r_timer,
			ddata_r_tft            => ddata_r_tft,
			ddata_r_dif_fil        => ddata_r_dif_fil,
			ddata_r_stepmot        => ddata_r_stepmot,
			ddata_r_lcd            => ddata_r_lcd,
			ddata_r_nn_accelerator => ddata_r_nn_accelerator,
			ddata_r_fir_fil        => ddata_r_fir_fil,
			ddata_r_spwm           => ddata_r_spwm,
			ddata_r_crc            => ddata_r_crc,
			ddata_r_key            => ddata_r_key,
			ddata_r_accelerometer  => ddata_r_accelerometer,
			ddata_r_cordic         => ddata_r_cordic,
			ddata_r_RS485          => ddata_r_RS485,
			ddata_r_rgb            => ddata_r_rgb,
			ddata_r_can            => ddata_r_can,
			ddata_r_rtc            => ddata_r_rtc,
			ddata_r_sv_pwm         => ddata_r_sv_pwm,
			ddata_r_raiz           => ddata_r_raiz,
			ddata_r_as5600_pwm     => ddata_r_as5600_pwm,
			ddata_r_mx_rm_5v       => ddata_r_mx_rm_5v,
			ddata_r_periph         => ddata_r_periph
		);

	-- Softcore instantiation
	myRiscv : entity work.core
		port map(
			clk        => clk,
			rst        => rst,
			clk_32x    => clk_32x,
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
			state      => cpu_state
		);

	-- Group IRQ signals
	irq_signals : process(timer_interrupt, gpio_interrupts)
	begin
		interrupts               <= (others => '0');
		interrupts(24 downto 18) <= gpio_interrupts(6 downto 0);
		interrupts(30 downto 25) <= timer_interrupt;
	end process;

	-- Timer instantiation
	timer : entity work.Timer
		generic map(
			prescaler_size => 16,
			compare_size   => 32
		)
		port map(
			clock           => clk,
			reset           => rst,
			daddress        => daddress,
			ddata_w         => ddata_w,
			ddata_r         => ddata_r_timer,
			d_we            => d_we,
			d_rd            => d_rd,
			dcsel           => dcsel,
			dmask           => dmask,
			timer_interrupt => timer_interrupt,
			ifcap           => ifcap
		);

	-- Receptor RF MX-RM-5V
	mx_rm_5v_inst : entity work.mx_rm_5v
		port map(
			clk      => clk,
			rst      => rst,
			data     => ARDUINO_IO(0),
			data_out => data_out_receptor_RF,
			daddress => daddress,
			ddata_w  => ddata_w,
			ddata_r  => ddata_r_mx_rm_5v,
			d_we     => d_we,
			d_rd     => d_rd,
			dcsel    => dcsel,
			dmask    => dmask
		);

	-- Generic GPIO module instantiation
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

	-- FileOutput DEBUG
	debug : entity work.trace_debug
		generic map(
			MEMORY_WORDS => IMEMORY_WORDS
		)
		port map(
			pc   => iaddress,
			data => idata,
			inst => debugString
		);

end architecture RTL;
