## ============================================================
## zedboard.xdc  -  zed_top (ZedBoard, XC7Z020-CLG484-1)
## ============================================================

## 100 MHz clock (bank 13, 3.3 V)
set_property PACKAGE_PIN Y9 [get_ports CLOCK_100]
create_clock -period 10.000 -name sys_clk [get_ports CLOCK_100]

## Reset button BTNC (active HIGH, bank 34, VADJ = 1.8 V)
set_property PACKAGE_PIN P16 [get_ports BTNC]

## Slide switches SW0..SW6 (bank 35, VADJ = 1.8 V)
set_property PACKAGE_PIN F22 [get_ports {SW[0]}]
set_property PACKAGE_PIN G22 [get_ports {SW[1]}]
set_property PACKAGE_PIN H22 [get_ports {SW[2]}]
set_property PACKAGE_PIN F21 [get_ports {SW[3]}]
set_property PACKAGE_PIN H19 [get_ports {SW[4]}]
set_property PACKAGE_PIN H18 [get_ports {SW[5]}]
set_property PACKAGE_PIN H17 [get_ports {SW[6]}]
set_property IOSTANDARD LVCMOS18 [get_ports {SW[*]}]

## LEDs LD0..LD7 (bank 33, 3.3 V)
set_property PACKAGE_PIN T22 [get_ports {LEDR[0]}]
set_property PACKAGE_PIN T21 [get_ports {LEDR[1]}]
set_property PACKAGE_PIN U22 [get_ports {LEDR[2]}]
set_property PACKAGE_PIN U21 [get_ports {LEDR[3]}]
set_property PACKAGE_PIN V22 [get_ports {LEDR[4]}]
set_property PACKAGE_PIN W22 [get_ports {LEDR[5]}]
set_property PACKAGE_PIN U19 [get_ports {LEDR[6]}]
set_property PACKAGE_PIN U14 [get_ports {LEDR[7]}]
set_property IOSTANDARD LVCMOS33 [get_ports {LEDR[*]}]

## Human I/O is asynchronous, so no timing paths are needed
set_false_path -from [get_ports {BTNC {SW[*]}}]
set_false_path -to [get_ports {LEDR[*]}]
# ----------------------------------------------------------------------------
# IOSTANDARD Constraints
#
# Note that these IOSTANDARD constraints are applied to all IOs currently
# assigned within an I/O bank.  If these IOSTANDARD constraints are
# evaluated prior to other PACKAGE_PIN constraints being applied, then
# the IOSTANDARD specified will likely not be applied properly to those
# pins.  Therefore, bank wide IOSTANDARD constraints should be placed
# within the XDC file in a location that is evaluated AFTER all
# PACKAGE_PIN constraints within the target bank have been evaluated.
#
# Un-comment one or more of the following IOSTANDARD constraints according to
# the bank pin assignments that are required within a design.
# ----------------------------------------------------------------------------

# Note that the bank voltage for IO Bank 33 is fixed to 3.3V on ZedBoard.
set_property IOSTANDARD LVCMOS33 [get_ports -of_objects [get_iobanks 33]]

# Set the bank voltage for IO Bank 34 to 1.8V by default.
# set_property IOSTANDARD LVCMOS33 [get_ports -of_objects [get_iobanks 34]];
# set_property IOSTANDARD LVCMOS25 [get_ports -of_objects [get_iobanks 34]];
set_property IOSTANDARD LVCMOS18 [get_ports -of_objects [get_iobanks 34]]

# Set the bank voltage for IO Bank 35 to 1.8V by default.
# set_property IOSTANDARD LVCMOS33 [get_ports -of_objects [get_iobanks 35]];
# set_property IOSTANDARD LVCMOS25 [get_ports -of_objects [get_iobanks 35]];
set_property IOSTANDARD LVCMOS18 [get_ports -of_objects [get_iobanks 35]]

# Note that the bank voltage for IO Bank 13 is fixed to 3.3V on ZedBoard.
set_property IOSTANDARD LVCMOS33 [get_ports -of_objects [get_iobanks 13]]

create_debug_core u_ila_0 ila
set_property ALL_PROBE_SAME_MU true [get_debug_cores u_ila_0]
set_property ALL_PROBE_SAME_MU_CNT 2 [get_debug_cores u_ila_0]
set_property C_ADV_TRIGGER false [get_debug_cores u_ila_0]
set_property C_DATA_DEPTH 4096 [get_debug_cores u_ila_0]
set_property C_EN_STRG_QUAL true [get_debug_cores u_ila_0]
set_property C_INPUT_PIPE_STAGES 0 [get_debug_cores u_ila_0]
set_property C_TRIGIN_EN false [get_debug_cores u_ila_0]
set_property C_TRIGOUT_EN false [get_debug_cores u_ila_0]
set_property port_width 1 [get_debug_ports u_ila_0/clk]
connect_debug_port u_ila_0/clk [get_nets [list u_clk/inst/clk_out1]]

# 1. Input Valid (DDS)
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe0]
set_property port_width 1 [get_debug_ports u_ila_0/probe0]
connect_debug_port u_ila_0/probe0 [get_nets [list sample_ce]]

# 2. Input Data (DDS)
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe1]
set_property port_width 16 [get_debug_ports u_ila_0/probe1]
connect_debug_port u_ila_0/probe1 [get_nets [list {stimulus_data[0]} {stimulus_data[1]} {stimulus_data[2]} {stimulus_data[3]} {stimulus_data[4]} {stimulus_data[5]} {stimulus_data[6]} {stimulus_data[7]} {stimulus_data[8]} {stimulus_data[9]} {stimulus_data[10]} {stimulus_data[11]} {stimulus_data[12]} {stimulus_data[13]} {stimulus_data[14]} {stimulus_data[15]}]]

# 3. Upsampler Valid
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe2]
set_property port_width 1 [get_debug_ports u_ila_0/probe2]
connect_debug_port u_ila_0/probe2 [get_nets [list u_dfe/u_stage1_resampler/s1_valid]]

# 4. Upsampler Data
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe3]
set_property port_width 16 [get_debug_ports u_ila_0/probe3]
connect_debug_port u_ila_0/probe3 [get_nets [list {u_dfe/u_stage1_resampler/s1_data[0]} {u_dfe/u_stage1_resampler/s1_data[1]} {u_dfe/u_stage1_resampler/s1_data[2]} {u_dfe/u_stage1_resampler/s1_data[3]} {u_dfe/u_stage1_resampler/s1_data[4]} {u_dfe/u_stage1_resampler/s1_data[5]} {u_dfe/u_stage1_resampler/s1_data[6]} {u_dfe/u_stage1_resampler/s1_data[7]} {u_dfe/u_stage1_resampler/s1_data[8]} {u_dfe/u_stage1_resampler/s1_data[9]} {u_dfe/u_stage1_resampler/s1_data[10]} {u_dfe/u_stage1_resampler/s1_data[11]} {u_dfe/u_stage1_resampler/s1_data[12]} {u_dfe/u_stage1_resampler/s1_data[13]} {u_dfe/u_stage1_resampler/s1_data[14]} {u_dfe/u_stage1_resampler/s1_data[15]}]]

# 5. Downsampler Valid
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe4]
set_property port_width 1 [get_debug_ports u_ila_0/probe4]
connect_debug_port u_ila_0/probe4 [get_nets [list u_dfe/w_resamp_valid]]

# 6. Downsampler Data
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe5]
set_property port_width 16 [get_debug_ports u_ila_0/probe5]
connect_debug_port u_ila_0/probe5 [get_nets [list {u_dfe/w_resamp_data[0]} {u_dfe/w_resamp_data[1]} {u_dfe/w_resamp_data[2]} {u_dfe/w_resamp_data[3]} {u_dfe/w_resamp_data[4]} {u_dfe/w_resamp_data[5]} {u_dfe/w_resamp_data[6]} {u_dfe/w_resamp_data[7]} {u_dfe/w_resamp_data[8]} {u_dfe/w_resamp_data[9]} {u_dfe/w_resamp_data[10]} {u_dfe/w_resamp_data[11]} {u_dfe/w_resamp_data[12]} {u_dfe/w_resamp_data[13]} {u_dfe/w_resamp_data[14]} {u_dfe/w_resamp_data[15]}]]

# 7. Notch Filter Valid
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe6]
set_property port_width 1 [get_debug_ports u_ila_0/probe6]
connect_debug_port u_ila_0/probe6 [get_nets [list u_dfe/w_notch_valid]]

# 8. Notch Filter Data
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe7]
set_property port_width 16 [get_debug_ports u_ila_0/probe7]
connect_debug_port u_ila_0/probe7 [get_nets [list {u_dfe/w_notch_data[0]} {u_dfe/w_notch_data[1]} {u_dfe/w_notch_data[2]} {u_dfe/w_notch_data[3]} {u_dfe/w_notch_data[4]} {u_dfe/w_notch_data[5]} {u_dfe/w_notch_data[6]} {u_dfe/w_notch_data[7]} {u_dfe/w_notch_data[8]} {u_dfe/w_notch_data[9]} {u_dfe/w_notch_data[10]} {u_dfe/w_notch_data[11]} {u_dfe/w_notch_data[12]} {u_dfe/w_notch_data[13]} {u_dfe/w_notch_data[14]} {u_dfe/w_notch_data[15]}]]

# 9. DFE Output Valid
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe8]
set_property port_width 1 [get_debug_ports u_ila_0/probe8]
connect_debug_port u_ila_0/probe8 [get_nets [list dfe_valid_o]]

# 10. DFE Output Data
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe9]
set_property port_width 16 [get_debug_ports u_ila_0/probe9]
connect_debug_port u_ila_0/probe9 [get_nets [list {dfe_data_o[0]} {dfe_data_o[1]} {dfe_data_o[2]} {dfe_data_o[3]} {dfe_data_o[4]} {dfe_data_o[5]} {dfe_data_o[6]} {dfe_data_o[7]} {dfe_data_o[8]} {dfe_data_o[9]} {dfe_data_o[10]} {dfe_data_o[11]} {dfe_data_o[12]} {dfe_data_o[13]} {dfe_data_o[14]} {dfe_data_o[15]}]]

# 11. CIC Decimation Rate
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe10]
set_property port_width 5 [get_debug_ports u_ila_0/probe10]
connect_debug_port u_ila_0/probe10 [get_nets [list {cic_rate[0]} {cic_rate[1]} {cic_rate[2]} {cic_rate[3]} {cic_rate[4]}]]

set_property C_CLK_INPUT_FREQ_HZ 300000000 [get_debug_cores dbg_hub]
set_property C_ENABLE_CLK_DIVIDER false [get_debug_cores dbg_hub]
set_property C_USER_SCAN_CHAIN 1 [get_debug_cores dbg_hub]
connect_debug_port dbg_hub/clk [get_nets CLOCK_50]
