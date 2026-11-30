test:
	iverilog -g2005 -I include -o sim tb/tb_regfile.v rtl/regfile.v
	vvp sim
