#******************************************************************************
# Script de simulacao completa: Receptor RF MX-RM-5V + Softcore RISC-V
# Executar de dentro da pasta peripherals/receptor_mx-rm-5v:
#     do core_testbench.do
#******************************************************************************

vlib work
vcom ../../memory/iram_quartus.vhd
vcom ../../memory/dmemory.vhd
vcom ../../memory/instructionbusmux.vhd
vcom ../../memory/databusmux.vhd
vcom ../../memory/iodatabusmux.vhd
vcom ../../alu/alu_types.vhd
vcom ../../alu/alu.vhd
vcom ../../alu/m/division_functions.vhd
vcom ../../alu/m/quick_naive.vhd
vcom ../../alu/m/M_types.vhd
vcom ../../alu/m/M.vhd
vcom ../../decoder/decoder_types.vhd
vcom ../../decoder/iregister.vhd
vcom ../../decoder/decoder.vhd
vcom ../../registers/register_file.vhd
vcom ../gpio/gpio.vhd
vcom ../gpio/led_displays.vhd
vcom ./mx-rm-5v.vhd
vcom ../timer/Timer.vhd
vcom ../../core/csr.vhd
vcom ../../core/core.vhd
vcom ../../core/txt_util.vhdl
vcom ../../core/trace_debug.vhd
vcom ./core_testbench.vhd

vsim -voptargs="+acc" -t ns -L altera_mf work.core_main_testbench

view wave
add wave -radix binary  /clk
add wave -radix binary  /rst

add wave -height 15 -divider "Instruction Memory"
add wave -label iAddr -radix hex /address
add wave -label iWord -radix hex /idata
add wave -label decoded -radix ASCII /debugString

add wave -height 15 -divider "Receptor RF MX-RM-5V"
add wave -label "RF_in (ARDUINO_IO(0))" -radix binary /ARDUINO_IO(0)
add wave -label "FSM state"                           /mx_rm_5v_inst/state
add wave -label "cnt_high"              -radix unsigned /mx_rm_5v_inst/cnt_high
add wave -label "bit_cnt"               -radix unsigned /mx_rm_5v_inst/bit_cnt
add wave -label "rx_byte"               -radix binary /mx_rm_5v_inst/rx_byte
add wave -label "data_out_receptor_RF"  -radix hex    /data_out_receptor_RF
add wave -label "ddata_r_mx_rm_5v"      -radix hex    /ddata_r_mx_rm_5v

add wave -height 15 -divider "Data Bus (RISC-V)"
add wave -label daddress       -radix hex /daddress
add wave -label ddata_r_periph -radix hex /ddata_r_periph
add wave -label ddata_w        -radix hex /ddata_w
add wave -label dcsel          -radix bin /dcsel
add wave -label d_we           -radix bin /d_we
add wave -label d_rd           -radix bin /d_rd

add wave -height 15 -divider "Displays 7 Segmentos (Saida do Softcore)"
add wave -label "valor_escrito (raw_data)" -radix hex /generic_displays/raw_data
add wave -label "HEX1 (7-seg)"             -radix hex /HEX1
add wave -label "HEX0 (7-seg)"             -radix hex /HEX0

run 32 ms
wave zoomfull
