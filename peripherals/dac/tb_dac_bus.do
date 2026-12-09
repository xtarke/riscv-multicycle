# Encerra simulações anteriores
quit -sim

# Cria e mapeia a biblioteca de trabalho
vlib work
vmap work work

# Compilação (a ordem importa: dac_bus usa fifo, tick e dac)
vcom -work work fifo.vhd
vcom -work work tick.vhd
vcom -work work dac.vhd
vcom -work work dac_bus.vhd
vcom -work work tb_dac_bus.vhd

# Inicia a simulação
vsim -voptargs="+acc" work.tb_dac_bus

# Configuração e adição das formas de onda (Wave Window)
view wave

add wave -divider {Entradas}
add wave -label CLK      /tb_dac_bus/clk
add wave -label RESET    /tb_dac_bus/rst
add wave -label DCSEL    /tb_dac_bus/dcsel
add wave -label D_WE     /tb_dac_bus/d_we
add wave -label D_RD     /tb_dac_bus/d_rd
add wave -radix hexadecimal -label DADDRESS /tb_dac_bus/daddress
add wave -radix hexadecimal -label DDATA_W  /tb_dac_bus/ddata_w

add wave -divider {Saída}
add wave -radix hexadecimal -label DDATA_R  /tb_dac_bus/ddata_r
add wave -label IRQ      /tb_dac_bus/dac_interrupt
add wave -label DAC_OUT  /tb_dac_bus/dac_out

add wave -divider {Internos}
add wave -label LEVEL    /tb_dac_bus/dac_bus_inst/fifo_level
add wave -label TICK     /tb_dac_bus/dac_bus_inst/tick_s
add wave -label UNDERRUN /tb_dac_bus/dac_bus_inst/underrun

# Executa a simulação por 2600 ns
run 2600 ns
wave zoomfull
