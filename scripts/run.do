# From the root in the ModelSim / Questa GUI console: do scripts/run.do
file mkdir build
if {![file exists work]} {vlib work}
foreach src [glob rtl/*.v] {vlog -work work $src}
vlog -work work tb/testbench.v
vsim -voptargs=+acc work.testbench
add wave -group interface sim:/testbench/dut/*
add wave -group classifier sim:/testbench/dut/fc/*
run -all
