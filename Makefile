# DFE simulation, checks and plots. Everything generated goes to build/.
#   make test      compare the RTL with the bit-exact model, check the filter response
#   make boards    simulate both board top levels and check every decimation rate
#   make capture   compare the captures from the real boards with the model
#   make lint      Verilator lint of the DFE core
#   make plots     run the unit testbenches and plot their output
#   make figures   redraw the figures used in the README
#   make all       test, boards, capture and lint

PYTHON ?= python3
IVERILOG = iverilog -g2012

CORE   = rtl/dfe_top.sv rtl/polyphase_resampler.sv rtl/polyphase_filter.sv \
         rtl/notch_filter.sv rtl/cic_filter.sv
COEFFS = $(wildcard rtl/coeffs/*.mem)

.PHONY: all test boards de10 zedboard capture lint plots figures clean

all: test boards capture lint

build: $(COEFFS)
	@mkdir -p build && cp $(COEFFS) build/ && touch build

build/dfe_stream.vvp: $(CORE) sim/tb_dfe_stream.sv | build
	$(IVERILOG) -o $@ $^

test: build/dfe_stream.vvp
	$(PYTHON) sim/check_dfe.py

boards: de10 zedboard

de10: | build
	$(IVERILOG) -o build/de10.vvp boards/de10_standard/de10_top.sv rtl/dfe_stimulus_dds.sv $(CORE) sim/tb_de10_top.sv
	cd build && vvp -n de10.vvp > de10.log && cat de10.log && grep -q "PASS: all" de10.log

zedboard: | build
	$(IVERILOG) -o build/zed.vvp boards/zedboard/zed_top.sv rtl/dfe_stimulus_dds.sv $(CORE) sim/clk_wiz_0_sim.v sim/tb_zed_top.sv
	cd build && vvp -n zed.vvp > zed.log && cat zed.log && grep -q "PASS: all" zed.log

capture:
	$(PYTHON) sim/check_capture.py

lint:
	verilator --lint-only -Wall -Wno-fatal --top-module dfe_top $(CORE)

plots: | build
	$(IVERILOG) -o build/cic.vvp rtl/cic_filter.sv sim/tb_cic_filter.sv
	$(IVERILOG) -o build/notch.vvp rtl/notch_filter.sv sim/tb_notch_filter.sv
	$(IVERILOG) -o build/resampler.vvp rtl/polyphase_filter.sv sim/tb_rational_resampler.sv
	$(IVERILOG) -o build/dfe.vvp $(CORE) sim/tb_dfe_top.sv
	cd build && for t in cic notch resampler dfe; do vvp -n $$t.vvp || exit 1; done
	cd build && for t in cic notch_io resampler dfe; do MPLBACKEND=Agg $(PYTHON) ../tools/plot_$$t.py || exit 1; done

figures:
	$(PYTHON) tools/make_figures.py

clean:
	rm -rf build
