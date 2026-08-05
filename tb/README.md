# Small SoC - Verification Testbench

UVM-style SystemVerilog testbench for the small single-cycle SoC in `src/`.
Validated with Verilator (>= 5.0).

## Architecture

```
generator --stim--> driver --(DUT soc_top)--> monitor --obs--> scoreboard
                                                                  |
                                              scoreboard holds the
                                              reference model (predictor)
```

| File               | Role                                                                 |
|--------------------|----------------------------------------------------------------------|
| `interface.sv`     | `soc_if`: bundle of every `soc_top` port (I2C as `tri1` open-drain)  |
| `transaction.sv`   | Generic item class (stimulus + observations, `kind` enum)            |
| `generator.sv`     | Stimulus stream: reset / wait / UART frame / done                    |
| `driver.sv`        | Drives reset, `uart_rxd` (8N1 frame), GPIO, SPI MISO                 |
| `monitor.sv`       | Samples the debug bus; emits BUS_READ/BUS_WRITE, RESET_DONE, IRQ, FINAL_CHECK |
| `scoreboard.sv`    | CPU reference model (predictor) + comparison + checks + PASS/FAIL    |
| `environment.sv`   | Instantiates and connects all agents via mailboxes                   |
| `top_tb.sv`        | Clock generation, DUT instantiation, environment launch, watchdog    |
| `soc_tb_pkg.sv`    | Shared parameters (`UART_CLKS_PER_BIT`, clock period)                |
| `filelist.f`       | Verilator file list                                                  |

## What is verified

- Reset behaviour: GPIO/PWM/UART/SPI/I2C outputs are at their idle values.
- CPU bus traffic: every read/write on the debug bus (PC, address,
  direction) is checked against an instruction-level reference model of
  the micro-architecture (LOAD/STORE address comes from the ALU, i.e.
  `0x0000_0000` for the delivered program).
- UART RX: a transmitted 8N1 frame must raise `cpu_irq` with `irq_id=0`.
- Peripheral idle levels are re-checked at end of test.

## How to run

### Prerequisites

- Verilator >= 5.0 (`verilator --version`)
- g++ / make (Verilator compiles to C++)
- Yosys (`yosys -V`) and graphviz (`dot -V`) for the schematic

### Step-by-step execution (Verilator)

> The project directory contains a space (`small soc`), and GNU Make
> cannot build in paths containing spaces, so `run.sh` builds the
> Verilator output under `/tmp` automatically.

**Step 1 - Run the verification:**

```sh
cd "small soc"
./tb/run.sh
```

This script: (a) builds the testbench + DUT into
`/tmp/opencode/small_soc_tb/obj`, then (b) runs the simulation
executable `Vtop_tb`.

**Step 2 - Check the output:** the simulation prints one line per
check. A passing run ends with:

```
[SCB] OK : reset output values all match expectations
[SCB] OK : BUS_READ  pc=00000004 addr=00000000
[SCB] OK : BUS_WRITE pc=00000014 addr=00000000
...
[SCB] OK : cpu_irq asserted, irq_id=0 (UART RX)
[SCB] RESULT: TEST PASSED  (bus_txns=26 irq_asserts=1)
[TB] Environment finished, ending simulation
```

**Step 3 - (optional) Manual build + run:**

```sh
cd "small soc"
verilator --binary --timing --top-module top_tb -I tb \
  src/alu.v src/apb_master.v src/apb_slave.v src/apb_top.v \
  src/control_unit.v src/cpu.v src/data_memory.v src/gpio8.v src/i2c.v \
  src/instruction_decoder.v src/instruction_rom.v \
  src/interrupt_controller.v src/program_counter.v src/pwm.v \
  src/reg_file.v src/spi_master.v src/timer.v src/uart_rx.v \
  src/uart_tx.v src/soc_top.v tb/top_tb.sv \
  -Mdir /tmp/opencode/small_soc_tb/obj \
  -Wno-fatal -Wno-WIDTHEXPAND -Wno-UNSIGNED -Wno-CASEINCOMPLETE -Wno-TIMESCALEMOD
/tmp/opencode/small_soc_tb/obj/Vtop_tb
```

**Step 4 - (optional) Dump a VCD waveform and view it:**

```sh
cd "small soc"
verilator --binary --timing --trace --top-module top_tb -I tb \
  src/alu.v src/apb_master.v src/apb_slave.v src/apb_top.v \
  src/control_unit.v src/cpu.v src/data_memory.v src/gpio8.v src/i2c.v \
  src/instruction_decoder.v src/instruction_rom.v \
  src/interrupt_controller.v src/program_counter.v src/pwm.v \
  src/reg_file.v src/spi_master.v src/timer.v src/uart_rx.v \
  src/uart_tx.v src/soc_top.v tb/top_tb.sv \
  -Mdir /tmp/opencode/small_soc_tb/obj \
  -Wno-fatal -Wno-WIDTHEXPAND -Wno-UNSIGNED -Wno-CASEINCOMPLETE -Wno-TIMESCALEMOD
cd /tmp/opencode/small_soc_tb/obj && ./Vtop_tb +trace
```

(the waveform is written to `/tmp/opencode/small_soc_tb/obj/top_tb.vcd`;
open it with GTKWave.)

## Synthesis and schematic (Yosys)

A Vivado-style hierarchical RTL schematic of the SoC is generated with
Yosys (`show` + graphviz) and stored in `synth/`.

### Step-by-step: view the schematic

The schematics are already generated, so just open them:

**Step 1 - Full SoC block diagram (fastest view):**

```sh
cd "small soc"
eog synth/soc_top_hier_view.png          # quick 2400 px overview
```

**Step 2 - Full-resolution SoC diagram (zoom in to see every wire):**

```sh
eog synth/soc_top_hier.png               # or xdg-open synth/soc_top_hier.png
# zoomable vector version (best in a browser):
xdg-open synth/soc_top_hier.svg
```

**Step 3 - CPU core internals (ALU, ROM, regfile, decoder, ...):**

```sh
eog synth/cpu_hier.png
```

| Output                        | Content                                        |
|-------------------------------|------------------------------------------------|
| `synth/soc_top_hier.png`      | Full SoC top, hierarchical module boxes+wires  |
| `synth/soc_top_hier.svg`      | Same diagram in vector form (zoomable)         |
| `synth/soc_top_hier_view.png` | Downscaled 2400 px version for quick viewing   |
| `synth/cpu_hier.png`          | CPU core internals                             |
| `synth/soc_top.json`          | Yosys netlist in netlistsvg JSON format        |

### Step-by-step: regenerate the schematic

```sh
cd "small soc"
yosys -s synth/show_hier.ys
```

This runs: `read_verilog` on every `src/*.v`, `hierarchy -top soc_top`,
`proc`, `opt`, then `show` for `soc_top` and `cpu`, writing the PNG/SVG
files above into `synth/`.

Other scripts:
- `synth/elab.ys`  - elaboration + `write_json` netlist
- `synth/synth.ys` - full synthesis (gate-level) flow

Note: `i2c_master` uses `inout` ports and tri-state `"z"` bits; the
netlistsvg 1.0.2 schema rejects those and its flattening crashes on this
design, so the schematics are produced with Yosys's native `show`
instead.

## Notes

- The predictor models the current micro-architecture faithfully:
  LOAD/STORE address is the ALU result with the default ALU op (0), so
  all data-bus accesses target `0x0000_0000`.
- The ROM is indexed with `pc[31:2]`, which the simulator truncates to
  8 bits, so the CPU re-runs the program every 256 instructions and
  keeps issuing bus traffic; the scoreboard predictor tracks this.
