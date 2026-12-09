## Este Makefile fica em software/rf_transmissor/
## SW = pasta software/ (onde ficam _core/ e rf/)
SW = ..

RISCV_TOOLS_PREFIX = ../../compiler/gcc/bin/riscv-none-elf-
## sempre ajeitar o caminho corretamente!!

QUARTUS_DIR=~/Data/Apps/intelFPGA/20.1/quartus/bin/

## Pasta do projeto Quartus do RF (onde ficam de10_lite.vhd e output_files/)
## ajeite para o caminho real do seu projeto!!
FPGA_DIR = ../../peripherals/rf_transmissor/sint/de10_lite

CXX = $(RISCV_TOOLS_PREFIX)g++ -march=rv32im
CC = $(RISCV_TOOLS_PREFIX)gcc -march=rv32im -O1 -fpack-struct -I$(SW)
AS = $(RISCV_TOOLS_PREFIX)gcc -march=rv32im
#CXXFLAGS = -MD -O1 -Wall -std=c++11
#CCFLAGS = -MD -O1 -Wall
#LDFLAGS = -Wl,--gc-sections,--no-relax
LDFLAGS = -Wl
LDLIBS =
MAIN = main_rf

quartus_$(MAIN).hex: $(MAIN)32.hex
	python $(SW)/hex8tointel.py $(MAIN).tmp > quartus_$(MAIN).hex
	rm $(MAIN)32.hex

$(MAIN)32.hex: $(MAIN).elf $(SW)/hex8tohex32.py
	$(RISCV_TOOLS_PREFIX)objcopy -O verilog $(MAIN).elf $(MAIN).tmp
	$(RISCV_TOOLS_PREFIX)objdump -h -S $(MAIN).elf > "$(MAIN).lss"
	python $(SW)/hex8tohex32.py $(MAIN).tmp > $(MAIN)32.hex

start.o: $(SW)/_core/start.S
	$(CC) -c -nostdlib $(SW)/_core/start.S $(LDLIBS)

$(MAIN).elf: $(MAIN).o start.o $(SW)/_core/syscalls.o $(SW)/_core/utils.o rf.o
	$(CC) $(LDFLAGS),-Map=$(MAIN).map -o $@ $^ -T $(SW)/_core/sections.ld $(LDLIBS)
	chmod -x $(MAIN).elf

sint:
	$(QUARTUS_DIR)quartus_sh --flow compile $(FPGA_DIR)/de10_lite.cdf

fpga:
	$(QUARTUS_DIR)quartus_pgm -z -m JTAG -o "p;$(FPGA_DIR)/output_files/de10_lite.sof"

flash: quartus_$(MAIN).hex
	$(QUARTUS_DIR)quartus_stp_tcl -t "flash.tcl"

clean:
	rm -f $(SW)/_core/*.o $(SW)/rf/*.o *.o *.d *.tmp start.elf *.lss *.map
	rm -f $(MAIN).elf $(MAIN).hex $(MAIN)32.hex quartus_$(MAIN).hex

-include *.d
.PHONY: test clean
