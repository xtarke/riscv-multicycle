# Encerra simulações anteriores
quit -sim

# Cria e mapeia a biblioteca de trabalho
vlib work
vmap work work

# Compilação do Top-Level e Testbench
vcom -work work tick.vhd
vcom -work work tb_tick.vhd

# Inicia a simulação
vsim -voptargs="+acc" work.tb_tick

# Configuração e adição das formas de onda (Wave Window)
view wave

add wave -divider {Entradas}
add wave -label CLK      /tb_tick/clk
add wave -label RESET    /tb_tick/rst
add wave -label ENABLE    /tb_tick/en
add wave -label DIV    /tb_tick/div

add wave -divider {Saída}
add wave -label TICK_FS   /tb_tick/tick_fs

# Executa a simulação por 300 ns
run 6000 ns
wave zoomfull