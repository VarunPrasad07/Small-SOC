// Verilator filelist for the small SoC + UVM-style testbench.
// Usage (from the project root):
//   verilator --binary --timing --top-module top_tb -f tb/filelist.f -Mdir tb/obj_dir
//   ./tb/obj_dir/Vtop_tb

// ---- RTL -----------------------------------------------------------
src/apb_slave.v
src/apb_master.v
src/apb_top.v
src/alu.v
src/control_unit.v
src/data_memory.v
src/gpio8.v
src/i2c.v
src/instruction_decoder.v
src/instruction_rom.v
src/interrupt_controller.v
src/program_counter.v
src/pwm.v
src/reg_file.v
src/spi_master.v
src/timer.v
src/uart_rx.v
src/uart_tx.v
src/cpu.v
src/soc_top.v

// ---- Testbench (top_tb includes all other tb files) ----------------
tb/top_tb.sv
