# ModelSim/Questa run script
# Usage: from the sim/ folder, in the ModelSim transcript:  do run.do

vlib work
vlog ../rtl/fifomem.v ../rtl/sync_r2w.v ../rtl/sync_w2r.v \
     ../rtl/wptr_full.v ../rtl/rptr_empty.v ../rtl/fifo1.v \
     ../tb/tb_fifo1.v
vsim tb_fifo1
add wave -r /*
run -all
