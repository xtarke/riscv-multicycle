
# ============================================================================
# Name        : tb_RF_tx.do
# Author      : Lucas Martins Wollinger
# Version     : 0.1
# Description : Testbench for a RF transmitter
# ============================================================================

# Cria biblioteca do projeto
vlib work

# Compila os arquivos
vcom rf_tx.vhd RF_tx_tb.vhd

# Simula
vsim -voptargs="+acc" -t ns work.RF_tx_tb

# Mostra forma de onda
view wave

# Adiciona sinais do testbench
add wave -label clk      -radix binary /RF_tx_tb/clk_tb
add wave -label rst_a    -radix binary /RF_tx_tb/rst_a_tb
add wave -label start    -radix binary /RF_tx_tb/start_tb
add wave -label data     -radix hex    /RF_tx_tb/data_tb
add wave -label tx       -radix binary /RF_tx_tb/tx_tb
add wave -label busy     -radix binary /RF_tx_tb/busy_tb

# Adiciona sinais internos do RF_tx
add wave -label state    /RF_tx_tb/rf_tx_inst/state
add wave -label tick     -radix binary /RF_tx_tb/rf_tx_inst/tick
add wave -label nbit     -radix unsigned /RF_tx_tb/rf_tx_inst/nbit
#add wave -label cnt      -radix unsigned /RF_tx_tb/rf_tx_inst/cnt
add wave -label seg_cnt  -radix unsigned /RF_tx_tb/rf_tx_inst/seg_cnt

#add wave -label sh       -radix binary /RF_tx_tb/rf_tx_inst/sh

# Simula 15 ms
run 15 ms

# Ajusta zoom
wave zoomfull

# Salva forma de onda
write wave wave.ps
