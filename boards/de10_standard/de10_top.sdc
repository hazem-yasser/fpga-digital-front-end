# ==============================================================================
# SDC Timing Constraints for Terasic DE10-Standard (Cyclone V 5CSXFC6D6F31C6N)
# ==============================================================================

# Master Clock: 50 MHz (20.000 ns period)
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]

# Automatically derive PLL clocks and clock uncertainty
derive_pll_clocks
derive_clock_uncertainty

# Asynchronous / User I/O False Paths (Eliminates TimeQuest unconstrained I/O warnings)
set_false_path -from [get_ports {KEY[*]}]
set_false_path -from [get_ports {SW[*]}]
set_false_path -to   [get_ports {LEDR[*]}]
