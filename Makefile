.PHONY: check train sim wave synth clean
check:
	python3 python/schedule.py
	python3 python/check.py
train:
	python3 python/train.py
	python3 python/evaluate.py
	python3 python/plot.py
	python3 python/check.py --write
	python3 python/check.py > reports/reference.txt
	cat reports/reference.txt
build/test: rtl/*.v tb/testbench.v
	mkdir -p build
	iverilog -Wall -g2005 -s testbench -o $@ rtl/*.v tb/testbench.v
sim: build/test
	vvp build/test $(ARGS) > build/simulation.log
	cat build/simulation.log
	grep -q '^PASS: 14 RTL frames' build/simulation.log
wave:
	$(MAKE) sim ARGS=+vcd
synth:
	mkdir -p build
	yosys -l build/synth.log scripts/synth.ys
clean:
	rm -rf build
