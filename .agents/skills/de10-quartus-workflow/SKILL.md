---
name: de10-quartus-workflow
description: >-
  Comprehensive guide, runbook, and toolset for Intel Cyclone V FPGA development
  (Terasic DE10-Standard, DE10-Lite) using Intel Quartus Prime, Signal Tap II
  Logic Analyzer, In-System Sources and Probes (ISSP), and Linux EDA VM headless
  automation. Use whenever developing, building, constraining, or debugging
  Intel FPGA projects, resolving Signal Tap clock sampling limitations, or
  analyzing exported hardware waveforms with Python/FFT.
---

# Intel Cyclone V & Quartus Prime Workflow Skill

This skill packages proven engineering patterns, scripts, and rules developed for Intel Cyclone V FPGAs (`5CSXFC6D6F31C6` / `5CEBA2F17A7`) on Terasic DE10-Standard / DE10-Lite boards.

---

## 1. Remote EDA Linux VM Execution

When running Quartus builds or simulations on an EDA Linux VM (CentOS / RHEL / Ubuntu) from macOS:

1. **Avoid Heavy GUI Overheads**:
   * Running Quartus or ModelSim/Questa over slow X11 forwarding wastes time and crashes easily.
   * Execute headless batch commands using the SSH wrapper:
     ```bash
     ssh edavm "bash -l -c 'cd /path/to/project && quartus_sh --flow compile <project_name>'"
     ```
2. **Key Quartus CLI Commands**:
   * **Full Compile**: `quartus_sh --flow compile <project>`
   * **Analysis & Synthesis Only**: `quartus_map <project>`
   * **Fitter (Place & Route)**: `quartus_fit <project>`
   * **TimeQuest Timing Analysis**: `quartus_sta <project>`
   * **Assembler (Generate .sof)**: `quartus_asm <project>`
   * **Program FPGA**: `quartus_pgm -m jtag -c 1 -o "p;output_files/<project>.sof"`
   * **ISSP Tcl Automation**: `quartus_stp -t <script>.tcl`

---

## 2. Signal Tap II Logic Analyzer: Golden Rules

### Rule A: Never Sample a Clock on Itself
* In Signal Tap II, every sample is captured on the rising edge of the **Acquisition Clock**.
* Attempting to sample `outclk_0` (or `CLK`) using that same clock results in a **flat line (constant 0 or 1)** due to setup/hold violations ($T_{su} = T_h = 0$).

### Rule B: Dedicated Global Clock Tree (GCLK) Routing Restriction
* Cyclone V dedicated clock inputs (`PIN_AF14`) and PLL outputs are routed on dedicated GCLK spines.
* Dedicated clock nets cannot drive logic fabric ALM D-inputs directly. Quartus Node Finder filters them out by default.

### The Solution: Dual Hardware Probes in RTL
Always include dual probe registers in your top-level module:

```systemverilog
// 1. Oversampling Probe (Recommended):
// Sampled by the 50 MHz board clock. Oversamples a 5 MHz clock by 10x (5 cycles HIGH, 5 LOW),
// rendering a clean digital square wave in Signal Tap.
(* keep = 1, preserve = 1 *) reg clk_5m_probe;
always @(posedge CLK) begin
    clk_5m_probe <= outclk_0;
end

// 2. Activity Toggle Probe:
// Toggles on every edge of the target clock domain (outclk_0).
// When Signal Tap acquisition clock is outclk_0, this probe alternates 0, 1, 0, 1.
(* keep = 1, preserve = 1 *) reg clk_toggle_probe;
always @(posedge outclk_0 or negedge rst_n) begin
    if (!rst_n)
        clk_toggle_probe <= 1'b0;
    else
        clk_toggle_probe <= ~clk_toggle_probe;
end

// Anchor probes to LEDs to prevent synthesis optimization
assign LEDR[6] = clk_5m_probe;
assign LEDR[7] = clk_toggle_probe;
```

---

## 3. Waveform Export & Python FFT Visualization

When Signal Tap captures are exported to `.txt` (Table / List format):

1. **Export Procedure in Signal Tap**:
   * Right-click waveform $\rightarrow$ **Export** $\rightarrow$ Format: **Table / Text File (`.txt`)**.
2. **Plotting with Python**:
   * Run the bundled Python script:
     ```bash
     python3 scripts/plot_interactive_waves.py <exported_file>.txt
     ```
   * Features:
     * Interactive Matplotlib viewer with dynamic pan/zoom.
     * High-contrast digital/analog trace rendering.
     * Built-in **FFT Spectrum Analyzer** button to inspect frequency peaks and harmonic distortion.

---

## 4. In-System Sources and Probes (ISSP) Automation

Instead of physical switches, use Intel ISSP (`altsource_probe`) to drive inputs and read outputs over JTAG with zero BRAM usage:

### RTL Instantiation:
```systemverilog
my_issp issp_inst (
    .probe      (probe_data_from_fpga),  // Read from FPGA into PC
    .source     (source_data_to_fpga),   // Drive from PC into FPGA
    .source_clk (CLK)
);
```

### Headless Tcl Script (`test_issp.tcl`):
```tcl
load_package insystem_source_probe
set hardware_name [lindex [get_hardware_names] 0]
set device_name   [lindex [get_device_names -hardware_name $hardware_name] 0]
start_insystem_source_probe -hardware_name $hardware_name -device_name $device_name

# Read probe value
set val [read_probe -instance_index 0 -value_in_hex]

# Write source value
write_source -instance_index 0 -value "0000000001" -value_in_bin

end_insystem_source_probe
```
Run with: `quartus_stp -t test_issp.tcl`

---

## 5. Standard SDC Constraints Template (DE10-Standard)

Always link an SDC file in `project.qsf`:
`set_global_assignment -name SDC_FILE DE10_Standard.sdc`

```tcl
# 50 MHz Master Oscillator on PIN_AF14
create_clock -name CLK -period 20.000 [get_ports CLK]

# Automatically derive PLL generated clocks (e.g. outclk_0)
derive_pll_clocks

# Clock uncertainty (jitter & margins)
derive_clock_uncertainty

# False paths for asynchronous human I/O
set_false_path -from [get_ports {SW[*]}]
set_false_path -from [get_ports {KEY[*]}]
set_false_path -to [get_ports {LEDR[*]}]
```
