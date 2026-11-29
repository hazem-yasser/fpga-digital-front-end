# FPGA Digital Front-End (DFE) with In-System Hardware Verification

[![RTL Lint & Simulation](https://github.com/hazem-yasser/FPGA-ILA/actions/workflows/ci.yml/badge.svg)](https://github.com/hazem-yasser/FPGA-ILA/actions/workflows/ci.yml)
![Language](https://img.shields.io/badge/Language-SystemVerilog%20%7C%20Python-blue)
![FPGA Targets](https://img.shields.io/badge/FPGA-Intel%20Cyclone%20V%20%7C%20Xilinx%20Zynq--7000-orange)
![Toolchains](https://img.shields.io/badge/EDA-Quartus%20Prime%20%7C%20Vivado-green)
![Debug Cores](https://img.shields.io/badge/On--Chip%20Debug-Signal%20Tap%20II%20%7C%20ILA%20%7C%20VIO-purple)

A high-performance, multi-rate **Digital Front-End (DFE)** signal processing engine designed for software-defined radio and communication receivers. Implemented in **SystemVerilog** and verified on both **Intel Cyclone V SoC** (Terasic DE10-Standard) and **AMD Xilinx Zynq-7000** (ZedBoard), featuring on-chip hardware debugging with **Intel Signal Tap II** and **Xilinx ILA/VIO**, complete with automated CI/CD and interactive FFT waveform analysis.

---

## Architecture Overview

The DFE receiver chain processes high-speed digital signals through four tightly coupled, multi-rate processing stages:

```
                  +-------------------------------------------------------------------------+
                  |                      DFE Core Signal Processing Chain                   |
                  |                                                                         |
+-------------+   |   +---------------------+    +-----------------+    +---------------+   |   +-------------+
| Dual-Tone   |   |   | Polyphase Resampler |    | IIR Notch Filter|    | 4th-Order CIC |   |   | Demod /     |
| DDS Stimulus|==>|==>| Interpolate: L=2    |===>| 2nd-Order IIR   |===>| Decimation    |==>|==>| Downstream  |
| Generator   |   |   | Decimate:    M=3    |    | Notch Rejection |    | Filter R=2..16|   |   | Processing  |
+-------------+   |   +---------------------+    +-----------------+    +---------------+   |   +-------------+
  f1 = 1.0 MHz    |    Sampling Rate Shift:         Jammer Cutoff:         Channel Decim:   |
  f2 = 2.5 MHz    |    fs -> (2/3) * fs            -40 dB Attenuation      Bandwidth Select |
 (Jammer/Signal)  +-------------------------------------------------------------------------+
                                         │                    │                 │
                                         ▼                    ▼                 ▼
                          ===================================================================
                                  On-Chip Logic Analyzer (Signal Tap II / Vivado ILA)
                          ===================================================================
                                         │
                                         ▼ (JTAG Table Export / .txt)
                          +--------------------------------------------------+
                          | Python Interactive Waveform Viewer & FFT Spectrum |
                          +--------------------------------------------------+
```

### 1. Dual-Tone DDS Stimulus Engine (`dfe_stimulus_dds.sv`)
- Generates a composite hardware test signal consisting of a **Signal of Interest** ($f_1 = 1.0\text{ MHz}$) combined with a high-amplitude **Out-of-Band Jammer Tone** ($f_2 = 2.5\text{ MHz}$).
- 32-bit phase accumulator with quarter-wave sinusoidal look-up table (LUT) and 16-bit fixed-point precision (Q1.15).

### 2. Polyphase Rational Resampler (`polyphase_resampler.sv`)
- Implements arbitrary rate conversion by a factor of $\frac{L}{M} = \frac{2}{3}$.
- Interpolates by $L=2$ and decimates by $M=3$ through a 24-tap polyphase anti-aliasing filter bank.
- Employs coefficient memory sharing and symmetric folding to minimize DSP multiplier utilization.

### 3. 2nd-Order IIR Notch Filter (`notch_filter.sv`)
- Direct Form II Transposed architecture placing transmission zeros directly onto the unit circle at the interference frequency ($f_2 = 2.5\text{ MHz}$).
- Achieves $>40\text{ dB}$ notch rejection depth with minimal passband phase distortion.

### 4. 4th-Order CIC Decimation Filter (`cic_filter.sv`)
- Multi-rate Cascaded Integrator-Comb decimation filter supporting runtime-selectable decimation factors ($R \in [2, 16]$).
- Implements Hogenauer bit-growth pruning across 4 integrator and 4 differentiator stages without requiring multipliers.

---

## On-Chip In-System Debugging (Signal Tap II & Vivado ILA)

Real-world hardware verification frequently suffers from **clock observability limitations**: an on-chip logic analyzer cannot sample a clock signal using that exact same clock without causing setup/hold violations ($T_{su} = T_h = 0$) or flatlined captures.

This project implements a **Dual-Probe Clock Observability Architecture** in [`de10_top.sv`](Design/rtl/de10_top.sv):

1. **Oversampling Probe (`clk_5m_probe`)**:
   - Monitored clock is sampled using the dedicated 50 MHz board oscillator (`PIN_AF14`).
   - Yields a $10\times$ oversampled digital square wave (5 samples HIGH, 5 samples LOW) in the Signal Tap window.
2. **Activity Toggle Probe (`clk_toggle_probe`)**:
   - Alternates logic state (`0, 1, 0, 1`) on every active edge of the target clock domain to prove clock vitality without requiring faster sampling.
3. **Synthesis Preservation Attributes**:
   - Marked with `(* keep = 1, preserve = 1 *)` and anchored to physical board LEDs (`LEDR[7:6]`) to prevent Quartus/Vivado synthesis pruning.

---

## Interactive Python Waveform & FFT Viewer

A custom interactive analysis tool is included in [`Design/python_scripts/plot_interactive_waves.py`](Design/python_scripts/plot_interactive_waves.py):

* **Direct Signal Tap `.txt` Ingestion**: Parses raw exported tables from Intel Signal Tap II.
* **Interactive Navigation**: Smooth dynamic pan and zoom across millions of hardware samples.
* **Integrated FFT Spectrum Analyzer**: One-click Fast Fourier Transform showing frequency components, harmonic peaks, and notch filter rejection depth in dB.

```bash
# Run waveform viewer on Signal Tap hardware capture:
python3 Design/python_scripts/plot_interactive_waves.py FPGA_ILA/stp3_auto_signaltap_0.txt
```

---

## Repository Structure

```text
.
├── .github/
│   └── workflows/
│       └── ci.yml               # Automated RTL linting & simulation CI pipeline
├── .agents/
│   └── skills/
│       └── de10-quartus-workflow/ # Antigravity skill for headless EDA & Signal Tap
├── demo/                        # Hardware demo video recordings and board photos
│   └── README.md
├── Design/
│   ├── Makefile                 # Unified build & simulation automation
│   ├── rtl/                     # Synthesizable SystemVerilog RTL modules
│   │   ├── cic_filter.sv        # 4th-order CIC decimation filter
│   │   ├── de10_top.sv          # DE10-Standard FPGA top wrapper with Signal Tap probes
│   │   ├── de10_top2.sv         # Dual-tone top-level integration wrapper
│   │   ├── dfe_stimulus_dds.sv  # Dual-tone DDS signal generator
│   │   ├── dfe_top.sv           # DFE multi-rate core pipeline
│   │   ├── notch_filter.sv      # 2nd-order IIR notch filter
│   │   ├── polyphase_filter.sv  # Polyphase sub-filter implementation
│   │   ├── polyphase_resampler.sv # L=2, M=3 rational resampler
│   │   └── coeffs/              # Polyphase filter coefficient memory files (.mem)
│   ├── sim/                     # Cycle-accurate SystemVerilog testbenches
│   │   ├── tb_de10_top.sv       # Top-level hardware emulation testbench
│   │   └── tb_dfe_top.sv        # DFE core validation testbench
│   ├── python_scripts/          # Analysis and visualization scripts
│   │   ├── plot_dfe.py          # Stage-by-stage DFE filter verification plot
│   │   ├── plot_de10_top.py     # Top-level stimulus & output plotting
│   │   └── plot_interactive_waves.py # Interactive Signal Tap waveform & FFT tool
│   └── results/                 # Waveform plots and frequency response figures
│       ├── dfe_analysis.png     # Full DFE pipeline time/freq domain analysis
│       ├── notch_freq_domain.png # IIR notch filter magnitude response
│       └── notch_time_domain.png # Transient interference suppression
└── User Manuals/                # Target FPGA hardware user manuals
```

---

## Verification & Simulation Quickstart

### Prerequisites
- **Icarus Verilog** (`iverilog` $\ge 11.0$)
- **Python 3** with `numpy`, `matplotlib`, `scipy`

### Running Simulation via Makefile:
```bash
cd Design

# 1. Compile and simulate full DFE core
make compile
make dfe

# 2. Compile and simulate DE10-Standard top-level with DDS stimulus
make compile_de10
make de10

# 3. Clean up simulation artifacts
make clean
```

---

## Hardware Target Platforms

| Specification | Terasic DE10-Standard | Digilent ZedBoard |
|---|---|---|
| **FPGA Device** | Intel Cyclone V SoC (`5CSXFC6D6F31C6`) | AMD Xilinx Zynq-7000 (`XC7Z020-CLG484-1`) |
| **Logic Elements / Cells** | 110,000 LEs (41,500 ALMs) | 85,000 Logic Cells (53,200 LUTs) |
| **Block RAM** | 5,570 Kbits (M10K blocks) | 4.9 Mbits (RAMB36 / RAMB18) |
| **DSP Blocks** | 112 Multipliers (18x19) | 220 DSP48E1 slices |
| **EDA Toolchain** | Intel Quartus Prime (Lite / Standard 22.1) | AMD Xilinx Vivado (2020.x - 2024.x) |
| **Debug Technology** | Signal Tap II Logic Analyzer & ISSP | Vivado ILA & VIO Cores |

---

## Demonstration Videos

Hardware demonstration videos showing the DFE filter operating in real-time on the physical FPGA board are cataloged in the **[`demo/`](demo/)** directory.

---

## Author & Acknowledgements

* **Hazem Yasser** — *Digital IC Design & FPGA Engineer* — [GitHub Profile](https://github.com/hazem-yasser)
* Developed as part of the **ITI Intake 47 FPGA & Embedded Systems Program**.
