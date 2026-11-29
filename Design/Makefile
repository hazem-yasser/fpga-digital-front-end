# ==============================================================================
# Makefile for Full DFE Chain Simulation
# Tools: Icarus Verilog (iverilog), VVP, Surfer/GTKWave
# ==============================================================================

# ----------------------------------------------------------------------
# Directories
# ----------------------------------------------------------------------
RTL_DIR    = ./rtl
SIM_DIR    = ./sim
PY_DIR     = ./python_scripts
MEM_DIR    = ./mem_files

# ----------------------------------------------------------------------
# Tools
# ----------------------------------------------------------------------
CC        = iverilog
SIM       = vvp
VIEWER    = surfer
PYTHON    ?= $(shell which /opt/anaconda3/bin/python3 2>/dev/null || which python3)
FLAGS     = -g2012 -Wall

# ----------------------------------------------------------------------
# Files
# ----------------------------------------------------------------------
DUT_DFE   = dfe_top.sv polyphase_resampler.sv polyphase_filter.sv notch_filter.sv cic_filter.sv
TB_DFE    = tb_dfe_top.sv
OUT_DFE   = dfe.vvp
VCD_DFE   = dfe_top.vcd
TXT_DFE   = dfe_io.txt
SCRIPT_DFE = plot_dfe.py

DUT_DE10  = de10_top.sv dfe_stimulus_dds.sv dfe_top.sv polyphase_resampler.sv polyphase_filter.sv notch_filter.sv cic_filter.sv
TB_DE10   = tb_de10_top.sv
OUT_DE10  = de10.vvp
VCD_DE10  = de10_top.vcd
TXT_DE10  = de10_top_io.txt
SCRIPT_DE10 = plot_de10_top.py

.PHONY: all COPY_FILES compile dfe view_dfe plot_dfe compile_de10 de10 view_de10 plot_de10 clean help

# ----------------------------------------------------------------------
# Default Target
# ----------------------------------------------------------------------
all: COPY_FILES compile dfe view_dfe plot_dfe

# ----------------------------------------------------------------------
# Help
# ----------------------------------------------------------------------
help:
	@echo "----------------------------------------------------------------"
	@echo "Available Commands:"
	@echo "  make COPY_FILES -> Restore all source files into root from subfolders"
	@echo "  make compile    -> Compile DFE RTL and testbench"
	@echo "  make dfe        -> Run DFE Simulation"
	@echo "  make view_dfe   -> Open DFE waveform in viewer"
	@echo "  make plot_dfe   -> Run Python analysis on DFE simulation"
	@echo "  make compile_de10 -> Compile DE10-Standard top wrapper & testbench"
	@echo "  make de10       -> Run DE10-Standard hardware emulation simulation"
	@echo "  make view_de10  -> Open DE10 waveform in viewer"
	@echo "  make plot_de10  -> Run Python analysis on DE10-Standard simulation"
	@echo "  make clean      -> Remove simulation build artifacts and root working copies"
	@echo "----------------------------------------------------------------"

# ----------------------------------------------------------------------
# Copy RTL, Testbench, Memory, Python files into working root
# ----------------------------------------------------------------------
COPY_FILES:
	@echo "Copying RTL, Testbench, Memory, and Python files from subfolders..."
	@cp -f $(RTL_DIR)/*.sv ./ 2>/dev/null || true
	@cp -f $(RTL_DIR)/*.sdc ./ 2>/dev/null || true
	@cp -f $(SIM_DIR)/*.sv ./ 2>/dev/null || true
	@cp -f $(MEM_DIR)/*.mem ./ 2>/dev/null || true
	@cp -f $(PY_DIR)/*.py ./ 2>/dev/null || true

# ----------------------------------------------------------------------
# 1. Compile DFE
# ----------------------------------------------------------------------
compile: COPY_FILES
	@echo "--- Compiling DFE Chain ---"
	$(CC) $(FLAGS) -o $(OUT_DFE) $(DUT_DFE) $(TB_DFE)

# ----------------------------------------------------------------------
# 2. Run DFE Simulation
# ----------------------------------------------------------------------
dfe: compile
	@echo "--- Running DFE Simulation ---"
	$(SIM) $(OUT_DFE)

# ----------------------------------------------------------------------
# 3. View Waveform
# ----------------------------------------------------------------------
view_dfe: dfe
	@echo "--- Opening Waveform Viewer ---"
	@if [ -f $(VCD_DFE) ]; then \
		$(VIEWER) $(VCD_DFE) & \
	else \
		echo "Error: $(VCD_DFE) not found"; \
	fi

# ----------------------------------------------------------------------
# 4. Plot DFE Data
# ----------------------------------------------------------------------
plot_dfe: dfe
	@echo "--- Running Python Analysis ---"
	@if [ -f $(SCRIPT_DFE) ]; then \
		$(PYTHON) $(SCRIPT_DFE); \
	else \
		echo "Error: $(SCRIPT_DFE) not found"; \
	fi

# ----------------------------------------------------------------------
# 5. Compile DE10 Top
# ----------------------------------------------------------------------
compile_de10: COPY_FILES
	@echo "--- Compiling DE10-Standard Top-Level Chain ---"
	$(CC) $(FLAGS) -o $(OUT_DE10) $(DUT_DE10) $(TB_DE10)

# ----------------------------------------------------------------------
# 6. Run DE10 Simulation
# ----------------------------------------------------------------------
de10: compile_de10
	@echo "--- Running DE10-Standard Simulation ---"
	$(SIM) $(OUT_DE10)

# ----------------------------------------------------------------------
# 7. View DE10 Waveform
# ----------------------------------------------------------------------
view_de10: de10
	@echo "--- Opening DE10 Waveform Viewer ---"
	@if [ -f $(VCD_DE10) ]; then \
		$(VIEWER) $(VCD_DE10) & \
	else \
		echo "Error: $(VCD_DE10) not found"; \
	fi

# ----------------------------------------------------------------------
# 8. Plot DE10 Data
# ----------------------------------------------------------------------
plot_de10: de10
	@echo "--- Running Python Plotter for DE10 Simulation ---"
	@if [ -f $(SCRIPT_DE10) ]; then \
		$(PYTHON) $(SCRIPT_DE10) $(TXT_DE10) de10_top_analysis.png; \
	else \
		echo "Error: $(SCRIPT_DE10) not found"; \
	fi

# ----------------------------------------------------------------------
# Cleanup
# ----------------------------------------------------------------------
clean:
	@echo "--- Cleaning up generated simulation files and root working copies ---"
	@rm -f $(OUT_DFE) $(OUT_DE10) $(VCD_DFE) $(VCD_DE10) $(TXT_DFE) $(TXT_DE10)
	@rm -f *.vvp *.vcd *.out *.txt *.png
	@rm -f *.sv *.sdc *.mem plot_*.py
