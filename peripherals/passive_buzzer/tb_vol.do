# Cria biblioteca
if {[file exists work] == 0} { vlib work }


vcom buzzer1.vhd buzzer_vol.vhd testbench_vol.vhd

# Carrega a simulacao
vsim -voptargs="+acc" -t ns work.tb_buzzer_vol

# Configura ondas
view wave
delete wave *

add wave -noupdate -divider "Controles"
add wave /tb_buzzer_vol/clk_tb
add wave /tb_buzzer_vol/rst_tb
add wave -color "blue" /tb_buzzer_vol/sw_imperial_tb
add wave -radix unsigned /tb_buzzer_vol/volume_tb

add wave -noupdate -divider "Sinais"
add wave -color "orange" /tb_buzzer_vol/nota_tb
add wave -radix unsigned /tb_buzzer_vol/buzzer_volume/pwm_cont
add wave -color "yellow" /tb_buzzer_vol/wave_out_tb

# Roda 21 ms
run 21 ms

wave zoomfull