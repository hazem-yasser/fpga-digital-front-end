## This file is a specific .xdc for the DFE Top Level on Nexys4 DDR
## ----------------------------------------------------------------------------------

## Clock signal
set_property -dict { PACKAGE_PIN E3    IOSTANDARD LVCMOS33 } [get_ports { clk }]; #IO_L12P_T1_MRCC_35 Sch=clk100mhz
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports {clk}];

## Reset (Active Low - CPU_RESETN)
set_property -dict { PACKAGE_PIN C12   IOSTANDARD LVCMOS33 } [get_ports { rst_n }]; #IO_L3P_T0_DQS_AD1P_15 Sch=cpu_resetn

## ----------------------------------------------------------------------------------
## Configuration & Controls (Switches)
## ----------------------------------------------------------------------------------

## CIC Decimation Rate (5 bits) -> Switches [4:0]
set_property -dict { PACKAGE_PIN J15   IOSTANDARD LVCMOS33 } [get_ports { cic_rate_i[0] }]; #IO_L24N_T3_RS0_15 Sch=sw[0]
set_property -dict { PACKAGE_PIN L16   IOSTANDARD LVCMOS33 } [get_ports { cic_rate_i[1] }]; #IO_L3N_T0_DQS_EMCCLK_14 Sch=sw[1]
set_property -dict { PACKAGE_PIN M13   IOSTANDARD LVCMOS33 } [get_ports { cic_rate_i[2] }]; #IO_L6N_T0_D08_VREF_14 Sch=sw[2]
set_property -dict { PACKAGE_PIN R15   IOSTANDARD LVCMOS33 } [get_ports { cic_rate_i[3] }]; #IO_L13N_T2_MRCC_14 Sch=sw[3]
set_property -dict { PACKAGE_PIN R17   IOSTANDARD LVCMOS33 } [get_ports { cic_rate_i[4] }]; #IO_L12N_T1_MRCC_14 Sch=sw[4]

## Input Valid Signal -> Switch [15]
## Toggle this high to enable data processing
set_property -dict { PACKAGE_PIN V10   IOSTANDARD LVCMOS33 } [get_ports { valid_i }]; #IO_L21P_T3_DQS_14 Sch=sw[15]

## ----------------------------------------------------------------------------------
## Input Data Mapping (PMOD Headers JA & JB)
## ----------------------------------------------------------------------------------
## PMOD JA -> data_i[7:0] (Low Byte)
set_property -dict { PACKAGE_PIN C17   IOSTANDARD LVCMOS33 } [get_ports { data_i[0] }]; #IO_L20N_T3_A19_15 Sch=ja[1]
set_property -dict { PACKAGE_PIN D18   IOSTANDARD LVCMOS33 } [get_ports { data_i[1] }]; #IO_L21N_T3_DQS_A18_15 Sch=ja[2]
set_property -dict { PACKAGE_PIN E18   IOSTANDARD LVCMOS33 } [get_ports { data_i[2] }]; #IO_L21P_T3_DQS_15 Sch=ja[3]
set_property -dict { PACKAGE_PIN G17   IOSTANDARD LVCMOS33 } [get_ports { data_i[3] }]; #IO_L18N_T2_A23_15 Sch=ja[4]
set_property -dict { PACKAGE_PIN D17   IOSTANDARD LVCMOS33 } [get_ports { data_i[4] }]; #IO_L16N_T2_A27_15 Sch=ja[7]
set_property -dict { PACKAGE_PIN E17   IOSTANDARD LVCMOS33 } [get_ports { data_i[5] }]; #IO_L16P_T2_A28_15 Sch=ja[8]
set_property -dict { PACKAGE_PIN F18   IOSTANDARD LVCMOS33 } [get_ports { data_i[6] }]; #IO_L22N_T3_A16_15 Sch=ja[9]
set_property -dict { PACKAGE_PIN G18   IOSTANDARD LVCMOS33 } [get_ports { data_i[7] }]; #IO_L22P_T3_A17_15 Sch=ja[10]

## PMOD JB -> data_i[15:8] (High Byte)
set_property -dict { PACKAGE_PIN D14   IOSTANDARD LVCMOS33 } [get_ports { data_i[8] }];  #IO_L1P_T0_AD0P_15 Sch=jb[1]
set_property -dict { PACKAGE_PIN F16   IOSTANDARD LVCMOS33 } [get_ports { data_i[9] }];  #IO_L14N_T2_SRCC_15 Sch=jb[2]
set_property -dict { PACKAGE_PIN G16   IOSTANDARD LVCMOS33 } [get_ports { data_i[10] }]; #IO_L13N_T2_MRCC_15 Sch=jb[3]
set_property -dict { PACKAGE_PIN H14   IOSTANDARD LVCMOS33 } [get_ports { data_i[11] }]; #IO_L15P_T2_DQS_15 Sch=jb[4]
set_property -dict { PACKAGE_PIN E16   IOSTANDARD LVCMOS33 } [get_ports { data_i[12] }]; #IO_L11N_T1_SRCC_15 Sch=jb[7]
set_property -dict { PACKAGE_PIN F13   IOSTANDARD LVCMOS33 } [get_ports { data_i[13] }]; #IO_L5P_T0_AD9P_15 Sch=jb[8]
set_property -dict { PACKAGE_PIN G13   IOSTANDARD LVCMOS33 } [get_ports { data_i[14] }]; #IO_0_15 Sch=jb[9]
set_property -dict { PACKAGE_PIN H16   IOSTANDARD LVCMOS33 } [get_ports { data_i[15] }]; #IO_L13P_T2_MRCC_15 Sch=jb[10]

## ----------------------------------------------------------------------------------
## Output Data Mapping (PMOD Headers JC & JD)
## ----------------------------------------------------------------------------------
## NOTE: Output moved from LEDs to PMODs for Logic Analyzer connection.

## PMOD JC -> data_o[7:0] (Low Byte)
set_property -dict { PACKAGE_PIN K1    IOSTANDARD LVCMOS33 } [get_ports { data_o[0] }]; #IO_L23N_T3_35 Sch=jc[1]
set_property -dict { PACKAGE_PIN F6    IOSTANDARD LVCMOS33 } [get_ports { data_o[1] }]; #IO_L19N_T3_VREF_35 Sch=jc[2]
set_property -dict { PACKAGE_PIN J2    IOSTANDARD LVCMOS33 } [get_ports { data_o[2] }]; #IO_L22N_T3_35 Sch=jc[3]
set_property -dict { PACKAGE_PIN G6    IOSTANDARD LVCMOS33 } [get_ports { data_o[3] }]; #IO_L19P_T3_35 Sch=jc[4]
set_property -dict { PACKAGE_PIN E7    IOSTANDARD LVCMOS33 } [get_ports { data_o[4] }]; #IO_L6P_T0_35 Sch=jc[7]
set_property -dict { PACKAGE_PIN J3    IOSTANDARD LVCMOS33 } [get_ports { data_o[5] }]; #IO_L22P_T3_35 Sch=jc[8]
set_property -dict { PACKAGE_PIN J4    IOSTANDARD LVCMOS33 } [get_ports { data_o[6] }]; #IO_L21P_T3_DQS_35 Sch=jc[9]
set_property -dict { PACKAGE_PIN E6    IOSTANDARD LVCMOS33 } [get_ports { data_o[7] }]; #IO_L5P_T0_AD13P_35 Sch=jc[10]

## PMOD JD -> data_o[15:8] (High Byte)
set_property -dict { PACKAGE_PIN H4    IOSTANDARD LVCMOS33 } [get_ports { data_o[8] }];  #IO_L21N_T3_DQS_35 Sch=jd[1]
set_property -dict { PACKAGE_PIN H1    IOSTANDARD LVCMOS33 } [get_ports { data_o[9] }];  #IO_L17P_T2_35 Sch=jd[2]
set_property -dict { PACKAGE_PIN G1    IOSTANDARD LVCMOS33 } [get_ports { data_o[10] }]; #IO_L17N_T2_35 Sch=jd[3]
set_property -dict { PACKAGE_PIN G3    IOSTANDARD LVCMOS33 } [get_ports { data_o[11] }]; #IO_L20N_T3_35 Sch=jd[4]
set_property -dict { PACKAGE_PIN H2    IOSTANDARD LVCMOS33 } [get_ports { data_o[12] }]; #IO_L15P_T2_DQS_35 Sch=jd[7]
set_property -dict { PACKAGE_PIN G4    IOSTANDARD LVCMOS33 } [get_ports { data_o[13] }]; #IO_L20P_T3_35 Sch=jd[8]
set_property -dict { PACKAGE_PIN G2    IOSTANDARD LVCMOS33 } [get_ports { data_o[14] }]; #IO_L15N_T2_DQS_35 Sch=jd[9]
set_property -dict { PACKAGE_PIN F3    IOSTANDARD LVCMOS33 } [get_ports { data_o[15] }]; #IO_L13N_T2_MRCC_35 Sch=jd[10]

## ----------------------------------------------------------------------------------
## Output Valid Indicator
## ----------------------------------------------------------------------------------
## Output Valid -> RGB LED 16 (Green Channel)
set_property -dict { PACKAGE_PIN M16   IOSTANDARD LVCMOS33 } [get_ports { valid_o }]; #IO_L10P_T1_D14_14 Sch=led16_g

## ----------------------------------------------------------------------------------
## Configuration Properties
## ----------------------------------------------------------------------------------
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]


















### ----------------------------------------------------------------------------------
### Timing Constraints for IOs
### ----------------------------------------------------------------------------------
### These eliminate "no_input/output_delay" DRC warnings.
### We assume a 0ns delay window relative to the clock for simplicity in this lab setup.

## Input Delay for Data, Valid, and Rate switches
#set_input_delay -clock [get_clocks sys_clk_pin] -min 0.000 [get_ports {data_i[*] valid_i cic_rate_i[*] rst_n}]
#set_input_delay -clock [get_clocks sys_clk_pin] -max 2.000 [get_ports {data_i[*] valid_i cic_rate_i[*] rst_n}]

## Output Delay for Data and Valid
#set_output_delay -clock [get_clocks sys_clk_pin] -min 0.000 [get_ports {data_o[*] valid_o}]
#set_output_delay -clock [get_clocks sys_clk_pin] -max 2.000 [get_ports {data_o[*] valid_o}]

#### Summary of Fixes
#1.  **High Fanout:** Adding `r_data_i` registers in `dfe_top.sv` creates a buffer. The input pin now drives just 1 register (fast), and that register drives the 1800 internal loads (fast, because it's inside the chip).
#2.  **Constraint Warnings:** The `set_input/output_delay` lines tell Vivado how to time the IO pads, clearing the "Timing constraints are not met" message for IOs.

#Re-run Implementation with these two changes. Your WNS should become positive (or very close to it), and the design will be robust.






