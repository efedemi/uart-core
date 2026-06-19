# UART Core — simulation shortcuts
SRC := rtl/uart.sv tb/uart_tb.sv

sim:          ## Compile + run the self-checking loopback testbench
	iverilog -g2012 -o sim.out $(SRC)
	vvp sim.out

wave: sim     ## Run, then open waveforms in GTKWave
	gtkwave uart.vcd

clean:
	rm -f sim.out *.vcd *.log

.PHONY: sim wave clean
