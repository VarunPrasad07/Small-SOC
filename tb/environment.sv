`ifndef SOC_TB_ENVIRONMENT_SV
`define SOC_TB_ENVIRONMENT_SV

`include "generator.sv"
`include "driver.sv"
`include "monitor.sv"
`include "scoreboard.sv"

//=====================================================================
// environment
//   Instantiates and connects every testbench agent.  The mailboxes
//   route items exactly as in a classic UVM-style testbench:
//
//     generator --stim--> driver --(DUT)--> monitor --obs--> scoreboard
//
//   The scoreboard holds the reference model (predictor), so expected
//   behaviour is computed on demand and compared against the observed
//   transactions.
//=====================================================================

class environment;

    virtual soc_if vif;

    generator  gen;
    driver     drv;
    monitor    mon;
    scoreboard scb;

    mailbox#(transaction) stim_mbox;
    mailbox#(transaction) obs_mbox;

    function new(virtual soc_if vif);
        this.vif = vif;

        stim_mbox = new();
        obs_mbox  = new();

        gen = new(vif, stim_mbox);
        drv = new(vif, stim_mbox);
        mon = new(vif, obs_mbox);
        scb = new(vif, obs_mbox);
    endfunction

    task run();
        fork
            gen.run();
            drv.run();
            mon.run();
            scb.run();
        join_none

        wait (vif.sim_done);
        repeat (50) @(posedge vif.clk);   // let FINAL_CHECK reach the scoreboard
    endtask

endclass

`endif
