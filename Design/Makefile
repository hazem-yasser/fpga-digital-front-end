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
PYTHON    = python3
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

.PHONY: all COPY_FILES compile dfe view_dfe plot_dfe clean help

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
	@echo "  make compile   -> Compile DFE RTL and testbench"
	@echo "  make dfe       -> Run DFE Simulation"
	@echo "  make view_dfe  -> Open waveform viewer"
	@echo "  make plot_dfe  -> Run Python analysis script"
	@echo "  make clean     -> Remove generated files"
	@echo "----------------------------------------------------------------"

# ----------------------------------------------------------------------
# Copy RTL, Testbench, Memory, Python files
# ----------------------------------------------------------------------
COPY_FILES:
	@echo "Copying RTL, Testbench, Memory, and Python files..."
	cp $(RTL_DIR)/dfe_top.sv ./
	cp $(RTL_DIR)/polyphase_filter.sv ./
	cp $(RTL_DIR)/polyphase_resampler.sv ./
	cp $(RTL_DIR)/notch_filter.sv ./
	cp $(RTL_DIR)/cic_filter.sv ./
	cp $(SIM_DIR)/tb_dfe_top.sv ./
	cp "$(PY_DIR)/plot_dfe.py" ./
	cp $(MEM_DIR)/*.mem ./

# ----------------------------------------------------------------------
# 1. Compile
# ----------------------------------------------------------------------
compile: COPY_FILES
	@echo "--- Compiling DFE Chain ---"
	$(CC) $(FLAGS) -o $(OUT_DFE) $(DUT_DFE) $(TB_DFE)

# ----------------------------------------------------------------------
# 2. Run Simulation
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
# 4. Plot Data
# ----------------------------------------------------------------------
plot_dfe: dfe
	@echo "--- Running Python Analysis ---"
	@if [ -f $(SCRIPT_DFE) ]; then \
		$(PYTHON) $(SCRIPT_DFE); \
	else \
		echo "Error: $(SCRIPT_DFE) not found"; \
	fi

# ----------------------------------------------------------------------
# Cleanup
# ----------------------------------------------------------------------
clean:
	@echo "--- Cleaning up generated files ---"
	rm -f $(OUT_DFE) $(VCD_DFE) $(TXT_DFE) *.vvp *.vcd *.out *.txt *.png $(DUT_DFE) $(TB_DFE) $(SCRIPT_DFE) *.mem