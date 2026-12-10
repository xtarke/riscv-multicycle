vlib work
vcom divisor_clock.vhd
vcom pwm_channel.vhd
vcom pwm_gen.vhd
vcom fsm.vhd
vcom led_pwm.vhd
vcom testbench.vhd

#simula
vsim -voptargs=+acc tb_led_pwm

#Mostra forma de onda
view wave

#adiciona ondas especificas
# -radix: binary, hex, unsigned
# -label: nome da forma de onda

#Barramento (o testbench faz o papel do core)
add wave -label clk      /tb_led_pwm/clk
add wave -label rst      /tb_led_pwm/rst
add wave -label daddress -radix hex /tb_led_pwm/daddress
add wave -label ddata_w  -radix hex /tb_led_pwm/ddata_w
add wave -label d_we     /tb_led_pwm/d_we
add wave -label d_rd     /tb_led_pwm/d_rd
add wave -label dcsel    /tb_led_pwm/dcsel
add wave -label ddata_r  -radix unsigned /tb_led_pwm/ddata_r

#Registradores do led_pwm
add wave -label duty -radix unsigned /tb_led_pwm/dut/duty_reg
add wave -label en   /tb_led_pwm/dut/en
add wave -label auto /tb_led_pwm/dut/auto
add wave -label regr /tb_led_pwm/dut/regr

#Maquinas de estado
add wave -label estado_animacao /tb_led_pwm/dut/animacao/state
add wave -label counter -radix unsigned /tb_led_pwm/dut/gerador/cont
add wave -label estado_canal0 /tb_led_pwm/dut/gerador/canais(0)/canal/state

#Saidas (LEDs)
add wave -label pwm_out /tb_led_pwm/pwm_out

run 4 ms
wave zoom full
write wave wave.ps
