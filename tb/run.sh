#!/usr/bin/env bash
#=====================================================================
# run.sh - build and run the soc_top verification with Verilator.
#
# GNU Make cannot build in directories containing spaces, so the
# Verilator output directory is placed in /tmp instead of ./tb.
#=====================================================================
set -e

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TB="$ROOT/tb"
OBJ=/tmp/opencode/small_soc_tb/obj

rm -rf "$OBJ"
mkdir -p "$OBJ"

verilator --binary --timing --top-module top_tb -I"$TB" \
  "$ROOT"/src/alu.v          "$ROOT"/src/apb_master.v    "$ROOT"/src/apb_slave.v \
  "$ROOT"/src/apb_top.v      "$ROOT"/src/control_unit.v  "$ROOT"/src/cpu.v \
  "$ROOT"/src/data_memory.v  "$ROOT"/src/gpio8.v         "$ROOT"/src/i2c.v \
  "$ROOT"/src/instruction_decoder.v "$ROOT"/src/instruction_rom.v \
  "$ROOT"/src/interrupt_controller.v "$ROOT"/src/program_counter.v \
  "$ROOT"/src/pwm.v          "$ROOT"/src/reg_file.v      "$ROOT"/src/spi_master.v \
  "$ROOT"/src/timer.v        "$ROOT"/src/uart_rx.v       "$ROOT"/src/uart_tx.v \
  "$ROOT"/src/soc_top.v      "$TB"/top_tb.sv \
  -Mdir "$OBJ" -Wno-fatal -Wno-WIDTHEXPAND -Wno-UNSIGNED \
  -Wno-CASEINCOMPLETE -Wno-TIMESCALEMOD

"$OBJ/Vtop_tb"
