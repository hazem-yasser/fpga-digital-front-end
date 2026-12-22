# Digital front end on FPGA

[![CI](https://github.com/hazem-yasser/fpga-digital-front-end/actions/workflows/ci.yml/badge.svg)](https://github.com/hazem-yasser/fpga-digital-front-end/actions/workflows/ci.yml)

A receiver front end in SystemVerilog. It takes 16-bit samples at 9 MSPS, converts them to 6 MSPS, removes a 2.4 MHz interferer and decimates by up to 16. It runs on two boards, a Terasic DE10-Standard (Intel Cyclone V) and a Digilent ZedBoard (AMD Zynq-7000), and was observed live on both with on-chip logic analyzers.

**ZedBoard, Vivado ILA** ([full recording](media/zedboard_ila.mp4), 1:04)

![Vivado ILA capture of every filter stage on the ZedBoard](media/zedboard_ila.gif)

**DE10-Standard, Quartus Signal Tap** ([full recording](media/de10_signaltap.mp4), 1:38)

![Signal Tap capture of every filter stage on the DE10-Standard](media/de10_signaltap.gif)

## Signal chain

```mermaid
flowchart LR
    DDS["Test tone generator<br/>on chip"] -- "9 MSPS" --> UP["Polyphase filter<br/>×2, 128 taps"]
    UP -- "18 MSPS" --> DOWN["Keep 1 in 3"]
    DOWN -- "6 MSPS" --> NOTCH["IIR notch<br/>2.4 MHz"]
    NOTCH -- "6 MSPS" --> CIC["CIC decimator<br/>5 stages, ÷1 to ÷16"]
    CIC -- "6 MSPS to 375 kSPS" --> OUT["Output"]
```

| Stage | Design | File |
|---|---|---|
| Resampler (×2/3) | Transposed polyphase FIR, 64 taps per phase, coefficients loaded from `.mem` files | [`polyphase_resampler.sv`](rtl/polyphase_resampler.sv), [`polyphase_filter.sv`](rtl/polyphase_filter.sv) |
| Notch | 2nd-order IIR, Direct Form II transposed, Q2.14 coefficients, output saturation. The feedback loop is split over two clocks to meet timing | [`notch_filter.sv`](rtl/notch_filter.sv) |
| Decimator | 5-stage CIC with no multipliers, 36-bit registers, ratio 1, 2, 4, 8 or 16 selectable at run time | [`cic_filter.sv`](rtl/cic_filter.sv) |
| Test signal | 0.2, 1, 2.4 and 4 MHz tones plus noise at exactly 9 MSPS from a 50 MHz clock, controlled by the board switches | [`dfe_stimulus_dds.sv`](rtl/dfe_stimulus_dds.sv) |

![Measured gain of the resampler and notch, and the CIC response for each decimation ratio](docs/images/filter_response.png)

## Results

| Check | Result |
|---|---|
| RTL against a bit-exact Python model | Identical at every stage for 4 input signals × 5 decimation ratios |
| Samples captured on the DE10-Standard | 1,418 of 1,418 identical to the model |
| Samples captured on the ZedBoard | 1,426 of 1,426 identical to the model |
| 2.4 MHz interferer | −62 dB after the notch |
| 4 MHz tone, which would fold to 2 MHz | −57 dB after the resampler, −56 dB measured in the ZedBoard capture |
| Passband up to 2 MHz | Flat within 0.1 dB before decimation |

The capture counts add up the resampler, notch and output stages. Both captures were taken with the CIC in bypass and without the 2.4 MHz tone. The interferer and the decimation ratios on hardware are shown in the recordings.

Samples captured by the ILA on the ZedBoard:

![Input and output of the DFE captured on the ZedBoard, with spectra](docs/images/zedboard_capture.png)

| Build at 50 MHz | DE10-Standard | ZedBoard |
|---|---|---|
| Device | 5CSXFC6D6F31C6 | XC7Z020-CLG484-1 |
| Tool | Quartus Prime Lite 24.1 | Vivado 2018.2 |
| Logic | 1,500 ALMs (4%) | 3,795 LUTs (7%) |
| Registers | 3,356 | 6,457 |
| DSP blocks | 68 (61%) | 71 (32%) |
| Block RAM | 54 M10K | 8.5 tiles |
| Worst setup slack | +10.328 ns | +7.894 ns |
| Worst hold slack | +0.101 ns | +0.051 ns |

These numbers include the logic analyzer and the test signal generator. The DE10 slack is for the 50 MHz clock, worst of all four corners. The reports are in [`boards/de10_standard/reports`](boards/de10_standard/reports) and [`boards/zedboard/reports`](boards/zedboard/reports).

## Run the checks

You need Icarus Verilog, Verilator and Python 3.

```bash
make all       # everything CI runs, except the plots
make test      # RTL against the bit-exact model, then the filter response
make capture   # board captures against the same model
make boards    # both board top levels, all decimation ratios
make plots     # unit testbenches and their plots (needs numpy and matplotlib)
```

The model is in [`sim/dfe_model.py`](sim/dfe_model.py). It is plain integer Python and reproduces the truncation, wrapping and saturation of the RTL.

## Run it on a board

**DE10-Standard:** open [`boards/de10_standard/de10_top.qpf`](boards/de10_standard) in Quartus, compile, program the board, then open `stp3.stp` in Signal Tap.

**ZedBoard:** create a Vivado project for the board and add `rtl/`, `rtl/coeffs/` and [`boards/zedboard/`](boards/zedboard). Generate a Clocking Wizard IP named `clk_wiz_0` with a 100 MHz input, a 50 MHz output, the `locked` port and no reset port. The constraints file already inserts the ILA.

The source files were moved into this layout after the recorded builds. The filter code is the same, but the projects have not been recompiled from the new paths yet.

| Switch | Effect |
|---|---|
| SW0, SW1, SW2, SW3 | Decimate by 2, 4, 8, 16. The highest switch wins, all off bypasses the CIC |
| SW4 | Add the 2.4 MHz interferer |
| SW5 | Replace the mix with a single 1 MHz tone |
| SW6 | Add noise |

### Waveform viewer

[`tools/plot_interactive_waves.py`](tools/plot_interactive_waves.py) opens a Signal Tap text export, with pan, zoom and an FFT ([recording](media/waveform_viewer.mp4)).

![Interactive viewer showing a Signal Tap export](media/waveform_viewer.gif)

```bash
python3 tools/plot_interactive_waves.py boards/de10_standard/capture/signaltap_1MHz_tone.txt
```

## Known limitations

- The resampler output wraps instead of saturating. Its worst-case gain is 2.16, so any input below 46% of full scale is safe, and larger ones can overflow depending on the waveform. The on-chip test signals do not overflow it in any switch setting.
- The CIC droop is not corrected in hardware. At a ratio of 16 a 0.05 MHz tone loses 1.3 dB. The Python golden model includes a compensation filter that has not been written in RTL.
- The resampler computes all taps in parallel, which explains the DSP count. Sharing multipliers across clocks would reduce it.

## Repository

| Folder | Contents |
|---|---|
| [`rtl/`](rtl) | Filter chain, test signal generator, coefficients |
| [`boards/`](boards) | Top level, constraints, reports and captured samples for each board |
| [`sim/`](sim) | Bit-exact model, regression checks, testbenches |
| [`model/`](model) | Filter design and golden model notebooks, fixed-point coefficients |
| [`tools/`](tools) | Waveform viewer and plotting scripts |
| [`docs/`](docs) | [Project report](docs/DFE_project_report.pdf) (112 pages), [Signal Tap guide](docs/Signal_Tap_DFE_DE10_Standard.pdf) |

The filter chain started as a 2025 team project, documented in the report. The report describes the first version, with a 226-tap resampler on a Nexys 4 DDR. The boards, logic analyzer work and bit-exact checks here came later.
