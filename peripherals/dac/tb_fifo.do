# Encerra simulações anteriores
quit -sim

# Cria e mapeia a biblioteca de trabalho
vlib work
vmap work work

# Compilação do Top-Level e Testbench
vcom -work work fifo.vhd
vcom -work work tb_fifo.vhd

# Inicia a simulação
vsim -voptargs="+acc" work.tb_fifo

# Configuração e adição das formas de onda (Wave Window)
view wave

add wave -divider {Entradas}
add wave -label CLK      /tb_fifo/clk
add wave -label RESET    /tb_fifo/rst
add wave -label PUSH    /tb_fifo/push
add wave -label POP    /tb_fifo/pop

add wave -divider {Saída}

# Executa a simulação por 300 ns
run 6000 ns
wave zoomfull