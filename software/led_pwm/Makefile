# Aplicacao de demonstracao do periferico led_pwm
# Uso (MSYS2 / Git Bash / Linux), dentro de software/led_pwm:
#   make            -> gera quartus_main_led_pwm.hex (para o In-System Memory Editor)
#   make sint_hex   -> copia o .hex para o projeto Quartus (programa entra no .sof)
#   make clean

RISCV_TOOLS_PREFIX = ../../compiler/gcc/bin/riscv-none-elf-

CC = $(RISCV_TOOLS_PREFIX)gcc -march=rv32im -O1 -fpack-struct
LDFLAGS = -nostartfiles -Wl,--defsym=_start=_pvstart
LDLIBS =
MAIN = main_led_pwm
PYTHON ?= python

SINT_DIR = ../../peripherals/leds_pwm/sint/de10_lite

quartus_$(MAIN).hex: $(MAIN)32.hex
	$(PYTHON) ../hex8tointel.py $(MAIN).tmp > quartus_$(MAIN).hex
	rm $(MAIN)32.hex

$(MAIN)32.hex: $(MAIN).elf ../hex8tohex32.py
	$(RISCV_TOOLS_PREFIX)objcopy -O verilog $(MAIN).elf $(MAIN).tmp
	$(RISCV_TOOLS_PREFIX)objdump -h -S $(MAIN).elf > "$(MAIN).lss"
	$(PYTHON) ../hex8tohex32.py $(MAIN).tmp > $(MAIN)32.hex

start.o: ../_core/start.S
	$(CC) -c -nostdlib ../_core/start.S $(LDLIBS)

$(MAIN).elf: $(MAIN).o start.o ../_core/utils.o led_pwm.o
	$(CC) $(LDFLAGS),-Map=$(MAIN).map -o $@ $^ -T ../_core/sections.ld $(LDLIBS)
	chmod -x $(MAIN).elf
	$(RISCV_TOOLS_PREFIX)size $(MAIN).elf

# O iram_quartus.vhd procura "./software/quartus_blink.hex" a partir da pasta do
# projeto Quartus. Copiando o nosso .hex para la, o programa ja entra no .sof.
sint_hex: quartus_$(MAIN).hex
	mkdir -p $(SINT_DIR)/software
	cp quartus_$(MAIN).hex $(SINT_DIR)/software/quartus_blink.hex

clean:
	rm -f ../_core/*.o *.o *.d *.tmp *.lss *.map
	rm -f $(MAIN).elf $(MAIN)32.hex quartus_$(MAIN).hex

.PHONY: clean sint_hex
