`ifndef SOC_TB_SCOREBOARD_SV
`define SOC_TB_SCOREBOARD_SV

`include "interface.sv"
`include "transaction.sv"

//=====================================================================
// scoreboard
//   Runs a software reference model (predictor) of the CPU program and
//   compares each observed bus transaction against the model.  The
//   model advances on demand, so it tracks the DUT no matter how many
//   instructions (or loop iterations) it executes.  Also checks:
//     - reset-time output values
//     - the interrupt raised after the UART frame (irq_id == 0)
//   and prints a PASS / FAIL summary at end of test.
//=====================================================================

class scoreboard;

    virtual soc_if vif;
    mailbox#(transaction) obs_mbox;

    // ---- reference model state ------------------------------------
    logic [31:0] rom [0:255];
    logic [31:0] regs[0:255];
    logic [31:0] mem [0:255];
    int          i;              // instruction index (pc = i << 2)

    // ---- counters --------------------------------------------------
    int errors;
    int bus_txn_count;
    int irq_count;

    function new(virtual soc_if vif, mailbox#(transaction) obs_mbox);
        this.vif      = vif;
        this.obs_mbox = obs_mbox;
        errors        = 0;
        bus_txn_count = 0;
        irq_count     = 0;
        reset_model();
    endfunction

    task run();
        automatic transaction obs;
        automatic transaction exp;

        forever begin
            obs_mbox.get(obs);

            case (obs.kind)
                transaction::RESET_DONE : check_reset_values();

                transaction::BUS_READ,
                transaction::BUS_WRITE : begin
                    // Advance the predictor until it emits its next
                    // bus transaction, then compare.
                    do begin
                        get_next_expected(exp);
                    end while (exp == null);

                    check_bus_transaction(obs, exp);
                end

                transaction::IRQ_ASSERT : check_irq(obs);
                transaction::FINAL_CHECK: check_final();
                default                 : ;
            endcase
        end
    endtask

    //==================================================================
    // Reference model
    //==================================================================

    //------------------------------------------------------------------
    // reset_model: build the program image / memory, then execute
    //              instruction 0 (LOAD R1, [..]) silently - it only
    //              ran while reset was asserted, so its bus access was
    //              never observable after reset release.
    //------------------------------------------------------------------
    function void reset_model();
        automatic transaction discard;

        for (int k = 0; k < 256; k++) begin
            rom [k] = 32'd0;
            regs[k] = 32'd0;
            mem [k] = 32'd0;
        end

        mem[128] = 32'd90;
        mem[129] = 32'd20;

        rom[0] = 32'h01010200;   // LOAD  R1, [addr]
        rom[1] = 32'h01020204;   // LOAD  R2, [addr]
        rom[2] = 32'h03030102;   // ADD   R3, R1, R2
        rom[3] = 32'h05030304;   // MUL   R3, R3, R4
        rom[4] = 32'h06050302;   // DIV   R5, R3, R2
        rom[5] = 32'h02050308;   // STORE R5, [addr]    (data = R8)
        rom[6] = 32'h07000010;   // BRANCH (branch_taken hardwired 0 -> NOP)
        rom[7] = 32'h00000000;   // NOP

        i = 0;
        // Instruction 0 executed during reset: model its register
        // effect but discard its (unobservable) bus transaction.
        exec_instr(0, discard);
    endfunction

    //------------------------------------------------------------------
    // exec_instr: execute the instruction at model index 'idx'.
    //   The model mirrors the real micro-architecture:
    //     - LOAD/STORE address = ALU result with the default ALU op
    //       (0) => always 0x0000_0000 for the delivered program.
    //     - ROM index = idx[7:0] (the RTL indexes rom[] with pc[31:2],
    //       which the simulator truncates to 8 bits, so the CPU re-runs
    //       the program every 256 instructions).
    //   Returns a BUS_READ/BUS_WRITE transaction for memory accesses,
    //   otherwise returns null.
    //------------------------------------------------------------------
    function void exec_instr(int idx, output transaction t);
        automatic logic [31:0] instr;
        automatic logic [7:0]  op, rd, rs1, rs2;
        automatic logic [31:0] r1, r2;

        t = null;

        instr = rom[idx[7:0]];
        op    = instr[31:24];
        rd    = instr[23:16];
        rs1   = instr[15:8];
        rs2   = instr[7:0];
        r1    = regs[rs1];
        r2    = regs[rs2];

        case (op)
            8'h01: begin   // LOAD : mem_addr = ALU default = 0
                t = new(transaction::BUS_READ);
                t.pc   = (idx << 2);
                t.addr = 32'h0000_0000;
                regs[rd] = mem[0];
            end
            8'h02: begin   // STORE : mem_addr = 0, data = regfile[rs2]
                t = new(transaction::BUS_WRITE);
                t.pc   = (idx << 2);
                t.addr = 32'h0000_0000;
                t.data = r2;
                mem[0] = r2;
            end
            8'h03: regs[rd] = r1 + r2;
            8'h04: regs[rd] = r1 - r2;
            8'h05: regs[rd] = r1 * r2;
            8'h06: regs[rd] = (r2 == 0) ? 32'd0 : r1 / r2;
            default: ;      // BRANCH / NOP : no observable bus traffic
        endcase
    endfunction

    //------------------------------------------------------------------
    // get_next_expected: advance the model by one instruction.
    //------------------------------------------------------------------
    task get_next_expected(output transaction t);
        i = i + 1;
        exec_instr(i, t);
    endtask

    //==================================================================
    // Checks
    //==================================================================

    //------------------------------------------------------------------
    // Verify the SoC outputs right after reset release.
    //------------------------------------------------------------------
    function void check_reset_values();
        if (vif.gpio_out !== 8'h00) begin
            $display("[SCB] FAIL: reset gpio_out = %h, expected 00", vif.gpio_out);
            errors++;
        end
        if (vif.gpio_oe !== 8'h00) begin
            $display("[SCB] FAIL: reset gpio_oe  = %h, expected 00", vif.gpio_oe);
            errors++;
        end
        if (vif.pwm_out !== 1'b0) begin
            $display("[SCB] FAIL: reset pwm_out  = %b, expected 0", vif.pwm_out);
            errors++;
        end
        if (vif.uart_txd !== 1'b1) begin
            $display("[SCB] FAIL: reset uart_txd = %b, expected 1 (idle)", vif.uart_txd);
            errors++;
        end
        if (vif.spi_cs_n !== 1'b1) begin
            $display("[SCB] FAIL: reset spi_cs_n = %b, expected 1 (idle)", vif.spi_cs_n);
            errors++;
        end
        if (vif.spi_sclk !== 1'b0) begin
            $display("[SCB] FAIL: reset spi_sclk = %b, expected 0", vif.spi_sclk);
            errors++;
        end
        if (vif.spi_mosi !== 1'b0) begin
            $display("[SCB] FAIL: reset spi_mosi = %b, expected 0", vif.spi_mosi);
            errors++;
        end
        if (vif.i2c_scl !== 1'b1) begin
            $display("[SCB] FAIL: reset i2c_scl  = %b, expected 1", vif.i2c_scl);
            errors++;
        end
        if (vif.i2c_sda !== 1'b1) begin
            $display("[SCB] FAIL: reset i2c_sda  = %b, expected 1", vif.i2c_sda);
            errors++;
        end
        if (vif.cpu_irq !== 1'b0) begin
            $display("[SCB] FAIL: reset cpu_irq  = %b, expected 0", vif.cpu_irq);
            errors++;
        end

        if (errors == 0)
            $display("[SCB] OK : reset output values all match expectations");
    endfunction

    //------------------------------------------------------------------
    // Compare one observed bus transaction with the model prediction.
    // Write/read data is not exposed by soc_top, so only kind, PC and
    // address are compared.
    //------------------------------------------------------------------
    function void check_bus_transaction(transaction obs, transaction exp);
        automatic bit bad = 1'b0;

        bus_txn_count++;

        if (obs.kind != exp.kind) begin
            $display("[SCB] FAIL: kind mismatch obs=%s exp=%s pc=%08h",
                     obs.kind_name(), exp.kind_name(), obs.pc);
            bad = 1'b1;
        end
        if (obs.pc !== exp.pc) begin
            $display("[SCB] FAIL: pc mismatch obs=%08h exp=%08h", obs.pc, exp.pc);
            bad = 1'b1;
        end
        if (obs.addr !== exp.addr) begin
            $display("[SCB] FAIL: addr mismatch obs=%08h exp=%08h", obs.addr, exp.addr);
            bad = 1'b1;
        end

        if (!bad)
            $display("[SCB] OK : %s pc=%08h addr=%08h", obs.kind_name(), obs.pc, obs.addr);
        else begin
            errors++;
            $display("[SCB]      obs %s pc=%08h addr=%08h vs exp %s pc=%08h addr=%08h",
                     obs.kind_name(), obs.pc, obs.addr, exp.kind_name(), exp.pc, exp.addr);
        end
    endfunction

    //------------------------------------------------------------------
    // Check the interrupt observed after the UART RX frame.
    //------------------------------------------------------------------
    function void check_irq(transaction obs);
        irq_count++;

        if (obs.irq_id !== 2'd0) begin
            $display("[SCB] FAIL: cpu_irq asserted with irq_id=%0d, expected 0 (UART RX)",
                     obs.irq_id);
            errors++;
        end else begin
            $display("[SCB] OK : cpu_irq asserted, irq_id=%0d (UART RX)", obs.irq_id);
        end

        if (irq_count > 1) begin
            $display("[SCB] FAIL: %0d IRQ assertions, expected exactly 1", irq_count);
            errors++;
        end
    endfunction

    //------------------------------------------------------------------
    // End-of-test: verify the peripherals are still idle and print the
    // summary.
    //------------------------------------------------------------------
    function void check_final();
        if (vif.uart_txd !== 1'b1) begin
            $display("[SCB] FAIL: uart_txd = %b at end, expected 1 (idle)", vif.uart_txd);
            errors++;
        end
        if (vif.spi_cs_n !== 1'b1) begin
            $display("[SCB] FAIL: spi_cs_n = %b at end, expected 1", vif.spi_cs_n);
            errors++;
        end
        if (vif.gpio_out !== 8'h00) begin
            $display("[SCB] FAIL: gpio_out = %h at end, expected 00", vif.gpio_out);
            errors++;
        end
        if (vif.pwm_out !== 1'b0) begin
            $display("[SCB] FAIL: pwm_out = %b at end, expected 0", vif.pwm_out);
            errors++;
        end

        $display("===================================================================");
        if (errors == 0)
            $display("[SCB] RESULT: TEST PASSED  (bus_txns=%0d irq_asserts=%0d)",
                     bus_txn_count, irq_count);
        else
            $display("[SCB] RESULT: TEST FAILED  (errors=%0d bus_txns=%0d irq_asserts=%0d)",
                     errors, bus_txn_count, irq_count);
        $display("===================================================================");
    endfunction

endclass

`endif
