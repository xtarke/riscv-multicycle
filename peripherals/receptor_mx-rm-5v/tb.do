vlib work

vcom -93 mx-rm-5v.vhd
vcom -93 testbench.vhd

vsim -t ns -voptargs="+acc" work.testbench

view wave

add wave -label clk_tb /clk_tb
add wave -label rst_tb         /rst_tb
add wave -label data_tb   /data_tb
add wave -label sample_tick /dut/sample_tick
add wave -label cnt_high -radix unsigned /dut/cnt_high
add wave -label cnt_low  -radix unsigned /dut/cnt_low
add wave -label state        /dut/state
add wave -label bit_cnt  -radix unsigned /dut/bit_cnt
add wave -label rx_byte  -radix binary   /dut/rx_byte
add wave -label data_out_reg -radix hex  /dut/data_out_reg

run 34 ms
wave zoomfull
