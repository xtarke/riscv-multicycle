# Encerra simulações anteriores
quit -sim

# Cria e mapeia a biblioteca de trabalho
vlib work
vmap work work

# Compilação do Top-Level e Testbench
vcom -work work dac.vhd
vcom -work work tb_dac.vhd

# Inicia a simulação
vsim -voptargs="+acc" work.tb_dac

# Configuração e adição das formas de onda (Wave Window)
view wave

add wave -divider {Entradas}
add wave -label CLK      /tb_dac/clk
add wave -label TICK     /tb_dac/tick_fs
add wave -label SAMPLE   /tb_dac/sample
add wave -label RESET    /tb_dac/rst

add wave -divider {Saída}
add wave -label Output   /tb_dac/bit_out

# Executa a simulação por 300 ns
run 6000 ns
wave zoomfull