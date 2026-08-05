`ifndef SOC_TB_GENERATOR_SV
`define SOC_TB_GENERATOR_SV

`include "soc_tb_pkg.sv"
`include "interface.sv"
`include "transaction.sv"

//=====================================================================
// generator
//   Produces the stimulus stream (reset / wait / UART frame / done)
//   for the driver.  The expected bus behaviour is predicted by the
//   scoreboard's built-in reference model (predictor), so the
//   generator does not need to know anything about the program.
//=====================================================================

class generator;

    virtual soc_if vif;

    mailbox#(transaction) stim_mbox;

    logic [7:0] uart_byte;

    function new(virtual soc_if vif, mailbox#(transaction) stim_mbox);
        this.vif       = vif;
        this.stim_mbox = stim_mbox;
        this.uart_byte = 8'h55;
    endfunction

    //------------------------------------------------------------------
    // run(): emit the stimulus sequence.
    //------------------------------------------------------------------
    task run();
        automatic transaction t;

        t = new(transaction::RESET_STIM);
        stim_mbox.put(t);

        t = new(transaction::WAIT_STIM);
        t.wait_cycles = 30;
        stim_mbox.put(t);

        t = new(transaction::UART_STIM);
        t.uart_byte = uart_byte;
        stim_mbox.put(t);

        t = new(transaction::WAIT_STIM);
        t.wait_cycles = 1200;
        stim_mbox.put(t);

        t = new(transaction::DONE_STIM);
        stim_mbox.put(t);
    endtask

endclass

`endif
