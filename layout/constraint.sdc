create_clock -name clk -period 20.0 [get_ports clk]
set clk_indx [lsearch [all_inputs] [get_ports clk]]
set all_inputs_wo_clk [lreplace [all_inputs] $clk_indx $clk_indx]
set_input_delay 4.0 -clock clk $all_inputs_wo_clk
set_output_delay 4.0 -clock clk [all_outputs]
