`ifndef SOC_TB_MONITOR_SV
`define SOC_TB_MONITOR_SV

`include "interface.sv"
`include "transaction.sv"

//=====================================================================
// monitor
//   Passive observer.  Samples the interface every half clock and
//   reports:
//     - transaction::RESET_DONE when reset is released
//     - transaction::BUS_READ / transaction::BUS_WRITE for every CPU bus transaction
//     - transaction::IRQ_ASSERT on a rising edge of cpu_irq
//     - transaction::FINAL_CHECK when the test is signalled as complete
//=====================================================================

class monitor;

    virtual soc_if vif;
    mailbox#(transaction) obs_mbox;

    function new(virtual soc_if vif, mailbox#(transaction) obs_mbox);
        this.vif      = vif;
        this.obs_mbox = obs_mbox;
    endfunction

    task run();
        automatic logic rst_active = 1'b0;
        automatic logic irq_d      = 1'b0;
        automatic logic done_sent  = 1'b0;
        automatic transaction t;

        forever begin
            @(negedge vif.clk);   // mid-cycle: values are stable

            // -- reset detection ---------------------------------------
            if (vif.rst_n === 1'b0)
                rst_active = 1'b1;
            else if (rst_active) begin
                rst_active = 1'b0;
                t = new(transaction::RESET_DONE);
                obs_mbox.put(t);
            end

            // -- bus transaction detection -----------------------------
            if ((vif.rst_n === 1'b1) && vif.dbg_mem_valid &&
                (vif.dbg_mem_read || vif.dbg_mem_write)) begin
                t = new(vif.dbg_mem_write ? transaction::BUS_WRITE : transaction::BUS_READ);
                t.pc   = vif.dbg_pc;
                t.addr = vif.dbg_mem_addr;
                obs_mbox.put(t);
            end

            // -- interrupt rising-edge detection ------------------------
            if (vif.cpu_irq === 1'b1 && irq_d === 1'b0) begin
                t = new(transaction::IRQ_ASSERT);
                t.irq_id = vif.irq_id;
                obs_mbox.put(t);
            end
            irq_d = vif.cpu_irq;

            // -- end-of-test detection ----------------------------------
            if (vif.sim_done === 1'b1 && !done_sent) begin
                done_sent = 1'b1;
                t = new(transaction::FINAL_CHECK);
                obs_mbox.put(t);
            end
        end
    endtask

endclass

`endif
