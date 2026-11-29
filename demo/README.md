# Hardware Demonstration Videos

This directory contains video demonstrations of the Digital Front-End (DFE) hardware pipeline running live on physical FPGA boards and logic analysis environments:

### Included Video Demonstrations:
1. **[quartus.mp4](quartus.mp4)**:
   - Intel Quartus Prime & Signal Tap II Logic Analyzer live in-system hardware acquisition on the Terasic DE10-Standard (Intel Cyclone V SoC 5CSXFC6D6F31C6).
   - Demonstrates trigger configurations, multi-clock domain observability (`clk_5m_probe` and `clk_toggle_probe`), and live signal capture.
2. **[vivado.mp4](vivado.mp4)**:
   - Xilinx Vivado Hardware Manager & Integrated Logic Analyzer (ILA) live debugging on ZedBoard (Zynq-7000).
   - Demonstrates VIO (Virtual Input/Output) interfacing, ILA core capture, and pipeline stimulus verification.
3. **[python_plot.mp4](python_plot.mp4)**:
   - Interactive hardware waveform visualization and real-time FFT spectrum analysis.
   - Shows time-domain response and frequency-domain rejection depth of the IIR notch filter and CIC decimation stages.
