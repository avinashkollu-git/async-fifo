# Async / Sync FIFO - simulation with Icarus Verilog
IV    = iverilog -g2012
VVP   = vvp
BUILD = build

.PHONY: test test-sync test-async wave clean
test: test-sync test-async ## run both FIFO testbenches

test-sync:
	@mkdir -p $(BUILD)
	$(IV) -o $(BUILD)/sync.vvp rtl/sync_fifo.v tb/tb_sync_fifo.v
	$(VVP) $(BUILD)/sync.vvp

test-async:
	@mkdir -p $(BUILD)
	$(IV) -o $(BUILD)/async.vvp rtl/async_fifo.v tb/tb_async_fifo.v
	$(VVP) $(BUILD)/async.vvp

wave: ## regenerate the reference async-FIFO waveform SVG
	@mkdir -p $(BUILD)
	$(IV) -o $(BUILD)/async.vvp rtl/async_fifo.v tb/tb_async_fifo.v
	cd docs && $(VVP) ../$(BUILD)/async.vvp >/dev/null
	python3 tools/vcd2svg.py docs/async_fifo.vcd docs/async_fifo_wave.svg \
		wr_en wr_data full rd_en rd_data empty \
		--title "Async FIFO CDC: fast writer / slow reader" \
		--from 30000 --to 130000

clean:
	rm -rf $(BUILD) docs/*.vcd

synth: ## quick synthesizability check with Yosys
	yosys -p "read_verilog rtl/sync_fifo.v; synth -top sync_fifo"
	yosys -p "read_verilog rtl/async_fifo.v; synth -top async_fifo"
